extends Node3D

const Rules := preload("res://scripts/rules.gd")
const Tile := preload("res://scripts/tile.gd")
const Cafe := preload("res://scripts/cafe.gd")
const FONT := preload("res://fonts/DejaVuSans-Bold.ttf")
const NAMES := ["إنت", "سالم", "الحاج", "مفتاح"]
const ROW_LIMIT := 0.42
const ROW_STEP := 0.11
const TABLE_SCALE := 1.25   # played tiles are drawn bigger for phone screens

var rules := Rules.new()
var cam: Camera3D
var hand_nodes := {}       # Vector2i -> Node3D
var table_root: Node3D
var hand_root: Node3D
var cursors := {}          # side -> {x, z, dir}
var info: Label
var counts: Label
var side_box: HBoxContainer
var again: Button
var selected := Vector2i(-1, -1)
var look := Vector2.ZERO
var press_pos := Vector2.ZERO
var dragging := false
var game_id := 0
var clack: AudioStreamPlayer
var busy := false          # camera is showing the player's move
const SEAT_POS := Vector3(0, 1.43, 1.02)
const TOP_POS := Vector3(0, 1.62, 0.36)

func _ready() -> void:
	add_child(Cafe.new())
	cam = Camera3D.new()
	cam.position = SEAT_POS
	cam.fov = 60
	add_child(cam)
	_aim()
	table_root = Node3D.new()
	table_root.scale = Vector3(TABLE_SCALE, 1, TABLE_SCALE)
	add_child(table_root)
	hand_root = Node3D.new()
	add_child(hand_root)
	clack = AudioStreamPlayer.new()
	clack.stream = _make_clack()
	add_child(clack)
	_build_ui()
	new_game()

func _aim() -> void:
	cam.rotation = Vector3(-0.52 + look.y, look.x, 0)

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var theme := Theme.new()
	theme.default_font = FONT
	theme.default_font_size = 26
	root.theme = theme
	layer.add_child(root)
	var credit := Label.new()
	credit.text = "Table model: Jorgemorillo, CC BY 4.0 (modified)"
	credit.add_theme_font_size_override("font_size", 13)
	credit.modulate = Color(1, 1, 1, 0.45)
	credit.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 8)
	credit.grow_vertical = Control.GROW_DIRECTION_BEGIN
	root.add_child(credit)
	info = _label(root, Control.PRESET_TOP_WIDE, 18)
	counts = _label(root, Control.PRESET_TOP_WIDE, 58)
	for l in [info, counts]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		l.offset_left = 24
	counts.add_theme_font_size_override("font_size", 20)
	counts.modulate = Color(1, 0.85, 0.6, 0.85)
	side_box = HBoxContainer.new()
	side_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	side_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	side_box.add_theme_constant_override("separation", 40)
	root.add_child(side_box)
	_button(side_box, "◄ يسار", func(): _human_play(selected, -1))
	_button(side_box, "يمين ►", func(): _human_play(selected, 1))
	side_box.visible = false
	again = _button(root, "لعبة جديدة", new_game)
	again.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	again.grow_horizontal = Control.GROW_DIRECTION_BOTH
	again.visible = false

func _label(parent: Control, preset: int, y: float) -> Label:
	var l := Label.new()
	l.set_anchors_preset(preset)
	l.offset_top = y
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 8)
	parent.add_child(l)
	return l

func _button(parent: Control, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(200, 80)
	b.pressed.connect(action)
	parent.add_child(b)
	return b

func new_game() -> void:
	game_id += 1
	rules.deal()
	for c in table_root.get_children():
		c.queue_free()
	cursors = {}
	selected = Vector2i(-1, -1)
	again.visible = false
	side_box.visible = false
	_show_hand()
	_next_turn()

func _show_hand() -> void:
	for c in hand_root.get_children():
		c.queue_free()
	hand_nodes = {}
	var hand: Array = rules.hands[0]
	for i in hand.size():
		var t: Vector2i = hand[i]
		var n := Tile.new()
		n.setup(t.x, t.y)
		hand_root.add_child(n)
		var x := (i - (hand.size() - 1) / 2.0) * 0.062
		var raise := 0.025 if t == selected else 0.0
		if rules.turn == 0 and not rules.over and not rules.sides_for(t).is_empty():
			raise += 0.012
		n.position = Vector3(x, 0.83 + raise, 0.56)
		# stand upright (long axis vertical), face tilted to the camera
		n.basis = Basis(Vector3.RIGHT, 0.85) * Basis(Vector3.UP, -PI / 2)
		hand_nodes[t] = n

func _status(msg: String) -> void:
	info.text = msg
	counts.text = "%s: %d    %s: %d    %s: %d" % [
		NAMES[3], rules.hands[3].size(), NAMES[2], rules.hands[2].size(), NAMES[1], rules.hands[1].size()]

func _next_turn() -> void:
	var id := game_id
	_show_hand()
	if rules.over:
		if rules.winner < 0:
			_status("تعادل، اللعبة تسكرت")
		else:
			_status("ربحت! 🎉" if rules.winner == 0 else "ربح %s" % NAMES[rules.winner])
		again.visible = true
		return
	var p := rules.turn
	if p == 0 and rules.can_play(0):
		_status("دورك: اضغط على حجرة مرفوعة")
		return
	_status("ما عندكش، دق!" if p == 0 else "دور %s..." % NAMES[p])
	await get_tree().create_timer(1.1).timeout
	if id != game_id:
		return
	var move := rules.ai_choice()
	if move.is_empty():
		_status("%s دق" % NAMES[p])
		rules.pass_turn()
		await get_tree().create_timer(0.7).timeout
		if id != game_id:
			return
	else:
		_place(move[0], move[1], p)
	_next_turn()

func _human_play(t: Vector2i, side: int) -> void:
	if busy or rules.turn != 0 or rules.over or not rules.sides_for(t).has(side):
		return
	selected = Vector2i(-1, -1)
	side_box.visible = false
	busy = true
	var id := game_id
	# lean over the table, put the tile down, sit back
	await _move_camera(TOP_POS, Vector3(-1.25, 0, 0), 0.45)
	_place(t, side, 0)
	_show_hand()
	await get_tree().create_timer(0.8).timeout
	await _move_camera(SEAT_POS, Vector3(-0.52 + look.y, look.x, 0), 0.4)
	busy = false
	if id == game_id:
		_next_turn()

func _move_camera(pos: Vector3, rot: Vector3, time: float) -> void:
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	tw.tween_property(cam, "position", pos, time)
	tw.tween_property(cam, "rotation", rot, time)
	await tw.finished

func _place(t: Vector2i, side: int, player: int) -> void:
	var first := rules.chain.is_empty()
	var ends := rules.play(t, side)
	var double := t.x == t.y
	var length: float = Tile.W if double else Tile.L
	var x := 0.0
	var z := -0.05
	var dir := side
	if first:
		cursors[-1] = {"x": -length / 2, "z": z, "dir": -1}
		cursors[1] = {"x": length / 2, "z": z, "dir": 1}
	else:
		var c: Dictionary = cursors[side]
		if absf(c.x + c.dir * length) > ROW_LIMIT:
			# new row: right arm comes toward the player, left arm goes away
			c.z += side * ROW_STEP
			c.dir = -c.dir
		x = c.x + c.dir * length / 2
		z = c.z
		dir = c.dir
		c.x += c.dir * length
	var n := Tile.new()
	# value a sits on -X: put the matching pip toward the chain
	if dir > 0:
		n.setup(ends[0], ends[1])
	else:
		n.setup(ends[1], ends[0])
	table_root.add_child(n)
	var target := Vector3(x, Cafe.TABLE_Y + Tile.H / 2, z)
	n.rotation.y = PI / 2 if double else 0.0
	var starts := [Vector3(0, 0.95, 0.55), Vector3(0.65, 0.95, 0), Vector3(0, 0.95, -0.55), Vector3(-0.65, 0.95, 0)]
	n.position = starts[player]
	var tw := create_tween()
	tw.tween_property(n, "position", target, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		clack.pitch_scale = randf_range(0.9, 1.1)
		clack.play())

func _unhandled_input(event: InputEvent) -> void:
	if busy:
		return
	# touch is delivered as emulated mouse events too
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			press_pos = event.position
			dragging = false
		elif not dragging:
			_tap(event.position)
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		if event.position.distance_to(press_pos) > 18:
			dragging = true
		if dragging:
			look.x = clampf(look.x + event.relative.x * 0.003, -0.8, 0.8)
			look.y = clampf(look.y + event.relative.y * 0.002, -0.15, 0.45)
			_aim()

func _tap(pos: Vector2) -> void:
	if rules.turn != 0 or rules.over:
		return
	var best := Vector2i(-1, -1)
	var best_d := 60.0
	for t in hand_nodes:
		var d: float = cam.unproject_position(hand_nodes[t].global_position).distance_to(pos)
		if d < best_d:
			best_d = d
			best = t
	if best.x < 0:
		return
	var sides := rules.sides_for(best)
	side_box.visible = false
	selected = best
	if sides.size() == 1:
		_human_play(best, sides[0])
	elif sides.size() == 2:
		side_box.visible = true
		_show_hand()

## Temporary synthesized tile slam (to be replaced by recorded sounds).
func _make_clack() -> AudioStreamWAV:
	var rate := 22050
	var data := PackedByteArray()
	data.resize(int(rate * 0.12) * 2)
	for i in data.size() / 2:
		var s := float(i) / rate
		var v := (randf_range(-1, 1) * exp(-s * 160) + sin(s * TAU * 950) * exp(-s * 55)) * 0.5
		data.encode_s16(i * 2, int(clampf(v, -1, 1) * 30000))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	return w
