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
var _drink := 0.0            # 0 = normal, 1 = cup at the mouth (head tips back, wrist curls)
var _grip := {"L": 0.0, "R": 0.0}      # how tightly each hand is closed around something
var _grip_to := {"L": 0.0, "R": 0.0}
# Hand grip, ported from Sabak Engine's IK layer: curl axes come from the rest pose, the palm
# is turned onto the object, and every fingertip is curled until it meets the object's sphere.
const CURL_MAX := [[0.55, 0.75, 0.7], [1.15, 1.45, 1.1], [1.2, 1.5, 1.15], [1.2, 1.5, 1.1], [1.15, 1.4, 1.05]]
var _fg := {}                # side -> {ids, axis, base, tip, palm}
var _curl_goal := {"L": [0.0, 0.0, 0.0, 0.0, 0.0], "R": [0.0, 0.0, 0.0, 0.0, 0.0]}
var _curl_now := {"L": [0.0, 0.0, 0.0, 0.0, 0.0], "R": [0.0, 0.0, 0.0, 0.0, 0.0]}
var _gc := {"L": Vector3.ZERO, "R": Vector3.ZERO}   # grab centre (person space)
var _gr := {"L": 0.04, "R": 0.04}                  # grab radius
var _gon := {"L": false, "R": false}
var _tween_l: Tween
var finger_axis := Vector3.RIGHT   # which way the finger joints bend (bone-local)
var hold_back := {"R": 0.05, "L": 0.05}        # how far behind the held thing the wrist sits
var hold_lift := {"R": 0.0, "L": 0.0}         # and how far above it
var hold_side := {"R": 0.0, "L": -0.07}           # sideways shift (towards our own midline is +)
var curl := {"R": 1.0, "L": 0.8}
var roll := {"R": 1.4, "L": -1.4}                # turns the palm sideways so the fingers meet the rim                # how tight each hand closes
var _action_l := 0
var _spine_rest := Quaternion.IDENTITY
var _seed := randf() * 20.0
var tile_radius := 0.028    # how big a ball the fingers wrap when carrying a tile
var _lean := 0.0             # 0..1: how far the body leans into a move (reach, place a tile)
var _lean_to := 0.0
var _lean_yaw := 0.0
var _fid_on := false
var _drift_w := {"L": 0.0, "R": 0.0}
var _react := ""
var _react_t := 0.0
var _react_len := 1.0
var _pinch_w := {"L": 0.0, "R": 0.0}   # pinch grip from the engine clip dom_pinch_R/L, blended in while a tile is carried
var _pinch_to := {"L": 0.0, "R": 0.0}
var _pinch_off := {"L": Vector3.ZERO, "R": Vector3.ZERO}
var _sp_id := -2
var _spine_on := false
var head_base := Quaternion.IDENTITY
# --- face: blink, expressions, talking, where the eyes (head) are pointing ---
var _faces := []                 # [MeshInstance3D, {shape name -> index}]
var _fv := {}                    # current blend shape values
var _ft := {}                    # wanted values
var _blink_in := 2.5
var _blink_p := -1.0
var _talk := 0.0                 # seconds of speech left
var _mood_left := 0.0
var _gaze_yaw := 0.0
var _gaze_pitch := 0.0
var _gaze_to := Vector2.ZERO
var _glance_in := 4.0
var _glance_left := 0.0
var chatter := false             # background customers: talk now and then
const MOODS := {
	"neutral": {},
	"smile": {"Smile": 0.7, "BrowUp": 0.15},
	"smug": {"Smile": 0.5, "BrowUp": 0.35},
	"angry": {"Angry": 0.95, "BrowUp": 0.0},
	"sad": {"Sad": 0.85},
	"nervous": {"BrowUp": 0.55, "Sad": 0.35, "Smile": 0.1},
	"surprised": {"BrowUp": 1.0, "MouthOpen": 0.35},
	"laugh": {"Smile": 0.95, "BrowUp": 0.25, "MouthOpen": 0.4},
}
var mood := "neutral"
var clock := 0.0
var first_person := false   # our own body: head hidden, no cap
var _base := {}             # arm bone -> pose before IK
var _hand := {}             # side -> current wrist target
var _rest := {}             # side -> resting wrist target
var _pole := {}
var _tween: Tween
var _action := 0
var cap_color := Color(0.05, 0.05, 0.06)
var cap_style := "taqiyah"   # taqiyah, fez, flat, knit, none
var cap_fabric := ""
var hide_surface := -1      # generator hat/band prim we replace with our own caps
var colours: Array = []     # explicit tint for surfaces 1, 2, 3
var fabrics: Array = []      # fabric ids for surfaces 1, 2, 3 (shirt, trousers, ...)

## Entering the cafe: walk from the door, stand beside the chair, sit down.
signal footstep
signal sat
const LIST := ["upperleg01L", "upperleg01R", "lowerleg01L", "lowerleg01R", "footL", "footR",
	"spine03", "neck01", "upperarm01L", "upperarm01R", "lowerarm01L", "lowerarm01R", "wristL", "wristR"]
const SPEED := 1.05      # metres per second
const STRIDE := 0.7      # metres per step
const LEG := 0.846
var seated := true
var entry: Array = []    # world points, door first, ending before the chair
var side_x := -0.6       # which side of the chair they step in from (local x)
var _stand := {}
var _sit := {}
var _sit_off := Vector3.ZERO
var _sit_head := Quaternion.IDENTITY
var _walk_head := Quaternion.IDENTITY
var _phase := 0.0
var _last_step := 0
var _glow: OmniLight3D
var standing := false       # staff: stays on their feet (owner / waiter)
var cloth_tint := Color.WHITE
var carrying := false      # waiter holding a tray
var tray: Node3D
var busy := false          # walking or serving: idle animation stays off
var home_yaw := 0.0

func setup(scene: PackedScene, cap: Color) -> void:
	cap_color = cap
	model = scene.instantiate()
	add_child(model)
	skel = model.find_children("*", "Skeleton3D", true, false)[0]
	clock = randf() * 20.0

func _ready() -> void:
	_dress()
	_mend_clothes()
	_find_faces()
	_blink_in = randf_range(1.0, 5.0)
	_glance_in = randf_range(2.0, 7.0)
	_stand = _grab()
	if standing:
		_ready_standing()
		return
	for s in ["L", "R"]:
		var side := 1.0 if _pos("upperleg01" + s).x > 0 else -1.0
		_aim("upperleg01" + s, "lowerleg01" + s, Vector3(side * 0.16, 0.02, 1.0))
		_aim("lowerleg01" + s, "foot" + s, Vector3(0, -1.0, 0.08))
	# lean in a little, then look up again
	_aim("spine03", "neck01", Vector3(0, 1.0, 0.16))
	_aim("neck01", "head", Vector3(0, 1.0, 0.05))
	_spine_rest = skel.get_bone_pose_rotation(_bone("spine03"))
	# put the model so the hips sit on the chair
	var hips := (_pos("upperleg01L") + _pos("upperleg01R")) * 0.5
	model.position += HIP - hips
	for s in ["L", "R"]:
		var side := 1.0 if _pos("upperarm01" + s).x > 0 else -1.0
		for part in ["upperarm01", "lowerarm01", "wrist"]:
			_base[part + s] = skel.get_bone_pose_rotation(_bone(part + s))
		_rest[s] = Vector3(side * 0.19, 0.775, 0.34) if s == "R" else Vector3(side * 0.145, 0.775, 0.265)
		_pole[s] = Vector3(side * 0.8, -0.5, -0.3)
		_solve(_rest[s], s)
	_sit = _grab()
	_sit_off = model.position
	head = _bone("head")
	if head < 0:
		return
	if first_person:
		skel.set_bone_pose_scale(head, Vector3.ONE * 0.001)
		head = -1
		return
	_wear_cap()
	# the standing model looks a bit upward: tip the chin down toward the table
	_walk_head = Quaternion(Vector3.RIGHT, 0.1) * skel.get_bone_pose_rotation(head)
	head_base = Quaternion(Vector3.RIGHT, 0.34) * skel.get_bone_pose_rotation(head)
	_sit_head = head_base
	skel.set_bone_pose_rotation(head, head_base)
	# soft face light so the player is readable in the dark cafe (follows them in)
	_glow = OmniLight3D.new()
	_glow.position = Vector3(0, 1.85, 0.45)
	_glow.omni_range = 1.1
	_glow.light_energy = 0.35
	_glow.light_color = Color(1.0, 0.82, 0.62)
	_glow.light_specular = 0.1
	model.add_child(_glow)

## Soft felt cap (shanna / taqiya), fitted to the top of the skull.
func _wear_cap() -> void:
	var top := -INF
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if not (mi.mesh is ArrayMesh):
			continue
		var box := mi.get_aabb()
		top = maxf(top, box.position.y + box.size.y)
	var head_rest := skel.get_bone_global_rest(head)
	var rise := top - head_rest.origin.y
	if cap_style == "none":
		return
	var mesh: Mesh
	var sc := Vector3(1.0, 1.0, 1.12)
	var lift := 0.0
	match cap_style:
		"fez":
			var c := CylinderMesh.new()
			c.top_radius = 0.066
			c.bottom_radius = 0.083
			c.height = 0.105
			mesh = c
			lift = 0.04
			sc = Vector3(1.0, 1.0, 1.1)
		"flat":
			var h := SphereMesh.new()
			h.radius = 0.108
			h.height = 0.1
			h.is_hemisphere = true
			mesh = h
			sc = Vector3(1.0, 0.55, 1.2)
			lift = 0.004
		"knit":
			var h2 := SphereMesh.new()
			h2.radius = 0.097
			h2.height = 0.13
			h2.is_hemisphere = true
			mesh = h2
			sc = Vector3(1.0, 1.1, 1.1)
			lift = -0.004
		_:
			var h3 := SphereMesh.new()
			h3.radius = 0.092
			h3.height = 0.088
			h3.is_hemisphere = true
			mesh = h3
	var mat := StandardMaterial3D.new()
	mat.albedo_color = cap_color
	mat.roughness = 1.0
	if cap_fabric != "":
		mat.albedo_color = cap_color
		mat.albedo_texture = fabric_tex(cap_fabric, "c")
		mat.normal_enabled = true
		mat.normal_texture = fabric_tex(cap_fabric, "n")
		mat.uv1_scale = Vector3.ONE * 3.0
	var cap := MeshInstance3D.new()
	cap.mesh = mesh
	cap.material_override = mat
	var holder := BoneAttachment3D.new()
	holder.bone_name = skel.get_bone_name(head)
	skel.add_child(holder)
	holder.add_child(cap)
	var wanted := Transform3D(Basis.IDENTITY, head_rest.origin + Vector3(0, rise - 0.078 + lift, 0.012))
	var local := head_rest.affine_inverse() * wanted
	cap.transform = Transform3D(local.basis * Basis.from_scale(sc), local.origin)
	var extra := MeshInstance3D.new()
	if cap_style == "fez":
		var cm := CylinderMesh.new()
		cm.top_radius = 0.003
		cm.bottom_radius = 0.003
		cm.height = 0.1
		extra.mesh = cm
		var cmat := StandardMaterial3D.new()
		cmat.albedo_color = Color(0.02, 0.02, 0.02)
		extra.material_override = cmat
		extra.position = Vector3(0.0, 0.0, -0.09)
		extra.rotation.x = 0.3
		cap.add_child(extra)
	elif cap_style == "flat":
		var bm := BoxMesh.new()
		bm.size = Vector3(0.15, 0.008, 0.07)
		extra.mesh = bm
		extra.material_override = mat
		extra.position = Vector3(0.0, 0.0, 0.1)
		extra.scale = Vector3(1.0, 1.0 / 0.55, 0.85)
		cap.add_child(extra)

func _process(delta: float) -> void:
	clock += delta
	if tray and tray.visible and not _walking:
		_spd = 0.0
		_tray_step(delta, 0.0, 0.0)
	if standing and not busy:
		_idle_bar()
	_lean = lerpf(_lean, _lean_to, 1.0 - exp(-delta * 5.0))
	_react_t += delta
	# seated body language comes from clips authored in the Sabak engine (DomClips); gaze and drinking stay as targets
	var d := {}
	if not standing:
		DomClips.sample("dom_idle", fposmod(clock + _seed * 0.7, DomClips.length("dom_idle")), d)
		var hs := hand_side()
		DomClips.sample("dom_lean", 1.0, d, _lean)
		DomClips.sample("dom_drop_" + hs, 1.0, d, _lean)
		DomClips.sample("dom_turn_pos" if _lean_yaw > 0.0 else "dom_turn_neg", 1.0, d, clampf(absf(_lean_yaw) / 0.2, 0.0, 1.0) * _lean)
		if _react != "" and _react_t < _react_len:
			var rc := "dom_" + _react
			DomClips.sample(rc, _react_t / _react_len * DomClips.length(rc), d)
	if head >= 0:
		var wander := 0.0 if not standing else sin(clock * 0.45) * 0.12 + sin(clock * 1.3) * 0.03
		var turn := Quaternion(Vector3.UP, wander + _gaze_yaw * 0.7)
		var tip := Quaternion(Vector3.RIGHT, -0.34 * _drink - _gaze_pitch * 0.8)
		skel.set_bone_pose_rotation(head, tip * turn * head_base * (d.get("head", Quaternion.IDENTITY) as Quaternion))
	if not standing:
		if _sp_id == -2:
			_sp_id = _bone("spine03")
		if _sp_id >= 0:
			var sq: Quaternion = d.get("spine03", Quaternion.IDENTITY)
			skel.set_bone_pose_rotation(_sp_id, Quaternion(Vector3.RIGHT, -0.07 * _drink) * _spine_rest * sq)
		for bn in d:
			if bn == "head" or bn == "spine03":
				continue
			var bi := skel.find_bone(bn)
			if bi >= 0:
				skel.set_bone_pose_rotation(bi, skel.get_bone_rest(bi).basis.get_rotation_quaternion() * (d[bn] as Quaternion))
		_spine_on = _drink > 0.001
		_idle_hands(delta)
	for ps in ["L", "R"]:
		_pinch_w[ps] = move_toward(_pinch_w[ps], _pinch_to[ps], delta * 5.0)
	_update_grip(delta)
	_relax_fingers()
	_update_face(delta)
	return

## Is this hand free to wander a little around its resting spot?
func _hand_free(s: String) -> bool:
	if _gon[s] or _grip_to[s] > 0.0 or busy:
		return false
	if s == off_side() and _fid_on:
		return false
	var tw: Tween = _tween if s == hand_side() else _tween_l
	if tw != null and tw.is_valid() and tw.is_running():
		return false
	var h: Vector3 = _hand.get(s, Vector3.INF)
	return h.is_finite() and h.distance_to(_rest[s]) < 0.03

## A resting hand is never perfectly still: it creeps and shifts, each hand on its own rhythm.
func _idle_hands(delta: float) -> void:
	if _rest.is_empty():
		return
	for s in ["L", "R"]:
		if not _hand_free(s):
			_drift_w[s] = 0.0
			continue
		_drift_w[s] = minf(1.0, _drift_w[s] + delta * 1.2)
		var t := clock + _seed + (0.0 if s == "L" else 4.1)
		var d := Vector3(sin(t * 0.53) * 0.009 + sin(t * 1.3) * 0.003, sin(t * 0.77) * 0.002, sin(t * 0.41 + 1.0) * 0.011 + sin(t * 0.9) * 0.003)
		_solve(_rest[s] + d * _drift_w[s], s)

## Fingers are never straight or splayed: a loose, uneven curl (little finger most), breathing slightly.
const RELAX := [0.14, 0.22, 0.3, 0.38, 0.46]

func _relax_fingers() -> void:
	if standing or _rest.is_empty():
		return
	for s in ["L", "R"]:
		var fg := _fg_setup(s)
		if fg.is_empty():
			continue
		for f in 5:
			var rl: float = RELAX[f] * (1.0 + 0.18 * sin(clock * 0.6 + f * 1.3 + _seed + (0.0 if s == "L" else 2.0)))
			var c: float = maxf(_curl_now[s][f], rl)
			for j in 3:
				var id: int = fg.ids[f][j]
				skel.set_bone_pose_rotation(id, (fg.base[id] as Quaternion) * Quaternion(fg.axis[f][j], CURL_MAX[f][j] * c))
		if _pinch_w[s] > 0.001:
			var pd := {}
			DomClips.sample("dom_pinch_" + s, 1.0, pd, _pinch_w[s])
			for bn in pd:
				var pid := skel.find_bone(bn)
				if pid >= 0 and (fg.base as Dictionary).has(pid):
					skel.set_bone_pose_rotation(pid, (fg.base[pid] as Quaternion) * (pd[bn] as Quaternion))

func _find_faces() -> void:
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if not (mi.mesh is ArrayMesh):
			continue
		if mi.mesh == null or mi.mesh.get_blend_shape_count() == 0:
			continue
		var d := {}
		for i in mi.mesh.get_blend_shape_count():
			d[str(mi.mesh.get_blend_shape_name(i))] = i
		_faces.append([mi, d])

## Show a mood for a few seconds ("nervous", "angry", "smile", "sad", "surprised", "smug").
func express(m: String, seconds := 2.5) -> void:
	mood = m
	_mood_left = seconds

## A body reaction to what just happened at the table: "laugh", "groan" (shake the head) or "nod".
func react(kind: String, seconds := 1.6) -> void:
	if first_person or standing:
		return
	_react = kind
	_react_t = 0.0
	_react_len = seconds
	match kind:
		"laugh":
			express("laugh", seconds + 0.6)
			talk(seconds * 0.7)
		"groan":
			express("sad", seconds + 0.8)
		"nod":
			express("smile", seconds + 0.4)

## Move the mouth as if talking for this many seconds.
func talk(seconds: float) -> void:
	_talk = maxf(_talk, seconds)

## Turn the head (eyes) towards a world position for a moment.
func look_at_world(world: Vector3, seconds := 1.5) -> void:
	var d := to_local(world) - Vector3(0, 1.45, 0)
	_gaze_to = Vector2(clampf(atan2(d.x, d.z), -0.9, 0.9), clampf(atan2(d.y, Vector2(d.x, d.z).length()), -0.35, 0.35))
	_glance_left = seconds

func _set_shape(n: String, v: float) -> void:
	_ft[n] = v

func _update_face(delta: float) -> void:
	if _faces.is_empty():
		return
	# mood
	if _mood_left > 0.0:
		_mood_left -= delta
		if _mood_left <= 0.0:
			mood = "neutral"
	var want := {"Smile": 0.0, "BrowUp": 0.0, "Angry": 0.0, "Sad": 0.0, "MouthOpen": 0.0, "Blink": 0.0,
		"vOpen": 0.0, "vWide": 0.0, "vPucker": 0.0}
	want["Smile"] = 0.06 + 0.05 * sin(clock * 0.31)   # never a dead mask
	for k in MOODS[mood]:
		want[k] = MOODS[mood][k]
	# nervous people blink more
	var gap := 1.0 if mood == "nervous" else 3.2
	_blink_in -= delta
	if _blink_in <= 0.0 and _blink_p < 0.0:
		_blink_p = 0.0
		_blink_in = randf_range(gap * 0.6, gap * 1.8)
	if _blink_p >= 0.0:
		_blink_p += delta / 0.16
		want["Blink"] = sin(clampf(_blink_p, 0.0, 1.0) * PI)
		if _blink_p >= 1.0:
			_blink_p = -1.0
	# talking
	if chatter and _talk <= 0.0 and randf() < delta * 0.08:
		if randf() < 0.5:
			gesture()
		_talk = randf_range(0.8, 3.0)
	if _talk > 0.0:
		_talk -= delta
		var a := 0.5 + 0.5 * sin(clock * 13.0 + sin(clock * 5.0) * 2.0)
		a *= 0.55 + 0.45 * sin(clock * 3.1) * sin(clock * 3.1)
		want["MouthOpen"] = maxf(want["MouthOpen"], a * 0.6)
		want["vOpen"] = a * 0.5
		want["vWide"] = 0.4 * (0.5 + 0.5 * sin(clock * 7.3))
		want["vPucker"] = 0.3 * maxf(0.0, sin(clock * 4.1))
	# glances: now and then look at someone else; hold, then return
	_glance_in -= delta
	if _glance_in <= 0.0 and _glance_left <= 0.0:
		_gaze_to = Vector2(randf_range(-0.55, 0.55), randf_range(-0.12, 0.12))
		_glance_left = randf_range(0.8, 2.0)
		_glance_in = randf_range(3.0, 8.0)
	if _glance_left > 0.0:
		_glance_left -= delta
		if _glance_left <= 0.0:
			_gaze_to = Vector2.ZERO
	_gaze_yaw = lerpf(_gaze_yaw, _gaze_to.x, 1.0 - exp(-delta * 5.0))
	_gaze_pitch = lerpf(_gaze_pitch, _gaze_to.y, 1.0 - exp(-delta * 5.0))
	# apply with smoothing
	for f in _faces:
		var mi: MeshInstance3D = f[0]
		for n in want:
			if not f[1].has(n):
				continue
			var cur: float = _fv.get(n, 0.0)
			var rate := 22.0 if n == "Blink" else 9.0
			cur = lerpf(cur, want[n], 1.0 - exp(-delta * rate))
			_fv[n] = cur
			mi.set_blend_shape_value(f[1][n], cur)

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
	var d := clampf(to.length(), absf(l1 - l2) + 0.01, (l1 + l2) * 0.965)
	var dir := to.normalized()
	var x := (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
	var h := sqrt(maxf(l1 * l1 - x * x, 0.0))
	var side := (pole - dir * pole.dot(dir)).normalized()
	var elbow := a + dir * x + side * h
	_aim("upperarm01" + s, "lowerarm01" + s, elbow - a)
	_aim("lowerarm01" + s, "wrist" + s, a + dir * d - _pos("lowerarm01" + s))
	# the wrist curls up toward the face as the cup nears the mouth
	var dk := _drink if s == hand_side() else 0.0
	_aim("wrist" + s, "finger3-1" + s, Vector3(0, -0.12 + dk * 1.1, 1.0 - dk * 0.5))
	if absf(roll[s]) > 0.001 and _grip_to[s] > 0.0:
		var w := _bone("wrist" + s)
		var c := _bone("finger3-1" + s)
		if w >= 0 and c >= 0:
			var g := skel.get_bone_global_pose(w)
			var axis := (g.basis.inverse() * (skel.get_bone_global_pose(c).origin - g.origin)).normalized()
			skel.set_bone_pose_rotation(w, skel.get_bone_pose_rotation(w) * Quaternion(axis, roll[s]))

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

func hand_rest_world() -> Vector3:
	return to_global(_rest[hand_side()])

## Glide the hand to a world position (used when picking up a cup).
func hand_to(world: Vector3, time: float) -> void:
	_action += 1
	await _glide(to_local(world), time, _action)

## Hold the hand at a world position this frame (follows a moving cup).
## Where the wrist goes so the fingers wrap around something at `local`.
func _wrist_for(local: Vector3, s: String) -> Vector3:
	var dk := _drink if s == hand_side() else 0.0
	var dir := Vector3(0, -0.12 + dk * 1.1, 1.0 - dk * 0.5).normalized()
	var mid := -1.0 if _rest[s].x > 0 else 1.0
	return local - dir * hold_back[s] + Vector3(mid * hold_side[s], hold_lift[s], 0)

func wrist_for_world(world: Vector3, s: String) -> Vector3:
	return to_global(_wrist_for(to_local(world), s))

## Returns how far (world) the hand ended up from the wanted spot, so the held thing can follow it.
func hand_hold(world: Vector3, radius := 0.04) -> Vector3:
	_action += 1
	_grip_to["R"] = 1.0
	if _tween:
		_tween.kill()
	return global_transform.basis * _grab_at(to_local(world), radius, hand_side())

func hand_release() -> void:
	_action += 1
	_grip_to["R"] = 0.0
	_gon["R"] = false
	_drink = 0.0
	await _glide(_rest[hand_side()], 0.3, _action)

## The other hand (holds the saucer while the right hand drinks).
## World direction pointing out to the given side of the body (right hand: our right).
func side_dir(s: String) -> Vector3:
	return global_transform.basis.x.normalized() * (1.0 if _rest[s].x > 0 else -1.0)

func off_side() -> String:
	return "L" if hand_side() == "R" else "R"

func hand_to_l(world: Vector3, time: float) -> void:
	_action_l += 1
	var mine := _action_l
	var s := off_side()
	if _tween_l:
		_tween_l.kill()
	var from: Vector3 = _hand[s]
	var to := to_local(world)
	_tween_l = create_tween()
	_tween_l.tween_method(func(k: float): _solve(from.lerp(to, k), s), 0.0, 1.0, time) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await get_tree().create_timer(time + 0.02).timeout

func hand_hold_l(world: Vector3, radius := 0.062) -> Vector3:
	_action_l += 1
	_grip_to[off_side()] = 1.0
	if _tween_l:
		_tween_l.kill()
	return global_transform.basis * _grab_at(to_local(world), radius, off_side())

func hand_release_l() -> void:
	_grip_to[off_side()] = 0.0
	_gon[off_side()] = false
	var s := off_side()
	if _tween_l:
		_tween_l.kill()
	var from: Vector3 = _hand[s]
	var to: Vector3 = _rest[s]
	_tween_l = create_tween()
	_tween_l.tween_method(func(k: float): _solve(from.lerp(to, k), s), 0.0, 1.0, 0.3) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await get_tree().create_timer(0.32).timeout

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
	_lean_yaw = clampf(atan2(local.x, maxf(local.z, 0.25)) * 0.3, -0.2, 0.2)
	_lean_to = 0.8
	await _glide(local.lerp(_rest[s], 0.35) + Vector3(0, 0.2, 0), 0.22, mine)
	await _glide(local, 0.11, mine, Tween.EASE_IN)
	hit.call()
	await get_tree().create_timer(0.1).timeout
	_lean_to = 0.0
	await _glide(_rest[s], 0.3, mine)

## Carries a tile in the fingers, sets it down and lets go a hair above the felt.
## `spot` is where the tile's centre ends up (world), `yaw` its final turn.
func place_tile(tile: Node3D, spot: Vector3, hit: Callable, yaw: float) -> void:
	_action += 1
	var mine := _action
	var s := hand_side()
	var a := tile.global_position
	var above := spot + Vector3(0, 0.035, 0)
	var m := a.lerp(above, 0.5) + Vector3(0, 0.2, 0)
	var yaw0 := tile.rotation.y
	var lp := to_local(spot)
	_lean_yaw = clampf(atan2(lp.x, maxf(lp.z, 0.25)) * 0.35, -0.2, 0.2)
	_lean_to = 1.0
	var ok: bool = await _run(0.4, mine, func(k: float):
		var q := (1.0 - k) * (1.0 - k) * a + 2.0 * (1.0 - k) * k * m + k * k * above
		tile.global_position = q
		# held by one end: the tile points the way the fingers point, and turns to its final angle at the end
		var carry := _finger_yaw(s, yaw)
		var t0 := minf(1.0, k * 3.0)
		var t1 := clampf((k - 0.65) / 0.35, 0.0, 1.0)
		tile.rotation.y = lerp_angle(lerp_angle(yaw0, carry, t0), yaw, t1)
		var along := Vector3(cos(tile.rotation.y), 0, -sin(tile.rotation.y)) * 0.03 * (1.0 - t1)
		tile.global_position += _pinch_keep(tile.global_position - along, s)
		look_at_world(tile.global_position, 0.35))
	if not ok:
		_lean_to = 0.0
		_pinch_to[s] = 0.0
		return
	_grip_to["R"] = 0.0
	_gon["R"] = false
	_pinch_to[s] = 0.0
	var tw := tile.create_tween()
	tw.tween_property(tile, "global_position", spot, 0.06).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	await tw.finished
	hit.call()
	look_at_world(spot, 0.9)
	await get_tree().create_timer(0.08).timeout
	# let go and lift the hand away in a small arc, not a straight slide
	await _glide(lp.lerp(_rest[s], 0.3) + Vector3(0, 0.05, 0), 0.14, mine)
	_lean_to = 0.0
	await _glide(_rest[s], 0.32, mine)

## Yaw that lays a tile's long axis along the fingers (either end first: whichever is closer to `near`).
func _finger_yaw(s: String, near: float) -> float:
	var fg := _fg_setup(s)
	if fg.is_empty():
		return near
	var wp := skel.get_bone_global_pose(_bone("wrist" + s)).origin
	var kp := skel.get_bone_global_pose(fg.ids[2][0]).origin
	var d: Vector3 = global_transform.basis * (_to_me().basis * (kp - wp))
	if Vector2(d.x, d.z).length() < 0.001:
		return near
	var y := atan2(-d.z, d.x)
	if absf(angle_difference(y, near)) > PI * 0.5:
		y += PI
	return y

## Fingertip position (me-space) for finger f when the engine's clip deltas `deltas` are applied on top of the base finger pose.
func _tip_pose(s: String, f: int, deltas: Dictionary) -> Vector3:
	var fg: Dictionary = _fg[s]
	var cur := skel.get_bone_global_pose(skel.get_bone_parent(fg.ids[f][0]))
	for j in 3:
		var id: int = fg.ids[f][j]
		var q: Quaternion = fg.base[id]
		var nm := skel.get_bone_name(id)
		if deltas.has(nm):
			q = q * (deltas[nm] as Quaternion)
		cur = cur * Transform3D(Basis(q) * Basis.from_scale(skel.get_bone_pose_scale(id)), skel.get_bone_pose_position(id))
	return _to_me() * (cur * (fg.tip[f] as Vector3))

## Carry a tile in a pinch (thumb against index and middle finger, the pose comes from the engine clip dom_pinch_*).
## The hand is placed so that the pinch point sits on `world`; returns how far the pinch point still is from it.
func _pinch_keep(world: Vector3, s: String) -> Vector3:
	var fg := _fg_setup(s)
	if fg.is_empty():
		return _hold_keep(world, 0.028, 0.42)
	_pinch_to[s] = 1.0
	_grip_to[s] = 1.0
	var local := to_local(world)
	var req: Vector3 = local - (_pinch_off[s] as Vector3)
	_grab_at(req, 0.03, s)
	var pd := {}
	DomClips.sample("dom_pinch_" + s, 1.0, pd, maxf(_pinch_w[s], 0.6))
	var mid := (_tip_pose(s, 0, pd) + _tip_pose(s, 1, pd)) * 0.5
	_pinch_off[s] = (_pinch_off[s] as Vector3).lerp(mid - req, 0.5)
	return global_transform.basis * (mid - local)

## Like hand_hold but does not cancel the move that is calling it.
func _hold_keep(world: Vector3, radius: float, min_curl := 0.0) -> Vector3:
	_grip_to["R"] = 1.0
	return global_transform.basis * _grab_at(to_local(world), radius, hand_side(), min_curl)

## Nerves: the free hand drums the table and rubs, for `seconds`.
func fidget(seconds: float) -> void:
	if standing or busy or _gon[off_side()]:
		return
	_action_l += 1
	var mine := _action_l
	var s := off_side()
	var base: Vector3 = _rest[s]
	var t := 0.0
	_fid_on = true
	while t < seconds and mine == _action_l:
		await get_tree().process_frame
		t += get_process_delta_time()
		var fade := minf(1.0, minf(t / 0.3, (seconds - t) / 0.4 + 0.0))
		var tap := maxf(0.0, sin(t * 14.0)) * 0.04
		var rub := Vector3(sin(t * 3.1) * 0.035, 0.0, cos(t * 2.3) * 0.03)
		_solve(base + (rub + Vector3(0, tap, 0)) * maxf(fade, 0.0), s)
	if mine == _action_l:
		_solve(base, s)
		_fid_on = false

## Talking with the hand: lifts, makes two small beats, drops back.
func gesture() -> void:
	if busy or standing or _gon[hand_side()]:
		return
	_action += 1
	var mine := _action
	var r: Vector3 = _rest[hand_side()]
	var up := r + Vector3(randf_range(-0.04, 0.04), 0.13, randf_range(0.02, 0.09))
	await _glide(up, 0.3, mine)
	for i in 2:
		await _glide(up + Vector3(0.03 * (1.0 if i == 0 else -1.0), 0.03, 0.0), 0.18, mine)
	await _glide(r, 0.35, mine)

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
static var _fab_cache := {}

static func fabric_tex(id: String, kind: String) -> Texture2D:
	var key := id + kind
	if not _fab_cache.has(key):
		_fab_cache[key] = load("res://assets/fabric/%s_%s.jpg" % [id, kind])
	return _fab_cache[key]

## The generator cuts sleeves and shirt hems raggedly. Hem the sleeves with a
## cuff and close the waist with a band, sized from the actual mesh.
func _mend_clothes() -> void:
	var shirt: MeshInstance3D = null
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if not (mi.mesh is ArrayMesh):
			continue
		if mi.mesh.get_surface_count() >= 3 and mi.mesh.get_surface_count() < 30:
			shirt = mi
			break
	if shirt == null:
		return
	var to_skel := skel.global_transform.affine_inverse() * shirt.global_transform
	var sv: PackedVector3Array = shirt.mesh.surface_get_arrays(1)[Mesh.ARRAY_VERTEX]
	var tv: PackedVector3Array = shirt.mesh.surface_get_arrays(2)[Mesh.ARRAY_VERTEX]
	var shirt_mat := shirt.get_surface_override_material(1)
	var trou_mat := shirt.get_surface_override_material(2)
	# sleeves: cut them cleanly at one plane across the arm. The cut is done in the material (vertex alpha + scissor), so the
	# hem is a straight line however the mesh edge was torn.
	var cuts := []   # [origin, axis, t_cut] in skeleton space
	for s in ["L", "R"]:
		var ia := _bone("upperarm01" + s)
		var ib := _bone("lowerarm01" + s)
		if ia < 0 or ib < 0:
			continue
		var a := skel.get_bone_global_rest(ia).origin
		var ax := skel.get_bone_global_rest(ib).origin - a
		var len := ax.length()
		ax /= len
		var tmax := -1.0
		for v in sv:
			var r := (to_skel * v) - a
			var t := r.dot(ax)
			if t > 0.03 and t < len * 1.05 and (r - ax * t).length() < 0.1:
				tmax = maxf(tmax, t)
		if tmax > 0.0:
			cuts.append([a, ax, tmax - 0.012, tmax - 0.16])
	if not cuts.is_empty() and shirt_mat is StandardMaterial3D:
		var old := shirt.mesh as ArrayMesh
		var nm := ArrayMesh.new()
		for bsi in old.get_blend_shape_count():
			nm.add_blend_shape(old.get_blend_shape_name(bsi))
		nm.blend_shape_mode = old.blend_shape_mode
		for i in old.get_surface_count():
			var arr := old.surface_get_arrays(i)
			if i == 1:
				var vv: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var cols := PackedColorArray()
				cols.resize(vv.size())
				for k in vv.size():
					var al := 1.0
					var pk := to_skel * vv[k]
					for c in cuts:
						var r: Vector3 = pk - (c[0] as Vector3)
						var t: float = r.dot(c[1] as Vector3)
						if t > (c[3] as float) and (r - (c[1] as Vector3) * t).length() < 0.12:
							al = minf(al, clampf(0.5 + ((c[2] as float) - t) * 2.0, 0.0, 1.0))
					cols[k] = Color(1, 1, 1, al)
				arr[Mesh.ARRAY_COLOR] = cols
			nm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, old.surface_get_blend_shape_arrays(i))
			nm.surface_set_material(i, old.surface_get_material(i))
		shirt.mesh = nm
		var sm := (shirt_mat as StandardMaterial3D).duplicate() as StandardMaterial3D
		sm.vertex_color_use_as_albedo = true
		sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		sm.alpha_scissor_threshold = 0.5
		sm.cull_mode = BaseMaterial3D.CULL_DISABLED
		shirt.set_surface_override_material(1, sm)
		shirt_mat = sm
	# waist band over the ragged hem
	var top := -9.0
	for v in tv:
		top = maxf(top, (to_skel * v).y)
	var mn := Vector3(9, 9, 9)
	var mx := Vector3(-9, -9, -9)
	for v in tv:
		var p := to_skel * v
		if p.y > top - 0.06:
			mn = mn.min(p)
			mx = mx.max(p)
	var ib2 := _bone("spine01")
	if ib2 < 0:
		ib2 = _bone("root")
	if ib2 < 0:
		return
	var centre := (mn + mx) * 0.5
	var rest2 := skel.get_bone_global_rest(ib2)
	var ring := MeshInstance3D.new()
	var rm := CylinderMesh.new()
	rm.top_radius = 0.5
	rm.bottom_radius = 0.5
	rm.height = 0.14
	rm.radial_segments = 28
	rm.rings = 1
	ring.mesh = rm
	ring.material_override = trou_mat
	var rx := (mx.x - mn.x) * 0.5 + 0.006
	var rz := (mx.z - mn.z) * 0.5 + 0.006
	var loc := rest2.affine_inverse()
	ring.transform = Transform3D(loc.basis * Basis.from_scale(Vector3(rx * 2.0, 1.0, rz * 2.0)), loc * Vector3(centre.x, top + 0.02, centre.z))
	var belt := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.5
	bm.bottom_radius = 0.5
	bm.height = 0.032
	bm.radial_segments = 28
	bm.rings = 1
	belt.mesh = bm
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.09, 0.05, 0.03)
	bmat.roughness = 0.5
	belt.material_override = bmat
	belt.transform = Transform3D(loc.basis * Basis.from_scale(Vector3((rx + 0.006) * 2.0, 1.0, (rz + 0.006) * 2.0)), loc * Vector3(centre.x, top - 0.012, centre.z))
	var att2 := BoneAttachment3D.new()
	att2.bone_name = skel.get_bone_name(ib2)
	skel.add_child(att2)
	att2.add_child(ring)
	att2.add_child(belt)

func _dress() -> void:
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if not (mi.mesh is ArrayMesh):
			continue
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i) as BaseMaterial3D
			if src == null:
				continue
			if i >= 4 and i != hide_surface:
				continue
			var m := src.duplicate() as BaseMaterial3D
			var is_skin := i == 0
			var fab := ""
			if not is_skin and i - 1 < fabrics.size():
				fab = fabrics[i - 1]
			if not is_skin:
				m.albedo_color = src.albedo_color * cloth_tint
			if fab != "":
				# a real woven cloth: its own colour, lightly tinted by the garment colour
				m.albedo_color = colours[i - 1] if i - 1 < colours.size() else src.albedo_color * cloth_tint
				m.albedo_texture = fabric_tex(fab, "c")
				m.normal_enabled = true
				m.normal_texture = fabric_tex(fab, "n")
				m.normal_scale = 0.8
				m.roughness = 0.9
				m.uv1_scale = Vector3.ONE * 5.0
			else:
				m.albedo_texture = SKIN_C if is_skin else CLOTH_C
				m.normal_enabled = true
				m.normal_texture = SKIN_N if is_skin else CLOTH_N
				m.normal_scale = 0.12 if is_skin else 0.3
				m.roughness = 0.58 if is_skin else 0.95
				m.uv1_scale = Vector3.ONE * (3.0 if is_skin else 7.0)
			if i == hide_surface:
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				m.albedo_color.a = 0.0
				pass
			mi.set_surface_override_material(i, m)

# ---------------------------------------------------------------- entering

func _grab() -> Dictionary:
	var d := {}
	for n in LIST:
		d[_bone(n)] = skel.get_bone_pose_rotation(_bone(n))
	return d

func _apply(from: Dictionary, to: Dictionary, k: float) -> void:
	for b in to:
		var q: Quaternion = from[b]
		skel.set_bone_pose_rotation(b, q.slerp(to[b], k))

## Same as _aim, but the direction is given in the walker's own frame.
func _aimm(bone: String, child: String, dir: Vector3) -> void:
	_aim(bone, child, model.basis * dir)

## Stand at the door, hidden, ready to walk in.
func prepare_entry() -> void:
	_action += 1
	seated = false
	visible = false
	_apply(_stand, _stand, 0.0)
	head_base = _walk_head
	if _glow:
		_glow.light_energy = 0.8
	var flat: Vector3 = entry[1] - entry[0]
	model.rotation.y = atan2(flat.x, flat.z) - rotation.y
	_place(entry[0], 0.0)

var _sway := Vector3.ZERO   # hip sway in model space
var _walking := false
var _spd := 0.0             # current walking speed, so we accelerate and brake

func _place(world: Vector3, drop: float) -> void:
	model.position = to_local(world) + Vector3(0, -drop, 0) + model.basis.orthonormalized() * _sway

## Leg, arm and body swing for one frame of the walk cycle. Returns how far
## the hips sink as the legs spread.
func _walk() -> float:
	if _mc != null:
		_mc_pose("walk_normal", _mc_t0 + fposmod(_phase / TAU, 1.0) * _mc_len)
		if carrying:
			for s in ["L", "R"]:
				var side := 1.0 if s == "L" else -1.0
				_reach(s, to_local(_tray_pt(s)), to_local(model.global_transform * Vector3(side * 0.35, -1.0, -0.45)))
		_sway = Vector3.ZERO
		return 0.0
	var spread := 0.0
	for s in ["L", "R"]:
		var side := 1.0 if s == "L" else -1.0
		var ph := _phase + (0.0 if s == "L" else PI)
		var a := sin(ph) * 0.4
		var flex := maxf(0.0, cos(ph)) * 0.8
		spread = maxf(spread, absf(a))
		_aimm("upperleg01" + s, "lowerleg01" + s, Vector3(side * 0.06, -cos(a), sin(a)))
		_aimm("lowerleg01" + s, "foot" + s, Vector3(side * 0.03, -cos(a - flex), sin(a - flex)))
		skel.set_bone_pose_rotation(_bone("foot" + s), Quaternion(Vector3.RIGHT, a - flex))
		if carrying:
			_reach(s, to_local(_tray_pt(s)), to_local(model.global_transform * Vector3(side * 0.35, -1.0, -0.45)))
			continue
		# arms swing against the legs, elbows a little bent
		var amp := clampf(_spd / SPEED, 0.0, 1.2)
		var c := -sin(ph) * 0.5 * amp
		var e := 0.25 + maxf(c, 0.0) * 0.6
		_aimm("upperarm01" + s, "lowerarm01" + s, Vector3(side * 0.15, -cos(c), sin(c)))
		_aimm("lowerarm01" + s, "wrist" + s, Vector3(side * 0.05, -cos(c + e), sin(c + e)))
	# the hips shift over the standing leg, the shoulders counter-twist,
	# the body leans into the pace and the head stays level
	var sp := clampf(_spd / SPEED, 0.0, 1.2)
	_sway = Vector3(-sin(_phase) * 0.022 * sp, 0.0, 0.0)
	_aimm("spine03", "neck01", Vector3(sin(_phase) * 0.05 * sp, 1.0, 0.04 + (-0.02 if carrying else 0.1) * sp))
	_aimm("neck01", "head", Vector3(-sin(_phase) * 0.03 * sp, 1.0, -0.03 * sp))
	return LEG * (1.0 - cos(spread)) * 1.0 + 0.006 * sp * (1.0 - cos(2.0 * _phase))

## Walk through world points (first one is where we already are).
func _walk_pts(pts: Array, mine: int) -> bool:
	var wp: Vector3 = pts[0]
	_spd = 0.0
	for i in range(1, pts.size()):
		var to: Vector3 = pts[i]
		var flat := Vector3(to.x - wp.x, 0, to.z - wp.z)
		if flat.length() < 0.001:
			continue
		var want := atan2(flat.x, flat.z) - rotation.y
		while true:
			await get_tree().process_frame
			if mine != _action:
				_walking = false
				return false
			var dt := minf(get_process_delta_time(), 0.1)
			var diff := absf(angle_difference(model.rotation.y, want))
			model.rotation.y = lerp_angle(model.rotation.y, want, minf(dt * 9.0, 1.0))
			var left := Vector3(to.x - wp.x, 0, to.z - wp.z).length()
			var goal := SPEED * clampf(1.25 - diff, 0.15, 1.0)
			if i == pts.size() - 1:
				goal = minf(goal, sqrt(2.0 * 1.4 * left) + 0.12)   # brake into the stop
			_spd = move_toward(_spd, goal, (2.0 if goal > _spd else 3.0) * dt)
			var step := minf(_spd * dt, left)
			_walking = true
			_tray_step(dt, (_spd - _spd_prev) / maxf(dt, 0.001), angle_difference(model.rotation.y, _yaw_prev) / maxf(dt, 0.001))
			_spd_prev = _spd
			_yaw_prev = model.rotation.y
			wp += flat.normalized() * step
			_phase += step * TAU / (_mc_dist if _mc != null else 2.0 * STRIDE)
			var n := int(floorf(_phase / PI))
			if n != _last_step:
				_last_step = n
				footstep.emit()
			_place(wp, _walk())
			if left - step < 0.002:
				break
	_spd = 0.0
	_spd_prev = 0.0
	_walking = false
	_sway = Vector3.ZERO
	return true

## Slow down, turn to `yaw` (world) and stand still.
func settle(yaw: float, mine: int) -> bool:
	var from := _grab()
	var yaw0 := model.rotation.y
	var want := yaw - rotation.y
	return await _run(0.35, mine, func(k: float):
		_apply(from, _stand, k)
		model.rotation.y = lerp_angle(yaw0, want, k))

## Staff: walk a route, stop facing `yaw`. True if it was not interrupted.
func walk_route(pts: Array, yaw: float) -> bool:
	_action += 1
	var mine := _action
	busy = true
	visible = true
	_place(pts[0], 0.0)
	var first := Vector3(pts[1].x - pts[0].x, 0, pts[1].z - pts[0].z)
	model.rotation.y = atan2(first.x, first.z) - rotation.y
	var ok: bool = await _walk_pts(pts, mine)
	if ok:
		ok = await settle(yaw, mine)
	if ok:
		busy = false
	return ok

## Where a hand rests under the tray (world position of the wrist).
func _tray_pt(s: String) -> Vector3:
	# left: the flat palm carries the tray from underneath, fingers spread
	# right: fingertips steady the rim
	var local := Vector3(0.0, -0.04, -0.085) if s == "L" else Vector3(-0.13, -0.02, -0.12)
	return tray.global_transform * local

## Both hands on the tray; the right one may be sent to `r_world` instead.
func hold_tray(r_world := Vector3.INF) -> void:
	# left palm open and slightly cupped, right fingers hooked over the rim
	# (or pinched when it is carrying a saucer or cup)
	_gon["L"] = true
	_curl_goal["L"] = [0.1, 0.14, 0.14, 0.12, 0.1]
	_gon["R"] = true
	_curl_goal["R"] = [0.3, 0.5, 0.5, 0.45, 0.35] if r_world == Vector3.INF else [0.5, 0.62, 0.55, 0.45, 0.4]
	for s in ["L", "R"]:
		var side := 1.0 if s == "L" else -1.0
		var w := _tray_pt(s)
		if s == "R" and r_world != Vector3.INF:
			w = r_world
		_reach(s, to_local(w), to_local(model.global_transform * Vector3(side * 0.35, -1.0, -0.45)))

## Right hand goes out to `goal` (or comes back to the tray) while the left keeps the tray.
func pose_serve(on: bool, goal := Vector3.INF) -> void:
	_action += 1
	var mine := _action
	busy = true
	var back := _tray_pt("R")
	await _run(0.3, mine, func(k: float):
		var f := k if on else 1.0 - k
		if goal != Vector3.INF:
			hold_tray(back.lerp(goal, f))
		else:
			hold_tray())

var _tt := Vector2.ZERO     # tray tilt (pitch, roll), sprung
var _tv := Vector2.ZERO
var _yaw_prev := 0.0
var _spd_prev := 0.0

## The tray is a spring-damper: pace changes, turns and each footfall push it,
## and the wrists have to soak it up.
func _tray_step(dt: float, accel: float, yawrate: float) -> void:
	if tray == null or not tray.visible or dt <= 0.0:
		return
	var sp := clampf(_spd / SPEED, 0.0, 1.2)
	var inp := Vector2(accel * 0.045 + sin(2.0 * _phase) * 0.012 * sp,
		clampf(yawrate * _spd, -3.0, 3.0) * 0.05 + sin(_phase) * 0.018 * sp)
	var steps := int(ceilf(dt / 0.008))
	var h := dt / steps
	for i in steps:
		_tv += (-110.0 * _tt - 11.0 * _tv + 110.0 * inp) * h
		_tt += _tv * h
	_tt = _tt.clampf(-0.14, 0.14)
	tray.rotation = Vector3(_tt.x, 0.0, _tt.y)
	tray.position = Vector3(0.1 - _tt.y * 0.06, 1.3 + sin(2.0 * _phase) * 0.004 * sp, 0.26 + _tt.x * 0.05)

func put_tray(on: bool) -> void:
	carrying = on
	if not on:
		_gon["L"] = false
		_gon["R"] = false
	if tray:
		tray.visible = on

# ---- motion capture (Sabak's BVH library, retargeted onto this rig and exported to assets/anims.glb)
var _mc: AnimationPlayer
var _mc_t0 := 1.0
var _mc_len := 1.0         # length of one walk cycle in the clip (seconds)
var _mc_dist := 1.4        # metres travelled in that cycle
var _mc_idle := "standing_still"

func _setup_mocap() -> void:
	var packed = load("res://assets/anims.glb")
	if packed == null:
		return
	var src: Node = packed.instantiate()
	var players := src.find_children("*", "AnimationPlayer", true, false)
	if players.is_empty():
		src.free()
		return
	var lib := AnimationLibrary.new()
	for n in (players[0] as AnimationPlayer).get_animation_list():
		lib.add_animation(n, (players[0] as AnimationPlayer).get_animation(n).duplicate())
	src.free()
	_mc = AnimationPlayer.new()
	add_child(_mc)
	_mc.root_node = _mc.get_path_to(model)
	_mc.add_animation_library("", lib)
	_mc.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	# one clean gait cycle from the middle of the walk: the first moment the pose repeats
	var w := lib.get_animation("walk_normal")
	var rots: Array[int] = []
	for i in w.get_track_count():
		if w.track_get_type(i) == Animation.TYPE_ROTATION_3D:
			rots.append(i)
	var root_i := w.find_track(NodePath("Skeleton3D:root"), Animation.TYPE_POSITION_3D)
	var best := 1e9
	_mc_t0 = 1.0
	for t0 in [1.0, 1.5, 2.0]:
		for k in range(24, 60):
			var t1: float = t0 + k / 30.0
			if t1 > w.length - 0.3:
				break
			var d := 0.0
			for i in rots:
				var a: Quaternion = w.rotation_track_interpolate(i, t0)
				var b: Quaternion = w.rotation_track_interpolate(i, t1)
				d += 1.0 - absf(a.dot(b))
			if d < best:
				best = d
				_mc_t0 = t0
				_mc_len = t1 - t0
	if root_i >= 0:
		var p0: Vector3 = w.position_track_interpolate(root_i, _mc_t0)
		var p1: Vector3 = w.position_track_interpolate(root_i, _mc_t0 + _mc_len)
		_mc_dist = maxf(0.6, Vector2(p1.x - p0.x, p1.z - p0.z).length())
	# we move the body ourselves: keep only the up-and-down of the hips
	for n in lib.get_animation_list():
		var a := lib.get_animation(n)
		for i in a.get_track_count():
			if a.track_get_type(i) == Animation.TYPE_POSITION_3D and a.track_get_key_count(i) > 0:
				var bi := skel.find_bone(String(a.track_get_path(i).get_subname(0)))
				var base := skel.get_bone_rest(bi).origin if bi >= 0 else Vector3.ZERO
				var mean := 0.0
				for k in a.track_get_key_count(i):
					mean += (a.track_get_key_value(i, k) as Vector3).y
				mean /= a.track_get_key_count(i)
				for k in a.track_get_key_count(i):
					var v: Vector3 = a.track_get_key_value(i, k)
					a.track_set_key_value(i, k, Vector3(base.x, base.y + (v.y - mean), base.z))

func _mc_pose(anim: String, t: float) -> void:
	if _mc == null:
		return
	if _mc.current_animation != anim:
		_mc.play(anim)
		_mc.pause()
	_mc.seek(t, true)

func _ready_standing() -> void:
	_setup_mocap()
	_sit = _stand
	_sit_off = model.position
	head = _bone("head")
	_make_tray()
	_wear_cap()
	_walk_head = Quaternion(Vector3.RIGHT, 0.08) * skel.get_bone_pose_rotation(head)
	head_base = _walk_head
	_sit_head = head_base
	skel.set_bone_pose_rotation(head, head_base)
	_glow = OmniLight3D.new()
	_glow.position = Vector3(0, 1.75, 0.5)
	_glow.omni_range = 1.4
	_glow.light_energy = 0.5
	_glow.light_color = Color(1.0, 0.82, 0.62)
	_glow.light_specular = 0.1
	model.add_child(_glow)

func _make_tray() -> void:
	tray = Node3D.new()
	tray.position = Vector3(0.1, 1.3, 0.26)
	tray.visible = false
	model.add_child(tray)
	var disc := CylinderMesh.new()
	disc.top_radius = 0.15
	disc.bottom_radius = 0.14
	disc.height = 0.012
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.72, 0.62, 0.35)
	mat.metallic = 0.6
	mat.roughness = 0.35
	var mi := MeshInstance3D.new()
	mi.mesh = disc
	mi.material_override = mat
	tray.add_child(mi)

## Waiter behind the counter in his spare time: wipes a glass, leans, checks
## his watch, scratches his neck, stretches, straightens the cups. Poses blend
## into each other so nothing pops.
const IDLE_ORDER := [0, 1, 3, 0, 4, 2, 5, 1, 0, 6]
var _idle_i := 0
var _idle_t := 0.0
var _idle_last := -9.0
var _idle_cur: Array = []          # ua L, la L, ua R, la R, spine
var _idle_dur := 7.0

func _idle_target(state: int, t: float) -> Array:
	var w := sin(t * 1.7) * 0.12
	var rest_ua := func(side: float) -> Vector3: return Vector3(side * 0.12, -0.9, 0.25)
	var rest_la := func(side: float) -> Vector3: return Vector3(-side * 0.3, -0.1, 0.95)
	match state:
		0:  # wipe a glass with a cloth, hands together in front
			return [Vector3(0.12, -0.85, 0.3 + w), Vector3(-0.35, 0.1 + w * 0.6, 0.95),
				Vector3(-0.12, -0.85, 0.3 - w), Vector3(0.35, 0.1 - w * 0.6, 0.95),
				Vector3(sin(t * 0.5) * 0.02, 1.0, 0.1)]
		1:  # lean on the counter, hands resting, slow weight shift
			return [rest_ua.call(1.0), rest_la.call(1.0), rest_ua.call(-1.0), rest_la.call(-1.0),
				Vector3(sin(t * 0.35) * 0.06, 1.0, 0.24)]
		2:  # big stretch, arms overhead and a little lean back
			var up := smoothstep(0.0, 1.5, t) * (1.0 - smoothstep(4.0, 5.5, t))
			return [Vector3(0.25, -0.9 + 1.8 * up, 0.1 + 0.2 * up), Vector3(0.1, -0.2 + 1.2 * up, 0.15),
				Vector3(-0.25, -0.9 + 1.8 * up, 0.1 + 0.2 * up), Vector3(-0.1, -0.2 + 1.2 * up, 0.15),
				Vector3(0.0, 1.0, -0.16 * up)]
		3:  # right hand scratches the back of the neck
			var sc := sin(t * 7.0) * 0.08
			return [rest_ua.call(1.0), rest_la.call(1.0),
				Vector3(-0.55, 0.1, 0.1), Vector3(0.9, 0.5 + sc, 0.3 + sc),
				Vector3(0.03, 1.0, 0.02)]
		4:  # checks his wrist watch
			var lift := smoothstep(0.0, 1.0, t) * (1.0 - smoothstep(4.0, 5.0, t))
			return [Vector3(0.18, -0.8, 0.3 + 0.2 * lift), Vector3(-0.35 * lift, 0.1 + 0.7 * lift, 0.9),
				rest_ua.call(-1.0), rest_la.call(-1.0), Vector3(0.0, 1.0, 0.06 + 0.1 * lift)]
		5:  # shifts the cups on the counter
			return [rest_ua.call(1.0), rest_la.call(1.0),
				Vector3(-0.2, -0.65, 0.65 + w), Vector3(0.1 + w, -0.15, 0.95),
				Vector3(-0.05, 1.0, 0.2)]
		_:  # arms folded, looking round the room
			return [Vector3(0.3, -0.75, 0.45), Vector3(-0.85, 0.05, 0.5),
				Vector3(-0.3, -0.75, 0.45), Vector3(0.85, 0.05, 0.5),
				Vector3(sin(t * 0.6) * 0.07, 1.0, 0.08)]

func _idle_bar() -> void:
	var dt := clock - _idle_last
	if dt > 0.25:
		_idle_cur = []
		_idle_t = 0.0
		_idle_i = randi() % IDLE_ORDER.size()
		_idle_dur = randf_range(6.0, 9.0)
	_idle_last = clock
	if _mc != null:
		# ping-pong through the mocap breathing/weight-shift so it never jumps at the seam
		var ln := _mc.get_animation(_mc_idle).length - 0.2
		var ph := fposmod(clock * 0.9, ln * 2.0)
		_mc_pose(_mc_idle, 0.1 + (ph if ph < ln else 2.0 * ln - ph))
	_idle_t += dt
	if _idle_t > _idle_dur:
		_idle_t = 0.0
		_idle_i = (_idle_i + 1) % IDLE_ORDER.size()
		_idle_dur = randf_range(6.0, 9.0)
	var target := _idle_target(IDLE_ORDER[_idle_i], _idle_t)
	if _idle_cur.is_empty():
		_idle_cur = target.duplicate()
	var f := clampf(minf(dt, 0.1) * 3.0, 0.0, 1.0)
	for i in 5:
		_idle_cur[i] = (_idle_cur[i] as Vector3).lerp(target[i], f)
	_aimm("upperarm01L", "lowerarm01L", _idle_cur[0])
	_aimm("lowerarm01L", "wristL", _idle_cur[1])
	_aimm("upperarm01R", "lowerarm01R", _idle_cur[2])
	_aimm("lowerarm01R", "wristR", _idle_cur[3])
	_aimm("spine03", "neck01", _idle_cur[4])

## Runs fn(k) with k easing 0 -> 1 over `time`. False if something took over.
func _run(time: float, mine: int, fn: Callable) -> bool:
	var t := 0.0
	while t < time:
		await get_tree().process_frame
		if mine != _action:
			return false
		t += minf(get_process_delta_time(), 0.1)
		fn.call(smoothstep(0.0, 1.0, t / time))
	fn.call(1.0)
	return true

## Walk the whole way in and sit down. Returns when seated (or interrupted).
func enter() -> void:
	_action += 1
	var mine := _action
	var pts: Array = entry.duplicate()
	var spot := to_global(Vector3(side_x, 0, -0.07))
	pts.append(spot)
	visible = true
	if not await _walk_pts(pts, mine):
		return
	# stop and face the table
	var from := _grab()
	var yaw0 := model.rotation.y
	var pos0 := model.position
	var stand_pos := to_local(spot)
	var ok: bool = await _run(0.4, mine, func(k: float):
		_apply(from, _stand, k)
		model.rotation.y = lerp_angle(yaw0, 0.0, k)
		model.position = pos0.lerp(stand_pos, k))
	if not ok:
		return
	await get_tree().create_timer(0.15).timeout
	if mine != _action:
		return
	# slide in beside the chair and sit
	sat.emit()
	ok = await _run(0.9, mine, func(k: float):
		_apply(_stand, _sit, k)
		var p := stand_pos.lerp(_sit_off, k)
		p.y = lerpf(stand_pos.y, _sit_off.y, pow(k, 1.4))
		model.position = p
		head_base = _walk_head.slerp(_sit_head, k)
		if _glow:
			_glow.light_energy = lerpf(0.8, 0.35, k))
	if ok:
		sit_now()

## Jump straight to the finished seated pose.
func sit_now() -> void:
	_action += 1
	_apply(_sit, _sit, 0.0)
	model.rotation.y = 0.0
	model.position = _sit_off
	head_base = _sit_head
	if _glow:
		_glow.light_energy = 0.35
	visible = true
	seated = true


## 0..1: how far the cup has travelled toward the mouth (head tips back, wrist curls up).
func set_drink(k: float) -> void:
	_drink = k

## Close the fingers around a cup (or open them again).
func set_grip(on: bool) -> void:
	_grip_to[hand_side()] = 1.0 if on else 0.0

## Per-finger curl axes and tip positions from the rest pose (as Sabak Engine's ikSetup does).
func _fg_setup(s: String) -> Dictionary:
	if _fg.has(s):
		return _fg[s]
	var ids := []
	for f in 5:
		var row := []
		for j in 3:
			row.append(_bone("finger%d-%d%s" % [f + 1, j + 1, s]))
		ids.append(row)
	var wr := _bone("wrist" + s)
	var ok := wr >= 0
	for f in 5:
		for j in 3:
			if ids[f][j] < 0:
				ok = false
	if not ok:
		_fg[s] = {}
		return _fg[s]
	var mid: Vector3 = skel.get_bone_global_rest(ids[2][0]).origin
	var axis := []
	var base := {}
	var tip := []
	for f in 5:
		var row := []
		for j in 3:
			var id: int = ids[f][j]
			var r := skel.get_bone_global_rest(id)
			var d: Vector3
			if j < 2:
				d = skel.get_bone_global_rest(ids[f][j + 1]).origin - r.origin
			else:
				d = r.origin - skel.get_bone_global_rest(ids[f][1]).origin
			d = d.normalized() if d.length() > 1e-6 else Vector3.RIGHT
			var nrm := Vector3(0, -1, 0)
			if f == 0:
				var ac := mid - r.origin
				ac -= d * ac.dot(d)
				if ac.length() > 1e-6:
					nrm = (nrm * 0.6 + ac.normalized() * 0.6).normalized()
			var ax := d.cross(nrm)
			ax = ax.normalized() if ax.length() > 1e-6 else Vector3(0, 0, 1)
			row.append(r.basis.inverse() * ax)
			base[id] = skel.get_bone_pose_rotation(id)
		axis.append(row)
		var r3 := skel.get_bone_global_rest(ids[f][2])
		var r2 := skel.get_bone_global_rest(ids[f][1])
		tip.append(r3.basis.inverse() * ((r3.origin - r2.origin) * 0.85))
	_fg[s] = {"ids": ids, "axis": axis, "base": base, "tip": tip,
		"palm": skel.get_bone_global_rest(wr).basis.inverse() * Vector3(0, -1, 0)}
	return _fg[s]

func _tip_at(s: String, f: int, c: float) -> Vector3:
	var fg: Dictionary = _fg[s]
	var cur := skel.get_bone_global_pose(skel.get_bone_parent(fg.ids[f][0]))
	for j in 3:
		var id: int = fg.ids[f][j]
		var q: Quaternion = (fg.base[id] as Quaternion) * Quaternion(fg.axis[f][j], CURL_MAX[f][j] * c)
		cur = cur * Transform3D(Basis(q) * Basis.from_scale(skel.get_bone_pose_scale(id)), skel.get_bone_pose_position(id))
	return _to_me() * (cur * (fg.tip[f] as Vector3))

## Put the palm against an object (a sphere), then curl each finger until its tip touches it.
func _grab_at(centre: Vector3, radius: float, s: String, min_curl := 0.0) -> Vector3:
	var fg := _fg_setup(s)
	if fg.is_empty():
		_solve(_wrist_for(centre, s), s)
		return Vector3.ZERO
	_gc[s] = centre
	_gr[s] = radius
	_gon[s] = true
	_solve(_wrist_for(centre, s), s)   # first pass: gives the hand its orientation
	var wp := skel.get_bone_global_pose(_bone("wrist" + s))
	var pn: Vector3 = (_to_me().basis * (wp.basis * (fg.palm as Vector3))).normalized()
	var kn: Vector3 = _to_me().basis * (skel.get_bone_global_pose(fg.ids[2][0]).origin - wp.origin)
	_solve(centre - pn * radius - kn * 0.55, s)
	# where the hand really is (the arm may not reach): what we hold must follow the hand
	var wp2 := skel.get_bone_global_pose(_bone("wrist" + s))
	var pn2: Vector3 = (_to_me().basis * (wp2.basis * (fg.palm as Vector3))).normalized()
	var kn2: Vector3 = _to_me().basis * (skel.get_bone_global_pose(fg.ids[2][0]).origin - wp2.origin)
	var got: Vector3 = _to_me() * wp2.origin + kn2 * 0.55 + pn2 * radius
	var miss := got - centre
	for f in 5:
		var goal := 0.0
		if (_tip_at(s, f, 0.0) - centre).length() <= radius:
			goal = 0.0
		elif (_tip_at(s, f, 1.0) - centre).length() > radius + 0.03:
			goal = 0.72
		else:
			var lo := 0.0
			var hi := 1.0
			for it in 7:
				var m := (lo + hi) * 0.5
				if (_tip_at(s, f, m) - centre).length() > radius:
					lo = m
				else:
					hi = m
			goal = minf(1.0, hi * 1.04)
		_curl_goal[s][f] = maxf(goal, min_curl * (0.6 if f == 0 else 1.0))
	return miss

func _update_grip(delta: float) -> void:
	for s in ["L", "R"]:
		var busy := false
		for f in 5:
			var g: float = _curl_goal[s][f] if _gon[s] else 0.0
			if absf(g - _curl_now[s][f]) > 0.002 or _curl_now[s][f] > 0.002:
				busy = true
		if not busy:
			continue
		var fg := _fg_setup(s)
		if fg.is_empty():
			continue
		var a := 1.0 - exp(-delta * (16.0 if _gon[s] else 7.0))
		for f in 5:
			var g: float = _curl_goal[s][f] if _gon[s] else 0.0
			_curl_now[s][f] += (g - _curl_now[s][f]) * a
			for j in 3:
				var id: int = fg.ids[f][j]
				skel.set_bone_pose_rotation(id, (fg.base[id] as Quaternion) * Quaternion(fg.axis[f][j], CURL_MAX[f][j] * _curl_now[s][f]))
