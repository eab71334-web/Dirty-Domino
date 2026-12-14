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
	env.ambient_light_energy = 0.7
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-1.0, 0.5, 0)
	sun.light_energy = 1.1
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
		_box(Vector3(2.0, 2.4, 7.3), Vector3(sgn * (L / 2 + 1.1), 1.2, 0), Color(0.8, 0.8, 0.8, 0.5)).material_override = _mat(Color(0.7, 0.7, 0.7), 1.0)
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
	# players
	var kit := [Color(0.1, 0.8, 0.25), Color(0.9, 0.12, 0.1)]
	var skin := _mat(Color(0.85, 0.65, 0.5))
	for p in sim.pl:
		var g := Node3D.new()
		var body := MeshInstance3D.new()
		var cap := CapsuleMesh.new()
		cap.radius = 0.4
		cap.height = 1.5
		body.mesh = cap
		body.material_override = _mat(kit[p.team])
		body.position.y = 1.1
		g.add_child(body)
		var head := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = 0.28
		sp.height = 0.56
		head.mesh = sp
		head.material_override = skin
		head.position.y = 2.1
		g.add_child(head)
		add_child(g)
		guys.append(g)
	ball_n = MeshInstance3D.new()
	var bs := SphereMesh.new()
	bs.radius = 0.4
	bs.height = 0.8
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
	for i in guys.size():
		var p: Dictionary = sim.pl[i]
		var g: Node3D = guys[i]
		var pos := _to3(p.p)
		g.position = pos
		var sp: float = (p.v as Vector2).length()
		if sp > 3.0:
			g.rotation.y = lerp_angle(g.rotation.y, atan2(p.v.x, p.v.y), delta * 8.0)
		g.get_child(0).position.y = 1.1 + absf(sin(Time.get_ticks_msec() * 0.012 + i)) * 0.18 * clampf(sp / 40.0, 0.0, 1.0)
		g.get_child(0).rotation.x = clampf(sp / 40.0, 0.0, 1.0) * 0.18
	var b := _to3(sim.ball)
	var fly := sim.ball_v.length() > 4.0
	b.y = 0.4 + (absf(sin(Time.get_ticks_msec() * 0.01)) * 1.2 if fly else 0.0)
	ball_n.position = b
	_cx = lerpf(_cx, clampf(b.x, -34.0, 34.0), delta * 1.6)
	cam.position = Vector3(_cx, 26.0, 46.0)
	cam.look_at(Vector3(_cx, 0.0, 2.0), Vector3.UP)
