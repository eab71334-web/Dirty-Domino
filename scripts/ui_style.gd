class_name UIStyle
## One look for every in-game button: a raised key with a gold rim that
## sinks when pressed.

const KINDS := {
	"wood": [Color(0.20, 0.12, 0.075), Color(0.95, 0.85, 0.62)],
	"gold": [Color(0.78, 0.56, 0.16), Color(0.14, 0.07, 0.02)],
	"red": [Color(0.55, 0.12, 0.10), Color(1.0, 0.92, 0.85)],
	"green": [Color(0.12, 0.38, 0.24), Color(0.93, 1.0, 0.93)],
}

static func _box(bg: Color, lip: float, rim: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(16)
	s.border_color = rim
	s.set_border_width_all(2)
	s.border_width_bottom = int(2 + lip)      # the "thickness" of the key
	s.shadow_color = Color(0, 0, 0, 0.5)
	s.shadow_size = 8
	s.shadow_offset = Vector2(0, 4)
	s.content_margin_left = 22
	s.content_margin_right = 22
	s.content_margin_top = 10
	s.content_margin_bottom = 10 - lip * 0.5
	s.anti_aliasing = true
	return s

static func skin(b: Button, kind := "wood", font := 26) -> Button:
	var c: Array = KINDS[kind]
	var bg: Color = c[0]
	var fg: Color = c[1]
	var rim := bg.lightened(0.45) if kind != "gold" else Color(1.0, 0.88, 0.5)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", font)
	b.add_theme_stylebox_override("normal", _box(bg, 5, rim))
	b.add_theme_stylebox_override("hover", _box(bg.lightened(0.1), 5, rim))
	var pr := _box(bg.darkened(0.15), 1, rim)
	pr.content_margin_top = 14
	b.add_theme_stylebox_override("pressed", pr)
	b.add_theme_stylebox_override("disabled", _box(bg.darkened(0.45), 2, rim.darkened(0.5)))
	for k in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(k, fg)
	b.add_theme_color_override("font_disabled_color", fg.darkened(0.5))
	if kind != "gold":
		b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
		b.add_theme_constant_override("outline_size", 4)
	b.resized.connect(func(): b.pivot_offset = b.size / 2.0)
	b.button_down.connect(func(): b.create_tween().tween_property(b, "scale", Vector2(0.96, 0.96), 0.05))
	b.button_up.connect(func(): b.create_tween().tween_property(b, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))
	return b
