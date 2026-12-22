extends TestCase
## Online history (Task 1): the server SQL can't run here (no Postgres), so this checks the
## parts that must match the game: the functions, the first-come unique rules, RLS, the route
## table and delays, and that no admin key is in it.

const SCHEMA := "res://server/supabase/001_schema.sql"
const RPC := "res://server/supabase/002_rpc.sql"

func _read(path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	assert_true(f != null, "open " + path)
	return f.get_as_text() if f else ""

func test_files_exist_and_functions() -> void:
	var rpc := _read(RPC)
	for fn in ["join_world(p_code text, p_name text, p_build int", "server_now(p_world uuid)", "submit(p_world uuid, p_rec jsonb)",
			"pull(p_world uuid, p_since bigint)", "settle(p_world uuid)"]:
		assert_true(rpc.contains("create or replace function public." + fn), fn)
	for reason in ["duplicate", "busy", "locked", "invalid", "not_member", "bad_code", "rate_limited", "old_build"]:
		assert_true(rpc.contains("'%s'" % reason), reason)
	assert_true(rpc.contains("security definer"), "RPC runs as definer")
	assert_true(rpc.contains("interval '1 minute'") and rpc.contains("tries >= 5"), "join rate limit")
	assert_true(rpc.contains("extensions.crypt("), "code checked by hash")
	assert_true(rpc.contains("coalesce(jsonb_typeof(d->'duration'), '') <> 'number'"), "missing duration is invalid (null would slip through)")

func test_unique_rules() -> void:
	var s := _read(SCHEMA)
	assert_true(s.contains("unique (world_id, rid)"), "rid unique per world")
	assert_true(s.contains("where kind in ('found', 'listed', 'route_open', 'facility_built')"), "first-come kinds")
	assert_true(s.contains("records_walk_once"), "one walk per actor")
	for t in ["worlds", "members", "records", "join_attempts"]:
		assert_true(s.contains("create table if not exists public.%s" % t), t)
		assert_true(s.contains("alter table public.%s" % t) and s.contains("enable row level security"), "rls " + t)
	assert_true(s.contains("seed") and s.contains("min_build"), "version columns")

func test_routes_match_game() -> void:
	var s := _read(SCHEMA)
	for r in HistoryData.ROUTES:
		var keys: Array = r["keys"].map(func(k): return "'%s'" % k)
		var row := "('%s'," % r["id"]
		var at := s.find(row)
		assert_true(at >= 0, "route row %s" % r["id"])
		var line := s.substr(at, s.find("\n", at) - at)
		assert_true(line.contains("array[%s]" % ", ".join(keys)), "keys of %s: %s" % [r["id"], line])
		assert_true(line.contains("'%s'" % r["facility"]), "facility of %s" % r["id"])
		assert_true(line.contains("'%s'" % r["variant"]), "variant of %s" % r["id"])

func test_delays_match_game() -> void:
	var rpc := _read(RPC)
	assert_true(rpc.contains("route_open_delay constant float8 := %d;" % int(HistoryData.ROUTE_OPEN_DELAY)), "open delay")
	assert_true(rpc.contains("facility_delay constant float8 := %d;" % int(HistoryData.FACILITY_DELAY)), "facility delay")
	assert_true(rpc.contains("'world', '%s', 'world'" % HistoryData.world_actor()["name"]), "world actor name")

func test_no_admin_key() -> void:
	for p in [SCHEMA, RPC, "res://server/supabase/README.md"]:
		var t := _read(p).to_lower()
		assert_true(not t.contains("service_role\""), p)
		assert_true(not t.contains("eyj"), "no JWT in " + p)
