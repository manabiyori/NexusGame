class_name HistoryService
extends Node
## The single gateway for the world history (4-2). Screens, the world and the explorers only call
## these methods. Holds the list of records; the present state is always folded from it
## (HistoryState.fold), so an online version only has to supply the same records.
## Commands return {"ok": bool, "reason": String, "rec": Dictionary}.

signal recorded(rec: Dictionary)
signal stage_changed(subject: StringName, stage: int, rec: Dictionary)
signal study_started(subject: StringName, actor_id: String, ready_t: float)
signal route_opened(route: StringName, variant: String)
signal facility_built(route: StringName, facility: String)
signal synced

var _log: Array = []
var _rids := {}
var _seq := 0
var _clock := 0.0
var _me_id := ""
var _counters := {} ## actor id -> last number used in its record ids
var _state = null
## route id -> "bridge" / "trail" (the world sets this from the terrain). Default: the table's.
var variant_resolver: Callable

func _init() -> void:
	_me_id = new_player_id()

static func new_player_id() -> String:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	return "p-%08x" % rng.randi()

# --- reading ------------------------------------------------------------------------

func world_seed() -> int:
	return GameConfig.NEXUS_SEED

func now() -> float:
	return _clock

func me() -> Dictionary:
	return {"id": _me_id, "name": "あなた", "kind": "player"}

## Records in seq order. filter: {kinds:[...], actor_kind, subject, since_seq, rumors:bool}
func records(filter := {}) -> Array:
	var kinds: Array = filter.get("kinds", [])
	var out := []
	for r in _log:
		if not kinds.is_empty() and not (StringName(r["kind"]) in kinds or String(r["kind"]) in kinds):
			continue
		if filter.has("actor_kind") and r["actor"]["kind"] != filter["actor_kind"]:
			continue
		if filter.has("subject") and StringName(r["subject"]) != StringName(filter["subject"]):
			continue
		if filter.has("since_seq") and int(r["seq"]) <= int(filter["since_seq"]):
			continue
		if filter.get("rumors", true) == false and r["kind"] == "rumor":
			continue
		out.append(r)
	return out

func last_seq() -> int:
	return _seq

func state() -> Dictionary:
	if _state == null:
		_state = HistoryState.fold(_log)
	return _state

func _subject_state(subject: StringName) -> Dictionary:
	return state()["subjects"].get(subject, HistoryState.empty_subject())

func stage_of(subject: StringName) -> int:
	return _subject_state(subject)["stage"]

func subject_info(subject: StringName) -> Dictionary:
	var s := _subject_state(subject)
	var studying = null
	if s["studying"] != null:
		studying = {"actor": s["studying"]["actor"], "ready_t": s["studying"]["ready_t"]}
	return {"stage": s["stage"], "found_by": s["found_by"], "found_t": s["found_t"], "studying": studying,
		"solver": s["solver"], "solver_name": s["solver_name"], "listed_t": s["listed_t"], "player_started": s["player_started"]}

func is_listed(subject: StringName) -> bool:
	return stage_of(subject) >= 3

func studies_running() -> Array:
	var out := []
	for id in HistoryData.subject_ids():
		var s := _subject_state(id)
		if s["studying"] != null:
			out.append({"subject": id, "actor": s["studying"]["actor"], "ready_t": s["studying"]["ready_t"]})
	return out

func slots() -> int:
	return 2 if lab_built() else 1

func free_slots() -> int:
	var used := 0
	for r in studies_running():
		if r["actor"]["kind"] == "player":
			used += 1
	return maxi(slots() - used, 0)

func route_info(route: StringName) -> Dictionary:
	var r: Dictionary = state()["routes"].get(route, HistoryState.empty_route())
	return {"open": r["open"], "open_t": r["open_t"], "variant": r["variant"], "walked_by": r["walked_by"].duplicate(),
		"facility": r["facility"], "first_walk_t": r["first_walk_t"], "player_walked": r["player_walked"], "npc_walked": r["npc_walked"]}

func routes_missing_keys(route: StringName) -> Array:
	var out := []
	for k in HistoryData.route(route).get("keys", []):
		if not is_listed(k):
			out.append(k)
	return out

func lab_built() -> bool:
	return state()["lab"]

func rumor_count() -> int:
	return state()["rumor_count"]

func was_rumored(subject: StringName) -> bool:
	return state()["rumored"].has(subject)

func last_rumor_t() -> float:
	return state()["last_rumor_t"]

func notes_by(actor_id: String) -> int:
	return int(state()["notes"].get(actor_id, 0))

func npc_solves() -> int:
	return state()["npc_solved"] + HistoryState.npc_running(state())

func npc_walks() -> int:
	return state()["npc_walks"]

func found_count() -> int:
	return state()["found_count"]

## Online only: the local version never simulates others.
func simulates_npcs() -> bool:
	return false

# --- commands -------------------------------------------------------------------------

static func _res(ok: bool, reason := "", rec := {}) -> Dictionary:
	return {"ok": ok, "reason": reason, "rec": rec}

static func _valid_actor(a) -> bool:
	if not a is Dictionary or not a.get("id") is String or not a.get("name") is String:
		return false
	match a.get("kind"):
		"player":
			return a["id"].begins_with("p-")
		"npc":
			return not HistoryData.explorer(a["id"]).is_empty()
		"world":
			return a["id"] == "world"
	return false

func _actor_or_me(actor: Dictionary) -> Dictionary:
	return me() if actor.is_empty() else actor

func record_found(subject: StringName, actor := {}) -> Dictionary:
	actor = _actor_or_me(actor)
	if not _valid_actor(actor) or actor["kind"] != "player":
		return _res(false, "invalid")
	if not HistoryData.is_findable(subject):
		return _res(false, "unknown_subject")
	if stage_of(subject) >= 1:
		return _res(false, "duplicate")
	var rec := _append(&"found", subject, actor, {})
	stage_changed.emit(subject, 1, rec)
	return _res(true, "", rec)

func start_study(subject: StringName, actor := {}, duration := -1.0) -> Dictionary:
	actor = _actor_or_me(actor)
	if HistoryData.subject(subject).is_empty():
		return _res(false, "unknown_subject")
	if not _valid_actor(actor) or not actor["kind"] in ["player", "npc"]:
		return _res(false, "invalid")
	var s := _subject_state(subject)
	if s["stage"] == 0:
		return _res(false, "locked")
	if s["stage"] >= 3:
		return _res(false, "duplicate")
	var player: bool = actor["kind"] == "player"
	if player and free_slots() <= 0:
		return _res(false, "busy")
	if not player:
		if HistoryState.npc_running(state()) > 0 or npc_solves() >= HistoryData.NPC_MAX_SOLVES or s["player_started"]:
			return _res(false, "busy")
	if s["studying"] != null:
		var who: Dictionary = s["studying"]["actor"]
		if not (player and who.get("kind") == "npc"):
			return _res(false, "busy")
		yield_study(subject, who)
	if duration < 0.0:
		duration = HistoryData.duration(subject, not player, player and lab_built())
	var ready := _clock + duration
	var rec := _append(&"study_start", subject, actor, {"ready_t": ready, "actor_xp": true})
	study_started.emit(subject, actor["id"], ready)
	return _res(true, "", rec)

## An explorer hands the research of `subject` to the player.
func yield_study(subject: StringName, actor: Dictionary) -> Dictionary:
	var s := _subject_state(subject)
	if s["studying"] == null or str(s["studying"]["actor"].get("id", "")) != str(actor.get("id", "")) or actor.get("kind") != "npc":
		return _res(false, "invalid")
	return _res(true, "", _append(&"study_yield", subject, actor, {"to": _me_id}))

func record_walked(route: StringName, actor := {}) -> Dictionary:
	actor = _actor_or_me(actor)
	if HistoryData.route(route).is_empty():
		return _res(false, "unknown_subject")
	if not _valid_actor(actor) or not actor["kind"] in ["player", "npc"]:
		return _res(false, "invalid")
	var r: Dictionary = state()["routes"][route]
	if not r["open"]:
		return _res(false, "locked")
	if r["player_walked"] if actor["kind"] == "player" else r["npc_walked"]:
		return _res(false, "duplicate")
	return _res(true, "", _append(&"route_walked", route, actor, {}))

func add_rumor(subject: StringName, dir: StringName, band: int, actor: Dictionary) -> Dictionary:
	if not _valid_actor(actor) or actor["kind"] != "npc" or not dir in HistoryData.DIRS or band < 0 or band > 3:
		return _res(false, "invalid")
	if not HistoryData.discovery_defs().has(subject):
		return _res(false, "unknown_subject")
	if was_rumored(subject):
		return _res(false, "duplicate")
	return _res(true, "", _append(&"rumor", subject, actor, {"dir": String(dir), "band": band}))

func add_note(actor: Dictionary, line: int) -> Dictionary:
	if not _valid_actor(actor) or actor["kind"] == "player":
		return _res(false, "invalid")
	if actor["kind"] == "npc" and (line < 0 or line >= HistoryData.NOTES.get(actor["id"], []).size()):
		return _res(false, "invalid")
	return _res(true, "", _append(&"note", &"", actor, {"line": line}))

func add_milestone(what: String, id: String) -> Dictionary:
	if not what in ["boss", "base"] + HistoryText.REALM_WHATS:
		return _res(false, "invalid")
	for r in records({"kinds": [&"milestone"]}):
		if r["data"].get("what") == what and r["data"].get("id") == id:
			return _res(false, "duplicate")
	return _res(true, "", _append(&"milestone", &"", me(), {"what": what, "id": id}))

## 4-4: a change in the living world the player noticed (first time per species and form; a
## 主 each time it falls). dir/band: where, seen from the village.
func add_ecology(what: String, sp: StringName, dir: StringName, band: int, actor := {}) -> Dictionary:
	var a := _actor_or_me(actor)
	if not what in HistoryData.ECO_WHATS or not MonsterDB.BASE.has(sp) or not dir in HistoryData.DIRS or band < 0 or band > 3 or not _valid_actor(a):
		return _res(false, "invalid")
	return _res(true, "", _append(&"ecology", sp, a, {"what": what, "dir": String(dir), "band": band}))

## Moves the history clock on and records what has come due. Online: the server does this.
func advance(_delta: float) -> void:
	pass

## Future: replaces the local player id with an account id. Nothing in 4-2.
func claim_actor(_old_id: String, _new_id: String) -> void:
	pass

# --- records --------------------------------------------------------------------------

static func short_id(actor_id: String) -> String:
	return actor_id.replace("npc:", "n").replace("-", "").left(8)

func _append(kind: StringName, subject: StringName, actor: Dictionary, data: Dictionary, at := -1) -> Dictionary:
	var aid: String = actor["id"]
	_counters[aid] = int(_counters.get(aid, 0)) + 1
	_seq += 1
	var rec := {"v": HistoryData.RECORD_VERSION,
		"rid": "%d-%s-%06d" % [world_seed(), short_id(aid), _counters[aid]],
		"seq": _seq, "world": world_seed(),
		"actor": {"id": aid, "name": actor["name"], "kind": actor["kind"]},
		"kind": String(kind), "subject": String(subject), "t": _clock,
		"at": at if at >= 0 else int(Time.get_unix_time_from_system()), "data": data}
	_log.append(rec)
	_rids[rec["rid"]] = true
	_state = null
	_trim()
	recorded.emit(rec)
	return rec

## Keeps the log under MAX_LOG by dropping the oldest rumours and notes.
func _trim() -> void:
	var i := 0
	while _log.size() > HistoryData.MAX_LOG and i < _log.size():
		if StringName(_log[i]["kind"]) in HistoryData.KEEP_KINDS:
			i += 1
		else:
			_rids.erase(_log[i]["rid"])
			_log.remove_at(i)
			_state = null
