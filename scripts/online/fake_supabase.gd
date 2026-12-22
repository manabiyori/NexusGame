class_name FakeSupabase
extends RefCounted
## A Supabase stand-in in memory for tests and dev runs (--shared=fake). Same calls as
## SupabaseClient and the same answers as server/supabase/002_rpc.sql. Several FakeSupabase
## objects that share one `db` are several players on one server. The clock is db["now"]
## (moved by hand in tests) or the real time when db["real_clock"] is true.

var db: Dictionary
var uid := ""
var online := true
## Dev: the db is read before and written after every call, so separate runs share it.
var path := ""

static func new_db() -> Dictionary:
	return {"worlds": {}, "members": {}, "records": [], "seq": 0, "attempts": [], "now": 0.0, "real_clock": false}

func _init(p_db := {}) -> void:
	db = p_db if not p_db.is_empty() else new_db()

static func open_file(p_path: String) -> FakeSupabase:
	var f := FakeSupabase.new()
	f.path = p_path
	f._load()
	return f

func _load() -> void:
	if path == "" or not FileAccess.file_exists(path):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	if d is Dictionary and d.get("records") is Array:
		db.clear()
		db.merge(d, true)

func save_file() -> void:
	if path == "":
		return
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(db))

## Makes a world (the SQL insert of the README). Returns its id.
static func create_world(p_db: Dictionary, name: String, code: String, seed := GameConfig.NEXUS_SEED,
		v := HistoryData.RECORD_VERSION, min_build := 1) -> String:
	var id := _uuid()
	p_db["worlds"][id] = {"id": id, "name": name, "hash": code.sha256_text(), "seed": seed, "v": v,
		"min_build": min_build, "created": _clock(p_db)}
	return id

static func _uuid() -> String:
	var r := RandomNumberGenerator.new()
	r.randomize()
	return "%08x-%04x-4%03x-a%03x-%012x" % [r.randi(), r.randi() & 0xffff, r.randi() & 0xfff, r.randi() & 0xfff,
		(r.randi() << 16) | (r.randi() & 0xffff)]

static func _clock(p_db: Dictionary) -> float:
	return Time.get_unix_time_from_system() if p_db.get("real_clock", false) else float(p_db.get("now", 0.0))

# --- the client side (same as SupabaseClient) ------------------------------------------

func configured() -> bool:
	return true

func sign_in_anon() -> bool:
	if not online:
		return false
	uid = _uuid()
	return true

func is_signed_in() -> bool:
	return uid != ""

func user_id() -> String:
	return uid

func session() -> Dictionary:
	return {"user_id": uid, "fake": true}

func restore(s) -> void:
	if s is Dictionary and s.get("user_id") is String:
		uid = s["user_id"]

## {"ok": true, "data": <the function's answer>} or {"ok": false, "reason": "offline"/"auth"}.
func rpc_call(fn: String, args: Dictionary) -> Dictionary:
	if not online:
		return {"ok": false, "reason": "offline"}
	if uid == "":
		return {"ok": false, "reason": "auth"}
	_load()
	var data = null
	match fn:
		"join_world":
			data = _join(str(args.get("p_code", "")), str(args.get("p_name", "")), int(args.get("p_build", 0)))
		"server_now":
			data = _now(str(args.get("p_world", ""))) if _member(str(args.get("p_world", ""))) else null
		"submit":
			data = _submit(str(args.get("p_world", "")), args.get("p_rec", {}))
		"pull":
			data = _pull(str(args.get("p_world", "")), int(args.get("p_since", 0)))
		"settle":
			data = _settle(str(args.get("p_world", "")))
		_:
			return {"ok": false, "reason": "http_404"}
	save_file()
	return {"ok": true, "data": data}

# --- the server side (002_rpc.sql) -----------------------------------------------------

func _actor_id() -> String:
	return "p-" + uid.replace("-", "")

func _now(wid: String) -> float:
	return _clock(db) - float(db["worlds"][wid]["created"])

func _member(wid: String) -> bool:
	return db["members"].has("%s/%s" % [wid, uid])

static func _res(ok: bool, reason: String, rec := {}) -> Dictionary:
	return {"ok": ok, "reason": reason, "rec": rec}

func _join(code: String, name: String, build: int) -> Dictionary:
	var t := _clock(db)
	var tries := 0
	for at in db["attempts"]:
		if at[0] == uid and float(at[1]) > t - 60.0:
			tries += 1
	if tries >= 5:
		return {"ok": false, "reason": "rate_limited"}
	db["attempts"].append([uid, t])
	name = name.strip_edges().left(12)
	if name == "":
		return {"ok": false, "reason": "invalid"}
	var w = null
	for id in db["worlds"]:
		if db["worlds"][id]["hash"] == code.sha256_text():
			w = db["worlds"][id]
	if w == null:
		return {"ok": false, "reason": "bad_code"}
	if build < int(w["min_build"]):
		return {"ok": false, "reason": "old_build", "seed": w["seed"], "v": w["v"], "min_build": w["min_build"]}
	db["members"]["%s/%s" % [w["id"], uid]] = name
	return {"ok": true, "reason": "", "world_id": w["id"], "world_name": w["name"], "seed": w["seed"], "v": w["v"],
		"min_build": w["min_build"], "actor_id": _actor_id(), "name": name, "t": _now(w["id"])}

func _rows(wid: String) -> Array:
	return db["records"].filter(func(r): return r["world_id"] == wid)

func _has(wid: String, kind: String, subject: String) -> bool:
	for r in _rows(wid):
		if r["kind"] == kind and r["subject"] == subject:
			return true
	return false

## Same as _studying() in the SQL: a study_start with no later study_done / study_yield by its actor.
func _studying_rows(wid: String, subject := "") -> Array:
	var out := []
	var rows := _rows(wid)
	for s in rows:
		if s["kind"] != "study_start" or (subject != "" and s["subject"] != subject):
			continue
		var ended := false
		for e in rows:
			if e["subject"] == s["subject"] and e["kind"] in ["study_done", "study_yield"] and e["actor"]["id"] == s["actor"]["id"] and int(e["seq"]) > int(s["seq"]):
				ended = true
				break
		if not ended:
			out.append(s)
	return out

func _insert(wid: String, rid: String, actor: Dictionary, kind: String, subject: String, t: float, data: Dictionary) -> Dictionary:
	for r in _rows(wid):
		if r["rid"] == rid:
			return {}
		if kind in ["found", "listed", "route_open", "facility_built"] and r["kind"] == kind and r["subject"] == subject:
			return {} # the unique index
	db["seq"] = int(db["seq"]) + 1
	var w: Dictionary = db["worlds"][wid]
	var row := {"world_id": wid, "user_id": uid if actor["kind"] == "player" else "", "v": int(w["v"]), "rid": rid,
		"seq": int(db["seq"]), "world": int(w["seed"]), "actor": actor.duplicate(), "kind": kind, "subject": subject, "t": t,
		"at": int(Time.get_unix_time_from_system()), "data": data.duplicate(true)}
	db["records"].append(row)
	return row

static func _out(row: Dictionary) -> Dictionary:
	var r := row.duplicate(true)
	r.erase("world_id")
	r.erase("user_id")
	return r

func _submit(wid: String, rec) -> Dictionary:
	if not _member(wid):
		return _res(false, "not_member")
	if not rec is Dictionary:
		return _res(false, "invalid")
	var w: Dictionary = db["worlds"][wid]
	if int(rec.get("v", 0)) != int(w["v"]) or int(rec.get("build", 0)) < int(w["min_build"]):
		return _res(false, "old_build")
	var aid := _actor_id()
	var rid := str(rec.get("rid", ""))
	if rid == "" or rid.length() > 80:
		return _res(false, "invalid")
	for r in _rows(wid):
		if r["rid"] == rid:
			return _res(true, "", _out(r)) if r["actor"]["id"] == aid else _res(false, "invalid")
	var k := str(rec.get("kind", ""))
	var subj := str(rec.get("subject", ""))
	var d: Dictionary = rec.get("data") if rec.get("data") is Dictionary else {}
	if not k in ["found", "study_start", "route_walked", "milestone", "ecology"]:
		return _res(false, "invalid")
	var nowt := _now(wid)
	match k:
		"found":
			if subj == "":
				return _res(false, "invalid")
			if _has(wid, "found", subj):
				return _res(false, "duplicate")
		"study_start":
			if not _has(wid, "found", subj):
				return _res(false, "locked")
			if _has(wid, "listed", subj):
				return _res(false, "duplicate")
			if not _studying_rows(wid, subj).is_empty():
				return _res(false, "busy")
			if not (d.get("duration") is float or d.get("duration") is int):
				return _res(false, "invalid")
			var dur := clampf(float(d["duration"]), 0.0, 86400.0)
			d = {"ready_t": nowt + dur, "actor_xp": true, "duration": dur}
		"route_walked":
			if not _has(wid, "route_open", subj):
				return _res(false, "locked")
			for r in _rows(wid):
				if r["kind"] == "route_walked" and r["subject"] == subj and r["actor"]["id"] == aid:
					return _res(false, "duplicate")
		"milestone":
			subj = ""
	var name: String = db["members"]["%s/%s" % [wid, uid]]
	var row := _insert(wid, rid, {"id": aid, "name": name, "kind": "player"}, k, subj, nowt, d)
	return _res(true, "", _out(row))

func _pull(wid: String, since: int):
	if not _member(wid):
		return null
	var out := []
	for r in _rows(wid):
		if int(r["seq"]) > since and out.size() < 500:
			out.append(_out(r))
	out.sort_custom(func(x, y): return int(x["seq"]) < int(y["seq"]))
	return out

func _settle(wid: String) -> int:
	if not _member(wid):
		return 0
	var w: Dictionary = db["worlds"][wid]
	var nowt := _now(wid)
	var cnt := 0
	var due := _studying_rows(wid).filter(func(s): return float(s["data"].get("ready_t", INF)) <= nowt)
	due.sort_custom(func(x, y): return [float(x["data"]["ready_t"]), int(x["seq"])] < [float(y["data"]["ready_t"]), int(y["seq"])])
	var world := HistoryData.world_actor()
	for s in due:
		var rt := float(s["data"]["ready_t"])
		if not _insert(wid, "%d-w%d-done" % [int(w["seed"]), int(s["seq"])], s["actor"], "study_done", s["subject"], rt, {}).is_empty():
			cnt += 1
		if not _insert(wid, "%d-w%d-listed" % [int(w["seed"]), int(s["seq"])], world, "listed", s["subject"], rt,
				{"solver": s["actor"]["id"], "solver_name": s["actor"]["name"], "key": s["subject"]}).is_empty():
			cnt += 1
	var routes := HistoryData.ROUTES.duplicate()
	routes.sort_custom(func(x, y): return String(x["id"]) < String(y["id"]))
	for rd in routes:
		var id := String(rd["id"])
		if not _has(wid, "route_open", id):
			var n := 0
			var lt := -INF
			for r in _rows(wid):
				if r["kind"] == "listed" and StringName(r["subject"]) in rd["keys"]:
					n += 1
					lt = maxf(lt, float(r["t"]))
			if n == rd["keys"].size() and lt + HistoryData.ROUTE_OPEN_DELAY <= nowt:
				if not _insert(wid, "%d-w-open-%s" % [int(w["seed"]), id], world, "route_open", id, lt + HistoryData.ROUTE_OPEN_DELAY,
						{"variant": rd["variant"]}).is_empty():
					cnt += 1
		elif not _has(wid, "facility_built", id):
			var ft := INF
			for r in _rows(wid):
				if r["kind"] == "route_walked" and r["subject"] == id:
					ft = minf(ft, float(r["t"]))
			if ft < INF and ft + HistoryData.FACILITY_DELAY <= nowt:
				if not _insert(wid, "%d-w-built-%s" % [int(w["seed"]), id], world, "facility_built", id, ft + HistoryData.FACILITY_DELAY,
						{"facility": rd["facility"]}).is_empty():
					cnt += 1
	return cnt
