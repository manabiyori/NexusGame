class_name Horse
extends CharacterBody3D
## The elder's chestnut horse. Waits (grazing) where it was left, comes at a whistle [H],
## and carries the hero: while ridden the Player drives the movement (see Player.riding())
## and the horse only follows and animates. Never collides with the player or monsters.

const WALK_SPEED := 6.5
const GALLOP_SPEED := 15.0
const JUMP_VELOCITY := 7.0
const COME_SPEED := 12.0 ## running to the player after a whistle
const COME_STOP := 1.2
const FAR_CALL := 90.0 ## further than this, it appears out of sight behind the player first
const SCALE := 0.5
const SADDLE_Y := 1.42 ## top of the saddle above the hooves
const MODEL := "res://assets/animals/horse/horse.glb"
## Recolour of the white model into a chestnut with a pale blaze and socks.
const COLORS := {
	"Main": Color(0.47, 0.27, 0.15), "Hair": Color(0.16, 0.10, 0.07), "Main_Light": Color(0.86, 0.78, 0.66),
	"Muzzle": Color(0.25, 0.17, 0.13), "Hooves": Color(0.2, 0.18, 0.16),
}

var player: Player
var gen: TerrainGen
var rider: Player
var coming := false
var _anim: AnimationPlayer
var _anim_name := ""
var _names := {} ## short name ("Gallop") -> clip name in the file
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _stuck_t := 0.0
var _graze_t := 0.0
var _talk: Interactable
var _shape: CollisionShape3D

func setup(p: Player, g: TerrainGen) -> void:
	player = p
	gen = g

func _ready() -> void:
	add_to_group("horse")
	collision_layer = 0
	collision_mask = 1 # terrain and props only
	floor_max_angle = deg_to_rad(Player.MAX_CLIMB_DEG)
	floor_snap_length = 0.6
	var shape := CollisionShape3D.new()
	_shape = shape
	var cap := CapsuleShape3D.new()
	cap.radius = 0.45
	cap.height = 1.4
	shape.shape = cap
	shape.position.y = 0.75
	add_child(shape)
	var body: Node3D = (load(MODEL) as PackedScene).instantiate()
	body.name = "Model"
	body.scale = Vector3.ONE * SCALE
	add_child(body)
	_recolor(body)
	_saddle(body)
	_anim = body.find_child("AnimationPlayer", true, false)
	for n in _anim.get_animation_list():
		var short := String(n).get_slice("|", String(n).get_slice_count("|") - 1)
		if not _names.has(short) or String(n).contains("|"):
			_names[short] = n
	for s in ["Idle", "Idle_2", "Walk", "Gallop", "Eating", "Idle_Headlow"]:
		if _names.has(s):
			_anim.get_animation(_names[s]).loop_mode = Animation.LOOP_LINEAR
	_talk = Interactable.make("乗る", 2.4, _on_use)
	_talk.position.y = 0.5
	add_child(_talk)
	if player:
		add_collision_exception_with(player) # the player shares layer 1 with the terrain
	_play("Idle")

func _recolor(body: Node) -> void:
	for m in body.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var base := mi.mesh.surface_get_material(i)
			if base is StandardMaterial3D and COLORS.has(base.resource_name):
				var mat := (base as StandardMaterial3D).duplicate() as StandardMaterial3D
				mat.albedo_color = COLORS[base.resource_name]
				mat.roughness = 0.75
				mi.set_surface_override_material(i, mat)

## Leather saddle and blanket on the back, riding with the Torso2 bone.
func _saddle(body: Node) -> void:
	var sk: Skeleton3D = body.find_child("Skeleton3D", true, false)
	var at := BoneAttachment3D.new()
	at.bone_name = "Torso2"
	sk.add_child(at)
	var seat := Node3D.new() # the armature is scaled x100: work in the model's own units
	seat.scale = Vector3.ONE * 0.01
	at.add_child(seat)
	var leather := StandardMaterial3D.new()
	leather.albedo_color = Color(0.32, 0.18, 0.09)
	leather.roughness = 0.6
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = Color(0.55, 0.16, 0.14)
	cloth.roughness = 0.9
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(0.85, 0.68, 0.3)
	gold.metallic = 0.7
	gold.roughness = 0.35
	# seat space: 1 unit = 0.5 m, +X sideways, +Y toward the head, +Z up. The back's top is
	# ~0.34 m (0.68 units) above the bone; the body is ~0.28 m (0.56 units) wide each side.
	_part(seat, _box(Vector3(1.0, 1.0, 0.06)), cloth, Vector3(0, 0, 0.7), Vector3.ZERO) # blanket
	for sx in [-1.0, 1.0]:
		_part(seat, _box(Vector3(0.06, 1.0, 0.5)), cloth, Vector3(0.6 * sx, 0, 0.47), Vector3(0, 0.2 * sx, 0)) # its sides
	_part(seat, _box(Vector3(0.66, 0.72, 0.12)), leather, Vector3(0, 0.02, 0.78), Vector3.ZERO) # seat
	_part(seat, _box(Vector3(0.4, 0.12, 0.26)), leather, Vector3(0, 0.38, 0.9), Vector3(-0.35, 0, 0)) # pommel
	_part(seat, _box(Vector3(0.56, 0.1, 0.22)), leather, Vector3(0, -0.36, 0.9), Vector3(0.35, 0, 0)) # cantle
	for sx in [-1.0, 1.0]:
		_part(seat, _box(Vector3(0.04, 0.07, 0.8)), leather, Vector3(0.66 * sx, 0.1, 0.32), Vector3.ZERO) # stirrup strap
		_part(seat, _box(Vector3(0.18, 0.1, 0.05)), gold, Vector3(0.68 * sx, 0.1, -0.08), Vector3.ZERO) # stirrup

func _box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b

func _part(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi

func _on_use() -> void:
	if rider:
		dismount()
	elif player:
		mount(player)

func mount(p: Player) -> void:
	if p.swimming or p.in_dungeon or not p.is_on_floor():
		return
	rider = p
	coming = false
	p.set_mount(self)
	_talk.action = "降りる"
	_shape.disabled = true

## Puts the rider down beside the horse (or on the spot when `beside` is false, e.g. a warp).
func dismount(beside := true) -> void:
	if rider == null:
		return
	var p := rider
	rider = null
	p.set_mount(null)
	_talk.action = "乗る"
	_shape.disabled = false
	velocity = Vector3.ZERO
	if beside:
		var side := global_transform.basis.x.normalized() * 1.3
		var at := global_position + side
		if gen and gen.height_at(at.x, at.z) > TerrainGen.WATER_LEVEL - Player.MAX_WADE_DEPTH:
			p.global_position = Vector3(at.x, maxf(gen.height_at(at.x, at.z), global_position.y - 0.5) + 0.2, at.z)
	_play("Idle")

## Where a whistled horse pulls up: at the hero's right side, out of the camera's line.
static func come_point(p: Vector3, facing: Vector3) -> Vector3:
	return p + Vector3(-facing.z, 0, facing.x) * 2.2

## Whistle: come to the player. From far away it first appears out of sight behind them.
func call_to(p: Player) -> void:
	if rider:
		return
	var d := p.global_position - global_position
	if Vector2(d.x, d.z).length() > FAR_CALL:
		var back := -p.facing() * 28.0
		var at := p.global_position + back
		if gen:
			if gen.height_at(at.x, at.z) < TerrainGen.WATER_LEVEL:
				at = p.global_position + p.facing().rotated(Vector3.UP, PI * 0.5) * 20.0
			if gen.height_at(at.x, at.z) < TerrainGen.WATER_LEVEL:
				at = p.global_position + Vector3(4, 0, 4)
			at.y = gen.height_at(at.x, at.z) + 0.3
		global_position = at
	coming = true
	_stuck_t = 0.0

func _physics_process(delta: float) -> void:
	if rider:
		_follow_rider(delta)
		return
	var flat := Vector2.ZERO
	if coming and player:
		var d := come_point(player.global_position, player.facing()) - global_position
		d.y = 0
		if d.length() <= COME_STOP:
			coming = false
			rotation.y = lerp_angle(rotation.y, atan2(player.facing().x, player.facing().z), 0.5)
		else:
			var dir := d.normalized()
			flat = Vector2(dir.x, dir.z) * COME_SPEED
			rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), clampf(8.0 * delta, 0, 1))
			_stuck_t += delta
			if get_real_velocity().length() > COME_SPEED * 0.4:
				_stuck_t = 0.0
			if _stuck_t > 1.5: # blocked by a cliff or water: trot round out of sight
				var at := player.global_position - dir * 6.0
				if gen:
					at.y = gen.height_at(at.x, at.z) + 0.3
				global_position = at
				_stuck_t = 0.0
	velocity.x = lerpf(velocity.x, flat.x, clampf(6.0 * delta, 0, 1))
	velocity.z = lerpf(velocity.z, flat.y, clampf(6.0 * delta, 0, 1))
	velocity.y = 0.0 if is_on_floor() else velocity.y - _gravity * delta
	move_and_slide()
	if gen and global_position.y < gen.height_at(global_position.x, global_position.z) - 2.0:
		global_position.y = gen.height_at(global_position.x, global_position.z) + 0.3
	var sp := Vector2(velocity.x, velocity.z).length()
	if sp > 8.0:
		_play("Gallop")
	elif sp > 0.8:
		_play("Walk")
	else:
		_graze_t += delta
		_play("Eating" if fmod(_graze_t, 14.0) > 8.0 else "Idle")

func _follow_rider(_delta: float) -> void:
	global_position = rider.global_position
	rotation.y = rider.model.rotation.y + PI
	velocity = rider.velocity
	var sp := Vector2(rider.velocity.x, rider.velocity.z).length()
	if not rider.is_on_floor() and rider.velocity.y > 0.5:
		_play("Gallop_Jump")
	elif sp > 9.0:
		_play("Gallop")
	elif sp > 0.6:
		_play("Walk")
	else:
		_play("Idle")

func _play(short: String) -> void:
	if short == _anim_name or not _names.has(short):
		return
	_anim_name = short
	_anim.play(_names[short], 0.25)
	_anim.speed_scale = 1.0

func to_dict() -> Dictionary:
	var p := global_position
	return {"pos": [p.x, p.y, p.z], "yaw": rotation.y}

func from_dict(d: Dictionary) -> void:
	var a = d.get("pos")
	if a is Array and a.size() == 3:
		global_position = Vector3(a[0], a[1], a[2])
		if gen:
			global_position.y = maxf(global_position.y, gen.height_at(a[0], a[2]) + 0.1)
	rotation.y = float(d.get("yaw", 0.0))
