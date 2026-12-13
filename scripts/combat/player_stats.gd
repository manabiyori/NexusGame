class_name PlayerStats
extends RefCounted
## Level, experience and health. Equipment bonuses live in Inventory.

const BASE_HP := 60
const HP_PER_LEVEL := 12
const BASE_ATTACK := 4
const ATTACK_PER_LEVEL := 2
const DEFENSE_PER_LEVEL := 1
const MAX_LEVEL := 999
const CURVE_KNEE := 60 ## past this level each level costs a fixed amount more

signal changed
signal leveled_up(level: int)

var level := 1
var xp := 0
var hp := BASE_HP
var hp_mult := 1.0 ## from skills (頑丈な体, 守りの極み)

static func exp_to_next(lv: int) -> int:
	if lv <= CURVE_KNEE:
		return roundi(20.0 * pow(lv, 1.5))
	return roundi(20.0 * pow(CURVE_KNEE, 1.5)) + 60 * (lv - CURVE_KNEE)

func max_hp() -> int:
	return roundi((BASE_HP + HP_PER_LEVEL * (level - 1)) * hp_mult)

func base_attack() -> int:
	return BASE_ATTACK + ATTACK_PER_LEVEL * (level - 1)

func base_defense() -> int:
	return DEFENSE_PER_LEVEL * (level - 1)

func is_dead() -> bool:
	return hp <= 0

func take(amount: int) -> void:
	hp = maxi(0, hp - amount)
	changed.emit()

func heal(amount: int) -> void:
	hp = mini(max_hp(), hp + amount)
	changed.emit()

## Adds experience; returns how many levels were gained. Each level-up refills health.
func gain_exp(amount: int) -> int:
	xp += amount
	var gained := 0
	while level < MAX_LEVEL and xp >= exp_to_next(level):
		xp -= exp_to_next(level)
		level += 1
		gained += 1
	if level >= MAX_LEVEL:
		xp = 0
	if gained > 0:
		hp = max_hp()
		leveled_up.emit(level)
	changed.emit()
	return gained

func to_dict() -> Dictionary:
	return {"level": level, "xp": xp, "hp": hp}

func from_dict(d: Dictionary) -> void:
	var lv = d.get("level")
	if (lv is int or lv is float) and lv >= 1:
		level = clampi(int(lv), 1, MAX_LEVEL)
	var e = d.get("xp")
	if (e is int or e is float) and e >= 0:
		xp = int(e)
	hp = max_hp()
	var h = d.get("hp")
	if (h is int or h is float) and h > 0:
		hp = mini(int(h), max_hp())
	changed.emit()
