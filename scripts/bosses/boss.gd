class_name Boss
extends CharacterBody3D
## A dungeon guardian. Sleeps until the player steps into its hall, then cycles telegraphed
## moves (see BossDB); at half HP it roars and fights harder. Joins the "monster" group so
## the player's sword, skills and lock-on treat it like any other monster.

signal killed(m: Node)
signal awakened(b: Boss)
signal hp_changed(b: Boss)
signal enraged(b: Boss)

const GRAVITY := 20.0
const WAKE_RADIUS := 9.0
const ARENA_HALF := 6.5 ## stays within this far of its hall's centre
const CHARGE_SPEED := 15.0
const MAX_MINIONS := 3

var site_id: StringName
var data: Dictionary
var spec: MonsterSpec
var brain: BossBrain
var hp := 1
var player: Player
var arena := Vector3.ZERO
var _vis: Dictionary
var _t := 0.0
var _flash := 0.0
var _dying := -1.0
var _dash := Vector3.ZERO
var _charge_hit := false
var _spike_at: Array[Vector3] = []
var _minions: Array = []
static var _log := OS.get_cmdline_user_args().has("--boss") ## dev: print each move

static func create(p_site: StringName, at: Vector3, p_player: Player) -> Boss:
	var b := Boss.new()
	b.site_id = p_site
	b.data = BossDB.get_boss(p_site)
	b.spec = BossDB.spec(p_site)
	b.brain = BossBrain.new(b.data)
	b.hp = b.spec.hp
	b.player = p_player
	b.position = at
	b.arena = at
	return b

func _ready() -> void:
	add_to_group("monster")
	collision_layer = 2
	collision_mask = 1 | DungeonFloor.GLASS_LAYER
	_vis = BossVisuals.build(data["id"])
	add_child(_vis["root"])
	var box: Vector3 = data["box"]
	var shape := BoxShape3D.new()
	shape.size = box
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = Vector3(0, box.y * 0.5, data["box_z"])
	add_child(cs)
	var lamp := OmniLight3D.new() # a dim glow of its own colour so it reads in the dark
	lamp.light_color = data["color"]
	lamp.light_energy = 0.8
	lamp.omni_range = 8.0
	lamp.position = Vector3(0, box.y + 1.5, 0)
	add_child(lamp)
	rotation.y = 0.0

func alive() -> bool:
	return brain.state != BossBrain.State.DEAD

func radius() -> float:
	return data["radius"]

## Nearest point of the body to `p` (flat), so long bodies are hit at their surface.
func closest_point(p: Vector3) -> Vector3:
	var box: Vector3 = data["box"]
	var local := to_local(p)
	local.x = clampf(local.x, -box.x * 0.5, box.x * 0.5)
	local.z = clampf(local.z, data["box_z"] - box.z * 0.5, data["box_z"] + box.z * 0.5)
	local.y = 0.0
	return to_global(local)

## Flat gap between the body's surface and `p`.
func gap_to(p: Vector3) -> float:
	var d := closest_point(p) - p
	d.y = 0.0
	return d.length()

func display_name() -> String:
	return data["name"]

func ratio() -> float:
	return clampf(float(hp) / spec.hp, 0.0, 1.0)

func _flat_to_player() -> Vector3:
	var d := player.global_position - global_position
	d.y = 0.0
	return d

func _physics_process(delta: float) -> void:
	_t += delta
	if _dying >= 0.0:
		_dying += delta
		var k := clampf(1.0 - _dying / 1.6, 0.0, 1.0)
		_vis["root"].scale = Vector3(1.0, maxf(k, 0.02), 1.0) * (0.6 + 0.4 * k)
		if _dying > 1.6:
			queue_free()
		return
	var p_alive := not player.combat.stats.is_dead()
	var to_p := _flat_to_player()
	if brain.state == BossBrain.State.SLEEP and p_alive and (player.global_position - arena).length() < WAKE_RADIUS:
		brain.wake()
		awakened.emit(self)
	var gap := gap_to(player.global_position)
	var ev := brain.update(delta, gap) if p_alive else &""
	if ev != &"" and _log:
		print("[boss] %s %s hp=%d phase=%d player_hp=%d" % [ev, brain.attack.get("kind"), hp, brain.phase, player.combat.stats.hp])
	match ev:
		&"windup":
			_telegraph(to_p)
		&"act":
			_act(to_p)
	var want := Vector3.ZERO
	if brain.moving() and p_alive and gap > 1.2:
		want = to_p.normalized() * spec.speed * (1.2 if brain.phase == 2 else 1.0)
	if brain.state == BossBrain.State.ACT and brain.attack.get("kind") == &"charge":
		want = _dash
		if not _charge_hit and gap < 1.0:
			_charge_hit = true
			_hurt_player(brain.attack)
	var charging: bool = brain.attack.get("kind") == &"charge" and brain.state in [BossBrain.State.WINDUP, BossBrain.State.ACT]
	if charging and _dash.length() > 0.1:
		rotation.y = lerp_angle(rotation.y, atan2(-_dash.x, -_dash.z), clampf(8.0 * delta, 0, 1))
	elif brain.state in [BossBrain.State.CHASE, BossBrain.State.WINDUP, BossBrain.State.ROAR] and to_p.length() > 0.1:
		rotation.y = lerp_angle(rotation.y, atan2(-to_p.x, -to_p.z), clampf(5.0 * delta, 0, 1))
	velocity.x = lerpf(velocity.x, want.x, clampf(10.0 * delta, 0, 1))
	velocity.z = lerpf(velocity.z, want.z, clampf(10.0 * delta, 0, 1))
	var was_on_floor := is_on_floor()
	velocity.y = 0.0 if was_on_floor else velocity.y - GRAVITY * delta
	velocity = Monster.no_climb(velocity, was_on_floor, is_on_wall(), get_wall_normal())
	var y0 := global_position.y
	var vy := velocity.y
	move_and_slide()
	global_position.y = Monster.keep_height(y0, global_position.y, vy, was_on_floor, is_on_floor())
	var off := global_position - arena
	if absf(off.x) > ARENA_HALF or absf(off.z) > ARENA_HALF:
		global_position.x = arena.x + clampf(off.x, -ARENA_HALF, ARENA_HALF)
		global_position.z = arena.z + clampf(off.z, -ARENA_HALF, ARENA_HALF)
	_animate(delta, Vector2(velocity.x, velocity.z).length())

## Paints where the coming move will land.
func _telegraph(to_p: Vector3) -> void:
	var a := brain.attack
	var dur := brain.windup_of(a)
	var col: Color = Color(1.0, 0.35, 0.15)
	var parent := get_parent()
	match a["kind"]:
		&"slam":
			Telegraph.circle(parent, global_position, a["radius"], dur, col)
		&"charge":
			var dir := to_p.normalized() if to_p.length() > 0.1 else -global_transform.basis.z
			Telegraph.line(parent, global_position, dir, CHARGE_SPEED * a.get("act", 0.9) + radius(), radius() * 2.0, dur, col)
		&"spikes":
			_spike_at.clear()
			var n: int = a.get("count", 3) + (2 if brain.phase == 2 else 0)
			for i in n:
				var p := player.global_position
				if i > 0:
					var ang := TAU * i / (n - 1) + _t
					p += Vector3(cos(ang), 0, sin(ang)) * randf_range(2.5, 5.0)
					p.x = arena.x + clampf(p.x - arena.x, -7.0, 7.0)
					p.z = arena.z + clampf(p.z - arena.z, -7.0, 7.0)
				p.y = global_position.y
				_spike_at.append(p)
				Telegraph.circle(parent, p, a["radius"], dur, col)
		&"wave":
			Telegraph.circle(parent, global_position, 2.0, dur, Color(0.6, 0.85, 1.0))
		&"volley", &"summon":
			pass # the body's glow is the warning
	if a["kind"] == &"charge":
		var dir2 := to_p.normalized() if to_p.length() > 0.1 else -global_transform.basis.z
		_dash = dir2 * CHARGE_SPEED

func _act(to_p: Vector3) -> void:
	var a := brain.attack
	var parent := get_parent()
	match a["kind"]:
		&"slam":
			if to_p.length() <= a["radius"] + 0.4 or gap_to(player.global_position) < 1.0:
				_hurt_player(a)
			Burst.spawn(parent, global_position + Vector3.UP * 0.3, Color(0.85, 0.7, 0.45), 50)
			BossFx.shockring(parent, global_position, a["radius"], data["color"])
		&"charge":
			_charge_hit = false
		&"spikes":
			for p in _spike_at:
				BossFx.spikes(parent, p, a["radius"], data["color"])
				var d := player.global_position - p
				d.y = 0.0
				if d.length() <= a["radius"] and absf(player.global_position.y - p.y) < 2.0:
					_hurt_player(a)
					break
		&"volley":
			var n: int = a.get("count", 3) + (2 if brain.phase == 2 else 0)
			var from: Vector3 = global_position + Vector3.UP * float(data["height"]) * 0.6
			for i in n:
				var ang := (i - (n - 1) * 0.5) * 0.22
				var dir := to_p.normalized().rotated(Vector3.UP, ang)
				var shot := SporeShot.create(from, from + dir * 10.0 + Vector3.DOWN * 0.9, roundi(spec.attack * a.get("mult", 1.0)), player, data["color"])
				parent.add_child(shot)
		&"wave":
			BossWave.spawn(parent, global_position, a["radius"], roundi(spec.attack * a.get("mult", 1.0)), player, data["color"])
		&"summon":
			_minions = _minions.filter(func(m): return is_instance_valid(m) and m.alive())
			for i in mini(a.get("count", 2), MAX_MINIONS - _minions.size()):
				var ang := _t + i * PI
				var at := arena + Vector3(cos(ang), 0, sin(ang)) * 5.0 + Vector3.UP * 0.3
				var m := Monster.create(MonsterDB.spec(a["minion"], 2), null, at, player)
				parent.add_child(m)
				_minions.append(m)
				Burst.spawn(parent, at, data["color"], 25)

func _hurt_player(a: Dictionary) -> void:
	player.combat.take_hit(roundi(spec.attack * a.get("mult", 1.0)), global_position)

func take_hit(dmg: int, from: Vector3) -> void:
	if not alive():
		return
	hp = maxi(0, hp - dmg)
	_flash = 1.0
	DamageNumber.spawn(get_parent(), global_position + Vector3.UP * (data["height"] + 0.3), str(dmg), Color(1, 0.95, 0.7))
	if brain.state == BossBrain.State.SLEEP:
		brain.wake()
		awakened.emit(self)
	if brain.on_hp(hp, spec.hp):
		enraged.emit(self)
		Burst.spawn(get_parent(), global_position + Vector3.UP * 2.0, data["color"], 60)
	hp_changed.emit(self)
	if hp <= 0:
		_die()

func _die() -> void:
	brain.die()
	_dying = 0.0
	collision_layer = 0
	for m in _minions:
		if is_instance_valid(m) and m.alive():
			m.vanish()
	var coins := randi_range(spec.coins.x, spec.coins.y)
	player.combat.grant(spec.xp, coins, &"")
	for i in 3:
		Burst.spawn(get_parent(), global_position + Vector3.UP * (0.8 + i), data["color"], 60)
	killed.emit(self)

func _animate(delta: float, speed: float) -> void:
	var parts: Dictionary = _vis["parts"]
	var body: Node3D = parts["body"]
	var st := brain.state
	var windup := st == BossBrain.State.WINDUP
	var roar := st == BossBrain.State.ROAR
	_flash = maxf(_flash - delta * 4.0, 0.0)
	var glow := Color(1, 1, 1) * _flash * 0.8
	if windup:
		glow = Color(1.0, 0.45, 0.1) * (0.18 + 0.2 * sin(_t * 26.0))
	elif roar:
		glow = data["color"] * (0.3 + 0.2 * sin(_t * 18.0))
	elif brain.phase == 2:
		glow = glow + data["color"] * 0.18
	for m in _vis["tint"]:
		(m as StandardMaterial3D).emission = glow
		(m as StandardMaterial3D).emission_energy_multiplier = 1.0 if glow.get_luminance() > 0.01 else 0.0
	var gait := clampf(speed / 4.0, 0.0, 1.0)
	if parts.has("legs"):
		var legs: Array = parts["legs"]
		for i in legs.size():
			var ph := _t * (3.0 + speed) + (PI if i in [1, 2] else 0.0)
			(legs[i] as Node3D).rotation.x = sin(ph) * 0.45 * gait
	body.position.y = (sin(_t * 1.6) * 0.06) + absf(sin(_t * (3.0 + speed))) * 0.12 * gait
	var head: Node3D = parts["head"]
	var kind: StringName = brain.attack.get("kind", &"")
	head.rotation.x = 0.0
	if windup and kind in [&"charge", &"slam"]:
		head.rotation.x = -0.35 if kind == &"charge" else 0.25 * sin(_t * 12.0)
		body.rotation.x = 0.12 if kind == &"slam" else -0.08
	elif roar:
		head.rotation.x = 0.4 + 0.08 * sin(_t * 30.0)
	else:
		body.rotation.x = lerpf(body.rotation.x, 0.0, delta * 6.0)
	match data["id"]:
		&"storm_horn":
			(parts["tail"] as Node3D).rotation.z = sin(_t * 2.5) * 0.4
			(parts["light"] as OmniLight3D).light_energy = 3.0 if windup or roar else 1.0 + 0.3 * sin(_t * 9.0)
		&"bog_maw":
			var open := 0.0
			if windup:
				open = 0.55
			elif roar:
				open = 0.7
			elif st == BossBrain.State.ACT:
				open = 0.1
			else:
				open = 0.08 + 0.05 * sin(_t * 2.0)
			var jaw: Node3D = parts["jaw"]
			jaw.rotation.x = lerpf(jaw.rotation.x, open, clampf(delta * 10.0, 0, 1))
		&"crystal_warden":
			body.position.y = 0.25 * sin(_t * 1.4)
			var flap := sin(_t * (5.0 if windup else 2.0)) * (0.5 if windup else 0.25)
			var wings: Array = parts["wings"]
			(wings[0] as Node3D).rotation.z = flap
			(wings[1] as Node3D).rotation.z = -flap
			(parts["orbit"] as Node3D).rotation.y += delta * (3.0 if brain.phase == 2 else 1.0)
			(parts["light"] as OmniLight3D).light_energy = 4.0 if windup else 2.0
		&"cloud_crane":
			body.position.y = 1.0 + sin(_t * 1.3) * 0.2
			var beat := sin(_t * (7.0 if windup else 2.2)) * 0.35
			var cw: Array = parts["wings"]
			(cw[0] as Node3D).rotation.z = beat
			(cw[1] as Node3D).rotation.z = -beat
			if windup and kind == &"charge":
				head.rotation.x = -0.5
			(parts["light"] as OmniLight3D).light_energy = 3.2 if windup or roar else 1.6
		&"nameless_warden":
			body.position.y = sin(_t * 1.2) * 0.05
			(parts["orbit"] as Node3D).rotation.y += delta * (2.4 if brain.phase == 2 else 0.8)
			(parts["orbit"] as Node3D).position.y = 3.0 + sin(_t * 1.6) * 0.2
			head.position.y = 4.55 + sin(_t * 1.9) * 0.12
			var raise := -2.2 if windup and kind in [&"slam", &"wave"] else (-1.2 if windup else sin(_t * 1.4) * 0.12)
			var aw: Array = parts["arms"]
			for i in aw.size():
				(aw[i] as Node3D).rotation.x = lerpf((aw[i] as Node3D).rotation.x, raise, clampf(delta * 6.0, 0, 1))
			(parts["weave"] as StandardMaterial3D).emission_energy_multiplier = 4.0 if windup or roar else (2.4 if brain.phase == 2 else 1.6)
			(parts["light"] as OmniLight3D).light_energy = 3.4 if windup or roar else 1.6
		&"abyss_whorl":
			body.position.y = sin(_t * 0.9) * 0.05
			(parts["shell"] as Node3D).rotation.y += delta * (0.5 if brain.phase == 2 else 0.18)
			var tl: Array = parts["legs"]
			for i in tl.size():
				(tl[i] as Node3D).rotation.x = sin(_t * 1.6 + i) * 0.5 - (0.6 if windup else 0.0)
				(tl[i] as Node3D).rotation.z = sin(_t * 1.1 + i * 0.7) * 0.25
			head.rotation.y = sin(_t * 0.7) * 0.2
			(parts["core"] as StandardMaterial3D).emission_energy_multiplier = 6.0 if windup or roar else 2.4 + 0.5 * sin(_t * 2.4)
			(parts["light"] as OmniLight3D).light_energy = 4.0 if windup or roar else 2.0
		&"tide_ray":
			body.position.y = 1.4 + sin(_t * 1.2) * 0.25 + (0.5 if windup and kind == &"slam" else 0.0)
			var fl := sin(_t * (5.0 if windup else 1.8)) * (0.55 if windup else 0.3)
			(parts["wing_l"] as Node3D).rotation.z = fl
			(parts["wing_r"] as Node3D).rotation.z = -fl
			(parts["tail"] as Node3D).rotation.y = sin(_t * 2.3) * 0.35
			(parts["spot"] as StandardMaterial3D).emission_energy_multiplier = 4.5 if windup or roar else 2.0
			(parts["light"] as OmniLight3D).light_energy = 3.2 if windup or roar else 1.6
		&"thread_binder":
			(parts["spool"] as Node3D).rotation.x += delta * (4.0 if windup else 1.2)
			(parts["light"] as OmniLight3D).light_energy = 3.4 if windup or roar else 1.8
		&"canopy_wyrm":
			body.position.y = 1.2 + sin(_t * 1.1) * 0.25
			var flap := sin(_t * (6.0 if windup else 1.8)) * (0.45 if windup else 0.22)
			var ww: Array = parts["wings"]
			(ww[0] as Node3D).rotation.z = flap
			(ww[1] as Node3D).rotation.z = -flap
			var tl: Array = parts["tail"]
			for i in tl.size():
				(tl[i] as Node3D).rotation.y = sin(_t * 2.0 - i * 0.8) * 0.18 * (i + 1)
			(parts["bed"] as Node3D).rotation.y += delta * 0.4
			(parts["light"] as OmniLight3D).light_energy = 3.6 if windup or roar else 1.8
