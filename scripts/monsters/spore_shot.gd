class_name SporeShot
extends Node3D
## A glowing spore fired by a sporelamp. Flies straight; hurts the player on contact.

const SPEED := 9.0
const HIT_RADIUS := 0.9
const LIFE := 3.0

var dir := Vector3.FORWARD
var attack := 1
var player: Player
var _life := LIFE

static func create(from: Vector3, at: Vector3, p_attack: int, p_player: Player, col := Color(0.4, 1.0, 0.85)) -> SporeShot:
	var s := SporeShot.new()
	s.position = from
	s.dir = (at - from).normalized()
	s.attack = p_attack
	s.player = p_player
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.18
	sm.height = 0.36
	mi.mesh = sm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col.lightened(0.3)
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 4.0
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.add_child(mi)
	return s

func _physics_process(delta: float) -> void:
	_life -= delta
	global_position += dir * SPEED * delta
	var chest := player.global_position + Vector3.UP * 1.0
	if global_position.distance_to(chest) < HIT_RADIUS:
		player.combat.take_hit(attack, global_position - dir)
		queue_free()
	elif _life <= 0.0 or (player.gen and not player.in_dungeon and global_position.y < player.gen.height_at(global_position.x, global_position.z)):
		queue_free()
