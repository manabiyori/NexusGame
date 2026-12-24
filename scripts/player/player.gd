class_name Player
extends CharacterBody3D
## Third-person explorer: walk / sprint (stamina) / jump / swim, camera-relative movement.

signal moved(pos: Vector3)
signal cloud_stepped ## 雲踏み: a step on a cloud in the air

const WALK_SPEED := 4.5
const SPRINT_SPEED := 8.0
const JUMP_VELOCITY := 6.5
const SHALLOW_MULT := 0.6
const MAX_WADE_DEPTH := 1.2
const MAX_CLIMB_DEG := 60.0 ## steeper ground acts as a wall
const SWIM_SPEED := 2.8
const SWIM_FAST_SPEED := 4.5
## Feet height while floating: head and shoulders stay above the surface. Just below the
## deepest wadeable ground, so reaching a bank puts the player back on their feet.
const SWIM_FEET_Y := TerrainGen.WATER_LEVEL - MAX_WADE_DEPTH - 0.15
const SWIM_FLOAT_K := 4.0
## The forward stroke lies flat, lower than the upright tread: lift the model so the back
## breaks the surface. Visual only; the body's collision stays at SWIM_FEET_Y.
const SWIM_STROKE_LIFT := 0.6
const SWIM_POSE_VY := 1.0 ## m/s up or down before the swimmer's pose turns to rising / diving
const SWIM_PITCH_UP := 0.55 ## rad: head up, rising while swimming on
const SWIM_PITCH_DOWN := 0.6 ## rad: head down, diving while swimming on
const SWIM_PITCH_DIVE := 1.2 ## rad: head first, diving straight down
const SWIM_TILT_EASE := 5.0
const SWIM_PIVOT_Y := 0.9 ## the body tilts about its middle
const ACCEL := 12.0
const TURN_SPEED := 10.0
# Powers from the dungeon guardians (see Powers)
const CLIMB_SPEED := 3.2
const CLIMB_DRAIN := 12.0 ## stamina per second while climbing (根渡り)
const GLIDE_FALL := 1.8 ## max sink speed while gliding (風乗り)
const GLIDE_SPEED := 7.5
const DIVE_SPEED := 3.5 ## 水息
const RIDE_LIFT := 1.14 ## model raise so the seated hero's hips rest on the saddle (Horse.SADDLE_Y)
const RIDE_SEAT_Z := -0.32 ## the seated pose puts the hips behind the feet: centre them on the saddle
const RIDE_TURN := 5.0

var stamina := Stamina.new()
var safety := PlayerSafety.new()
var gen: TerrainGen
var camera_yaw := 0.0 ## set by FollowCamera
var input_enabled := true
var swimming := false
var combat: PlayerCombat
var in_dungeon := false ## inside a dungeon (far outside the map): no map bounds, no water
var building := false ## build mode: the attack button places pieces instead of swinging
var climbing := false
var gliding := false
var diving := false
var _air_jumps := 0
var speed_mult := 1.0 ## slowed while looking through the far-seeing tube
var mount: Horse ## the horse being ridden, or null
# --- the far realms (4-5〜4-7). 0 / INF / false keep everything as before. ---
var realm := &"" ## the realm the hero is in (&"" on the map and in dungeons)
var wind_lift := 0.0 ## m/s: a rising wind lifts the hero toward this while in the air
var glide_boost_t := 0.0 ## s left of faster gliding after a wind ring
var sea_surface := INF ## 4-6/4-7: a realm's water surface (world y); INF = the map's water
var sea_neutral := false ## 4-7: no floating up or sinking in deep water
var sea_push := Vector3.ZERO ## 4-7: a current's push (m/s) while swimming
var swim_mult := 1.0 ## 4-7: out of breath swims slower (Breath.speed_mult)
## 4-7: in the deep sea the feet stay this far under the surface (the head stays under).
const SEA_CEIL := 2.2
const SEA_SETTLE := 8.0 ## m/s² the up/down speed eases back to still
const GLIDE_BOOST := 1.5
const CLOUD_STEP_MULT := 1.25 ## 雲踏み: the step in the air (once until the feet touch ground)
const CREEP_STOP := 0.05 ## standing still on a gentle slope: no creeping down it
var _cloud_used := false

@onready var model: Node3D = $Model
var hero: HeroModel
var _anim: AnimationPlayer
var _anim_name := ""
var _tilt_y := 0.0 ## the model's height offset from the last swim tilt
var _oneshot_left := 0.0 ## seconds a one-shot animation still owns the model
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

func _ready() -> void:
	add_to_group("player")
	collision_mask = 1 | 2 | DungeonFloor.GLASS_LAYER # terrain/props, monsters, the sky halls' glass
	floor_max_angle = deg_to_rad(MAX_CLIMB_DEG)
	floor_snap_length = 0.6
	if not defer_body:
		build_body()

## 世界をつくる場面では、最初の画面を出してから作る（World が呼ぶ）。
var defer_body := false

## 人形と戦いの準備。
func build_body() -> void:
	if hero:
		return
	hero = HeroModel.new()
	hero.name = "Hero"
	hero.rotation_degrees.y = 180.0 # the base character faces +Z; the player faces -Z
	model.add_child(hero)
	hero.build(HeroLook.new())
	_bind_anim()
	combat = PlayerCombat.new()
	combat.name = "Combat"
	add_child(combat)
	combat.setup(self)
	combat.inv.changed.connect(refresh_outfit)
	refresh_outfit()

## Rebuilds the body for a new look (character creation / loading a save).
func apply_look(l: HeroLook) -> void:
	hero.build(l)
	_bind_anim()
	combat.attach_sword()
	refresh_outfit()

func refresh_outfit() -> void:
	var a: StringName = combat.inv.armor
	var sx: StringName = hero.look.sex
	hero.set_outfit(OutfitDb.parts(sx, a), OutfitDb.tint(a), OutfitDb.skin(sx, a))

func _bind_anim() -> void:
	_anim = hero.anim
	_anim_name = ""

func riding() -> bool:
	return mount != null

## Called by the horse when the hero gets on (h) or off (null).
func set_mount(h: Horse) -> void:
	mount = h
	velocity = Vector3.ZERO
	_anim_name = ""
	_oneshot_left = 0.0
	model.position = Vector3(0, RIDE_LIFT, 0) if h else Vector3.ZERO
	hero.position = Vector3(0, 0, RIDE_SEAT_Z) if h else Vector3.ZERO
	hero.set_riding(h != null)
	combat.show_sword(h == null)

func place_at(pos: Vector3) -> void:
	if mount: # a warp (death, return feather, dungeon) leaves the horse where it stands
		mount.dismount(false)
	global_position = pos
	safety.record_safe(pos, true)
	velocity = Vector3.ZERO

func _physics_process(delta: float) -> void:
	var input := Vector2.ZERO
	var dead := combat != null and combat.stats.is_dead()
	if input_enabled and not dead:
		input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var dir := Vector3(input.x, 0, input.y).rotated(Vector3.UP, camera_yaw)
	var wants_sprint := input_enabled and Input.is_action_pressed("sprint") and input.length() > 0.1
	if sea_surface != INF: # a realm's water (the basin of 忘却都市)
		swimming = realm_swims(global_position.y, sea_surface)
	else:
		swimming = gen != null and not in_dungeon and swim_state(gen.height_at(global_position.x, global_position.z), global_position.y)
	var sprinting := false
	var speed := WALK_SPEED
	var breath := _has(&"water_breath")
	if mount and swimming: # the horse won't swim: the hero slides off, it turns back to the bank
		var h := mount
		h.dismount(false)
		h.global_position = safety.last_safe + Vector3.UP * 0.2
	if mount:
		stamina.tick(delta, false)
		sprinting = wants_sprint
		speed = Horse.GALLOP_SPEED if sprinting else Horse.WALK_SPEED
		if _in_shallow_water():
			speed *= 0.75
	elif swimming:
		var fast := wants_sprint and (breath or not stamina.exhausted())
		if breath:
			stamina.tick(delta, false)
		else:
			stamina.tick_swim(delta, fast)
		speed = (SWIM_FAST_SPEED if fast else SWIM_SPEED) * (1.0 + (combat.skills.bonus(&"swim_pct") if combat else 0.0))
		if sea_neutral:
			speed *= swim_mult
	else:
		stamina.tick(delta, wants_sprint)
		sprinting = wants_sprint and stamina.can_sprint()
		speed = SPRINT_SPEED if sprinting else WALK_SPEED
		if _in_shallow_water():
			speed *= SHALLOW_MULT

	var target := dir * speed * speed_mult
	if combat and combat.rolling():
		target = combat.roll_dir * PlayerCombat.ROLL_SPEED
	elif combat and combat.using_technique():
		target = combat.tech_velocity
	elif combat and combat.attacking():
		target *= 0.2
	if swimming and sea_neutral:
		target += sea_push
	velocity.x = lerpf(velocity.x, target.x, clampf(ACCEL * delta, 0, 1))
	velocity.z = lerpf(velocity.z, target.z, clampf(ACCEL * delta, 0, 1))

	var can_input := input_enabled and not dead and not UiState.any_open()
	diving = false
	gliding = false
	if swimming and sea_neutral:
		# 4-7: hanging in deep water — [Space] up, [roll] down, otherwise still; never out of it
		velocity.y = move_toward(velocity.y, 0.0, SEA_SETTLE * delta)
		if can_input and Input.is_action_pressed("dodge"):
			diving = true
			velocity.y = -DIVE_SPEED
		elif can_input and Input.is_action_pressed("jump"):
			velocity.y = DIVE_SPEED
		if global_position.y >= sea_surface - SEA_CEIL and velocity.y > 0.0:
			velocity.y = 0.0
	elif swimming:
		var surface := sea_surface if sea_surface != INF else TerrainGen.WATER_LEVEL
		velocity.y = swim_velocity_y(global_position.y, surface)
		if breath and can_input:
			if Input.is_action_pressed("dodge"):
				diving = true
				velocity.y = -DIVE_SPEED
			elif Input.is_action_pressed("jump") and global_position.y < SWIM_FEET_Y + (surface - TerrainGen.WATER_LEVEL) - 0.3:
				velocity.y = DIVE_SPEED
	elif climbing:
		velocity.y = CLIMB_SPEED
	elif is_on_floor():
		_air_jumps = 0
		_cloud_used = false
		if can_input and Input.is_action_just_pressed("jump"):
			velocity.y = Horse.JUMP_VELOCITY if mount else JUMP_VELOCITY
	else:
		velocity.y -= _gravity * delta
		if wind_lift > 0.0:
			velocity.y = move_toward(velocity.y, wind_lift, 40.0 * delta)
		var tap := can_input and not mount and Input.is_action_just_pressed("jump")
		if tap and cloud_step_ready(_has(&"cloud_step"), _has(&"wind_ride"), _air_jumps, _cloud_used):
			_cloud_used = true
			velocity.y = JUMP_VELOCITY * CLOUD_STEP_MULT
			Burst.spawn(get_parent(), global_position + Vector3.UP * 0.1, Color(0.97, 0.98, 1.0), 34)
			cloud_stepped.emit()
		elif can_input and _has(&"wind_ride") and not mount:
			if Input.is_action_just_pressed("jump") and _air_jumps < 1:
				_air_jumps += 1
				velocity.y = JUMP_VELOCITY * 1.15
				Burst.spawn(get_parent(), global_position + Vector3.UP * 0.3, Color(0.75, 0.9, 1.0), 18)
			elif Input.is_action_pressed("jump") and velocity.y < 0.0:
				gliding = true
				velocity.y = maxf(velocity.y, -GLIDE_FALL)
				var g := dir * GLIDE_SPEED * (GLIDE_BOOST if glide_boost_t > 0.0 else 1.0)
				velocity.x = lerpf(velocity.x, g.x, clampf(3.0 * delta, 0, 1))
				velocity.z = lerpf(velocity.z, g.z, clampf(3.0 * delta, 0, 1))

	glide_boost_t = maxf(glide_boost_t - delta, 0.0)
	var was_climbing := climbing
	var idle := is_on_floor() and target.length() < 0.01 and Vector2(velocity.x, velocity.z).length() < CREEP_STOP and not swimming
	var stood := global_position
	move_and_slide()
	if idle and is_on_floor() and Vector2(global_position.x - stood.x, global_position.z - stood.z).length() < CREEP_STOP * 0.1:
		global_position.x = stood.x # the body is nudged down the slope each frame: keep it still
		global_position.z = stood.z
	if swimming and sea_neutral and global_position.y > sea_surface - SEA_CEIL:
		global_position.y = sea_surface - SEA_CEIL
	climbing = false if mount else _climb_check(dir, can_input, swimming, delta)
	if was_climbing and not climbing and can_input and dir.length() > 0.1 and not is_on_floor() and not stamina.exhausted():
		velocity = dir * 3.5 + Vector3.UP * 4.5 # pull up over the lip

	if not in_dungeon:
		global_position = safety.clamp_to_bounds(global_position, TerrainGen.HALF_SIZE)
	if safety.should_respawn(global_position):
		place_at(safety.last_safe + Vector3.UP * 1.0)
	elif swimming and stamina.exhausted() and sea_surface == INF:
		# Out of strength in deep water: back to the last dry ground the player stood on, or the
		# nearest shore when there is none (e.g. a game saved mid-swim).
		var back := safety.last_safe
		if gen.height_at(back.x, back.z) < TerrainGen.WATER_LEVEL:
			back = nearest_dry(gen, global_position)
		place_at(back + Vector3.UP * 1.0)
	safety.record_safe(global_position, is_on_floor() and not _in_shallow_water())

	var flat := Vector2(velocity.x, velocity.z)
	_oneshot_left -= delta
	if not climbing and flat.length() > 0.3 and not (combat and (combat.attacking() or combat.rolling() or combat.using_technique())) and not dead:
		var yaw := atan2(-velocity.x, -velocity.z)
		model.rotation.y = lerp_angle(model.rotation.y, yaw, clampf((RIDE_TURN if mount else TURN_SPEED) * delta, 0, 1))
	var lift := RIDE_LIFT if mount else (SWIM_STROKE_LIFT if swimming and flat.length() > 0.5 else 0.0)
	model.position.y = lift if mount else move_toward(model.position.y - _tilt_y, lift, delta * 2.0)
	_tilt_y = 0.0
	if not mount and (swimming or model.rotation.x != 0.0):
		var y0 := model.position.y
		var pitch: float = swim_pose(flat.length(), velocity.y)[2] if swimming and not climbing and not dead else 0.0
		_swim_tilt(pitch, delta)
		if absf(model.rotation.x) < 0.002 and not swimming:
			model.rotation.x = 0.0
			model.position.x = 0.0
			model.position.z = 0.0
			model.position.y = y0
		_tilt_y = model.position.y - y0
	elif mount and model.rotation.x != 0.0:
		model.rotation.x = 0.0
	_update_anim(flat.length(), sprinting)
	moved.emit(global_position)

func _has(power: StringName) -> bool:
	return combat != null and combat.powers.has(power)

## 根渡り: pushing into a wall too steep to walk climbs it while stamina lasts.
func _climb_check(dir: Vector3, can_input: bool, swim: bool, delta: float) -> bool:
	if not _has(&"root_climb") or not can_input or swim or dir.length() < 0.3 or stamina.exhausted():
		return false
	if building or (combat and (combat.attacking() or combat.rolling())):
		return false
	for i in get_slide_collision_count():
		var n := get_slide_collision(i).get_normal()
		if n.y < 0.5 and n.y > -0.3 and dir.normalized().dot(Vector3(-n.x, 0, -n.z).normalized()) > 0.5:
			stamina.spend(CLIMB_DRAIN * delta)
			velocity.x = -n.x * 1.0
			velocity.z = -n.z * 1.0
			model.rotation.y = atan2(n.x, n.z)
			return true
	return false

## True if the player swims: the ground under them is too deep to stand on and their body
## is already in the water (a jump or fall from a bank swims only once it reaches the water).
static func swim_state(ground: float, feet_y: float) -> bool:
	return ground < TerrainGen.WATER_LEVEL - MAX_WADE_DEPTH and feet_y < SWIM_FEET_Y + 0.6

## In a realm's water whose surface is at `surface` (INF: none), feet at `feet_y`.
static func realm_swims(feet_y: float, surface: float) -> bool:
	return surface != INF and feet_y < surface - 0.3

## Closest walkable dry ground to `p` (searching outward in rings), standing on the surface.
static func nearest_dry(g: TerrainGen, p: Vector3) -> Vector3:
	for r in range(0, 300, 2):
		var steps := maxi(1, r * 2)
		for i in steps:
			var a := TAU * i / steps
			var x := p.x + cos(a) * r
			var z := p.z + sin(a) * r
			if g.height_at(x, z) >= TerrainGen.WATER_LEVEL and g.slope_deg_at(x, z) < 40.0:
				return Vector3(x, g.height_at(x, z), z)
	return Vector3(TerrainGen.SPAWN_POS.x, g.height_at(TerrainGen.SPAWN_POS.x, TerrainGen.SPAWN_POS.z), TerrainGen.SPAWN_POS.z)

## Vertical speed that eases a swimmer to the floating level (rises from a dive, settles after a jump in).
## `surface`: the water's height (a realm's sea; the map's water by default).
static func swim_velocity_y(feet_y: float, surface := TerrainGen.WATER_LEVEL) -> float:
	var float_y := SWIM_FEET_Y + (surface - TerrainGen.WATER_LEVEL)
	return clampf((float_y - feet_y) * SWIM_FLOAT_K, -4.0, 3.0)

func _in_shallow_water() -> bool:
	return not in_dungeon and global_position.y < TerrainGen.WATER_LEVEL - 0.2

func is_sprinting() -> bool:
	if mount:
		return Vector2(velocity.x, velocity.z).length() > 9.0
	return Input.is_action_pressed("sprint") and stamina.can_sprint() and Vector2(velocity.x, velocity.z).length() > 5.0

## 4-7: the swimmer's pose from its level speed and its up/down speed: [animation, play speed,
## pitch (rad, + = head up)]. Still: treading water; up: kicking harder (head up when also moving
## on); down: head first (straight down when not moving on).
static func swim_pose(flat_speed: float, vy: float) -> Array:
	var moving := flat_speed > 0.5
	if vy > SWIM_POSE_VY:
		return ["Swim_Fwd", 1.2, SWIM_PITCH_UP] if moving else ["Swim_Tread", 1.6, 0.0]
	if vy < -SWIM_POSE_VY:
		return ["Swim_Fwd", 1.2, -SWIM_PITCH_DOWN] if moving else ["Swim_Fwd", 1.0, -SWIM_PITCH_DIVE]
	return ["Swim_Fwd", 1.0, 0.0] if moving else ["Swim_Tread", 1.0, 0.0]

## Tilts the body about its middle (not its feet) to `pitch`, easing.
func _swim_tilt(pitch: float, delta: float) -> void:
	model.rotation.x = lerp_angle(model.rotation.x, pitch, clampf(SWIM_TILT_EASE * delta, 0, 1))
	var piv := Vector3(0, SWIM_PIVOT_Y, 0)
	var off := piv - model.basis * piv
	model.position.x = off.x
	model.position.z = off.z
	model.position.y += off.y

func _update_anim(speed: float, sprinting: bool) -> void:
	if _anim == null:
		return
	if not swimming and _anim.speed_scale != 1.0:
		_anim.speed_scale = 1.0
	if _oneshot_left > 0.0:
		return
	var want := "Idle"
	if mount:
		want = "Driving"
	elif climbing:
		want = "Push"
	elif swimming:
		var pose := swim_pose(speed, velocity.y)
		want = pose[0]
		_anim.speed_scale = pose[1]
	elif not is_on_floor():
		want = "Jump"
	elif speed > 6.0 and sprinting:
		want = "Sprint"
	elif speed > 2.5:
		want = "Jog_Fwd"
	elif speed > 0.3:
		want = "Walk"
	if want != _anim_name:
		_anim_name = want
		if _anim.has_animation(want):
			_anim.play(want, 0.2)

## Plays a one-shot animation (e.g. "Interact") for `duration` s, then returns to locomotion.
func play_oneshot(anim: String, duration := 0.8) -> void:
	if _anim and _anim.has_animation(anim):
		_anim_name = anim
		_anim.play(anim, 0.1)
		_oneshot_left = duration

## Ends a long one-shot (e.g. the death pose) so locomotion animates again.
func clear_oneshot() -> void:
	_oneshot_left = 0.0

## Turns the model to a yaw at once (0 = facing -Z).
func face(yaw: float) -> void:
	model.rotation.y = yaw

## Horizontal unit vector the model faces.
func facing() -> Vector3:
	return Vector3(-sin(model.rotation.y), 0, -cos(model.rotation.y))


## 雲踏み: a step in the air is ready when the power is held, it is not used since the ground, and
## the double jump of 風乗り (when held) has been used first.
static func cloud_step_ready(has_step: bool, has_wind: bool, air_jumps: int, used: bool) -> bool:
	return has_step and not used and (not has_wind or air_jumps >= 1)
