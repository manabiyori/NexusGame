class_name RemoteHistoryService
extends HistoryService
## The shared world's history ("みんなの世界"): the records live on Supabase and everybody who
## joined the world with the pass phrase writes to the same chronicle. Same public methods and
## signals as LocalHistoryService (design 6-5); the screens and the ground don't know the difference.
##
## Writes show at once (a provisional record, marked pending) and go into an outbox that is sent
## in order; the server's answer replaces the record (seq / t) or, when someone was first
## (duplicate / busy), removes it and `rejected` says who. Without a connection the game goes on:
## the outbox waits (and is saved) and is sent when the server answers again. Every PULL_EVERY
## seconds: send, settle (the server records what came due), pull what is new.

signal online_changed(online: bool)
## One of my records was refused (someone else was first). text: 「〇〇さんが先に…」
signal rejected(rec: Dictionary, reason: String, text: String)
## Many records arrived at once (the first pull after starting, or a big batch): one notice
## instead of one each. recs: the new records by others (mine are announced one by one).
signal caught_up(recs: Array)
## The server refuses this game (old build / another world shape): writes wait, a notice is shown.
signal blocked(reason: String)

const PULL_EVERY := 20.0
const PENDING_SEQ := 1000000000000
## This many new records from others in one pull become one notice.
const BATCH := 6
const SEND_KINDS := [&"found", &"study_start", &"route_walked", &"milestone", &"ecology"]

var client = null ## SupabaseClient or FakeSupabase
var world_id := ""
var world_name := ""
var my_name := "あなた"
## Set when the world was just joined: the finds already in the save are sent once (world.gd).
var need_backfill := false
## route id -> history time a rest hut was last used (saved; each player's own).
var rest_used := {}

var _online := false
var _blocked := ""
var _outbox: Array = [] ## [{rec, quiet}] in order
var _pending := {} ## rid -> true (provisional records in _log)
var _pending_n := 0
var _server_seq := 0
var _t_base := 0.0
var _t_ticks := 0
var _syncing := false
var _flushing := false
var _first_sync := true
var _quiet := false
var _timer := 0.0
var _session_saved := {} ## the login as loaded (kept if this connection can't use it)

func _init() -> void:
	super()
	_me_id = ""

## Attaches the connection (before from_dict, so the saved login can be restored into it).
func setup(p_client) -> void:
	client = p_client
	set_process(true) # the History autoload got this script after it was ready (no automatic _process)
	if client is Node and not client.is_inside_tree() and client.get_parent() == null:
		add_child(client)

# --- reading ------------------------------------------------------------------------

func now() -> float:
	return _t_base + float(Time.get_ticks_msec() - _t_ticks) / 1000.0

func me() -> Dictionary:
	return {"id": _me_id, "name": my_name, "kind": "player"}

func is_online() -> bool:
	return _online

func pending_count() -> int:
	return _outbox.size()

func blocked_reason() -> String:
	return _blocked

func joined() -> bool:
	return world_id != "" and _me_id != ""

## Only my own research uses my seats (others' studies are theirs).
func free_slots() -> int:
	var used := 0
	for r in studies_running():
		if str(r["actor"].get("id", "")) == _me_id:
			used += 1
	return maxi(slots() - used, 0)

## The shared world has no explorers, so no rumours to hide.
func rumors_on() -> bool:
	return true

func set_rumors_on(_on: bool) -> void:
	pass

# --- commands (the shared world's own rules) ----------------------------------------

func start_study(subject: StringName, actor := {}, duration := -1.0) -> Dictionary:
	_clock = now()
	return super(subject, actor, duration)

## Each player walks a route for the first time once (others' walks don't count for me).
func record_walked(route: StringName, actor := {}) -> Dictionary:
	if HistoryData.route(route).is_empty():
		return _res(false, "unknown_subject")
	if not route_info(route)["open"]:
		return _res(false, "locked")
	for r in records({"kinds": [&"route_walked"], "subject": route}):
		if r["actor"]["id"] == _me_id:
			return _res(false, "duplicate")
	return _res(true, "", _append(&"route_walked", route, _actor_or_me(actor), {}))

## My own milestones (someone else beating the same boss doesn't take mine away).
func add_milestone(what: String, id: String) -> Dictionary:
	if not what in ["boss", "base"] + HistoryText.REALM_WHATS:
		return _res(false, "invalid")
	for r in records({"kinds": [&"milestone"]}):
		if r["actor"]["id"] == _me_id and r["data"].get("what") == what and r["data"].get("id") == id:
			return _res(false, "duplicate")
	return _res(true, "", _append(&"milestone", &"", me(), {"what": what, "id": id}))

## After joining: what the save already found becomes `found` records, quietly (one notice by
## the caller). Someone else's earlier find stays theirs. Returns how many were sent.
func send_backfill(found: Array) -> int:
	need_backfill = false
	var n := 0
	_quiet = true
	for e in found:
		var id := StringName(str(e[0] if e is Array else e))
		if HistoryData.is_findable(id) and stage_of(id) == 0:
			_append(&"found", id, me(), {})
			n += 1
	_quiet = false
	if n > 0:
		synced.emit()
	return n

# --- records --------------------------------------------------------------------------

func _rid_tag() -> String:
	return _me_id.substr(2, 12)

## A provisional record (shown now, sent in order). Only the player writes in the shared world.
func _append(kind: StringName, subject: StringName, actor: Dictionary, data: Dictionary, at := -1) -> Dictionary:
	var aid: String = actor["id"]
	_counters[aid] = int(_counters.get(aid, 0)) + 1
	_pending_n += 1
	var t := now()
	var d := data.duplicate(true)
	if kind == &"study_start":
		d["duration"] = maxf(float(d.get("ready_t", t)) - _clock, 0.0)
		d["ready_t"] = t + d["duration"]
	var rec := {"v": HistoryData.RECORD_VERSION,
		"rid": "%d-%s-%06d" % [world_seed(), _rid_tag(), _counters[aid]],
		"seq": PENDING_SEQ + _pending_n, "world": world_seed(),
		"actor": {"id": aid, "name": actor["name"], "kind": actor["kind"]},
		"kind": String(kind), "subject": String(subject), "t": t,
		"at": at if at >= 0 else int(Time.get_unix_time_from_system()), "data": d}
	_log.append(rec)
	_rids[rec["rid"]] = true
	_state = null
	if kind in SEND_KINDS and actor["kind"] == "player":
		_pending[rec["rid"]] = true
		_outbox.append({"rec": rec, "quiet": _quiet})
	if not _quiet:
		recorded.emit(rec)
	_flush.call_deferred() # after the command has finished (the answer comes later anyway)
	return rec

func _wire(rec: Dictionary) -> Dictionary:
	return {"v": rec["v"], "build": OnlineConfig.build(), "rid": rec["rid"], "kind": rec["kind"], "subject": rec["subject"], "data": rec["data"]}

func _find(rid: String) -> int:
	for i in _log.size():
		if _log[i]["rid"] == rid:
			return i
	return -1

func _set_online(on: bool) -> void:
	if on != _online:
		_online = on
		online_changed.emit(on)

func _set_time(t: float) -> void:
	_t_base = t
	_t_ticks = Time.get_ticks_msec()

# --- talking to the server ------------------------------------------------------------

func _process(delta: float) -> void:
	if not joined() or client == null:
		return
	_timer += delta
	if _timer >= PULL_EVERY:
		_timer = 0.0
		sync_now.call()

## Sends what waits, lets the server record what came due, and takes what is new.
func sync_now() -> void:
	if _syncing or client == null or not joined():
		return
	_syncing = true
	var r: Dictionary = await client.rpc_call("server_now", {"p_world": world_id})
	if not r["ok"]:
		_set_online(false)
		_syncing = false
		return
	_set_online(true)
	if r["data"] == null:
		_block("not_member")
		_syncing = false
		return
	if r["data"] is float or r["data"] is int:
		_set_time(float(r["data"]))
	await _flush()
	if _online:
		await client.rpc_call("settle", {"p_world": world_id})
		await _pull_new(_first_sync)
		_first_sync = false
	_syncing = false
	synced.emit()

## Sends the outbox now (tests; the game sends after each write and in sync_now).
func flush_now() -> void:
	await _flush()

func _block(reason: String) -> void:
	if _blocked != reason:
		_blocked = reason
		blocked.emit(reason)

## Sends the outbox in order. Stops (keeping the rest) when the server doesn't answer.
func _flush() -> void:
	if _flushing or client == null or not joined() or _blocked != "":
		return
	_flushing = true
	var refused := []
	while not _outbox.is_empty():
		var item: Dictionary = _outbox[0]
		var r: Dictionary = await client.rpc_call("submit", {"p_world": world_id, "p_rec": _wire(item["rec"])})
		if not r["ok"] or not r["data"] is Dictionary:
			_set_online(false)
			break
		_set_online(true)
		var d: Dictionary = r["data"]
		if d.get("ok", false) and _id_taken(item["rec"], d.get("rec")):
			_reissue(item["rec"], d.get("rec"))
			continue
		if d.get("ok", false):
			_outbox.pop_front()
			_confirm(item["rec"]["rid"], d.get("rec", {}))
		elif str(d.get("reason", "")) in ["old_build", "not_member"]:
			_block(str(d["reason"]))
			break
		else:
			_outbox.pop_front()
			_drop(item["rec"]["rid"])
			refused.append([item, str(d.get("reason", "invalid"))])
	_flushing = false
	if not refused.is_empty():
		await _pull_new(false)
		for x in refused:
			if not x[0]["quiet"]:
				rejected.emit(x[0]["rec"], x[1], reject_text(x[0]["rec"], x[1]))
		synced.emit()

## The server already had this id for another record of mine (a save lost after sending: the
## counter started again). The answer is that old record, not this one.
func _id_taken(rec: Dictionary, server_rec) -> bool:
	return server_rec is Dictionary and str(server_rec.get("rid", "")) == rec["rid"] \
		and (str(server_rec.get("kind", "")) != rec["kind"] or str(server_rec.get("subject", "")) != rec["subject"])

## Gives the record a new id (after every id of mine seen) and keeps it first in the outbox.
func _reissue(rec: Dictionary, server_rec) -> void:
	_note_rid(_clean(server_rec))
	var old: String = rec["rid"]
	_rids.erase(old)
	_pending.erase(old)
	_counters[_me_id] = int(_counters.get(_me_id, 0)) + 1
	rec["rid"] = "%d-%s-%06d" % [world_seed(), _rid_tag(), _counters[_me_id]]
	_rids[rec["rid"]] = true
	_pending[rec["rid"]] = true
	print("[online] record id %s was taken; sent again as %s" % [old, rec["rid"]])

## Keeps the id counter after every id of mine seen (from the save or the server).
func _note_rid(rec: Dictionary) -> void:
	if rec.is_empty() or rec["actor"]["id"] != _me_id or not str(rec["rid"]).begins_with("%d-%s-" % [world_seed(), _rid_tag()]):
		return
	_counters[_me_id] = maxi(int(_counters.get(_me_id, 0)), str(rec["rid"]).get_slice("-", 2).to_int())

func _confirm(rid: String, server_rec) -> void:
	_pending.erase(rid)
	var rec := _clean(server_rec)
	var i := _find(rid)
	if i < 0 or rec.is_empty() or rec["rid"] != rid:
		return
	_log[i] = rec
	_sort()

## Confirmed records in server order, provisional ones (PENDING_SEQ + n) last.
func _sort() -> void:
	_log.sort_custom(func(x, y): return int(x["seq"]) < int(y["seq"]))
	_state = null

func _drop(rid: String) -> void:
	_pending.erase(rid)
	_rids.erase(rid)
	var i := _find(rid)
	if i >= 0:
		_log.remove_at(i)
	_state = null

## Takes every record after the last one seen (in pages).
func _pull_new(batch: bool) -> void:
	for page in 20:
		var r: Dictionary = await client.rpc_call("pull", {"p_world": world_id, "p_since": _server_seq})
		if not r["ok"]:
			_set_online(false)
			return
		if not r["data"] is Array:
			if r["data"] == null:
				_block("not_member")
			return
		_take(r["data"], batch)
		if r["data"].size() < 500:
			return

## Adds the server's records; announces them (one by one, or one notice for many).
func _take(recs: Array, batch: bool) -> void:
	var news := []
	for raw in recs:
		var rec := _clean(raw)
		if rec.is_empty():
			continue
		_server_seq = maxi(_server_seq, int(rec["seq"]))
		_note_rid(rec)
		if _pending.has(rec["rid"]) and _find(rec["rid"]) >= 0 and _id_taken(_log[_find(rec["rid"])], rec):
			_reissue(_log[_find(rec["rid"])], rec) # mine waits under a new id; the old one is added below
		if _rids.has(rec["rid"]):
			if _pending.has(rec["rid"]):
				_confirm(rec["rid"], rec)
			continue
		if rec["kind"] == "route_open" and variant_resolver.is_valid():
			rec["data"]["variant"] = variant_resolver.call(StringName(rec["subject"]))
		_log.append(rec)
		_rids[rec["rid"]] = true
		news.append(rec)
		print("[online] got #%d %s %s (%s)" % [rec["seq"], rec["kind"], rec["subject"], rec["actor"]["name"]])
	_sort()
	if news.is_empty():
		return
	_trim()
	var others := news.filter(func(x): return not _mine(x))
	if batch or others.size() >= BATCH:
		for rec in news: # what is mine (my research finished while away) is still told
			if _mine(rec):
				recorded.emit(rec)
				_announce(rec)
		if not others.is_empty():
			caught_up.emit(others)
		return
	for rec in news:
		recorded.emit(rec)
		_announce(rec)

## Mine: written by me, or the listing of my research.
func _mine(rec: Dictionary) -> bool:
	return rec["actor"]["id"] == _me_id or (rec["kind"] == "listed" and str(rec["data"].get("solver", "")) == _me_id)

func _announce(rec: Dictionary) -> void:
	var s := StringName(rec["subject"])
	match rec["kind"]:
		"found":
			stage_changed.emit(s, 1, rec)
		"study_start":
			study_started.emit(s, rec["actor"]["id"], float(rec["data"].get("ready_t", rec["t"])))
		"listed":
			stage_changed.emit(s, 3, rec)
		"route_open":
			route_opened.emit(s, str(rec["data"].get("variant", "trail")))
		"facility_built":
			facility_built.emit(s, str(rec["data"].get("facility", "rest_hut")))

## 「みどりさんが先に欠けた石板を見つけていました」
func reject_text(rec: Dictionary, reason: String) -> String:
	var s := StringName(rec["subject"])
	var n := HistoryData.name_of(s)
	match rec["kind"]:
		"found":
			var who := _first_name(&"found", s)
			return "%sさんが先に%sを見つけていました" % [who, n] if who != "" else "%sはもう見つかっていました" % n
		"study_start":
			var info := subject_info(s)
			if info["stage"] >= 3 and info["solver_name"] != "":
				return "%sさんが先に%sを解明していました" % [info["solver_name"], n]
			if info["studying"] != null:
				return "%sさんが先に%sの解明に取りかかっていました" % [info["studying"]["actor"]["name"], n]
			return "%sの研究は始められなかった" % n
	return "記録できなかった（%s）" % reason

func _first_name(kind: StringName, s: StringName) -> String:
	for r in records({"kinds": [kind], "subject": s}):
		return str(r["actor"]["name"])
	return ""

# --- joining --------------------------------------------------------------------------

## Signs in (once per PC / save) and joins the world of the pass phrase. On success this
## service is that world's (call to_dict to keep it). Returns {ok, reason, world_name}.
func join_world(code: String, name: String) -> Dictionary:
	if client == null:
		return {"ok": false, "reason": "offline"}
	if not client.is_signed_in() and not await client.sign_in_anon():
		return {"ok": false, "reason": "offline"}
	var r: Dictionary = await client.rpc_call("join_world", {"p_code": code, "p_name": name, "p_build": OnlineConfig.build()})
	if not r["ok"]:
		return {"ok": false, "reason": r["reason"]}
	var d = r["data"]
	if not d is Dictionary:
		return {"ok": false, "reason": "invalid"}
	if not d.get("ok", false):
		return {"ok": false, "reason": str(d.get("reason", "invalid"))}
	if int(d.get("seed", 0)) != world_seed() or int(d.get("v", 0)) != HistoryData.RECORD_VERSION:
		return {"ok": false, "reason": "old_build"}
	reset()
	world_id = str(d["world_id"])
	world_name = str(d.get("world_name", ""))
	my_name = str(d.get("name", name))
	_me_id = str(d.get("actor_id", ""))
	need_backfill = true
	_set_time(float(d.get("t", 0.0)))
	_set_online(true)
	return {"ok": true, "reason": "", "world_name": world_name}

## The line shown for a join answer.
static func join_message(reason: String) -> String:
	match reason:
		"bad_code":
			return "合言葉がちがいます"
		"rate_limited":
			return "試しすぎです。1分ほど待ってから入れてください"
		"old_build":
			return "新しい版が要ります。新しい版を入れてください"
		"invalid":
			return "名前を入れてください（12文字まで）"
		"offline", "auth":
			return "つながりませんでした。ネットの接続を確かめてください"
	return "入れませんでした（%s）" % reason

# --- rest huts (each player's own cooldown) -------------------------------------------

func rest_wait(route: StringName) -> float:
	if not rest_used.has(route):
		return 0.0
	return maxf(0.0, rest_used[route] + HistoryData.REST_COOLDOWN - now())

func use_rest(route: StringName) -> bool:
	if rest_wait(route) > 0.0 or route_info(route)["facility"] != "rest_hut":
		return false
	rest_used[route] = now()
	return true

# --- saving -----------------------------------------------------------------------------

func reset() -> void:
	_log = []
	_rids = {}
	_seq = 0
	_clock = 0.0
	_counters = {}
	_state = null
	_outbox = []
	_pending = {}
	_pending_n = 0
	_server_seq = 0
	_first_sync = true
	_blocked = ""
	rest_used = {}
	world_id = ""
	world_name = ""
	_me_id = ""
	my_name = "あなた"
	need_backfill = false
	_session_saved = {}
	_set_time(0.0)

func last_seq() -> int:
	return _server_seq

func to_dict() -> Dictionary:
	var rest := {}
	for k in rest_used:
		rest[String(k)] = rest_used[k]
	var confirmed := _log.filter(func(r): return not _pending.has(r["rid"]))
	return {"v": HistoryData.SAVE_VERSION, "world": world_seed(), "world_id": world_id, "world_name": world_name,
		"me": {"id": _me_id, "name": my_name}, "session": client.session() if client != null and client.is_signed_in() else _session_saved,
		"seq": _server_seq, "t": now(), "counter": int(_counters.get(_me_id, 0)), "log": confirmed.duplicate(true),
		"outbox": _outbox.map(func(x): return {"rec": x["rec"].duplicate(true), "quiet": x["quiet"]}),
		"rest": rest, "need_backfill": need_backfill}

## Restores the cached chronicle, the outbox (as provisional records again) and the login.
## Returns false (and stays empty) when `d` is not a joined shared world of this seed.
func from_dict(d) -> bool:
	reset()
	if not d is Dictionary or not (d.get("world") is int or d.get("world") is float) or int(d["world"]) != world_seed():
		return false
	var m = d.get("me")
	if not d.get("world_id") is String or d["world_id"] == "" or not m is Dictionary or not str(m.get("id", "")).begins_with("p-"):
		return false
	world_id = d["world_id"]
	world_name = str(d.get("world_name", ""))
	_me_id = str(m["id"])
	my_name = str(m.get("name", "あなた")).left(12)
	need_backfill = bool(d.get("need_backfill", false))
	_session_saved = d.get("session") if d.get("session") is Dictionary else {}
	if client != null:
		client.restore(_session_saved)
	var t := 0.0
	var raw = d.get("log", [])
	if raw is Array:
		for r in raw:
			var rec := _clean(r)
			if rec.is_empty() or _rids.has(rec["rid"]):
				continue
			_log.append(rec)
			_rids[rec["rid"]] = true
			_server_seq = maxi(_server_seq, int(rec["seq"]))
			t = maxf(t, rec["t"])
	var counter := int(d.get("counter", 0)) if (d.get("counter") is int or d.get("counter") is float) else 0
	var box = d.get("outbox", [])
	if box is Array:
		for item in box:
			if not item is Dictionary:
				continue
			var rec := _clean(item.get("rec"))
			if rec.is_empty() or _rids.has(rec["rid"]) or rec["actor"]["id"] != _me_id:
				continue
			_pending_n += 1
			rec["seq"] = PENDING_SEQ + _pending_n
			_log.append(rec)
			_rids[rec["rid"]] = true
			_pending[rec["rid"]] = true
			_outbox.append({"rec": rec, "quiet": bool(item.get("quiet", false))})
			counter = maxi(counter, str(rec["rid"]).get_slice("-", 2).to_int())
	_counters[_me_id] = counter
	for rec in _log:
		_note_rid(rec)
	var st = d.get("t")
	_set_time(maxf(t, float(st)) if (st is float or st is int) and not is_nan(float(st)) else t)
	var rest = d.get("rest")
	if rest is Dictionary:
		for k in rest:
			if not HistoryData.route(StringName(str(k))).is_empty() and (rest[k] is float or rest[k] is int):
				rest_used[StringName(str(k))] = float(rest[k])
	_sort()
	return true

## A checked copy of one record from the server or the save, or {}.
func _clean(r) -> Dictionary:
	if not r is Dictionary:
		return {}
	var kind := StringName(str(r.get("kind", "")))
	if not kind in HistoryData.KINDS or not r.get("rid") is String or r["rid"] == "" or not _valid_actor(r.get("actor")):
		return {}
	var t = r.get("t")
	var seq = r.get("seq")
	if not (t is int or t is float) or is_nan(float(t)) or is_inf(float(t)) or not (seq is int or seq is float):
		return {}
	var data: Dictionary = r.get("data") if r.get("data") is Dictionary else {}
	if kind == &"study_start" and not (data.get("ready_t") is int or data.get("ready_t") is float):
		return {}
	var at = r.get("at")
	return {"v": HistoryData.RECORD_VERSION, "rid": r["rid"], "seq": int(seq), "world": world_seed(),
		"actor": {"id": str(r["actor"]["id"]), "name": str(r["actor"]["name"]), "kind": str(r["actor"]["kind"])},
		"kind": String(kind), "subject": str(r.get("subject", "")), "t": float(t),
		"at": int(at) if (at is int or at is float) else 0, "data": data.duplicate(true)}
