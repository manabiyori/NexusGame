class_name CityTurret
extends Node3D
## A turret of light arrows in 結の区 (6-3): a gold-rimmed eye hanging under a corridor's roof.
## Each cycle of 3.2 s it glows for 0.8 s (the warning), then looses one arrow of light at the
## hero (18 m/s, RealmData.TRAP_ATTACK) while the hero is in its corridor. 晶護 and a roll's
## invulnerability block it (PlayerCombat.take_hit). The two of a corridor take turns.

var player: Player
var corridor: Rect2 ## the floor of its corridor (relative x, z)
var origin := Vector3.ZERO
var phase := 0.0
var marker: MeshInstance3D ## 6-4 K2: the glow mirrored on the floor (shown once K2 is read)
var _eye: StandardMaterial3D
var _t := 0.0
var _fired := false

## &"idle", &"warn" (glowing before the shot) for time `t` with this turret's `ph` offset.
static func phase_state(t: float, ph: float) -> StringName:
	var k := fposmod(t + ph, CityLayout.TURRET_PERIOD)
	return &"warn" if k >= CityLayout.TURRET_PERIOD - CityLayout.TURRET_WARN else &"idle"

func build() -> void:
	var housing := CityParts.cyl(self, 0.55, 0.4, 0.7, CityParts.mat("dark"), Vector3(0, 0.25, 0), 12)
	housing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	CityParts._ring(self, 0.36, 0.48, CityParts.mat("gold"), Vector3(0, -0.12, 0))
	_eye = StandardMaterial3D.new()
	_eye.albedo_color = Color(0.9, 0.85, 1.0)
	_eye.emission_enabled = true
	_eye.emission = Color(0.85, 0.75, 1.0)
	_eye.emission_energy_multiplier = 0.4
	var eye := CityParts.ball(self, 0.3, _eye, Vector3(0, -0.2, 0))
	eye.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _physics_process(delta: float) -> void:
	if player == null or not is_visible_in_tree():
		return
	_t += delta
	var st := phase_state(_t, phase)
	var warn := st == &"warn"
	_eye.emission_energy_multiplier = 4.5 + 2.0 * sin(_t * 30.0) if warn else 0.4
	if marker:
		marker.visible = warn
	if warn:
		_fired = false
		return
	if _fired:
		return
	_fired = true # the moment the warning ends: one arrow, if the hero is in the corridor
	var lp := player.global_position - origin
	if not corridor.grow(1.0).has_point(Vector2(lp.x, lp.z)) or absf(lp.y - (position.y - 4.0)) > 3.0:
		return
	var from := global_position + Vector3(0, -0.3, 0)
	var arrow := Arrow.create(from, player.global_position + Vector3.UP * 1.0, player)
	get_parent().add_child(arrow)

## The arrow of light: a thin bright shaft flying straight; hurts the hero on contact.
class Arrow extends Node3D:
	const HIT_RADIUS := 0.75
	const LIFE := 2.2
	var dir := Vector3.FORWARD
	var player: Player
	var _life := LIFE

	static func create(from: Vector3, at: Vector3, p: Player) -> Arrow:
		var a := Arrow.new()
		a.position = from
		a.dir = (at - from).normalized()
		a.player = p
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.08, 0.08, 1.4)
		mi.mesh = bm
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(0.95, 0.9, 1.0)
		m.emission_enabled = true
		m.emission = Color(0.85, 0.75, 1.0)
		m.emission_energy_multiplier = 5.0
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		a.add_child(mi)
		return a

	func _ready() -> void:
		look_at(global_position + dir, Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT)

	func _physics_process(delta: float) -> void:
		_life -= delta
		global_position += dir * CityLayout.ARROW_SPEED * delta
		var chest := player.global_position + Vector3.UP * 1.0
		if global_position.distance_to(chest) < HIT_RADIUS:
			player.combat.take_hit(RealmData.TRAP_ATTACK, global_position - dir)
			queue_free()
		elif _life <= 0.0:
			queue_free()
