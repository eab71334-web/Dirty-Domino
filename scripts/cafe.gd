extends Node3D
## Old Libyan night cafe built in code: table, bar with owner, decor, ambience,
## background customers and the players' seats.

const TABLE_Y := 0.75
const Person := preload("res://scripts/person.gd")
const FONT := preload("res://fonts/DejaVuSans-Bold.ttf")
const SALEM := preload("res://assets/people/cafe_04.glb")
const HAJ := preload("res://assets/people/cafe_03.glb")
const OWNER := preload("res://assets/people/cafe_08.glb")
const ME := preload("res://assets/people/cafe_02.glb")
const MUFTAH := preload("res://assets/people/cafe_06.glb")
const P9 := preload("res://assets/people/cafe_09.glb")
const P10 := preload("res://assets/people/cafe_10.glb")
const P11 := preload("res://assets/people/cafe_11.glb")
const P12 := preload("res://assets/people/cafe_12.glb")
const P13 := preload("res://assets/people/cafe_13.glb")
const P14 := preload("res://assets/people/cafe_14.glb")
const TABLE := preload("res://assets/table/domino_table.glb")
const CHAIR := preload("res://assets/chair/cafe_chair.gltf")
const FLOOR_T := preload("res://assets/tex/floor_tile.jpg")
const WALL_T := preload("res://assets/tex/wall_plaster.jpg")
const SAND_C := preload("res://assets/tex/wall_sand_c.jpg")
const SAND_N := preload("res://assets/tex/wall_sand_n.jpg")
const SAND_R := preload("res://assets/tex/wall_sand_r.jpg")
const BRICK_C := preload("res://assets/tex/wall_brick_c.jpg")
const BRICK_N := preload("res://assets/tex/wall_brick_n.jpg")
const BRICK_R := preload("res://assets/tex/wall_brick_r.jpg")
const RUG_T := preload("res://assets/tex/rug.jpg")
const POSTERS := [
	preload("res://assets/tex/poster_palm.jpg"),
	preload("res://assets/tex/poster_sea.jpg"),
	preload("res://assets/tex/poster_calendar.jpg"),
]

const DOOR := Vector3(-2.25, 0, -1.4)   # where players step in from
const BACK_Z := -3.25                   # inner face of the back wall
const HOME := Vector3(1.4, 0, -2.6)     # owner's spot behind the counter
## where each seat's drink is put down: on the wooden rim, to their right
## (table coordinates). RIM_Y lifts it from the felt level to the wood.
const RIM_Y := 0.012
## the round cup holes in the table's corners; each seat uses the one on its right
const HOLE := {0: Vector3(0.62, 0, 0.38), 1: Vector3(0.6, 0, -0.4),
	2: Vector3(-0.58, 0, -0.42), 3: Vector3(-0.6, 0, 0.4)}
const HANDLE := Vector3(0.0505, 0.034, 0.0)   # the finger goes through the loop of the cup handle
const CUP_SPOT := {0: Vector3(0.67, 0, 0.5), 1: Vector3(0.67, 0, -0.3),
	2: Vector3(-0.45, 0, -0.67), 3: Vector3(-0.67, 0, -0.3)}

signal delivered(seat: int, kind: String)
signal sipped(seat: int, level: float)
signal clink(kind: String)   # "cup" (cup set on its saucer) or "saucer" (saucer set on the table)

var players := {}   # seat index -> Person
var door_pivot: Node3D
var door_light: OmniLight3D
var owner_npc: Node3D
var cups := {}      # seat -> drink node on the table
var sipping := {}   # seat -> true while they are drinking
var saucers := {}   # seat -> white saucer left on the table while the cup is lifted
var fan: Node3D
var clock_min: Node3D
var clock_hour: Node3D
var clock_sec: Node3D
var spot: SpotLight3D
var pools: Array = []
var _dip := 0.0
var bulbs: Array = []
var _t := 0.0
var _last_sec := -1
var curtains: Array = []
var tv_mat: StandardMaterial3D
var tv_match: TVMatch
signal tv_goal(team: int)
var cat_body: Node3D
var ac_led: StandardMaterial3D

func _ready() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.015, 0.012, 0.012)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.4, 0.34, 0.42)
	env.ambient_light_energy = 0.4
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	_room()
	_table()
	_bar()
	_decor()
	_props()
	_bathroom()
	_bar_pro()
	_roshan()
	_signs()
	_lights()
	_atmosphere()
	_felt_logo()
	_people()

func _process(delta: float) -> void:
	_t += delta
	# lamps breathe; now and then the old wiring dips for a blink
	_dip = maxf(0.0, _dip - delta * 6.0)
	if randf() < delta * 0.12:
		_dip = randf_range(0.25, 0.5)
	for i in pools.size():
		pools[i].light_energy = 0.45 * (1.0 + 0.06 * sin(_t * 2.1 + i * 2.0) - _dip * 0.6)
	if spot:
		spot.light_energy = (0.8 + sin(_t * 9.0) * 0.01 + sin(_t * 23.0) * 0.008) * (1.0 - _dip * 0.35)
	if fan:
		fan.rotation.y += delta * 1.6
	for i in curtains.size():
		curtains[i].scale.x = 1.0 + 0.05 * sin(_t * 0.7 + i * 2.1) + 0.015 * sin(_t * 1.9 + i)
		curtains[i].rotation.z = 0.012 * sin(_t * 0.9 + i * 1.3)
	if tv_mat:
		tv_mat.albedo_color = Color.WHITE * (0.92 + 0.05 * sin(_t * 31.0))
	if cat_body:
		cat_body.scale = Vector3(1.0, 1.0 + 0.045 * sin(_t * 1.7), 1.0 + 0.02 * sin(_t * 1.7))
	if ac_led:
		ac_led.emission_energy_multiplier = 1.5 if fmod(_t, 3.0) < 2.5 else 0.2
	for i in bulbs.size():
		bulbs[i].emission_energy_multiplier = 1.7 + 0.5 * sin(_t * 1.8 + i * 1.7)
	var now := Time.get_time_dict_from_system()
	if clock_sec and now.second != _last_sec:
		_last_sec = now.second
		clock_sec.rotation.z = -TAU * now.second / 60.0
		clock_min.rotation.z = -TAU * (now.minute + now.second / 60.0) / 60.0
		clock_hour.rotation.z = -TAU * ((now.hour % 12) + now.minute / 60.0) / 12.0

# ------------------------------------------------------------------ room

func _room() -> void:
	var plaster := _pbr(SAND_C, SAND_N, SAND_R, 0.5, Color(0.86, 0.8, 0.7))
	var brick := _pbr(BRICK_C, BRICK_N, BRICK_R, 0.6, Color(0.8, 0.72, 0.68))
	var paint := _plain(Color(0.07, 0.16, 0.14), 0.8)
	var dark := _wood(Color(0.05, 0.025, 0.012), Color(0.17, 0.08, 0.035), 0.5)
	var tiles := _textured(FLOOR_T, 1.25, Color(0.68, 0.65, 0.62), 0.55)
	box(Vector3(5, 0.1, 5.8), Vector3(0, -0.05, -0.4), tiles)
	box(Vector3(5, 0.1, 5.8), Vector3(0, 3.05, -0.4), _plain(Color(0.09, 0.08, 0.07), 1.0))
	# back wall, with a doorway to the kitchen at x -2.45 .. -1.75
	box(Vector3(4.25, 3, 0.1), Vector3(0.375, 1.5, BACK_Z - 0.05), brick)
	box(Vector3(0.05, 3, 0.1), Vector3(-2.475, 1.5, BACK_Z - 0.05), brick)
	box(Vector3(0.7, 0.9, 0.1), Vector3(-2.1, 2.55, BACK_Z - 0.05), brick)
	box(Vector3(4.25, 0.9, 0.04), Vector3(0.375, 0.45, BACK_Z + 0.02), paint)
	box(Vector3(4.25, 0.04, 0.06), Vector3(0.375, 0.9, BACK_Z + 0.03), dark)
	box(Vector3(0.07, 2.1, 0.12), Vector3(-1.745, 1.05, BACK_Z - 0.02), dark)
	box(Vector3(0.07, 2.1, 0.12), Vector3(-2.455, 1.05, BACK_Z - 0.02), dark)
	box(Vector3(0.78, 0.07, 0.12), Vector3(-2.1, 2.135, BACK_Z - 0.02), dark)
	# right wall
	box(Vector3(0.1, 3, 5.8), Vector3(2.4, 1.5, -0.4), plaster)
	box(Vector3(0.04, 0.9, 5.7), Vector3(2.33, 0.45, -0.4), paint)
	box(Vector3(0.06, 0.04, 5.7), Vector3(2.32, 0.9, -0.4), dark)
	# left wall with a doorway at z = -1.4
	box(Vector3(0.1, 3, 1.4), Vector3(-2.4, 1.5, -2.55), plaster)
	# the long left wall has the roshan window at z 1.45 .. 2.35 (y 0.95 .. 2.45)
	box(Vector3(0.1, 3, 2.4), Vector3(-2.4, 1.5, 0.25), plaster)
	box(Vector3(0.1, 3, 0.15), Vector3(-2.4, 1.5, 2.425), plaster)
	box(Vector3(0.1, 0.95, 0.9), Vector3(-2.4, 0.475, 1.9), plaster)
	box(Vector3(0.1, 0.55, 0.9), Vector3(-2.4, 2.725, 1.9), plaster)
	box(Vector3(0.1, 0.9, 0.9), Vector3(-2.4, 2.55, -1.4), plaster)
	box(Vector3(0.04, 0.9, 1.4), Vector3(-2.33, 0.45, -2.55), paint)
	box(Vector3(0.04, 0.9, 3.45), Vector3(-2.33, 0.45, 0.775), paint)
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
	# rug under the table
	var rug := _plain(Color(0.8, 0.75, 0.72), 1.0)
	rug.albedo_texture = RUG_T
	box(Vector3(1.7, 0.012, 2.55), Vector3(0, 0.006, 0.0), rug)

func _table() -> void:
	# "Domino's Table" by Jorgemorillo (CC BY 4.0), see CREDITS.md.
	# Model felt is at y=0.984 and its feet at y=-1; squash it to TABLE_Y.
	var table: Node3D = TABLE.instantiate()
	var sy := TABLE_Y / 1.984
	table.scale = Vector3(1.0, sy, 1.0)
	table.position.y = TABLE_Y - 0.984 * sy
	add_child(table)

# ------------------------------------------------------------------ bar

func _bar() -> void:
	var wood := _wood(Color(0.07, 0.04, 0.025), Color(0.2, 0.12, 0.065), 0.45)
	var dark := _wood(Color(0.05, 0.025, 0.012), Color(0.17, 0.08, 0.035), 0.5)
	var top := _wood(Color(0.16, 0.09, 0.045), Color(0.34, 0.2, 0.1), 0.3)
	var brass := _plain(Color(0.78, 0.6, 0.25), 0.35, 0.5)
	var chrome := _plain(Color(0.78, 0.8, 0.82), 0.3, 0.5)
	var cx := 1.375
	# front counter
	box(Vector3(1.85, 1.0, 0.5), Vector3(cx, 0.5, -2.1), wood)
	box(Vector3(1.95, 0.05, 0.62), Vector3(cx, 1.025, -2.1), top)
	for i in 4:
		box(Vector3(0.38, 0.66, 0.02), Vector3(0.7 + i * 0.46, 0.5, -1.84), dark)
	cylinder(0.025, 0.025, 1.85, Vector3(cx, 0.12, -1.8), brass).rotation.z = PI / 2
	# back unit and shelves
	box(Vector3(2.0, 0.95, 0.36), Vector3(1.4, 0.475, -3.06), wood)
	box(Vector3(2.0, 0.04, 0.38), Vector3(1.4, 0.96, -3.06), top)
	for y in [1.5, 1.9]:
		box(Vector3(2.0, 0.04, 0.24), Vector3(1.4, y, -3.12), dark)
	var cup_mat := _plain(Color(0.88, 0.86, 0.8), 0.3)
	for i in 10:
		var x := 0.55 + i * 0.19
		cylinder(0.035, 0.026, 0.05, Vector3(x, 1.545, -3.12), cup_mat)
		if i % 2 == 0:
			cylinder(0.07, 0.07, 0.012, Vector3(x, 1.945, -3.12), cup_mat)
		else:
			cylinder(0.032, 0.026, 0.07, Vector3(x, 1.955, -3.12), _glass(Color(0.75, 0.8, 0.85, 0.4)))
	# espresso machine
	var mx := 0.95
	box(Vector3(0.62, 0.34, 0.42), Vector3(mx, 1.14, -3.06), chrome)
	cylinder(0.14, 0.14, 0.5, Vector3(mx, 1.4, -3.06), chrome).rotation.z = PI / 2
	box(Vector3(0.62, 0.04, 0.3), Vector3(mx, 0.99, -2.92), _plain(Color(0.1, 0.1, 0.1), 0.6))
	for gx in [-0.17, 0.17]:
		cylinder(0.04, 0.04, 0.05, Vector3(mx + gx, 1.0 + 0.1, -2.82), _plain(Color(0.05, 0.05, 0.05), 0.5))
		cylinder(0.024, 0.024, 0.07, Vector3(mx + gx, 1.1, -2.78), cup_mat)
	var gauge := _plain(Color(0.95, 0.93, 0.85), 0.4)
	gauge.emission_enabled = true
	gauge.emission = Color(0.3, 0.28, 0.22)
	var g := cylinder(0.035, 0.035, 0.01, Vector3(mx, 1.2, -2.848), gauge)
	g.rotation.x = PI / 2
	var lamp := _plain(Color(1, 0.1, 0.05), 0.5)
	lamp.emission_enabled = true
	lamp.emission = Color(1.0, 0.15, 0.05)
	lamp.emission_energy_multiplier = 2.0
	sphere(0.012, Vector3(mx + 0.2, 1.24, -2.848), lamp)
	var wand := cylinder(0.008, 0.008, 0.22, Vector3(mx + 0.33, 1.06, -2.86), chrome)
	wand.rotation.z = -0.25
	_steam(Vector3(mx + 0.37, 0.97, -2.86), 0.7, 10)
	# tea kettles on the counter
	for i in 3:
		var kx := 1.65 + i * 0.22
		cylinder(0.075, 0.095, 0.17, Vector3(kx, 1.135, -2.1), brass)
		cylinder(0.05, 0.075, 0.03, Vector3(kx, 1.24, -2.1), brass)
		sphere(0.02, Vector3(kx, 1.27, -2.1), brass)
		var spout := cylinder(0.012, 0.02, 0.12, Vector3(kx + 0.1, 1.17, -2.1), brass)
		spout.rotation.z = -0.9
	box(Vector3(0.75, 0.04, 0.3), Vector3(1.88, 1.06, -2.1), _plain(Color(0.08, 0.08, 0.08), 0.6))
	_steam(Vector3(1.99, 1.38, -2.1), 0.8, 8)
	# tray of tea glasses, sugar, old register
	var glass := _glass(Color(0.6, 0.25, 0.04, 0.8))
	cylinder(0.14, 0.14, 0.012, Vector3(0.95, 1.056, -2.05), chrome)
	for i in 6:
		var a := TAU * i / 6.0
		cylinder(0.026, 0.02, 0.06, Vector3(0.95 + cos(a) * 0.07, 1.09, -2.05 + sin(a) * 0.07), glass)
	cylinder(0.05, 0.05, 0.1, Vector3(0.62, 1.1, -2.2), _glass(Color(0.85, 0.85, 0.85, 0.5)))
	# radio on the back unit
	var rm := _plain(Color(0.2, 0.1, 0.05), 0.6)
	box(Vector3(0.3, 0.18, 0.12), Vector3(0.52, 1.07, -3.05), rm)
	var dial := _plain(Color(1.0, 0.7, 0.3), 0.6)
	dial.emission_enabled = true
	dial.emission = Color(1.0, 0.65, 0.25)
	dial.emission_energy_multiplier = 1.5
	box(Vector3(0.14, 0.04, 0.005), Vector3(0.58, 1.09, -2.987), dial)
	cylinder(0.05, 0.05, 0.005, Vector3(0.46, 1.06, -2.987), _plain(Color(0.05, 0.04, 0.03), 0.9)).rotation.x = PI / 2
	cylinder(0.003, 0.003, 0.25, Vector3(0.62, 1.28, -3.05), chrome).rotation.z = -0.5
	# trash bin with a few paper balls
	cylinder(0.12, 0.1, 0.34, Vector3(0.1, 0.17, -2.95), _plain(Color(0.12, 0.12, 0.13), 0.8))
	for p in [Vector3(0.0, 0.03, -2.75), Vector3(0.28, 0.03, -2.84), Vector3(-0.1, 0.03, -2.6)]:
		sphere(0.035, p, _plain(Color(0.8, 0.78, 0.72), 1.0))
	# the owner
	owner_npc = Person.new()
	owner_npc.standing = true
	owner_npc.cloth_tint = Color(0.85, 0.78, 0.62)
	owner_npc.position = HOME
	owner_npc.chatter = true
	owner_npc.fabrics = ["f019", "f003", "f003"]
	owner_npc.colours = [Color(0.45, 0.58, 0.3), Color(0.15, 0.13, 0.1), Color(0.05, 0.04, 0.03)]
	owner_npc.setup(OWNER, Color(0.85, 0.82, 0.74))
	add_child(owner_npc)
	# signs
	_gilded("مقهى الأصحاب", Vector3(1.3, 2.47, BACK_Z + 0.025), 0.0, Vector2(1.15, 0.42))
	for dx in [-0.48, 0.48]:
		_rod(Vector3(1.3 + dx, 2.68, BACK_Z + 0.03), Vector3(1.3 + dx, 2.96, BACK_Z + 0.03), 0.004, _plain(Color(0.2, 0.2, 0.2), 0.5, 0.7))
	_menu_board(Vector3(2.33, 1.75, -2.6), -PI / 2)

# ------------------------------------------------------------------ bathroom

func _bathroom() -> void:
	var tile := _tile_mat(Color(0.82, 0.88, 0.9), Color(0.5, 0.56, 0.6), 6.0)
	var floor_t := _tile_mat(Color(0.35, 0.38, 0.4), Color(0.18, 0.2, 0.22), 5.0)
	var white := _plain(Color(0.94, 0.94, 0.92), 0.18)
	var chrome := _plain(Color(0.82, 0.84, 0.86), 0.2, 0.8)
	var dark := _wood(Color(0.05, 0.025, 0.012), Color(0.17, 0.08, 0.035), 0.5)
	var x0 := -3.45
	var x1 := -1.45
	var z0 := BACK_Z - 0.1
	var z1 := -4.65
	var cx := (x0 + x1) * 0.5
	var cz := (z0 + z1) * 0.5
	box(Vector3(x1 - x0, 0.1, z0 - z1), Vector3(cx, -0.05, cz), floor_t)
	box(Vector3(x1 - x0, 0.06, z0 - z1), Vector3(cx, 2.78, cz), _plain(Color(0.8, 0.8, 0.78), 0.9))
	box(Vector3(x1 - x0, 2.8, 0.06), Vector3(cx, 1.4, z1 - 0.03), tile)          # far wall (sink wall)
	box(Vector3(0.06, 2.8, z0 - z1), Vector3(x0 - 0.03, 1.4, cz), tile)           # left wall
	box(Vector3(0.06, 2.8, z0 - z1), Vector3(x1 + 0.03, 1.4, cz), tile)           # right wall
	# sink with mirror on the far wall (the first thing you see through the doorway)
	var sx := -2.75
	box(Vector3(0.5, 0.06, 0.38), Vector3(sx, 0.86, z1 + 0.2), white)
	box(Vector3(0.14, 0.78, 0.2), Vector3(sx, 0.42, z1 + 0.16), white)
	box(Vector3(0.38, 0.015, 0.26), Vector3(sx, 0.895, z1 + 0.2), _plain(Color(0.88, 0.9, 0.9), 0.15))
	cylinder(0.012, 0.012, 0.13, Vector3(sx, 0.95, z1 + 0.06), chrome)
	cylinder(0.01, 0.01, 0.09, Vector3(sx, 1.01, z1 + 0.1), chrome).rotation.x = PI / 2
	for kx in [-0.07, 0.07]:
		cylinder(0.018, 0.018, 0.03, Vector3(sx + kx, 0.915, z1 + 0.06), chrome)
	var mirror := _plain(Color(0.78, 0.86, 0.9), 0.05, 0.4)
	mirror.emission_enabled = true
	mirror.emission = Color(0.25, 0.3, 0.33)
	box(Vector3(0.5, 0.7, 0.012), Vector3(sx, 1.55, z1 + 0.012), dark)
	box(Vector3(0.46, 0.66, 0.008), Vector3(sx, 1.55, z1 + 0.02), mirror)
	# toilet next to it
	var tx := -3.2
	cylinder(0.17, 0.12, 0.2, Vector3(tx, 0.3, z1 + 0.34), white).scale = Vector3(1.0, 1.0, 1.3)
	cylinder(0.185, 0.185, 0.03, Vector3(tx, 0.41, z1 + 0.34), _plain(Color(0.2, 0.15, 0.1), 0.4)).scale = Vector3(1.0, 1.0, 1.3)
	box(Vector3(0.38, 0.38, 0.15), Vector3(tx, 0.62, z1 + 0.09), white)
	cylinder(0.025, 0.025, 0.02, Vector3(tx, 0.82, z1 + 0.09), chrome)
	cylinder(0.055, 0.055, 0.12, Vector3(tx + 0.3, 0.8, z1 + 0.07), _plain(Color(0.92, 0.92, 0.9), 0.9)).rotation.z = PI / 2
	# hand dryer, bin
	box(Vector3(0.3, 0.45, 0.02), Vector3(sx + 0.55, 1.2, z1 + 0.012), _plain(Color(0.7, 0.7, 0.72), 0.3, 0.5))
	box(Vector3(0.18, 0.25, 0.14), Vector3(sx + 0.55, 1.2, z1 + 0.09), white)
	cylinder(0.09, 0.075, 0.26, Vector3(x0 + 0.2, 0.13, z0 - 0.25), _plain(Color(0.2, 0.22, 0.25), 0.6))
	# cool white light
	var bl := OmniLight3D.new()
	bl.position = Vector3(cx, 2.4, cz)
	bl.omni_range = 2.4
	bl.light_energy = 1.1
	bl.light_color = Color(0.85, 0.92, 1.0)
	bl.light_specular = 0.2
	add_child(bl)
	sphere(0.05, Vector3(cx, 2.68, cz), _glow(Color(0.9, 0.95, 1.0), 3.0)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# the door leaf, hinged on the right jamb and standing open into the bathroom
	var pv := Node3D.new()
	pv.position = Vector3(-1.78, 0, BACK_Z - 0.01)
	pv.rotation.y = -1.35
	add_child(pv)
	_mesh(_bm(Vector3(0.68, 2.05, 0.04)).call(), dark, Vector3(-0.34, 1.025, 0), pv)
	_mesh(SphereMesh.new(), _plain(Color(0.78, 0.6, 0.25), 0.3, 0.8), Vector3(-0.62, 1.0, 0.03), pv).scale = Vector3(0.05, 0.05, 0.05)

# ------------------------------------------------------------------ waiter's station

func _bar_pro() -> void:
	var steel := _plain(Color(0.78, 0.8, 0.82), 0.25, 0.75)
	var dsteel := _plain(Color(0.3, 0.31, 0.33), 0.4, 0.6)
	var black := _plain(Color(0.04, 0.04, 0.045), 0.4)
	var brass := _plain(Color(0.78, 0.6, 0.25), 0.3, 0.7)
	var glass := _glass(Color(0.75, 0.85, 0.9, 0.28))
	var white := _plain(Color(0.92, 0.92, 0.88), 0.6)
	var top := 1.05
	# LED strips under both shelves
	for y in [1.48, 1.88]:
		_sb(Vector3(1.95, 0.012, 0.02), Vector3(1.4, y, -3.0), _glow(Color(1.0, 0.82, 0.5), 2.0))
	# POS terminal with a lit touch screen, receipt printer and cash drawer (replaces the old register)
	var img := Image.create(64, 40, false, Image.FORMAT_RGB8)
	img.fill(Color(0.07, 0.1, 0.16))
	var cols := [Color(0.85, 0.5, 0.1), Color(0.15, 0.55, 0.3), Color(0.2, 0.45, 0.8), Color(0.7, 0.2, 0.2), Color(0.5, 0.35, 0.7), Color(0.9, 0.75, 0.2)]
	for i in 12:
		var tx := 3 + (i % 4) * 15
		var ty := 6 + (i / 4) * 11
		for yy in 9:
			for xx in 13:
				img.set_pixel(tx + xx, ty + yy, cols[i % 6])
	for xx in 64:
		for yy in 4:
			img.set_pixel(xx, yy, Color(0.2, 0.25, 0.35))
	var scr := _plain(Color.WHITE, 0.2)
	scr.albedo_texture = ImageTexture.create_from_image(img)
	scr.emission_enabled = true
	scr.emission_texture = scr.albedo_texture
	scr.emission_energy_multiplier = 0.9
	var px := 2.12
	box(Vector3(0.3, 0.07, 0.26), Vector3(px, top + 0.035, -2.28), black)                    # drawer
	box(Vector3(0.05, 0.16, 0.05), Vector3(px, top + 0.15, -2.3), dsteel)
	var sc := box(Vector3(0.26, 0.17, 0.014), Vector3(px, top + 0.26, -2.31), black)
	sc.rotation.x = -0.3
	var sf := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.24, 0.15)
	sf.mesh = qm
	sf.material_override = scr
	sf.position = Vector3(0, 0, 0.0075)
	sc.add_child(sf)
	box(Vector3(0.11, 0.1, 0.12), Vector3(px - 0.22, top + 0.05, -2.28), black)               # receipt printer
	box(Vector3(0.05, 0.003, 0.09), Vector3(px - 0.22, top + 0.115, -2.26), white).rotation.x = -0.2
	# order ticket rail with slips
	box(Vector3(0.6, 0.012, 0.012), Vector3(1.75, 1.32, -2.4), steel)
	for sx in [-0.3, 0.3]:
		box(Vector3(0.012, 0.28, 0.012), Vector3(1.75 + sx, 1.18, -2.4), steel)
	for i in 5:
		var tk := box(Vector3(0.05, 0.1 + 0.03 * (i % 3), 0.002), Vector3(1.52 + i * 0.1, 1.27 - 0.015 * (i % 3), -2.385), white)
		tk.rotation.z = 0.03 * (i - 2)
	# stack of serving trays and a brass bell at the pick-up end
	for i in 5:
		cylinder(0.14, 0.14, 0.008, Vector3(0.58, top + 0.01 + i * 0.012, -2.0), steel)
	cylinder(0.035, 0.035, 0.012, Vector3(0.58, top + 0.01, -1.9), brass)
	var dome := sphere(0.032, Vector3(0.58, top + 0.02, -1.9), brass)
	dome.scale = Vector3(1, 0.75, 1)
	sphere(0.008, Vector3(0.58, top + 0.05, -1.9), brass)
	# glass pastry case
	var cxp := 1.3
	box(Vector3(0.44, 0.02, 0.3), Vector3(cxp, top + 0.01, -2.22), dsteel)
	for sx in [-0.21, 0.21]:
		for sz in [-0.14, 0.14]:
			box(Vector3(0.012, 0.3, 0.012), Vector3(cxp + sx, top + 0.17, -2.22 + sz), steel)
	box(Vector3(0.44, 0.012, 0.3), Vector3(cxp, top + 0.32, -2.22), steel)
	box(Vector3(0.43, 0.29, 0.005), Vector3(cxp, top + 0.17, -2.07), glass)
	box(Vector3(0.43, 0.29, 0.005), Vector3(cxp, top + 0.17, -2.37), glass)
	box(Vector3(0.005, 0.29, 0.29), Vector3(cxp - 0.215, top + 0.17, -2.22), glass)
	box(Vector3(0.005, 0.29, 0.29), Vector3(cxp + 0.215, top + 0.17, -2.22), glass)
	box(Vector3(0.38, 0.008, 0.24), Vector3(cxp, top + 0.17, -2.22), steel)
	var pastry := [Color(0.62, 0.38, 0.14), Color(0.85, 0.65, 0.3), Color(0.42, 0.2, 0.08)]
	for i in 6:
		var sph := sphere(0.032, Vector3(cxp - 0.15 + (i % 3) * 0.15, top + 0.05 + (0.15 if i >= 3 else 0.0), -2.18 + (0.04 if i % 2 else -0.04)), _plain(pastry[i % 3], 0.8))
		sph.scale = Vector3(1, 0.6, 1)
	# tea urn (samovar) on the back unit, with a glass level gauge and a tap
	var ux := 1.82
	cylinder(0.12, 0.13, 0.4, Vector3(ux, 0.96 + 0.2, -3.06), steel)
	cylinder(0.13, 0.12, 0.05, Vector3(ux, 0.96 + 0.42, -3.06), steel)
	cylinder(0.04, 0.04, 0.03, Vector3(ux, 0.96 + 0.46, -3.06), dsteel)
	cylinder(0.014, 0.014, 0.1, Vector3(ux, 0.96 + 0.18, -2.93), steel).rotation.x = PI / 2
	box(Vector3(0.02, 0.06, 0.02), Vector3(ux, 0.96 + 0.15, -2.88), black)
	box(Vector3(0.012, 0.22, 0.012), Vector3(ux + 0.115, 0.96 + 0.22, -3.0), glass)
	_steam(Vector3(ux, 0.96 + 0.5, -3.06), 0.5, 6)
	# sugar/cup station: cup tower, napkin holder, sugar jar with spoon
	for i in 6:
		cylinder(0.03, 0.026, 0.05, Vector3(2.18, 0.96 + 0.03 + i * 0.045, -3.06), _plain(Color(0.9, 0.88, 0.82), 0.3))
	box(Vector3(0.08, 0.1, 0.06), Vector3(2.3, 0.96 + 0.05, -3.0), steel)
	box(Vector3(0.07, 0.006, 0.05), Vector3(2.3, 0.96 + 0.105, -3.0), white)
	cylinder(0.05, 0.05, 0.1, Vector3(2.05, 0.96 + 0.05, -2.92), _glass(Color(0.85, 0.85, 0.85, 0.45)))
	cylinder(0.046, 0.046, 0.06, Vector3(2.05, 0.96 + 0.035, -2.92), white)
	# apron and towel on a hook rail by the bar, the waiter's tray on its own hook
	box(Vector3(0.32, 0.03, 0.03), Vector3(0.26, 1.7, BACK_Z + 0.03), dsteel)
	for hx in [0.14, 0.26, 0.38]:
		box(Vector3(0.015, 0.015, 0.05), Vector3(hx, 1.67, BACK_Z + 0.05), brass)
	box(Vector3(0.2, 0.34, 0.012), Vector3(0.15, 1.5, BACK_Z + 0.06), _plain(Color(0.1, 0.25, 0.18), 0.9))    # apron
	box(Vector3(0.12, 0.24, 0.01), Vector3(0.38, 1.54, BACK_Z + 0.06), _plain(Color(0.85, 0.82, 0.74), 0.95)) # towel
	cylinder(0.15, 0.15, 0.01, Vector3(0.26, 1.35, BACK_Z + 0.035), steel).rotation.x = PI / 2          # tray hanging
	# professional counter edge: brass kick rail exists; add a steel trim on the counter lip and under-counter glass fronts
	_sb(Vector3(1.95, 0.012, 0.012), Vector3(1.375, top - 0.003, -1.79), steel)

# ------------------------------------------------------------------ kitchen, roshan, signs


func _tile_mat(c: Color, grout: Color, per_metre: float) -> StandardMaterial3D:
	var img := Image.create(32, 32, false, Image.FORMAT_RGB8)
	img.fill(c)
	for i in 32:
		for k in [0, 1, 31]:
			img.set_pixel(i, k, grout)
			img.set_pixel(k, i, grout)
		var sh := 0.92 + 0.08 * sin(i * 1.7)
		img.set_pixel(i, 8, c * sh)
	var m := _plain(Color.WHITE, 0.28)
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(per_metre, per_metre, per_metre)
	return m

func chrome_of(m: Material) -> Material:
	return m

func _bm(size: Vector3) -> Callable:
	return func() -> Mesh:
		var b := BoxMesh.new()
		b.size = size
		return b

func _box_rot(size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	return box(size, pos, mat)

## The roshan: a carved wooden lattice screen over a window, with a sill, a lantern and a plant.
func _roshan() -> void:
	var dark := _wood(Color(0.07, 0.035, 0.015), Color(0.22, 0.11, 0.045), 0.45)
	var brass := _plain(Color(0.78, 0.6, 0.25), 0.35, 0.6)
	var zc := 1.9
	var wx := -2.39   # lattice plane (just inside the wall)
	var night := _plain(Color(0.04, 0.07, 0.16), 0.9)
	night.emission_enabled = true
	night.emission = Color(0.07, 0.1, 0.2)
	night.emission_energy_multiplier = 1.2
	box(Vector3(0.04, 1.5, 0.9), Vector3(-2.52, 1.7, zc), night)
	var ml := OmniLight3D.new()
	ml.position = Vector3(-2.2, 1.75, zc)
	ml.omni_range = 1.6
	ml.light_energy = 0.35
	ml.light_color = Color(0.5, 0.65, 1.0)
	ml.light_specular = 0.0
	add_child(ml)
	# frame
	box(Vector3(0.12, 1.5, 0.07), Vector3(wx, 1.7, zc - 0.43), dark)
	box(Vector3(0.12, 1.5, 0.07), Vector3(wx, 1.7, zc + 0.43), dark)
	box(Vector3(0.12, 0.08, 0.92), Vector3(wx, 2.43, zc), dark)
	box(Vector3(0.12, 0.08, 0.92), Vector3(wx, 0.99, zc), dark)
	# carved crown: a row of small arches and a cornice
	box(Vector3(0.16, 0.05, 1.0), Vector3(wx + 0.02, 2.5, zc), dark)
	for i in 9:
		var az := zc - 0.36 + i * 0.09
		cylinder(0.045, 0.045, 0.1, Vector3(wx + 0.02, 2.34, az), dark).rotation.z = PI / 2
		box(Vector3(0.1, 0.04, 0.09), Vector3(wx + 0.02, 2.37, az), dark)
	# turned spindles with beads and horizontal slats
	var n := 14
	for i in n:
		var z := zc - 0.37 + i * (0.74 / (n - 1))
		cylinder(0.009, 0.009, 1.32, Vector3(wx, 1.7, z), dark)
		for k in 5:
			sphere(0.016, Vector3(wx, 1.17 + k * 0.28, z), dark).scale = Vector3(1, 1.2, 1)
	for k in 6:
		box(Vector3(0.025, 0.014, 0.8), Vector3(wx - 0.005, 1.1 + k * 0.25, zc), dark)
	# diamond lattice in the upper half
	for i in 8:
		var z := zc - 0.33 + i * 0.095
		for k in 2:
			var d := box(Vector3(0.012, 0.012, 0.13), Vector3(wx - 0.015, 2.12 + (0.04 if k else -0.04), z), dark)
			d.rotation.x = 0.8 if k == 0 else -0.8
	# sill with a hurricane lantern and a small plant
	box(Vector3(0.24, 0.04, 1.0), Vector3(-2.28, 0.965, zc), dark)
	box(Vector3(0.06, 0.09, 1.0), Vector3(-2.2, 0.91, zc), dark)
	var lg := _glow(Color(1.0, 0.72, 0.35), 2.2)
	lg.albedo_color = Color(1.0, 0.8, 0.5, 0.8)
	cylinder(0.035, 0.04, 0.12, Vector3(-2.27, 1.045, zc - 0.28), lg)
	cylinder(0.045, 0.045, 0.015, Vector3(-2.27, 1.11, zc - 0.28), brass)
	cylinder(0.02, 0.045, 0.03, Vector3(-2.27, 1.13, zc - 0.28), brass)
	cylinder(0.05, 0.05, 0.012, Vector3(-2.27, 0.99, zc - 0.28), brass)
	var ll := OmniLight3D.new()
	ll.position = Vector3(-2.2, 1.1, zc - 0.28)
	ll.omni_range = 1.0
	ll.light_energy = 0.4
	ll.light_color = Color(1.0, 0.7, 0.35)
	ll.light_specular = 0.0
	add_child(ll)
	cylinder(0.06, 0.045, 0.09, Vector3(-2.27, 1.01, zc + 0.26), _plain(Color(0.5, 0.22, 0.1), 0.9))
	var leaf := _plain(Color(0.08, 0.28, 0.1), 0.9)
	for i in 5:
		var a := TAU * i / 5.0
		sphere(0.045, Vector3(-2.27 + cos(a) * 0.035, 1.1 + (i % 2) * 0.05, zc + 0.26 + sin(a) * 0.035), leaf)

# ---- enamel / painted metal signs

## A painted enamel sign texture: grain, soft vignette, a painted inner line, rust at the corners and scratches.
func _sign_tex(w: int, h: int, bg: Color, line: Color, edge: Color, seed_v: int, rect_line := true, round_px := 14) -> ImageTexture:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var nz := FastNoiseLite.new()
	nz.seed = seed_v
	nz.frequency = 0.05
	var rust := Color(0.42, 0.2, 0.08)
	var rline := maxi(2, int(h * 0.025))
	var inset := maxi(6, int(h * 0.09))
	for y in h:
		for x in w:
			# rounded corner mask
			var dx := maxf(maxf(round_px - x, x - (w - 1 - round_px)), 0.0)
			var dy := maxf(maxf(round_px - y, y - (h - 1 - round_px)), 0.0)
			if dx * dx + dy * dy > round_px * round_px:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			var ed := minf(minf(x, w - 1 - x), minf(y, h - 1 - y))
			var c := bg
			var n := nz.get_noise_2d(x, y)
			c = c.darkened(0.06 + 0.07 * absf(n)) if n < 0.0 else c.lightened(0.04 * n)
			c = c.darkened(clampf(1.0 - ed / (h * 0.5), 0.0, 1.0) * 0.12)       # vignette
			c *= 0.96 + 0.04 * rng.randf()                                       # grain
			# rim of bare edge colour
			if ed < 3:
				c = edge
			# painted inner border line
			if rect_line and ed >= inset and ed < inset + rline:
				c = line
			# rust creeping in from the edges, stronger near corners
			var corner := 1.0 - clampf(minf(float(x), w - 1.0 - x) / (w * 0.3), 0.0, 1.0) * clampf(minf(float(y), h - 1.0 - y) / (h * 0.5), 0.0, 1.0)
			var r := nz.get_noise_2d(x * 2.3 + 90.0, y * 2.3) * 0.5 + 0.5
			if r * corner > 0.55 and ed < h * 0.3:
				c = c.lerp(rust, clampf((r * corner - 0.55) * 4.0, 0.0, 0.9))
			img.set_pixel(x, y, Color(c.r, c.g, c.b, 1.0))
	for i in 5:   # scratches
		var sx := rng.randi_range(8, w - 30)
		var sy := rng.randi_range(8, h - 8)
		for k in rng.randi_range(8, 24):
			var px := sx + k
			var py := sy + int(k * 0.15)
			if px < w and py < h and img.get_pixel(px, py).a > 0.5:
				img.set_pixel(px, py, img.get_pixel(px, py).lightened(0.18))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _plate(text: String, pos: Vector3, yaw: float, size: Vector2, bg: Color, fg: Color, fsize: int, border: Color, tilt := 0.0, glow := false) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	root.basis = Basis(Vector3.UP, yaw) * Basis(Vector3(0, 0, 1), tilt)
	add_child(root)
	var px := int(size.x * 480.0)
	var py := int(size.y * 480.0)
	var seed_v := absi(hash(text)) % 9999
	var face_tex := _sign_tex(px, py, bg, fg if not glow else bg, border, seed_v)
	var back_tex := _sign_tex(px + 6, py + 6, Color(0.2, 0.2, 0.22), Color(0.2, 0.2, 0.22), Color(0.3, 0.3, 0.32), seed_v + 1, false)
	var fm := StandardMaterial3D.new()
	fm.albedo_texture = face_tex
	fm.roughness = 0.35
	fm.metallic = 0.15
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	fm.alpha_scissor_threshold = 0.5
	fm.cull_mode = BaseMaterial3D.CULL_DISABLED
	if glow:
		fm.emission_enabled = true
		fm.emission_texture = face_tex
		fm.emission_energy_multiplier = 1.2
	var bm := fm.duplicate() as StandardMaterial3D
	bm.albedo_texture = back_tex
	bm.emission_enabled = false
	# thin sheet of metal (a box gives it an edge), then the painted face
	var body: Mesh = _bm(Vector3(size.x - 0.02, size.y - 0.02, 0.01)).call()
	_mesh(body, _plain(Color(0.25, 0.25, 0.27), 0.5, 0.6), Vector3(0, 0, 0.005), root)
	var q := QuadMesh.new()
	q.size = size
	_mesh(q, fm, Vector3(0, 0, 0.0108), root)
	# raised lip and shadow gap so it reads as a real sheet
	var lip: Mesh = _bm(Vector3(size.x + 0.01, size.y + 0.01, 0.004)).call()
	_mesh(lip, _plain(Color(0.12, 0.12, 0.13), 0.6, 0.4), Vector3(0, 0, 0.002), root)
	var shq := QuadMesh.new()
	shq.size = size + Vector2(0.05, 0.05)
	var shm := StandardMaterial3D.new()
	shm.albedo_color = Color(0, 0, 0, 0.32)
	shm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var shi := _mesh(shq, shm, Vector3(0.012, -0.012, -0.001), root)
	shi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var rv := _plain(Color(0.62, 0.55, 0.42), 0.35, 0.7)
	for cx in [-1, 1]:
		for cy in [-1, 1]:
			var r := SphereMesh.new()
			r.radius = 0.0065
			r.height = 0.008
			r.radial_segments = 8
			r.rings = 3
			_mesh(r, rv, Vector3(cx * (size.x * 0.5 - 0.02), cy * (size.y * 0.5 - 0.02), 0.0115), root)
	var l := Label3D.new()
	l.text = text
	l.font = FONT
	l.font_size = fsize
	l.pixel_size = 0.002
	l.modulate = fg
	l.outline_size = 1
	l.outline_modulate = fg.darkened(0.5)
	l.position = Vector3(0, 0, 0.0125)
	l.double_sided = false
	l.shaded = not glow
	l.line_spacing = -4
	root.add_child(l)
	return root

func _signs() -> void:
	var chain := _plain(Color(0.2, 0.2, 0.2), 0.5, 0.7)
	# above the kitchen door
	_plate("دورة المياه", Vector3(-2.1, 2.42, BACK_Z + 0.012), 0.0, Vector2(0.64, 0.2), Color(0.08, 0.25, 0.5), Color(1, 1, 1), 60, Color(0.9, 0.9, 0.9))
	_plate("WC", Vector3(-2.1, 2.22, BACK_Z + 0.012), 0.0, Vector2(0.22, 0.1), Color(0.92, 0.92, 0.9), Color(0.08, 0.25, 0.5), 44, Color(0.08, 0.25, 0.5))
	# no smoking, right wall
	_plate("ممنوع\nالتدخين", Vector3(2.335, 1.78, 1.18), -PI / 2, Vector2(0.42, 0.3), Color(0.95, 0.94, 0.9), Color(0.75, 0.06, 0.05), 52, Color(0.75, 0.06, 0.05), -0.02)
	# enamel advert
	_plate("قهوة وشاي\nعلى الفحم", Vector3(2.335, 1.55, -0.62), -PI / 2, Vector2(0.5, 0.34), Color(0.74, 0.12, 0.08), Color(0.98, 0.93, 0.8), 46, Color(0.96, 0.9, 0.72), 0.015)
	# hanging pay sign over the counter
	_plate("الدفع عند الخروج", Vector3(1.4, 2.2, -1.74), 0.0, Vector2(0.62, 0.14), Color(0.93, 0.9, 0.8), Color(0.1, 0.1, 0.1), 46, Color(0.12, 0.28, 0.2))
	for dx in [-0.25, 0.25]:
		_rod(Vector3(1.4 + dx, 2.27, -1.735), Vector3(1.4 + dx, 2.95, -1.735), 0.004, chain)
	# neon "open" over the door
	var neon := _plate("مفتوح", Vector3(-2.33, 2.52, -1.4), PI / 2, Vector2(0.5, 0.2), Color(0.12, 0.02, 0.02), Color(1.0, 0.25, 0.2), 60, Color(0.2, 0.2, 0.2))
	for lbl in neon.get_children():
		if lbl is Label3D:
			lbl.shaded = false
			lbl.outline_size = 8
			lbl.outline_modulate = Color(0.6, 0.0, 0.0, 0.6)
	var nl := OmniLight3D.new()
	nl.position = Vector3(-2.15, 2.5, -1.4)
	nl.omni_range = 1.0
	nl.light_energy = 0.3
	nl.light_color = Color(1.0, 0.2, 0.15)
	nl.light_specular = 0.0
	add_child(nl)

# ------------------------------------------------------------------ decor

func _decor() -> void:
	var dark := _wood(Color(0.05, 0.025, 0.012), Color(0.17, 0.08, 0.035), 0.5)
	# bottle shelf and the window with curtains (back-left)
	box(Vector3(1.6, 0.04, 0.22), Vector3(-1.0, 1.1, BACK_Z + 0.12), dark)
	for i in 8:
		var colors := [Color(0.25, 0.1, 0.03), Color(0.05, 0.2, 0.1), Color(0.3, 0.2, 0.05)]
		cylinder(0.04, 0.045, 0.2 + 0.04 * (i % 3), Vector3(-1.65 + i * 0.19, 1.23, BACK_Z + 0.12), _plain(colors[i % 3], 0.15))
	var glass := _plain(Color(0.04, 0.07, 0.16), 0.1)
	glass.emission_enabled = true
	glass.emission = Color(0.03, 0.06, 0.15)
	var wy := 2.0
	box(Vector3(0.9, 0.8, 0.02), Vector3(-1.0, wy, BACK_Z + 0.01), glass)
	for x in [-1.45, -1.0, -0.55]:
		box(Vector3(0.035, 0.84, 0.03), Vector3(x, wy, BACK_Z + 0.03), dark)
	for y in [wy - 0.4, wy, wy + 0.4]:
		box(Vector3(0.94, 0.035, 0.03), Vector3(-1.0, y, BACK_Z + 0.03), dark)
	var cloth := _plain(Color(0.35, 0.07, 0.08), 1.0)
	curtains.append(box(Vector3(0.26, 1.0, 0.05), Vector3(-1.62, wy - 0.05, BACK_Z + 0.07), cloth))
	curtains.append(box(Vector3(0.26, 1.0, 0.05), Vector3(-0.38, wy - 0.05, BACK_Z + 0.07), cloth))
	box(Vector3(1.3, 0.03, 0.03), Vector3(-1.0, wy + 0.5, BACK_Z + 0.08), dark)
	# framed posters
	_poster(POSTERS[0], Vector3(-2.31, 1.6, -2.6), PI / 2)
	_poster(POSTERS[1], Vector3(2.31, 1.6, -1.5), -PI / 2)
	_poster(POSTERS[2], Vector3(0.0, 1.65, BACK_Z + 0.03), 0.0)
	# wall clock (shows the real time)
	var face := _plain(Color(0.9, 0.88, 0.8), 0.5)
	var rim := _plain(Color(0.7, 0.55, 0.22), 0.35, 0.6)
	var cy := 2.55
	var ring := cylinder(0.2, 0.2, 0.03, Vector3(-0.0, cy, BACK_Z + 0.04), rim)
	ring.rotation.x = PI / 2
	var disc := cylinder(0.17, 0.17, 0.036, Vector3(0.0, cy, BACK_Z + 0.04), face)
	disc.rotation.x = PI / 2
	for h in 12:
		var a := TAU * h / 12.0
		box(Vector3(0.012, 0.03, 0.004), Vector3(sin(a) * 0.14, cy + cos(a) * 0.14, BACK_Z + 0.06), _plain(Color(0.1, 0.1, 0.1), 0.6)).rotation.z = -a
	clock_hour = _hand(0.1, 0.014, cy, Color(0.08, 0.08, 0.08))
	clock_min = _hand(0.145, 0.01, cy, Color(0.08, 0.08, 0.08))
	clock_sec = _hand(0.15, 0.004, cy, Color(0.7, 0.1, 0.05))
	# ceiling fan
	fan = Node3D.new()
	fan.position = Vector3(-1.3, 2.88, -1.7)
	add_child(fan)
	cylinder(0.01, 0.01, 0.14, Vector3(-1.3, 2.97, -1.7), dark)
	var bl := _plain(Color(0.2, 0.1, 0.05), 0.6)
	cylinder(0.07, 0.07, 0.07, Vector3.ZERO, dark).reparent(fan, false)
	for i in 4:
		var blade := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.5, 0.012, 0.11)
		blade.mesh = bm
		blade.material_override = bl
		blade.position = Vector3(cos(TAU * i / 4) * 0.34, -0.02, sin(TAU * i / 4) * 0.34)
		blade.rotation.y = -TAU * i / 4
		fan.add_child(blade)
	# string lights over the bar
	var wire := _plain(Color(0.05, 0.05, 0.05), 0.8)
	var prev := Vector3.ZERO
	for i in 21:
		var u := i / 20.0
		var x := lerpf(-2.2, 2.2, u)
		var p := Vector3(x, 2.72 - 0.28 * (1.0 - pow(2.0 * u - 1.0, 2.0)), BACK_Z + 0.35)
		if i > 0:
			_rod(prev, p, 0.004, wire)
		prev = p
		if i % 2 == 1:
			var colors := [Color(1.0, 0.75, 0.35), Color(1.0, 0.45, 0.3), Color(0.9, 0.9, 0.5), Color(0.5, 0.8, 1.0)]
			var m := _plain(colors[(i / 2) % 4], 0.4)
			m.emission_enabled = true
			m.emission = colors[(i / 2) % 4]
			m.emission_energy_multiplier = 1.8
			bulbs.append(m)
			sphere(0.03, p + Vector3(0, -0.03, 0), m).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# plant in the corner
	cylinder(0.14, 0.1, 0.26, Vector3(-0.3, 0.13, -3.0), _plain(Color(0.45, 0.2, 0.1), 0.9))
	var leaf := _plain(Color(0.08, 0.25, 0.08), 0.9)
	for i in 7:
		var a := TAU * i / 7.0
		sphere(0.13, Vector3(-0.3 + cos(a) * 0.11, 0.5 + (i % 3) * 0.13, -3.0 + sin(a) * 0.11), leaf)
	# dust drifting in the lamp light
	var dust := CPUParticles3D.new()
	var dm := SphereMesh.new()
	dm.radius = 0.004
	dm.height = 0.008
	dm.radial_segments = 4
	dm.rings = 2
	var dmat := StandardMaterial3D.new()
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dmat.albedo_color = Color(1.0, 0.9, 0.7, 0.55)
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.material = dmat
	dust.mesh = dm
	dust.amount = 36
	dust.lifetime = 10.0
	dust.preprocess = 10.0
	dust.position = Vector3(0, 1.35, 0)
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(0.9, 0.55, 0.9)
	dust.direction = Vector3(0.3, 0.2, 0.2)
	dust.spread = 180.0
	dust.initial_velocity_min = 0.008
	dust.initial_velocity_max = 0.03
	dust.gravity = Vector3.ZERO
	add_child(dust)

func _hand(length: float, width: float, cy: float, col: Color) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = Vector3(0, cy, BACK_Z + 0.062)
	add_child(pivot)
	var m := BoxMesh.new()
	m.size = Vector3(width, length, 0.004)
	_mesh(m, _plain(col, 0.6), Vector3(0, length / 2 - 0.01, 0), pivot)
	return pivot

## A gallery-style framed picture: wooden frame with a gilded inner lip, cream mat, glass sheen,
## a brass title plate and a small brass picture light on an arm.
func _poster(tex: Texture2D, pos: Vector3, yaw: float) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = yaw
	add_child(root)
	var wood := _wood(Color(0.06, 0.03, 0.015), Color(0.2, 0.11, 0.05), 0.4)
	var gold := _plain(Color(0.8, 0.62, 0.26), 0.3, 0.8)
	var brass := _plain(Color(0.7, 0.55, 0.25), 0.3, 0.8)
	var W := 0.58
	var H := 0.8
	var bar := 0.045
	for sd in [-1, 1]:
		_mesh(_bm(Vector3(bar, H, 0.04)).call(), wood, Vector3(sd * (W * 0.5 - bar * 0.5), 0, 0), root)
		_mesh(_bm(Vector3(W, bar, 0.04)).call(), wood, Vector3(0, sd * (H * 0.5 - bar * 0.5), 0), root)
	# gilded inner lip
	var lw := W - bar * 2
	var lh := H - bar * 2
	for sd in [-1, 1]:
		_mesh(_bm(Vector3(0.008, lh, 0.045)).call(), gold, Vector3(sd * (lw * 0.5 - 0.004), 0, 0.001), root)
		_mesh(_bm(Vector3(lw, 0.008, 0.045)).call(), gold, Vector3(0, sd * (lh * 0.5 - 0.004), 0.001), root)
	# back board, mat, artwork and glass
	_mesh(_bm(Vector3(W - 0.02, H - 0.02, 0.01)).call(), _plain(Color(0.08, 0.06, 0.05), 0.9), Vector3(0, 0, -0.012), root)
	var mq := QuadMesh.new()
	mq.size = Vector2(lw - 0.016, lh - 0.016)
	_mesh(mq, _plain(Color(0.93, 0.9, 0.82), 0.95), Vector3(0, 0, 0.0), root)
	var m := _plain(Color(0.95, 0.93, 0.9), 0.75)
	m.albedo_texture = tex
	var q := QuadMesh.new()
	q.size = Vector2(0.42, 0.64)
	_mesh(q, m, Vector3(0, 0, 0.002), root)
	var inner: Mesh = _bm(Vector3(0.434, 0.654, 0.002)).call()
	_mesh(inner, _plain(Color(0.12, 0.09, 0.06), 0.9), Vector3(0, 0, 0.0008), root)
	var gq := QuadMesh.new()
	gq.size = Vector2(lw - 0.016, lh - 0.016)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.85, 0.92, 1.0, 0.07)
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.roughness = 0.04
	gm.metallic_specular = 1.0
	var gi := _mesh(gq, gm, Vector3(0, 0, 0.0045), root)
	gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# brass title plate on the lower rail
	_mesh(_bm(Vector3(0.11, 0.02, 0.006)).call(), brass, Vector3(0, -H * 0.5 + bar * 0.5, 0.022), root)
	# picture light: wall plate, arm, shade with a warm glowing underside
	var warm := _glow(Color(1.0, 0.85, 0.55), 2.2)
	_mesh(_bm(Vector3(0.03, 0.03, 0.01)).call(), brass, Vector3(0, H * 0.5 + 0.03, -0.012), root)
	var arm := _mesh(_bm(Vector3(0.012, 0.012, 0.11)).call(), brass, Vector3(0, H * 0.5 + 0.035, 0.045), root)
	var shade := CylinderMesh.new()
	shade.top_radius = 0.018
	shade.bottom_radius = 0.018
	shade.height = 0.26
	var sh := _mesh(shade, brass, Vector3(0, H * 0.5 + 0.035, 0.1), root)
	sh.rotation.z = PI / 2
	var under := _mesh(_bm(Vector3(0.24, 0.003, 0.025)).call(), warm, Vector3(0, H * 0.5 + 0.018, 0.1), root)
	under.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# a soft cone of light on the picture
	var cone := QuadMesh.new()
	cone.size = Vector2(0.5, 0.5)
	var cm := StandardMaterial3D.new()
	cm.albedo_color = Color(1.0, 0.85, 0.55, 0.07)
	cm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var cmi := _mesh(cone, cm, Vector3(0, 0.1, 0.006), root)
	cmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## Dark slate with chalk smudges and dust, used for the menu board.
func _slate_tex(w: int, h: int) -> ImageTexture:
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	var nz := FastNoiseLite.new()
	nz.seed = 11
	nz.frequency = 0.03
	var n2 := FastNoiseLite.new()
	n2.seed = 5
	n2.frequency = 0.5
	for y in h:
		for x in w:
			var c := Color(0.055, 0.085, 0.075)
			c = c.lightened(0.5 * clampf(nz.get_noise_2d(x, y) * 0.5 + 0.1, 0.0, 0.25))       # old chalk dust
			c = c.lightened(0.08 * maxf(n2.get_noise_2d(x, y), 0.0))                               # grain
			var ed := minf(minf(x, w - 1 - x), minf(y, h - 1 - y))
			c = c.darkened(clampf(1.0 - ed / (w * 0.15), 0.0, 1.0) * 0.25)
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _menu_board(pos: Vector3, yaw: float) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = yaw
	add_child(root)
	var wood := _wood(Color(0.06, 0.03, 0.015), Color(0.22, 0.12, 0.05), 0.4)
	var gold := _plain(Color(0.8, 0.62, 0.26), 0.3, 0.8)
	var W := 0.66
	var H := 0.9
	var bar := 0.045
	for sd in [-1, 1]:
		_mesh(_bm(Vector3(bar, H, 0.04)).call(), wood, Vector3(sd * (W * 0.5 - bar * 0.5), 0, 0), root)
		_mesh(_bm(Vector3(W, bar, 0.04)).call(), wood, Vector3(0, sd * (H * 0.5 - bar * 0.5), 0), root)
	var sw := W - bar * 2
	var sh := H - bar * 2
	var sm := _plain(Color.WHITE, 0.95)
	sm.albedo_texture = _slate_tex(192, 256)
	var q := QuadMesh.new()
	q.size = Vector2(sw, sh)
	_mesh(q, sm, Vector3(0, 0, 0.012), root)
	_mesh(_bm(Vector3(W - 0.02, H - 0.02, 0.01)).call(), _plain(Color(0.05, 0.05, 0.05), 0.9), Vector3(0, 0, -0.01), root)
	# chalk ledge with chalk and a duster
	_mesh(_bm(Vector3(W + 0.04, 0.025, 0.09)).call(), wood, Vector3(0, -H * 0.5 - 0.012, 0.045), root)
	var chalk := _plain(Color(0.92, 0.92, 0.88), 0.95)
	for i in 3:
		var cl := _mesh(CylinderMesh.new(), chalk, Vector3(-0.18 + i * 0.05, -H * 0.5 + 0.005, 0.05), root)
		(cl.mesh as CylinderMesh).top_radius = 0.006
		(cl.mesh as CylinderMesh).bottom_radius = 0.006
		(cl.mesh as CylinderMesh).height = 0.05 - i * 0.008
		cl.rotation.z = PI / 2
		cl.rotation.y = 0.4 * i
	_mesh(_bm(Vector3(0.08, 0.025, 0.04)).call(), _plain(Color(0.35, 0.25, 0.15), 0.9), Vector3(0.2, -H * 0.5 + 0.0, 0.05), root)
	# lettering
	var cream := Color(0.94, 0.93, 0.86)
	var yel := Color(0.98, 0.84, 0.45)
	var head := Label3D.new()
	head.text = "قائمة المشروبات"
	head.font = FONT
	head.font_size = 40
	head.pixel_size = 0.0016
	head.modulate = yel
	head.outline_size = 1
	head.outline_modulate = yel.darkened(0.6)
	head.position = Vector3(0, 0.33, 0.0135)
	head.double_sided = false
	root.add_child(head)
	# a double rule under the title
	for dy in [0.275, 0.268]:
		_mesh(_bm(Vector3(sw - 0.1, 0.002, 0.001)).call(), _plain(Color(0.9, 0.85, 0.65), 0.9), Vector3(0, dy, 0.0125), root)
	var items := ["قهوة عربية", "شاي بالنعناع", "نسكافيه", "عصير طازج", "ماء بارد"]
	var prices := ["٢", "١", "٣", "٣", "١"]
	for i in items.size():
		var y := 0.17 - i * 0.1
		var li := Label3D.new()
		li.text = items[i]
		li.font = FONT
		li.font_size = 38
		li.pixel_size = 0.0016
		li.modulate = cream
		li.position = Vector3(sw * 0.5 - 0.04, y, 0.0135)
		li.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		li.double_sided = false
		root.add_child(li)
		var lp := Label3D.new()
		lp.text = prices[i]
		lp.font = FONT
		lp.font_size = 40
		lp.pixel_size = 0.0016
		lp.modulate = yel
		lp.position = Vector3(-sw * 0.5 + 0.08, y, 0.0135)
		lp.double_sided = false
		root.add_child(lp)
		# dotted leader between name and price
		for k in 8:
			_mesh(_bm(Vector3(0.006, 0.006, 0.001)).call(), _plain(Color(0.8, 0.8, 0.75), 0.9), Vector3(-sw * 0.5 + 0.13 + k * 0.022, y - 0.022, 0.0125), root)
	# small chalk sun/steam-cup doodle at the bottom
	var foot := Label3D.new()
	foot.text = "شاي على الفحم ☕"
	foot.font = FONT
	foot.font_size = 30
	foot.pixel_size = 0.0016
	foot.modulate = Color(0.7, 0.85, 0.75)
	foot.position = Vector3(0, -0.34, 0.0135)
	foot.double_sided = false
	root.add_child(foot)

## Gilded calligraphy panel: carved gold frame, green damask panel, gold lettering and corner roundels.
func _gilded(text: String, pos: Vector3, yaw: float, size: Vector2) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = yaw
	add_child(root)
	var gold := _plain(Color(0.84, 0.66, 0.26), 0.28, 0.85)
	var dgold := _plain(Color(0.55, 0.4, 0.14), 0.4, 0.7)
	var W := size.x
	var H := size.y
	var bar := 0.045
	for sd in [-1, 1]:
		_mesh(_bm(Vector3(bar, H, 0.035)).call(), gold, Vector3(sd * (W * 0.5 - bar * 0.5), 0, 0), root)
		_mesh(_bm(Vector3(W, bar, 0.035)).call(), gold, Vector3(0, sd * (H * 0.5 - bar * 0.5), 0), root)
		_mesh(_bm(Vector3(0.012, H - 0.09, 0.044)).call(), dgold, Vector3(sd * (W * 0.5 - bar - 0.006), 0, 0), root)
		_mesh(_bm(Vector3(W - 0.09, 0.012, 0.044)).call(), dgold, Vector3(0, sd * (H * 0.5 - bar - 0.006), 0), root)
	# damask panel
	var img := Image.create(64, 64, false, Image.FORMAT_RGB8)
	for y in 64:
		for x in 64:
			var c := Color(0.05, 0.17, 0.12)
			var dd := absf(fmod(x + y, 32.0) - 16.0) + absf(fmod(x - y + 64.0, 32.0) - 16.0)
			if dd < 5.0:
				c = Color(0.09, 0.27, 0.19)
			if dd < 1.8:
				c = Color(0.15, 0.38, 0.27)
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	var pm := _plain(Color.WHITE, 0.85)
	pm.albedo_texture = ImageTexture.create_from_image(img)
	pm.uv1_scale = Vector3(W * 8.0, H * 8.0, 1.0)
	var q := QuadMesh.new()
	q.size = Vector2(W - bar * 2 - 0.02, H - bar * 2 - 0.02)
	_mesh(q, pm, Vector3(0, 0, 0.012), root)
	_mesh(_bm(Vector3(W - 0.02, H - 0.02, 0.01)).call(), _plain(Color(0.04, 0.03, 0.02), 0.9), Vector3(0, 0, -0.012), root)
	# corner roundels and side diamonds
	for cx in [-1, 1]:
		for cy in [-1, 1]:
			var sp := SphereMesh.new()
			sp.radius = 0.02
			sp.height = 0.03
			_mesh(sp, gold, Vector3(cx * (W * 0.5 - 0.022), cy * (H * 0.5 - 0.022), 0.022), root)
	for sd in [-1, 1]:
		var dm := _mesh(_bm(Vector3(0.03, 0.03, 0.006)).call(), gold, Vector3(sd * (W * 0.5 - bar - 0.025), 0, 0.016), root)
		dm.rotation.z = PI / 4
	# gold lettering with a flourish above and below
	var l := Label3D.new()
	l.text = text
	l.font = FONT
	l.font_size = 40
	l.pixel_size = 0.002
	l.modulate = Color(0.98, 0.82, 0.38)
	l.outline_size = 3
	l.outline_modulate = Color(0.3, 0.18, 0.03)
	l.position = Vector3(0, 0.0, 0.0145)
	l.double_sided = false
	root.add_child(l)
	for dy in [0.115, -0.115]:
		_mesh(_bm(Vector3(W * 0.5, 0.004, 0.001)).call(), gold, Vector3(0, dy, 0.0135), root)
		var dd2 := _mesh(_bm(Vector3(0.016, 0.016, 0.003)).call(), gold, Vector3(0, dy, 0.0145), root)
		dd2.rotation.z = PI / 4

# ------------------------------------------------------------------ lights

func _lights() -> void:
	cylinder(0.004, 0.004, 1.0, Vector3(0, 2.52, 0), _plain(Color(0.05, 0.05, 0.05), 0.8))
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
	spot = SpotLight3D.new()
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
	# warm pools over the bar and the back corner
	for p in [Vector3(1.1, 2.1, -2.6), Vector3(1.9, 2.1, -2.6), Vector3(-1.3, 2.1, -2.4)]:
		var o := OmniLight3D.new()
		o.position = p
		o.omni_range = 1.9
		o.light_color = Color(1.0, 0.72, 0.42)
		o.light_energy = 0.45
		o.light_specular = 0.1
		add_child(o)
		pools.append(o)
		var lamp := _plain(Color(1, 0.8, 0.5), 0.5)
		lamp.emission_enabled = true
		lamp.emission = Color(1, 0.72, 0.4)
		sphere(0.05, p + Vector3(0, 0.12, 0), lamp).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cylinder(0.003, 0.003, 0.6, p + Vector3(0, 0.45, 0), _plain(Color(0.05, 0.05, 0.05), 0.8))

# ------------------------------------------------------------------ felt print

## The artwork drawn once, then printed on the felt.
class LogoArt extends Control:
	const GOLD := Color(0.95, 0.76, 0.34)
	func _draw() -> void:
		var c := size / 2.0
		var r := size.x / 2.0 - 10.0
		draw_arc(c, r, 0.0, TAU, 128, GOLD, 14.0, true)
		draw_arc(c, r - 32.0, 0.0, TAU, 128, GOLD, 4.0, true)
		for i in 16:
			var a := TAU * i / 16.0
			var p := c + Vector2(cos(a), sin(a)) * (r - 16.0)
			var d := 14.0 if i % 2 == 0 else 8.0
			draw_colored_polygon(PackedVector2Array([p + Vector2(0, -d), p + Vector2(d, 0), p + Vector2(0, d), p + Vector2(-d, 0)]), GOLD)
		# two tilted domino tiles under the name
		for k in 2:
			var tile_c := c + Vector2(-92.0 + k * 184.0, 150.0)
			var rot := -0.25 + k * 0.5
			var xf := Transform2D(rot, tile_c)
			draw_set_transform_matrix(xf)
			draw_rect(Rect2(Vector2(-68, -34), Vector2(136, 68)), Color(0.93, 0.89, 0.78))
			draw_line(Vector2(0, -30), Vector2(0, 30), Color(0.12, 0.08, 0.05), 4.0)
			var pips := [Vector2(-44, -16), Vector2(-44, 16), Vector2(-22, 0)] if k == 0 else [Vector2(22, 0), Vector2(44, -16), Vector2(44, 16)]
			for q in pips:
				draw_circle(q, 8.0, Color(0.12, 0.08, 0.05))
			draw_circle(Vector2(-44, 0) if k == 1 else Vector2(44, 0), 7.0, Color(0.12, 0.08, 0.05))
		draw_set_transform_matrix(Transform2D.IDENTITY)

## Game cover printed in the circle at the middle of the felt.
func _felt_logo() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(1024, 1024)
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(vp)
	var art := LogoArt.new()
	art.custom_minimum_size = Vector2(1024, 1024)
	art.size = Vector2(1024, 1024)
	vp.add_child(art)
	var name_l := Label.new()
	name_l.text = "خانة وغش"
	name_l.add_theme_font_override("font", FONT)
	name_l.add_theme_font_size_override("font_size", 210)
	name_l.add_theme_color_override("font_color", Color(0.95, 0.76, 0.34))
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_l.size = Vector2(1024, 260)
	name_l.position = Vector2(0, 300)
	art.add_child(name_l)
	var sub := Label.new()
	sub.text = "DIRTY DOMINO"
	sub.add_theme_font_override("font", FONT)
	sub.add_theme_font_size_override("font_size", 62)
	sub.add_theme_color_override("font_color", Color(0.95, 0.76, 0.34))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.size = Vector2(1024, 80)
	sub.position = Vector2(0, 200)
	art.add_child(sub)
	var plane := PlaneMesh.new()
	plane.size = Vector2(0.62, 0.62)
	var m := StandardMaterial3D.new()
	m.albedo_texture = vp.get_texture()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.72, 0.66, 0.5, 0.85)
	m.roughness = 1.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	mi.mesh = plane
	mi.material_override = m
	mi.position = Vector3(0, TABLE_Y + 0.0015, 0.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

# ------------------------------------------------------------------ air

## Dust in the lamp light, a faint light shaft over the table, cigarette smoke at the back.
func _atmosphere() -> void:
	# dust motes
	var quad := QuadMesh.new()
	quad.size = Vector2(0.008, 0.008)
	var dm := StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	dm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	dm.albedo_color = Color(1.0, 0.9, 0.7, 0.55)
	quad.material = dm
	var dust := CPUParticles3D.new()
	dust.mesh = quad
	dust.amount = 36
	dust.lifetime = 9.0
	dust.preprocess = 9.0
	dust.position = Vector3(0, 1.25, 0)
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(1.5, 0.55, 1.3)
	dust.direction = Vector3(0.3, 0.2, 0.1)
	dust.spread = 180.0
	dust.initial_velocity_min = 0.005
	dust.initial_velocity_max = 0.03
	dust.gravity = Vector3(0.004, -0.002, 0.001)
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(dust)
	# light shaft under the hanging lamp
	var cone := CylinderMesh.new()
	cone.top_radius = 0.03
	cone.bottom_radius = 0.75
	cone.height = 1.0
	cone.radial_segments = 24
	cone.rings = 1
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	sm.cull_mode = BaseMaterial3D.CULL_DISABLED
	sm.albedo_color = Color(1.0, 0.8, 0.5, 0.035)
	var shaft := MeshInstance3D.new()
	shaft.mesh = cone
	shaft.material_override = sm
	shaft.position = Vector3(0, 1.22, 0)
	shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shaft)
	# cigarette smoke drifting over the back customers' table
	var smoke := _steam_node(Vector3(-1.3, 0.95, -2.3), 3.2, 8)
	smoke.lifetime = 6.0
	smoke.preprocess = 6.0
	smoke.initial_velocity_max = 0.05
	smoke.gravity = Vector3(0.015, 0.02, 0.0)
	smoke.color = Color(0.8, 0.8, 0.85, 0.35)
	add_child(smoke)

# ------------------------------------------------------------------ people

func _people() -> void:
	# Opponents: right, across, left
	players[1] = _person(Vector3(1.02, 0, 0), -PI / 2, P10, Color(0.45, 0.4, 0.33),
		[DOOR, Vector3(-1.75, 0, -1.55), Vector3(1.7, 0, -1.55), Vector3(1.7, 0, -0.6)], -0.6, Color.WHITE,
		{"fab": ["f036", "f022", "f003"], "col": [Color(0.13, 0.2, 0.38), Color(0.2, 0.2, 0.22), Color(0.05, 0.04, 0.03)], "cap": "flat", "capfab": "f010", "hide": 7})
	players[2] = _person(Vector3(0, 0, -0.9), 0.0, HAJ, Color(0.75, 0.73, 0.68),
		[DOOR, Vector3(-1.7, 0, -1.3), Vector3(-0.6, 0, -1.3)], -0.6, Color.WHITE,
		{"fab": ["f045", "f012", "f003"], "col": [Color(0.5, 0.46, 0.38), Color(0.55, 0.52, 0.45), Color(0.05, 0.04, 0.03)], "cap": "taqiyah"})
	players[3] = _person(Vector3(-1.02, 0, 0), PI / 2, P12, Color(0.5, 0.06, 0.07),
		[DOOR, Vector3(-1.8, 0, -1.0)], 0.6, Color.WHITE,
		{"fab": ["f044", "f030", "f003"], "col": [Color(0.45, 0.13, 0.1), Color(0.12, 0.12, 0.14), Color(0.05, 0.04, 0.03)], "cap": "fez", "hide": 7})
	# our own arms
	var me := Person.new()
	me.first_person = true
	me.position = Vector3(0, 0, 1.04)
	me.rotation.y = PI
	me.setup(ME, Color.BLACK)
	add_child(me)
	players[0] = me
	# two regulars at their own little table, back-left
	var wood := _wood(Color(0.07, 0.04, 0.025), Color(0.2, 0.12, 0.065), 0.45)
	cylinder(0.42, 0.42, 0.04, Vector3(-1.3, 0.74, -2.3), wood)
	cylinder(0.04, 0.04, 0.72, Vector3(-1.3, 0.36, -2.3), _plain(Color(0.08, 0.08, 0.08), 0.5, 0.4))
	cylinder(0.2, 0.2, 0.03, Vector3(-1.3, 0.015, -2.3), _plain(Color(0.08, 0.08, 0.08), 0.5, 0.4))
	var tea := _glass(Color(0.55, 0.2, 0.03, 0.85))
	cylinder(0.026, 0.02, 0.065, Vector3(-1.1, 0.796, -2.2), tea)
	cylinder(0.026, 0.02, 0.065, Vector3(-1.5, 0.796, -2.4), tea)
	cylinder(0.05, 0.04, 0.02, Vector3(-1.3, 0.77, -2.3), _plain(Color(0.2, 0.2, 0.2), 0.5))   # ashtray
	(_person(Vector3(-0.58, 0, -2.3), -PI / 2, P13, Color(0.3, 0.3, 0.32), [], 0.0, Color.WHITE, {"fab": ["f060", "f039", "f003"], "col": [Color(0.3, 0.32, 0.36), Color(0.14, 0.14, 0.16), Color(0.05, 0.04, 0.03)], "cap": "flat", "capfab": "f028", "hide": 7}) as Person).chatter = true
	(_person(Vector3(-2.02, 0, -2.3), PI / 2, P11, Color(0.15, 0.2, 0.3), [], 0.0, Color.WHITE, {"fab": ["f032", "f023", "f003"], "col": [Color(0.12, 0.42, 0.42), Color(0.3, 0.24, 0.16), Color(0.05, 0.04, 0.03)], "cap": "knit", "hide": 7}) as Person).chatter = true

func _person(pos: Vector3, yaw: float, scene: PackedScene, cap: Color, entry: Array, side: float, tint := Color.WHITE, look := {}) -> Node3D:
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
	root.cloth_tint = tint
	root.fabrics = look.get("fab", [])
	root.colours = look.get("col", [])
	root.cap_style = look.get("cap", "taqiyah")
	root.hide_surface = look.get("hide", -1)
	root.cap_fabric = look.get("capfab", "")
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

# ------------------------------------------------------------------ drinks

## kind: "tea", "coffee" or "juice". Origin is the base of the glass or cup.
func make_drink(kind: String) -> Node3D:
	var d := Node3D.new()
	var liq: Array = []
	d.set_meta("liq", liq)
	d.set_meta("sips", 3)
	d.set_meta("level", 1.0)
	var china := _plain(Color(0.96, 0.95, 0.91), 0.1)
	china.cull_mode = BaseMaterial3D.CULL_DISABLED
	var gold := _plain(Color(0.85, 0.65, 0.25), 0.3, 0.6)
	var saucer := _lathe([Vector2(0, 0.0075), Vector2(0.03, 0.0075), Vector2(0.04, 0.0095), Vector2(0.055, 0.0155), Vector2(0.0575, 0.0185),
		Vector2(0.0595, 0.0195), Vector2(0.0615, 0.0185), Vector2(0.061, 0.0165), Vector2(0.056, 0.0115), Vector2(0.04, 0.0055),
		Vector2(0.038, 0.0), Vector2(0.031, 0.0), Vector2(0.03, 0.0035), Vector2(0, 0.0035)])
	var navy := _plain(Color(0.1, 0.2, 0.45), 0.2)
	match kind:
		"coffee":
			d.set_meta("saucer", _mesh(saucer, china, Vector3.ZERO, d))
			_mesh(_lathe([Vector2(0, 0.0085), Vector2(0.017, 0.0085), Vector2(0.017, 0.008), Vector2(0.021, 0.008), Vector2(0.022, 0.0095),
				Vector2(0.028, 0.022), Vector2(0.0335, 0.042), Vector2(0.0355, 0.054), Vector2(0.0365, 0.057), Vector2(0.0355, 0.0575),
				Vector2(0.034, 0.056), Vector2(0.0325, 0.046), Vector2(0.027, 0.026), Vector2(0.0195, 0.014), Vector2(0, 0.012)]), china, Vector3.ZERO, d)
			# gold line on the lip and a navy band round the cup and the saucer rim
			_mesh(_lathe([Vector2(0.0366, 0.0555), Vector2(0.0367, 0.0575), Vector2(0.0348, 0.0578), Vector2(0.0348, 0.0555)]), gold, Vector3.ZERO, d)
			_mesh(_lathe([Vector2(0.0344, 0.0455), Vector2(0.0346, 0.0495), Vector2(0.0339, 0.0495), Vector2(0.0337, 0.0455)]), navy, Vector3.ZERO, d)
			_mesh(_lathe([Vector2(0.0614, 0.0176), Vector2(0.0618, 0.0186), Vector2(0.0597, 0.0198), Vector2(0.0597, 0.0186)]), gold, Vector3.ZERO, d)
			var coffee := _plain(Color(0.2, 0.09, 0.035), 0.15)
			liq.append({"n": _mesh(_lathe([Vector2(0, 0.043), Vector2(0.029, 0.043)]), coffee, Vector3.ZERO, d), "mode": "disc", "y": 0.043})
			var crema := _plain(Color(0.36, 0.19, 0.08), 0.4)
			liq.append({"n": _mesh(_lathe([Vector2(0, 0.0435), Vector2(0.02, 0.0435)]), crema, Vector3.ZERO, d), "mode": "disc", "y": 0.0435})
			var handle := TorusMesh.new()
			handle.inner_radius = 0.0125
			handle.outer_radius = 0.0205
			handle.rings = 12
			handle.ring_segments = 6
			var h := _mesh(handle, china, Vector3(0.0505, 0.034, 0), d)
			h.rotation.x = PI / 2
		"juice":
			var glass := _glass(Color(0.85, 0.92, 1.0, 0.28))
			glass.cull_mode = BaseMaterial3D.CULL_DISABLED
			_mesh(_lathe([Vector2(0, 0.0), Vector2(0.022, 0.0), Vector2(0.026, 0.02), Vector2(0.03, 0.11), Vector2(0.0285, 0.11),
				Vector2(0.0245, 0.02), Vector2(0, 0.012)]), glass, Vector3.ZERO, d)
			var juice := _plain(Color(1.0, 0.55, 0.06, 0.85), 0.2)
			juice.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			juice.emission_enabled = true
			juice.emission = Color(0.9, 0.35, 0.02)
			juice.emission_energy_multiplier = 0.35
			liq.append({"n": _mesh(_lathe([Vector2(0, 0.013), Vector2(0.0225, 0.02), Vector2(0.027, 0.095), Vector2(0, 0.095)]), juice, Vector3.ZERO, d), "mode": "vol"})
			var ice := _glass(Color(0.9, 0.97, 1.0, 0.45))
			for pos in [Vector3(-0.01, 0.085, 0.006), Vector3(0.012, 0.09, -0.008)]:
				var cube := BoxMesh.new()
				cube.size = Vector3(0.016, 0.016, 0.016)
				var ci := _mesh(cube, ice, pos, d)
				ci.rotation = Vector3(0.4, 0.7, 0.2)
				liq.append({"n": ci, "mode": "ice", "y": pos.y})
			var straw := _mesh(_cyl(0.0035, 0.0035, 0.14), _plain(Color(0.9, 0.15, 0.15), 0.4), Vector3(0.012, 0.075, 0.004), d)
			straw.rotation.z = -0.18
			var slice := _mesh(_cyl(0.024, 0.024, 0.004), _plain(Color(0.95, 0.45, 0.05), 0.5), Vector3(-0.03, 0.1, 0), d)
			slice.rotation.z = PI / 2
			_mesh(_cyl(0.021, 0.021, 0.0045), _plain(Color(1.0, 0.7, 0.25), 0.5), Vector3(-0.0302, 0.1, 0), d).rotation.z = PI / 2
		_:
			# tea in a little tulip glass with a gold rim, on a saucer
			var glass := _glass(Color(0.9, 0.95, 1.0, 0.3))
			glass.cull_mode = BaseMaterial3D.CULL_DISABLED
			d.set_meta("saucer", _mesh(saucer, china, Vector3.ZERO, d))
			_mesh(_lathe([Vector2(0, 0.008), Vector2(0.02, 0.008), Vector2(0.016, 0.02), Vector2(0.022, 0.04), Vector2(0.031, 0.062), Vector2(0.032, 0.076),
				Vector2(0.0305, 0.076), Vector2(0.0295, 0.062), Vector2(0.021, 0.04), Vector2(0.0145, 0.02), Vector2(0, 0.015)]), glass, Vector3.ZERO, d)
			var tea := _plain(Color(0.42, 0.11, 0.01, 0.96), 0.1)
			tea.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			tea.emission_enabled = true
			tea.emission = Color(0.6, 0.18, 0.02)
			tea.emission_energy_multiplier = 0.3
			liq.append({"n": _mesh(_lathe([Vector2(0, 0.016), Vector2(0.0145, 0.021), Vector2(0.021, 0.041), Vector2(0.028, 0.058), Vector2(0, 0.058)]), tea, Vector3.ZERO, d), "mode": "vol"})
			_mesh(_lathe([Vector2(0.0316, 0.0755), Vector2(0.0316, 0.0775), Vector2(0.0299, 0.0775), Vector2(0.0299, 0.0755)]), gold, Vector3.ZERO, d)
			_mesh(_lathe([Vector2(0.0205, 0.0085), Vector2(0.0205, 0.0075), Vector2(0.018, 0.0075), Vector2(0.018, 0.0085)]), gold, Vector3.ZERO, d)
	if kind != "juice":
		var steam := _steam_node(Vector3(0, 0.085, 0), 0.5, 7)
		d.add_child(steam)
		d.set_meta("steam", steam)
	d.scale = Vector3.ONE * 1.2
	return d

## Surface of revolution from (radius, height) points, e.g. a cup profile.
func _lathe(prof: Array, seg := 24) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in prof.size() - 1:
		var a: Vector2 = prof[i]
		var b: Vector2 = prof[i + 1]
		for j in seg:
			var t0 := TAU * j / seg
			var t1 := TAU * (j + 1) / seg
			var p00 := Vector3(a.x * cos(t0), a.y, a.x * sin(t0))
			var p01 := Vector3(a.x * cos(t1), a.y, a.x * sin(t1))
			var p10 := Vector3(b.x * cos(t0), b.y, b.x * sin(t0))
			var p11 := Vector3(b.x * cos(t1), b.y, b.x * sin(t1))
			for v in [p00, p10, p11, p00, p11, p01]:
				st.add_vertex(v)
	st.generate_normals()
	return st.commit()

## level 1 = full, 0 = empty.
func set_level(d: Node3D, lv: float) -> void:
	for e in d.get_meta("liq"):
		var n: MeshInstance3D = e.n
		n.visible = lv > 0.02 and (e.mode != "ice" or lv > 0.5)
		match e.mode:
			"vol":
				n.scale.y = maxf(lv, 0.05)
			"disc":
				n.position.y = (0.012 + (e.y - 0.012) * lv) - e.y
			"ice":
				n.position.y = (e.y * (0.45 + 0.55 * lv)) - e.y
	if d.has_meta("steam"):
		d.get_meta("steam").emitting = lv > 0.5

func _yaw_for(seat: int) -> float:
	if not players.has(seat):
		return 0.0
	var p: Node3D = players[seat]
	var sgn := 1.0 if p.to_local(p.hand_rest_world()).x >= 0.0 else -1.0
	var right: Vector3 = p.global_transform.basis.x * sgn
	return atan2(-right.z, right.x)

func place_cup(seat: int, drink: Node3D) -> void:
	var yaw := _yaw_for(seat)
	drink.set_meta("yaw", yaw)
	drink.basis = Basis(Vector3.UP, yaw) * Basis.from_scale(drink.scale)
	if cups.has(seat) and is_instance_valid(cups[seat]):
		cups[seat].queue_free()
	if saucers.has(seat) and is_instance_valid(saucers[seat]):
		saucers[seat].queue_free()
	saucers.erase(seat)
	cups[seat] = drink

func clear_cups() -> void:
	sipping = {}
	for k in saucers:
		if is_instance_valid(saucers[k]):
			saucers[k].queue_free()
	saucers = {}
	for s in cups:
		if is_instance_valid(cups[s]):
			cups[s].queue_free()
	cups = {}

func _serve_move(w: Node3D, n: Node3D, from: Vector3, to: Vector3, grip: Vector3, time: float) -> void:
	var tw := create_tween()
	tw.tween_method(func(k: float):
		_slide(k, n, from, to)
		w.hold_tray(n.global_position + grip), 0.0, 1.0, time)
	await tw.finished
	n.global_position = to
	w.hold_tray(to + grip)

func _slide(k: float, drink: Node3D, from: Vector3, to: Vector3) -> void:
	drink.global_position = from.lerp(to, k) + Vector3(0, sin(k * PI) * 0.1, 0)

func _route(seat: int) -> Array:
	var pts: Array = [HOME, Vector3(0.12, 0, -2.6), Vector3(0.12, 0, -1.55)]
	match seat:
		1:
			pts += [Vector3(1.7, 0, -1.55), Vector3(1.7, 0, -0.6), Vector3(1.09, 0, -0.6)]
		2:
			pts += [Vector3(-0.6, 0, -1.55), Vector3(-0.6, 0, -0.97)]
		3:
			pts += [Vector3(-1.7, 0, -1.55), Vector3(-1.8, 0, -1.0), Vector3(-1.09, 0, -0.6)]
		_:
			pts += [Vector3(1.7, 0, -1.55), Vector3(1.7, 0, 1.0), Vector3(0.85, 0, 1.0)]
	return pts

## The owner carries a drink to `seat`, sets it down and goes back.
func serve(seat: int, kind: String) -> void:
	var w: Node3D = owner_npc
	if w.busy:
		return
	var route := _route(seat)
	var drink := make_drink(kind)
	w.put_tray(true)
	w.tray.add_child(drink)
	drink.position = Vector3(0, 0.006, 0)
	var spot_at: Vector3 = route.back()
	var yaw := atan2(-spot_at.x, -spot_at.z)
	if not await w.walk_route(route, yaw):
		return
	var cup := CUP_SPOT[seat] as Vector3
	var to := Vector3(cup.x, TABLE_Y + RIM_Y, cup.z)
	# 1) the right hand takes the saucer off the tray and sets it on the table
	var sa: Node3D = drink.get_meta("saucer") if drink.has_meta("saucer") else null
	if sa:
		var gt := sa.global_transform
		sa.get_parent().remove_child(sa)
		add_child(sa)
		sa.global_transform = gt
		var sfrom := sa.global_position
		await w.pose_serve(true, sfrom + Vector3(0.0, 0.03, 0.0))
		await _serve_move(w, sa, sfrom, to, Vector3(0.0, 0.03, 0.0), 0.5)
		await w.pose_serve(false, to + Vector3(0.0, 0.1, 0.0))
	# 2) then the cup, by its handle, lowered onto the saucer
	var cfrom := drink.global_position
	var grip := Vector3(0.0, 0.03, 0.0)
	await w.pose_serve(true, cfrom + grip)
	drink.reparent(self)
	await _serve_move(w, drink, cfrom, to, grip, 0.5)
	place_cup(seat, drink)
	if sa:
		saucers[seat] = sa
	delivered.emit(seat, kind)
	await w.pose_serve(false, to + Vector3(0.0, 0.1, 0.0))
	route.reverse()
	await w.walk_route(route, 0.0)
	w.put_tray(false)

# ------------------------------------------------------------------ helpers

func _steam_node(pos: Vector3, size: float, amount: int) -> CPUParticles3D:
	var puff := QuadMesh.new()
	puff.size = Vector2(0.09, 0.09) * size
	var tex := GradientTexture2D.new()
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 64
	tex.height = 64
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.25), Color(1, 1, 1, 0)])
	tex.gradient = g
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = tex
	mat.no_depth_test = false
	puff.material = mat
	var fx := CPUParticles3D.new()
	fx.mesh = puff
	fx.amount = amount
	fx.lifetime = 2.4
	fx.preprocess = 2.4
	fx.position = pos
	fx.direction = Vector3.UP
	fx.spread = 12.0
	fx.initial_velocity_min = 0.05
	fx.initial_velocity_max = 0.1
	fx.gravity = Vector3(0.01, 0.015, 0)
	fx.scale_amount_min = 0.7
	fx.scale_amount_max = 1.3
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.5))
	grow.add_point(Vector2(1, 1.8))
	fx.scale_amount_curve = grow
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.2, 1.0])
	ramp.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0)])
	fx.color_ramp = ramp
	fx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return fx

func _steam(pos: Vector3, size: float, amount: int) -> void:
	add_child(_steam_node(pos, size, amount))

func _cyl(top: float, bottom: float, h: float) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = h
	return m

func _rod(a: Vector3, b: Vector3, radius: float, mat: Material) -> void:
	var mi := _mesh(_cyl(radius, radius, a.distance_to(b)), mat, (a + b) / 2.0, self)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.basis = Basis(Quaternion(Vector3.UP, (b - a).normalized()))

func _sign(text: String, pos: Vector3, yaw: float, size: int, col: Color) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = FONT
	l.font_size = size
	l.pixel_size = 0.0035
	l.modulate = col
	l.outline_size = 6
	l.position = pos
	l.rotation.y = yaw
	l.double_sided = false
	add_child(l)
	return l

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
	return _mesh(_cyl(top, bottom, h), mat, pos, self)

func sphere(r: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = 12
	m.rings = 6
	return _mesh(m, mat, pos, self)

func _plain(c: Color, rough: float, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m

func _glass(c: Color) -> StandardMaterial3D:
	var m := _plain(c, 0.05)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m

func _pbr(c: Texture2D, n: Texture2D, r: Texture2D, per_metre: float, tint: Color) -> StandardMaterial3D:
	var m := _plain(tint, 1.0)
	m.albedo_texture = c
	m.normal_enabled = true
	m.normal_texture = n
	m.normal_scale = 1.2
	m.roughness_texture = r
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * per_metre
	return m

func _textured(tex: Texture2D, per_metre: float, tint: Color, rough: float) -> StandardMaterial3D:
	var m := _plain(tint, rough)
	m.albedo_texture = tex
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * per_metre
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

# ------------------------------------------------------------------ drinking

func is_sipping(seat: int) -> bool:
	return sipping.get(seat, false)

func sips_left(seat: int) -> int:
	if cups.has(seat) and is_instance_valid(cups[seat]):
		return cups[seat].get_meta("sips", 0)
	return 0

func _mouth(seat: int) -> Vector3:
	if seat == 0:
		return Vector3(0.1, 1.15, 0.8)
	return players[seat].to_global(Vector3(0, 1.24, 0.2))

func _carry_step(k: float, p: Node3D, cup: Node3D, from: Vector3, to: Vector3, arc: float, axis: Vector3, t0: float, t1: float) -> void:
	cup.global_position = from.lerp(to, k) + Vector3(0, sin(k * PI) * arc, 0)
	var yaw: float = cup.get_meta("yaw", 0.0)
	cup.basis = Basis(axis, lerpf(t0, t1, smoothstep(0.35, 1.0, k)) * 0.75) * Basis(Vector3.UP, yaw) * Basis.from_scale(cup.scale)
	p.set_drink(lerpf(t0, t1, smoothstep(0.35, 1.0, k)))
	cup.global_position += p.hand_hold(cup.global_transform * HANDLE, 0.02)   # the cup follows the hand

func _carry(p: Node3D, cup: Node3D, from: Vector3, to: Vector3, time: float, arc: float, axis: Vector3, t0: float, t1: float) -> void:
	var tw := create_tween()
	tw.tween_method(_carry_step.bind(p, cup, from, to, arc, axis, t0, t1), 0.0, 1.0, time)
	await get_tree().create_timer(time + 0.02).timeout

func _level_step(k: float, cup: Node3D, a: float, b: float) -> void:
	set_level(cup, lerpf(a, b, k))

func _lift_step(k: float, p: Node3D, saucer: Node3D, cup: Node3D, from: Vector3, to: Vector3) -> void:
	var at := from.lerp(to, k)
	var miss: Vector3 = p.hand_hold_l(at + p.side_dir(p.off_side()) * 0.058 + Vector3(0, 0.017, 0), 0.02)
	saucer.global_position = at + miss   # the saucer follows the hand
	cup.global_position = at + miss

func _lift(p: Node3D, saucer: Node3D, cup: Node3D, from: Vector3, to: Vector3, time: float) -> void:
	var tw := create_tween()
	tw.tween_method(_lift_step.bind(p, saucer, cup, from, to), 0.0, 1.0, time)
	await get_tree().create_timer(time + 0.02).timeout

func _slide_pair(k: float, saucer: Node3D, cup: Node3D, from: Vector3, to: Vector3) -> void:
	var at := from.lerp(to, k)
	saucer.global_position = at
	cup.global_position = at

func _slide_both(saucer: Node3D, cup: Node3D, from: Vector3, to: Vector3, time: float) -> void:
	var tw := create_tween()
	tw.tween_method(_slide_pair.bind(saucer, cup, from, to), 0.0, 1.0, time)
	await get_tree().create_timer(time + 0.02).timeout

## One sip (a third of the cup), or the whole thing at once. False if nothing to drink.
## The saucer is lifted in the off hand, the right hand takes the cup off it to drink,
## puts it back on the saucer, and the saucer goes back down on the table.
func sip(seat: int, all := false) -> bool:
	if is_sipping(seat) or sips_left(seat) <= 0:
		return false
	var cup: Node3D = cups[seat]
	var left: int = cup.get_meta("sips")
	var take := left if all else 1
	sipping[seat] = true
	var p: Node3D = players[seat]
	var home := cup.global_position
	var sa: Node3D = null
	if saucers.has(seat) and is_instance_valid(saucers[seat]):
		sa = saucers[seat]
	elif cup.has_meta("saucer"):
		sa = cup.get_meta("saucer")
		var gt := sa.global_transform
		sa.get_parent().remove_child(sa)
		add_child(sa)
		sa.global_transform = gt
		saucers[seat] = sa
	var mouth := _mouth(seat)
	var face := Vector3(mouth.x - home.x, 0, mouth.z - home.z).normalized()
	var axis := Vector3.UP.cross(face)
	var lv0: float = cup.get_meta("level")
	var lv1: float = maxf(0.0, lv0 - take / 3.0)
	var hold := 0.5 if not all else 1.4
	if sa != null:
		var sx := -0.05 if p.hand_side() == "R" else 0.05
		var near: Vector3 = p.to_global(Vector3(sx, TABLE_Y + 0.004, 0.5))
		var held: Vector3 = p.to_global(Vector3(sx, 1.0, 0.46))
		# pull saucer and cup toward us, the other hand takes it and lifts it
		await _slide_both(sa, cup, home, near, 0.35)
		await p.hand_to_l(p.wrist_for_world(near + p.side_dir(p.off_side()) * 0.058 + Vector3(0, 0.017, 0), p.off_side()), 0.3)
		await _lift(p, sa, cup, near, held, 0.4)
		held = sa.global_position
		await p.hand_to(p.wrist_for_world(held + cup.global_transform.basis * HANDLE, p.hand_side()), 0.3)
		await _carry(p, cup, held, mouth, 0.55, 0.05, axis, 0.0, 1.0)
		var tw := create_tween()
		tw.tween_method(_level_step.bind(cup, lv0, lv1), 0.0, 1.0, hold)
		await get_tree().create_timer(hold + 0.02).timeout
		await _carry(p, cup, mouth, held, 0.5, 0.05, axis, 1.0, 0.0)
		cup.global_position = held   # settles onto the saucer
		clink.emit("cup")
		p.hand_release()
		await _lift(p, sa, cup, held, near, 0.4)
		clink.emit("saucer")
		await p.hand_release_l()
		await _slide_both(sa, cup, sa.global_position, home, 0.35)
	else:
		var grip: Vector3 = p.hand_rest_world() + Vector3(0, 0.035, 0)
		await p.hand_to(home + Vector3(0, 0.05, 0), 0.3)
		await _carry(p, cup, home, grip, 0.25, 0.0, axis, 0.0, 0.0)
		await _carry(p, cup, grip, mouth, 0.55, 0.05, axis, 0.0, 1.0)
		var tw2 := create_tween()
		tw2.tween_method(_level_step.bind(cup, lv0, lv1), 0.0, 1.0, hold)
		await get_tree().create_timer(hold + 0.02).timeout
		await _carry(p, cup, mouth, grip, 0.5, 0.05, axis, 1.0, 0.0)
		await _carry(p, cup, grip, home, 0.3, 0.0, axis, 0.0, 0.0)
	cup.basis = Basis(Vector3.UP, cup.get_meta("yaw", 0.0)) * Basis.from_scale(cup.scale)
	cup.set_meta("sips", left - take)
	cup.set_meta("level", lv1)
	sipped.emit(seat, lv1)
	await p.hand_release()
	sipping[seat] = false
	return true

# ------------------------------------------------------------------ props

func _glow(c: Color, e := 1.5) -> StandardMaterial3D:
	var m := _plain(c, 0.4)
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = e
	return m

func _sb(size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var b := box(size, pos, mat)
	b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return b

func _sc(r: float, h: float, pos: Vector3, mat: Material, r2 := -1.0) -> MeshInstance3D:
	var c := cylinder(r, r if r2 < 0.0 else r2, h, pos, mat)
	c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return c

func _props() -> void:
	var dark := _wood(Color(0.05, 0.025, 0.012), Color(0.17, 0.08, 0.035), 0.5)
	var wood := _wood(Color(0.07, 0.04, 0.025), Color(0.2, 0.12, 0.065), 0.45)
	var brass := _plain(Color(0.78, 0.6, 0.25), 0.35, 0.6)
	var chrome := _plain(Color(0.78, 0.8, 0.82), 0.3, 0.5)
	var white := _plain(Color(0.9, 0.9, 0.86), 0.5)
	# skirting boards and crown moulding
	var trim := _wood(Color(0.04, 0.02, 0.01), Color(0.12, 0.06, 0.03), 0.5)
	_sb(Vector3(4.1, 0.11, 0.025), Vector3(0.3, 0.055, BACK_Z + 0.013), trim)
	_sb(Vector3(0.025, 0.11, 5.6), Vector3(2.34, 0.055, -0.4), trim)
	_sb(Vector3(0.025, 0.11, 1.3), Vector3(-2.34, 0.055, -2.6), trim)
	_sb(Vector3(0.025, 0.11, 2.4), Vector3(-2.34, 0.055, 0.25), trim)
	_sb(Vector3(4.7, 0.08, 0.06), Vector3(0, 2.96, BACK_Z + 0.03), trim)
	_sb(Vector3(0.06, 0.08, 5.6), Vector3(2.32, 2.96, -0.4), trim)
	_sb(Vector3(0.06, 0.08, 5.6), Vector3(-2.32, 2.96, -0.4), trim)
	# ceiling beams
	for z in [-2.9, -0.5, 1.4]:
		_sb(Vector3(4.7, 0.13, 0.12), Vector3(0, 2.93, z), dark)
	# doormat
	_sb(Vector3(0.62, 0.018, 0.9), Vector3(-1.9, 0.009, -1.4), _plain(Color(0.09, 0.07, 0.05), 1.0))
	_sb(Vector3(0.5, 0.019, 0.04), Vector3(-1.9, 0.0095, -1.4), _plain(Color(0.45, 0.12, 0.08), 1.0))
	# Libyan flag on the left wall (red, black, green; white crescent and star)
	_sc(0.012, 1.0, Vector3(-2.335, 2.2, 0.8), brass).rotation.x = PI / 2
	_sb(Vector3(0.012, 0.12, 0.9), Vector3(-2.338, 2.12, 0.8), _plain(Color(0.75, 0.08, 0.1), 1.0))
	_sb(Vector3(0.012, 0.24, 0.9), Vector3(-2.338, 1.94, 0.8), _plain(Color(0.03, 0.03, 0.03), 1.0))
	_sb(Vector3(0.012, 0.12, 0.9), Vector3(-2.338, 1.76, 0.8), _plain(Color(0.05, 0.45, 0.18), 1.0))
	var cres := _sc(0.07, 0.006, Vector3(-2.331, 1.94, 0.79), white)
	cres.rotation.z = PI / 2
	var cut := _sc(0.058, 0.007, Vector3(-2.329, 1.94, 0.815), _plain(Color(0.03, 0.03, 0.03), 1.0))
	cut.rotation.z = PI / 2
	sphere(0.018, Vector3(-2.328, 1.94, 0.86), white).scale = Vector3(0.3, 1.0, 1.0)
	# calligraphy frame
	_gilded("ما شاء الله", Vector3(-2.33, 1.75, -0.3), PI / 2, Vector2(0.62, 0.42))
	# light switch and socket near the door
	_sb(Vector3(0.012, 0.08, 0.08), Vector3(-2.345, 1.25, -0.72), white)
	_sb(Vector3(0.01, 0.03, 0.02), Vector3(-2.34, 1.25, -0.72), _plain(Color(0.7, 0.7, 0.66), 0.4))
	_sb(Vector3(0.012, 0.08, 0.08), Vector3(-2.345, 0.4, 0.45), white)
	# TV on the right wall showing a football match
	var tvx := 2.3
	_sb(Vector3(0.05, 0.52, 0.88), Vector3(tvx, 2.05, 0.5), _plain(Color(0.03, 0.03, 0.035), 0.4))
	_sb(Vector3(0.12, 0.06, 0.12), Vector3(tvx + 0.04, 2.05, 0.5), _plain(Color(0.12, 0.12, 0.13), 0.6, 0.5))
	var vp := SubViewport.new()
	vp.size = Vector2i(512, 288)
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_2X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	tv_match = TVMatch.new()
	var view3d := TVMatch3D.new()
	vp.add_child(view3d)
	tv_match.name = "Sim"
	vp.add_child(tv_match)
	view3d.build(tv_match)
	tv_mat = _plain(Color.WHITE, 0.25)
	tv_mat.albedo_texture = vp.get_texture()
	tv_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var qm := QuadMesh.new()
	qm.size = Vector2(0.8, 0.45)
	var scr := _mesh(qm, tv_mat, Vector3(tvx - 0.03, 2.05, 0.5), self)
	scr.rotation.y = -PI / 2.0
	scr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# match sound: crowd murmur loop, roar and the commentator when somebody scores
	var tvpos := Vector3(tvx - 0.1, 2.05, 0.5)
	var crowd := _tv_player("res://audio/tv_crowd.wav", tvpos, -17.0, true)
	var roar := _tv_player("res://audio/tv_goal.wav", tvpos, -9.0, false)
	var talk := _tv_player("res://audio/tv_commentary.mp3", tvpos, -8.0, false)
	tv_match.goal.connect(func(team: int) -> void:
		tv_goal.emit(team)
		if roar:
			roar.play()
		if talk and not talk.playing:
			talk.play())
	if crowd:
		crowd.play()
	# wall air-conditioner with a standby light
	_sb(Vector3(0.24, 0.28, 0.92), Vector3(2.22, 2.62, -0.75), _plain(Color(0.88, 0.88, 0.84), 0.45))
	_sb(Vector3(0.2, 0.03, 0.86), Vector3(2.19, 2.5, -0.75), _plain(Color(0.7, 0.7, 0.68), 0.5))
	ac_led = _glow(Color(0.2, 1.0, 0.3), 1.5)
	sphere(0.008, Vector3(2.09, 2.66, -0.4), ac_led)
	_sc(0.014, 1.0, Vector3(2.3, 2.0, -1.2), _plain(Color(0.8, 0.8, 0.78), 0.5))
	# fire extinguisher
	_sc(0.065, 0.42, Vector3(2.26, 0.46, -1.0), _plain(Color(0.75, 0.05, 0.04), 0.4, 0.3))
	_sc(0.02, 0.1, Vector3(2.26, 0.72, -1.0), _plain(Color(0.05, 0.05, 0.05), 0.5))
	_sb(Vector3(0.03, 0.04, 0.12), Vector3(2.26, 0.78, -1.0), _plain(Color(0.05, 0.05, 0.05), 0.5))
	_sb(Vector3(0.03, 0.04, 0.16), Vector3(2.32, 0.55, -1.0), chrome)
	# drinks fridge and water cooler (behind the player, still seen from the side)
	var fz := 1.75
	_sb(Vector3(0.62, 1.75, 0.7), Vector3(2.03, 0.875, fz), _plain(Color(0.09, 0.09, 0.1), 0.5))
	_sb(Vector3(0.01, 1.5, 0.6), Vector3(1.715, 0.9, fz), _glow(Color(0.7, 0.85, 1.0, 0.5), 0.35))
	var cols := [Color(0.8, 0.1, 0.08), Color(0.9, 0.55, 0.05), Color(0.1, 0.5, 0.15), Color(0.95, 0.95, 0.9), Color(0.1, 0.25, 0.7)]
	for r in 4:
		_sb(Vector3(0.4, 0.012, 0.58), Vector3(1.86, 0.35 + r * 0.38, fz), chrome)
		for c in 5:
			_sc(0.026, 0.2, Vector3(1.76, 0.46 + r * 0.38, fz - 0.22 + c * 0.11), _plain(cols[(r + c) % 5], 0.2))
	_sb(Vector3(0.03, 1.0, 0.03), Vector3(1.7, 0.95, fz + 0.28), chrome)
	_sb(Vector3(0.64, 0.14, 0.72), Vector3(2.02, 1.8, fz), _glow(Color(0.85, 0.1, 0.08), 0.9))
	_sign("بارد", Vector3(1.695, 1.8, fz), -PI / 2, 40, Color(1, 1, 1))
	var wc := Vector3(-2.18, 0, 1.9)
	_sb(Vector3(0.34, 0.95, 0.34), wc + Vector3(0, 0.475, 0), white)
	_sc(0.13, 0.4, wc + Vector3(0, 1.15, 0), _glass(Color(0.3, 0.55, 0.9, 0.55)))
	_sb(Vector3(0.05, 0.05, 0.05), wc + Vector3(0.18, 0.8, 0.05), _plain(Color(0.15, 0.3, 0.75), 0.4))
	_sb(Vector3(0.05, 0.05, 0.05), wc + Vector3(0.18, 0.8, -0.05), _plain(Color(0.75, 0.15, 0.1), 0.4))
	# wall sconces
	var shade := _glow(Color(1.0, 0.78, 0.45), 1.3)
	for sp in [Vector3(-2.3, 2.1, 0.0), Vector3(-2.3, 2.1, 1.6), Vector3(2.3, 2.1, 1.1)]:
		var sx := 1.0 if sp.x < 0.0 else -1.0
		_sb(Vector3(0.05, 0.1, 0.05), sp, brass)
		var sh := _sc(0.045, 0.14, sp + Vector3(sx * 0.07, 0.04, 0), shade, 0.07)
		sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bulbs.append(shade)
	# sideboard under the bottle shelf: dallah, dates, jars, lamp
	box(Vector3(1.5, 0.8, 0.4), Vector3(-1.0, 0.4, -3.05), wood)
	box(Vector3(1.56, 0.03, 0.44), Vector3(-1.0, 0.815, -3.05), _wood(Color(0.16, 0.09, 0.045), Color(0.34, 0.2, 0.1), 0.3))
	for i in 3:
		_sb(Vector3(0.44, 0.66, 0.02), Vector3(-1.5 + i * 0.5, 0.4, -2.845), dark)
		sphere(0.014, Vector3(-1.38 + i * 0.5, 0.42, -2.83), brass)
	var dx := -1.5
	_sc(0.045, 0.2, Vector3(dx, 0.93, -3.05), brass, 0.075)
	_sc(0.03, 0.05, Vector3(dx, 1.06, -3.05), brass, 0.045)
	_sc(0.012, 0.1, Vector3(dx + 0.09, 0.95, -3.05), brass).rotation.z = -0.8
	var hd := _sc(0.006, 0.13, Vector3(dx - 0.08, 0.96, -3.05), brass)
	hd.rotation.z = 0.5
	_sc(0.1, 0.02, Vector3(-1.1, 0.835, -3.0), _plain(Color(0.85, 0.8, 0.7), 0.4))
	for i in 7:
		var a := TAU * i / 7.0
		sphere(0.017, Vector3(-1.1 + cos(a) * 0.05, 0.858, -3.0 + sin(a) * 0.05), _plain(Color(0.28, 0.12, 0.05), 0.5))
	for i in 3:
		_sc(0.055, 0.15, Vector3(-0.75 + i * 0.13, 0.9, -3.08), _glass(Color(0.85, 0.85, 0.8, 0.35)))
		_sc(0.05, 0.1, Vector3(-0.75 + i * 0.13, 0.875, -3.08), _plain([Color(0.55, 0.3, 0.1), Color(0.8, 0.7, 0.2), Color(0.5, 0.1, 0.1)][i], 0.6))
	_sc(0.07, 0.015, Vector3(-0.6, 0.83, -2.95), white)
	var lamp_m := _glow(Color(1.0, 0.8, 0.5), 1.4)
	_sc(0.045, 0.03, Vector3(-1.9, 0.84, -3.05), brass)
	_sc(0.012, 0.18, Vector3(-1.9, 0.94, -3.05), brass)
	_sc(0.07, 0.12, Vector3(-1.9, 1.07, -3.05), lamp_m, 0.12)
	bulbs.append(lamp_m)
	# cake stand with a dome on the counter
	_sc(0.1, 0.012, Vector3(1.22, 1.07, -2.2), white)
	_sc(0.012, 0.04, Vector3(1.22, 1.055, -2.2), white)
	for i in 4:
		var pa := TAU * i / 4.0
		var pm := sphere(0.03, Vector3(1.22 + cos(pa) * 0.045, 1.09, -2.2 + sin(pa) * 0.045), _plain([Color(0.62, 0.4, 0.16), Color(0.5, 0.3, 0.1)][i % 2], 0.7))
		pm.scale = Vector3(1.0, 0.55, 1.0)
	var dome := sphere(0.11, Vector3(1.22, 1.12, -2.2), _glass(Color(0.85, 0.9, 0.95, 0.22)))
	dome.scale = Vector3(1.0, 0.85, 1.0)
	# tip jar, menu stand, bell
	_sc(0.04, 0.09, Vector3(2.02, 1.095, -1.98), _glass(Color(0.85, 0.9, 0.9, 0.4)))
	_sc(0.03, 0.01, Vector3(2.02, 1.07, -1.98), brass)
	_sc(0.035, 0.03, Vector3(0.78, 1.07, -1.98), brass, 0.05)
	_sb(Vector3(0.11, 0.15, 0.01), Vector3(1.6, 1.12, -1.98), _plain(Color(0.9, 0.85, 0.7), 0.6)).rotation.x = -0.25
	# pendant lamp over the regulars' table
	_sc(0.004, 0.75, Vector3(-1.3, 2.55, -2.3), _plain(Color(0.03, 0.03, 0.03), 0.8))
	_sc(0.04, 0.1, Vector3(-1.3, 2.12, -2.3), brass, 0.16)
	var pb := _glow(Color(1.0, 0.82, 0.5), 1.8)
	sphere(0.04, Vector3(-1.3, 2.08, -2.3), pb)
	bulbs.append(pb)
	# the regulars' table: newspaper, prayer beads, sugar bowl, cigarettes
	var tt := 0.762
	var paper := _sb(Vector3(0.3, 0.003, 0.22), Vector3(-1.3, tt + 0.002, -2.46), _plain(Color(0.78, 0.74, 0.64), 0.9))
	paper.rotation.y = 0.35
	var hl := _sign("الأخبار", Vector3(-1.3, tt + 0.006, -2.46), 0.35, 18, Color(0.1, 0.1, 0.1))
	hl.rotation.x = -PI / 2
	hl.rotation.y = 0.35
	hl.outline_size = 0
	var bead := _plain(Color(0.55, 0.28, 0.08), 0.25, 0.1)
	for i in 33:
		var ba := TAU * i / 33.0
		sphere(0.0075, Vector3(-1.5 + cos(ba) * 0.05, tt + 0.008, -2.18 + sin(ba) * 0.035), bead).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sc(0.004, 0.05, Vector3(-1.5, tt + 0.008, -2.13), _plain(Color(0.6, 0.12, 0.1), 0.9)).rotation.x = PI / 2
	_sc(0.035, 0.04, Vector3(-1.12, tt + 0.02, -2.42), _plain(Color(0.9, 0.9, 0.88), 0.3))
	_sc(0.036, 0.012, Vector3(-1.12, tt + 0.046, -2.42), _plain(Color(0.9, 0.9, 0.88), 0.3))
	_sb(Vector3(0.055, 0.02, 0.085), Vector3(-1.05, tt + 0.011, -2.14), _plain(Color(0.7, 0.15, 0.1), 0.6)).rotation.y = 0.5
	_sb(Vector3(0.04, 0.012, 0.015), Vector3(-1.2, tt + 0.007, -2.2), _plain(Color(0.1, 0.5, 0.7), 0.3)).rotation.y = 0.2
	_steam(Vector3(-1.1, 0.83, -2.2), 0.45, 5)
	_steam(Vector3(-1.5, 0.83, -2.4), 0.45, 5)
	# the cafe cat, asleep on the floor
	cat_body = Node3D.new()
	cat_body.position = Vector3(-0.45, 0.0, -2.95)
	cat_body.rotation.y = 0.6
	add_child(cat_body)
	var fur := _plain(Color(0.55, 0.32, 0.14), 1.0)
	var fur2 := _plain(Color(0.88, 0.8, 0.65), 1.0)
	var cb := sphere(0.14, Vector3(0, 0.1, 0), fur)
	cb.scale = Vector3(1.0, 0.75, 0.8)
	cb.reparent(cat_body, false)
	var ch := sphere(0.075, Vector3(0.15, 0.07, 0.05), fur)
	ch.reparent(cat_body, false)
	for ez in [-0.035, 0.035]:
		var ear := MeshInstance3D.new()
		var em := CylinderMesh.new()
		em.top_radius = 0.0
		em.bottom_radius = 0.025
		em.height = 0.04
		ear.mesh = em
		ear.material_override = fur
		ear.position = Vector3(0.14, 0.14, 0.05 + ez)
		cat_body.add_child(ear)
	var tail := sphere(0.04, Vector3(-0.1, 0.05, 0.12), fur2)
	tail.scale = Vector3(2.4, 0.7, 0.8)
	tail.rotation.y = -0.6
	tail.reparent(cat_body, false)
	var paw := sphere(0.03, Vector3(0.2, 0.03, 0.0), fur2)
	paw.reparent(cat_body, false)

func _tv_player(path: String, pos: Vector3, db: float, loop: bool) -> AudioStreamPlayer3D:
	if not ResourceLoader.exists(path):
		return null
	var st = load(path)
	if st == null:
		return null
	if loop and st is AudioStreamWAV:
		st.loop_mode = AudioStreamWAV.LOOP_FORWARD
		st.loop_begin = 0
		st.loop_end = int(st.get_length() * st.mix_rate)
	var pl := AudioStreamPlayer3D.new()
	pl.stream = st
	pl.position = pos
	pl.volume_db = db
	pl.unit_size = 2.5
	pl.max_distance = 12.0
	add_child(pl)
	return pl
