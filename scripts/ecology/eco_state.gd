class_name EcoState
extends RefCounted
## The ecosystem's numbers (4-4): for each of the 64 regions and the 3 overworld species, how many
## (p), how big (v), how used to people (m), how hard hunted lately (h) and how many quiet days (q).
## Only regions the player has entered change. No nodes: tests drive it directly.

const N := 64 * 3

var clock := 0.0 ## s of the eco clock (seasons, updates)
var time_scale := EcoData.TIME_SCALE
var season_override := -1 ## tests / --season
var p: Array = []
var v: Array = []
var m: Array = []
var h: Array = []
var q: Array = []
var visited := {} ## region -> true
var nushi := {} ## "r:s" -> {"ready": days, "cool": days}
var forms := {} ## species -> [form, ...] seen
var firsts: Array = [] ## "xp:sp:form", "hist:sp:form", "evemoth", ...
var season_seen := 0
var base_region := -1
var base_pieces := 0

func _init() -> void:
	_reset()

func _reset() -> void:
	for a in [p, v, m, h, q]:
		a.resize(N)
	p.fill(1.0)
	v.fill(0.0)
	m.fill(0.0)
	h.fill(0.0)
	q.fill(0.0)
	visited = {}
	nushi = {}
	forms = {}
	firsts = []
	season_seen = 0
	clock = 0.0

static func _i(r: int, s: int) -> int:
	return r * 3 + s

static func valid(r: int, s: int) -> bool:
	return r >= 0 and r < 64 and s >= 0 and s < 3

func p_of(r: int, s: int) -> float: return p[_i(r, s)] if valid(r, s) else 1.0
func v_of(r: int, s: int) -> float: return v[_i(r, s)] if valid(r, s) else 0.0
func m_of(r: int, s: int) -> float: return m[_i(r, s)] if valid(r, s) else 0.0
func h_of(r: int, s: int) -> float: return h[_i(r, s)] if valid(r, s) else 0.0
func q_of(r: int, s: int) -> float: return q[_i(r, s)] if valid(r, s) else 0.0
func set_p(r: int, s: int, x: float) -> void: p[_i(r, s)] = clampf(x, EcoData.P_MIN, EcoData.P_MAX)
func set_v(r: int, s: int, x: float) -> void: v[_i(r, s)] = clampf(x, -1.0, 1.0)
func set_m(r: int, s: int, x: float) -> void: m[_i(r, s)] = clampf(x, 0.0, 1.0)
func set_h(r: int, s: int, x: float) -> void: h[_i(r, s)] = maxf(x, 0.0)
func set_q(r: int, s: int, x: float) -> void: q[_i(r, s)] = clampf(x, 0.0, EcoData.Q_MAX)

## The build that shows on a monster of `tier` (half of it in the first ring).
func vv(r: int, s: int, tier: int) -> float:
	return v_of(r, s) * float(EcoData.TIERCAP.get(clampi(tier, 1, 4), 1.0))

func visit(r: int) -> void:
	if r >= 0 and r < 64:
		visited[r] = true

func season() -> int:
	if season_override >= 0:
		return season_override % 4
	return int(clock / (EcoData.SEASON_DAYS * EcoData.DAY)) % 4

## Seasons passed since the start (to notice a change).
func season_count() -> int:
	return int(clock / (EcoData.SEASON_DAYS * EcoData.DAY))

## s of the eco clock until the season changes.
func season_left() -> float:
	var span := EcoData.SEASON_DAYS * EcoData.DAY
	return span - fmod(clock, span)

## The number p moves toward.
func k_of(r: int, s: int) -> float:
	var ph := season()
	var k := 1.0
	if EcoData.SEASON_SPECIES[ph] == &"":
		k *= EcoData.QUIET_K
	elif EcoData.SEASON_SPECIES[ph] == EcoData.SPECIES[s]:
		k *= EcoData.IN_SEASON_K
	k *= 1.0 + 0.5 * clampf((q_of(r, s) - 1.0) / 4.0, 0.0, 1.0)
	if s == 1: # thornbacks eat mosslings
		k *= 0.6 + 0.4 * minf(1.0, p_of(r, 0))
	elif s == 0:
		k *= clampf(1.0 - 0.2 * (p_of(r, 1) - 1.0), 0.7, 1.1)
	return k

# --- time -----------------------------------------------------------------------------------

## Runs the eco clock on by `sec` of play; updates once per STEP_SEC of it.
func advance(sec: float) -> void:
	if sec <= 0.0 or is_nan(sec):
		return
	var before := clock
	clock += sec * time_scale
	var steps := mini(int(floorf(clock / EcoData.STEP_SEC)) - int(floorf(before / EcoData.STEP_SEC)), 100000)
	for i in steps:
		step(EcoData.STEP_SEC / EcoData.DAY)

func step(days: float) -> void:
	days = clampf(days, 0.0, EcoData.STEP_MAX_DAYS)
	if days <= 0.0:
		return
	for r in visited:
		var ks := [k_of(r, 0), k_of(r, 1), k_of(r, 2)]
		var tier := EcoData.region_tier(r)
		for s in 3:
			var i := _i(r, s)
			p[i] = clampf(p[i] + (ks[s] - p[i]) * EcoData.P_RATE * days, EcoData.P_MIN, EcoData.P_MAX)
			h[i] = h[i] * pow(EcoData.H_DECAY, days)
			q[i] = minf(q[i] + days, EcoData.Q_MAX)
			var up := clampf((q[i] - 2.0) / 3.0, 0.0, 1.0) * (1.0 if p[i] >= 0.9 else 0.5)
			var down := clampf((h[i] - EcoData.H_START) / (EcoData.H_FULL - EcoData.H_START), 0.0, 1.0)
			if up > 0.0 or down > 0.0:
				v[i] = clampf(v[i] + (EcoData.V_UP * up - EcoData.V_DOWN * down) * days, -1.0, 1.0)
			else:
				v[i] = move_toward(v[i], 0.0, EcoData.V_BACK * days)
			var target := _m_target(r)
			if m[i] < target:
				m[i] = minf(target, m[i] + EcoData.M_UP * days)
			elif m[i] > target:
				m[i] = maxf(target, m[i] - EcoData.M_DOWN * days)
			_nushi_step(r, s, tier, days)

func _m_target(r: int) -> float:
	var t := EcoData.M_VILLAGE if r in EcoData.VILLAGE_REGIONS else 0.0
	if r == base_region:
		t = maxf(t, minf(EcoData.M_BASE_MAX, base_pieces / EcoData.M_BASE_PIECES * EcoData.M_BASE_MAX))
	return t

func _nushi_step(r: int, s: int, tier: int, days: float) -> void:
	var key := "%d:%d" % [r, s]
	var n: Dictionary = nushi.get(key, {"ready": 0.0, "cool": 0.0})
	n["cool"] = maxf(float(n["cool"]) - days, 0.0)
	var ok: bool = tier >= 2 and vv(r, s, tier) >= EcoData.NUSHI_VV - 0.0001 and p_of(r, s) >= EcoData.NUSHI_P \
		and q_of(r, s) >= EcoData.NUSHI_Q and n["cool"] <= 0.0
	n["ready"] = float(n["ready"]) + days if ok else 0.0
	if n["ready"] > 0.0 or n["cool"] > 0.0:
		nushi[key] = n
	else:
		nushi.erase(key)

func nushi_ready(r: int, s: int) -> bool:
	return float(nushi.get("%d:%d" % [r, s], {}).get("ready", 0.0)) >= EcoData.NUSHI_DAYS - 0.0001

# --- events ---------------------------------------------------------------------------------

## A monster from a camp in region `r` fell. `was_nushi`: it was that region's 主.
func on_kill(r: int, s: int, was_nushi := false) -> void:
	if not valid(r, s):
		return
	visit(r)
	var i := _i(r, s)
	p[i] = maxf(p[i] - EcoData.KILL_P, EcoData.P_MIN)
	h[i] += 1.0
	q[i] = 0.0
	if v[i] > 0.3:
		v[i] -= EcoData.BIG_KILL_V
	if was_nushi:
		v[i] = maxf(v[i] - EcoData.NUSHI_V_DOWN, -1.0)
		h[i] += EcoData.NUSHI_H_UP
		nushi["%d:%d" % [r, s]] = {"ready": 0.0, "cool": EcoData.NUSHI_COOL}

func on_tamed(r: int, s: int, was_nushi := false) -> void:
	if valid(r, s):
		visit(r)
		p[_i(r, s)] = maxf(p[_i(r, s)] - EcoData.TAME_P, EcoData.P_MIN)
		if was_nushi: # the 主 went to a pen: the land rests as if it had fallen
			nushi["%d:%d" % [r, s]] = {"ready": 0.0, "cool": EcoData.NUSHI_COOL}

## A kept creature went back to the wild: more of it at home; a best friend makes the land
## around the base used to people.
func on_released(sp: StringName, home: int, bond: float, base_r: int) -> void:
	var s := EcoData.sp_index(sp)
	if s < 0:
		return
	if valid(home, s):
		p[_i(home, s)] = minf(p[_i(home, s)] + EcoData.RELEASE_P, EcoData.P_MAX)
	if bond >= BaseData.BOND_BEST and valid(base_r, s):
		visit(base_r)
		set_m(base_r, s, m_of(base_r, s) + EcoData.M_RELEASE)
		for n in EcoData.neighbors(base_r):
			set_m(n, s, m_of(n, s) + EcoData.M_NEAR)

func see_form(sp: StringName, form: StringName) -> bool:
	var list: Array = forms.get(sp, [])
	if form in list:
		return false
	list.append(form)
	forms[sp] = list
	return true

func forms_of(sp: StringName) -> Array:
	return forms.get(sp, [])

## Once-only marks: true the first time.
func first(key: String) -> bool:
	if key in firsts:
		return false
	firsts.append(key)
	return true

# --- save -----------------------------------------------------------------------------------

func to_dict() -> Dictionary:
	var f := {}
	for sp in forms:
		f[String(sp)] = forms[sp].map(func(x): return String(x))
	return {"v": 1, "clock": snappedf(clock, 0.1), "sp": EcoData.SPECIES.map(func(x): return String(x)),
		"visited": visited.keys(), "p": _round(p), "vb": _round(v), "m": _round(m), "h": _round(h), "q": _round(q),
		"nushi": nushi.duplicate(true), "forms": f, "firsts": firsts.duplicate(), "season_seen": season_seen}

static func _round(a: Array) -> Array:
	return a.map(func(x): return snappedf(x, 0.001))

static func _num(x, lo: float, hi: float, d: float) -> float:
	if not (x is int or x is float) or is_nan(float(x)) or is_inf(float(x)):
		return d
	return clampf(float(x), lo, hi)

func from_dict(d) -> void:
	_reset()
	if not d is Dictionary or int(_num(d.get("v"), 0, 99, 0)) != 1:
		return
	clock = _num(d.get("clock"), 0.0, 1.0e12, 0.0)
	var order = d.get("sp")
	var same: bool = order is Array and order.size() == 3 and order.map(func(x): return str(x)) == EcoData.SPECIES.map(func(x): return String(x))
	if same:
		_load(p, d.get("p"), EcoData.P_MIN, EcoData.P_MAX, 1.0)
		_load(v, d.get("vb"), -1.0, 1.0, 0.0)
		_load(m, d.get("m"), 0.0, 1.0, 0.0)
		_load(h, d.get("h"), 0.0, 1.0e6, 0.0)
		_load(q, d.get("q"), 0.0, EcoData.Q_MAX, 0.0)
	var vis = d.get("visited")
	if vis is Array:
		for r in vis:
			if (r is int or r is float) and int(r) == r and r >= 0 and r < 64:
				visited[int(r)] = true
	var nd = d.get("nushi")
	if nd is Dictionary and same:
		for k in nd:
			var parts := str(k).split(":")
			if parts.size() == 2 and parts[0].is_valid_int() and parts[1].is_valid_int() and valid(parts[0].to_int(), parts[1].to_int()) and nd[k] is Dictionary:
				nushi["%d:%d" % [parts[0].to_int(), parts[1].to_int()]] = {"ready": _num(nd[k].get("ready"), 0.0, 1000.0, 0.0), "cool": _num(nd[k].get("cool"), 0.0, EcoData.NUSHI_COOL, 0.0)}
	var fd = d.get("forms")
	if fd is Dictionary:
		for sp in fd:
			if MonsterDB.BASE.has(StringName(str(sp))) and fd[sp] is Array:
				for f in fd[sp]:
					if StringName(str(f)) in EcoData.FORMS:
						see_form(StringName(str(sp)), StringName(str(f)))
	var fr = d.get("firsts")
	if fr is Array:
		for x in fr:
			if x is String and not x in firsts:
				firsts.append(x)
	season_seen = int(_num(d.get("season_seen"), 0, 1.0e9, 0))

static func _load(into: Array, from, lo: float, hi: float, d: float) -> void:
	if not from is Array or from.size() != N:
		return
	for i in N:
		into[i] = _num(from[i], lo, hi, d)
