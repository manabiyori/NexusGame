class_name Monster
extends CharacterBody3D
## One monster in the world: body, brain, health bar, hit reactions, death and rewards.

signal killed(m: Monster)

const GRAVITY := 20.0
## Steepest ground a monster walks up: under the hero's (Player.MAX_CLIMB_DEG 60), so a steep face
## of the terrain (whose triangles are often 50°+) is a refuge, not a ramp. 48, not 45: a rise of
## 44° over a cell has triangles a little steeper, and at 45 monsters stopped at its foot.
const MAX_SLOPE_DEG := 48.0
const FLASH_WINDUP := Color(1.0, 0.45, 0.1)
const FLASH_HIT := Color(1.0, 1.0, 1.0)

var spec: MonsterSpec
var brain: MonsterBrain
var gen: TerrainGen
var hp := 1
var player: Player
var _vis: Dictionary
var _t := 0.0
var _flash := 0.0
var _bar_root: Node3D
var _bar_fill: MeshInstance3D
var _bar_show := 0.0
var _dying := 0.0
var _lunge := Vector3.ZERO
var _appear := 0.0 ## grows in over the first moments
var was_tamed := false ## left by tamed_away() (4-3), not killed
var nushi_noticed := false ## 4-4: the "presence" notice was given
## 4-5: kept on its island (centre, radius); radius < 0 = no fence.
var fence_at := Vector3.ZERO
var fence_r := -1.0
## 4-7: the water's surface (world y) for a swimming species; INF = no water (it walks).
var water_top := INF
## 4-7: air domes it may not swim into [[centre, radius], ...] (world).
var keep_out: Array = []

## True while this one moves through water in 3D (no gravity).
func swimming() -> bool:
	return spec.swim and water_top != INF and global_position.y < water_top

static func create(p_spec: MonsterSpec, p_gen: TerrainGen, home: Vector3, p_player: Player) -> Monster:
	var m := Monster.new()
	m.spec = p_spec
	m.gen = p_gen
	m.player = p_player
	m.brain = MonsterBrain.new(p_spec, home)
	m.hp = p_spec.hp
	m.position = home
	return m

func _ready() -> void:
	add_to_group("monster")
	collision_layer = 2
	collision_mask = 1 | 2 | DungeonFloor.GLASS_LAYER
	floor_max_angle = deg_to_rad(MAX_SLOPE_DEG)
	var look := {} if spec.region < 0 else {"v": spec.vv, "m": spec.m, "nushi": spec.nushi}
	_vis = MonsterVisuals.build(spec.id, spec.tier, look)
	_vis["height"] *= spec.scale # 4-4: big / small bodies (hit size, bar and numbers follow)
	_vis["radius"] *= spec.scale
	add_child(_vis["root"])
	var shape := CapsuleShape3D.new()
	shape.radius = _vis["radius"]
	shape.height = maxf(_vis["height"], shape.radius * 2.0)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position.y = shape.height * 0.5
	add_child(cs)
	_build_bar()
	rotation.y = randf() * TAU
	brain.jitter = randf_range(0.0, 0.7)
	_t = randf() * 10.0

func alive() -> bool:
	return brain.state != MonsterBrain.State.DEAD

func radius() -> float:
	return _vis["radius"]

func _build_bar() -> void:
	_bar_root = Node3D.new()
	_bar_root.position.y = _vis["height"] + 0.45 + (0.55 if spec.nushi else 0.0) # above the 主's crown
	add_child(_bar_root)
	var bg := _bar_quad(Color(0, 0, 0, 0.6), Vector2(1.0, 0.11))
	_bar_root.add_child(bg)
	_bar_fill = _bar_quad(Color(0.9, 0.25, 0.2), Vector2(0.96, 0.07))
	_bar_fill.position.z = 0.001
	_bar_root.add_child(_bar_fill)
	var name_label := Label3D.new()
	name_label.text = "%s%s" % [EcoRules.label(spec), "" if spec.tier == 1 else "  ★%d" % spec.tier]
	if spec.nushi:
		name_label.modulate = Color(1.0, 0.82, 0.3)
	name_label.font_size = 56
	name_label.font = UiFont.get_font()
	name_label.pixel_size = 0.005
	name_label.position.y = 0.17
	name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	name_label.outline_size = 10
	name_label.no_depth_test = true
	_bar_root.add_child(name_label)
	_bar_root.visible = false

static func _bar_quad(c: Color, size: Vector2) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = size
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.no_depth_test = true
	m.render_priority = 2 if c.r > 0.5 else 1
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

func _physics_process(delta: float) -> void:
	_t += delta
	if _dying > 0.0:
		_dying -= delta
		var k := clampf(_dying / 0.6, 0.0, 1.0)
		_vis["root"].scale = Vector3.ONE * maxf(k, 0.01) * spec.scale
		if _dying <= 0.0:
			queue_free()
		return
	var p_alive: bool = player != null and not player.combat.stats.is_dead()
	if player:
		brain.notice_scale = player.combat.studies.notice_mult()
	brain.three_d = swimming()
	var event := brain.update(delta, global_position, player.global_position, p_alive)
	if event == &"strike":
		_strike()
	if brain.three_d:
		_swim(delta)
		return
	var target := brain.move_target(global_position, player.global_position)
	var want := Vector3.ZERO
	if target != Vector3.INF:
		var d := target - global_position
		d.y = 0.0
		if d.length() > 0.3:
			want = d.normalized() * spec.speed * (0.6 if brain.state == MonsterBrain.State.RETURN else 1.0)
			# Monsters do not swim: stop at deep water.
			var ahead := global_position + d.normalized() * 1.0
			if gen and gen.height_at(ahead.x, ahead.z) < TerrainGen.WATER_LEVEL - 0.4:
				want = Vector3.ZERO
	if brain.state == MonsterBrain.State.WINDUP:
		want = Vector3.ZERO
		_face(player.global_position, delta * 8.0)
	elif want.length() > 0.1:
		_face(global_position + want, delta * 6.0)
	want += _lunge
	_lunge = _lunge.move_toward(Vector3.ZERO, delta * 30.0)
	velocity.x = lerpf(velocity.x, want.x, clampf(8.0 * delta, 0, 1))
	velocity.z = lerpf(velocity.z, want.z, clampf(8.0 * delta, 0, 1))
	var was_on_floor := is_on_floor()
	velocity.y = 0.0 if was_on_floor else velocity.y - GRAVITY * delta
	velocity = no_climb(velocity, was_on_floor, is_on_wall(), get_wall_normal())
	var y0 := global_position.y
	var vy := velocity.y
	move_and_slide()
	global_position.y = keep_height(y0, global_position.y, vy, was_on_floor, is_on_floor())
	if fence_r > 0.0:
		var off := Vector2(global_position.x - fence_at.x, global_position.z - fence_at.z)
		if off.length() > fence_r:
			off = off.normalized() * fence_r
			global_position.x = fence_at.x + off.x
			global_position.z = fence_at.z + off.y
			_lunge = Vector3.ZERO
	if gen and global_position.y < gen.height_at(global_position.x, global_position.z) - 2.0:
		global_position.y = gen.height_at(global_position.x, global_position.z) + 0.5 # fell through: put back
	_appear = minf(_appear + delta * 1.5, 1.0)
	_vis["root"].scale = Vector3.ONE * ease(_appear, 0.4) * spec.scale
	_animate(delta, Vector2(velocity.x, velocity.z).length())
	_update_bar(delta)

## Walls and steep cliffs are not climbed: off the floor and against a wall, the part of `v`
## that pushes into the wall is taken out (move_and_slide would turn it into a climb).
static func no_climb(v: Vector3, on_floor: bool, on_wall: bool, wall_n: Vector3) -> Vector3:
	if on_floor or not on_wall:
		return v
	var n := Vector3(wall_n.x, 0.0, wall_n.z)
	if n.length() < 0.01:
		return v
	n = n.normalized()
	var into := v.dot(n)
	if into < 0.0:
		v -= n * into
	return v

## The height after move_and_slide: a body that was not rising and is not standing on a floor
## (before or after the move) may not go up, so sliding along a steep face cannot lift it.
static func keep_height(y_before: float, y_after: float, vy: float, was_on_floor: bool, on_floor: bool) -> float:
	if vy <= 0.0 and y_after > y_before and (not was_on_floor or not on_floor):
		return y_before
	return y_after

## 4-7: `p` moved out of every air dome in `ko` ([[centre, radius], ...]) to just past its edge.
static func push_out(p: Vector3, ko: Array) -> Vector3:
	for k in ko:
		var c: Vector3 = k[0]
		var r: float = float(k[1]) + 0.8
		var off := p - c
		if off.length() < r:
			p = c + (off.normalized() if off.length() > 0.01 else Vector3.UP) * r
	return p

## 4-7: a swimmer's place kept inside its fence (`fence_r` 0: none), then out of the air domes:
## the domes come last, so a fence that reaches into one can never hold it there.
static func swim_bounds(p: Vector3, fence_at: Vector3, fence_r: float, ko: Array) -> Vector3:
	if fence_r > 0.0:
		var off := Vector2(p.x - fence_at.x, p.z - fence_at.z)
		if off.length() > fence_r:
			off = off.normalized() * fence_r
			p.x = fence_at.x + off.x
			p.z = fence_at.z + off.y
	return push_out(p, ko)

## 4-7: through the water in 3D toward the hero's chest (or home), hovering when idle; never above
## the surface, never into an air dome, kept inside its fence.
func _swim(delta: float) -> void:
	var target := brain.move_target(global_position, player.global_position + Vector3.UP * 0.6)
	var want := Vector3.ZERO
	if target != Vector3.INF:
		var d := target - global_position
		if d.length() > 0.4:
			want = d.normalized() * spec.speed * (0.6 if brain.state == MonsterBrain.State.RETURN else 1.0)
	else:
		want.y = sin(_t * 0.9) * 0.25 # idle: a slow bob in place
	if brain.state == MonsterBrain.State.WINDUP:
		want = Vector3.ZERO
		_face(player.global_position, delta * 8.0)
	elif Vector2(want.x, want.z).length() > 0.1:
		_face(global_position + want, delta * 6.0)
	want += _lunge
	_lunge = _lunge.move_toward(Vector3.ZERO, delta * 30.0)
	velocity = velocity.lerp(want, clampf(6.0 * delta, 0, 1))
	move_and_slide()
	global_position.y = minf(global_position.y, water_top - 1.0)
	var bounded := swim_bounds(global_position, fence_at, fence_r, keep_out)
	if not bounded.is_equal_approx(global_position):
		global_position = bounded
		_lunge = Vector3.ZERO
	_appear = minf(_appear + delta * 1.5, 1.0)
	_vis["root"].scale = Vector3.ONE * ease(_appear, 0.4) * spec.scale
	_animate(delta, velocity.length())
	_update_bar(delta)

func _face(at: Vector3, k: float) -> void:
	var d := at - global_position
	if Vector2(d.x, d.z).length() < 0.05:
		return
	rotation.y = lerp_angle(rotation.y, atan2(-d.x, -d.z), clampf(k, 0, 1))

func _strike() -> void:
	if spec.ranged:
		var from: Vector3 = global_position + Vector3.UP * (_vis["height"] - 0.2)
		var shot := SporeShot.create(from, player.global_position + Vector3.UP * 1.0, spec.attack, player, spec.shot_color)
		get_parent().add_child(shot)
		return
	if spec.charge:
		var d := player.global_position + Vector3.UP * 0.6 - global_position
		if not brain.three_d:
			d.y = 0.0
		_lunge = d.normalized() * 14.0
	var reach := spec.attack_range + 0.9 + (1.5 if spec.charge else 0.0)
	if global_position.distance_to(player.global_position) <= reach:
		player.combat.take_hit(spec.attack, global_position)

func take_hit(dmg: int, from: Vector3) -> void:
	if not alive():
		return
	hp -= dmg
	_flash = 1.0
	_bar_show = 5.0
	brain.hurt()
	DamageNumber.spawn(get_parent(), global_position + Vector3.UP * (_vis["height"] + 0.2), str(dmg), Color(1, 0.95, 0.7))
	var push := global_position - from
	push.y = 0.0
	_lunge = push.normalized() * (3.0 if spec.charge else 6.0)
	if hp <= 0:
		_die()

func _die() -> void:
	brain.die()
	if _vis["parts"].has("bait"): # 灯もらい: its bait goes out
		(_vis["parts"]["bait"] as StandardMaterial3D).emission_energy_multiplier = 0.0
	_dying = 0.6
	_bar_root.visible = false
	collision_layer = 0
	var coins := randi_range(spec.coins.x, spec.coins.y)
	var c := player.combat
	var st := c.studies
	var drop: StringName = spec.drop if randf() < spec.drop_chance + st.drop_bonus(spec.id) else &""
	c.grant(spec.xp, coins, drop)
	if drop != &"" and not spec.nushi and randf() < st.extra_drop_chance(): # 解体の心得 (a 主 gives its fixed 3)
		c.inv.add(drop)
		c.inv.changed.emit()
		c.reward.emit("解体の心得：もう1つ手に入れた")
	if spec.nushi: # 4-4: a 主 always leaves several
		var n := EcoData.NUSHI_REWARD - (1 if drop != &"" else 0)
		c.inv.add(spec.drop, n)
		c.inv.changed.emit()
		c.reward.emit("%s ×%d を手に入れた" % [ItemDB.get_item(spec.drop).name, EcoData.NUSHI_REWARD])
		drop = spec.drop
	var star := st.on_kill(spec.id, drop != &"")
	if star > 0:
		c.reward.emit("%sの観察が進んだ %s" % [MonsterDB.BASE[spec.id]["name"], "★".repeat(star)])
	Burst.spawn(get_parent(), global_position + Vector3.UP * 0.6, Color(0.95, 0.85, 0.5))
	killed.emit(self)

## Fades away without rewards (a boss's helpers when the boss falls).
func vanish() -> void:
	if not alive():
		return
	brain.die()
	_dying = 0.6
	_bar_root.visible = false
	collision_layer = 0
	Burst.spawn(get_parent(), global_position + Vector3.UP * 0.6, Color(0.7, 0.7, 0.8), 15)

## Calmed and led off to a pen (4-3): goes like vanish() (no rewards, no kill counted), but a
## dungeon room still opens as if it fell (`killed` only drives the room seals and prizes).
func tamed_away() -> void:
	if not alive():
		return
	was_tamed = true
	vanish()
	killed.emit(self)

func _update_bar(delta: float) -> void:
	_bar_show -= delta
	var show := _bar_show > 0.0 or brain.state in [MonsterBrain.State.CHASE, MonsterBrain.State.WINDUP, MonsterBrain.State.RECOVER]
	_bar_root.visible = show
	_bar_fill.scale.x = maxf(clampf(float(hp) / spec.hp, 0.0, 1.0), 0.001) # shrinks toward the middle

func _animate(delta: float, speed: float) -> void:
	var body: Node3D = _vis["parts"]["body"]
	var windup := brain.state == MonsterBrain.State.WINDUP
	_flash = maxf(_flash - delta * 4.0, 0.0)
	var glow := FLASH_HIT * _flash
	if windup:
		glow = FLASH_WINDUP * (0.6 + 0.4 * sin(_t * 30.0))
	for m in _vis["tint"]:
		(m as StandardMaterial3D).emission = glow
		(m as StandardMaterial3D).emission_energy_multiplier = 1.0 if glow.get_luminance() > 0.01 else 0.0
	var crown = _vis["parts"].get("crown")
	if crown:
		(crown as Node3D).rotation.y = _t * 0.8
		(crown as Node3D).position.y = _vis["height"] / spec.scale + 0.35 + sin(_t * 1.5) * 0.05
	match spec.id:
		&"evemoth":
			body.position.y = 1.5 + sin(_t * 1.7) * 0.3 - (0.4 if windup else 0.0)
			body.rotation.z = sin(_t * 2.3) * 0.15
			var beat := sin(_t * 30.0) * 0.9
			(_vis["parts"]["wing_l"] as Node3D).rotation.z = beat
			(_vis["parts"]["wing_r"] as Node3D).rotation.z = -beat
		&"mossling":
			var hop := absf(sin(_t * (9.0 if speed > 0.5 else 3.0)))
			body.position.y = hop * (0.35 if speed > 0.5 else 0.06)
			var squash := 1.0 - 0.12 * (1.0 - hop)
			body.scale = Vector3(1.0 / sqrt(squash), squash, 1.0 / sqrt(squash))
			if windup:
				body.scale = Vector3(1.15, 0.8, 1.15)
		&"thornback":
			var legs: Array = _vis["parts"]["legs"]
			for i in legs.size():
				var ph := _t * speed * 2.6 + (PI if i in [1, 2] else 0.0)
				(legs[i] as Node3D).rotation.x = sin(ph) * 0.6 * clampf(speed / 3.0, 0.0, 1.0)
			body.rotation.x = -0.15 if windup else 0.0
			(_vis["parts"]["head"] as Node3D).rotation.x = 0.3 * sin(_t * 18.0) if windup else 0.0
		&"duskwing":
			body.position.y = 1.4 + sin(_t * 2.2) * 0.25 - (0.5 if windup else 0.0)
			var flap := sin(_t * (22.0 if windup else 14.0)) * 0.8
			(_vis["parts"]["wing_l"] as Node3D).rotation.z = flap
			(_vis["parts"]["wing_r"] as Node3D).rotation.z = -flap
		&"shellcrab":
			var claws: Array = _vis["parts"]["claws"]
			for i in claws.size():
				(claws[i] as Node3D).rotation.x = (-0.7 if windup else 0.15 * sin(_t * 3.0 + i))
			var legs2: Array = _vis["parts"]["legs"]
			for i in legs2.size():
				(legs2[i] as Node3D).rotation.y = sin(_t * speed * 3.0 + i * 1.3) * 0.35 * clampf(speed, 0.0, 1.0)
			body.position.y = absf(sin(_t * speed * 3.0)) * 0.05
		&"wisp":
			body.position.y = 1.1 + sin(_t * 1.8) * 0.2
			var s2 := 1.0 + 0.12 * sin(_t * 9.0) + (0.25 if windup else 0.0)
			body.scale = Vector3(s2, s2 * 1.1, s2)
			(_vis["parts"]["light"] as OmniLight3D).light_energy = 3.0 if windup else 1.4
		&"cloudpuff":
			body.position.y = 1.0 + sin(_t * 1.6) * 0.15
			body.rotation.y = sin(_t * 0.7) * 0.3
			var puff := 1.3 if windup else 1.0
			body.scale = body.scale.lerp(Vector3.ONE * puff, clampf(delta * 6.0, 0, 1))
			(_vis["parts"]["heart"] as StandardMaterial3D).emission_energy_multiplier = 4.5 if windup else 2.2
		&"galewing":
			body.position.y = 1.6 + sin(_t * 2.0) * 0.25 - (0.55 if windup else 0.0)
			body.rotation.x = 0.3 if windup else 0.0
			var gb := sin(_t * (20.0 if windup else 12.0)) * 0.9
			(_vis["parts"]["wing_l"] as Node3D).rotation.z = gb
			(_vis["parts"]["wing_r"] as Node3D).rotation.z = -gb
		&"nameless":
			body.position.y = 0.3 + sin(_t * 1.5) * 0.08
			var cl: Array = _vis["parts"]["strips"]
			for i in cl.size():
				(cl[i] as Node3D).rotation.x = sin(_t * 3.4 + i * 1.1) * 0.35 + clampf(speed / 3.0, 0.0, 1.0) * 0.5
			(_vis["parts"]["mask"] as StandardMaterial3D).emission_energy_multiplier = 3.5 if windup else 0.5
			body.rotation.x = -0.25 if windup else 0.0
		&"gearwarden":
			(_vis["parts"]["gear"] as Node3D).rotation.z += delta * (0.6 + speed * 1.2)
			var lift := -2.4 if windup else sin(_t * speed * 2.6) * 0.35 * clampf(speed, 0.0, 1.0)
			(_vis["parts"]["arm_l"] as Node3D).rotation.x = lerpf((_vis["parts"]["arm_l"] as Node3D).rotation.x, lift, clampf(delta * 6.0, 0, 1))
			(_vis["parts"]["arm_r"] as Node3D).rotation.x = lerpf((_vis["parts"]["arm_r"] as Node3D).rotation.x, lift if windup else -lift, clampf(delta * 6.0, 0, 1))
			var gl: Array = _vis["parts"]["legs"]
			for i in gl.size():
				(gl[i] as Node3D).rotation.x = sin(_t * speed * 2.6 + i * PI) * 0.4 * clampf(speed, 0.0, 1.0)
			(_vis["parts"]["eye"] as StandardMaterial3D).emission_energy_multiplier = 5.0 if windup else 2.2
		&"isletortoise":
			var tl: Array = _vis["parts"]["legs"]
			for i in tl.size():
				var ph2 := _t * speed * 3.0 + (PI if i in [1, 2] else 0.0)
				(tl[i] as Node3D).rotation.x = sin(ph2) * 0.5 * clampf(speed / 1.5, 0.0, 1.0)
			(_vis["parts"]["crystal_mat"] as StandardMaterial3D).emission_energy_multiplier = 4.0 if windup else 1.4
			(_vis["parts"]["head"] as Node3D).position.z = -0.95 - (0.12 if windup else 0.0)
		&"needlefin":
			(_vis["parts"]["tail"] as Node3D).rotation.y = sin(_t * (20.0 if speed > 2.0 else 14.0)) * 0.5
			body.position.z = 0.25 if windup else lerpf(body.position.z, 0.0, clampf(delta * 8.0, 0, 1))
			body.position.y = 0.4 + sin(_t * 2.1) * 0.05
		&"lanternjaw":
			body.position.y = 0.7 + sin(_t * 1.3) * 0.08
			(_vis["parts"]["lure"] as Node3D).rotation.x = sin(_t * 1.7) * 0.2
			(_vis["parts"]["lure"] as Node3D).rotation.z = sin(_t * 1.1) * 0.12
			var jaw: Node3D = _vis["parts"]["jaw"]
			jaw.rotation.x = lerpf(jaw.rotation.x, 0.75 if windup else 0.08 + sin(_t * 2.0) * 0.05, clampf(delta * 8.0, 0, 1))
			(_vis["parts"]["tail"] as Node3D).rotation.y = sin(_t * 5.0) * 0.4
			(_vis["parts"]["bait"] as StandardMaterial3D).emission_energy_multiplier = 0.0 if not alive() else (4.0 if windup else 2.5 + 0.4 * sin(_t * 3.0))
		&"whorlshell":
			(_vis["parts"]["shell"] as Node3D).rotation.y += delta * 0.35
			(_vis["parts"]["eyes"] as Node3D).rotation.x = sin(_t * 1.6) * 0.15
			(_vis["parts"]["mouth"] as StandardMaterial3D).emission_energy_multiplier = 4.5 if windup else 0.3
			body.position.y = absf(sin(_t * speed * 2.0)) * 0.04
		&"sporelamp":
			body.rotation.z = sin(_t * 1.3) * 0.08
			body.rotation.x = sin(_t * 1.1) * 0.06
			var light: OmniLight3D = _vis["parts"]["light"]
			light.light_energy = (2.5 if windup else 0.8 + 0.2 * sin(_t * 2.0)) * float(_vis.get("light_mult", 1.0))
