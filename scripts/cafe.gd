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
	box(Vector3(5, 3, 0.1), Vector3(0, 1.5, BACK_Z - 0.05), brick)
	box(Vector3(5, 0.9, 0.04), Vector3(0, 0.45, BACK_Z + 0.02), paint)
	box(Vector3(5, 0.04, 0.06), Vector3(0, 0.9, BACK_Z + 0.03), dark)
	# right wall
	box(Vector3(0.1, 3, 5.8), Vector3(2.4, 1.5, -0.4), plaster)
	box(Vector3(0.04, 0.9, 5.7), Vector3(2.33, 0.45, -0.4), paint)
	box(Vector3(0.06, 0.04, 5.7), Vector3(2.32, 0.9, -0.4), dark)
	# left wall with a doorway at z = -1.4
	box(Vector3(0.1, 3, 1.4), Vector3(-2.4, 1.5, -2.55), plaster)
	box(Vector3(0.1, 3, 3.45), Vector3(-2.4, 1.5, 0.775), plaster)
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
	box(Vector3(0.28, 0.16, 0.24), Vector3(2.12, 1.13, -2.28), _plain(Color(0.12, 0.1, 0.08), 0.5))
	box(Vector3(0.24, 0.1, 0.02), Vector3(2.12, 1.25, -2.17), _plain(Color(0.6, 0.55, 0.4), 0.4, 0.4))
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
	var sign_l := _sign("مقهى الأصحاب", Vector3(1.3, 2.45, BACK_Z + 0.03), 0.0, 78, Color(1.0, 0.8, 0.45))
	sign_l.outline_modulate = Color(0.25, 0.08, 0.02)
	var board := _plain(Color(0.04, 0.1, 0.08), 0.9)
	box(Vector3(0.05, 0.78, 0.6), Vector3(2.32, 1.75, -2.6), dark)
	box(Vector3(0.03, 0.7, 0.52), Vector3(2.3, 1.75, -2.6), board)
	_sign("القائمة\n————\nقهوة   ٢\nشاي   ١\nعصير  ٣", Vector3(2.275, 1.75, -2.6), -PI / 2, 40, Color(0.92, 0.92, 0.86))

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
	box(Vector3(0.26, 1.0, 0.05), Vector3(-1.62, wy - 0.05, BACK_Z + 0.07), cloth)
	box(Vector3(0.26, 1.0, 0.05), Vector3(-0.38, wy - 0.05, BACK_Z + 0.07), cloth)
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
	cylinder(0.14, 0.1, 0.26, Vector3(-2.05, 0.13, -3.0), _plain(Color(0.45, 0.2, 0.1), 0.9))
	var leaf := _plain(Color(0.08, 0.25, 0.08), 0.9)
	for i in 7:
		var a := TAU * i / 7.0
		sphere(0.13, Vector3(-2.05 + cos(a) * 0.11, 0.5 + (i % 3) * 0.13, -3.0 + sin(a) * 0.11), leaf)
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

func _poster(tex: Texture2D, pos: Vector3, yaw: float) -> void:
	var frame := _wood(Color(0.07, 0.04, 0.02), Color(0.2, 0.12, 0.06), 0.5)
	var f := box(Vector3(0.5, 0.72, 0.04), pos, frame)
	f.rotation.y = yaw
	var m := _plain(Color(0.9, 0.88, 0.85), 0.8)
	m.albedo_texture = tex
	var q := QuadMesh.new()
	q.size = Vector2(0.42, 0.64)
	var mi := _mesh(q, m, pos + Vector3(0, 0, 0), self)
	mi.rotation.y = yaw
	mi.position += Vector3(sin(yaw), 0, cos(yaw)) * 0.022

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
