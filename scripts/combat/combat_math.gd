class_name CombatMath
extends RefCounted
## Damage formula shared by the player and monsters.

## `roll` is a small random factor around 1.0 (0.9..1.1 in play).
static func damage(attack: float, defense: float, roll: float) -> int:
	return maxi(1, roundi(attack * roll - defense * 0.5))

static func roll(rng: RandomNumberGenerator = null) -> float:
	return rng.randf_range(0.9, 1.1) if rng else randf_range(0.9, 1.1)
