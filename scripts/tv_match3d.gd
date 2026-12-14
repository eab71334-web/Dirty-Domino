class_name TVMatch3D
extends Node3D
## 3D broadcast view of the TVMatch simulation: low-poly stadium, pitch, players with a
## running bob, ball, and a side-line camera that follows the ball. Lives in its own world
## inside the TV's SubViewport.

const L := 105.0
const Wd := 68.0

var sim: TVMatch
var cam: Camera3D
var ball_n: MeshInstance3D
var guys: Array = []
var _cx := 0.0
var _cz := 0.0
# broadcast director: wide / medium / face close-up / low sideline / behind the goal
var mode := "wide"
var _mode_t := 6.0
var focus_i := 0
var last_shooter := -1
var _shake := 0.0
var cam_mode_prev := ""
var _look := Vector3.ZERO
const FACE_DIST := 2.1
var st: Array = []
var scorer := -1
var _prev_holder := -1
const IDLES := ["standing_still", "fb_hands_on_hips", "fb_shout_instruct", "fb_stretch_side", "fb_lunge_stretch", "fb_hands_on_hips", "fb_clap", "idle"]
const CELEBS := ["fb_cheer", "fb_fist_pump", "fb_arms_wide", "fb_cheer", "fb_clap"]

func _is_gk(i: int) -> bool:
	return i == 0 or i == 10

func _face(i: int, target: Vector3) -> void:
	var g: Node3D = guys[i]
	var d := target - g.position
	st[i].yaw = atan2(d.x, d.z)

func _cut(m: String, t: float) -> void:
	mode = m
	_mode_t = t
	_shake = randf() * 10.0

func _next_cut() -> void:
	var r := randf()
	focus_i = sim.holder
	if r < 0.42:
		_cut("wide", randf_range(5.0, 9.0))
	elif r < 0.66:
		_cut("medium", randf_range(3.5, 6.0))
	elif r < 0.86:
		_cut("close", randf_range(2.5, 3.8))
	else:
		_cut("low", randf_range(3.0, 5.0))

func _on_kick(i: int, kind: String) -> void:
	last_shooter = i
	if kind == "shot" and randf() < 0.55:
		focus_i = i
		_cut("goalmouth", 2.6)
	var g: FBPlayer = guys[i]
	var goal_x: float = L / 2.0 if sim.pl[i].team == 0 else -L / 2.0
	var aim := Vector3(goal_x, 0, 0) if kind == "shot" else _to3(sim.pl[sim._target].p) if sim._target >= 0 else g.position
	_face(i, aim)
	var clip := "fb_pass_r" if kind == "pass" else ("fb_volley" if randf() < 0.25 else "fb_kick_r")
	if kind == "pass" and randf() < 0.4:
		clip = "fb_pass_l"
	if kind == "shot" and randf() < 0.2:
		clip = "fb_kick_l"
	g.play(clip, 1.0, 0.1, true)
	if kind == "shot":
		var gk := 10 if sim.pl[i].team == 0 else 0
		st[gk].dive_t = 0.25
		var loc: Vector3 = (guys[gk] as Node3D).basis.inverse() * (_to3(sim.ball) - (guys[gk] as Node3D).position)
		var aimz := clampf(randf_range(-0.5, 0.5), -1.0, 1.0)
		st[gk].dive = "fb_gk_dive_l" if (aimz + loc.x * 0.05) > 0.0 else "fb_gk_dive_r"

func _on_out(i: int) -> void:
	_face(i, Vector3(0, 0, 0))
	(guys[i] as FBPlayer).play("fb_throw_in", 1.0, 0.12, true)

func _on_tackle(i: int) -> void:
	if randf() < 0.6:
		focus_i = i
		_cut("medium", 3.0)
	var g: FBPlayer = guys[i]
	if g.busy():
		return
	_face(i, _to3(sim.ball))
	g.play("fb_slide_tackle", 1.2, 0.1, true)
	if sim.holder >= 0 and randf() < 0.3:
		(guys[sim.holder] as FBPlayer).play("fb_fall", 1.1, 0.1, true)

func _mat(c: Color, rough := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m

func _box(size: Vector3, pos: Vector3, c: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = _mat(c)
	mi.position = pos
	add_child(mi)
	return mi

func _to3(p: Vector2) -> Vector3:
	var u := (p.x - TVMatch.PAD.x) / (TVMatch.W - 2.0 * TVMatch.PAD.x)
	var v := (p.y - TVMatch.PAD.y) / (TVMatch.H - 2.0 * TVMatch.PAD.y)
	return Vector3((u - 0.5) * L, 0.0, (v - 0.5) * Wd)

func build(s: TVMatch) -> void:
	sim = s
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.03, 0.05, 0.1)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.8, 0.9)
	env.ambient_light_energy = 1.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-1.0, 0.5, 0)
	sun.light_energy = 1.5
	add_child(sun)
	# pitch stripes
	for i in 14:
		var c := Color(0.12, 0.5, 0.17) if i % 2 == 0 else Color(0.1, 0.43, 0.15)
		_box(Vector3(L / 14.0 + 0.02, 0.1, Wd), Vector3(-L / 2.0 + (i + 0.5) * L / 14.0, -0.05, 0), c)
	_box(Vector3(L + 40.0, 0.1, Wd + 30.0), Vector3(0, -0.2, 0), Color(0.08, 0.1, 0.08))
	var white := Color(0.95, 0.95, 0.95)
	for z in [-Wd / 2, Wd / 2]:
		_box(Vector3(L, 0.02, 0.3), Vector3(0, 0.01, z), white)
	for x in [-L / 2, L / 2, 0.0]:
		_box(Vector3(0.3, 0.02, Wd), Vector3(x, 0.01, 0), white)
	for sgn in [-1.0, 1.0]:
		_box(Vector3(16.5, 0.02, 0.3), Vector3(sgn * (L / 2 - 8.25), 0.01, -20.0), white)
		_box(Vector3(16.5, 0.02, 0.3), Vector3(sgn * (L / 2 - 8.25), 0.01, 20.0), white)
		_box(Vector3(0.3, 0.02, 40.3), Vector3(sgn * (L / 2 - 16.5), 0.01, 0), white)
		# goal frame
		var gp := _mat(Color(0.95, 0.95, 0.95), 0.4)
		for gz in [-3.66, 3.66]:
			var post := _box(Vector3(0.25, 2.44, 0.25), Vector3(sgn * L / 2, 1.22, gz), white)
			post.material_override = gp
		_box(Vector3(0.25, 0.25, 7.5), Vector3(sgn * L / 2, 2.44, 0), white)
		_box(Vector3(2.0, 2.4, 7.3), Vector3(sgn * (L / 2 + 1.1), 1.2, 0), Color(0.8, 0.8, 0.8)).material_override = _net_mat()
	var disc := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 9.15
	cm.bottom_radius = 9.15
	cm.height = 0.02
	disc.mesh = cm
	disc.material_override = _mat(Color(0.12, 0.5, 0.17))
	disc.position.y = 0.015
	add_child(disc)
	# stands with a crowd of coloured specks, behind the near and far touchlines
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for side in [-1.0, 1.0]:
		for tier in 5:
			var z: float = side * (Wd / 2 + 6.0 + tier * 3.0)
			_box(Vector3(L + 10.0, 1.2, 3.0), Vector3(0, 0.6 + tier * 1.3, z), Color(0.25, 0.25, 0.3))
			for k in 26:
				var f := _box(Vector3(1.2, 1.6, 0.8), Vector3(rng.randf_range(-L / 2 - 4.0, L / 2 + 4.0), 1.9 + tier * 1.3, z - side * 0.9), Color.from_hsv(rng.randf(), rng.randf_range(0.3, 0.8), rng.randf_range(0.5, 0.95)))
				f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# advertising boards along both touchlines and the centre circle: KRG sponsors the match
	var board := _mat(Color(0.05, 0.05, 0.08), 0.4)
	var ad_font := load("res://fonts/DejaVuSans-Bold.ttf")
	for side in [-1.0, 1.0]:
		for k in 7:
			var bx := -L / 2.0 + 8.0 + k * 15.0
			var bz: float = side * (Wd / 2.0 + 1.6)
			var bm := _box(Vector3(13.0, 1.6, 0.2), Vector3(bx, 0.8, bz), Color(0.05, 0.05, 0.08))
			bm.material_override = board
			var ad := Label3D.new()
			ad.text = "KRG  •  خانة وغش"
			ad.font = ad_font
			ad.font_size = 120
			ad.pixel_size = 0.0115
			ad.modulate = Color(1.0, 0.82, 0.4)
			ad.shaded = false
			ad.outline_size = 0
			ad.position = Vector3(bx, 0.8, bz - side * 0.11)
			ad.rotation.y = 0.0 if side < 0.0 else PI
			add_child(ad)
	var cc := Label3D.new()
	cc.text = "KRG"
	cc.font = ad_font
	cc.font_size = 120
	cc.pixel_size = 0.02
	cc.modulate = Color(1, 1, 1, 0.55)
	cc.shaded = false
	cc.outline_size = 0
	cc.rotation.x = -PI / 2.0
	cc.position = Vector3(0, 0.04, 0)
	add_child(cc)
	# players: Sabak footballers in kit
	# Libya: green shirt/shorts/socks with white trim; Egypt: red shirt/shorts/socks with black trim (official home kits)
	var kits := [[Color(0.0, 0.45, 0.2), Color(0.0, 0.45, 0.2), Color(0.0, 0.45, 0.2)], [Color(0.8, 0.07, 0.1), Color(0.8, 0.07, 0.1), Color(0.8, 0.07, 0.1)]]
	var gks := [[Color(0.95, 0.78, 0.1), Color(0.06, 0.06, 0.08), Color(0.95, 0.78, 0.1)], [Color(0.1, 0.12, 0.2), Color(0.1, 0.12, 0.2), Color(0.1, 0.12, 0.2)]]
	for i in sim.pl.size():
		var team: int = sim.pl[i].team
		var k: Array = gks[team] if _is_gk(i) else kits[team]
		var g := FBPlayer.new()
		add_child(g)
		g.setup(i, k[0], k[1], 1.0, k[2])
		guys.append(g)
		st.append({"yaw": 0.0 if team == 0 else PI, "idle": "", "next": randf_range(2.0, 6.0), "dive_t": -1.0, "dive": ""})
	sim.kicked.connect(_on_kick)
	sim.ball_out.connect(_on_out)
	sim.tackle.connect(_on_tackle)
	sim.goal.connect(func(team: int) -> void:
		scorer = team
		focus_i = last_shooter if last_shooter >= 0 else sim.holder
		_cut("close", 3.2))
	ball_n = MeshInstance3D.new()
	var bs := SphereMesh.new()
	bs.radius = 0.22
	bs.height = 0.44
	ball_n.mesh = bs
	ball_n.material_override = _mat(Color.WHITE, 0.4)
	add_child(ball_n)
	cam = Camera3D.new()
	cam.fov = 38.0
	add_child(cam)
	cam.position = Vector3(0, 30.0, 52.0)
	cam.look_at(Vector3.ZERO, Vector3.UP)

func _process(delta: float) -> void:
	if sim == null:
		return
	var celebrating: bool = sim._goal_t > 0.0
	for i in guys.size():
		var p: Dictionary = sim.pl[i]
		var g: FBPlayer = guys[i]
		var d: Dictionary = st[i]
		g.tick(delta)
		g.position = _to3(p.p)
		var sp: float = (p.v as Vector2).length()
		if celebrating:
			if not g.busy() and g.cur not in CELEBS and g.cur != "fb_disappointed":
				if p.team == scorer:
					g.play(CELEBS[i % CELEBS.size()], 1.0, 0.2)
				else:
					g.play("fb_disappointed" if i % 2 == 0 else "fb_hands_on_hips", 1.0, 0.25)
				d.yaw = PI * 0.5 if p.team == scorer else d.yaw
		elif not g.busy():
			if d.dive_t > 0.0:
				d.dive_t -= delta
				if d.dive_t <= 0.0:
					g.play(d.dive, 1.1, 0.08, true)
					d.dive_t = -1.0
			elif sp > 26.0:
				g.play("run", clampf(sp / 30.0, 0.8, 1.5))
				d.yaw = atan2(p.v.x, p.v.y)
			elif sp > 7.0:
				g.play("walk", clampf(sp / 11.0, 0.7, 1.3))
				d.yaw = atan2(p.v.x, p.v.y)
			elif _is_gk(i):
				g.play("fb_gk_ready")
				_face(i, _to3(sim.ball))
			else:
				d.next -= delta
				if d.idle == "" or d.next <= 0.0 or g.cur in ["run", "walk"]:
					if d.next <= 0.0 or d.idle == "" or g.cur in ["run", "walk"]:
						d.idle = IDLES[randi() % IDLES.size()]
						d.next = randf_range(4.0, 9.0)
				g.play(d.idle)
				_face(i, _to3(sim.ball))
		g.rotation.y = lerp_angle(g.rotation.y, d.yaw, minf(1.0, delta * 9.0))
	# receiving a pass: first touch
	if sim.holder != _prev_holder:
		if _prev_holder >= 0 and sim.ball_v.length() < 20.0 and randf() < 0.35 and not celebrating:
			var r: FBPlayer = guys[sim.holder]
			if not r.busy() and not _is_gk(sim.holder):
				r.play("fb_trap", 1.0, 0.1, true)
		_prev_holder = sim.holder
	var b := _to3(sim.ball)
	var fly := sim.ball_v.length() > 4.0
	b.y = 0.22 + (absf(sin(Time.get_ticks_msec() * 0.008)) * 0.8 if fly else 0.0)
	ball_n.position = b
	_mode_t -= delta
	if OS.has_environment("TVMODE"):   # debug: pin one camera mode
		mode = OS.get_environment("TVMODE")
		_mode_t = 99.0
	if _mode_t <= 0.0:
		_next_cut()
	_camera(delta, b)

func _camera(delta: float, b: Vector3) -> void:
	var gi: Node3D = guys[focus_i % guys.size()]
	var gp := gi.position
	var want_pos := Vector3.ZERO
	var want_look := Vector3.ZERO
	var fov := 38.0
	match mode:
		"close":
			var yaw: float = gi.rotation.y
			var fwd := Vector3(sin(yaw), 0, cos(yaw))
			var side := Vector3(fwd.z, 0, -fwd.x)
			want_look = gp + Vector3(0, 1.62, 0)
			want_pos = want_look + fwd * FACE_DIST + side * 0.55 + Vector3(0, 0.05, 0)
			fov = 26.0
		"medium":
			want_look = gp + Vector3(0, 1.0, 0)
			want_pos = gp + Vector3(-5.0, 3.0, 9.5)
			fov = 32.0
		"low":
			want_look = Vector3(clampf(b.x, -40.0, 40.0), 1.0, 0)
			want_pos = Vector3(clampf(b.x, -40.0, 40.0) + 14.0, 1.4, 30.0)
			fov = 30.0
		"goalmouth":
			var gx := L / 2.0 + 12.0 if sim.pl[focus_i].team == 0 else -(L / 2.0 + 12.0)
			want_pos = Vector3(gx, 3.0, 4.0)
			want_look = Vector3(gx * 0.45, 1.2, 0)
			fov = 36.0
		_:
			var focus := b
			var n := 1.0
			for i in guys.size():
				var q: Vector3 = (guys[i] as Node3D).position
				if q.distance_to(b) < 22.0:
					focus += q
					n += 1.0
			focus /= n
			_cx = lerpf(_cx, clampf(focus.x, -36.0, 36.0), delta * 1.8)
			_cz = lerpf(_cz, clampf(focus.z * 0.5, -8.0, 8.0), delta * 1.8)
			want_pos = Vector3(_cx, 8.5, 16.5 + _cz)
			want_look = Vector3(_cx, 0.8, _cz)
	# close shots follow smoothly; every cut starts on the new framing
	var k := minf(1.0, delta * (4.0 if mode == "wide" else 7.0))
	if _mode_t > 0.0 and cam_mode_prev != mode:
		cam.position = want_pos
		_look = want_look
	cam_mode_prev = mode
	cam.position = cam.position.lerp(want_pos, k)
	_look = _look.lerp(want_look, k)
	var t := Time.get_ticks_msec() * 0.001 + _shake
	var jitter := Vector3(sin(t * 1.7), sin(t * 2.3), 0) * (0.012 if mode == "close" else 0.0)
	cam.fov = lerpf(cam.fov, fov, minf(1.0, delta * 6.0))
	cam.look_at(_look + jitter, Vector3.UP)

func _net_mat() -> StandardMaterial3D:
	var m := _mat(Color(0.9, 0.9, 0.9, 0.18), 1.0)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m
