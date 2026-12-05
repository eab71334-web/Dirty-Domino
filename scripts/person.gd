extends Node3D
## A seated player. The model (made with Sabak Engine, MakeHuman CC0 body) comes
## standing; it is posed into the chair here. Local +Z faces the table.

const HIP := Vector3(0, 0.54, -0.07)

var skel: Skeleton3D
var model: Node3D
var head := -1
var head_base := Quaternion.IDENTITY
var clock := 0.0
var cap_color := Color(0.05, 0.05, 0.06)

func setup(scene: PackedScene, cap: Color) -> void:
	cap_color = cap
	model = scene.instantiate()
	add_child(model)
	skel = model.find_children("*", "Skeleton3D", true, false)[0]
	clock = randf() * 20.0

func _ready() -> void:
	for s in ["L", "R"]:
		var side := 1.0 if _pos("upperleg01" + s).x > 0 else -1.0
		_aim("upperleg01" + s, "lowerleg01" + s, Vector3(side * 0.16, 0.02, 1.0))
		_aim("lowerleg01" + s, "foot" + s, Vector3(0, -1.0, 0.08))
	# lean in a little, then look up again
	_aim("spine03", "neck01", Vector3(0, 1.0, 0.16))
	_aim("neck01", "head", Vector3(0, 1.0, 0.05))
	# put the model so the hips sit on the chair
	var hips := (_pos("upperleg01L") + _pos("upperleg01R")) * 0.5
	model.position += HIP - hips
	for s in ["L", "R"]:
		var side := 1.0 if _pos("upperarm01" + s).x > 0 else -1.0
		_reach(s, Vector3(side * 0.17, 0.775, 0.31), Vector3(side * 0.8, -0.5, -0.3))
	head = _bone("head")
	if head >= 0:
		_wear_cap()
		# the standing model looks a bit upward: tip the chin down toward the table
		head_base = Quaternion(Vector3.RIGHT, 0.34) * skel.get_bone_pose_rotation(head)
		skel.set_bone_pose_rotation(head, head_base)

## Soft felt cap (shanna / taqiya), fitted to the top of the skull.
func _wear_cap() -> void:
	var top := -INF
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var box := mi.get_aabb()
		top = maxf(top, box.position.y + box.size.y)
	var head_rest := skel.get_bone_global_rest(head)
	var rise := top - head_rest.origin.y
	var mesh := SphereMesh.new()
	mesh.radius = 0.092
	mesh.height = 0.088
	mesh.is_hemisphere = true
	var mat := StandardMaterial3D.new()
	mat.albedo_color = cap_color
	mat.roughness = 1.0
	var cap := MeshInstance3D.new()
	cap.mesh = mesh
	cap.material_override = mat
	cap.scale = Vector3(1.0, 1.0, 1.12)
	var holder := BoneAttachment3D.new()
	holder.bone_name = skel.get_bone_name(head)
	skel.add_child(holder)
	holder.add_child(cap)
	var wanted := Transform3D(Basis.IDENTITY, head_rest.origin + Vector3(0, rise - 0.062, 0.012))
	var local := head_rest.affine_inverse() * wanted
	cap.transform = Transform3D(local.basis * Basis.from_scale(Vector3(1.0, 1.0, 1.12)), local.origin)

func _process(delta: float) -> void:
	clock += delta
	if head >= 0:
		var turn := Quaternion(Vector3.UP, sin(clock * 0.45) * 0.22 + sin(clock * 1.3) * 0.04)
		skel.set_bone_pose_rotation(head, turn * head_base)

func _bone(n: String) -> int:
	var want := n.replace(".", "").replace("_", "").to_lower()
	for i in skel.get_bone_count():
		if skel.get_bone_name(i).replace(".", "").replace("_", "").to_lower() == want:
			return i
	push_error("missing bone " + n)
	return -1

## Skeleton space -> this node's space.
func _to_me() -> Transform3D:
	var t := Transform3D.IDENTITY
	var n: Node = skel
	while n != self:
		t = (n as Node3D).transform * t
		n = n.get_parent()
	return t

func _pos(n: String) -> Vector3:
	return _to_me() * skel.get_bone_global_pose(_bone(n)).origin

## Rotate a bone so that the line from it to `child` points along `dir`.
func _aim(bone: String, child: String, dir: Vector3) -> void:
	var b := _bone(bone)
	if b < 0 or _bone(child) < 0:
		return
	var to_skel := _to_me().basis.inverse()
	var g := skel.get_bone_global_pose(b)
	var cur := (skel.get_bone_global_pose(_bone(child)).origin - g.origin).normalized()
	var turned := Basis(Quaternion(cur, (to_skel * dir).normalized())) * g.basis
	var parent := skel.get_bone_parent(b)
	if parent >= 0:
		turned = skel.get_bone_global_pose(parent).basis.inverse() * turned
	skel.set_bone_pose_rotation(b, turned.orthonormalized().get_rotation_quaternion())

## Two-bone arm IK: wrist goes to `target`, elbow bends toward `pole`.
func _reach(s: String, target: Vector3, pole: Vector3) -> void:
	var a := _pos("upperarm01" + s)
	var l1 := a.distance_to(_pos("lowerarm01" + s))
	var l2 := _pos("lowerarm01" + s).distance_to(_pos("wrist" + s))
	var to := target - a
	var d := clampf(to.length(), absf(l1 - l2) + 0.01, l1 + l2 - 0.005)
	var dir := to.normalized()
	var x := (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
	var h := sqrt(maxf(l1 * l1 - x * x, 0.0))
	var side := (pole - dir * pole.dot(dir)).normalized()
	var elbow := a + dir * x + side * h
	_aim("upperarm01" + s, "lowerarm01" + s, elbow - a)
	_aim("lowerarm01" + s, "wrist" + s, a + dir * d - _pos("lowerarm01" + s))
	_aim("wrist" + s, "finger3-1" + s, Vector3(0, -0.12, 1.0))
