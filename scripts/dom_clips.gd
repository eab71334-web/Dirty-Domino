class_name DomClips
## Seated body language for the cafe players. The clips are authored in the Sabak engine
## (assets/anims/domino_seated.anim in the engine repo, exported through its MCP server to assets/dom_seated.glb);
## here they are only sampled. Each clip is stored as a delta against the "dom_ref" rest pose, per bone.

const PATH := "res://assets/dom_seated.glb"
static var _loaded := false
static var _anims := {}          # clip name -> Animation
static var _ref := {}            # track index -> Quaternion rest (from dom_ref)
static var _tracks := {}         # clip -> Array of [bone_name, track_idx]

static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	var packed = load(PATH)
	if packed == null:
		return
	var src: Node = packed.instantiate()
	var players := src.find_children("*", "AnimationPlayer", true, false)
	if not players.is_empty():
		var ap := players[0] as AnimationPlayer
		var ref := ap.get_animation("dom_ref")
		for n in ap.get_animation_list():
			if not String(n).begins_with("dom_"):
				continue
			var a := ap.get_animation(n).duplicate() as Animation
			_anims[String(n)] = a
			var list := []
			for i in a.get_track_count():
				if a.track_get_type(i) != Animation.TYPE_ROTATION_3D:
					continue
				var bone := String(a.track_get_path(i).get_concatenated_subnames())
				var ri := ref.find_track(a.track_get_path(i), Animation.TYPE_ROTATION_3D)
				if ri < 0:
					continue
				# keep only bones that this clip really moves
				var moved := false
				var q0: Quaternion = ref.rotation_track_interpolate(ri, 0.0)
				for k in a.track_get_key_count(i):
					var q: Quaternion = a.track_get_key_value(i, k)
					if (q0.inverse() * q).get_angle() > 0.004:
						moved = true
						break
				if moved:
					list.append([bone, i, q0])
			_tracks[String(n)] = list
	src.free()

static func has(clip: String) -> bool:
	_load()
	return _anims.has(clip)

static func length(clip: String) -> float:
	_load()
	return (_anims[clip] as Animation).length if _anims.has(clip) else 0.0

## Multiplies the clip's pose at time t (blended in by weight w) into `out` (bone name -> Quaternion delta).
static func sample(clip: String, t: float, out: Dictionary, w := 1.0) -> void:
	_load()
	if w <= 0.001 or not _anims.has(clip):
		return
	var a: Animation = _anims[clip]
	t = clampf(t, 0.0, a.length)
	for e in _tracks[clip]:
		var q: Quaternion = (e[2] as Quaternion).inverse() * a.rotation_track_interpolate(e[1], t)
		var cur: Quaternion = out.get(e[0], Quaternion.IDENTITY)
		out[e[0]] = cur * Quaternion.IDENTITY.slerp(q, minf(w, 1.0))
