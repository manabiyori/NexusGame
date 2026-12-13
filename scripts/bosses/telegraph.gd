class_name Telegraph
extends Node3D
## A warning painted on the floor before a boss move lands: an outline of the danger zone
## whose inside fills up as the moment approaches. Frees itself when time is up.

var duration := 1.0
var _t := 0.0
var _fill: Node3D
var _mats: Array[StandardMaterial3D] = []
var _meshes: Array[Node] = []

static func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = c
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = false
	m.render_priority = 1
	return m

func _quad(size: Vector2, c: Color, z_off := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = size
	mi.mesh = q
	var m := _mat(c)
	_mats.append(m)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(0, 0.06, z_off)
	return mi

func _disc(r: float, c: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cy := CylinderMesh.new()
	cy.top_radius = r
	cy.bottom_radius = r
	cy.height = 0.02
	cy.radial_segments = 40
	mi.mesh = cy
	var m := _mat(c)
	_mats.append(m)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position.y = 0.06
	return mi

func _ring(r: float, c: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = r - 0.12
	t.outer_radius = r
	t.rings = 48
	mi.mesh = t
	var m := _mat(c)
	_mats.append(m)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position.y = 0.08
	mi.scale.y = 0.2
	return mi

## A circle of radius `r` centred at `at` (world).
static func circle(parent: Node, at: Vector3, r: float, dur: float, c := Color(1.0, 0.35, 0.15)) -> Telegraph:
	var t := Telegraph.new()
	t.duration = dur
	parent.add_child(t)
	t.global_position = at
	t.add_child(t._disc(r, Color(c, 0.18)))
	t.add_child(t._ring(r, Color(c, 0.9)))
	t._fill = t._disc(r, Color(c, 0.28))
	t._fill.scale = Vector3(0.01, 1, 0.01)
	t.add_child(t._fill)
	return t

## A strip `length` long and `width` wide from `at` along `dir` (world, flat).
static func line(parent: Node, at: Vector3, dir: Vector3, length: float, width: float, dur: float, c := Color(1.0, 0.35, 0.15)) -> Telegraph:
	var t := Telegraph.new()
	t.duration = dur
	parent.add_child(t)
	t.global_position = at
	t.rotation.y = atan2(-dir.x, -dir.z)
	t.add_child(t._quad(Vector2(width, length), Color(c, 0.2), -length * 0.5))
	var edge := t._quad(Vector2(width + 0.25, length + 0.25), Color(c, 0.5), -length * 0.5)
	edge.position.y = 0.05
	t.add_child(edge)
	t._fill = Node3D.new()
	t.add_child(t._fill)
	var f := t._quad(Vector2(width, length), Color(c, 0.4), -length * 0.5)
	f.position.y = 0.07
	t._fill.add_child(f)
	t._fill.scale = Vector3(1, 1, 0.01)
	return t

func _process(delta: float) -> void:
	_t += delta
	var k := clampf(_t / duration, 0.0, 1.0)
	if _fill:
		if _fill is MeshInstance3D:
			_fill.scale = Vector3(maxf(k, 0.01), 1, maxf(k, 0.01))
		else:
			_fill.scale = Vector3(1, 1, maxf(k, 0.01))
	var pulse := 0.75 + 0.25 * sin(_t * (10.0 + 20.0 * k))
	if _meshes.is_empty():
		_meshes = find_children("*", "MeshInstance3D", true, false)
	for mi in _meshes:
		(mi as MeshInstance3D).transparency = 1.0 - pulse
	if _t >= duration + 0.08:
		queue_free()
