class_name BossWave
extends Node3D
## A shock ring that rolls outward along the floor. Jump over it or roll through it;
## anyone standing where the ring passes is hit once.

const SPEED := 7.5
const BAND := 0.8
const HEIGHT := 1.0 ## jumping higher than this clears it

var max_r := 12.0
var attack := 1
var player: Player
var _r := 1.0
var _hit := false
var _mesh: MeshInstance3D

static func spawn(parent: Node, at: Vector3, p_max: float, p_attack: int, p_player: Player, c: Color) -> BossWave:
	var w := BossWave.new()
	w.max_r = p_max
	w.attack = p_attack
	w.player = p_player
	parent.add_child(w)
	w.global_position = at
	w._mesh = MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = 0.9
	t.outer_radius = 1.0
	t.rings = 56
	w._mesh.mesh = t
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(c, 0.8)
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = 3.0
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	w._mesh.material_override = m
	w._mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	w._mesh.position.y = 0.35
	w.add_child(w._mesh)
	return w

func _physics_process(delta: float) -> void:
	_r += SPEED * delta
	_mesh.scale = Vector3(_r, 6.0, _r)
	_mesh.transparency = clampf((_r - max_r * 0.7) / (max_r * 0.3), 0.0, 1.0)
	if not _hit and player and not player.combat.stats.is_dead():
		var d := player.global_position - global_position
		var flat := Vector2(d.x, d.z).length()
		if absf(flat - _r) < BAND and d.y < HEIGHT:
			_hit = true
			player.combat.take_hit(attack, global_position)
	if _r >= max_r:
		queue_free()
