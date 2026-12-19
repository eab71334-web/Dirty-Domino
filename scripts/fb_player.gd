class_name FBPlayer
extends Node3D
## A Sabak-made footballer for the café TV: kit colours, and a big library of clips
## (mocap run / walk / jump-kick plus scripted kicks, saves, celebrations, warm-ups).

const MODELS := ["res://assets/people/fb_01.glb", "res://assets/people/fb_02.glb",
	"res://assets/people/fb_04.glb", "res://assets/people/fb_06.glb"]
const ANIMS := "res://assets/fb_anims.glb"
const SKIN := [Color(1.1, 1.05, 1.0), Color(1.0, 1.0, 1.0), Color(1.1, 1.05, 1.0), Color(1.15, 1.1, 1.05)]
const BASE_SKIN := [Color(0.8, 0.58, 0.45), Color(0.55, 0.36, 0.25), Color(0.76, 0.54, 0.4), Color(0.45, 0.3, 0.2)]
static var _lib: AnimationLibrary

var model: Node3D
var ap: AnimationPlayer
var chest_mod: SkeletonModifier3D
var cur := ""
var _lock := 0.0

static func library() -> AnimationLibrary:
	if _lib != null:
		return _lib
	var packed = load(ANIMS)
	if packed == null:
		return null
	var src: Node = packed.instantiate()
	var players := src.find_children("*", "AnimationPlayer", true, false)
	_lib = AnimationLibrary.new()
	if not players.is_empty():
		var sp := players[0] as AnimationPlayer
		for n in sp.get_animation_list():
			var a := sp.get_animation(n).duplicate() as Animation
			# the match moves the body: drop the sideways/forward travel of the hips
			for i in a.get_track_count():
				if a.track_get_type(i) == Animation.TYPE_POSITION_3D and a.track_get_key_count(i) > 0:
					var mean := Vector3.ZERO
					for k in a.track_get_key_count(i):
						mean += a.track_get_key_value(i, k)
					mean /= a.track_get_key_count(i)
					for k in a.track_get_key_count(i):
						var v: Vector3 = a.track_get_key_value(i, k)
						a.track_set_key_value(i, k, Vector3(mean.x, v.y, mean.z))
			_lib.add_animation(n, a)
	src.free()
	_add_hand_chest(_lib)
	return _lib

## anthem pose: standing, right hand over the heart. The arm rotations are absolute (relative to the bone rest pose, solved in tests/chest_solve3.gd)
## and applied by a SkeletonModifier3D after the animation, because "standing_still" moves the arms and a delta on the keys is not stable.
static func _add_hand_chest(l: AnimationLibrary) -> void:
	if not l.has_animation("standing_still"):
		return
	var a := l.get_animation("standing_still").duplicate() as Animation
	a.loop_mode = Animation.LOOP_LINEAR
	l.add_animation("fb_hand_chest", a)

class ChestMod extends SkeletonModifier3D:
	## name -> delta (relative to rest). Bones in `straight` go to plain rest rotation (upright, level head).
	var deltas := {
		"upperarm01.R": Quaternion(Vector3.RIGHT, deg_to_rad(-20.0)),
		"lowerarm01.R": Quaternion(Vector3.BACK, deg_to_rad(135.0)),
		"upperarm01.L": Quaternion(Vector3.BACK, deg_to_rad(-30.0)),
	}
	var straight := ["spine05", "spine03", "spine01", "neck01", "head",
		"upperleg01.L", "upperleg01.R", "lowerleg01.L", "lowerleg01.R"]
	var ids := {}
	func _process_modification() -> void:
		var sk := get_skeleton()
		if sk == null:
			return
		if ids.is_empty():
			for n in straight:
				ids[n] = sk.find_bone(n)
			for n in deltas:
				ids[n] = sk.find_bone(n)
		for n in straight:
			var i: int = ids[n]
			if i >= 0 and not deltas.has(n):
				sk.set_bone_pose_rotation(i, sk.get_bone_rest(i).basis.get_rotation_quaternion())
		for n in deltas:
			var i: int = ids[n]
			if i >= 0:
				sk.set_bone_pose_rotation(i, sk.get_bone_rest(i).basis.get_rotation_quaternion() * (deltas[n] as Quaternion))

func setup(model_idx: int, shirt: Color, shorts: Color, scale_to := 1.0, socks := Color(0, 0, 0, 0)) -> void:
	if socks.a == 0.0:
		socks = shirt
	var packed = load(MODELS[model_idx % MODELS.size()])
	model = packed.instantiate()
	add_child(model)
	model.scale = Vector3.ONE * scale_to
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if not (mi.mesh is ArrayMesh):
			continue
		if mi.mesh.get_surface_count() >= 4:
			_kit_cut(mi)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i) as BaseMaterial3D
			if src == null:
				continue
			var m := src.duplicate() as BaseMaterial3D
			var ov: Material = m
			if i == 0:
				if m.albedo_texture == null:
					m.albedo_color = BASE_SKIN[model_idx % BASE_SKIN.size()]
				else:
					m.albedo_color = SKIN[model_idx % SKIN.size()]
			elif i == 1:
				ov = _cut_cloth(shirt, 0.9, 9.0)
			elif i == 2:
				ov = _cut_cloth(shorts, 0.5, 9.0)
			elif i == mi.mesh.get_surface_count() - 1 and mi.get_meta("socks", false):
				ov = _cut_cloth(socks, -9.0, 0.5)
			elif i == 3:
				ov = _cloth(Color(0.04, 0.04, 0.05))
			elif i == 7:
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				m.albedo_color.a = 0.0
			if i < 4 or i == 7 or (mi.get_meta("socks", false) and i == mi.mesh.get_surface_count() - 1):
				mi.set_surface_override_material(i, ov)
	var skl := model.find_children("*", "Skeleton3D", true, false)
	if not skl.is_empty():
		chest_mod = ChestMod.new()
		(skl[0] as Skeleton3D).add_child(chest_mod)
		chest_mod.active = false
	var lib := library()
	if lib == null:
		return
	ap = AnimationPlayer.new()
	add_child(ap)
	ap.root_node = ap.get_path_to(model)
	ap.add_animation_library("", lib)
	play("standing_still")

const CUT_SHADER := """
shader_type spatial;
uniform vec4 base : source_color;
uniform float lo = -9.0;
uniform float hi = 9.0;
varying float ry;
void vertex() { ry = COLOR.r * 2.0; }
void fragment() {
	if (ry < lo || ry > hi) { discard; }
	ALBEDO = base.rgb;
	ROUGHNESS = 0.75;
}
"""
static var _cut_sh: Shader

func _cut_cloth(c: Color, lo: float, hi: float) -> ShaderMaterial:
	if _cut_sh == null:
		_cut_sh = Shader.new()
		_cut_sh.code = CUT_SHADER
	var sm := ShaderMaterial.new()
	sm.shader = _cut_sh
	sm.set_shader_parameter("base", c)
	sm.set_shader_parameter("lo", lo)
	sm.set_shader_parameter("hi", hi)
	return sm

func _cloth(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.75
	return m

func has(clip: String) -> bool:
	return ap != null and ap.has_animation(clip)

## play a clip; one-shots keep control for their length unless interrupted with force
func play(clip: String, speed := 1.0, blend := 0.18, force := false) -> void:
	if ap == null or not ap.has_animation(clip):
		return
	if clip == cur and not force:
		ap.speed_scale = speed
		return
	cur = clip
	if chest_mod != null:
		chest_mod.active = clip == "fb_hand_chest"
	ap.play(clip, blend, speed)
	var a := ap.get_animation(clip)
	a.loop_mode = Animation.LOOP_NONE if clip.begins_with("fb_") and not _loops(clip) else Animation.LOOP_LINEAR
	_lock = 0.0 if a.loop_mode == Animation.LOOP_LINEAR else a.length / maxf(speed, 0.1)

func _loops(clip: String) -> bool:
	return clip in ["fb_hand_chest", "fb_gk_ready", "fb_cheer", "fb_fist_pump", "fb_arms_wide", "fb_disappointed", "fb_hands_on_hips",
		"fb_clap", "fb_shout_instruct", "fb_stretch_side", "fb_high_knees", "fb_lunge_stretch", "fb_side_shuffle", "fb_jog_idle"]

func busy() -> bool:
	return _lock > 0.0

func tick(delta: float) -> void:
	_lock = maxf(0.0, _lock - delta)

## football kit from the generator's clothes: the trousers become shorts plus socks (cut at the knee),
## and the shirt's hem is trimmed so it ends at the waist instead of a bodysuit
func _kit_cut(mi: MeshInstance3D) -> void:
	var old := mi.mesh as ArrayMesh
	var nm := ArrayMesh.new()
	for b in old.get_blend_shape_count():
		nm.add_blend_shape(old.get_blend_shape_name(b))
	nm.blend_shape_mode = old.blend_shape_mode
	var extra: Array = []
	for i in old.get_surface_count():
		var arr := old.surface_get_arrays(i)
		var bs := old.surface_get_blend_shape_arrays(i)
		var mat := old.surface_get_material(i)
		if i == 1 or i == 2:
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			var keep := PackedInt32Array()
			var low := PackedInt32Array()
			var cut := 0.9 if i == 1 else 0.5
			# keep every triangle that touches the kept side; the shader then cuts at the exact rest height (a straight hem)
			for t in range(0, idx.size(), 3):
				var y0 := v[idx[t]].y
				var y1 := v[idx[t + 1]].y
				var y2 := v[idx[t + 2]].y
				if maxf(y0, maxf(y1, y2)) >= cut:
					keep.append_array([idx[t], idx[t + 1], idx[t + 2]])
				if i == 2 and minf(y0, minf(y1, y2)) < cut:
					low.append_array([idx[t], idx[t + 1], idx[t + 2]])
			var cols := PackedColorArray()
			cols.resize(v.size())
			for k in v.size():
				cols[k] = Color(clampf(v[k].y / 2.0, 0.0, 1.0), 0, 0, 1)
			arr[Mesh.ARRAY_COLOR] = cols
			arr[Mesh.ARRAY_INDEX] = keep
			if i == 2:
				var arr2 := old.surface_get_arrays(i)
				arr2[Mesh.ARRAY_COLOR] = cols
				arr2[Mesh.ARRAY_INDEX] = low
				extra.append([arr2, bs, mat])
		nm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, bs)
		nm.surface_set_material(i, mat)
	for e in extra:
		nm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, e[0], e[1])
		nm.surface_set_material(nm.get_surface_count() - 1, e[2])
	mi.mesh = nm
	mi.set_meta("socks", true)

## replay support: hold a clip at an exact time
func freeze(clip: String, pos: float) -> void:
	if ap == null or clip == "" or not ap.has_animation(clip):
		return
	if cur != clip:
		cur = clip
		ap.play(clip, 0.0)
	if chest_mod != null:
		chest_mod.active = clip == "fb_hand_chest"
	ap.pause()
	ap.seek(pos, true)

func unfreeze() -> void:
	cur = ""
	_lock = 0.0
	play("standing_still", 1.0, 0.2, true)

const SHIRT_SHADER := """
shader_type spatial;
uniform vec4 base : source_color;
uniform vec4 trim : source_color;
uniform vec4 panel : source_color;
uniform vec4 pat_col : source_color;
uniform float pat_amt = 0.0;
varying vec3 lp;
varying float ry;
void vertex() { lp = VERTEX; ry = COLOR.r * 2.0; }
void fragment() {
	if (ry < 0.9) { discard; }
	vec3 c = base.rgb;
	if (abs(lp.x) > 0.205 && lp.y < 1.42) c = panel.rgb;
	if (lp.y > 1.455) c = trim.rgb;
	if (lp.y < 0.975) c = trim.rgb;
	float tri = abs(fract(lp.y * 7.0 + abs(lp.x) * 13.0) - 0.5);
	float pat = smoothstep(0.18, 0.24, tri) * smoothstep(0.9, 1.35, lp.y) * (1.0 - step(1.42, lp.y));
	c = mix(c, pat_col.rgb, pat * pat_amt);
	c *= 0.96 + 0.04 * sin(lp.y * 180.0);
	ALBEDO = c;
	ROUGHNESS = 0.9;
}
"""
static var _shirt_sh: Shader

static func crest(team: int) -> ImageTexture:
	var im := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var c := Color(0, 0, 0, 0)
			var d := Vector2(x - 15.5, y - 15.5)
			if team == 0:   # Libya: shield with the flag bands and a white crescent
				if absf(d.x) < 13.0 and y > 3 and y < 30 - int(absf(d.x) * 0.5):
					c = Color(0.9, 0.1, 0.12) if y < 11 else (Color(0.04, 0.04, 0.04) if y < 21 else Color(0.0, 0.55, 0.22))
					if d.length() < 5.5 and (d - Vector2(2.2, 0)).length() > 4.6:
						c = Color.WHITE
					if absf(absf(d.x) - 13.0) < 1.2:
						c = Color.WHITE
			else:           # Egypt: gold ring, black and red centre
				var r := d.length()
				if r < 14.5:
					c = Color(0.85, 0.65, 0.12) if r > 11.0 else (Color(0.8, 0.07, 0.12) if y < 15 else Color(0.06, 0.06, 0.06))
					if r < 5.0:
						c = Color(0.9, 0.72, 0.2)
			im.set_pixel(x, y, c)
	return ImageTexture.create_from_image(im)

## number on the back, crest and KRG sponsor on the chest, collar / hem / side panels on the shirt
func dress(team: int, number: int, shirt: Color, trim: Color, panel: Color, gk := false, pat_col := Color(0, 0, 0), pat_amt := 0.0, num_col := Color(-1, 0, 0)) -> void:
	var skels := model.find_children("*", "Skeleton3D", true, false)
	if skels.is_empty():
		return
	var skel := skels[0] as Skeleton3D
	if _shirt_sh == null:
		_shirt_sh = Shader.new()
		_shirt_sh.code = SHIRT_SHADER
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh is ArrayMesh and mi.mesh.get_surface_count() >= 4:
			var sm := ShaderMaterial.new()
			sm.shader = _shirt_sh
			sm.set_shader_parameter("base", shirt)
			sm.set_shader_parameter("trim", trim)
			sm.set_shader_parameter("panel", panel)
			sm.set_shader_parameter("pat_col", pat_col)
			sm.set_shader_parameter("pat_amt", pat_amt)
			mi.set_surface_override_material(1, sm)
	var bi := skel.find_bone("spine01")
	if bi < 0:
		return
	var att := BoneAttachment3D.new()
	att.bone_name = "spine01"
	skel.add_child(att)
	var origin := Vector3(0, 1.298, -0.051)
	var font := load("res://fonts/DejaVuSans-Bold.ttf")
	var num := Label3D.new()
	num.visible = number >= 0
	num.text = str(number)
	num.font = font
	num.font_size = 90
	num.pixel_size = 0.0036
	num.modulate = (num_col if num_col.r >= 0.0 else trim) if not gk else Color.WHITE
	num.shaded = false
	num.outline_size = 0
	num.position = Vector3(0, 1.28, -0.125) - origin
	num.rotation.y = PI
	att.add_child(num)
	if team >= 0:
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(0.075, 0.075)
		q.mesh = qm
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = crest(team)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		q.material_override = mat
		q.position = Vector3(0.09, 1.36, 0.185) - origin
		att.add_child(q)
	var sp := Label3D.new()
	sp.text = "KRG"
	sp.font = font
	sp.font_size = 40
	sp.pixel_size = 0.0022
	sp.modulate = trim if not gk else Color.WHITE
	sp.shaded = false
	sp.outline_size = 0
	sp.position = Vector3(-0.02, 1.2, 0.192) - origin
	att.add_child(sp)
