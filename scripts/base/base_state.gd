class_name BaseState
extends RefCounted
## Everything the base remembers (4-3), saved in Discovery.extra["base"]: the play clock, the
## pens and the creatures in them, gifts and food, the research desk's daily use, the towers
## already climbed and the transfer wait. Time moves only through advance() (play time).
## A creature: {"id", "sp", "tier", "bond", "rare", "meal_t", "make_t", "pet_day", "pet_gain",
## "pet_t", "fed", "born_t", "traits": {} (for 4-4), "obs_day"}.

signal tamed(rec: Dictionary)
signal released(rec: Dictionary)
signal harvested(species: StringName, n: int)
signal changed

const SAVE_VERSION := 1
const KEEP_RELEASED := 30

var clock := 0.0
var next_id := 1
## {"at": Vector3 (the pen hut piece), "feed": int, "stock": {item: n}, "creatures": [rec]}
var pens: Array = []
var strays: Array = [] ## creatures without a pen (a hut was lost): they move in when there is room
var firsts := {"tame": [], "best": []}
var pen_xp := {} ## species -> observation experience given
var lab := {"day": 0, "xp": 0.0, "crafts": 0}
var towers: Array = [] ## "x,y,z" of towers already climbed
var xfer_cool := 0.0
var released_log: Array = [] ## the last creatures let go (kept for 4-4)
## Creatures one pen holds (Studies.pen_capacity_per_hut).
var cap_per_pen := 3
## Gives the experience (biology / tech). May be null in tests.
var studies: Studies
## Random numbers 0..1 (tests put in their own).
var rand: Callable = func(): return randf()

func day() -> int:
	return int(clock / BaseData.DAY)

# --- time ------------------------------------------------------------------------------

func advance(dt: float) -> void:
	if dt <= 0.0 or is_nan(dt):
		return
	xfer_cool = maxf(xfer_cool - dt, 0.0)
	var left := dt
	while left > 0.0:
		var s := minf(left, 1.0)
		_step(s)
		left -= s

func _step(s: float) -> void:
	clock += s
	for pen in pens:
		for c in pen["creatures"]:
			_tick(pen, c, s)

func _tick(pen: Dictionary, c: Dictionary, s: float) -> void:
	if clock >= c["meal_t"]:
		if pen["feed"] > 0:
			pen["feed"] -= 1
			c["fed"] = true
			c["meal_t"] = clock + BaseData.MEAL_EVERY
			_bond(c, BaseData.BOND_MEAL)
		elif clock - c["born_t"] < BaseData.HUNGER_GRACE:
			c["meal_t"] = clock + BaseData.MEAL_RETRY # just tamed: wait for the box to be filled
		else:
			if c["fed"]:
				_bond(c, BaseData.BOND_HUNGRY)
			c["fed"] = false
			c["meal_t"] = clock + BaseData.MEAL_RETRY
	var making: bool = c["fed"] and c["bond"] >= BaseData.BOND_USED and stock_total(pen) < BaseData.STOCK_MAX
	if not making:
		c["make_t"] += s # the gift timer waits
		return
	if clock >= c["make_t"]:
		c["make_t"] += BaseData.MAKE_RARE if c["rare"] else BaseData.MAKE_EVERY
		var n := 1
		if BaseData.stage(c["bond"]) == 2 and rand.call() < extra_chance(c):
			n = 2
		n = mini(n, BaseData.STOCK_MAX - stock_total(pen))
		var item := BaseData.favorite(c["sp"])
		pen["stock"][item] = pen["stock"].get(item, 0) + n

func _bond(c: Dictionary, d: float) -> void:
	c["bond"] = clampf(c["bond"] + d, 0.0, 100.0)
	if c["bond"] >= BaseData.BOND_BEST and not c["sp"] in firsts["best"]:
		firsts["best"].append(c["sp"])
		_xp(&"biology", BaseData.FIRST_BEST_XP)

func _xp(id: StringName, n: float) -> void:
	if studies and n > 0.0:
		studies.add_xp(id, n)

# --- pens ------------------------------------------------------------------------------

static func stock_total(pen: Dictionary) -> int:
	var n := 0
	for k in pen["stock"]:
		n += pen["stock"][k]
	return n

func capacity() -> int:
	return pens.size() * cap_per_pen

func all_creatures() -> Array:
	var out := []
	for p in pens:
		out += p["creatures"]
	return out + strays

func free_slots() -> int:
	var n := 0
	for p in pens:
		n += maxi(cap_per_pen - p["creatures"].size(), 0)
	return n

func pen_at(at: Vector3) -> int:
	for i in pens.size():
		if (pens[i]["at"] as Vector3).distance_to(at) < 0.05:
			return i
	return -1

## Matches the pens to the pen huts standing now: new huts get an empty pen, pens whose hut is
## gone send their creatures to `strays`, and strays move into free places.
func sync_pens(huts: Array) -> void:
	var keep := []
	for at in huts:
		var i := pen_at(at)
		keep.append(pens[i] if i >= 0 else {"at": at, "feed": 0, "stock": {}, "creatures": []})
	for p in pens:
		if not p in keep:
			strays += p["creatures"]
	pens = keep
	_house_strays()
	changed.emit()

func _house_strays() -> void:
	while not strays.is_empty():
		var pen := _free_pen()
		if pen.is_empty():
			return
		pen["creatures"].append(strays.pop_front())

func _free_pen() -> Dictionary:
	for p in pens:
		if p["creatures"].size() < cap_per_pen:
			return p
	return {}

## Why the pen hut at `at` cannot be taken down now ("" = it can).
func remove_block(at: Vector3) -> String:
	var i := pen_at(at)
	if i < 0:
		return ""
	var room := 0
	for j in pens.size():
		if j != i:
			room += maxi(cap_per_pen - pens[j]["creatures"].size(), 0)
	if pens[i]["creatures"].size() > room:
		return "中の生き物を逃がすか、ほかの小屋に空きを作ろう"
	return ""

## Takes the pen at `at` away: its creatures move to other pens, its food and gifts go to `inv`.
func remove_pen(at: Vector3, inv: Inventory) -> void:
	var i := pen_at(at)
	if i < 0:
		return
	var p: Dictionary = pens[i]
	pens.remove_at(i)
	if inv:
		if p["feed"] > 0:
			inv.add(BaseData.FOOD, p["feed"])
		for item in p["stock"]:
			inv.add(item, p["stock"][item])
	strays += p["creatures"]
	_house_strays()
	changed.emit()

## A calmed monster joins the first pen with room. {} when there is none.
## `traits` (4-4): the wild one's build and habits ({"v", "m", "reg", "form", "nushi", "scale"}).
func add_creature(sp: StringName, tier: int, rare := false, traits := {}) -> Dictionary:
	var pen := _free_pen()
	if pen.is_empty() or not MonsterDB.BASE.has(sp):
		return {}
	var used := float(traits.get("m", 0.0)) >= EcoData.FORM_AT
	rare = rare or traits.get("nushi", false) == true
	var rec := {"id": next_id, "sp": sp, "tier": clampi(tier, 1, MonsterDB.MAX_TIER), "bond": BaseData.BOND_TAME_START if used else BaseData.BOND_START,
		"rare": rare, "meal_t": clock + BaseData.FIRST_MEAL, "make_t": clock + (BaseData.MAKE_RARE if rare else BaseData.MAKE_EVERY),
		"pet_day": -1, "pet_gain": 0.0, "pet_t": -INF, "fed": true, "born_t": clock, "traits": traits.duplicate(true), "obs_day": -1}
	next_id += 1
	pen["creatures"].append(rec)
	if not sp in firsts["tame"]:
		firsts["tame"].append(sp)
		_xp(&"biology", BaseData.FIRST_TAME_XP)
	tamed.emit(rec)
	changed.emit()
	return rec

## Tries to calm a monster with its favourite food (TAME_COST are used either way).
## Returns the new creature, or {} when it turned away.
## `bonus` (4-4): +0.10 per m, −0.2 for a 主; the chance stays within 0.2..0.9.
func try_tame(sp: StringName, tier: int, stars: int, hp_ratio: float, inv: Inventory, traits := {}, bonus := 0.0) -> Dictionary:
	inv.remove(BaseData.favorite(sp), BaseData.TAME_COST)
	if rand.call() >= clampf(BaseData.tame_chance(stars, tier, hp_ratio) + bonus, BaseData.TAME_MIN, BaseData.TAME_MAX):
		return {}
	return add_creature(sp, tier, rand.call() < BaseData.RARE_CHANCE, traits)

## なかよし: the chance of one more gift (big ones and 主 give more).
static func extra_chance(c: Dictionary) -> float:
	var t: Dictionary = c.get("traits", {})
	var big: bool = float(t.get("v", 0.0)) >= EcoData.FORM_AT or t.get("nushi", false) == true
	return (BaseData.BEST_EXTRA_BIG if big else BaseData.BEST_EXTRA) + 0.1 * (c["tier"] - 1)

func find(id: int) -> Dictionary:
	for c in all_creatures():
		if c["id"] == id:
			return c
	return {}

func pen_of(id: int) -> int:
	for i in pens.size():
		for c in pens[i]["creatures"]:
			if c["id"] == id:
				return i
	return -1

## Lets a creature go back to the wild.
func release(id: int) -> bool:
	for list in pens.map(func(p): return p["creatures"]) + [strays]:
		for c in list:
			if c["id"] == id:
				list.erase(c)
				var r: Dictionary = c.duplicate(true)
				r["released_t"] = clock
				released_log.append(r)
				while released_log.size() > KEEP_RELEASED:
					released_log.pop_front()
				_house_strays()
				released.emit(c)
				changed.emit()
				return true
	return false

## なでる: bond +3, once every 30 s, up to +15 a day. Returns the gain (0 = no more today,
## -1 = too soon).
func pet(id: int) -> float:
	var c := find(id)
	if c.is_empty() or clock - float(c["pet_t"]) < BaseData.PET_GAP:
		return -1.0
	c["pet_t"] = clock
	if c["pet_day"] != day():
		c["pet_day"] = day()
		c["pet_gain"] = 0.0
	var g := minf(BaseData.PET_GAIN, BaseData.PET_DAY_MAX - float(c["pet_gain"]))
	if g <= 0.0:
		return 0.0
	c["pet_gain"] += g
	_bond(c, g)
	changed.emit()
	return g

## 観察: biology +1 once a day per creature, up to 30 per species. Returns the experience given.
func observe(id: int) -> float:
	var c := find(id)
	if c.is_empty() or c.get("obs_day", -1) == day():
		return 0.0
	c["obs_day"] = day()
	var had: float = pen_xp.get(c["sp"], 0.0)
	var g := minf(BaseData.OBSERVE_XP, BaseData.OBSERVE_CAP - had)
	if g <= 0.0:
		return 0.0
	pen_xp[c["sp"]] = had + g
	_xp(&"biology", g)
	return g

## Puts up to `n` moss from the bag into the pen's trough. Returns how many went in.
func add_feed(pen_i: int, inv: Inventory, n: int) -> int:
	if pen_i < 0 or pen_i >= pens.size():
		return 0
	var p: Dictionary = pens[pen_i]
	var put := mini(mini(n, BaseData.FEED_MAX - p["feed"]), inv.count(BaseData.FOOD))
	if put <= 0:
		return 0
	inv.remove(BaseData.FOOD, put)
	p["feed"] += put
	changed.emit()
	return put

## Gives the pen's gifts to `inv`. Returns {item: n}.
func collect(pen_i: int, inv: Inventory) -> Dictionary:
	if pen_i < 0 or pen_i >= pens.size():
		return {}
	var got: Dictionary = pens[pen_i]["stock"]
	pens[pen_i]["stock"] = {}
	for item in got:
		inv.add(item, got[item])
		for sp in MonsterDB.BASE:
			if BaseData.favorite(sp) == item:
				harvested.emit(sp, got[item])
	changed.emit()
	return got

## Seconds until the creature's next gift (INF while it does not make any).
func next_gift_in(pen_i: int, c: Dictionary) -> float:
	if not c["fed"] or c["bond"] < BaseData.BOND_USED or stock_total(pens[pen_i]) >= BaseData.STOCK_MAX:
		return INF
	return maxf(float(c["make_t"]) - clock, 0.0)

# --- the research desk ---------------------------------------------------------------------

func _lab_today() -> void:
	if int(lab["day"]) != day():
		lab = {"day": day(), "xp": 0.0, "crafts": 0}

func lab_info() -> Dictionary:
	_lab_today()
	return lab

## Makes recipe `i` up to `times` times (materials from the bag, then `store`). Returns how many.
func craft(i: int, times: int, inv: Inventory, store: ItemStore = null) -> int:
	if i < 0 or i >= BaseData.RECIPES.size():
		return 0
	_lab_today()
	var r: Dictionary = BaseData.RECIPES[i]
	var done := 0
	for k in times:
		if not BuildCatalog.has_all(inv, r["in"], store):
			break
		BuildCatalog.pay_all(inv, r["in"], store)
		inv.add(r["out"], r["n"])
		done += 1
		if lab["crafts"] < BaseData.CRAFTS_PER_DAY:
			lab["crafts"] += 1
			_xp(&"tech", BaseData.CRAFT_XP)
	if done > 0:
		changed.emit()
	return done

## Experience one `item` gives when analysed.
static func analyze_xp(item: StringName) -> float:
	return ItemDB.get_item(item).sell * BaseData.ANALYZE_RATE

## Uses up to `n` of a monster drop for 技術 experience (30 a day). Returns the experience.
## Stops before an item whose experience would not fit today.
func analyze(item: StringName, n: int, inv: Inventory) -> float:
	if not item in BaseData.ANALYZE_ITEMS:
		return 0.0
	_lab_today()
	var per := analyze_xp(item)
	var gained := 0.0
	for k in n:
		var left: float = BaseData.ANALYZE_PER_DAY - lab["xp"]
		if left <= 0.0001 or inv.count(item) <= 0:
			break
		inv.remove(item, 1)
		var g := minf(per, left)
		lab["xp"] += g
		gained += g
	if gained > 0.0:
		_xp(&"tech", gained)
		changed.emit()
	return gained

# --- towers ------------------------------------------------------------------------------

static func tower_key(at: Vector3) -> String:
	return "%.1f,%.1f,%.1f" % [at.x, at.y, at.z]

## True the first time this tower is climbed (remembers it).
func first_climb(at: Vector3) -> bool:
	var k := tower_key(at)
	if k in towers:
		return false
	towers.append(k)
	return true

# --- saving --------------------------------------------------------------------------------

func to_dict() -> Dictionary:
	var ps := []
	for p in pens:
		var st := {}
		for k in p["stock"]:
			st[String(k)] = p["stock"][k]
		ps.append({"at": [p["at"].x, p["at"].y, p["at"].z], "feed": p["feed"], "stock": st, "creatures": p["creatures"].map(_rec_out)})
	var px := {}
	for k in pen_xp:
		px[String(k)] = pen_xp[k]
	return {"v": SAVE_VERSION, "clock": clock, "next_id": next_id, "pens": ps, "strays": strays.map(_rec_out),
		"firsts": {"tame": firsts["tame"].map(func(v): return String(v)), "best": firsts["best"].map(func(v): return String(v))},
		"pen_xp": px, "lab": lab.duplicate(), "towers": towers.duplicate(), "xfer": {"cool": xfer_cool},
		"released": released_log.map(_rec_out)}

static func _rec_out(c: Dictionary) -> Dictionary:
	var o := c.duplicate(true)
	o["sp"] = String(c["sp"])
	if is_inf(float(o["pet_t"])):
		o["pet_t"] = -1.0e9
	return o

static func _num(v, lo: float, hi: float, fallback: float) -> float:
	if not (v is int or v is float) or is_nan(float(v)):
		return fallback
	return clampf(float(v), lo, hi)

## A creature from the save, or {} when it cannot be read (unknown species, no id).
static func _rec_in(d) -> Dictionary:
	if not d is Dictionary:
		return {}
	var sp := StringName(str(d.get("sp", "")))
	if not MonsterDB.BASE.has(sp) or not (d.get("id") is int or d.get("id") is float):
		return {}
	var tr = d.get("traits", {})
	return {"id": int(d["id"]), "sp": sp, "tier": int(_num(d.get("tier"), 1, MonsterDB.MAX_TIER, 1)),
		"bond": _num(d.get("bond"), 0.0, 100.0, BaseData.BOND_START), "rare": d.get("rare", false) == true,
		"meal_t": _num(d.get("meal_t"), 0.0, 1.0e12, 0.0), "make_t": _num(d.get("make_t"), 0.0, 1.0e12, 0.0),
		"pet_day": int(_num(d.get("pet_day"), -1, 1.0e9, -1)), "pet_gain": _num(d.get("pet_gain"), 0.0, BaseData.PET_DAY_MAX, 0.0),
		"pet_t": _num(d.get("pet_t"), -1.0e9, 1.0e12, -1.0e9), "fed": d.get("fed", true) == true,
		"born_t": _num(d.get("born_t"), 0.0, 1.0e12, 0.0), "traits": tr if tr is Dictionary else {},
		"obs_day": int(_num(d.get("obs_day"), -1, 1.0e9, -1))}

func from_dict(d) -> void:
	clock = 0.0
	next_id = 1
	pens = []
	strays = []
	firsts = {"tame": [], "best": []}
	pen_xp = {}
	lab = {"day": 0, "xp": 0.0, "crafts": 0}
	towers = []
	xfer_cool = 0.0
	released_log = []
	if not d is Dictionary:
		changed.emit()
		return
	clock = _num(d.get("clock"), 0.0, 1.0e12, 0.0)
	var ids := {}
	var ps = d.get("pens", [])
	if ps is Array:
		for p in ps:
			if not p is Dictionary:
				continue
			var at = p.get("at")
			var cs := _recs(p.get("creatures"), ids)
			if not (at is Array and at.size() == 3 and at.all(func(v): return v is int or v is float)):
				strays += cs
				continue
			var st := {}
			var sd = p.get("stock", {})
			if sd is Dictionary:
				for k in sd:
					var n := int(_num(sd[k], 0, BaseData.STOCK_MAX, 0))
					if ItemDB.has(StringName(k)) and n > 0:
						st[StringName(k)] = n
			pens.append({"at": Vector3(at[0], at[1], at[2]), "feed": int(_num(p.get("feed"), 0, BaseData.FEED_MAX, 0)), "stock": st, "creatures": cs})
	strays += _recs(d.get("strays"), ids)
	var top := 0
	for k in ids:
		top = maxi(top, k)
	next_id = maxi(int(_num(d.get("next_id"), 1, 1.0e9, 1)), top + 1)
	var f = d.get("firsts", {})
	if f is Dictionary:
		firsts["tame"] = Studies._ids(f.get("tame"), MonsterDB.BASE.keys())
		firsts["best"] = Studies._ids(f.get("best"), MonsterDB.BASE.keys())
	var px = d.get("pen_xp", {})
	if px is Dictionary:
		for k in px:
			if MonsterDB.BASE.has(StringName(k)):
				pen_xp[StringName(k)] = _num(px[k], 0.0, BaseData.OBSERVE_CAP, 0.0)
	var l = d.get("lab", {})
	if l is Dictionary:
		lab = {"day": int(_num(l.get("day"), 0, 1.0e9, 0)), "xp": _num(l.get("xp"), 0.0, BaseData.ANALYZE_PER_DAY, 0.0),
			"crafts": int(_num(l.get("crafts"), 0, BaseData.CRAFTS_PER_DAY, 0))}
	var tw = d.get("towers", [])
	if tw is Array:
		towers = tw.filter(func(v): return v is String)
	var x = d.get("xfer", {})
	if x is Dictionary:
		xfer_cool = _num(x.get("cool"), 0.0, BaseData.XFER_COOL, 0.0)
	var rl = d.get("released", [])
	if rl is Array:
		for r in rl:
			var c := _rec_in(r)
			if not c.is_empty():
				released_log.append(c)
	changed.emit()

## Creatures from a saved list; drops broken ones and repeated ids.
func _recs(list, ids: Dictionary) -> Array:
	var out := []
	if not list is Array:
		return out
	for d in list:
		var c := _rec_in(d)
		if c.is_empty() or ids.has(c["id"]):
			continue
		ids[c["id"]] = true
		out.append(c)
	return out
