class_name UiFont
extends RefCounted
## The Japanese font, for 3D labels (2D UI gets it from the project theme).

static var _font: Font

static func get_font() -> Font:
	if _font == null:
		_font = load("res://assets/fonts/NotoSansJP-Regular.otf")
	return _font
