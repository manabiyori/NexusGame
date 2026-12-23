class_name SupabaseClient
extends Node
## Talks to Supabase over HTTPS with HTTPRequest (no add-ons): anonymous sign-in, token refresh
## and RPC calls. Same calls as FakeSupabase. Only the public anon key is used; the login
## (session) is kept in the save so a copied save is the same person on another PC.

const TIMEOUT := 10.0

var url := ""
var anon_key := ""
## {access_token, refresh_token, expires_at (unix s), user_id}
var _session := {}

static func from_config() -> SupabaseClient:
	var c := SupabaseClient.new()
	var cfg := OnlineConfig.load_cfg()
	c.url = cfg["url"]
	c.anon_key = cfg["anon_key"]
	return c

func configured() -> bool:
	return url != "" and anon_key != ""

func is_signed_in() -> bool:
	return str(_session.get("refresh_token", "")) != ""

func user_id() -> String:
	return str(_session.get("user_id", ""))

func session() -> Dictionary:
	return _session.duplicate()

func restore(s) -> void:
	_session = {}
	if s is Dictionary and s.get("refresh_token") is String and s.get("user_id") is String:
		_session = {"access_token": str(s.get("access_token", "")), "refresh_token": s["refresh_token"],
			"expires_at": float(s.get("expires_at", 0.0)) if (s.get("expires_at") is float or s.get("expires_at") is int) else 0.0,
			"user_id": s["user_id"]}

func _headers(auth := true) -> PackedStringArray:
	var h := PackedStringArray(["Content-Type: application/json", "apikey: " + anon_key])
	if auth and str(_session.get("access_token", "")) != "":
		h.append("Authorization: Bearer " + str(_session["access_token"]))
	else:
		h.append("Authorization: Bearer " + anon_key)
	return h

## A new anonymous user (one per PC / save).
func sign_in_anon() -> bool:
	if not configured():
		return false
	var r := await _post(url + "/auth/v1/signup", _headers(false), {})
	return _take_session(r)

func _refresh() -> bool:
	if not is_signed_in():
		return false
	var r := await _post(url + "/auth/v1/token?grant_type=refresh_token", _headers(false), {"refresh_token": _session["refresh_token"]})
	return _take_session(r)

func _take_session(r: Dictionary) -> bool:
	if r["code"] < 200 or r["code"] >= 300 or not r["json"] is Dictionary:
		return false
	var j: Dictionary = r["json"]
	if not j.get("access_token") is String or not j.get("refresh_token") is String:
		return false
	var uid := ""
	if j.get("user") is Dictionary:
		uid = str(j["user"].get("id", ""))
	_session = {"access_token": j["access_token"], "refresh_token": j["refresh_token"],
		"expires_at": Time.get_unix_time_from_system() + float(j.get("expires_in", 3600)), "user_id": uid if uid != "" else user_id()}
	return true

## {"ok": true, "data": <answer>} or {"ok": false, "reason": "offline" / "auth" / "http_<code>"}.
func rpc_call(fn: String, args: Dictionary) -> Dictionary:
	if not configured():
		return {"ok": false, "reason": "offline"}
	if not is_signed_in():
		return {"ok": false, "reason": "auth"}
	if float(_session.get("expires_at", 0.0)) - Time.get_unix_time_from_system() < 60.0:
		await _refresh()
	var r := await _post(url + "/rest/v1/rpc/" + fn, _headers(), args)
	if r["code"] == 401 and await _refresh():
		r = await _post(url + "/rest/v1/rpc/" + fn, _headers(), args)
	if r["code"] == 0:
		return {"ok": false, "reason": "offline"}
	if r["code"] == 401:
		return {"ok": false, "reason": "auth"}
	if r["code"] < 200 or r["code"] >= 300:
		return {"ok": false, "reason": "http_%d" % r["code"]}
	return {"ok": true, "data": r["json"]}

## {code (0 = no answer), json}
## The wait is counted here, not with HTTPRequest.timeout: its timer counts the frame's delta,
## and the first frame after building the world (several seconds) used to end a request at once.
func _post(to: String, headers: PackedStringArray, body: Dictionary) -> Dictionary:
	var req := HTTPRequest.new()
	add_child(req)
	var err := req.request(to, headers, HTTPClient.METHOD_POST, JSON.stringify(body))
	if err != OK:
		print("[online] request failed to start (%s): %s" % [error_string(err), _path(to)])
		req.queue_free()
		return {"code": 0, "json": null}
	var box := []
	req.request_completed.connect(func(a, b, c, d): box.append([a, b, c, d]), CONNECT_ONE_SHOT)
	var waited := 0.0
	while box.is_empty():
		await get_tree().process_frame
		waited = wait_step(waited, get_process_delta_time())
		if box.is_empty() and waited >= TIMEOUT:
			req.cancel_request()
			box.append([HTTPRequest.RESULT_TIMEOUT, 0, PackedStringArray(), PackedByteArray()])
	var res: Array = box[0]
	req.queue_free()
	if res[0] != HTTPRequest.RESULT_SUCCESS:
		print("[online] no answer (result %d): %s" % [res[0], _path(to)])
		return {"code": 0, "json": null}
	var text: String = (res[3] as PackedByteArray).get_string_from_utf8()
	if int(res[1]) >= 300:
		print("[online] http %d: %s %s" % [res[1], _path(to), text.left(200)])
	return {"code": int(res[1]), "json": JSON.parse_string(text) if text != "" else null}

## One frame of waiting; a long frame (the game was busy, not the network) counts as at most MAX_STEP.
const MAX_STEP := 0.25
static func wait_step(waited: float, delta: float) -> float:
	return waited + clampf(delta, 0.0, MAX_STEP)

## The part of a URL that is safe to log (no host).
static func _path(to: String) -> String:
	var i := to.find("/", to.find("//") + 2)
	return to.substr(i) if i >= 0 else to
