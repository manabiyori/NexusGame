class_name Player
extends CharacterBody3D
## Third-person explorer: walk / sprint (stamina) / jump, camera-relative movement.

signal moved(pos: Vector3)

const WALK_SPEED := 4.5
const SPRINT_SPEED := 8.0
const JUMP_VELOCITY := 6.5
const SHALLOW_MULT := 0.6
const MAX_WADE_DEPTH := 1.2
const ACCEL := 12.0
const TURN_SPEED := 10.0

var stamina := Stamina.new()
var safety := PlayerSafety.new()
var gen: TerrainGen
var camera_yaw := 0.0 ## set by FollowCamera
var input_enabled := true

@onready var model: Node3D = $Model
var _anim: AnimationPlayer
var _anim_name := ""
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

func _ready() -> void:
	add_to_group("player")
	floor_max_angle = deg_to_rad(45.0)
	floor_snap_length = 0.6
	_anim = model.find_child("AnimationPlayer", true, false)
	_apply_explorer_look()
	if _anim:
		for n in ["Idle", "Jog_Fwd", "Sprint", "Jump", "Walk"]:
			if _anim.has_animation(n):
				_anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR

func place_at(pos: Vector3) -> void:
	global_position = pos
	safety.record_safe(pos, true)
	velocity = Vector3.ZERO

func _physics_process(delta: float) -> void:
	var input := Vector2.ZERO
	if input_enabled:
		input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var dir := Vector3(input.x, 0, input.y).rotated(Vector3.UP, camera_yaw)
	var wants_sprint := input_enabled and Input.is_action_pressed("sprint") and input.length() > 0.1
	stamina.tick(delta, wants_sprint)
	var sprinting := wants_sprint and stamina.can_sprint()
	var speed := SPRINT_SPEED if sprinting else WALK_SPEED
	if _in_shallow_water():
		speed *= SHALLOW_MULT

	var target := dir * speed
	# Block walking into deep water (but always allow climbing out of it).
	if gen and dir.length() > 0.01:
		var ahead := global_position + dir.normalized() * 0.8
		if blocks_move(gen.height_at(global_position.x, global_position.z), gen.height_at(ahead.x, ahead.z)):
			target = Vector3.ZERO
	velocity.x = lerpf(velocity.x, target.x, clampf(ACCEL * delta, 0, 1))
	velocity.z = lerpf(velocity.z, target.z, clampf(ACCEL * delta, 0, 1))

	if is_on_floor():
		if input_enabled and Input.is_action_just_pressed("jump"):
			velocity.y = JUMP_VELOCITY
	else:
		velocity.y -= _gravity * delta

	move_and_slide()

	global_position = safety.clamp_to_bounds(global_position, TerrainGen.HALF_SIZE)
	if safety.should_respawn(global_position):
		place_at(safety.last_safe + Vector3.UP * 1.0)
	safety.record_safe(global_position, is_on_floor() and not _in_shallow_water())

	var flat := Vector2(velocity.x, velocity.z)
	if flat.length() > 0.3:
		var yaw := atan2(-velocity.x, -velocity.z)
		model.rotation.y = lerp_angle(model.rotation.y, yaw, clampf(TURN_SPEED * delta, 0, 1))
	_update_anim(flat.length(), sprinting)
	moved.emit(global_position)

## True if stepping from ground height `here` to `ahead` would take the player into deep water
## or deeper into it. Moving toward shallower ground is always allowed, so nobody gets stuck.
static func blocks_move(here: float, ahead: float) -> bool:
	var limit := TerrainGen.WATER_LEVEL - MAX_WADE_DEPTH
	return ahead < limit and ahead <= here

func _in_shallow_water() -> bool:
	return global_position.y < TerrainGen.WATER_LEVEL - 0.2

func is_sprinting() -> bool:
	return Input.is_action_pressed("sprint") and stamina.can_sprint() and Vector2(velocity.x, velocity.z).length() > 5.0

func _update_anim(speed: float, sprinting: bool) -> void:
	if _anim == null:
		return
	var want := "Idle"
	if not is_on_floor():
		want = "Jump"
	elif speed > 6.0 and sprinting:
		want = "Sprint"
	elif speed > 2.5:
		want = "Jog_Fwd"
	elif speed > 0.3:
		want = "Walk"
	if want != _anim_name:
		_anim_name = want
		_anim.play(want, 0.2)

## Plays a one-shot animation (e.g. "Interact"), then returns to locomotion.
func play_oneshot(anim: String) -> void:
	if _anim and _anim.has_animation(anim):
		_anim_name = anim
		_anim.play(anim, 0.15)

## Placeholder look until an original character model exists: dark explorer suit.
func _apply_explorer_look() -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.22, 0.27, 0.30)
	mat.roughness = 0.55
	mat.rim_enabled = true
	mat.rim = 0.25
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = mat
