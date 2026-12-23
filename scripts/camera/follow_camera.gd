class_name FollowCamera
extends Node3D
## Orbit camera on a SpringArm3D (doesn't clip through terrain/trees). Pulls back while sprinting.

const MOUSE_SENS := 0.0025
const PAD_SENS := 2.6
const TOUCH_SENS := 0.006 ## スマホ: 右半分をなぞる1点あたり
const BASE_LENGTH := 4.5
const SPRINT_EXTRA := 0.5
const HEIGHT := 1.6
const RIDE_HEIGHT := 1.0 ## extra while on horseback: the rider sits high
const RIDE_LENGTH := 1.8

@export var target_path: NodePath
var target: Player
var yaw := 0.0
var pitch := -0.25
## 0..1: pulled in to the hero's eyes (looking through the far-seeing tube).
var close_up := 0.0
## Extra arm length and a higher look, for a big fight in an open hall (風鳴りの空殿's guardian).
var extra := 0.0

@onready var arm: SpringArm3D = $SpringArm3D
@onready var cam: Camera3D = $SpringArm3D/Camera3D

func _ready() -> void:
	top_level = true
	target = get_node(target_path)
	arm.spring_length = BASE_LENGTH
	arm.add_excluded_object(target.get_rid())
	cam.far = Quality.camera_far()
	if Mobile.capture_mouse():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= event.relative.x * MOUSE_SENS
		pitch = clampf(pitch - event.relative.y * MOUSE_SENS, -1.2, 0.6)

## スマホ: 右半分を指でなぞった分だけ向きを変える。
func touch_look(rel: Vector2) -> void:
	var yp := touch_turn(yaw, pitch, rel)
	yaw = yp.x
	pitch = yp.y

static func touch_turn(p_yaw: float, p_pitch: float, rel: Vector2) -> Vector2:
	return Vector2(p_yaw - rel.x * TOUCH_SENS, clampf(p_pitch - rel.y * TOUCH_SENS, -1.2, 0.6))

func _process(delta: float) -> void:
	var look := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	var rs := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if rs.length() > 0.2:
		yaw -= rs.x * PAD_SENS * delta
		pitch = clampf(pitch - rs.y * PAD_SENS * delta, -1.2, 0.6)
	var riding := target.riding()
	global_position = global_position.lerp(target.global_position + Vector3.UP * (HEIGHT + (RIDE_HEIGHT if riding else 0.0)), clampf(12.0 * delta, 0, 1))
	rotation = Vector3(pitch + 0.22 * close_up - 0.05 * extra, yaw, 0) # looking out, not at the feet
	var want := BASE_LENGTH + (SPRINT_EXTRA if target.is_sprinting() else 0.0) + (RIDE_LENGTH if riding else 0.0) + extra
	arm.spring_length = lerpf(arm.spring_length, want, clampf(3.0 * delta, 0, 1))
	if close_up > 0.0:
		arm.spring_length = lerpf(arm.spring_length, 0.1, close_up)
	target.camera_yaw = yaw
