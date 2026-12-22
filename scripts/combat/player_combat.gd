class_name PlayerCombat
extends Node
## The player's fighting: sword swing, dodge roll, taking hits, health regen, rewards.

signal died
signal hurt(amount: int)
signal hit_landed(target: Node3D, amount: int)
signal reward(text: String)
signal technique_used(id: StringName)
signal area_struck(at: Vector3, reach: float)

const ATTACK_TIME := 0.6
const HIT_AT := 0.22
const REACH := 2.6
const ARC_DOT := 0.3 ## cos of the half-angle in front that a swing covers
const AUTO_AIM := 4.5 ## m: turn toward the nearest monster when swinging
const ROLL_TIME := 0.55
const ROLL_SPEED := 8.5
const ROLL_COST := 18.0
const IFRAMES := 0.42
const REGEN_DELAY := 6.0
const REGEN_PER_SEC := 1.5

var player: Player
var stats := PlayerStats.new()
var inv := Inventory.new()
var skills := SkillTree.new()
var powers := Powers.new()
var studies := Studies.new() ## the five studies (L)
var _attack_t := -1.0
var _hit_done := false
var _roll_t := -1.0
var roll_dir := Vector3.ZERO
var _since_hurt := 99.0
var _regen_acc := 0.0
var _sword_slot: BoneAttachment3D
## Called on every swing's hit moment with no arguments (gathering wood and stone). Set by the world.
var swing_hook: Callable

func setup(p: Player) -> void:
	player = p
	skills.changed.connect(_on_skills_changed)
	attach_sword()
	inv.changed.connect(_refresh_sword)

## (Re)creates the sword slot on the hero's right hand; call after the body is rebuilt.
func attach_sword() -> void:
	var skel: Skeleton3D = player.hero.skeleton if player.hero else null
	if skel == null:
		return
	_sword_slot = BoneAttachment3D.new()
	_sword_slot.bone_name = "RightHand"
	skel.add_child(_sword_slot)
	_refresh_sword()

## The sword is put away while riding (both hands on the reins).
func show_sword(on: bool) -> void:
	if _sword_slot:
		_sword_slot.visible = on

func _refresh_sword() -> void:
	if _sword_slot == null:
		return
	for c in _sword_slot.get_children():
		c.queue_free()
	var s := WeaponVisual.make(inv.weapon)
	s.rotation_degrees = Vector3(0, 0, 0)
	s.position = Vector3(0, 0.08, 0.02)
	_sword_slot.add_child(s)

func attack_power() -> int:
	return roundi((stats.base_attack() + inv.attack_bonus()) * (1.0 + skills.bonus(&"attack_pct")))

func defense() -> int:
	return roundi((stats.base_defense() + inv.defense_bonus()) * (1.0 + skills.bonus(&"def_pct")))

func _on_skills_changed() -> void:
	var full := stats.hp >= stats.max_hp()
	stats.hp_mult = 1.0 + skills.bonus(&"hp_pct")
	if full:
		stats.hp = stats.max_hp()
	stats.hp = mini(stats.hp, stats.max_hp())
	player.stamina.max = 100.0 * (1.0 + skills.bonus(&"stamina_pct"))
	stats.changed.emit()

func attacking() -> bool:
	return _attack_t >= 0.0

func rolling() -> bool:
	return _roll_t >= 0.0

## Arrival grace (seconds): after a warp, a shrine journey or a fall back to safe ground,
## no monster hit lands until the hero can see where they are and act.
var arrive_t := 0.0

func arrive_grace(t: float) -> void:
	arrive_t = maxf(arrive_t, t)

func invulnerable() -> bool:
	return arrive_t > 0.0 or shielded() or (rolling() and _roll_t < IFRAMES + skills.bonus(&"roll_iframe"))

# --- 晶護 (crystal_guard): a short shield on F -----------------------------------
const SHIELD_TIME := 3.0
const SHIELD_COOLDOWN := 15.0
var _shield_t := 0.0
var shield_cd := 0.0
var _shield_node: MeshInstance3D

func shielded() -> bool:
	return _shield_t > 0.0

func _try_shield() -> void:
	if not powers.has(&"crystal_guard"):
		return
	if shield_cd > 0.0:
		reward.emit("晶護はまだ使えない（あと%d秒）" % ceili(shield_cd))
		return
	_shield_t = SHIELD_TIME
	shield_cd = SHIELD_COOLDOWN
	if _shield_node == null:
		_shield_node = MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 1.25
		sm.height = 2.6
		sm.radial_segments = 8
		sm.rings = 4
		_shield_node.mesh = sm
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.8, 0.6, 1.0, 0.22)
		m.emission_enabled = true
		m.emission = Color(0.7, 0.45, 1.0)
		m.emission_energy_multiplier = 1.2
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.rim_enabled = true
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_shield_node.material_override = m
		_shield_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_shield_node.position.y = 1.0
		player.add_child(_shield_node)
	_shield_node.visible = true
	Burst.spawn(player.get_parent(), player.global_position + Vector3.UP, Color(0.8, 0.6, 1.0), 30)
	player.play_oneshot("Spell_Simple_Shoot", 0.5)

func _tick_shield(delta: float) -> void:
	shield_cd = maxf(shield_cd - delta, 0.0)
	if _shield_t > 0.0:
		_shield_t -= delta
		if _shield_node:
			_shield_node.rotation.y += delta * 1.5
			var k := 1.0 + 0.04 * sin(Time.get_ticks_msec() * 0.02)
			_shield_node.scale = Vector3.ONE * k
			if _shield_t <= 0.0:
				_shield_node.visible = false

func using_technique() -> bool:
	return _tech != &""

## What the hero may do from the saddle: only ranged attacks (none yet) — the sword,
## techniques and the dodge roll need both feet on the ground. Healing and the shield work.
static func mounted_can_use(kind: StringName) -> bool:
	return kind == &"ranged"

func _can_act() -> bool:
	var in_sea := player.swimming and player.sea_neutral # 4-7: the sword swings in deep water too
	return player.input_enabled and not player.building and (not player.swimming or in_sea) and (player.is_on_floor() or in_sea) and not stats.is_dead() and not UiState.any_open()

func _physics_process(delta: float) -> void:
	if player == null or stats.is_dead():
		return
	_since_hurt += delta
	arrive_t = maxf(arrive_t - delta, 0.0)
	_tick_shield(delta)
	if Input.is_action_just_pressed("guard") and player.input_enabled and not UiState.any_open():
		_try_shield()
	if _since_hurt > REGEN_DELAY and stats.hp < stats.max_hp():
		_regen_acc += REGEN_PER_SEC * (1.0 + skills.bonus(&"regen_pct")) * delta
		if _regen_acc >= 1.0:
			stats.heal(int(_regen_acc))
			_regen_acc -= int(_regen_acc)
	if not attacking() and not rolling() and not using_technique() and _can_act():
		var riding := player.riding()
		for slot in [1, 2, 3]:
			if Input.is_action_just_pressed("skill_%d" % slot) and (not riding or mounted_can_use(&"technique")):
				_try_technique(slot)
		if using_technique():
			pass
		elif Input.is_action_just_pressed("attack") and riding:
			if not mounted_can_use(&"melee"):
				reward.emit("馬の上では剣を振れない（降りるには［E］）")
		elif Input.is_action_just_pressed("attack"):
			_start_attack()
		elif Input.is_action_just_pressed("dodge") and not riding and not player.swimming and player.stamina.value >= ROLL_COST:
			_start_roll()
		elif Input.is_action_just_pressed("quick_heal"):
			use_best_heal()
	if attacking():
		_attack_t += delta
		if not _hit_done and _attack_t >= HIT_AT:
			_hit_done = true
			_strike()
		if _attack_t >= ATTACK_TIME:
			_attack_t = -1.0
	if rolling():
		_roll_t += delta
		if _roll_t >= ROLL_TIME:
			_roll_t = -1.0
	if using_technique():
		_tick_technique(delta)

# --- techniques (skill tree actives, keys 1/2/3) -------------------------------

## [stamina, duration, hit moment, reach, damage multiplier, arc (cos half-angle; -1 = all round)]
const TECH := {
	&"sw_spin": [25.0, 0.7, 0.35, 3.4, 1.3, -1.0],
	&"sw_lunge": [30.0, 0.6, 0.3, 3.0, 1.6, 0.2],
	&"sw_charge": [35.0, 1.3, 0.95, 3.4, 2.8, 0.0],
}
const LUNGE_SPEED := 15.0
const NAMES := {&"sw_spin": "回転斬り", &"sw_lunge": "踏み込み斬り", &"sw_charge": "溜め斬り"}

var _tech: StringName = &""
var _tech_t := 0.0
var _tech_hit := false
var tech_velocity := Vector3.ZERO ## player movement while a technique runs

func _try_technique(slot: int) -> void:
	var id := skills.active_in_slot(slot)
	if id == &"":
		reward.emit("技［%d］はまだ覚えていない（Kでスキル）" % slot)
		return
	var cost: float = TECH[id][0]
	if player.stamina.value < cost:
		reward.emit("スタミナが足りない")
		return
	player.stamina.value -= cost
	_tech = id
	_tech_t = 0.0
	_tech_hit = false
	var near := _nearest_monster(AUTO_AIM + (4.0 if id == &"sw_lunge" else 0.0))
	if near:
		var d := near.global_position - player.global_position
		player.face(atan2(-d.x, -d.z))
	tech_velocity = Vector3.ZERO
	match id:
		&"sw_spin":
			player.play_oneshot("Sword_Attack", TECH[id][1])
		&"sw_lunge":
			player.play_oneshot("Sword_Attack", TECH[id][1])
		&"sw_charge":
			player.play_oneshot("Sword_Idle", 0.9)
			_charge_glow(true)
	technique_used.emit(id)

func _tick_technique(delta: float) -> void:
	var spec: Array = TECH[_tech]
	_tech_t += delta
	match _tech:
		&"sw_spin":
			player.model.rotation.y += delta * TAU / 0.45 if _tech_t < 0.45 else 0.0
		&"sw_lunge":
			tech_velocity = player.facing() * LUNGE_SPEED if _tech_t < 0.28 else Vector3.ZERO
		&"sw_charge":
			if _tech_t >= 0.85 and _tech_t - delta < 0.85:
				player.play_oneshot("Sword_Attack", 0.5)
	if not _tech_hit and _tech_t >= spec[2]:
		_tech_hit = true
		if _tech == &"sw_charge":
			_charge_glow(false)
		_area_strike(spec[3], spec[4], spec[5])
	if _tech_t >= spec[1]:
		_tech = &""
		tech_velocity = Vector3.ZERO

## Flat vector from the player to where `m` can be hit (a boss's nearest surface point).
func _to_target(m: Node) -> Vector3:
	var at: Vector3 = m.closest_point(player.global_position) if m.has_method("closest_point") else m.global_position
	var d := at - player.global_position
	d.y = 0.0
	return d

## How far `m`'s body is beyond the player's reach origin.
func _gap(m: Node, d: Vector3) -> float:
	var g: float = d.length() - (0.0 if m.has_method("closest_point") else m.radius())
	if player.sea_neutral: # 4-7: swimming, a foe far above or below is out of reach
		g += maxf(absf((m as Node3D).global_position.y - player.global_position.y) - 1.8, 0.0)
	return g

func _area_strike(reach: float, mult: float, arc: float) -> void:
	var fwd := player.facing()
	for m in get_tree().get_nodes_in_group("monster"):
		if not m.alive():
			continue
		var d := _to_target(m)
		if _gap(m, d) > reach:
			continue
		if arc > -1.0 and d.length() > 0.6 and fwd.dot(d.normalized()) < arc:
			continue
		_hit_monster(m, mult)
	if swing_hook.is_valid():
		swing_hook.call()
	area_struck.emit(player.global_position, reach)

func _charge_glow(on: bool) -> void:
	if _sword_slot == null:
		return
	for mi in _sword_slot.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if on:
			var g := StandardMaterial3D.new()
			g.albedo_color = Color(1.0, 0.85, 0.45)
			g.emission_enabled = true
			g.emission = Color(1.0, 0.7, 0.3)
			g.emission_energy_multiplier = 3.0
			m.material_overlay = g
		else:
			m.material_overlay = null

## Damage with crits from 会心の一撃.
func _hit_monster(m: Node, mult: float) -> void:
	var atk := roundi(attack_power() * mult)
	var dmg := CombatMath.damage(atk, m.spec.defense, CombatMath.roll())
	dmg = maxi(1, roundi(dmg * studies.damage_mult(m.spec.id, m is Boss))) # species stars, guardian lore
	if randf() < skills.bonus(&"crit"):
		dmg *= 2
	m.take_hit(dmg, player.global_position)
	hit_landed.emit(m, dmg)

func _start_attack() -> void:
	_attack_t = 0.0
	_hit_done = false
	var near := _nearest_monster(AUTO_AIM)
	if near:
		var d := near.global_position - player.global_position
		player.face(atan2(-d.x, -d.z))
	player.play_oneshot("Sword_Attack", ATTACK_TIME)

func _start_roll() -> void:
	_roll_t = 0.0
	player.stamina.value -= ROLL_COST
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if input.length() > 0.1:
		roll_dir = Vector3(input.x, 0, input.y).rotated(Vector3.UP, player.camera_yaw).normalized()
	else:
		roll_dir = player.facing()
	player.face(atan2(-roll_dir.x, -roll_dir.z))
	player.play_oneshot("Roll", ROLL_TIME)

func _strike() -> void:
	var fwd := player.facing()
	for m in get_tree().get_nodes_in_group("monster"):
		if not m.alive():
			continue
		var d := _to_target(m)
		if _gap(m, d) > REACH:
			continue
		if d.length() > 0.6 and fwd.dot(d.normalized()) < ARC_DOT:
			continue
		_hit_monster(m, 1.0)
	if swing_hook.is_valid():
		swing_hook.call()

func _nearest_monster(max_d: float) -> Node3D:
	var best: Node3D = null
	var best_d := max_d
	for m in get_tree().get_nodes_in_group("monster"):
		if not m.alive():
			continue
		var d: float = maxf(_gap(m, _to_target(m)), 0.0) if m.has_method("closest_point") else (m.global_position - player.global_position).length()
		if d < best_d:
			best = m
			best_d = d
	return best

## A monster's hit. Returns the damage taken (0 if dodged).
func take_hit(raw_attack: int, from: Vector3) -> int:
	if stats.is_dead() or invulnerable():
		return 0
	var dmg := CombatMath.damage(raw_attack, defense(), CombatMath.roll())
	stats.take(dmg)
	_since_hurt = 0.0
	var push := player.global_position - from
	push.y = 0.0
	player.velocity += push.normalized() * 4.0 + Vector3.UP * 2.0
	hurt.emit(dmg)
	if stats.is_dead():
		_attack_t = -1.0
		_roll_t = -1.0
		player.play_oneshot("Death01", 99.0)
		died.emit()
	else:
		player.play_oneshot("Hit_Chest", 0.4)
	return dmg

## Uses the strongest healing item that isn't wasted, else the strongest one. Returns true if used.
func use_best_heal() -> bool:
	if stats.hp >= stats.max_hp():
		return false
	var missing := stats.max_hp() - stats.hp
	var pick: StringName = &""
	for id in [&"heal_herb", &"forest_elixir"]:
		if inv.count(id) > 0:
			pick = id
			if studies.heal_amount(ItemDB.get_item(id).heal) >= missing:
				break
	if pick == &"":
		reward.emit("回復できる道具がない")
		return false
	return use_item(pick)

func use_item(id: StringName) -> bool:
	var it := ItemDB.get_item(id)
	if it == null or it.kind != &"consumable" or inv.count(id) <= 0:
		return false
	if it.heal > 0:
		if stats.hp >= stats.max_hp():
			return false
		inv.remove(id)
		var amount := studies.heal_amount(it.heal) # 薬草の知識 (生物学)
		stats.heal(amount)
		player.play_oneshot("Interact", 0.5)
		reward.emit("%s を使った　HP +%d" % [it.name, amount])
		return true
	if it.effect == &"return":
		inv.remove(id)
		reward.emit("%s を空にかざした" % it.name)
		get_tree().call_group("world", "return_home")
		return true
	return false

func grant(xp: int, coins: int, drop: StringName) -> void:
	coins = roundi(coins * (1.0 + skills.bonus(&"coin_pct")))
	xp = roundi(xp * (1.0 + skills.bonus(&"xp_pct")))
	inv.coins += coins
	var text := "+%d 晶貨　+%d 経験" % [coins, xp]
	if drop != &"":
		inv.add(drop)
		text += "　%s を手に入れた" % ItemDB.get_item(drop).name
	reward.emit(text)
	var lv := stats.gain_exp(xp)
	if lv > 0:
		reward.emit("レベルが上がった！　Lv %d　スキルポイント +%d（Kで使う）" % [stats.level, lv])
	inv.changed.emit()

func revive() -> void:
	stats.hp = stats.max_hp()
	stats.changed.emit()
	_since_hurt = 99.0
