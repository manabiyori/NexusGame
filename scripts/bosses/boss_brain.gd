class_name BossBrain
extends RefCounted
## A boss's decisions, free of nodes: sleep -> chase -> windup (telegraph) -> act -> recover,
## cycling through its moves. At half HP it roars once and enters phase two.

enum State { SLEEP, CHASE, WINDUP, ACT, RECOVER, ROAR, DEAD }

const CHASE_MAX := 2.6 ## s of chasing before it attacks from wherever it is
const ROAR_TIME := 1.8
const P2_SPEED := 0.72 ## phase-two telegraphs and rests are this much shorter

var data: Dictionary
var phase := 1
var state := State.SLEEP
var timer := 0.0
var attack: Dictionary = {}
var _seq := 0
var _chase_t := 0.0

func _init(d: Dictionary) -> void:
	data = d

func wake() -> void:
	if state == State.SLEEP:
		_to_chase()

func die() -> void:
	state = State.DEAD

## Call after every hit. Returns true once, on the hit that crosses half HP.
func on_hp(hp: int, max_hp: int) -> bool:
	if phase == 1 and state != State.DEAD and hp * 2 <= max_hp:
		phase = 2
		state = State.ROAR
		timer = ROAR_TIME
		return true
	return false

func pattern() -> Array:
	return data["p1"] if phase == 1 else data["p1"] + data["p2"]

func next_attack() -> Dictionary:
	var p := pattern()
	var a: Dictionary = p[_seq % p.size()]
	_seq += 1
	return a

func windup_of(a: Dictionary) -> float:
	return a.get("windup", 1.0) * (P2_SPEED if phase == 2 else 1.0)

func _to_chase() -> void:
	state = State.CHASE
	_chase_t = 0.0
	attack = next_attack()

## Advances one step; `dist` = flat distance to the player.
## Returns &"windup" when a telegraph starts, &"act" when the move fires, &"roar_end", or &"".
func update(delta: float, dist: float) -> StringName:
	match state:
		State.SLEEP, State.DEAD:
			return &""
		State.CHASE:
			_chase_t += delta
			if dist <= attack.get("range", 4.0) or _chase_t >= CHASE_MAX:
				state = State.WINDUP
				timer = windup_of(attack)
				return &"windup"
		State.WINDUP:
			timer -= delta
			if timer <= 0.0:
				state = State.ACT
				timer = attack.get("act", 0.25)
				return &"act"
		State.ACT:
			timer -= delta
			if timer <= 0.0:
				state = State.RECOVER
				timer = attack.get("recover", 1.0) * (P2_SPEED if phase == 2 else 1.0)
		State.RECOVER:
			timer -= delta
			if timer <= 0.0:
				_to_chase()
		State.ROAR:
			timer -= delta
			if timer <= 0.0:
				_to_chase()
				return &"roar_end"
	return &""

## True while the body should walk toward the player.
func moving() -> bool:
	return state == State.CHASE
