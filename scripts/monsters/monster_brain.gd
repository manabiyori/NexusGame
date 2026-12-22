class_name MonsterBrain
extends RefCounted
## Monster decisions, free of nodes: idle -> chase -> windup -> strike -> recover; return home past the leash.

enum State { IDLE, CHASE, WINDUP, RECOVER, RETURN, DEAD }

var spec: MonsterSpec
var home: Vector3
var state := State.IDLE
var timer := 0.0
## Extra seconds added to each windup, so a group does not strike in perfect unison.
var jitter := 0.0
## How far it notices the hero, as a share of spec.notice (気配を消す: 0.9 / 0.8). Set by Monster.
var notice_scale := 1.0
## 4-7: a swimmer measures in 3D (the hero above or below counts as far).
var three_d := false

func _init(p_spec: MonsterSpec, p_home: Vector3) -> void:
	spec = p_spec
	home = p_home

static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

## Advances one step. Returns &"strike" on the frame an attack lands, otherwise &"".
func update(delta: float, me: Vector3, player: Vector3, player_alive: bool) -> StringName:
	if state == State.DEAD:
		return &""
	var to_player := me.distance_to(player) if three_d else _flat(me, player)
	var from_home := _flat(me, home)
	match state:
		State.IDLE:
			if player_alive and to_player < spec.notice * notice_scale:
				state = State.CHASE
		State.CHASE:
			if not player_alive or from_home > spec.leash:
				state = State.RETURN
			elif to_player <= spec.attack_range:
				state = State.WINDUP
				timer = spec.windup + jitter
		State.WINDUP:
			timer -= delta
			if timer <= 0.0:
				state = State.RECOVER
				timer = spec.recover
				return &"strike"
		State.RECOVER:
			timer -= delta
			if timer <= 0.0:
				state = State.CHASE if player_alive else State.RETURN
		State.RETURN:
			if from_home < 1.5:
				state = State.IDLE
	return &""

## Where the body should walk now, or Vector3.INF to stand still.
func move_target(me: Vector3, player: Vector3) -> Vector3:
	match state:
		State.CHASE:
			if spec.ranged and _flat(me, player) < spec.attack_range * 0.6:
				return me + (me - player).normalized() * 3.0 # keep its distance
			return player
		State.RETURN:
			return home
	return Vector3.INF

func hurt() -> void:
	if state in [State.IDLE, State.RETURN]:
		state = State.CHASE

func die() -> void:
	state = State.DEAD
