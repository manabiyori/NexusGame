class_name BossFx
extends RefCounted
## Short-lived effects for boss moves: a ground shock ring and bursting spikes.

static func _glow(c: Color, e := 2.5) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = e
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m

## A bright ring that sweeps out to `r` and fades.
static func shockring(parent: Node, at: Vector3, r: float, c: Color) -> void:
	var mi := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = 0.82
	t.outer_radius = 1.0
	t.rings = 40
	mi.mesh = t
	mi.material_override = _glow(c)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.global_position = at + Vector3.UP * 0.2
	mi.scale = Vector3(0.5, 0.4, 0.5)
	var tw := mi.create_tween().set_parallel()
	tw.tween_property(mi, "scale", Vector3(r, 0.4, r), 0.35).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(mi, "transparency", 1.0, 0.45)
	tw.chain().tween_callback(mi.queue_free)

## Crystal/root spikes thrusting out of the floor in a circle of radius `r`.
static func spikes(parent: Node, at: Vector3, r: float, c: Color) -> void:
	var root := Node3D.new()
	parent.add_child(root)
	root.global_position = at
	var mat := _glow(c.lerp(Color(0.9, 0.85, 0.7), 0.4), 1.2)
	for i in 7:
		var a := TAU * i / 7.0 + randf() * 0.4
		var d := randf_range(0.0, r * 0.8) if i > 0 else 0.0
		var mi := MeshInstance3D.new()
		var cy := CylinderMesh.new()
		cy.top_radius = 0.0
		cy.bottom_radius = randf_range(0.22, 0.4)
		cy.height = randf_range(1.4, 2.4)
		cy.radial_segments = 6
		mi.mesh = cy
		mi.material_override = mat
		mi.position = Vector3(cos(a) * d, -cy.height * 0.5, sin(a) * d)
		mi.rotation = Vector3(randf_range(-0.25, 0.25), 0, randf_range(-0.25, 0.25))
		root.add_child(mi)
		var tw := mi.create_tween()
		tw.tween_property(mi, "position:y", cy.height * 0.45, 0.12).set_ease(Tween.EASE_OUT)
		tw.tween_interval(0.5)
		tw.tween_property(mi, "position:y", -cy.height * 0.6, 0.4)
	Burst.spawn(parent, at + Vector3.UP * 0.3, c, 20)
	root.get_tree().create_timer(1.3).timeout.connect(root.queue_free)
