class_name Stamina
extends RefCounted
## Sprint stamina: drains while sprinting, regenerates after a short delay.
## Once emptied, sprint stays locked until it refills to UNLOCK_AT.

const UNLOCK_AT := 25.0
const SWIM_DRAIN := 4.0 ## per second while swimming calmly (~25 s on a full bar)
const SWIM_FAST_DRAIN := 12.0 ## per second while swimming fast

var max := 100.0
var value := 100.0
var drain_per_sec := 20.0
var regen_per_sec := 15.0
var regen_delay := 1.0
var _idle := 0.0
var _locked := false

func tick(delta: float, sprinting: bool) -> void:
	if sprinting and can_sprint():
		value = maxf(value - drain_per_sec * delta, 0.0)
		_idle = 0.0
		if value <= 0.0:
			_locked = true
		return
	var prev := _idle
	_idle += delta
	var regen_time := maxf(0.0, _idle - maxf(prev, regen_delay))
	value = minf(value + regen_per_sec * regen_time, max)
	if _locked and value >= UNLOCK_AT:
		_locked = false

## Swimming always costs stamina and never regenerates it; `fast` costs more.
func tick_swim(delta: float, fast: bool) -> void:
	value = maxf(value - (SWIM_FAST_DRAIN if fast else SWIM_DRAIN) * delta, 0.0)
	_idle = 0.0
	if value <= 0.0:
		_locked = true

## Spends stamina on an effort (climbing); no regeneration this frame.
func spend(amount: float) -> void:
	value = maxf(value - amount, 0.0)
	_idle = 0.0
	if value <= 0.0:
		_locked = true

func exhausted() -> bool:
	return value <= 0.0

func can_sprint() -> bool:
	return not _locked and value > 0.0

func ratio() -> float:
	return value / max
