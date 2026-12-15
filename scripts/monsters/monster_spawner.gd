class_name MonsterSpawner
extends Node3D
## Monster camps across the forest. A camp's monsters appear when the player comes near,
## vanish when far, and come back a while after being defeated. Nothing spawns in safe zones.

const CELL := 64.0
const VILLAGE_SAFE := 70.0 ## m around the village (spawn point)
const GENTLE_RADIUS := 130.0 ## only weak species this close to the village
const GENTLE := [&"mossling", &"mossling", &"sporelamp"]
const ACTIVATE := 75.0
const DEACTIVATE := 110.0
const RESPAWN_SEC := 240.0
const SPECIES_BY_BIOME := {
	&"forest": [&"mossling", &"mossling", &"sporelamp", &"thornback"],
	&"meadow": [&"mossling", &"thornback", &"thornback"],
	&"riverbank": [&"sporelamp", &"mossling"],
	&"highland": [&"thornback", &"sporelamp"],
}

var gen: TerrainGen
var player: Player
## [[center: Vector3, radius: float], ...] where nothing spawns (village, base). Set by the world.
var safe_zones: Array = []
var _camps: Array = []
var _live := {} ## camp index -> Array[Monster]
var _cleared_at := {} ## camp index -> time (s) when its last monster fell
var _clock := 0.0
var _tick := 0.0

## Deterministic camp list: [{pos, species, count}].
static func camps(g: TerrainGen) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([g.seed, "camps"])
	var out := []
	var lim := TerrainGen.HALF_SIZE - 20.0
	var x := -lim
	while x < lim:
		var z := -lim
		while z < lim:
			var p := Vector3(x + rng.randf_range(8, CELL - 8), 0, z + rng.randf_range(8, CELL - 8))
			var keep := rng.randf() < 0.72
			var pick := rng.randi()
			var count := 1 + rng.randi() % 3
			z += CELL
			if not keep or Vector2(p.x, p.z).length() <= VILLAGE_SAFE:
				continue
			if g.is_water(p.x, p.z) or g.slope_deg_at(p.x, p.z) >= 30.0:
				continue
			p.y = g.height_at(p.x, p.z)
			var options: Array = SPECIES_BY_BIOME[g.biome_at(p.x, p.z)]
			if Vector2(p.x, p.z).length() < GENTLE_RADIUS:
				options = GENTLE
			var sp: StringName = options[pick % options.size()]
			out.append({"pos": p, "species": sp, "count": count if sp == &"mossling" else mini(count, 2)})
		x += CELL
	return out

## The village's zone plus the base campfire's (if any) with `base_radius`.
static func zones_with_base(base: Vector3, base_radius: float) -> Array:
	var z: Array = [[TerrainGen.SPAWN_POS, VILLAGE_SAFE]]
	if base != Vector3.INF:
		z.append([base, base_radius])
	return z

## Every place where no monster appears (4-3): the village, the base campfire (`base_radius`),
## the rest huts ([pos, r] pairs) and the marker stones (BaseData.MARKER_SAFE each).
static func all_zones(base: Vector3, base_radius: float, rests: Array, markers: Array) -> Array:
	var z := zones_with_base(base, base_radius)
	z += rests
	for m in markers:
		z.append([m, BaseData.MARKER_SAFE])
	return z

static func in_safe_zone(p: Vector3, zones: Array) -> bool:
	for z in zones:
		var c: Vector3 = z[0]
		if Vector2(p.x - c.x, p.z - c.z).length() < z[1]:
			return true
	return false

func build(p_gen: TerrainGen, p_player: Player) -> void:
	gen = p_gen
	player = p_player
	_camps = camps(gen)

func _physics_process(delta: float) -> void:
	_clock += delta
	_tick -= delta
	if player == null or _tick > 0.0:
		return
	_tick = 0.5
	var pp := player.global_position
	for i in _camps.size():
		var c: Dictionary = _camps[i]
		var d := Vector2(c["pos"].x - pp.x, c["pos"].z - pp.z).length()
		if _live.has(i):
			_live[i] = _live[i].filter(func(m): return is_instance_valid(m) and m.alive())
			if d > DEACTIVATE:
				for m in _live[i]:
					m.queue_free()
				_live.erase(i)
			elif _live[i].is_empty():
				_live.erase(i)
				_cleared_at[i] = _clock
		elif d < ACTIVATE and _clock - _cleared_at.get(i, -INF) > RESPAWN_SEC and not in_safe_zone(c["pos"], safe_zones):
			_spawn(i)

func _spawn(i: int) -> void:
	var c: Dictionary = _camps[i]
	var tier := MonsterDB.tier_at(c["pos"])
	var list := []
	for k in c["count"]:
		var a: float = TAU * k / float(c["count"]) + i
		var p: Vector3 = c["pos"] + Vector3(cos(a), 0, sin(a)) * (2.5 if c["count"] > 1 else 0.0)
		p.y = gen.height_at(p.x, p.z) + 0.2
		var m := Monster.create(MonsterDB.spec(c["species"], tier), gen, p, player)
		add_child(m)
		list.append(m)
	_live[i] = list

func clear_all() -> void:
	for i in _live:
		for m in _live[i]:
			if is_instance_valid(m):
				m.queue_free()
	_live.clear()

func live_count() -> int:
	var n := 0
	for i in _live:
		n += _live[i].size()
	return n
