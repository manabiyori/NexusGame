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
## 4-4: the living ecosystem (null: monsters as before). Changes how many appear and how they look.
var eco: EcoService
var is_night: Callable ## -> bool (宵蛾 come at night)
var _region: Array = [] ## camp index -> region
var _nushi_camp := {} ## "r:s" -> the camp a 主 appears at
var _moths := {} ## camp index -> Array[Monster] (宵蛾 by a 胞子灯 camp)
var _moth_gone := {} ## camp index -> time the last moth there fell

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
	_index_regions()

## Each camp's region, and for every region and species the one camp a 主 would come to (the
## allowed camp nearest the region's centre).
func _index_regions() -> void:
	_region.clear()
	_nushi_camp.clear()
	var best := {}
	for i in _camps.size():
		var c: Dictionary = _camps[i]
		var r := EcoData.region(c["pos"].x, c["pos"].z)
		_region.append(r)
		var s := EcoData.sp_index(c["species"])
		if s < 0 or not EcoRules.nushi_allowed(c["pos"], MonsterDB.tier_at(c["pos"])):
			continue
		var key := "%d:%d" % [r, s]
		var d: float = Vector2(c["pos"].x, c["pos"].z).distance_to(Vector2(EcoData.region_center(r).x, EcoData.region_center(r).z))
		if d < best.get(key, INF):
			best[key] = d
			_nushi_camp[key] = i

func region_of(i: int) -> int:
	return _region[i] if i >= 0 and i < _region.size() else -1

func nushi_camp(r: int, s: int) -> int:
	return _nushi_camp.get("%d:%d" % [r, s], -1)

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
				_drop_moths(i)
			elif _live[i].is_empty():
				_live.erase(i)
				_cleared_at[i] = _clock
		elif d < ACTIVATE and _clock - _cleared_at.get(i, -INF) > RESPAWN_SEC and not in_safe_zone(c["pos"], safe_zones):
			_spawn(i)
		if c["species"] == &"sporelamp" and (_live.has(i) or _moths.has(i)) and d <= DEACTIVATE:
			_tend_moths(i)

func _spawn(i: int) -> void:
	var c: Dictionary = _camps[i]
	var tier := MonsterDB.tier_at(c["pos"])
	var n: int = c["count"]
	var r := region_of(i)
	var s := EcoData.sp_index(c["species"])
	var nushi := false
	if eco and not eco.off and s >= 0:
		eco.state.visit(r)
		if nushi_camp(r, s) == i and eco.state.nushi_ready(r, s) and live_nushi() < EcoData.NUSHI_MAX:
			nushi = true
			n = 1
		else:
			n = EcoRules.camp_count(n, eco.state.p_of(r, s), randf())
		if n <= 0: # thinned out: look again in 90 s
			_cleared_at[i] = _clock - RESPAWN_SEC + 90.0
			return
	var list := []
	for k in n:
		var a: float = TAU * k / float(n) + i
		var p: Vector3 = c["pos"] + Vector3(cos(a), 0, sin(a)) * (2.5 if n > 1 else 0.0)
		p.y = gen.height_at(p.x, p.z) + 0.2
		var spec := eco.make_spec(c["species"], tier, r, nushi) if eco else MonsterDB.spec(c["species"], tier)
		var m := Monster.create(spec, gen, p, player)
		if eco:
			m.killed.connect(eco.on_killed.bind(r))
		add_child(m)
		list.append(m)
	_live[i] = list

func live_nushi() -> int:
	var n := 0
	for i in _live:
		for m in _live[i]:
			if is_instance_valid(m) and m.alive() and m.spec.nushi:
				n += 1
	return n

# --- 宵蛾 (4-4) -----------------------------------------------------------------------------

## How many 宵蛾 a 胞子灯 camp draws now (0 by day, or when there are too few 胞子灯).
func moths_wanted(i: int) -> int:
	if eco == null or eco.off or not is_night.is_valid() or not is_night.call():
		return 0
	var p := eco.state.p_of(region_of(i), EcoData.sp_index(&"sporelamp"))
	return 2 if p >= EcoData.MOTH_TWO else (1 if p >= EcoData.MOTH_P else 0)

func _tend_moths(i: int) -> void:
	var list: Array = _moths.get(i, []).filter(func(m): return is_instance_valid(m) and m.alive())
	var want := moths_wanted(i)
	if want == 0: # morning: the ones not fighting fly off
		for m in list:
			if not m.brain.state in [MonsterBrain.State.CHASE, MonsterBrain.State.WINDUP, MonsterBrain.State.RECOVER]:
				m.vanish()
		list = list.filter(func(m): return m.alive())
	elif list.is_empty() and _live.has(i) and _clock - _moth_gone.get(i, -INF) > RESPAWN_SEC:
		var c: Dictionary = _camps[i]
		for k in want:
			var a := TAU * k / float(want) + 0.7
			var p: Vector3 = c["pos"] + Vector3(cos(a), 0, sin(a)) * 3.5
			p.y = gen.height_at(p.x, p.z) + 0.2
			var m := Monster.create(MonsterDB.spec(EcoData.MOTH, MonsterDB.tier_at(c["pos"])), gen, p, player)
			m.killed.connect(func(_m): _moth_gone[i] = _clock)
			add_child(m)
			list.append(m)
	if list.is_empty():
		_moths.erase(i)
	else:
		_moths[i] = list

func _drop_moths(i: int) -> void:
	for m in _moths.get(i, []):
		if is_instance_valid(m):
			m.queue_free()
	_moths.erase(i)

func moth_count() -> int:
	var n := 0
	for i in _moths:
		n += _moths[i].filter(func(m): return is_instance_valid(m) and m.alive()).size()
	return n

func clear_all() -> void:
	for i in _live:
		for m in _live[i]:
			if is_instance_valid(m):
				m.queue_free()
	_live.clear()
	for i in _moths.keys():
		_drop_moths(i)

func live_count() -> int:
	var n := 0
	for i in _live:
		n += _live[i].size()
	return n
