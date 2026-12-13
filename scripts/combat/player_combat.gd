class_name PlayerCombat
extends Node
## The player's fighting: sword swing, dodge roll, taking hits, health regen, rewards.

signal died
signal hurt(amount: int)
signal hit_landed(target: Node3D, amount: int)
signal reward(text: String)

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
	return stats.base_attack() + inv.attack_bonus()

func defense() -> int:
	return stats.base_defense() + inv.defense_bonus()

func attacking() -> bool:
	return _attack_t >= 0.0

func rolling() -> bool:
	return _roll_t >= 0.0

func invulnerable() -> bool:
	return rolling() and _roll_t < IFRAMES

func _can_act() -> bool:
	return player.input_enabled and not player.building and not player.swimming and player.is_on_floor() and not stats.is_dead() and not UiState.any_open()

func _physics_process(delta: float) -> void:
	if player == null or stats.is_dead():
		return
	_since_hurt += delta
	if _since_hurt > REGEN_DELAY and stats.hp < stats.max_hp():
		_regen_acc += REGEN_PER_SEC * delta
		if _regen_acc >= 1.0:
			stats.heal(int(_regen_acc))
			_regen_acc -= int(_regen_acc)
	if not attacking() and not rolling() and _can_act():
		if Input.is_action_just_pressed("attack"):
			_start_attack()
		elif Input.is_action_just_pressed("dodge") and player.stamina.value >= ROLL_COST:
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
		var d: Vector3 = m.global_position - player.global_position
		d.y = 0.0
		if d.length() > REACH + m.radius():
			continue
		if d.length() > 0.6 and fwd.dot(d.normalized()) < ARC_DOT:
			continue
		var dmg := CombatMath.damage(attack_power(), m.spec.defense, CombatMath.roll())
		m.take_hit(dmg, player.global_position)
		hit_landed.emit(m, dmg)
	if swing_hook.is_valid():
		swing_hook.call()

func _nearest_monster(max_d: float) -> Node3D:
	var best: Node3D = null
	var best_d := max_d
	for m in get_tree().get_nodes_in_group("monster"):
		if not m.alive():
			continue
		var d: float = (m.global_position - player.global_position).length()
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
			if ItemDB.get_item(id).heal >= missing:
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
		stats.heal(it.heal)
		player.play_oneshot("Interact", 0.5)
		reward.emit("%s を使った　HP +%d" % [it.name, it.heal])
		return true
	if it.effect == &"return":
		inv.remove(id)
		reward.emit("%s を空にかざした" % it.name)
		get_tree().call_group("world", "return_home")
		return true
	return false

func grant(xp: int, coins: int, drop: StringName) -> void:
	inv.coins += coins
	var text := "+%d 晶貨　+%d 経験" % [coins, xp]
	if drop != &"":
		inv.add(drop)
		text += "　%s を手に入れた" % ItemDB.get_item(drop).name
	reward.emit(text)
	var lv := stats.gain_exp(xp)
	if lv > 0:
		reward.emit("レベルが上がった！　Lv %d" % stats.level)
	inv.changed.emit()

func revive() -> void:
	stats.hp = stats.max_hp()
	stats.changed.emit()
	_since_hurt = 99.0
