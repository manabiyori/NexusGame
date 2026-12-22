class_name Breath
extends RefCounted
## 深海領域 (7-3): the breath gauge. It lasts in the light shallows and comes back there, runs down
## in the blue corridor and faster in the dark; bubble pillars give it back, the air domes fill it
## at once. Run dry: slower swimming and 3% of max HP a second, but never below 1 HP.

const MAX := 100.0
const ARMOR_MULT := 1.3
const ARMORS := [&"tidewarden_mail", &"abyssscale_mail"] ## 潮守りの鎧・深鱗の鎧: ×1.3
const USE := {&"A": 0.0, &"B": 0.8, &"C": 1.4, &"H": 0.0} ## per second
const REGEN_A := 25.0
const REGEN_PILLAR := 35.0
const OUT_SPEED := 0.6
const OUT_HP := 0.03
const LOW := 0.25 ## the bar blinks under this share

var value := MAX
var max_value := MAX
var out := false ## run dry (slow, hurting)
var _hurt_t := 0.0

## The gauge's size for the armour worn.
static func max_for(armor: StringName) -> float:
	return MAX * (ARMOR_MULT if armor in ARMORS else 1.0)

func set_armor(armor: StringName) -> void:
	var m := max_for(armor)
	if m != max_value:
		value = value / max_value * m
		max_value = m

func fill() -> void:
	value = max_value
	out = false
	_hurt_t = 0.0

func ratio() -> float:
	return clampf(value / max_value, 0.0, 1.0)

func speed_mult() -> float:
	return OUT_SPEED if out else 1.0

## One step in part `zone`. Returns the HP to take now (never leaving less than 1 of `hp`).
func tick(delta: float, zone: StringName, in_pillar: bool, in_dome: bool, hp := 0, max_hp := 0) -> int:
	if in_dome:
		fill()
		return 0
	if in_pillar:
		value = minf(value + REGEN_PILLAR * delta, max_value)
	elif zone == &"A":
		value = minf(value + REGEN_A * delta, max_value)
	else:
		value = maxf(value - float(USE.get(zone, 0.0)) * delta, 0.0)
	out = value <= 0.0
	if not out:
		_hurt_t = 0.0
		return 0
	_hurt_t += delta
	var dmg := 0
	while _hurt_t >= 1.0:
		_hurt_t -= 1.0
		dmg += hurt(hp - dmg, max_hp)
	return dmg

## The HP lost in one breathless second: 3% of max (at least 1), never below 1 HP left.
static func hurt(hp: int, max_hp: int) -> int:
	return clampi(maxi(1, roundi(max_hp * OUT_HP)), 0, maxi(hp - 1, 0))
