extends Node3D
## A seated player. The model (made with Sabak Engine, MakeHuman CC0 body) comes
## standing; it is posed into the chair here. Local +Z faces the table.

const HIP := Vector3(0, 0.54, -0.07)
const SKIN_C := preload("res://assets/tex/skin_color.jpg")
const SKIN_N := preload("res://assets/tex/skin_normal.png")
const CLOTH_C := preload("res://assets/tex/fabric_color.jpg")
const CLOTH_N := preload("res://assets/tex/fabric_normal.png")

var skel: Skeleton3D
var model: Node3D
var head := -1
var head_base := Quaternion.IDENTITY
var clock := 0.0
var first_person := false   # our own body: head hidden, no cap
var _base := {}             # arm bone -> pose before IK
var _hand := {}             # side -> current wrist target
var _rest := {}             # side -> resting wrist target
var _pole := {}
var _tween: Tween
var _action := 0
var cap_color := Color(0.05, 0.05, 0.06)

func setup(scene: PackedScene, cap: Color) -> void:
	cap_color = cap
	model = scene.instantiate()
	add_child(model)
	skel = model.find_children("*", "Skeleton3D", true, false)[0]
	clock = randf() * 20.0

func _ready() -> void:
	_dress()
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
		for part in ["upperarm01", "lowerarm01", "wrist"]:
			_base[part + s] = skel.get_bone_pose_rotation(_bone(part + s))
		_rest[s] = Vector3(side * 0.17, 0.775, 0.31)
		_pole[s] = Vector3(side * 0.8, -0.5, -0.3)
		_solve(_rest[s], s)
	head = _bone("head")
	if head < 0:
		return
	if first_person:
		skel.set_bone_pose_scale(head, Vector3.ONE * 0.001)
		head = -1
		return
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
	var wanted := Transform3D(Basis.IDENTITY, head_rest.origin + Vector3(0, rise - 0.078, 0.012))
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

func _solve(target: Vector3, s: String) -> void:
	_hand[s] = target
	for part in ["upperarm01", "lowerarm01", "wrist"]:
		skel.set_bone_pose_rotation(_bone(part + s), _base[part + s])
	_reach(s, target, _pole[s])

## The hand on this player's right side (nearest to where tiles come from).
func hand_side() -> String:
	return "R"

func hand_position() -> Vector3:
	return to_global(_hand[hand_side()])

## Moves the hand. Waits on a timer (not the tween) so that a move which gets
## interrupted by a newer one still returns to its caller.
func _glide(to: Vector3, time: float, mine: int, ease_type := Tween.EASE_IN_OUT) -> void:
	if mine != _action:
		return
	if _tween:
		_tween.kill()
	var s := hand_side()
	var from: Vector3 = _hand[s]
	_tween = create_tween()
	_tween.tween_method(func(k: float): _solve(from.lerp(to, k), s), 0.0, 1.0, time) \
		.set_trans(Tween.TRANS_SINE).set_ease(ease_type)
	await get_tree().create_timer(time + 0.02).timeout

## Lift the hand and slam it down at `spot` (global). Calls `hit` on impact.
func slam(spot: Vector3, hit: Callable) -> void:
	_action += 1
	var mine := _action
	var s := hand_side()
	var local := to_local(spot)
	local.y = 0.785
	await _glide(local.lerp(_rest[s], 0.35) + Vector3(0, 0.2, 0), 0.22, mine)
	await _glide(local, 0.11, mine, Tween.EASE_IN)
	hit.call()
	await get_tree().create_timer(0.1).timeout
	await _glide(_rest[s], 0.3, mine)

## Suspicious move: the hand slips under the table and comes back.
func sneak() -> void:
	_action += 1
	var mine := _action
	var s := hand_side()
	var side: float = signf(_rest[s].x)
	await _glide(Vector3(side * 0.2, 0.62, 0.2), 0.35, mine)
	await get_tree().create_timer(0.45).timeout
	await _glide(_rest[s], 0.35, mine)

## Cloth weave and skin variation on top of the model's flat colours.
func _dress() -> void:
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for i in mini(mi.mesh.get_surface_count(), 3):
			var src := mi.mesh.surface_get_material(i) as BaseMaterial3D
			if src == null:
				continue
			var m := src.duplicate() as BaseMaterial3D
			var is_skin := i == 0
			m.albedo_texture = SKIN_C if is_skin else CLOTH_C
			m.normal_enabled = true
			m.normal_texture = SKIN_N if is_skin else CLOTH_N
			m.normal_scale = 0.12 if is_skin else 0.3
			m.roughness = 0.58 if is_skin else 0.95
			m.uv1_scale = Vector3.ONE * (3.0 if is_skin else 7.0)
			mi.set_surface_override_material(i, m)
