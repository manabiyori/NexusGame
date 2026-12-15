class_name LocalHistoryService
extends HistoryService
## The world history on this PC: the clock is the seconds of play, due events are recorded by
## advance(), the explorers are simulated, and everything is saved in Discovery.extra["history"].

## Explorer bookkeeping (saved): turn count, next turn time, when they start, the rumour switch.
var npc := {}
## route id -> history time a rest hut was last used (saved).
var rest_used := {}

func _init() -> void:
	super()
	reset()

func simulates_npcs() -> bool:
	return true

func reset() -> void:
	_log = []
	_rids = {}
	_seq = 0
	_clock = 0.0
	_counters = {}
	_state = null
	rest_used = {}
	npc = default_npc(0.0)

static func default_npc(start_from: float) -> Dictionary:
	return {"turn": 0, "next_tick": start_from + HistoryData.NPC_START + HistoryData.NPC_PERIOD,
		"start_t": start_from + HistoryData.NPC_START, "rumors_on": true, "lines": {}}

func rumors_on() -> bool:
	return bool(npc.get("rumors_on", true))

func set_rumors_on(on: bool) -> void:
	npc["rumors_on"] = on

# --- the clock ----------------------------------------------------------------------

func advance(delta: float) -> void:
	if not (delta > 0.0) or is_inf(delta):
		return
	var target := _clock + delta
	for i in 200: # at most this many due events per call
		var due := _next_due()
		if due.is_empty() or due[0] > target:
			break
		_clock = maxf(_clock, due[0])
		_fire(due)
	_clock = target

## Dev: moves the clock on (in small steps, so everything due is recorded in order).
func dev_advance(seconds: float) -> void:
	var left := seconds
	while left > 0.0:
		advance(minf(left, 5.0))
		left -= 5.0

## [time, kind, id] of the earliest thing that comes due, or [].
func _next_due() -> Array:
	var best := []
	var st := state()
	for id in st["subjects"]:
		var s: Dictionary = st["subjects"][id]
		if s["studying"] != null:
			best = _earlier(best, [float(s["studying"]["ready_t"]), &"study", id])
	for r in HistoryData.ROUTES:
		var ro: Dictionary = st["routes"][r["id"]]
		if not ro["open"]:
			var last := -INF
			var all := true
			for k in r["keys"]:
				var ks: Dictionary = st["subjects"].get(k, HistoryState.empty_subject())
				if ks["stage"] < 3:
					all = false
					break
				last = maxf(last, ks["listed_t"])
			if all:
				best = _earlier(best, [last + HistoryData.ROUTE_OPEN_DELAY, &"open", r["id"]])
		elif ro["first_walk_t"] >= 0.0 and ro["facility"] == "":
			best = _earlier(best, [ro["first_walk_t"] + HistoryData.FACILITY_DELAY, &"build", r["id"]])
	return best

static func _earlier(a: Array, b: Array) -> Array:
	return b if a.is_empty() or b[0] < a[0] else a

func _fire(due: Array) -> void:
	var id: StringName = due[2]
	match due[1]:
		&"study":
			var s: Dictionary = state()["subjects"][id]
			var who: Dictionary = s["studying"]["actor"]
			_append(&"study_done", id, who, {})
			var rec := _append(&"listed", id, HistoryData.world_actor(), {"solver": who["id"], "solver_name": who["name"], "key": String(id)})
			stage_changed.emit(id, 3, rec)
		&"open":
			var v: String = variant_resolver.call(id) if variant_resolver.is_valid() else HistoryData.route(id)["variant"]
			_append(&"route_open", id, HistoryData.world_actor(), {"variant": v})
			route_opened.emit(id, v)
		&"build":
			var f: String = HistoryData.route(id)["facility"]
			_append(&"facility_built", id, HistoryData.world_actor(), {"facility": f})
			facility_built.emit(id, f)

# --- rest huts ------------------------------------------------------------------------

## Seconds until the rest hut of `route` can be used again (0 = now).
func rest_wait(route: StringName) -> float:
	if not rest_used.has(route):
		return 0.0
	return maxf(0.0, rest_used[route] + HistoryData.REST_COOLDOWN - _clock)

func use_rest(route: StringName) -> bool:
	if rest_wait(route) > 0.0 or route_info(route)["facility"] != "rest_hut":
		return false
	rest_used[route] = _clock
	return true

# --- saving -----------------------------------------------------------------------------

func to_dict() -> Dictionary:
	var rest := {}
	for k in rest_used:
		rest[String(k)] = rest_used[k]
	return {"v": HistoryData.SAVE_VERSION, "world": world_seed(), "me": {"id": _me_id, "name": "あなた"},
		"clock": _clock, "seq": _seq, "counter": int(_counters.get(_me_id, 0)), "log": _log.duplicate(true),
		"npc": npc.duplicate(true), "rest": rest}

static func _num(v, lo: float, hi: float, fallback: float) -> float:
	if not (v is int or v is float) or is_nan(float(v)) or is_inf(float(v)):
		return fallback
	return clampf(float(v), lo, hi)

## Restores a saved history. Broken values are dropped. Returns false (and starts empty) when
## `d` is not a history of this world.
func from_dict(d) -> bool:
	reset()
	if not d is Dictionary:
		return false
	if not (d.get("world") is int or d.get("world") is float) or int(d["world"]) != world_seed():
		return false
	var m = d.get("me")
	if m is Dictionary and m.get("id") is String and _is_player_id(m["id"]):
		_me_id = m["id"]
	_clock = _num(d.get("clock"), 0.0, 1.0e9, 0.0)
	var raw = d.get("log", [])
	if raw is Array:
		for r in raw:
			var rec := _clean(r)
			if rec.is_empty() or _rids.has(rec["rid"]):
				continue
			_seq += 1
			rec["seq"] = _seq
			_log.append(rec)
			_rids[rec["rid"]] = true
			_clock = maxf(_clock, rec["t"])
			var aid: String = rec["actor"]["id"]
			var n := str(rec["rid"]).get_slice("-", 2).to_int()
			_counters[aid] = maxi(int(_counters.get(aid, 0)), n)
	_state = null
	var nd = d.get("npc")
	if nd is Dictionary:
		npc["turn"] = int(_num(nd.get("turn"), 0.0, 1.0e7, 0.0))
		npc["start_t"] = _num(nd.get("start_t"), 0.0, 1.0e9, npc["start_t"])
		npc["next_tick"] = _num(nd.get("next_tick"), 0.0, 1.0e9, npc["start_t"] + HistoryData.NPC_PERIOD)
		npc["rumors_on"] = bool(nd.get("rumors_on", true)) if nd.get("rumors_on") is bool else true
		var lines = nd.get("lines")
		if lines is Dictionary:
			for k in lines:
				if HistoryData.NOTES.has(str(k)):
					npc["lines"][str(k)] = int(_num(lines[k], 0.0, HistoryData.NOTE_MAX, 0.0))
	var rest = d.get("rest")
	if rest is Dictionary:
		for k in rest:
			if not HistoryData.route(StringName(str(k))).is_empty():
				rest_used[StringName(str(k))] = _num(rest[k], 0.0, 1.0e9, 0.0)
	return true

static func _is_player_id(s: String) -> bool:
	return s.length() == 10 and s.begins_with("p-") and s.substr(2).is_valid_hex_number()

## A checked copy of one saved record, or {} when anything in it is wrong.
func _clean(r) -> Dictionary:
	if not r is Dictionary:
		return {}
	var kind := StringName(str(r.get("kind", "")))
	if not kind in HistoryData.KINDS:
		return {}
	if not (r.get("rid") is String) or r["rid"] == "" or not _valid_actor(r.get("actor")):
		return {}
	var t = r.get("t")
	if not (t is int or t is float) or is_nan(float(t)) or is_inf(float(t)) or float(t) < 0.0:
		return {}
	var subject := StringName(str(r.get("subject", "")))
	var data: Dictionary = r.get("data") if r.get("data") is Dictionary else {}
	var akind: String = r["actor"]["kind"]
	match kind:
		&"found":
			if not HistoryData.is_findable(subject) or akind != "player":
				return {}
		&"study_start":
			var rt = data.get("ready_t")
			if HistoryData.subject(subject).is_empty() or akind == "world" or not (rt is int or rt is float) or is_nan(float(rt)):
				return {}
		&"study_yield", &"study_done":
			if HistoryData.subject(subject).is_empty() or akind == "world":
				return {}
		&"listed":
			if HistoryData.subject(subject).is_empty() or not data.get("solver") is String:
				return {}
		&"route_open", &"facility_built":
			if HistoryData.route(subject).is_empty():
				return {}
		&"route_walked":
			if HistoryData.route(subject).is_empty() or akind == "world":
				return {}
		&"rumor":
			if not HistoryData.discovery_defs().has(subject) or akind != "npc":
				return {}
		&"note", &"milestone":
			subject = &""
		&"ecology":
			if not MonsterDB.BASE.has(subject) or not str(data.get("what", "")) in HistoryData.ECO_WHATS:
				return {}
	var at = r.get("at")
	return {"v": HistoryData.RECORD_VERSION, "rid": r["rid"], "seq": 0, "world": world_seed(),
		"actor": {"id": r["actor"]["id"], "name": r["actor"]["name"], "kind": akind},
		"kind": String(kind), "subject": String(subject), "t": float(t),
		"at": int(at) if (at is int or at is float) and not is_nan(float(at)) else 0, "data": data.duplicate(true)}

## Once, for a save from before the history (or a new game): what was already found becomes
## `found` records (t = 0, 1, 2 ... in order), then "the chronicle was begun".
## found: [[id, unix time], ...]. Returns how many were added. Does nothing if records exist.
func backfill(found: Array) -> int:
	if not _log.is_empty():
		return 0
	var n := 0
	for e in found:
		var id := StringName(str(e[0]))
		if not HistoryData.is_findable(id) or stage_of(id) >= 1:
			continue
		_clock = float(n)
		_append(&"found", id, me(), {}, int(e[1]) if int(e[1]) > 0 else -1)
		n += 1
	_clock = float(n)
	_append(&"note", &"", HistoryData.world_actor(), {"line": -1})
	npc = default_npc(_clock)
	return n
