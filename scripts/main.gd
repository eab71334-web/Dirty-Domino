extends Node3D

const Rules := preload("res://scripts/rules.gd")
const Tile := preload("res://scripts/tile.gd")
const Cafe := preload("res://scripts/cafe.gd")
const FONT := preload("res://fonts/DejaVuSans-Bold.ttf")
const NAMES := ["إنت", "سالم", "الحاج", "مفتاح"]
const ROW_LIMIT := 0.42   # how far along X the chain may run before it turns
const Z_NEAR := 0.27      # chain stays between these two on the table
const Z_FAR := -0.37
const GAP := 0.004        # air between tiles
const TABLE_SCALE := 1.25   # played tiles are drawn bigger for phone screens

var rules := Rules.new()
var cam: Camera3D
var hand_nodes := {}       # Vector2i -> Node3D
var table_root: Node3D
var hand_root: Node3D
var cursors := {}          # side -> {pos, heading, sz, turns}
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
const MAX_FUSE := 3
var fuse := [0, 0, 0, 0]            # strikes; at MAX_FUSE the chair blows
var cheated := [false, false, false, false]   # this round, not yet caught
var cheat_box: HBoxContainer
var accuse_box: HBoxContainer
var hide_mode := false
var round_ended := false
var judging := false               # an accusation is being shown
var cafe: Node3D
var sounds := {}
var intro_enabled := true   # tests switch this off
var intro_active := false
var intro_done := false
var cam_tween: Tween
var ui_layer: CanvasLayer
var intro_layer: CanvasLayer
var intro_root: Control
var deal_anim := false
var ordered := false           # one drink per round
var shield := false            # coffee: a wrong accusation costs nothing
var orders: Array = []         # waiting for the owner: {seat, kind, gid}
var serving := false
var current_order := {}
var menu_box: VBoxContainer
var busy := false          # camera is showing the player's move
const SEAT_POS := Vector3(0, 1.43, 1.02)
const TOP_POS := Vector3(0, 1.62, 0.36)

func _ready() -> void:
	rules.target = int(Profile.session["target"])
	intro_enabled = intro_enabled and bool(Profile.session["intro"])
	cafe = Cafe.new()
	add_child(cafe)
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
	# recorded sounds are picked up from res://audio/ when present
	for n in ["slam", "accuse", "sneak", "boom", "haj_start", "caught", "wrong", "door", "step", "chair", "cup", "saucer", "ambience", "sip", "radio"]:
		var path := "res://audio/%s.mp3" % n
		if ResourceLoader.exists(path):
			var a := AudioStreamPlayer.new()
			a.stream = load(path)
			add_child(a)
			sounds[n] = a
	if sounds.has("ambience"):
		sounds["ambience"].stream.loop = true
		sounds["ambience"].volume_db = -14.0
		sounds["ambience"].play()
	if sounds.has("radio"):
		sounds["radio"].stream.loop = true
		sounds["radio"].volume_db = -24.0
		sounds["radio"].play()
	cafe.delivered.connect(_on_delivered)
	cafe.sipped.connect(_on_sipped)
	cafe.clink.connect(_play_sound)
	_build_ui()
	if intro_enabled:
		_intro()
	else:
		new_game()

func _aim() -> void:
	cam.rotation = Vector3(-0.52 + look.y, look.x, 0)

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	ui_layer = layer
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
	var menu_btn := _button(root, "القائمة", func(): get_tree().change_scene_to_file("res://scenes/menu.tscn"))
	menu_btn.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	menu_btn.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	menu_btn.offset_top = 14
	menu_btn.offset_right = -14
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
	side_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	side_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	side_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	side_box.offset_bottom = -190
	side_box.visible = false
	cheat_box = HBoxContainer.new()
	cheat_box.add_theme_constant_override("separation", 14)
	cheat_box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	cheat_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	cheat_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	cheat_box.offset_right = -20
	cheat_box.offset_bottom = -16
	root.add_child(cheat_box)
	_button(cheat_box, "خبّي حجرة", _toggle_hide).custom_minimum_size = Vector2(170, 70)
	_button(cheat_box, "اتّهم!", _toggle_accuse, "red").custom_minimum_size = Vector2(130, 70)
	_button(cheat_box, "☕ اطلب", _toggle_menu, "green").custom_minimum_size = Vector2(150, 70)
	var drink_btn := Button.new()
	drink_btn.text = "🥤 اشرب"
	UIStyle.skin(drink_btn, "green", 24)
	drink_btn.custom_minimum_size = Vector2(150, 70)
	drink_btn.button_down.connect(_drink_down)
	drink_btn.button_up.connect(_drink_up)
	cheat_box.add_child(drink_btn)
	menu_box = VBoxContainer.new()
	menu_box.add_theme_constant_override("separation", 10)
	menu_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	menu_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	menu_box.grow_vertical = Control.GROW_DIRECTION_BOTH
	menu_box.visible = false
	root.add_child(menu_box)
	for item in [["coffee", "☕ قهوة — تحميك من اتهام غلط"], ["tea", "🍵 شاي — يهدّي فتيلك"], ["juice", "🧃 عصير — يقولك كم غشاش"]]:
		var b := _button(menu_box, item[1], _order.bind(item[0]))
		b.custom_minimum_size = Vector2(520, 70)
	accuse_box = HBoxContainer.new()
	accuse_box.add_theme_constant_override("separation", 18)
	accuse_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	accuse_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	accuse_box.offset_top = 40
	accuse_box.visible = false
	root.add_child(accuse_box)
	for p in [3, 2, 1]:
		var b := _button(accuse_box, NAMES[p], accuse.bind(0, p))
		b.name = "seat%d" % p
	again = _button(root, "جولة جديدة", new_game, "gold")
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

func _button(parent: Control, text: String, action: Callable, kind := "wood") -> Button:
	var b := Button.new()
	b.text = text
	UIStyle.skin(b, kind)
	b.custom_minimum_size = Vector2(200, 80)
	b.pressed.connect(action)
	parent.add_child(b)
	return b

func new_game() -> void:
	game_id += 1
	# a finished match (someone is last, or we blew up) starts over
	if rules.out[0] or rules.active() < 2:
		rules.out = [false, false, false, false]
		fuse = [0, 0, 0, 0]
		for p in cafe.players:
			cafe.players[p].visible = true
	cheated = [false, false, false, false]
	ordered = false
	shield = false
	orders.clear()
	cafe.clear_cups()
	menu_box.visible = false
	for q in [1, 2, 3]:
		if randf() < 0.45:
			_ai_order(q, game_id)
	hide_mode = false
	judging = false
	round_ended = false
	busy = false
	cam.position = SEAT_POS
	_aim()
	rules.deal()
	for c in table_root.get_children():
		c.queue_free()
	cursors = {}
	selected = Vector2i(-1, -1)
	again.visible = false
	side_box.visible = false
	_voice(2, "haj_start", "smug")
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
		if deal_anim:
			var rest := n.position
			n.scale = Vector3.ZERO
			n.position = rest + Vector3(0, 0.14, -0.1)
			var tw := n.create_tween().set_parallel()
			tw.tween_callback(_tick).set_delay(0.12 * i)
			tw.tween_property(n, "scale", Vector3.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.12 * i)
			tw.tween_property(n, "position", rest, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN).set_delay(0.12 * i)
	deal_anim = false

func _status(msg: String) -> void:
	info.text = msg
	var lines: Array = []
	for p in 4:
		var dots := "●".repeat(fuse[p]) + "○".repeat(MAX_FUSE - fuse[p])
		var tiles := "طار" if rules.out[p] else str(rules.hands[p].size())
		lines.append("%s: %s  %s  [%d]" % [NAMES[p], tiles, dots, rules.scores[p]])
	counts.text = "\n".join(lines)
	for b in accuse_box.get_children():
		b.visible = not rules.out[int(String(b.name).right(1))]

func _next_turn() -> void:
	var id := game_id
	_show_hand()
	cheat_box.visible = not rules.over and not rules.out[0]
	if rules.over:
		_end_round()
		return
	var p := rules.turn
	if p == 0 and rules.can_play(0):
		_status("دورك: اضغط على حجرة مرفوعة")
		return
	_status("ما عندكش حجرة تنفع... تخطّيت" if p == 0 else "دور %s..." % NAMES[p])
	await get_tree().create_timer(1.3 if p == 0 else 0.9).timeout
	if id != game_id or not await _wait_judge(id):
		return
	if rules.over or rules.turn != p:
		_next_turn()
		return
	while cafe.is_sipping(p):
		await get_tree().create_timer(0.1).timeout
	if id != game_id:
		return
	if p != 0:
		await _ai_tricks(p, id)
		if id != game_id or not await _wait_judge(id):
			return
		if rules.over or rules.turn != p:
			_next_turn()
			return
	var move := rules.ai_choice()
	if move.is_empty():
		_status("%s دق" % NAMES[p])
		rules.pass_turn()
		cafe.players[p].react("groan", 1.4)
		for q in cafe.players:
			if q != p and q != 0 and randf() < 0.35:
				cafe.players[q].react("laugh", 1.5)
		await get_tree().create_timer(0.7).timeout
	else:
		await _place(move[0], move[1], p)
	if id != game_id or not await _wait_judge(id):
		return
	_next_turn()

## False if the round ended or restarted while an accusation was shown.
func _wait_judge(id: int) -> bool:
	while judging and id == game_id:
		await get_tree().create_timer(0.1).timeout
	return id == game_id

func _ai_tricks(p: int, id: int) -> void:
	# maybe call out a player who cheated
	for q in 4:
		if q != p and cheated[q] and not rules.out[q] and randf() < 0.16:
			await accuse(p, q)
			return
	if rules.sleeve[p] == null and rules.hands[p].size() > 2 and randf() < 0.18:
		var heavy: Vector2i = rules.hands[p][0]
		for t in rules.hands[p]:
			if t != rules.opener and t.x + t.y > heavy.x + heavy.y:
				heavy = t
		if rules.hide_tile(p, heavy):
			cheated[p] = true
			_play_sound("sneak")
			cafe.players[p].express("nervous", 2.5)
			cafe.players[p].look_at_world(cafe.players[(p + 1) % 4].global_position + Vector3(0, 1.3, 0), 1.2)
			await cafe.players[p].sneak()
			if id == game_id:
				_status("دور %s..." % NAMES[p])

func _end_round() -> void:
	if round_ended:
		return
	round_ended = true
	cheat_box.visible = false
	accuse_box.visible = false
	var msg := "تعادل، اللعبة تسكرت"
	if rules.winner >= 0:
		msg = "ربحت! 🎉" if rules.winner == 0 else "ربح %s" % NAMES[rules.winner]
	# the heaviest remaining hand burns one step of fuse
	var loser := -1
	var worst := 0
	for p in 4:
		if not rules.out[p] and p != rules.winner and rules.pips(p) > worst:
			worst = rules.pips(p)
			loser = p
	var gain := rules.award()
	Profile.event("play")
	if rules.winner == 0:
		Profile.event("win")
		Profile.add_coins(30 + gain / 4)
		Profile.add_xp(40)
	else:
		Profile.add_coins(5)
		Profile.add_xp(10)
	if gain > 0:
		msg += "  +%d" % gain
	var champ := rules.match_winner()
	if champ >= 0:
		msg = ("كسبت الجلسة! 🏆" if champ == 0 else "%s وصل %d وكسب الجلسة" % [NAMES[champ], rules.target])
		if champ == 0:
			Profile.add_coins(200)
			Profile.add_xp(150)
			msg += "  +200"
		rules.scores = [0, 0, 0, 0]
		rules.starter = -1
	_status(msg)
	if loser >= 0:
		var id := game_id
		judging = true
		await get_tree().create_timer(1.2).timeout
		if id != game_id:
			return
		await _strike(loser, "%s — أثقل يد: %s" % [msg, NAMES[loser]])
		judging = false
	again.visible = true

func accuse(by: int, who: int) -> void:
	if judging or rules.over or rules.out[by] or rules.out[who]:
		return
	var id := game_id
	judging = true
	accuse_box.visible = false
	side_box.visible = false
	_voice(by, "accuse", "angry")
	var accused = cafe.players[who]
	accused.express("nervous" if cheated[who] else "surprised", 3.0)
	accused.look_at_world(cafe.players[by].global_position + Vector3(0, 1.3, 0), 2.5)
	if cheated[who] and who != 0:
		accused.fidget(3.0)
	_status("%s يضرب الطاولة: %s غشاش!" % [NAMES[by], NAMES[who]])
	await cafe.players[by].slam(Vector3(0, Cafe.TABLE_Y, 0) + cafe.players[by].position * 0.3, _bang)
	await get_tree().create_timer(0.5).timeout
	if id != game_id:
		return
	var right: bool = cheated[who]
	if not right and by == 0 and shield:
		shield = false
		_voice(by, "wrong", "sad")
		_status("غلط! بس القهوة حمتك من العقوبة")
		await get_tree().create_timer(1.6).timeout
		if id != game_id:
			return
		judging = false
		_show_hand()
		if rules.over:
			_end_round()
		return
	var punished := who if right else by
	if right and by == 0:
		Profile.event("caught")
		Profile.add_coins(25)
	var msg := ("صح! %s كان يغش" if right else "غلط! %s بريء") % NAMES[who]
	if right:
		cheated[who] = false
	_voice(by, "caught" if right else "wrong", "smug" if right else "sad")
	cafe.players[punished].express("sad" if right else "angry", 3.0)
	await _strike(punished, msg)
	if id != game_id:
		return
	judging = false
	_show_hand()
	if rules.over:
		_end_round()

func _strike(p: int, msg: String) -> void:
	fuse[p] = mini(fuse[p] + 1, MAX_FUSE)
	_status("%s — فتيل %s يقرّب" % [msg, NAMES[p]])
	await get_tree().create_timer(1.2).timeout
	if fuse[p] < MAX_FUSE or rules.out[p]:
		return
	_explode(p)
	rules.out[p] = true
	# the round cannot go on without them: drop their tiles and move on
	if not rules.over:
		rules.over = rules.active() < 2 or p == 0
		if rules.over:
			rules.winner = -1 if rules.active() > 1 else rules.out.find(false)
		elif rules.turn == p:
			rules._advance()
	_status("بووم! %s طار من اللعبة" % NAMES[p])
	await get_tree().create_timer(1.8).timeout
	cafe.players[p].visible = false

## Coloured smoke bomb under the chair.
func _explode(p: int) -> void:
	_play_sound("boom")
	var at: Vector3 = cafe.players[p].position * 0.92 + Vector3(0, 0.85, 0)
	if p == 0:
		at = Vector3(0, 1.05, 0.55)
	for colour in [Color(0.95, 0.15, 0.45), Color(0.1, 0.75, 0.9), Color(1.0, 0.75, 0.1), Color(0.45, 0.9, 0.2)]:
		var puff := SphereMesh.new()
		puff.radius = 0.045
		puff.height = 0.09
		puff.radial_segments = 8
		puff.rings = 4
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(colour, 0.55)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		puff.material = mat
		var fx := CPUParticles3D.new()
		fx.mesh = puff
		fx.amount = 45
		fx.lifetime = 2.2
		fx.one_shot = true
		fx.explosiveness = 0.92
		fx.direction = Vector3.UP
		fx.spread = 75.0
		fx.initial_velocity_min = 0.25
		fx.initial_velocity_max = 0.9
		fx.damping_min = 0.5
		fx.damping_max = 0.9
		fx.gravity = Vector3(0, 0.12, 0)
		fx.scale_amount_min = 0.7
		fx.scale_amount_max = 2.2
		fx.position = at
		add_child(fx)
		fx.emitting = true
		get_tree().create_timer(3.0).timeout.connect(fx.queue_free)

func _toggle_hide() -> void:
	if judging or rules.over or rules.sleeve[0] != null:
		_status("ما عادش تقدر تخبي في هذي الجولة")
		return
	hide_mode = not hide_mode
	side_box.visible = false
	_status("اضغط على الحجرة اللي تبي تخبيها" if hide_mode else "لغينا")

func _human_play(t: Vector2i, side: int) -> void:
	if busy or judging or rules.turn != 0 or rules.over or not rules.sides_for(t).has(side):
		return
	selected = Vector2i(-1, -1)
	side_box.visible = false
	busy = true
	var id := game_id
	# lean over the table, put the tile down, sit back
	await _move_camera(TOP_POS, Vector3(-1.25, 0, 0), 0.45)
	if id != game_id:
		return
	if rules.turn == 0 and not rules.over and rules.sides_for(t).has(side):
		await _place(t, side, 0)
		_show_hand()
		await get_tree().create_timer(0.5).timeout
	await _move_camera(SEAT_POS, Vector3(-0.52 + look.y, look.x, 0), 0.4)
	busy = false
	if id == game_id and await _wait_judge(id):
		_next_turn()

func _move_camera(pos: Vector3, rot: Vector3, time: float) -> void:
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	tw.tween_property(cam, "position", pos, time)
	tw.tween_property(cam, "rotation", rot, time)
	await tw.finished

## Next spot for a tile of `length` on one arm of the chain. When the tile would
## run off the table the arm turns a corner, like a real game: the right arm
## bends toward the player, the left arm away, and each comes back inward.
func _step(c: Dictionary, length: float, across: float) -> Array:
	var p: Vector3 = c["pos"]
	var h: Vector3 = c["heading"]
	var far := p + h * (length + GAP)
	var out := (absf(far.x) > ROW_LIMIT) if absf(h.x) > 0.5 else (far.z > Z_NEAR or far.z < Z_FAR)
	if int(c["turns"]) < 2 and out:
		var n: Vector3
		if absf(h.x) > 0.5:
			n = Vector3(0, 0, float(c["sz"]))
		else:
			n = Vector3(-signf(p.x) if absf(p.x) > 0.01 else -1.0, 0, 0)
		# the turning tile lies along its new heading, its long side against the last tile's end
		p = p + h * (across / 2.0 + GAP) - n * (float(c["across"]) / 2.0)
		h = n
		c["turns"] = int(c["turns"]) + 1
		c["heading"] = h
	c["pos"] = p + h * (length + GAP)
	c["across"] = across
	return [p + h * length / 2.0, h]

## Others at the table react to a play: a big double or a heavy tile gets a groan or a laugh, a clean play a nod.
func _table_reactions(player: int, double: bool, t: Vector2i) -> void:
	for pi in cafe.players:
		if pi == player or pi == 0:
			continue
		var r := randf()
		var big := double or t.x + t.y >= 9
		if big and r < 0.35:
			cafe.players[pi].react("groan", randf_range(1.2, 1.8))
		elif big and r < 0.55:
			cafe.players[pi].react("laugh", randf_range(1.4, 2.0))
		elif r < 0.12:
			cafe.players[pi].react("nod", randf_range(0.8, 1.2))
	# the one who played a double enjoys it
	if double and randf() < 0.5:
		cafe.players[player].react("laugh", 1.5)

func _place(t: Vector2i, side: int, player: int) -> void:
	var first := rules.chain.is_empty()
	var ends := rules.play(t, side)
	var double := t.x == t.y
	var length: float = Tile.W if double else Tile.L
	var centre := Vector3(0, 0, -0.05)
	var heading := Vector3(side, 0, 0)
	if first:
		cursors[-1] = {"pos": Vector3(-length / 2 - GAP, 0, centre.z), "heading": Vector3(-1, 0, 0), "sz": -1.0, "turns": 0, "across": Tile.L if double else Tile.W}
		cursors[1] = {"pos": Vector3(length / 2 + GAP, 0, centre.z), "heading": Vector3(1, 0, 0), "sz": 1.0, "turns": 0, "across": Tile.L if double else Tile.W}
		heading = Vector3(1, 0, 0)
	else:
		var st := _step(cursors[side], length, Tile.L if double else Tile.W)
		centre = st[0]
		heading = st[1]
	var n := Tile.new()
	# value a sits on the tile's -X end: that end is the one touching the chain
	n.setup(ends[0], ends[1])
	table_root.add_child(n)
	var target := Vector3(centre.x, Cafe.TABLE_Y + Tile.H / 2, centre.z)
	var yaw := atan2(-heading.z, heading.x) + (PI / 2 if double else 0.0)
	var person: Node3D = cafe.players[player]
	var spot := table_root.to_global(target)
	n.position = table_root.to_local(person.hand_position())
	n.rotation.y = yaw + randf_range(-0.7, 0.7)
	for pi in cafe.players:
		if pi != player and randf() < 0.75:
			cafe.players[pi].look_at_world(spot, randf_range(0.8, 1.6))
	_table_reactions(player, double, t)
	await person.place_tile(n, spot, _bang, yaw)

func _tick() -> void:
	clack.pitch_scale = randf_range(1.25, 1.6)
	clack.play()

func _bang() -> void:
	if sounds.has("slam"):
		_play_sound("slam")
		return
	clack.pitch_scale = randf_range(0.9, 1.1)
	clack.play()

func _play_sound(n: String) -> void:
	if sounds.has(n):
		sounds[n].play()

## A voice line: play it and move that player's mouth for as long as it lasts.
func _voice(seat: int, n: String, mood := "") -> void:
	_play_sound(n)
	if not cafe.players.has(seat):
		return
	var secs := 1.6
	if sounds.has(n) and sounds[n].stream:
		secs = sounds[n].stream.get_length()
	cafe.players[seat].talk(secs)
	if mood != "":
		cafe.players[seat].express(mood, secs + 1.0)

func _unhandled_input(event: InputEvent) -> void:
	if intro_active:
		if event is InputEventMouseButton and event.pressed:
			_skip_intro()
		return
	if busy or cafe.is_sipping(0):
		return
	# touch is delivered as emulated mouse events too
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			press_pos = event.position
			dragging = false
			if _cup_hit(event.position):
				cup_press = true
				_drink_down()
		elif cup_press:
			cup_press = false
			_drink_up()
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
	if rules.over or judging or (rules.turn != 0 and not hide_mode):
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
	if hide_mode:
		if rules.hide_tile(0, best):
			hide_mode = false
			cheated[0] = true
			selected = Vector2i(-1, -1)
			_play_sound("sneak")
			cafe.players[0].sneak()
			_show_hand()
			_status("خبيتها في كمّك... ما تنكشفش")
			# hiding the only playable tile leaves nothing to do on our turn
			if rules.turn == 0 and not rules.can_play(0):
				_next_turn()
		else:
			_status("هذي ما تتخباش")
		return
	var sides := rules.sides_for(best)
	side_box.visible = false
	if best == selected:
		selected = Vector2i(-1, -1)      # tapping it again puts it back
		_show_hand()
		return
	selected = best
	if sides.is_empty():
		_status("هذي ما تنفعش، اختار حجرة مرفوعة")
		selected = Vector2i(-1, -1)
		return
	_show_confirm(sides)
	_show_hand()

## Asks before the tile goes down: one button when only one end fits, two otherwise.
func _show_confirm(sides: Array) -> void:
	for c in side_box.get_children():
		c.queue_free()
	if sides.size() == 2:
		_button(side_box, "◄ يسار", func(): _human_play(selected, -1), "gold")
		_button(side_box, "يمين ►", func(): _human_play(selected, 1), "gold")
	else:
		var side: int = sides[0]
		_button(side_box, "تأكيد ✓", func(): _human_play(selected, side), "gold")
	_button(side_box, "إلغاء", func():
		selected = Vector2i(-1, -1)
		side_box.visible = false
		_show_hand())
	side_box.visible = true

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

# ---------------------------------------------------------------- intro

func _build_intro_ui() -> void:
	intro_layer = CanvasLayer.new()
	intro_layer.layer = 5
	add_child(intro_layer)
	intro_root = Control.new()
	intro_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	intro_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var theme := Theme.new()
	theme.default_font = FONT
	intro_root.theme = theme
	intro_layer.add_child(intro_root)
	# cinema bars
	for top in [true, false]:
		var bar := ColorRect.new()
		bar.color = Color.BLACK
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.custom_minimum_size = Vector2(0, 66)
		intro_root.add_child(bar)
		bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE if top else Control.PRESET_BOTTOM_WIDE)
		bar.grow_vertical = Control.GROW_DIRECTION_END if top else Control.GROW_DIRECTION_BEGIN
	var box := VBoxContainer.new()
	box.name = "title"
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.modulate.a = 0.0
	intro_root.add_child(box)
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	for line in [["خانة وغش", 96, Color(1.0, 0.86, 0.55)], ["DIRTY DOMINO", 34, Color(0.92, 0.9, 0.85)]]:
		var l := Label.new()
		l.text = line[0]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", line[1])
		l.add_theme_color_override("font_color", line[2])
		l.add_theme_color_override("font_outline_color", Color.BLACK)
		l.add_theme_constant_override("outline_size", 12)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(l)
	var skip := Button.new()
	skip.text = "تخطّي ⏭"
	UIStyle.skin(skip, "wood", 22)
	skip.custom_minimum_size = Vector2(150, 54)
	skip.pressed.connect(_skip_intro)
	intro_root.add_child(skip)
	skip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 20)
	skip.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	skip.grow_vertical = Control.GROW_DIRECTION_BEGIN
	skip.offset_bottom = -80

## False when the intro was skipped meanwhile.
func _beat(time: float) -> bool:
	await get_tree().create_timer(time).timeout
	return intro_active

func _intro() -> void:
	intro_active = true
	busy = true
	ui_layer.visible = false
	cafe.prepare_entries()
	cafe.players[0].visible = false   # our own body would show in the wide shot
	cafe.door_closed_now()
	_build_intro_ui()
	var shot_a := Transform3D(Basis.IDENTITY, Vector3(1.6, 1.8, 2.5)).looking_at(Vector3(-0.8, 1.0, -0.9))
	var shot_b := Transform3D(Basis.IDENTITY, Vector3(1.0, 1.65, 2.0)).looking_at(Vector3(-0.7, 0.95, -0.8))
	cam.global_transform = shot_a
	cam_tween = create_tween()
	cam_tween.tween_method(func(k: float): cam.global_transform = shot_a.interpolate_with(shot_b, k), 0.0, 1.0, 14.0)
	# title card
	var title := intro_root.get_node("title")
	var tt := create_tween()
	tt.tween_interval(0.3)
	tt.tween_property(title, "modulate:a", 1.0, 0.9)
	tt.tween_interval(1.8)
	tt.tween_property(title, "modulate:a", 0.0, 0.9)
	if not await _beat(1.9):
		return
	cafe.open_door()
	_play_sound("door")
	if not await _beat(1.1):
		return
	_enter(1)
	if not await _beat(1.6):
		return
	_enter(2)
	if not await _beat(1.5):
		return
	_enter(3)
	if not await _beat(2.6):
		return
	cafe.close_door()
	_play_sound("door")
	while not (cafe.players[1].seated and cafe.players[2].seated and cafe.players[3].seated):
		if not await _beat(0.1):
			return
	if not await _beat(0.5):
		return
	# settle into our own seat
	cam_tween.kill()
	var from := cam.global_transform
	var to := Transform3D(Basis.from_euler(Vector3(-0.52, 0, 0)), SEAT_POS)
	cam_tween = create_tween()
	cam_tween.tween_method(func(k: float): cam.global_transform = from.interpolate_with(to, k), 0.0, 1.0, 2.2) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await cam_tween.finished
	if not intro_active:
		return
	_finish_intro()

func _enter(seat: int) -> void:
	var p = cafe.players[seat]
	if not p.footstep.is_connected(_on_step):
		p.footstep.connect(_on_step)
		p.sat.connect(_on_sat)
	p.enter()

func _on_step() -> void:
	if sounds.has("step"):
		sounds["step"].pitch_scale = randf_range(0.9, 1.1)
		sounds["step"].volume_db = -9.0
		sounds["step"].play()

func _on_sat() -> void:
	_play_sound("chair")

func _skip_intro() -> void:
	if not intro_active:
		return
	if cam_tween:
		cam_tween.kill()
	for p in [1, 2, 3]:
		cafe.players[p].sit_now()
	cafe.door_closed_now()
	cam.global_transform = Transform3D(Basis.from_euler(Vector3(-0.52, 0, 0)), SEAT_POS)
	_finish_intro()

func _finish_intro() -> void:
	if intro_done:
		return
	intro_done = true
	intro_active = false
	cafe.players[0].visible = true
	ui_layer.visible = true
	var layer := intro_layer
	var tw := create_tween()
	tw.tween_property(intro_root, "modulate:a", 0.0, 0.5)
	tw.tween_callback(layer.queue_free)
	deal_anim = true
	new_game()

# ---------------------------------------------------------------- drinks

var cup_press := false
var drink_hold := 0
var drink_pending := false

## Is the tap on our own cup (while it still has something in it)?
func _cup_hit(pos: Vector2) -> bool:
	if not cafe.cups.has(0) or cafe.sips_left(0) <= 0 or not is_instance_valid(cafe.cups[0]):
		return false
	var wp: Vector3 = cafe.cups[0].global_position + Vector3(0, 0.04, 0)
	return not cam.is_position_behind(wp) and cam.unproject_position(wp).distance_to(pos) < 70.0

func _drink_down() -> void:
	drink_hold += 1
	drink_pending = true
	var mine := drink_hold
	await get_tree().create_timer(0.6).timeout
	if drink_pending and mine == drink_hold:
		drink_pending = false
		_drink(true)

func _drink_up() -> void:
	if drink_pending:
		drink_pending = false
		_drink(false)

func _drink(all: bool) -> void:
	if judging or rules.over or intro_active:
		return
	if cafe.sips_left(0) <= 0:
		_status("ما عندكش مشروب — اطلب من ☕" if not cafe.cups.has(0) else "الكوب فاضي")
		return
	if cafe.is_sipping(0):
		return
	_play_sound("sip")
	await cafe.sip(0, all)

func _on_sipped(seat: int, level: float) -> void:
	if seat == 0:
		_status("الكوب فاضي" if level <= 0.01 else "باقي %d من 3" % int(round(level * 3.0)))

func _ai_drink(seat: int, id: int) -> void:
	while id == game_id and cafe.sips_left(seat) > 0 and not rules.out[seat]:
		await get_tree().create_timer(randf_range(7.0, 13.0)).timeout
		if id != game_id or intro_active:
			return
		if rules.turn != seat and not judging and not rules.over and not cafe.is_sipping(seat):
			await cafe.sip(seat, randf() < 0.15)

func _toggle_accuse() -> void:
	if cafe.is_sipping(0):
		return
	menu_box.visible = false
	accuse_box.visible = not accuse_box.visible

func _toggle_menu() -> void:
	accuse_box.visible = false
	menu_box.visible = not menu_box.visible

func _order(kind: String) -> void:
	menu_box.visible = false
	if ordered or judging or rules.over or rules.out[0]:
		_status("طلبت مرة في هذي الجولة" if ordered else "مش وقته")
		return
	ordered = true
	orders.append({"seat": 0, "kind": kind, "gid": game_id})
	_status("طلبت %s... الصاحب جايك" % {"coffee": "قهوة", "tea": "شاي", "juice": "عصير"}[kind])
	_pump_orders()

func _ai_order(p: int, id: int) -> void:
	await get_tree().create_timer(randf_range(6.0, 25.0)).timeout
	if id != game_id or rules.out[p] or intro_active:
		return
	orders.append({"seat": p, "kind": ["tea", "coffee", "juice"].pick_random(), "gid": id})
	_pump_orders()

func _pump_orders() -> void:
	if serving or orders.is_empty():
		return
	serving = true
	current_order = orders.pop_front()
	if not rules.out[current_order.seat]:
		await cafe.serve(current_order.seat, current_order.kind)
	serving = false
	_pump_orders()

func _on_delivered(seat: int, kind: String) -> void:
	_play_sound("cup")
	if seat == 0:
		_hint_cup()
	if seat != 0:
		_ai_drink(seat, game_id)
	if seat != 0 or current_order.get("gid", -1) != game_id:
		return
	match kind:
		"coffee":
			shield = true
			_status("القهوة وصلت — لو اتّهمت غلط ما تتعاقبش")
		"tea":
			if fuse[0] > 0:
				fuse[0] -= 1
				_status("الشاي هدّى فتيلك")
			else:
				_status("شاي زين، وفتيلك بعيد أصلاً")
		"juice":
			var n := 0
			for q in 4:
				if cheated[q] and not rules.out[q] and q != 0:
					n += 1
			_status("العصير فتّح عينك: فيه %d غشاش على الطاولة" % n if n > 0 else "العصير بارد: ما فيه غشاش حاليًا")

func _hint_cup() -> void:
	await get_tree().create_timer(3.0).timeout
	if cafe.sips_left(0) == 3 and not judging and not rules.over:
		_status("اضغط على الكوب لتشرب — مطوّلًا لتشربه كله")
