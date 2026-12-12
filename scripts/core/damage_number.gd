class_name DamageNumber
extends Label3D
## Floating number that rises and fades.

var _t := 0.0

static func spawn(parent: Node, at: Vector3, text_: String, c: Color) -> void:
	var d := DamageNumber.new()
	d.text = text_
	d.modulate = c
	d.font_size = 64
	d.font = UiFont.get_font()
	d.pixel_size = 0.005
	d.outline_size = 14
	d.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	d.no_depth_test = true
	parent.add_child(d)
	d.global_position = at + Vector3(randf_range(-0.3, 0.3), 0, randf_range(-0.3, 0.3))

func _process(delta: float) -> void:
	_t += delta
	position.y += delta * 1.2
	modulate.a = 1.0 - clampf((_t - 0.4) / 0.5, 0.0, 1.0)
	if _t > 0.9:
		queue_free()
