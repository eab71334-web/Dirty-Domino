extends Node
## Home screen: the living cafe behind, the gold PLAY button, shop, daily gift,
## quests, profile and settings. Everything is built in code.

const Cafe := preload("res://scripts/cafe.gd")
const FONT := preload("res://fonts/DejaVuSans-Bold.ttf")

const GOLD := Color(1.0, 0.8, 0.38)
const GOLD_D := Color(0.72, 0.5, 0.16)
const WOOD := Color(0.13, 0.08, 0.055)
const WOOD_L := Color(0.2, 0.125, 0.08)
const CREAM := Color(0.96, 0.92, 0.82)
const RED := Color(0.78, 0.16, 0.14)
const GREEN := Color(0.2, 0.62, 0.36)

var cafe: Node3D
var cam: Camera3D
var ui: Control
var coin_label: Label
var name_label: Label
var title_label: Label
var level_label: Label
var xp_bar: ProgressBar
var dot_daily: Control
var dot_quest: Control
var play_btn: Button
var modal: Control = null
var t := 0.0
var shown_coins := -1.0

func _ready() -> void:
	RenderingServer.set_default_clear_color(Color(0.04, 0.03, 0.03))
	cafe = Cafe.new()
	add_child(cafe)
	cam = Camera3D.new()
	cam.fov = 52
	add_child(cam)
	cam.current = true
	_build()
	Profile.changed.connect(_refresh)
	_refresh()
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(0.001, float(Profile.d["volume"]))))
	var amb := "res://audio/ambience.mp3"
	if ResourceLoader.exists(amb):
		var a := AudioStreamPlayer.new()
		a.stream = load(amb)
		a.stream.loop = true
		a.volume_db = -12.0
		add_child(a)
		a.play()

func _process(delta: float) -> void:
	t += delta
	# slow drift around the table, always looking at it
	var ang := sin(t * 0.12) * 0.5 + 0.25
	var r := 2.9 + sin(t * 0.07) * 0.2
	cam.global_position = Vector3(sin(ang) * r, 1.75 + sin(t * 0.09) * 0.1, cos(ang) * r)
	cam.look_at(Vector3(0.55, 0.95, 0.0), Vector3.UP)
	if play_btn:
		var s := 1.0 + 0.025 * sin(t * 3.0)
		play_btn.scale = Vector2(s, s)
	if coin_label and shown_coins != float(Profile.coins()):
		shown_coins = lerpf(shown_coins, float(Profile.coins()), 1.0 - exp(-delta * 8.0)) if shown_coins >= 0.0 else float(Profile.coins())
		if absf(shown_coins - Profile.coins()) < 1.0:
			shown_coins = float(Profile.coins())
		coin_label.text = str(int(round(shown_coins)))

# ------------------------------------------------------------------ helpers

func _sb(bg: Color, radius := 18, border := Color(0, 0, 0, 0), bw := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	s.border_color = border
	s.set_border_width_all(bw)
	s.content_margin_left = 18
	s.content_margin_right = 18
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	s.shadow_color = Color(0, 0, 0, 0.45)
	s.shadow_size = 8
	s.shadow_offset = Vector2(0, 4)
	return s

func _label(parent: Node, text: String, size: int, color := CREAM) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	l.add_theme_constant_override("outline_size", 4)
	parent.add_child(l)
	return l

func _btn(parent: Node, text: String, size: int, bg: Color, fg: Color, cb: Callable, min_size := Vector2.ZERO) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", size)
	for st in ["normal", "hover", "pressed", "disabled"]:
		var c := bg
		if st == "hover":
			c = bg.lightened(0.12)
		elif st == "pressed":
			c = bg.darkened(0.15)
		elif st == "disabled":
			c = bg.darkened(0.45)
		b.add_theme_stylebox_override(st, _sb(c, 16, GOLD_D if bg != Color.TRANSPARENT else Color(0, 0, 0, 0), 2 if bg.v > 0.4 else 1))
	for col in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color"]:
		b.add_theme_color_override(col, fg if col != "font_disabled_color" else fg.darkened(0.5))
	b.custom_minimum_size = min_size
	b.resized.connect(func(): b.pivot_offset = b.size / 2.0)
	b.button_down.connect(func(): create_tween().tween_property(b, "scale", Vector2(0.94, 0.94), 0.06))
	b.button_up.connect(func(): create_tween().tween_property(b, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))
	b.pressed.connect(cb)
	parent.add_child(b)
	return b

## A small gold coin drawn with a circle, so no emoji font is needed.
class Coin extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(30, 30)
	func _draw() -> void:
		var c := size / 2.0
		draw_circle(c, 14.0, Color(0.55, 0.36, 0.08))
		draw_circle(c, 12.0, Color(1.0, 0.8, 0.3))
		draw_arc(c, 8.0, 0.0, TAU, 24, Color(0.78, 0.55, 0.14), 2.0)
		draw_rect(Rect2(c.x - 1.5, c.y - 5.0, 3.0, 10.0), Color(0.78, 0.55, 0.14))

## A domino drawn flat, for the shop.
class TilePic extends Control:
	var body := Color.WHITE
	var pip := Color.BLACK
	var a := 6
	var b := 5
	const PIPS := {
		0: [], 1: [[0, 0]], 2: [[-1, -1], [1, 1]], 3: [[-1, -1], [0, 0], [1, 1]],
		4: [[-1, -1], [-1, 1], [1, -1], [1, 1]], 5: [[-1, -1], [-1, 1], [0, 0], [1, -1], [1, 1]],
		6: [[-1, -1], [0, -1], [1, -1], [-1, 1], [0, 1], [1, 1]],
	}
	func _init() -> void:
		custom_minimum_size = Vector2(190, 100)
	func _draw() -> void:
		var r := Rect2(Vector2(12, 8), size - Vector2(24, 16))
		var sb := StyleBoxFlat.new()
		sb.bg_color = body
		sb.set_corner_radius_all(14)
		sb.shadow_color = Color(0, 0, 0, 0.5)
		sb.shadow_size = 6
		sb.shadow_offset = Vector2(0, 3)
		draw_style_box(sb, r)
		var mid := r.position.x + r.size.x / 2.0
		draw_line(Vector2(mid, r.position.y + 10), Vector2(mid, r.end.y - 10), pip, 3.0)
		draw_circle(Vector2(mid, r.position.y + r.size.y / 2.0), 4.5, Color(0.8, 0.6, 0.25))
		var step := r.size.y * 0.26
		for half in [[a, mid - r.size.x / 4.0], [b, mid + r.size.x / 4.0]]:
			for p in PIPS[half[0]]:
				draw_circle(Vector2(half[1] + p[0] * step, r.position.y + r.size.y / 2.0 + p[1] * step), 7.0, pip)

func _dot(parent: Control) -> Control:
	var p := Panel.new()
	p.custom_minimum_size = Vector2(18, 18)
	p.size = Vector2(18, 18)
	p.add_theme_stylebox_override("panel", _sb(RED, 9, Color.WHITE, 2))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	p.position = Vector2(parent.size.x - 22, -4)
	p.visible = false
	parent.add_child(p)
	parent.resized.connect(func(): p.position = Vector2(parent.size.x - 22, -4))
	return p

func _toast(text: String, good := true) -> void:
	var l := _label(ui, text, 26, Color.WHITE)
	l.add_theme_stylebox_override("normal", _sb(GREEN if good else RED, 20))
	l.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	l.grow_horizontal = Control.GROW_DIRECTION_BOTH
	l.grow_vertical = Control.GROW_DIRECTION_BEGIN
	l.offset_top = -130
	l.z_index = 50
	var tw := create_tween()
	tw.tween_property(l, "offset_top", -170.0, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(1.4)
	tw.tween_property(l, "modulate:a", 0.0, 0.4)
	tw.tween_callback(l.queue_free)

# ------------------------------------------------------------------ home screen

func _build() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	ui = Control.new()
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	var theme := Theme.new()
	theme.default_font = FONT
	theme.default_font_size = 24
	ui.theme = theme
	layer.add_child(ui)
	# shade the side the menu sits on, and the top and bottom edges
	var g := GradientTexture2D.new()
	var grad := Gradient.new()
	grad.set_color(0, Color(0.02, 0.012, 0.01, 0.92))
	grad.set_color(1, Color(0.02, 0.012, 0.01, 0.0))
	g.gradient = grad
	g.fill_from = Vector2(1, 0.5)
	g.fill_to = Vector2(0.35, 0.5)
	g.fill = GradientTexture2D.FILL_LINEAR
	var side := TextureRect.new()
	side.texture = g
	side.set_anchors_preset(Control.PRESET_FULL_RECT)
	side.stretch_mode = TextureRect.STRETCH_SCALE
	side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(side)
	var g2 := GradientTexture2D.new()
	var grad2 := Gradient.new()
	grad2.set_color(0, Color(0, 0, 0, 0.7))
	grad2.set_color(1, Color(0, 0, 0, 0.0))
	g2.gradient = grad2
	g2.fill_from = Vector2(0.5, 0)
	g2.fill_to = Vector2(0.5, 0.2)
	var top := TextureRect.new()
	top.texture = g2
	top.set_anchors_preset(Control.PRESET_FULL_RECT)
	top.stretch_mode = TextureRect.STRETCH_SCALE
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(top)
	_top_bar()
	_menu_column()
	_bottom_bar()

func _top_bar() -> void:
	# player card (right, because the game reads right to left)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _sb(Color(0.08, 0.05, 0.035, 0.85), 22, GOLD_D, 2))
	card.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	card.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	card.offset_top = 18
	card.offset_right = -22
	ui.add_child(card)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	card.add_child(h)
	var av := Panel.new()
	av.custom_minimum_size = Vector2(74, 74)
	av.add_theme_stylebox_override("panel", _sb(WOOD_L, 37, GOLD, 3))
	h.add_child(av)
	level_label = _label(av, "1", 34, GOLD)
	level_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	level_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	h.add_child(v)
	name_label = _label(v, "", 28, CREAM)
	title_label = _label(v, "", 20, GOLD)
	xp_bar = ProgressBar.new()
	xp_bar.show_percentage = false
	xp_bar.max_value = 1.0
	xp_bar.custom_minimum_size = Vector2(230, 12)
	xp_bar.add_theme_stylebox_override("background", _sb(Color(0, 0, 0, 0.6), 6))
	xp_bar.add_theme_stylebox_override("fill", _sb(GOLD, 6))
	v.add_child(xp_bar)
	# coins (left)
	var chip := PanelContainer.new()
	chip.add_theme_stylebox_override("panel", _sb(Color(0.08, 0.05, 0.035, 0.85), 24, GOLD_D, 2))
	chip.set_anchors_preset(Control.PRESET_TOP_LEFT)
	chip.offset_left = 22
	chip.offset_top = 22
	ui.add_child(chip)
	var ch := HBoxContainer.new()
	ch.add_theme_constant_override("separation", 10)
	chip.add_child(ch)
	ch.add_child(Coin.new())
	coin_label = _label(ch, "0", 30, GOLD)
	coin_label.custom_minimum_size = Vector2(90, 0)
	_btn(ch, "+", 28, GREEN, Color.WHITE, _open_shop, Vector2(44, 44))

func _menu_column() -> void:
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	col.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	col.grow_vertical = Control.GROW_DIRECTION_BOTH
	col.offset_right = -60
	col.offset_top = 40
	col.add_theme_constant_override("separation", 14)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	ui.add_child(col)
	var logo := _label(col, "خانة وغش", 104, GOLD)
	logo.add_theme_constant_override("outline_size", 10)
	logo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var sub := _label(col, "D I R T Y   D O M I N O", 30, CREAM)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 16)
	col.add_child(gap)
	play_btn = _btn(col, "العب", 60, GOLD, Color(0.14, 0.07, 0.02), _open_play, Vector2(460, 104))
	play_btn.pivot_offset = Vector2(230, 52)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	col.add_child(row)
	var online := _btn(row, "أونلاين   قريباً", 26, Color(0.2, 0.2, 0.24), Color(0.8, 0.8, 0.85), func(): _toast("اللعب أونلاين يحتاج سيرفر، لسه مش جاهز", false), Vector2(223, 66))
	online.modulate = Color(1, 1, 1, 0.85)
	_btn(row, "تحدّي يومي", 26, WOOD_L, CREAM, _open_quests, Vector2(223, 66))

func _bottom_bar() -> void:
	var bar := HBoxContainer.new()
	bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bar.offset_left = 22
	bar.offset_right = -22
	bar.offset_bottom = -18
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_theme_constant_override("separation", 12)
	ui.add_child(bar)
	var items := [
		["المتجر", _open_shop, "shop"], ["هدية يومية", _open_daily, "daily"],
		["المهام", _open_quests, "quest"], ["ملفي", _open_profile, "profile"], ["الإعدادات", _open_settings, "set"],
	]
	for it in items:
		var b := _btn(bar, it[0], 24, Color(0.08, 0.05, 0.035, 0.88), CREAM, it[1], Vector2(190, 62))
		if it[2] == "daily":
			dot_daily = _dot(b)
		elif it[2] == "quest":
			dot_quest = _dot(b)
	var credit := _label(ui, "Table model: Jorgemorillo, CC BY 4.0 (modified)", 12, Color(1, 1, 1, 0.35))
	credit.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	credit.grow_vertical = Control.GROW_DIRECTION_BEGIN
	credit.offset_left = 8
	credit.offset_bottom = -2

func _refresh() -> void:
	if name_label == null:
		return
	name_label.text = String(Profile.d["name"])
	title_label.text = Profile.title_text()
	level_label.text = str(Profile.level())
	xp_bar.value = Profile.level_progress()
	dot_daily.visible = Profile.can_claim()
	dot_quest.visible = Profile.any_quest_ready()

# ------------------------------------------------------------------ modal frame

func _close_modal() -> void:
	if modal:
		var m := modal
		modal = null
		var tw := create_tween()
		tw.tween_property(m, "modulate:a", 0.0, 0.12)
		tw.tween_callback(m.queue_free)

## Opens a framed panel; returns the box to fill.
func _open_modal(title: String, width := 900) -> VBoxContainer:
	_close_modal()
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.66)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.z_index = 10
	ui.add_child(dim)
	modal = dim
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _sb(Color(0.1, 0.065, 0.045, 0.98), 28, GOLD_D, 3))
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.custom_minimum_size = Vector2(width, 0)
	dim.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	panel.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	var tl := _label(head, title, 40, GOLD)
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn(head, "X", 26, RED, Color.WHITE, _close_modal, Vector2(56, 56))
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 12)
	v.add_child(body)
	panel.pivot_offset = Vector2(width / 2.0, 200)
	panel.scale = Vector2(0.92, 0.92)
	dim.modulate.a = 0.0
	var tw := create_tween().set_parallel()
	tw.tween_property(dim, "modulate:a", 1.0, 0.15)
	tw.tween_property(panel, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return body

# ------------------------------------------------------------------ play

var pick_players := 4
var pick_target := 100

func _open_play() -> void:
	var b := _open_modal("ابدأ لعبة", 820)
	_label(b, "عدد اللاعبين", 28, CREAM)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	b.add_child(row)
	for n in [2, 3, 4, 5, 6]:
		var ok: bool = n == 4
		var chip := _btn(row, str(n) if ok else "%d  قريباً" % n, 30, GOLD if (ok and pick_players == n) else WOOD_L, Color(0.14, 0.07, 0.02) if (ok and pick_players == n) else CREAM, func(): _pick_players(n), Vector2(140, 76))
		if not ok:
			chip.modulate = Color(1, 1, 1, 0.5)
	_label(b, "اللعب لين", 28, CREAM)
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 12)
	b.add_child(row2)
	for n in [50, 100, 150]:
		_btn(row2, str(n), 30, GOLD if pick_target == n else WOOD_L, Color(0.14, 0.07, 0.02) if pick_target == n else CREAM, func(): _pick_target(n), Vector2(140, 76))
	var note := _label(b, "كل واحد لنفسه • الفائز بالجولة ياخذ نقاط أحجار الباقين", 20, Color(1, 1, 1, 0.6))
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(740, 0)
	_btn(b, "يلا نلعبو", 44, GOLD, Color(0.14, 0.07, 0.02), _start_game, Vector2(0, 92))

func _pick_players(n: int) -> void:
	if n != 4:
		_toast("%d لاعبين قريباً، توا 4 لاعبين" % n, false)
		return
	pick_players = n

func _pick_target(n: int) -> void:
	pick_target = n
	_open_play()

func _start_game() -> void:
	Profile.session["players"] = pick_players
	Profile.session["target"] = pick_target
	Profile.session["intro"] = not bool(Profile.d["seen_intro"])
	Profile.d["seen_intro"] = true
	Profile.save()
	get_tree().change_scene_to_file("res://scenes/main.tscn")

# ------------------------------------------------------------------ shop

var shop_tab := "tile"

func _open_shop() -> void:
	var b := _open_modal("المتجر", 980)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 10)
	b.add_child(tabs)
	for tb in [["tile", "أحجار"], ["title", "ألقاب"]]:
		var on: bool = shop_tab == tb[0]
		_btn(tabs, tb[1], 28, GOLD if on else WOOD_L, Color(0.14, 0.07, 0.02) if on else CREAM, func(): _shop_tab(tb[0]), Vector2(180, 60))
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(920, 400)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	b.add_child(sc)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	sc.add_child(grid)
	for id in Profile.ITEMS:
		var it: Array = Profile.ITEMS[id]
		if it[0] != shop_tab:
			continue
		_shop_card(grid, id, it)

func _shop_tab(k: String) -> void:
	shop_tab = k
	_open_shop()

func _shop_card(parent: Node, id: String, it: Array) -> void:
	var card := PanelContainer.new()
	var worn: bool = Profile.equipped(it[0]) == id
	card.add_theme_stylebox_override("panel", _sb(Color(0.16, 0.1, 0.07), 20, GOLD if worn else GOLD_D, 3 if worn else 1))
	card.custom_minimum_size = Vector2(290, 0)
	parent.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	card.add_child(v)
	if it[0] == "tile":
		var pic := TilePic.new()
		pic.body = it[3]["body"]
		pic.pip = it[3]["pip"]
		v.add_child(pic)
	else:
		var tl := _label(v, it[1], 34, GOLD)
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tl.custom_minimum_size = Vector2(0, 100)
		tl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var nm := _label(v, it[1] if it[0] == "tile" else "لقب", 24, CREAM)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if Profile.owns(id):
		if worn:
			_btn(v, "مُستعمل", 24, GREEN, Color.WHITE, func(): pass, Vector2(0, 56)).disabled = true
		else:
			_btn(v, "استعمل", 24, WOOD_L, CREAM, func(): _equip(id), Vector2(0, 56))
	else:
		var price: int = it[2]
		var bb := _btn(v, "", 24, GOLD, Color(0.14, 0.07, 0.02), func(): _buy(id), Vector2(0, 56))
		var h := HBoxContainer.new()
		h.alignment = BoxContainer.ALIGNMENT_CENTER
		h.set_anchors_preset(Control.PRESET_FULL_RECT)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bb.add_child(h)
		var c := Coin.new()
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(c)
		var pl := _label(h, " %d" % price, 26, Color(0.14, 0.07, 0.02))
		pl.add_theme_constant_override("outline_size", 0)
		if Profile.coins() < price:
			bb.modulate = Color(1, 1, 1, 0.55)

func _buy(id: String) -> void:
	if Profile.buy(id):
		_toast("تم الشراء!")
		_open_shop()
	else:
		_toast("رصيدك ما يكفي", false)

func _equip(id: String) -> void:
	Profile.equip(id)
	_open_shop()

# ------------------------------------------------------------------ daily gift

func _open_daily() -> void:
	var b := _open_modal("هدية يومية", 1000)
	var l := _label(b, "ادخل كل يوم وخذ هديتك. لو فاتك يوم تبدأ من الأول.", 22, Color(1, 1, 1, 0.7))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	b.add_child(row)
	var idx := Profile.daily_index()
	var claimable := Profile.can_claim()
	var done_through := int(Profile.d["streak"]) if not claimable and Profile.d["last_claim"] == Profile.today() else idx
	for i in 7:
		var card := PanelContainer.new()
		var past: bool = i < done_through
		var now: bool = claimable and i == idx
		card.add_theme_stylebox_override("panel", _sb(GOLD_D if now else (Color(0.1, 0.25, 0.15) if past else Color(0.16, 0.1, 0.07)), 18, GOLD if now else GOLD_D, 3 if now else 1))
		card.custom_minimum_size = Vector2(118, 160)
		row.add_child(card)
		var v := VBoxContainer.new()
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_theme_constant_override("separation", 6)
		card.add_child(v)
		var dl := _label(v, "يوم %d" % (i + 1), 22, CREAM)
		dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var cc := CenterContainer.new()
		v.add_child(cc)
		cc.add_child(Coin.new())
		var rl := _label(v, ("✓" if past else str(Profile.DAILY[i])), 30 if not past else 36, GOLD if not past else Color(0.5, 1, 0.6))
		rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var btn := _btn(b, "استلم", 44, GOLD if claimable else Color(0.3, 0.3, 0.3), Color(0.14, 0.07, 0.02), _claim_daily, Vector2(0, 90))
	btn.disabled = not claimable
	if not claimable:
		btn.text = "ارجع بكرة"

func _claim_daily() -> void:
	var g := Profile.claim_daily()
	if g > 0:
		_toast("+%d عملة" % g)
	_open_daily()

# ------------------------------------------------------------------ quests

func _open_quests() -> void:
	var b := _open_modal("مهام اليوم", 900)
	for id in Profile.QUESTS:
		var q: Array = Profile.QUESTS[id]
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _sb(Color(0.16, 0.1, 0.07), 18, GOLD_D, 1))
		b.add_child(card)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 16)
		card.add_child(h)
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(v)
		_label(v, q[0], 28, CREAM)
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.max_value = float(q[1])
		bar.value = float(Profile.quest_progress(id))
		bar.custom_minimum_size = Vector2(0, 14)
		bar.add_theme_stylebox_override("background", _sb(Color(0, 0, 0, 0.6), 7))
		bar.add_theme_stylebox_override("fill", _sb(GREEN, 7))
		v.add_child(bar)
		_label(v, "%d / %d" % [Profile.quest_progress(id), q[1]], 20, Color(1, 1, 1, 0.6))
		var claimed: bool = Profile.d["quest_claimed"].has(id)
		var ready := Profile.quest_claimable(id)
		var bt := _btn(h, "تم" if claimed else "استلم  %d" % q[2], 26, GREEN if ready else WOOD_L, Color.WHITE if ready else Color(1, 1, 1, 0.6), func(): _claim_quest(id), Vector2(210, 66))
		bt.disabled = not ready
	var tip := _label(b, "المهام تتجدد كل يوم", 20, Color(1, 1, 1, 0.5))
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _claim_quest(id: String) -> void:
	var g := Profile.claim_quest(id)
	if g > 0:
		_toast("+%d عملة" % g)
	_open_quests()

# ------------------------------------------------------------------ profile and settings

func _open_profile() -> void:
	var b := _open_modal("ملفي", 800)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	b.add_child(h)
	_label(h, "الاسم", 26, CREAM)
	var le := LineEdit.new()
	le.text = String(Profile.d["name"])
	le.max_length = 14
	le.custom_minimum_size = Vector2(380, 60)
	le.add_theme_font_size_override("font_size", 28)
	le.text_submitted.connect(func(s: String): _rename(s))
	le.focus_exited.connect(func(): _rename(le.text))
	h.add_child(le)
	_label(b, "المستوى %d  •  %s" % [Profile.level(), Profile.title_text()], 30, GOLD)
	var st: Dictionary = Profile.d["stats"]
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 40)
	grid.add_theme_constant_override("v_separation", 8)
	b.add_child(grid)
	for row in [["جولات لعبتها", st["rounds"]], ["جولات كسبتها", st["wins"]], ["غشاشين مسكتهم", st["caught"]]]:
		_label(grid, row[0], 26, CREAM)
		_label(grid, str(int(row[1])), 28, GOLD)

func _rename(s: String) -> void:
	s = s.strip_edges()
	if s != "" and s != String(Profile.d["name"]):
		Profile.d["name"] = s
		Profile.save()

func _open_settings() -> void:
	var b := _open_modal("الإعدادات", 760)
	_label(b, "الصوت", 28, CREAM)
	var sl := HSlider.new()
	sl.min_value = 0.0
	sl.max_value = 1.0
	sl.step = 0.05
	sl.value = float(Profile.d["volume"])
	sl.custom_minimum_size = Vector2(0, 40)
	sl.value_changed.connect(func(v: float):
		Profile.d["volume"] = v
		AudioServer.set_bus_volume_db(0, linear_to_db(maxf(0.001, v)))
		Profile.save())
	b.add_child(sl)
	_btn(b, "شاهد المقدمة من جديد", 26, WOOD_L, CREAM, func():
		Profile.d["seen_intro"] = false
		Profile.save()
		_toast("المرة الجاية تبدأ بالمقدمة"), Vector2(0, 66))
	_btn(b, "مسح التقدم وبدء من الصفر", 26, RED, Color.WHITE, func():
		Profile.reset_all()
		_close_modal()
		_toast("تم المسح", false), Vector2(0, 66))
