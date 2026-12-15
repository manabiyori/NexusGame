class_name ExplorerSim
extends RefCounted
## The four made-up explorers. Every NPC_PERIOD seconds of the history clock one of them (in
## turn: トビ → セツ → ヨルネ → ミルマ) may act: hear a rumour, take up research, walk a route,
## or just leave a line. Uses only History's public methods. Deterministic for a world and clock.

var period := HistoryData.NPC_PERIOD
var chance_override := -1.0 ## dev --npc-fast: 1.0
var ignore_start := false ## dev --npc-fast: no waiting for the elder / the first 30 minutes
var enabled := true

## ctx: {talked_elder: bool, discovered: Array of ids, positions: {id: Vector3},
##       levels: {study: lv}, items: {item: n}, player_pos: Vector3, route_ends: {route: Vector3}}
## Runs every turn that has come due. Returns the records made.
func tick(h: LocalHistoryService, ctx: Dictionary) -> Array:
	var out := []
	if not enabled:
		return out
	var npc := h.npc
	var active: bool = ignore_start or (ctx.get("talked_elder", false) and h.now() >= float(npc["start_t"]))
	if not active:
		npc["next_tick"] = maxf(float(npc["next_tick"]), h.now() + period)
		return out
	var guard := 0
	while h.now() >= float(npc["next_tick"]) and guard < 64:
		guard += 1
		var turn := int(npc["turn"])
		npc["turn"] = turn + 1
		npc["next_tick"] = float(npc["next_tick"]) + period
		var rec := take_turn(h, turn, ctx)
		if not rec.is_empty():
			out.append(rec)
	return out

## One explorer's turn (number `turn`). Returns the record made, or {}.
func take_turn(h: LocalHistoryService, turn: int, ctx: Dictionary) -> Dictionary:
	var e: Dictionary = HistoryData.EXPLORERS[turn % HistoryData.EXPLORERS.size()]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([h.world_seed(), turn])
	var chance: float = chance_override if chance_override >= 0.0 else e["chance"]
	if rng.randf() >= chance:
		return {}
	var actor := HistoryData.npc_actor(e["id"])
	for act in e["order"]:
		var r := {}
		match act:
			&"rumor":
				r = _rumor(h, e, actor, ctx, rng)
			&"study":
				var id := HistoryRules.npc_pick(h, e["id"], ctx)
				if id != &"":
					r = h.start_study(id, actor)["rec"]
			&"walk":
				r = _walk(h, actor, ctx)
			&"note":
				r = _note(h, e, actor, rng)
		if not r.is_empty():
			return r
	return {}

func _rumor(h: LocalHistoryService, e: Dictionary, actor: Dictionary, ctx: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var found: Array = ctx.get("discovered", [])
	if found.size() < HistoryData.RUMOR_MIN_FOUND or h.rumor_count() >= HistoryData.RUMOR_MAX:
		return {}
	if h.now() - h.last_rumor_t() < HistoryData.RUMOR_GAP:
		return {}
	var positions: Dictionary = ctx.get("positions", {})
	var pool := []
	for id in HistoryData.discovery_defs():
		if id in found or HistoryData.is_landmark(id) or h.was_rumored(id) or not positions.has(id):
			continue
		if not HistoryData.kind_of(id) in e["rumor"]:
			continue
		pool.append(id)
	if pool.is_empty():
		return {}
	pool.sort()
	var id: StringName = pool[rng.randi() % pool.size()]
	var p: Vector3 = positions[id]
	var c := Village.CENTER
	var dist := Vector2(p.x - c.x, p.z - c.z).length()
	return h.add_rumor(id, HistoryData.dir_between(c, p), HistoryData.band_for(dist), actor)["rec"]

func _walk(h: LocalHistoryService, actor: Dictionary, ctx: Dictionary) -> Dictionary:
	if h.npc_walks() >= HistoryData.NPC_MAX_WALKS:
		return {}
	var pp: Vector3 = ctx.get("player_pos", Vector3.INF)
	var ends: Dictionary = ctx.get("route_ends", {})
	for id in HistoryData.route_ids():
		var r := h.route_info(id)
		if not r["open"] or r["player_walked"] or r["npc_walked"] or h.now() - float(r["open_t"]) < HistoryData.NPC_WALK_AFTER:
			continue
		if ends.has(id) and pp != Vector3.INF:
			var end: Vector3 = ends[id]
			if Vector2(pp.x - end.x, pp.z - end.z).length() <= HistoryData.NPC_WALK_KEEP_AWAY:
				continue
		return h.record_walked(id, actor)["rec"]
	return {}

func _note(h: LocalHistoryService, e: Dictionary, actor: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var used := h.notes_by(e["id"])
	if used >= HistoryData.NOTE_MAX:
		return {}
	rng.randi()
	h.npc["lines"][e["id"]] = used + 1
	return h.add_note(actor, used)["rec"]
