extends TestCase
## The three tech tools: 夜灯 (lamp), 遠見の筒 (far-seeing tube), 方位石 (bearing stone).

var _toasts: Array = []
var _reveals: Array = []
var _found: Array = []

func _tools(owned := [&"lamp", &"scope", &"bearing"]) -> FieldTools:
	var t := FieldTools.new()
	t.studies = Studies.new()
	t.studies.tools = owned.duplicate()
	t.studies.tool_sel = owned[0] if not owned.is_empty() else &""
	t.camera = Camera3D.new()
	t.camera.fov = 70.0
	t.view_dir = func(): return Vector3(0, 0, -1)
	t.view_pos = func(): return Vector3.ZERO
	t.on_screen = func(_p): return true
	_toasts = []
	_reveals = []
	_found = []
	t.toast.connect(func(s): _toasts.append(s))
	t.reveal = func(p, r): _reveals.append([p, r])
	t.dungeon_found = func(id): _found.append(id)
	return t

func _done(t: FieldTools) -> void:
	t.camera.free()
	t.free()

func test_lamp_toggles_and_range() -> void:
	var t := _tools()
	t.use()
	assert_true(t.lamp_on)
	assert_near(t.light.omni_range, 14.0)
	assert_true(not t.light.shadow_enabled)
	t.studies.set_level(&"tech", 5)
	t.tick(0.1, false)
	assert_near(t.light.omni_range, 18.0)
	t.use()
	assert_true(not t.lamp_on)
	assert_eq(_toasts, ["夜灯をともした", "夜灯を消した"])
	_done(t)

func test_use_without_tool() -> void:
	var t := _tools([])
	t.use()
	assert_eq(_toasts, ["道具を持っていない（［L］学問帳の技術で作れる）"])
	_done(t)

func test_scope_zooms_while_held() -> void:
	var t := _tools([&"scope"])
	for i in 10:
		t.tick(0.05, true)
	assert_near(t.camera.fov, 70.0 * 0.35, 0.5, "zoomed in")
	assert_true(t.scoping)
	for i in 10:
		t.tick(0.05, false)
	assert_near(t.camera.fov, 70.0, 0.01, "back")
	assert_true(not t.scoping)
	_done(t)

func test_scope_reveals_after_warmup() -> void:
	var t := _tools([&"scope"])
	t.spot_targets = func(): return []
	for i in 9: # 0.45 s
		t.tick(0.05, true)
	assert_eq(_reveals.size(), 0)
	t.tick(0.06, true)
	assert_eq(_reveals.size(), 3)
	assert_near(_reveals[0][0].z, -50.0, 0.01)
	assert_near(_reveals[2][0].z, -130.0, 0.01)
	assert_near(_reveals[0][1], 24.0)
	_done(t)

func test_scope_far_with_tech_7() -> void:
	var t := _tools([&"scope"])
	t.studies.set_level(&"tech", 7)
	t.spot_targets = func(): return []
	for i in 11:
		t.tick(0.05, true)
	assert_near(_reveals[2][0].z, -170.0, 0.01)
	_done(t)

func test_scope_finds_dungeon_after_one_second() -> void:
	var t := _tools([&"scope"])
	var gate := {"id": &"small_3", "pos": Vector3(0, 0, -100), "kind": &"dungeon", "name": "古井戸の底"}
	var plant := {"id": &"moon_drop", "pos": Vector3(10, 0, -60), "kind": &"discovery", "name": "?"}
	var far := {"id": &"far_one", "pos": Vector3(0, 0, -400), "kind": &"dungeon", "name": "遠い"}
	t.spot_targets = func(): return [gate, plant, far]
	for i in 20: # 1.0 s: marks appear at 0.5 s
		t.tick(0.05, true)
	assert_eq(t.marks.size(), 2, "far one is out of range")
	assert_eq(_found, [])
	assert_near(t.studies.xp[&"tech"], 20.0, 0.001, "+10 for each newly marked")
	for i in 22:
		t.tick(0.05, true)
	assert_eq(_found, [&"small_3"])
	assert_true(_toasts.has("古井戸の底 を見つけた（地図に記した）"))
	assert_near(t.studies.xp[&"tech"], 20.0, 0.001, "once per target")
	_done(t)

func test_scope_not_in_dungeon_or_riding() -> void:
	var t := _tools([&"scope"])
	t.in_dungeon = true
	t.tick(0.05, true)
	t.tick(0.3, true)
	assert_near(t.camera.fov, 70.0)
	assert_eq(_toasts, ["ここでは使えない"])
	t.in_dungeon = false
	t.riding = true
	t.tick(0.05, false)
	t.tick(0.05, true)
	assert_eq(_toasts[-1], "馬を降りて使う")
	_done(t)

func test_bearing_picks_nearest_unfound() -> void:
	var c := [{"id": &"a", "pos": Vector3(0, 0, 300)}, {"id": &"b", "pos": Vector3(100, 0, 0)}, {"id": &"c", "pos": Vector3(0, 0, -200)}]
	assert_eq(FieldTools.nearest(Vector3.ZERO, c, 350.0)["id"], &"b")
	assert_true(FieldTools.nearest(Vector3.ZERO, c, 50.0).is_empty())

func test_bearing_use_and_cooldown() -> void:
	var t := _tools([&"bearing"])
	t.bearing_targets = func(): return [{"id": &"far", "pos": Vector3(0, 0, -400)}]
	t.use()
	assert_eq(_toasts[-1], "近くには、まだ見つけていないものがない")
	assert_near(t.bearing_cd, 0.0, 0.001, "no cooldown spent")
	t.bearing_targets = func(): return []
	t.use()
	assert_eq(_toasts[-1], "この島の発見は、すべて集めた")
	t.bearing_targets = func(): return [{"id": &"near", "pos": Vector3(0, 0, -120)}, {"id": &"far", "pos": Vector3(0, 0, -400)}]
	t.use()
	assert_eq(t.bearing_target["id"], &"near")
	assert_near(t.bearing_cd, 45.0)
	assert_near(t.bearing_left, 20.0)
	t.tick(1.0, false)
	t.use()
	assert_eq(t.bearing_target["id"], &"near", "still on cooldown")
	t.on_registered(&"near")
	assert_true(t.bearing_target.is_empty())
	assert_near(t.bearing_cd, 10.0)
	assert_eq(_toasts[-1], "方位石が応えた")
	_done(t)

func test_bearing_tech_8() -> void:
	var t := _tools([&"bearing"])
	t.studies.set_level(&"tech", 8)
	t.bearing_targets = func(): return [{"id": &"far", "pos": Vector3(0, 0, -450)}]
	t.use()
	assert_eq(t.bearing_target["id"], &"far")
	assert_near(t.bearing_cd, 30.0)
	_done(t)

func test_bearing_not_in_dungeon() -> void:
	var t := _tools([&"bearing"])
	t.in_dungeon = true
	t.bearing_targets = func(): return [{"id": &"near", "pos": Vector3(0, 0, -120)}]
	t.use()
	assert_eq(_toasts, ["ここでは使えない"])
	assert_true(t.bearing_target.is_empty())
	_done(t)

func test_blocked_input_changes_nothing() -> void:
	var t := _tools([&"lamp"])
	t.blocked = true
	t.handle_input(true, false, false)
	assert_true(not t.lamp_on, "a menu is open")
	t.blocked = false
	t.handle_input(true, false, false)
	assert_true(t.lamp_on)
	_done(t)

func test_tool_next_cycles() -> void:
	var t := _tools()
	t.handle_input(false, false, true)
	assert_eq(t.studies.tool_sel, &"scope")
	_done(t)
