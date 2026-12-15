class_name HistoryWorld
extends Node3D
## The world history on the ground (a customer of History): the signposts, bridge, rest huts and
## lab of opened routes, the stakes while something is being built, the "解明を始める" spots at
## found subjects, and noticing when the player reaches the end of a route.

signal changed ## parts appeared / a facility was built (safe zones and the map follow)
signal research_requested(where: StringName, near: StringName)
signal chronicle_requested
signal rested(route: StringName)

var gen: TerrainGen
var player: Player
var places := {} ## {"positions": {id: Vector3}, "sites": [...]}
var toast: Callable ## (text)
var in_dungeon: Callable ## -> bool
var _plans := {}
var _parts := {} ## route -> Node3D (signs and bridge)
var _stakes := {} ## route -> Node3D
var _facility := {} ## route -> Node3D
var _spots := {} ## subject -> Interactable ("解明を始める")
var _tick := 0.0

func setup(p_gen: TerrainGen, p_player: Player, p_places: Dictionary) -> void:
	gen = p_gen
	player = p_player
	places = p_places
	History.variant_resolver = func(route: StringName) -> String: return plan_of(route).get("variant", "trail")
	History.route_opened.connect(func(_r, _v): refresh())
	History.facility_built.connect(func(_r, _f): refresh())
	History.stage_changed.connect(func(_s, _st, _rec): _refresh_spots())
	History.study_started.connect(func(_s, _a, _r): _refresh_spots())
	History.recorded.connect(func(rec):
		if rec["kind"] == "route_walked":
			refresh())

## The plan of a route (computed once; the bridge search is the slow part).
func plan_of(route: StringName) -> Dictionary:
	if not _plans.has(route):
		var t0 := Time.get_ticks_msec()
		_plans[route] = HistoryPlacer.plan(route, gen, places)
		print("[history] %s planned in %d ms: %s, end %s" % [route, Time.get_ticks_msec() - t0, _plans[route].get("variant", "?"), _plans[route].get("end", Vector3.ZERO).snappedf(0.1)])
	return _plans[route]

## Puts everything the records say is there. `now`: also the parts of routes the player is near
## (after loading a save they were already there).
func refresh(now := false) -> void:
	var any := false
	for id in HistoryData.route_ids():
		var info := History.route_info(id)
		if not info["open"]:
			continue
		var pl := plan_of(id)
		if pl.is_empty():
			continue
		if not _parts.has(id) and (now or _far_from(pl, HistoryData.APPEAR_DIST)):
			_parts[id] = _build_parts(id, pl)
			any = true
		if info["facility"] != "":
			if _stakes.has(id):
				_stakes[id].queue_free()
				_stakes.erase(id)
			if not _facility.has(id):
				_facility[id] = _build_facility(id, pl, info["facility"])
				any = true
		elif info["first_walk_t"] >= 0.0 and not _stakes.has(id):
			var s := HistoryPieces.stakes()
			add_child(s)
			s.global_position = pl["facility"]["pos"]
			s.rotation.y = pl["facility"]["yaw"]
			_stakes[id] = s
	_refresh_spots()
	if any:
		changed.emit()

func _far_from(pl: Dictionary, dist: float) -> bool:
	if player == null:
		return true
	var pts := HistoryPlacer.part_points(pl)
	if not pl["bridge"].is_empty():
		pts += [pl["bridge"]["a"], pl["bridge"]["b"], pl["bridge"]["mid"]]
	var pp := player.global_position
	for q in pts:
		if Vector2(pp.x - q.x, pp.z - q.z).length() < dist:
			return false
	return true

func _build_parts(id: StringName, pl: Dictionary) -> Node3D:
	var r := HistoryData.route(id)
	var root := Node3D.new()
	root.name = "Route_%s" % id
	add_child(root)
	for s in pl["signs"]:
		var sp := HistoryPieces.signpost(r["glow"])
		root.add_child(sp)
		sp.global_position = s["pos"]
		sp.rotation.y = s["yaw"]
		var text := "%s：%sまで あと約%dm" % [r["name"], r["dest"], s["dist"]]
		var it := Interactable.make("読む：道しるべ", 2.4, func(): if toast.is_valid(): toast.call(text))
		root.add_child(it)
		it.global_position = s["pos"] + Vector3(0, 0.2, 0)
	var br: Dictionary = pl["bridge"]
	if not br.is_empty():
		var a: Vector3 = br["a"] - br["dir"] * 1.0
		var b: Vector3 = br["b"] + br["dir"] * 1.0
		var ya := maxf(br["a"].y, TerrainGen.WATER_LEVEL + 0.2) - 0.15
		var yb := maxf(br["b"].y, TerrainGen.WATER_LEVEL + 0.2) - 0.15
		var bridge := HistoryPieces.bridge(a.distance_to(Vector3(b.x, a.y, b.z)), yb - ya)
		root.add_child(bridge)
		bridge.global_position = Vector3(a.x, ya, a.z)
		bridge.rotation.y = br["yaw"]
	return root

func _build_facility(id: StringName, pl: Dictionary, kind: String) -> Node3D:
	var r := HistoryData.route(id)
	var f: Dictionary = pl["facility"]
	var node := HistoryPieces.lab() if kind == "lab" else HistoryPieces.rest_hut()
	node.name = "Facility_%s" % id
	add_child(node)
	node.global_position = f["pos"]
	# turn the open side / the door toward where the route comes from
	node.rotation.y = f["yaw"] + PI * 0.5
	if kind == "lab":
		var door := Interactable.make("研究所：%s" % r["facility_name"], 2.6, func(): research_requested.emit(&"lab", &""))
		node.add_child(door)
		door.position = Vector3(0, 0.3, 2.0)
		var board := Interactable.make("掲示板：世界年代記", 1.6, func(): chronicle_requested.emit())
		node.add_child(board)
		board.position = Vector3(3.0, 0.3, 2.4)
	else:
		var rest := Interactable.make("休む：%s" % r["facility_name"], 3.0, func(): rested.emit(id))
		node.add_child(rest)
		rest.position = Vector3(0, 0.3, 0)
	return node

## Rest huts as monster-free zones: [[pos, radius], ...]
func rest_zones() -> Array:
	var out := []
	for id in _facility:
		if History.route_info(id)["facility"] == "rest_hut":
			out.append([_facility[id].global_position, HistoryData.REST_SAFE])
	return out

## Places for the world map (M): the first signpost of each opened route, bridge, huts, lab.
func map_places() -> Array:
	var out := []
	for id in _parts:
		var pl := plan_of(id)
		var r := HistoryData.route(id)
		if not pl["bridge"].is_empty():
			out.append([pl["bridge"]["mid"], r["name"], Color(1.0, 0.9, 0.55)])
		elif not pl["signs"].is_empty():
			out.append([pl["signs"][0]["pos"], r["name"], Color(1.0, 0.9, 0.55)])
	for id in _facility:
		var r := HistoryData.route(id)
		var lab: bool = History.route_info(id)["facility"] == "lab"
		out.append([_facility[id].global_position, r["facility_name"] if lab else "休 " + r["facility_name"], Color(0.75, 0.95, 0.8)])
	return out

## End point and radius of each opened route (for the explorers' "not in front of the player").
func route_ends() -> Dictionary:
	var out := {}
	for id in HistoryData.route_ids():
		if History.route_info(id)["open"]:
			var pl := plan_of(id)
			if not pl.is_empty():
				out[id] = pl["end"]
	return out

# --- "解明を始める" at the found subjects -----------------------------------------------

func _refresh_spots() -> void:
	for s in HistoryData.SUBJECTS:
		var id: StringName = s["id"]
		var want: bool = s["where"] == &"site" and History.stage_of(id) == 1 and places["positions"].has(id)
		var label := _spot_label(id)
		if want and _spots.has(id) and _spots[id].get_meta("label", "") != label:
			_spots[id].queue_free() # the label changed (a study started or ended): put it again
			_spots.erase(id)
		if want and not _spots.has(id):
			var r := HistoryData.LANDMARK_SITE_RADIUS if HistoryData.is_landmark(id) else HistoryData.SITE_RADIUS
			var it := Interactable.make(label, r, func(): research_requested.emit(&"site", id))
			it.set_meta("label", label)
			add_child(it)
			it.global_position = places["positions"][id]
			_spots[id] = it
		elif not want and _spots.has(id):
			_spots[id].queue_free()
			_spots.erase(id)

## "解明を始める", or "研究のようすを見る" while the player's own study of it runs.
func _spot_label(id: StringName) -> String:
	var st = History.subject_info(id)["studying"]
	if st != null and st["actor"] is Dictionary and st["actor"].get("id", "") == History.me().get("id", "-"):
		return "研究のようすを見る：%s" % HistoryData.name_of(id)
	return "解明を始める：%s" % HistoryData.name_of(id)

## The subject whose spot the player stands in (or &"").
func site_here() -> StringName:
	if player == null:
		return &""
	var pp := player.global_position
	var best: StringName = &""
	var best_d := INF
	for id in _spots:
		var q: Vector3 = places["positions"][id]
		var d := Vector2(pp.x - q.x, pp.z - q.z).length()
		if d <= _spots[id].radius and d < best_d:
			best = id
			best_d = d
	return best

func _process(delta: float) -> void:
	if player == null:
		return
	var pp := player.global_position
	for id in _spots: # the spot follows the player's height (big landmarks stand on slopes)
		var it: Interactable = _spots[id]
		var q: Vector3 = places["positions"][id]
		if Vector2(pp.x - q.x, pp.z - q.z).length() <= it.radius:
			it.global_position.y = pp.y
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.5
	if in_dungeon.is_valid() and in_dungeon.call():
		return
	var pending := false
	for id in HistoryData.route_ids():
		var info := History.route_info(id)
		if not info["open"]:
			continue
		if not _parts.has(id):
			pending = true
		var pl := plan_of(id)
		if pl.is_empty() or info["player_walked"]:
			continue
		var e: Vector3 = pl["end"]
		if Vector2(pp.x - e.x, pp.z - e.z).length() <= pl["end_radius"]:
			History.record_walked(id)
	if pending:
		refresh()
