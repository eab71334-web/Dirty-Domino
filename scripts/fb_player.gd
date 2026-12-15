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
	return _lib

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
			if i == 0:
				if m.albedo_texture == null:
					m.albedo_color = BASE_SKIN[model_idx % BASE_SKIN.size()]
				else:
					m.albedo_color = SKIN[model_idx % SKIN.size()]
			elif i == 1:
				m = _cloth(shirt)
			elif i == 2:
				m = _cloth(shorts)
			elif i == mi.mesh.get_surface_count() - 1 and mi.get_meta("socks", false):
				m = _cloth(socks)
			elif i == 3:
				m = _cloth(Color(0.04, 0.04, 0.05))
			elif i == 7:
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				m.albedo_color.a = 0.0
			if i < 4 or i == 7 or (mi.get_meta("socks", false) and i == mi.mesh.get_surface_count() - 1):
				mi.set_surface_override_material(i, m)
	var lib := library()
	if lib == null:
		return
	ap = AnimationPlayer.new()
	add_child(ap)
	ap.root_node = ap.get_path_to(model)
	ap.add_animation_library("", lib)
	play("standing_still")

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
	ap.play(clip, blend, speed)
	var a := ap.get_animation(clip)
	a.loop_mode = Animation.LOOP_NONE if clip.begins_with("fb_") and not _loops(clip) else Animation.LOOP_LINEAR
	_lock = 0.0 if a.loop_mode == Animation.LOOP_LINEAR else a.length / maxf(speed, 0.1)

func _loops(clip: String) -> bool:
	return clip in ["fb_gk_ready", "fb_cheer", "fb_fist_pump", "fb_arms_wide", "fb_disappointed", "fb_hands_on_hips",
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
			for t in range(0, idx.size(), 3):
				var cy := (v[idx[t]].y + v[idx[t + 1]].y + v[idx[t + 2]].y) / 3.0
				if i == 1:
					if cy > 0.9:
						keep.append_array([idx[t], idx[t + 1], idx[t + 2]])
				elif cy < 0.5:
					low.append_array([idx[t], idx[t + 1], idx[t + 2]])
				else:
					keep.append_array([idx[t], idx[t + 1], idx[t + 2]])
			arr[Mesh.ARRAY_INDEX] = keep
			if i == 2:
				var arr2 := old.surface_get_arrays(i)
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
	ap.pause()
	ap.seek(pos, true)

func unfreeze() -> void:
	cur = ""
	_lock = 0.0
	play("standing_still", 1.0, 0.2, true)
