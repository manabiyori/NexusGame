class_name Studies
extends RefCounted
## The explorer's five studies: experience earned by doing things, levels 1-10, what each level
## unlocks, and every effect the rest of the game reads (always through these methods).
## Separate from the hero's level and the skill tree. Saved in Discovery.extra["studies"].

signal leveled_up(id: StringName, from: int, to: int)
signal changed
## A species earned a star (star 1 = first defeated: the world history's "found").
signal species_star_up(id: StringName, star: int)

## One knob for every experience gain (tuned after play-testing).
static var XP_SCALE := 1.0
const SAVE_VERSION := 1
const CELL_XP := 0.04 ## per newly revealed map cell (25 cells = 1; QA: walking alone was too slow)
const RING_XP := {2: 20.0, 3: 30.0, 4: 40.0}
const GATHER_BUILD_XP := 0.6 ## per tree / rock hit (raised from 0.3: non-builders reach about Lv5)
const BUILD_CAP := 200

var xp := {}
var max_ring := 1
var kills := {}
var boss_first: Array = []
var entered: Array = []
var frags: Array = []
var tools: Array = []
var tool_sel: StringName = &""
var scoped: Array = []
var build_high := 0
var build_types: Array = []
var crafted: Array = [] ## 4-5: smithy gear made from realm materials (tech +20 the first time each)
var steles: Array = [] ## 4-6: city steles read (archaeology +15 the first time each)

func _init() -> void:
	for id in StudyData.ids():
		xp[id] = 0.0

# --- levels ---------------------------------------------------------------------

static func level_for(total: float) -> int:
	var lv := 1
	while lv < StudyData.MAX_LEVEL and total >= StudyData.total_for(lv + 1) - 0.0001:
		lv += 1
	return lv

func level(id: StringName) -> int:
	return level_for(xp.get(id, 0.0))

func xp_in_level(id: StringName) -> float:
	return xp.get(id, 0.0) - StudyData.total_for(level(id))

## Experience still needed for the next level (0 at the top).
func xp_to_next(id: StringName) -> float:
	var lv := level(id)
	if lv >= StudyData.MAX_LEVEL:
		return 0.0
	return StudyData.total_for(lv + 1) - xp.get(id, 0.0)

## Adds experience (scaled by XP_SCALE). Emits one leveled_up for the whole jump. Returns levels gained.
func add_xp(id: StringName, amount: float) -> int:
	if not xp.has(id) or is_nan(amount) or is_inf(amount) or amount <= 0.0:
		return 0
	var before := level(id)
	xp[id] = minf(xp[id] + amount * XP_SCALE, StudyData.total_for(StudyData.MAX_LEVEL))
	var after := level(id)
	changed.emit()
	if after > before:
		leveled_up.emit(id, before, after)
	return after - before

## Dev / tests: put a study at exactly the start of `lv`, without banners.
func set_level(id: StringName, lv: int) -> void:
	if xp.has(id):
		xp[id] = StudyData.total_for(clampi(lv, 1, StudyData.MAX_LEVEL))
		changed.emit()

## True once the level for an unlock key (StudyData.UNLOCKS, e.g. &"obs_tower") is reached.
func unlocked(key: StringName) -> bool:
	for id in StudyData.UNLOCKS:
		for row in StudyData.UNLOCKS[id]:
			if row[1] == key:
				return level(id) >= row[0]
	return false

# --- effects ----------------------------------------------------------------------

func reveal_radius() -> float:
	return 56.0 if unlocked(&"reveal_2") else (48.0 if unlocked(&"reveal_1") else 40.0)

func compass_far(category: StringName) -> float:
	var far := 260.0 if unlocked(&"sense") else 200.0
	if category == &"ruin" and level(&"archaeo") >= 2:
		far *= 1.4
	return far

func dungeon_found_radius() -> float:
	return 60.0 if unlocked(&"track") else 35.0

func reach_radius() -> float:
	return 4.5 if unlocked(&"reach") else 3.0

func show_unknown_marks() -> bool:
	return unlocked(&"unknown_marks")

func heal_mult() -> float:
	var lv := level(&"biology")
	return 1.30 if lv >= 6 else (1.15 if lv >= 2 else 1.0)

## Healing an item gives after the herb knowledge (35 -> 40 -> 45, 100 -> 115 -> 130).
func heal_amount(base: int) -> int:
	return int(floor(base * heal_mult() + 0.01))

func notice_mult() -> float:
	var lv := level(&"biology")
	return 0.8 if lv >= 7 else (0.9 if lv >= 3 else 1.0)

func extra_drop_chance() -> float:
	var lv := level(&"biology")
	return 0.20 if lv >= 8 else (0.10 if lv >= 4 else 0.0)

func species_stars(species: StringName) -> int:
	var n: int = kills.get(species, 0)
	var stars := 0
	for need in StudyData.STAR_KILLS:
		if n >= need:
			stars += 1
	return stars

## Damage multiplier against a monster of `species` (or a dungeon guardian when `boss`).
func damage_mult(species: StringName, boss := false) -> float:
	var k := 1.0
	if not boss and species_stars(species) >= 2:
		k *= 1.10
	if boss:
		var lv := level(&"archaeo")
		k *= 1.10 if lv >= 8 else (1.05 if lv >= 4 else 1.0)
	return k

func drop_bonus(species: StringName) -> float:
	return 0.15 if species_stars(species) >= 3 else 0.0

func gather_bonus(item: StringName) -> int:
	if item == &"wood" and unlocked(&"wood_arm"):
		return 1
	if item == &"stone" and unlocked(&"stone_arm"):
		return 1
	return 0

func base_safe_radius() -> float:
	return 48.0 if unlocked(&"ward_2") else (40.0 if unlocked(&"ward_1") else 32.0)

## A material amount after 無駄のない手 (4 or more: one fewer).
func cost_cut(n: int) -> int:
	return n - 1 if n >= 4 and unlocked(&"thrift") else n

func death_loss_mult(has_base: bool) -> float:
	return 0.5 if has_base and unlocked(&"rest") else 1.0

# --- the base (4-3): every place reads these, never the levels -------------------------

## Creatures one pen hut holds (大きな設備: 4).
func pen_capacity_per_hut() -> int:
	return 4 if unlocked(&"big_devices") else 3

## How far the observation tower sees (m).
func tower_range() -> float:
	return 220.0 if unlocked(&"big_devices") else 160.0

func tower_max() -> int:
	return 3 if unlocked(&"device_parts") else 2

func marker_max() -> int:
	return 3 if unlocked(&"device_parts") else 2

## 晶貨 lost on falling: 10% (half with a base after 拠点の安らぎ), then the skill's cut.
func death_loss(coins: int, has_base: bool, skill_cut: float) -> int:
	return roundi(coins * maxf(0.0, 0.1 * death_loss_mult(has_base) - skill_cut))

func chest_coin_mult() -> float:
	var lv := level(&"archaeo")
	return 1.5 if lv >= 7 else (1.25 if lv >= 3 else 1.0)

func ruin_reward() -> int:
	return 40 if level(&"archaeo") >= 6 else 0

func lamp_range() -> float:
	return 18.0 if level(&"tech") >= 5 else 14.0

func scope_dists() -> Array:
	return [70.0, 120.0, 170.0] if level(&"tech") >= 7 else [50.0, 90.0, 130.0]

func scope_spot_range() -> float:
	return 220.0 if level(&"tech") >= 7 else 150.0

func bearing_range() -> float:
	return 500.0 if level(&"tech") >= 8 else 350.0

func bearing_cooldown() -> float:
	return 30.0 if level(&"tech") >= 8 else 45.0

# --- actions that give experience ---------------------------------------------------

func on_cells(n: int) -> void:
	if n > 0:
		add_xp(&"explore", n * CELL_XP)

## The hero walked into strength ring `tier` (1 near the village .. 4). True the first time.
func on_ring(tier: int) -> bool:
	if tier <= max_ring:
		return false
	var gain := 0.0
	for r in range(max_ring + 1, mini(tier, 4) + 1):
		gain += RING_XP.get(r, 0.0)
	max_ring = mini(tier, 4)
	add_xp(&"explore", gain)
	return true

## A discovery was registered. Returns {"coins":晶貨 found at a ruin}.
func on_discovery(_def_id: StringName, category: StringName, landmark: bool) -> Dictionary:
	add_xp(&"explore", 20.0 if landmark else 10.0)
	var coins := 0
	match category:
		&"plant":
			add_xp(&"biology", 6.0)
		&"ruin":
			coins = ruin_reward()
			add_xp(&"archaeo", 20.0)
	return {"coins": coins}

func on_dungeon_found() -> void:
	add_xp(&"explore", 10.0)

func on_dungeon_entered(site_id: StringName) -> bool:
	if site_id in entered:
		return false
	entered.append(site_id)
	add_xp(&"archaeo", 10.0)
	return true

## 4-5: first time inside a far realm: 探索 +30, 考古学 +10. True the first time.
func on_realm_entered(kind: StringName) -> bool:
	var id := StringName("realm_" + String(kind))
	if id in entered:
		return false
	entered.append(id)
	add_xp(&"explore", 30.0)
	add_xp(&"archaeo", 10.0)
	return true

## 4-6: a city stele was read: 考古学 +15 the first time.
func on_stele(id: StringName) -> bool:
	if id == &"" or id in steles:
		return false
	steles.append(id)
	add_xp(&"archaeo", 15.0)
	return true

## A monster fell. Returns the new star count when a star was earned, else 0.
func on_kill(species: StringName, dropped: bool) -> int:
	add_xp(&"biology", 0.5)
	if dropped:
		add_xp(&"tech", 1.5)
	if not species in StudyData.SPECIES:
		return 0
	var before := species_stars(species)
	kills[species] = int(kills.get(species, 0)) + 1
	var after := species_stars(species)
	for i in range(before, after):
		add_xp(&"biology", StudyData.STAR_XP[i])
		species_star_up.emit(species, i + 1)
	return after if after > before else 0

func on_boss_first(site_id: StringName) -> bool:
	if site_id in boss_first:
		return false
	boss_first.append(site_id)
	add_xp(&"biology", 40.0)
	add_xp(&"archaeo", 40.0)
	return true

func on_chest(big: bool) -> void:
	add_xp(&"tech", 25.0 if big else 8.0)

## A piece was placed by hand; `count` is how many pieces the base has now.
func on_piece_placed(type: StringName, count: int) -> void:
	var gain := 0.0
	var capped := mini(count, BUILD_CAP)
	if capped > build_high:
		gain += (capped - build_high) * 2.0
		build_high = capped
	if BuildCatalog.DATA.has(type) and not type in build_types:
		build_types.append(type)
		gain += 8.0
		if type == &"campfire":
			gain += 20.0
	add_xp(&"build", gain)

func on_gather() -> void:
	add_xp(&"build", GATHER_BUILD_XP)

# --- tools --------------------------------------------------------------------------

func has_tool(t: StringName) -> bool:
	return t in tools

## Why `t` cannot be made now ("" when it can).
func can_make(t: StringName, inv: Inventory, at_safe: bool, in_dungeon: bool) -> String:
	var d: Dictionary = StudyData.TOOLS.get(t, {})
	if d.is_empty():
		return "作れない"
	if has_tool(t):
		return "もう持っている"
	if level(&"tech") < d["lv"]:
		return "技術 Lv%d で作れる" % d["lv"]
	if in_dungeon:
		return "ダンジョンの中では作れない"
	if not at_safe:
		return "里か拠点の焚き火の近くで作れる"
	var short: Array[String] = []
	for id in d["cost"]:
		var lack: int = d["cost"][id] - inv.count(id)
		if lack > 0:
			short.append("%s あと%d" % [ItemDB.get_item(id).name, lack])
	if not short.is_empty():
		return "素材が足りない（%s）" % "、".join(short)
	return ""

## Uses up the materials and keeps the tool (no place checks: call can_make first). First time: tech +50.
func make_tool(t: StringName, inv: Inventory) -> bool:
	var d: Dictionary = StudyData.TOOLS.get(t, {})
	if d.is_empty() or has_tool(t) or level(&"tech") < d["lv"]:
		return false
	for id in d["cost"]:
		if inv.count(id) < d["cost"][id]:
			return false
	for id in d["cost"]:
		inv.remove(id, d["cost"][id])
	inv.changed.emit()
	tools.append(t)
	tools.sort_custom(func(a, b): return StudyData.TOOL_ORDER.find(a) < StudyData.TOOL_ORDER.find(b))
	if tool_sel == &"":
		tool_sel = t
	add_xp(&"tech", 50.0)
	return true

func next_tool() -> void:
	if tools.is_empty():
		return
	tool_sel = tools[(tools.find(tool_sel) + 1) % tools.size()]
	changed.emit()

## A dungeon entrance or discovery was caught in the far-seeing tube. True the first time.
func on_scoped(target_id: StringName) -> bool:
	if target_id in scoped:
		return false
	scoped.append(target_id)
	add_xp(&"tech", 10.0)
	return true

# --- inscription fragments ------------------------------------------------------------

static func fragment_for_discovery(def_id: StringName) -> StringName:
	for f in StudyData.FRAGMENTS:
		if f["source"]["type"] == &"discovery" and f["source"]["id"] == def_id:
			return f["id"]
	return &""

## The fragment in the deepest chest of dungeon `site` ({big, id, needs}), or &"".
static func fragment_for_chest(site: Dictionary) -> StringName:
	for f in StudyData.FRAGMENTS:
		var src: Dictionary = f["source"]
		if site.get("big", false) and src["type"] == &"big" and src["id"] == site.get("id"):
			return f["id"]
		if not site.get("big", false) and src["type"] == &"gated" and src["needs"] == site.get("needs", &"") and site.get("needs", &"") != &"":
			return f["id"]
	return &""

## The fragment behind a realm source (a realm find, a realm's deepest chest, a stele), or &"".
static func fragment_for_realm(source_id: StringName) -> StringName:
	for f in StudyData.FRAGMENTS:
		if f["source"]["type"] == &"realm" and f["source"]["id"] == source_id:
			return f["id"]
	return &""

## Records a found fragment (archaeology +40 the first time). True only the first time.
func find_fragment(id: StringName) -> bool:
	if StudyData.fragment(id).is_empty() or id in frags:
		return false
	frags.append(id)
	add_xp(&"archaeo", 40.0)
	return true

func readable(id: StringName) -> bool:
	var f := StudyData.fragment(id)
	return not f.is_empty() and level(&"archaeo") >= f["need_lv"]

## Numbers of found fragments that become readable when archaeology goes from `from` to `to`.
func newly_readable(from: int, to: int) -> Array:
	var out := []
	for f in StudyData.FRAGMENTS:
		if f["id"] in frags and f["need_lv"] > from and f["need_lv"] <= to:
			out.append(f["no"])
	return out

## Title and subtitle for a level-up banner.
func banner_for(id: StringName, from: int, to: int) -> Dictionary:
	var title := "%s Lv%d" % [StudyData.name_of(id), to] if to - from == 1 else "%s Lv%d → %d" % [StudyData.name_of(id), from, to]
	var lines: Array[String] = []
	for row in StudyData.UNLOCKS[id]:
		if row[0] > from and row[0] <= to:
			lines.append("%sを得た（まだ作れない）" % row[3] if row[4] else "%s：%s" % [row[2], row[3]])
	if id == &"archaeo":
		for no in newly_readable(from, to):
			lines.append("碑文 第%d片が読めるようになった" % no)
	lines.append("［L］学問帳で確かめる")
	return {"title": title, "sub": "\n".join(lines)}

# --- saving ---------------------------------------------------------------------------

func to_dict() -> Dictionary:
	var x := {}
	for id in xp:
		x[String(id)] = xp[id]
	var k := {}
	for id in kills:
		k[String(id)] = kills[id]
	return {"v": SAVE_VERSION, "xp": x, "max_ring": max_ring, "kills": k,
		"boss_first": _strs(boss_first), "entered": _strs(entered), "frags": _strs(frags),
		"tools": _strs(tools), "tool_sel": String(tool_sel), "scoped": _strs(scoped),
		"build_high": build_high, "build_types": _strs(build_types), "crafted": _strs(crafted), "steles": _strs(steles)}

static func _strs(a: Array) -> Array:
	return a.map(func(v): return String(v))

static func _num(v, lo: float, hi: float) -> float:
	if not (v is int or v is float) or is_nan(float(v)):
		return lo
	return clampf(float(v), lo, hi)

## Ids from an Array of strings; drops non-strings, duplicates and (when `allowed` given) unknown ids.
static func _ids(v, allowed := []) -> Array:
	var out := []
	if not v is Array:
		return out
	for e in v:
		if not (e is String or e is StringName):
			continue
		var id := StringName(e)
		if id == &"" or id in out or (not allowed.is_empty() and not id in allowed):
			continue
		out.append(id)
	return out

func from_dict(d) -> void:
	_init()
	kills = {}
	max_ring = 1
	if not d is Dictionary:
		d = {}
	var x = d.get("xp", {})
	if x is Dictionary:
		for id in StudyData.ids():
			xp[id] = _num(x.get(String(id)), 0.0, StudyData.total_for(StudyData.MAX_LEVEL))
	max_ring = int(_num(d.get("max_ring"), 1.0, 4.0))
	var k = d.get("kills", {})
	if k is Dictionary:
		for id in StudyData.SPECIES:
			var n := int(_num(k.get(String(id)), 0.0, 1.0e7))
			if n > 0:
				kills[id] = n
	boss_first = _ids(d.get("boss_first"))
	entered = _ids(d.get("entered"))
	frags = _ids(d.get("frags"), StudyData.FRAGMENTS.map(func(f): return f["id"]))
	tools = _ids(d.get("tools"), StudyData.TOOL_ORDER)
	var sel := StringName(str(d.get("tool_sel", "")))
	tool_sel = sel if sel in tools else (tools[0] if not tools.is_empty() else &"")
	scoped = _ids(d.get("scoped"))
	build_high = int(_num(d.get("build_high"), 0.0, BUILD_CAP))
	build_types = _ids(d.get("build_types"), BuildCatalog.ORDER)
	crafted = _ids(d.get("crafted"), RealmCraft.ORDER)
	steles = _ids(d.get("steles"))
	changed.emit()

## A save from before the studies: gives once the experience the old records are worth.
## info: {cells, landmarks, others, plants, ruins, dungeons_found, bosses: [site ids],
## pieces, types: [piece types], campfire: bool}. Sets the numbers silently (no banners).
func migrate(info: Dictionary) -> void:
	from_dict({})
	var bosses: Array = info.get("bosses", [])
	var pieces := mini(int(info.get("pieces", 0)), BUILD_CAP)
	var types: Array = info.get("types", [])
	xp[&"explore"] = info.get("cells", 0) * CELL_XP + info.get("landmarks", 0) * 20.0 + info.get("others", 0) * 10.0 + info.get("dungeons_found", 0) * 10.0
	xp[&"biology"] = info.get("plants", 0) * 6.0 + bosses.size() * 40.0
	xp[&"build"] = pieces * 2.0 + types.size() * 8.0 + (20.0 if info.get("campfire", false) else 0.0)
	xp[&"archaeo"] = info.get("ruins", 0) * 20.0 + bosses.size() * 40.0
	for id in xp:
		xp[id] = minf(xp[id], StudyData.total_for(StudyData.MAX_LEVEL))
	boss_first = bosses.duplicate()
	build_high = pieces
	build_types = types.filter(func(t): return BuildCatalog.DATA.has(t))
	changed.emit()
