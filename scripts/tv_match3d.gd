class_name TVMatch3D
extends Node3D
## 3D broadcast view of the FBSim match: stadium, Sabak footballers with a clip per situation, a ball,
## a camera director (tactical wide, sideline tracking, face close-ups, behind-the-goal, low angle)
## and goal replays from several angles.

const L := 105.0
const Wd := 68.0
const FACE_DIST := 2.1
const IDLES := ["standing_still", "fb_hands_on_hips", "fb_shout_instruct", "fb_stretch_side", "fb_lunge_stretch", "fb_hands_on_hips", "fb_clap", "idle"]
const CELEBS := ["fb_cheer", "fb_fist_pump", "fb_arms_wide", "fb_cheer", "fb_clap"]

var sim: TVMatch
var msim: FBSim
var cam: Camera3D
var ball_n: MeshInstance3D
var guys: Array = []
var st: Array = []
var _cx := 0.0
var mode := "main"
var _mode_t := 6.0
var focus_i := 0
var _shake := 0.0
var cam_mode_prev := ""
var _look := Vector3.ZERO
var _rec_t := 0.0
var rec: Array = []
var replaying := false
var _rep_f := 0.0
var _goal_t := -1.0
var _goal_team := 0
var _goal_i := 0
var _exc := 0.0
var crowd_mat: ShaderMaterial
var offs: Array = []       # referee, 2 linesmen, 2 coaches
var _off_st: Array = []
var _card_t := 0.0
var card_mesh: MeshInstance3D
var _var_cancel := false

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

func build(s: TVMatch) -> void:
	sim = s
	msim = s.m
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
	_crowd()
	_extras()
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
	var kits = [[Color(0.0, 0.45, 0.2), Color(0.0, 0.45, 0.2), Color(0.0, 0.45, 0.2)], [Color(0.8, 0.07, 0.1), Color(0.8, 0.07, 0.1), Color(0.8, 0.07, 0.1)]]
	var gks = [[Color(0.95, 0.78, 0.1), Color(0.06, 0.06, 0.08), Color(0.95, 0.78, 0.1)], [Color(0.1, 0.12, 0.2), Color(0.1, 0.12, 0.2), Color(0.1, 0.12, 0.2)]]
	for i in 22:
		var team := i / 11
		var k: Array = gks[team] if i % 11 == 0 else kits[team]
		var g := FBPlayer.new()
		add_child(g)
		g.setup(i % 4, k[0], k[1], 1.0, k[2])
		var kk: int = i % 11
		var num: int = [1, 2, 5, 4, 3, 6, 8, 10, 7, 9, 11][kk]
		if kk == 0:
			g.dress(team, num, k[0], Color(0.05, 0.05, 0.06), k[0], true)
		elif team == 0:
			g.dress(team, num, k[0], Color(0.97, 0.97, 0.97), Color(0.0, 0.36, 0.16))
		else:
			g.dress(team, num, k[0], Color(0.04, 0.04, 0.05), Color(0.7, 0.05, 0.08))
		guys.append(g)
		st.append({"yaw": 0.0 if team == 0 else PI, "idle": "", "next": randf_range(2.0, 6.0)})
	msim.event.connect(_on_event)
	_officials()
	ball_n = MeshInstance3D.new()
	var bs := SphereMesh.new()
	bs.radius = 0.22
	bs.height = 0.44
	ball_n.mesh = bs
	ball_n.material_override = _mat(Color.WHITE, 0.4)
	add_child(ball_n)
	cam = Camera3D.new()
	cam.fov = 30.0
	add_child(cam)
	cam.position = Vector3(0, 13.0, 42.0)
	cam.look_at(Vector3(0, 0, 4), Vector3.UP)

func _p3(i: int) -> Vector3:
	var q: Vector2 = msim.pl[i].pos
	return Vector3(q.x, 0.0, q.y)

func _facing_to(i: int, target: Vector3) -> void:
	var d := target - _p3(i)
	st[i].yaw = atan2(d.x, d.z)

func _clip(i: int, name: String, spd := 1.0) -> void:
	(guys[i] as FBPlayer).play(name, spd, 0.1, true)

# ------------------------------------------------------------------ events -> clips and cuts

func _cut(m: String, t: float, who := -1) -> void:
	mode = m
	_mode_t = t
	if who >= 0:
		focus_i = who
	_shake = randf() * 10.0

func _on_event(kind: String, d: Dictionary) -> void:
	if replaying:
		return
	match kind:
		"pass":
			var i: int = d.i
			var typ: String = msim.restart.get("type", "")
			_facing_to(i, _p3(d.to))
			if typ == "throwin" and msim.state == "play" and (guys[i] as FBPlayer).cur != "fb_throw_in":
				_clip(i, "fb_throw_in")
			elif d.lofted:
				_clip(i, "fb_kick_r" if randf() < 0.7 else "fb_kick_l")
			else:
				_clip(i, "fb_pass_r" if randf() < 0.6 else "fb_pass_l")
		"clear":
			_clip(d.i, "fb_kick_r")
		"shot":
			_exc = maxf(_exc, 0.25)
			var i2: int = d.i
			_facing_to(i2, Vector3(msim.dir[msim.pl[i2].team] * L / 2.0, 0, 0))
			_clip(i2, "fb_volley" if randf() < 0.2 else ("fb_kick_l" if randf() < 0.25 else "fb_kick_r"))
			if not d.penalty and d.dist < 30.0 and randf() < 0.5:
				_cut("goalcam", 2.8, i2)
		"dive":
			var gi: int = d.i
			var yaw: float = st[gi].yaw
			var left := Vector2(cos(yaw), -sin(yaw))
			_clip(gi, "fb_gk_dive_l" if left.y * d.side > 0.0 else "fb_gk_dive_r", 1.15)
		"save":
			_exc = maxf(_exc, 0.4)
			if msim.owner == d.i:
				_clip(d.i, "fb_gk_catch")
			_cut("close", 2.4, d.i)
		"tackle":
			var ti: int = d.i
			_facing_to(ti, _p3(d.victim))
			_clip(ti, "fb_slide_tackle", 1.25)
			if randf() < 0.3:
				_clip(d.victim, "fb_fall", 1.1)
			if randf() < 0.5:
				_cut("track", 2.4, ti)
		"foul":
			_facing_to(d.i, _p3(d.victim))
			_clip(d.i, "fb_slide_tackle", 1.25)
			_clip(d.victim, "fb_fall", 1.0)
			_cut("close", 2.6, d.victim)
		"card":
			_cut("close", 2.8, d.i)
			_card_t = 2.6
			card_mesh.visible = true
			(offs[0] as FBPlayer).play("fb_fist_pump", 1.0, 0.1, true)
		"penalty":
			_cut("goalcam", 6.0, d.get("i", msim.restart.get("taker", 10)))
		"corner":
			_cut("goalcam", 4.0, msim.restart.get("taker", 0))
		"freekick":
			var spot: Vector2 = msim.restart.spot
			if absf(spot.x) > 24.0:
				_cut("goalcam", 4.0, d.i)
			else:
				_cut("main", 4.0)
		"goal":
			_exc = 1.0
			_goal_team = d.team
			_goal_i = d.i
			_goal_t = 4.2
			msim.hold_goal = true
			_cut("close", 4.2, d.i)
			for i in 22:
				var g := guys[i] as FBPlayer
				if msim.pl[i].team == d.team:
					g.play(CELEBS[(i * 3) % CELEBS.size()], 1.0, 0.2, true)
					st[i].yaw = PI * 0.5 + float(i % 5) * 0.4
				else:
					g.play("fb_disappointed" if i % 2 == 0 else "fb_hands_on_hips", 1.0, 0.25, true)
			(guys[d.i] as FBPlayer).play("fb_arms_wide", 1.0, 0.1, true)
		"halftime", "fulltime":
			_cut("main", 8.0)

func _next_cut() -> void:
	var r := randf()
	if r < 0.52:
		_cut("main", randf_range(6.0, 11.0))
	elif r < 0.82:
		_cut("track", randf_range(3.5, 6.0))
	elif r < 0.93:
		_cut("low", randf_range(2.8, 4.2))
	else:
		_cut("close", randf_range(2.4, 3.2), maxi(msim.owner, 0))

# ------------------------------------------------------------------ per frame

func _process(delta: float) -> void:
	if msim == null:
		return
	if _goal_t > 0.0 and not replaying:
		_goal_t -= delta
		if _goal_t <= 0.0:
			_start_replay()
	if replaying:
		_replay(delta)
	else:
		_animate(delta)
		_record(delta)
	var b := Vector3(msim.ball.x, 0.22 + msim.bz, msim.ball.y) if not replaying else ball_n.position
	if not replaying:
		ball_n.position = b
	_exc = maxf(0.0, _exc - delta * (0.12 if _goal_t > 0.0 or replaying else 0.3))
	if crowd_mat != null:
		crowd_mat.set_shader_parameter("excite", _exc)
	_animate_officials(delta)
	_mode_t -= delta
	if OS.has_environment("TVMODE"):
		mode = OS.get_environment("TVMODE")
		if OS.has_environment("TVFOCUS"):
			focus_i = int(OS.get_environment("TVFOCUS"))
		_mode_t = 99.0
	if _mode_t <= 0.0 and not replaying and _goal_t < 0.0:
		_next_cut()
	_camera(delta, b)

func _animate(delta: float) -> void:
	var celebrating: bool = msim.state == "goal"
	var resting: bool = msim.state == "halftime" or msim.state == "fulltime"
	var ball2 := Vector3(msim.ball.x, 0, msim.ball.y)
	for i in guys.size():
		var p: Dictionary = msim.pl[i]
		var g: FBPlayer = guys[i]
		var d: Dictionary = st[i]
		g.tick(delta)
		g.position = _p3(i)
		var sp: float = (p.vel as Vector2).length()
		if not g.busy():
			if celebrating:
				if g.cur not in CELEBS and g.cur != "fb_disappointed" and g.cur != "fb_hands_on_hips" and g.cur != "fb_arms_wide":
					g.play("fb_cheer" if p.team == msim.score.find(msim.score.max()) else "fb_hands_on_hips", 1.0, 0.2)
			elif resting and sp < 1.0:
				d.next -= delta
				if d.idle == "" or d.next <= 0.0:
					d.idle = ["fb_clap", "fb_hands_on_hips", "fb_stretch_side", "fb_lunge_stretch"][randi() % 4]
					d.next = randf_range(3.0, 6.0)
				g.play(d.idle)
			elif sp > 3.4:
				g.play("run", clampf(sp / 5.2, 0.8, 1.5))
				d.yaw = atan2(p.vel.x, p.vel.y)
			elif sp > 0.9:
				g.play("walk", clampf(sp / 1.6, 0.7, 1.4))
				d.yaw = atan2(p.vel.x, p.vel.y)
			elif i % 11 == 0:
				g.play("fb_gk_ready")
				_facing_to(i, ball2)
			else:
				d.next -= delta
				if d.idle == "" or d.next <= 0.0 or g.cur in ["run", "walk"]:
					d.idle = IDLES[randi() % IDLES.size()]
					d.next = randf_range(4.0, 9.0)
				g.play(d.idle)
				_facing_to(i, ball2)
		g.rotation.y = lerp_angle(g.rotation.y, d.yaw, minf(1.0, delta * 9.0))

# ------------------------------------------------------------------ recording and replay

func _record(delta: float) -> void:
	_rec_t += delta
	if _rec_t < 0.05:
		return
	_rec_t = 0.0
	var f := {"p": PackedVector3Array(), "y": PackedFloat32Array(), "c": PackedStringArray(), "a": PackedFloat32Array(), "b": ball_n.position}
	for i in guys.size():
		var g: FBPlayer = guys[i]
		f.p.append(g.position)
		f.y.append(g.rotation.y)
		f.c.append(g.cur)
		f.a.append(g.ap.current_animation_position if g.ap != null else 0.0)
	rec.append(f)
	if rec.size() > 170:
		rec.pop_front()

func _start_replay() -> void:
	if rec.size() < 30:
		_end_replay()
		return
	replaying = true
	sim.replay = true
	_var_cancel = randf() < 0.12
	sim.var_check("VAR", "مراجعة لقطة الهدف...", 9.0)
	_rep_f = float(maxi(0, rec.size() - 150))
	_cut("main", 99.0, _goal_i)
	cam_mode_prev = ""

func _replay(delta: float) -> void:
	_rep_f += delta * 20.0 * 0.6
	var last := float(rec.size() - 1)
	var frac := clampf((_rep_f - float(maxi(0, rec.size() - 150))) / maxf(1.0, last - float(maxi(0, rec.size() - 150))), 0.0, 1.0)
	if _rep_f >= last:
		_end_replay()
		return
	var a := int(_rep_f)
	var bf := minf(a + 1, last)
	var w := _rep_f - float(a)
	var fa: Dictionary = rec[a]
	var fb: Dictionary = rec[int(bf)]
	for i in guys.size():
		var g: FBPlayer = guys[i]
		g.position = (fa.p[i] as Vector3).lerp(fb.p[i], w)
		g.rotation.y = lerp_angle(fa.y[i], fb.y[i], w)
		g.freeze(fa.c[i], fa.a[i])
	ball_n.position = (fa.b as Vector3).lerp(fb.b, w)
	# three angles over the replay
	var want := "main" if frac < 0.4 else ("goalcam" if frac < 0.75 else "track")
	if want != mode:
		_cut(want, 99.0, _goal_i)

func _end_replay() -> void:
	replaying = false
	sim.replay = false
	_goal_t = -1.0
	for i in guys.size():
		(guys[i] as FBPlayer).unfreeze()
	msim.hold_goal = false
	msim.wait = 1.2
	if _var_cancel and msim.score[_goal_team] > 0:
		msim.score[_goal_team] -= 1
		sim.var_check("VAR", "الهدف ملغي - تسلل", 4.0)
		sim._speak("حكم الفيديو يلغي الهدف بداعي التسلل", true, 4.0)
	else:
		sim.var_check("VAR", "الهدف صحيح", 3.0)
	_cut("main", 5.0)

# ------------------------------------------------------------------ camera director

func _camera(delta: float, b: Vector3) -> void:
	var gi: Node3D = guys[focus_i % guys.size()]
	var gp := gi.position
	var want_pos := Vector3.ZERO
	var want_look := Vector3.ZERO
	var fov := 30.0
	var lead := b + Vector3(msim.bv.x, 0, 0) * 0.35 if not replaying else b
	var cx := clampf(lead.x, -38.0, 38.0)
	match mode:
		"close":
			var yaw: float = gi.rotation.y
			var fwd := Vector3(sin(yaw), 0, cos(yaw))
			var side := Vector3(fwd.z, 0, -fwd.x)
			want_look = gp + Vector3(0, 1.62, 0)
			want_pos = want_look + fwd * FACE_DIST + side * 0.55
			fov = 26.0
		"track":
			want_look = Vector3(cx, 0.8, b.z * 0.9)
			want_pos = Vector3(cx - 4.0, 4.2, 27.0)
			fov = 24.0
		"low":
			want_look = Vector3(cx, 1.0, 0)
			want_pos = Vector3(cx + 12.0, 1.3, 30.0)
			fov = 28.0
		"goalcam":
			# elevated camera behind the goal being attacked
			var end_x := L / 2.0 + 15.0
			var sgn := signf(b.x) if absf(b.x) > 6.0 else (1.0 if msim.dir[msim.pl[focus_i].team] > 0.0 else -1.0)
			want_pos = Vector3(sgn * end_x, 5.5, clampf(b.z * 0.4, -6.0, 6.0))
			want_look = Vector3(sgn * (L / 2.0 - 10.0), 1.0, b.z * 0.6)
			fov = 34.0
		_:
			# main tactical camera: high on the halfway line side, panning with the play
			want_pos = Vector3(cx * 0.85, 14.0, 44.0)
			want_look = Vector3(cx, 0.0, 2.0 + b.z * 0.2)
			fov = 27.0
	var k := minf(1.0, delta * (3.0 if mode == "main" else 6.0))
	if cam_mode_prev != mode:
		cam.position = want_pos
		_look = want_look
	cam_mode_prev = mode
	cam.position = cam.position.lerp(want_pos, k)
	_look = _look.lerp(want_look, k)
	var tt := Time.get_ticks_msec() * 0.001 + _shake
	var jitter := Vector3(sin(tt * 1.7), sin(tt * 2.3), 0) * (0.012 if mode == "close" else 0.004)
	cam.fov = lerpf(cam.fov, fov, minf(1.0, delta * 6.0))
	cam.look_at(_look + jitter, Vector3.UP)

func _net_mat() -> StandardMaterial3D:
	var m := _mat(Color(0.9, 0.9, 0.9, 0.18), 1.0)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m

# ------------------------------------------------------------------ crowd, stadium extras, officials

const CROWD_SHADER := """
shader_type spatial;
uniform float excite = 0.0;
varying vec3 col;
void vertex() {
	vec3 w = MODEL_MATRIX[3].xyz;
	float ph = fract(sin(dot(w.xz, vec2(12.9898, 78.233))) * 43758.5453) * 6.2831;
	float j = abs(sin(TIME * (5.0 + ph * 0.5) + ph));
	VERTEX.y += j * 0.5 * excite + sin(TIME * 1.3 + ph) * 0.015;
	col = COLOR.rgb;
}
void fragment() { ALBEDO = col; ROUGHNESS = 0.95; }
"""

func _fan_color(rng: RandomNumberGenerator, x: float) -> Color:
	var r := rng.randf()
	var green := 0.1 + clampf(-x / 35.0, 0.0, 1.0) * 0.7
	var red := 0.1 + clampf(x / 35.0, 0.0, 1.0) * 0.7
	if r < green:
		return Color(0.0, rng.randf_range(0.4, 0.6), 0.2)
	if r < green + red:
		return Color(rng.randf_range(0.7, 0.9), 0.06, 0.1)
	var o := [Color(0.95, 0.95, 0.95), Color(0.1, 0.1, 0.12), Color(0.2, 0.3, 0.55), Color(0.6, 0.6, 0.62), Color(0.85, 0.7, 0.2)]
	return o[rng.randi() % o.size()]

func _crowd() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var spots: Array = []
	for side in [-1.0, 1.0]:
		for tier in 5:
			var top := 1.2 + tier * 1.3
			var z: float = side * (Wd / 2 + 5.1 + tier * 3.0)
			var x := -L / 2.0 - 4.0
			while x < L / 2.0 + 4.0:
				if rng.randf() < 0.9:
					spots.append(Vector3(x + rng.randf_range(-0.2, 0.2), top, z + rng.randf_range(-0.3, 0.3)))
				x += 1.1
	for sx in [-1.0, 1.0]:
		for tier in 5:
			var top2 := 1.2 + tier * 1.3
			var x2: float = sx * (L / 2 + 8.0 + tier * 3.0)
			_box(Vector3(3.0, 1.2, Wd + 8.0), Vector3(x2, 0.6 + tier * 1.3, 0), Color(0.25, 0.25, 0.3))
			var zz := -Wd / 2.0 - 2.0
			while zz < Wd / 2.0 + 2.0:
				if rng.randf() < 0.9:
					spots.append(Vector3(x2 - sx * 0.9 + rng.randf_range(-0.3, 0.3), top2, zz + rng.randf_range(-0.2, 0.2)))
				zz += 1.2
	var sh := Shader.new()
	sh.code = CROWD_SHADER
	crowd_mat = ShaderMaterial.new()
	crowd_mat.shader = sh
	var body := MultiMesh.new()
	var head := MultiMesh.new()
	for mm in [body, head]:
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.instance_count = spots.size()
	var cm := CapsuleMesh.new()
	cm.radius = 0.3
	cm.height = 1.1
	cm.radial_segments = 6
	cm.rings = 2
	body.mesh = cm
	var sm := SphereMesh.new()
	sm.radius = 0.2
	sm.height = 0.4
	sm.radial_segments = 6
	sm.rings = 3
	head.mesh = sm
	var skins := [Color(0.85, 0.65, 0.5), Color(0.7, 0.5, 0.36), Color(0.55, 0.38, 0.26), Color(0.9, 0.72, 0.58)]
	for i in spots.size():
		var sp: Vector3 = spots[i]
		body.set_instance_transform(i, Transform3D(Basis(), sp + Vector3(0, 0.55, 0)))
		body.set_instance_color(i, _fan_color(rng, sp.x))
		head.set_instance_transform(i, Transform3D(Basis(), sp + Vector3(0, 1.25, 0)))
		head.set_instance_color(i, skins[rng.randi() % skins.size()])
	for mm in [body, head]:
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = crowd_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)

func _emit_mat(c: Color) -> StandardMaterial3D:
	var m := _mat(c, 0.5)
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = 2.0
	return m

func _extras() -> void:
	# floodlight towers at the four corners
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var tx: float = sx * (L / 2 + 20.0)
			var tz: float = sz * (Wd / 2 + 24.0)
			_box(Vector3(1.0, 30.0, 1.0), Vector3(tx, 15.0, tz), Color(0.35, 0.35, 0.4))
			var lamp := _box(Vector3(9.0, 4.5, 0.8), Vector3(tx, 31.0, tz), Color(1, 1, 0.9))
			lamp.material_override = _emit_mat(Color(1.0, 0.97, 0.85))
			lamp.look_at_from_position(lamp.position, Vector3(0, 0, 0), Vector3.UP)
	# corner flags
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_box(Vector3(0.05, 1.5, 0.05), Vector3(sx * L / 2, 0.75, sz * Wd / 2), Color(0.95, 0.95, 0.95))
			_box(Vector3(0.35, 0.25, 0.02), Vector3(sx * L / 2 - sx * 0.2, 1.35, sz * Wd / 2), Color(0.95, 0.75, 0.1))
	# technical areas: dugouts on the far touchline
	for sx in [-1.0, 1.0]:
		var dx: float = sx * 13.0
		var dz := -(Wd / 2.0 + 3.4)
		_box(Vector3(9.0, 0.5, 1.0), Vector3(dx, 0.45, dz - 0.6), Color(0.1, 0.1, 0.12))
		_box(Vector3(9.0, 1.9, 0.15), Vector3(dx, 1.0, dz - 1.3), Color(0.15, 0.17, 0.2))
		_box(Vector3(9.4, 0.15, 2.4), Vector3(dx, 2.0, dz - 0.3), Color(0.2, 0.22, 0.26))
	# fourth official's board and the tunnel
	_box(Vector3(2.0, 1.2, 0.1), Vector3(0, 0.8, -(Wd / 2.0 + 2.0)), Color(0.9, 0.5, 0.05))
	_box(Vector3(8.0, 3.2, 3.0), Vector3(0, 1.6, -(Wd / 2.0 + 5.4)), Color(0.04, 0.04, 0.05))
	# big screen behind one goal
	var scr := _box(Vector3(18.0, 7.0, 0.4), Vector3(L / 2.0 + 26.5, 14.0, 0), Color(0.02, 0.03, 0.06))
	scr.material_override = _emit_mat(Color(0.05, 0.15, 0.4))

func _mk_person(model_idx: int, c: Color, trim: Color, pos: Vector3) -> FBPlayer:
	var g := FBPlayer.new()
	add_child(g)
	g.setup(model_idx, c, Color(0.05, 0.05, 0.06), 1.0, Color(0.05, 0.05, 0.06))
	g.position = pos
	return g

func _officials() -> void:
	var neon := Color(0.85, 0.92, 0.1)
	var orange := Color(0.95, 0.45, 0.08)
	var suit := Color(0.07, 0.07, 0.1)
	var ref := _mk_person(3, neon, Color.BLACK, Vector3(0, 0, 8))
	var la := _mk_person(1, orange, Color.BLACK, Vector3(-20, 0, -(Wd / 2.0 + 0.9)))
	var lb := _mk_person(2, orange, Color.BLACK, Vector3(20, 0, Wd / 2.0 + 0.9))
	var ca := _mk_person(0, suit, suit, Vector3(-13, 0, -(Wd / 2.0 + 2.2)))
	var cb := _mk_person(1, suit, suit, Vector3(13, 0, -(Wd / 2.0 + 2.2)))
	ref.dress(-1, -1, neon, Color.BLACK, neon)
	offs = [ref, la, lb, ca, cb]
	for o in offs:
		_off_st.append({"yaw": 0.0, "next": randf_range(2.0, 5.0), "idle": ""})
	ca.rotation.y = 0.0
	cb.rotation.y = 0.0
	(ca as FBPlayer).play("fb_shout_instruct", 1.0, 0.1, true)
	(cb as FBPlayer).play("fb_hands_on_hips", 1.0, 0.1, true)
	card_mesh = MeshInstance3D.new()
	var qm := BoxMesh.new()
	qm.size = Vector3(0.14, 0.2, 0.01)
	card_mesh.mesh = qm
	card_mesh.material_override = _mat(Color(1.0, 0.85, 0.0), 0.5)
	card_mesh.position = Vector3(0.3, 2.35, 0.1)
	card_mesh.visible = false
	ref.add_child(card_mesh)

func _move_off(i: int, target: Vector3, delta: float, maxv: float) -> void:
	var g: FBPlayer = offs[i]
	var d: Dictionary = _off_st[i]
	var v := target - g.position
	v.y = 0.0
	var sp := minf(v.length() * 1.2, maxv)
	g.tick(delta)
	if sp > 0.05:
		g.position += v.normalized() * sp * delta
	if not g.busy():
		if sp > 3.4:
			g.play("run", clampf(sp / 5.2, 0.8, 1.4))
			d.yaw = atan2(v.x, v.z)
		elif sp > 0.9:
			g.play("walk", clampf(sp / 1.6, 0.7, 1.4))
			d.yaw = atan2(v.x, v.z)
		else:
			g.play("standing_still")
	g.rotation.y = lerp_angle(g.rotation.y, d.yaw, minf(1.0, delta * 8.0))

func _animate_officials(delta: float) -> void:
	if offs.is_empty():
		return
	var b := Vector3(msim.ball.x, 0, msim.ball.y)
	var sx := 1.0 if msim.bv.x >= 0.0 else -1.0
	var rt := Vector3(clampf(b.x - sx * 7.0, -L / 2 + 8.0, L / 2 - 8.0), 0, clampf(b.z * 0.5 + 9.0, -20.0, 20.0))
	if absf(b.z) > 14.0:
		rt.z = -signf(b.z) * 9.0 + b.z * 0.4
	_move_off(0, rt, delta, 6.0)
	_move_off(1, Vector3(clampf(b.x, -L / 2.0, 0.0), 0, -(Wd / 2.0 + 0.9)), delta, 6.0)
	_move_off(2, Vector3(clampf(b.x, 0.0, L / 2.0), 0, Wd / 2.0 + 0.9), delta, 6.0)
	for i in [3, 4]:
		var g: FBPlayer = offs[i]
		g.tick(delta)
		if not g.busy():
			var d: Dictionary = _off_st[i]
			d.next -= delta
			if d.next <= 0.0 or g.cur == "":
				g.play(["fb_shout_instruct", "fb_hands_on_hips", "fb_clap", "fb_hands_on_hips"][randi() % 4])
				d.next = randf_range(4.0, 8.0)
	if _card_t > 0.0:
		_card_t -= delta
		if _card_t <= 0.0:
			card_mesh.visible = false
