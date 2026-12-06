extends Node3D
## Old night cafe built in code: table, hanging lamp, tea, three placeholder players.

const TABLE_Y := 0.75
const Person := preload("res://scripts/person.gd")
const SALEM := preload("res://assets/people/player_salem.glb")
const HAJ := preload("res://assets/people/player_haj.glb")
const MUFTAH := preload("res://assets/people/player_muftah.glb")
const TABLE := preload("res://assets/table/domino_table.glb")
const CHAIR := preload("res://assets/chair/cafe_chair.gltf")

const DOOR := Vector3(-2.25, 0, -1.4)   # where players step in from

var players := {}   # seat index -> Person
var door_pivot: Node3D
var door_light: OmniLight3D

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
	var floor_mat := _wood(Color(0.06, 0.045, 0.035), Color(0.15, 0.11, 0.08), 0.8)
	var wall := _wood(Color(0.12, 0.17, 0.15), Color(0.22, 0.27, 0.23), 0.95)

	box(Vector3(5, 0.1, 5), Vector3(0, -0.05, 0), floor_mat)
	box(Vector3(5, 3, 0.1), Vector3(0, 1.5, -2.2), wall)
	# left wall with a doorway at z = -1.4
	box(Vector3(0.1, 3, 0.65), Vector3(-2.4, 1.5, -2.175), wall)
	box(Vector3(0.1, 3, 3.45), Vector3(-2.4, 1.5, 0.775), wall)
	box(Vector3(0.1, 0.9, 0.9), Vector3(-2.4, 2.55, -1.4), wall)
	box(Vector3(0.14, 2.1, 0.07), Vector3(-2.4, 1.05, -1.885), dark)
	box(Vector3(0.14, 2.1, 0.07), Vector3(-2.4, 1.05, -0.915), dark)
	box(Vector3(0.14, 0.07, 0.97), Vector3(-2.4, 2.135, -1.4), dark)
	var night := _plain(Color(0.03, 0.05, 0.1), 1.0)
	night.emission_enabled = true
	night.emission = Color(0.05, 0.08, 0.17)
	box(Vector3(0.05, 3, 2.4), Vector3(-3.1, 1.5, -1.4), night)
	box(Vector3(1.4, 0.1, 1.4), Vector3(-3.1, -0.05, -1.4), _plain(Color(0.08, 0.08, 0.1), 0.9))
	door_light = OmniLight3D.new()
	door_light.position = Vector3(-2.95, 1.5, -1.4)
	door_light.omni_range = 3.4
	door_light.light_color = Color(0.7, 0.82, 1.0)
	door_light.light_energy = 0.0
	door_light.light_specular = 0.1
	add_child(door_light)
	door_pivot = Node3D.new()
	door_pivot.position = Vector3(-2.38, 0, -1.85)
	add_child(door_pivot)
	var leaf := BoxMesh.new()
	leaf.size = Vector3(0.045, 2.07, 0.88)
	_mesh(leaf, dark, Vector3(0, 1.035, 0.44), door_pivot)
	var knob := SphereMesh.new()
	knob.radius = 0.03
	knob.height = 0.06
	_mesh(knob, _plain(Color(0.7, 0.55, 0.2), 0.3, 0.9), Vector3(0.045, 1.0, 0.8), door_pivot)
	box(Vector3(0.1, 3, 5), Vector3(2.4, 1.5, 0), wall)
	box(Vector3(5, 0.9, 0.04), Vector3(0, 0.45, -2.13), dark)

	# Table: "Domino's Table" by Jorgemorillo (CC BY 4.0), see CREDITS.md.
	# Model felt is at y=0.984 and its feet at y=-1; squash it to TABLE_Y.
	var table: Node3D = TABLE.instantiate()
	var sy := TABLE_Y / 1.984
	table.scale = Vector3(1.0, sy, 1.0)
	table.position.y = TABLE_Y - 0.984 * sy
	add_child(table)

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
		cylinder(0.045, 0.045, 0.006, p + Vector3(0, TABLE_Y + 0.009, 0), _plain(Color(0.7, 0.7, 0.72), 0.2, 0.9))
		cylinder(0.026, 0.02, 0.065, p + Vector3(0, TABLE_Y + 0.046, 0), tea)

	# Opponents: right, across, left
	players[1] = _person(Vector3(1.02, 0, 0), -PI / 2, SALEM, Color(0.03, 0.03, 0.035),
		[DOOR, Vector3(-1.75, 0, -1.55), Vector3(1.7, 0, -1.55), Vector3(1.7, 0, -0.6)], -0.6)
	players[2] = _person(Vector3(0, 0, -0.9), 0.0, HAJ, Color(0.75, 0.73, 0.68),
		[DOOR, Vector3(-1.7, 0, -1.3), Vector3(-0.6, 0, -1.3)], -0.6)
	players[3] = _person(Vector3(-1.02, 0, 0), PI / 2, MUFTAH, Color(0.22, 0.025, 0.03),
		[DOOR, Vector3(-1.8, 0, -1.0)], 0.6)
	# our own arms
	var me := Person.new()
	me.first_person = true
	me.position = Vector3(0, 0, 1.04)
	me.rotation.y = PI
	me.setup(SALEM, Color.BLACK)
	add_child(me)
	players[0] = me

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
	spot.light_energy = 0.8
	spot.light_specular = 0.1
	spot.shadow_enabled = true
	add_child(spot)
	var fill := OmniLight3D.new()
	fill.position = Vector3(0, 1.7, 0.2)
	fill.omni_range = 3.5
	fill.light_color = Color(1.0, 0.7, 0.45)
	fill.light_energy = 0.2
	fill.light_specular = 0.1
	add_child(fill)

func _person(pos: Vector3, yaw: float, scene: PackedScene, cap: Color, entry: Array, side: float) -> Node3D:
	# the chair stays put when the player walks in, so it is not their child
	var chair: Node3D = CHAIR.instantiate()
	chair.position = pos + Vector3(0, 0, -0.08).rotated(Vector3.UP, yaw)
	chair.rotation.y = yaw
	add_child(chair)
	var root := Person.new()
	root.position = pos
	root.rotation.y = yaw
	root.entry = entry
	root.side_x = side
	root.setup(scene, cap)
	add_child(root)
	return root

## Everyone but us starts outside, hidden, ready to walk in.
func prepare_entries() -> void:
	for p in [1, 2, 3]:
		players[p].prepare_entry()

func open_door(time := 1.3) -> void:
	var tw := create_tween().set_parallel()
	tw.tween_property(door_pivot, "rotation:y", 1.75, time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(door_light, "light_energy", 1.0, time * 1.5)

func close_door(time := 1.0) -> void:
	var tw := create_tween().set_parallel()
	tw.tween_property(door_pivot, "rotation:y", 0.0, time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(door_light, "light_energy", 0.0, time)

func door_closed_now() -> void:
	door_pivot.rotation.y = 0.0
	door_light.light_energy = 0.0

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
