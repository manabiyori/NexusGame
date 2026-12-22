class_name RealmProgress
extends RefCounted
## What the player has done in the realms (saved as Discovery.extra["realms"]): per realm the
## entrance found, first entry, the start shrine, shrines, chests and finds, boss kills; the marks;
## the city's name; notices already shown; the elder's gift. Bad values fall back to defaults.

const VERSION := 1
const START := {&"sky": &"a1", &"deep": &"dome_a", &"city": &"plaza"}
const MARKS := [&"sky", &"deep", &"city"]
const NAMES := [&"yunagi", &"kazemusubi", &"kaeribi"]
const SEEN := [&"elder_sky", &"elder_deep", &"elder_city", &"elder_marks", &"enter_sky", &"enter_deep", &"enter_city",
	&"wind_hint", &"fall_hint", &"marks_banner", &"land_first", &"cloud_hint",
	&"city_ghost", &"city_turret", &"city_water", &"city_door", &"city_dungeon",
	&"deep_breath", &"deep_current", &"deep_dark", &"deep_door", &"deep_dungeon", &"deep_pillar"]

var r := {} ## kind -> state
var marks: Array = []
var named := ""
var seen: Array = []
var gifted := false

func _init() -> void:
	for k in RealmData.KINDS:
		r[k] = _blank(k)

static func _blank(kind: StringName) -> Dictionary:
	var d := {"found": false, "entered": false, "start": START[kind], "shrines": [], "chests": [], "finds": [],
		"devices": [], "boss_kills": 0, "cleared": false}
	if kind == &"sky":
		d["isles"] = [] # islands stood on (the sketch map)
	if kind == &"city":
		d.erase("shrines")
		for k in ["steles", "seals", "levers"]:
			d[k] = []
		d["archive"] = false
	return d

func state(kind: StringName) -> Dictionary:
	if not r.has(kind):
		return {}
	return r[kind]

## Fixed ids allowed in each list of a realm (unknown ones are dropped on load).
static func allowed(kind: StringName, key: String) -> Array:
	if kind == &"city":
		match key:
			"chests":
				return CityLayout.chest_ids()
			"finds":
				return CityLayout.find_ids()
			"steles":
				return CityLayout.stele_ids()
			"seals":
				return CityLayout.SEALS
			"levers":
				return CityLayout.LEVERS
			"devices":
				return []
		return []
	if kind == &"deep":
		match key:
			"shrines":
				return DeepLayout.shrines()
			"chests":
				return DeepLayout.chest_ids()
			"finds":
				return DeepLayout.find_ids()
			"devices":
				return [&"valve", &"door"]
		return []
	if kind != &"sky":
		return []
	match key:
		"shrines":
			return SkyLayout.shrines()
		"chests":
			return SkyLayout.chests()
		"finds":
			return SkyLayout.finds()
		"devices":
			return [&"s9"]
		"isles":
			return SkyLayout.ids() + [SkyLand.ID]
	return []

func add_to(kind: StringName, key: String, id: StringName) -> bool:
	var st := state(kind)
	if st.is_empty() or not st.has(key) or id in st[key]:
		return false
	st[key].append(id)
	return true

func has_mark(kind: StringName) -> bool:
	return kind in marks

func add_mark(kind: StringName) -> bool:
	if not kind in MARKS or kind in marks:
		return false
	marks.append(kind)
	return true

func first(note: StringName) -> bool:
	if note in seen:
		return false
	seen.append(note)
	return true

## Realms whose guardian has not fallen yet.
func left_count() -> int:
	var n := 0
	for k in RealmData.KINDS:
		if int(r[k]["boss_kills"]) <= 0:
			n += 1
	return n

func to_data() -> Dictionary:
	var rr := {}
	for k in r:
		var d := {}
		for key in r[k]:
			var v = r[k][key]
			d[key] = v.map(func(e): return String(e)) if v is Array else (String(v) if v is StringName else v)
		rr[String(k)] = d
	return {"v": VERSION, "r": rr, "marks": marks.map(func(e): return String(e)), "named": named,
		"seen": seen.map(func(e): return String(e)), "gifted": gifted}

func from_data(d) -> void:
	_init()
	marks = []
	named = ""
	seen = []
	gifted = false
	if not d is Dictionary:
		return
	var rr = d.get("r", {})
	if rr is Dictionary:
		for k in RealmData.KINDS:
			var v = rr.get(String(k))
			if v is Dictionary:
				_load_one(k, v)
	marks = Studies._ids(d.get("marks"), MARKS)
	var nm = d.get("named", "")
	named = nm if nm is String and StringName(nm) in NAMES else ""
	seen = Studies._ids(d.get("seen"), SEEN)
	var gf = d.get("gifted", false)
	gifted = gf is bool and gf

func _load_one(kind: StringName, v: Dictionary) -> void:
	var st: Dictionary = r[kind]
	for key in st:
		var cur = st[key]
		var got = v.get(key)
		if cur is bool:
			st[key] = got is bool and got
		elif cur is int:
			st[key] = clampi(int(got), 0, 999) if (got is int or got is float) and not is_nan(float(got)) else 0
		elif cur is Array:
			st[key] = Studies._ids(got, allowed(kind, key))
		elif cur is StringName:
			var sid := StringName(got) if got is String else &""
			var ok: bool = sid in SkyLayout.shrines() if kind == &"sky" else (sid == START[kind] if kind == &"city" else sid in DeepLayout.shrines())
			st[key] = sid if ok else START[kind]
