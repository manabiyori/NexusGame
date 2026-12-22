class_name RealmSpawner
extends Node3D
## A realm's monsters (3-7): each island's group appears when the hero comes within 90 m and goes
## away past 140 m; a group that has fallen stays gone for this visit. At most 14 alive at once.
## Realm monsters have fixed numbers: they are never handed to the ecosystem (4-4), so their
## falling does not count toward any region on the map.

signal group_cleared(island: StringName)

var player: Player
var groups: Array = [] ## {island, spots, monsters: [], up: bool, cleared: bool, at (world centre)}
var _t := 0.0
var max_alive := RealmData.MAX_ALIVE
var prepare := Callable() ## called with each monster before it is added (深海領域: water and domes)

## `spots_of`: [[island id, world centre, [ {sp, guard, at (world), fence} ], tier], ...]
func setup(p_player: Player, spots_of: Array) -> void:
	player = p_player
	for g in spots_of:
		if not g[2].is_empty():
			groups.append({"island": g[0], "at": g[1], "spots": g[2], "tier": g[3], "monsters": [], "up": false, "cleared": false})

func alive_count() -> int:
	var n := 0
	for g in groups:
		for m in g["monsters"]:
			if is_instance_valid(m) and m.alive():
				n += 1
	return n

func _physics_process(delta: float) -> void:
	_t -= delta
	if _t > 0.0 or player == null:
		return
	_t = 0.3
	update(player.global_position)

func update(hero: Vector3) -> void:
	for g in groups:
		var d: float = (g["at"] as Vector3).distance_to(hero)
		if g["up"] and d > RealmData.DESPAWN_FAR:
			for m in g["monsters"]:
				if is_instance_valid(m):
					m.queue_free()
			g["monsters"] = []
			g["up"] = false
		elif not g["up"] and not g["cleared"] and d < RealmData.SPAWN_NEAR and alive_count() + g["spots"].size() <= max_alive:
			_raise(g)

## Numbers for a realm monster (a guardian: tier +1, HP ×2.5, xp ×3, 1.6 times the size).
static func spec_for(sp: StringName, tier: int, guard: bool, fence: float) -> MonsterSpec:
	var spec := MonsterDB.spec(sp, tier + (1 if guard else 0))
	spec.leash = maxf(fence - 1.8, 4.0)
	if guard:
		spec.name = "主の" + spec.name
		spec.hp = roundi(spec.hp * 2.5)
		spec.xp = roundi(spec.xp * 3.0)
	return spec

func _raise(g: Dictionary) -> void:
	g["up"] = true
	g["monsters"] = []
	for s in g["spots"]:
		var spec := spec_for(s["sp"], g["tier"], s["guard"], s["fence"])
		var m := Monster.create(spec, null, s["at"] + Vector3(0, 0.4, 0), player)
		m.fence_at = g["at"]
		m.fence_r = s["fence"]
		if prepare.is_valid():
			prepare.call(m)
		add_child(m)
		if s["guard"]:
			m.scale = Vector3.ONE * 1.6
		m.killed.connect(_on_killed.bind(g))
		g["monsters"].append(m)

func _on_killed(_m: Monster, g: Dictionary) -> void:
	if g["monsters"].all(func(m): return not is_instance_valid(m) or not m.alive()):
		g["cleared"] = true
		group_cleared.emit(g["island"])

## Dev: every monster in reach falls (rewards as usual).
func fell_all() -> void:
	for g in groups:
		for m in g["monsters"]:
			if is_instance_valid(m) and m.alive():
				m.take_hit(m.hp + 999, m.global_position + Vector3.FORWARD)
