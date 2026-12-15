class_name HistoryState
extends RefCounted
## Builds the present state of the world history from the list of records (pure: no nodes, no
## saving). The same records always give the same state, whatever order they arrive in.

static func empty_subject() -> Dictionary:
	return {"stage": 0, "found_by": "", "found_t": -1.0, "studying": null, "solver": "", "solver_name": "",
		"listed_t": -1.0, "player_started": false}

static func empty_route() -> Dictionary:
	return {"open": false, "open_t": -1.0, "variant": "", "walked_by": [], "first_walk_t": -1.0,
		"player_walked": false, "npc_walked": false, "facility": "", "built_t": -1.0}

## Records sorted by seq with repeated record ids dropped.
static func ordered(records: Array) -> Array:
	var seen := {}
	var out := []
	for r in records:
		if not r is Dictionary:
			continue
		var rid := str(r.get("rid", ""))
		if rid == "" or seen.has(rid):
			continue
		seen[rid] = true
		out.append(r)
	out.sort_custom(func(a, b): return int(a.get("seq", 0)) < int(b.get("seq", 0)))
	return out

static func fold(records: Array) -> Dictionary:
	var subjects := {}
	var routes := {}
	for id in HistoryData.route_ids():
		routes[id] = empty_route()
	var st := {"subjects": subjects, "routes": routes, "rumored": {}, "rumor_count": 0, "last_rumor_t": -INF,
		"notes": {}, "lab": false, "found_count": 0, "npc_solved": 0, "npc_walks": 0, "last_seq": 0}
	for r in ordered(records):
		_apply(st, r)
	return st

static func _subj(st: Dictionary, id: StringName) -> Dictionary:
	if not st["subjects"].has(id):
		st["subjects"][id] = empty_subject()
	return st["subjects"][id]

static func _apply(st: Dictionary, r: Dictionary) -> void:
	var kind := StringName(str(r.get("kind", "")))
	var subject := StringName(str(r.get("subject", "")))
	var actor: Dictionary = r.get("actor", {}) if r.get("actor") is Dictionary else {}
	var aid := str(actor.get("id", ""))
	var akind := str(actor.get("kind", ""))
	var t := float(r.get("t", 0.0))
	var data: Dictionary = r.get("data", {}) if r.get("data") is Dictionary else {}
	st["last_seq"] = maxi(st["last_seq"], int(r.get("seq", 0)))
	match kind:
		&"found":
			var s := _subj(st, subject)
			if s["stage"] == 0:
				s["stage"] = 1
				s["found_by"] = aid
				s["found_t"] = t
				st["found_count"] += 1
		&"study_start":
			var s := _subj(st, subject)
			if s["stage"] >= 1 and s["stage"] < 3 and s["studying"] == null:
				s["studying"] = {"actor": actor, "ready_t": float(data.get("ready_t", t)), "start_t": t}
				if akind == "player":
					s["player_started"] = true
		&"study_yield":
			var s := _subj(st, subject)
			if s["studying"] != null and str(s["studying"]["actor"].get("id", "")) == aid:
				s["studying"] = null
		&"study_done":
			var s := _subj(st, subject)
			if s["studying"] != null and str(s["studying"]["actor"].get("id", "")) == aid:
				s["studying"] = null
		&"listed":
			var s := _subj(st, subject)
			if s["stage"] < 3:
				s["stage"] = 3
				s["studying"] = null
				s["solver"] = str(data.get("solver", ""))
				s["solver_name"] = str(data.get("solver_name", ""))
				s["listed_t"] = t
				if s["solver"].begins_with("npc:"):
					st["npc_solved"] += 1
		&"route_open":
			if st["routes"].has(subject) and not st["routes"][subject]["open"]:
				var ro: Dictionary = st["routes"][subject]
				ro["open"] = true
				ro["open_t"] = t
				ro["variant"] = str(data.get("variant", HistoryData.route(subject).get("variant", "trail")))
		&"route_walked":
			if st["routes"].has(subject):
				var ro: Dictionary = st["routes"][subject]
				var first: bool = ro["walked_by"].is_empty()
				if (akind == "player" and not ro["player_walked"]) or (akind == "npc" and not ro["npc_walked"]):
					ro["walked_by"].append(aid)
					if akind == "player":
						ro["player_walked"] = true
					else:
						ro["npc_walked"] = true
						st["npc_walks"] += 1
					if first:
						ro["first_walk_t"] = t
		&"facility_built":
			if st["routes"].has(subject) and st["routes"][subject]["facility"] == "":
				var ro: Dictionary = st["routes"][subject]
				ro["facility"] = str(data.get("facility", "rest_hut"))
				ro["built_t"] = t
				if ro["facility"] == "lab":
					st["lab"] = true
		&"rumor":
			if not st["rumored"].has(subject):
				st["rumored"][subject] = true
				st["rumor_count"] += 1
				st["last_rumor_t"] = maxf(st["last_rumor_t"], t)
		&"note":
			if akind == "npc":
				st["notes"][aid] = int(st["notes"].get(aid, 0)) + 1

## Explorers' research still running (counts toward their limit of three).
static func npc_running(st: Dictionary) -> int:
	var n := 0
	for id in st["subjects"]:
		var s: Dictionary = st["subjects"][id]
		if s["studying"] != null and str(s["studying"]["actor"].get("kind", "")) == "npc":
			n += 1
	return n
