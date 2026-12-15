class_name EcoRules
extends RefCounted
## How a region's numbers change one monster (4-4): size, strength, rewards, senses, its name and
## form. Applied once when a camp appears; dungeon monsters never pass through here.

static func form_of(vv: float, m: float, nushi: bool) -> StringName:
	if nushi:
		return &"nushi"
	if vv >= EcoData.FORM_AT - 0.0001:
		return &"big"
	if vv <= -EcoData.FORM_AT + 0.0001:
		return &"small"
	if m >= EcoData.FORM_AT - 0.0001:
		return &"tame"
	return &"base"

static func prefix_of(vv: float, m: float, nushi: bool) -> String:
	var s := ""
	if nushi:
		return "主・"
	if vv >= EcoData.FORM_AT - 0.0001:
		s += "大・"
	elif vv <= -EcoData.FORM_AT + 0.0001:
		s += "小・"
	if m >= EcoData.FORM_AT - 0.0001:
		s += "なれ・"
	return s

## 「大・なれ・苔玉」
static func label(spec: MonsterSpec) -> String:
	return spec.prefix + spec.name

static func _r(x: float) -> int:
	return maxi(roundi(x), 1)

## Changes `spec` (and returns it). vv: the build after the ring cap; m: used to people;
## phase: the season (0..3); nushi: this one is the region's 主.
static func apply(spec: MonsterSpec, vv: float, m: float, phase: int, nushi := false) -> MonsterSpec:
	vv = clampf(vv, -1.0, 1.0)
	m = clampf(m, 0.0, 1.0)
	spec.vv = vv
	spec.m = m
	var k := 1.0 + 0.20 * vv
	if vv != 0.0:
		spec.hp = _r(spec.hp * k)
		spec.attack = _r(spec.attack * k)
	if vv > 0.0:
		spec.scale *= 1.0 + 0.25 * vv
		spec.xp = _r(spec.xp * (1.0 + 0.30 * vv))
		spec.coins = Vector2i(_r(spec.coins.x * (1.0 + 0.30 * vv)), _r(spec.coins.y * (1.0 + 0.30 * vv)))
		spec.drop_chance += 0.10 * vv
	elif vv < 0.0:
		spec.scale *= 1.0 + 0.15 * vv
		spec.drop_chance += 0.08 * vv
		spec.speed *= 1.0 - 0.15 * vv
		spec.notice *= 1.0 - 0.20 * vv
	if m > 0.0:
		spec.notice *= 1.0 - 0.30 * m
		spec.windup *= 1.0 + 0.30 * m
	var ph := posmod(phase, 4)
	if EcoData.SEASON_SPECIES[ph] == spec.id:
		spec.drop_chance += EcoData.IN_SEASON_DROP
	elif EcoData.SEASON_SPECIES[ph] == &"":
		spec.notice *= EcoData.QUIET_NOTICE
	if nushi:
		spec.nushi = true
		spec.hp = _r(spec.hp * EcoData.NUSHI_HP)
		spec.attack = _r(spec.attack * EcoData.NUSHI_ATK)
		spec.scale *= EcoData.NUSHI_SCALE
		spec.xp *= EcoData.NUSHI_REWARD
		spec.coins *= EcoData.NUSHI_REWARD
	if vv != 0.0 or m > 0.0 or nushi or EcoData.SEASON_SPECIES[ph] == spec.id:
		spec.drop_chance = clampf(spec.drop_chance, 0.05, 0.9)
	spec.form = form_of(vv, m, nushi)
	spec.prefix = prefix_of(vv, m, nushi)
	return spec

## How many of a camp of `c` appear when the region's number is `p` (roll: 0..1).
static func camp_count(c: int, p: float, roll: float) -> int:
	var x := c * p
	var n := int(x) + (1 if roll < x - int(x) else 0)
	return mini(n, 3)

## Where a 主 may appear: outside the gentle ring around the village and not in the first ring.
static func nushi_allowed(pos: Vector3, tier: int) -> bool:
	return tier >= 2 and Vector2(pos.x, pos.z).length() >= MonsterSpawner.GENTLE_RADIUS

## What a calmed monster carries into the pen (4-3 `traits`). {} for one not from the ecosystem.
static func traits(spec: MonsterSpec) -> Dictionary:
	if spec.region < 0:
		return {}
	return {"v": snappedf(spec.vv, 0.01), "m": snappedf(spec.m, 0.01), "reg": spec.region,
		"form": String(spec.form), "nushi": spec.nushi, "scale": snappedf(spec.scale, 0.01)}

## The looks a monster or a kept creature gets ({} = the usual looks).
static func look(traits: Dictionary) -> Dictionary:
	if traits.is_empty():
		return {}
	return {"v": float(traits.get("v", 0.0)), "m": float(traits.get("m", 0.0)), "nushi": traits.get("nushi", false) == true}
