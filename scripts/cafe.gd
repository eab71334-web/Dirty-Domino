extends Node3D
## Old night cafe built in code: table, hanging lamp, tea, three placeholder players.

const TABLE_Y := 0.75

func _ready() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.015, 0.012, 0.012)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.35, 0.3, 0.4)
	env.ambient_light_energy = 0.35
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var wood := _wood(Color(0.07, 0.04, 0.025), Color(0.2, 0.12, 0.065), 0.45)
	var dark := _wood(Color(0.05, 0.025, 0.012), Color(0.17, 0.08, 0.035), 0.5)
	var felt := _plain(Color(0.045, 0.19, 0.12), 0.95)
	var floor_mat := _wood(Color(0.06, 0.045, 0.035), Color(0.15, 0.11, 0.08), 0.8)
	var wall := _wood(Color(0.12, 0.17, 0.15), Color(0.22, 0.27, 0.23), 0.95)

	box(Vector3(5, 0.1, 5), Vector3(0, -0.05, 0), floor_mat)
	box(Vector3(5, 3, 0.1), Vector3(0, 1.5, -2.2), wall)
	box(Vector3(0.1, 3, 5), Vector3(-2.4, 1.5, 0), wall)
	box(Vector3(0.1, 3, 5), Vector3(2.4, 1.5, 0), wall)
	box(Vector3(5, 0.9, 0.04), Vector3(0, 0.45, -2.13), dark)

	# Table
	box(Vector3(1.5, 0.05, 1.2), Vector3(0, TABLE_Y - 0.032, 0), wood)
	box(Vector3(1.34, 0.01, 1.04), Vector3(0, TABLE_Y - 0.005, 0), felt)
	for s in [-1, 1]:
		box(Vector3(1.5, 0.03, 0.08), Vector3(0, TABLE_Y, s * 0.56), wood)
		box(Vector3(0.08, 0.03, 1.04), Vector3(s * 0.71, TABLE_Y, 0), wood)
		for z in [-1, 1]:
			box(Vector3(0.08, 0.7, 0.08), Vector3(s * 0.66, 0.35, z * 0.51), dark)

	# Shelf with bottles and a window with night light
	box(Vector3(1.6, 0.04, 0.22), Vector3(-1.0, 1.35, -2.05), dark)
	for i in 8:
		var colors := [Color(0.25, 0.1, 0.03), Color(0.05, 0.2, 0.1), Color(0.3, 0.2, 0.05)]
		cylinder(0.04, 0.045, 0.2 + 0.04 * (i % 3), Vector3(-1.65 + i * 0.19, 1.48, -2.05), _plain(colors[i % 3], 0.15))
	var glass := _plain(Color(0.04, 0.07, 0.16), 0.1)
	glass.emission_enabled = true
	glass.emission = Color(0.03, 0.06, 0.15)
	box(Vector3(0.9, 0.8, 0.02), Vector3(1.1, 1.55, -2.14), glass)
	for x in [0.65, 1.1, 1.55]:
		box(Vector3(0.035, 0.84, 0.03), Vector3(x, 1.55, -2.12), dark)
	for y in [1.15, 1.55, 1.95]:
		box(Vector3(0.94, 0.035, 0.03), Vector3(1.1, y, -2.12), dark)

	# Tea glasses
	var tea := _plain(Color(0.55, 0.2, 0.03, 0.85), 0.05)
	tea.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for p in [Vector3(-0.6, 0, 0.4), Vector3(0.6, 0, -0.4), Vector3(-0.58, 0, -0.42), Vector3(0.62, 0, 0.38)]:
		cylinder(0.045, 0.045, 0.006, p + Vector3(0, TABLE_Y + 0.003, 0), _plain(Color(0.7, 0.7, 0.72), 0.2, 0.9))
		cylinder(0.026, 0.02, 0.065, p + Vector3(0, TABLE_Y + 0.04, 0), tea)

	# Opponents (placeholders): right, across, left
	_person(Vector3(1.02, 0, 0), -PI / 2, Color(0.2, 0.09, 0.07))
	_person(Vector3(0, 0, -0.9), 0.0, Color(0.07, 0.1, 0.16))
	_person(Vector3(-1.02, 0, 0), PI / 2, Color(0.12, 0.13, 0.08))

	# Hanging lamp
	cylinder(0.004, 0.004, 1.0, Vector3(0, 2.32, 0), dark)
	var shade := _plain(Color(0.08, 0.2, 0.14), 0.4, 0.5)
	shade.cull_mode = BaseMaterial3D.CULL_DISABLED
	var cone := cylinder(0.06, 0.22, 0.14, Vector3(0, 1.78, 0), shade)
	(cone.mesh as CylinderMesh).cap_bottom = false
	cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bulb := _plain(Color(1, 0.85, 0.5), 0.5)
	bulb.emission_enabled = true
	bulb.emission = Color(1, 0.75, 0.4)
	bulb.emission_energy_multiplier = 3.0
	cylinder(0.035, 0.035, 0.05, Vector3(0, 1.74, 0), bulb).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var spot := SpotLight3D.new()
	spot.position = Vector3(0, 1.72, 0)
	spot.rotation.x = -PI / 2
	spot.spot_range = 3.0
	spot.spot_angle = 62
	spot.light_color = Color(1.0, 0.82, 0.58)
	spot.light_energy = 1.5
	spot.shadow_enabled = true
	add_child(spot)
	var fill := OmniLight3D.new()
	fill.position = Vector3(0, 1.7, 0.2)
	fill.omni_range = 3.5
	fill.light_color = Color(1.0, 0.7, 0.45)
	fill.light_energy = 0.35
	add_child(fill)

func _person(pos: Vector3, yaw: float, shirt: Color) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = yaw
	add_child(root)
	var cloth := _plain(shirt, 0.9)
	var skin := _plain(Color(0.42, 0.26, 0.18), 0.7)
	var torso := CapsuleMesh.new()
	torso.radius = 0.19
	torso.height = 0.65
	_mesh(torso, cloth, Vector3(0, 0.82, 0), root)
	var head := SphereMesh.new()
	head.radius = 0.11
	head.height = 0.25
	_mesh(head, skin, Vector3(0, 1.24, 0.02), root)
	var palm := BoxMesh.new()
	palm.size = Vector3(0.065, 0.022, 0.07)
	var finger := CapsuleMesh.new()
	finger.radius = 0.0085
	finger.height = 0.065
	var arm := CapsuleMesh.new()
	arm.radius = 0.045
	arm.height = 0.34
	for s in [-1, 1]:
		_mesh(arm, cloth, Vector3(s * 0.19, 0.82, 0.18), root).rotation.x = 1.25
		_mesh(palm, skin, Vector3(s * 0.19, 0.787, 0.35), root)
		for f in 4:
			_mesh(finger, skin, Vector3(s * 0.19 - 0.025 + f * 0.0167, 0.785, 0.405), root).rotation.x = PI / 2
	var chair := BoxMesh.new()
	chair.size = Vector3(0.46, 1.0, 0.05)
	_mesh(chair, _plain(Color(0.09, 0.045, 0.02), 0.6), Vector3(0, 0.6, -0.24), root)

func _mesh(mesh: Mesh, mat: Material, pos: Vector3, parent: Node) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi

func box(size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	return _mesh(m, mat, pos, self)

func cylinder(top: float, bottom: float, h: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = h
	return _mesh(m, mat, pos, self)

func _plain(c: Color, rough: float, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m

func _wood(a: Color, b: Color, rough: float) -> StandardMaterial3D:
	var noise := FastNoiseLite.new()
	noise.frequency = 0.02
	noise.fractal_octaves = 4
	var grad := Gradient.new()
	grad.set_color(0, a)
	grad.set_color(1, b)
	var tex := NoiseTexture2D.new()
	tex.width = 512
	tex.height = 512
	tex.noise = noise
	tex.color_ramp = grad
	tex.seamless = true
	var m := _plain(Color.WHITE, rough)
	m.albedo_texture = tex
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(0.7, 4.0, 4.0)
	return m
