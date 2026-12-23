class_name MenuStyle
extends RefCounted
## Shared look for menu buttons.

static func button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(320, 64) if Mobile.active() else Vector2(320, 52) # スマホは指で押しやすく
	b.add_theme_font_size_override("font_size", 24 if Mobile.active() else 22)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.05, 0.08, 0.09, 0.75)
	normal.border_color = Color(0.85, 0.8, 0.55, 0.5)
	normal.border_width_bottom = 1
	normal.border_width_top = 1
	normal.border_width_left = 1
	normal.border_width_right = 1
	normal.corner_radius_top_left = 4
	normal.corner_radius_top_right = 4
	normal.corner_radius_bottom_left = 4
	normal.corner_radius_bottom_right = 4
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.12, 0.17, 0.16, 0.9)
	hover.border_color = Color(1.0, 0.9, 0.55, 0.95)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("focus", hover)
	b.add_theme_stylebox_override("pressed", hover)
	b.pressed.connect(cb)
	return b

static func quality_label(level: Quality.Level) -> String:
	return "画質：" + ("高画質" if level == Quality.Level.HIGH else "軽量")
