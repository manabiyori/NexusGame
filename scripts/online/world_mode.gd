class_name WorldMode
extends RefCounted
## 4-8: whose history the game shows. LOCAL = one's own world (the history of 4-2, saved as
## before in extra["history"]); SHARED = the shared world on the server (RemoteHistoryService,
## saved in extra["shared_history"]). The two histories never mix; the hero (levels, items,
## the map) is the same in both. extra["history_mode"] says which one is played.

enum { LOCAL, SHARED }

const LOCAL_SCRIPT := preload("res://scripts/history/local_history_service.gd")
const REMOTE_SCRIPT := preload("res://scripts/history/remote_history_service.gd")
## Dev (--shared=fake): the stand-in server, shared by every dev save on this PC.
const FAKE_PATH := "user://fake_supabase.json"
const FAKE_CODE := "fake"

## The mode of a save (an old save, or one without a joined shared world, is LOCAL).
static func mode_of(extra: Dictionary) -> int:
	if str(extra.get("history_mode", "")) == "shared" and joined(extra):
		return SHARED
	return LOCAL

## True when the save holds a joined shared world.
static func joined(extra: Dictionary) -> bool:
	var d = extra.get("shared_history")
	return d is Dictionary and str(d.get("world_id", "")) != "" and d.get("me") is Dictionary

static func shared_name(extra: Dictionary) -> String:
	var d = extra.get("shared_history")
	return str(d.get("world_name", "")) if d is Dictionary else ""

static func label(extra: Dictionary) -> String:
	if mode_of(extra) == SHARED:
		var n := shared_name(extra)
		return "みんなの世界" + ("：" + n if n != "" else "")
	return "ひとりの世界"

## The connection: the real server, or the stand-in for dev runs and tests.
static func make_client(fake := false):
	if fake:
		var f := FakeSupabase.open_file(FAKE_PATH)
		f.db["real_clock"] = true
		return f
	var c := SupabaseClient.from_config()
	if OS.get_cmdline_user_args().has("--shared-offline"): # dev: the server can't be reached
		c.url = "https://127.0.0.1:9"
	return c

## Puts the right service on `h` (the History autoload) and loads that world's history from the
## save. Call before anything connects to `h` (set_script resets it). Returns the mode used.
static func install(h: Node, extra: Dictionary, client = null) -> int:
	var mode := mode_of(extra)
	for c in h.get_children(): # the previous shared world's connection
		h.remove_child(c)
		c.queue_free()
	var want: Script = REMOTE_SCRIPT if mode == SHARED else LOCAL_SCRIPT
	if h.get_script() != want:
		h.set_script(want)
	if mode == SHARED:
		h.setup(client if client != null else make_client())
		if not h.from_dict(extra.get("shared_history")):
			extra["history_mode"] = "local"
			return install(h, extra)
	HistoryText.shared = mode == SHARED
	HistoryText.my_id = h.me()["id"] if mode == SHARED else ""
	return mode

## Writes the history being played into its own key (the other world's key is left alone).
static func store(h: Node, extra: Dictionary) -> void:
	if h is RemoteHistoryService:
		extra["shared_history"] = h.to_dict()
		extra["history_mode"] = "shared"
	else:
		extra["history"] = h.to_dict()
		extra["history_mode"] = "local"

## Chooses the world for the next start (after store()). SHARED needs a joined world.
static func choose(extra: Dictionary, mode: int, shared_dict := {}) -> bool:
	if not shared_dict.is_empty():
		extra["shared_history"] = shared_dict
	if mode == SHARED and not joined(extra):
		return false
	extra["history_mode"] = "shared" if mode == SHARED else "local"
	return true

static func backfill_text(n: int) -> String:
	return "あなたの %d の発見を世界に記しました" % n

static func caught_up_text(n: int) -> String:
	return "留守のあいだに %d の出来事" % n

## Dev (--shared=fake): makes sure the save has joined the stand-in world (made on first use).
## Works without waiting because the stand-in answers at once.
static func dev_fake_join(extra: Dictionary, name: String) -> void:
	var f = make_client(true)
	if f.db["worlds"].is_empty():
		FakeSupabase.create_world(f.db, "ためしの世界", FAKE_CODE)
		f.db["worlds"][f.db["worlds"].keys()[0]]["created"] = Time.get_unix_time_from_system()
		f.save_file()
	var d = extra.get("shared_history")
	if joined(extra) and f.db["worlds"].has(str(d.get("world_id", ""))):
		extra["history_mode"] = "shared"
		return
	var r := RemoteHistoryService.new()
	r.setup(f)
	if d is Dictionary:
		f.restore(d.get("session", {}))
	var res = r.call("join_world", FAKE_CODE, name)
	if res is Dictionary and res.get("ok", false):
		choose(extra, SHARED, r.to_dict())
	else:
		push_warning("[online] fake join failed: %s" % str(res))
	r.free()
