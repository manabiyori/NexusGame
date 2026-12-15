class_name EcoData
extends RefCounted
## Numbers, names and sentences for the living ecosystem (4-4). The map is cut into 8×8 regions
## of 128 m; each region holds a few numbers per overworld species (EcoState). All original.

const TIME_SCALE := 1.0 ## how fast the ecosystem's clock runs (tuned by QA)
const DAY := 1200.0 ## s: one in-game day
const STEP_SEC := 60.0 ## s of the eco clock between updates
const STEP_MAX_DAYS := 0.2
const REGION := 128.0
const GRID := 8
const HALF := 512.0
const SPECIES := [&"mossling", &"thornback", &"sporelamp"]
const VILLAGE_REGIONS := [27, 28, 35, 36] ## the four regions around the village

# --- seasons -----------------------------------------------------------------------------
const SEASON_DAYS := 3.0
const SEASONS := ["芽吹き", "盛り", "実り", "静まり"]
const SEASON_SPECIES := [&"mossling", &"sporelamp", &"thornback", &""]
const IN_SEASON_K := 1.2
const QUIET_K := 0.85
const IN_SEASON_DROP := 0.05
const QUIET_NOTICE := 0.9

# --- numbers ------------------------------------------------------------------------------
const P_MIN := 0.10
const P_MAX := 1.50
const P_RATE := 0.30 ## per day, toward K
const KILL_P := 0.10
const TAME_P := 0.05
const RELEASE_P := 0.10
const H_DECAY := 0.7 ## per day
const H_START := 4.0 ## hunting pressure from which bodies start to shrink (QA: 8 was never reached in play)
const H_FULL := 10.0 ## full shrinking speed
const Q_MAX := 10.0
const V_UP := 0.25 ## per day
const V_DOWN := 0.25
const V_BACK := 0.05
const BIG_KILL_V := 0.05
const TIERCAP := {1: 0.5, 2: 0.9, 3: 1.0, 4: 1.0} ## tier 2 reaches NUSHI_VV (spec 11-7: a 主 in the second ring)
const M_RELEASE := 0.20
const M_NEAR := 0.10
const M_BASE_MAX := 0.4
const M_BASE_PIECES := 200.0
const M_VILLAGE := 0.3
const M_UP := 0.05
const M_DOWN := 0.03

# --- forms --------------------------------------------------------------------------------
const FORM_AT := 0.5 ## |vv| or m from which a form shows
const FORMS := [&"base", &"small", &"big", &"tame", &"nushi"]
const FORM_NAMES := {
	&"mossling": {&"small": "ちび苔玉", &"big": "古苔玉", &"tame": "なつき苔玉", &"nushi": "苔の翁"},
	&"thornback": {&"small": "痩せ棘背", &"big": "長棘背猪", &"tame": "里慣れ棘背", &"nushi": "棘の長"},
	&"sporelamp": {&"small": "ほの灯", &"big": "大笠胞子灯", &"tame": "やわ灯", &"nushi": "笠の主"},
}
const FORM_LABELS := {&"base": "原種", &"small": "小型", &"big": "大型", &"tame": "人慣れ", &"nushi": "主"}
const FORM_MARKS := {&"base": "●", &"small": "▼", &"big": "▲", &"tame": "♥", &"nushi": "★"}
const FORM_REASONS := {
	&"base": "いつもの姿。",
	&"small": "同じ土地で狩りが続くと、小さくすばしこい個体が生き残る。",
	&"big": "静かな土地では、よく食べた個体が大きく育つ。",
	&"tame": "人の気配に慣れた土地では、気づくのが遅くなる。",
	&"nushi": "長く放っておかれた土地には、群れの主が現れる。",
}
## First sighting of a form (what the player did to cause it is always said).
const FORM_TOASTS := {
	&"small": "この辺りの%sは小さくすばしこい。狩りすぎたようだ（休ませれば戻る）",
	&"big": "この辺りの%sは大きく育っている。放っておいたぶん強いが、見返りも大きい",
	&"tame": "この辺りの%sは人に慣れている",
}
const FORM_XP := 5.0
const SEE_RANGE := 25.0

# --- the 主 --------------------------------------------------------------------------------
const NUSHI_VV := 0.9
const NUSHI_P := 1.0
const NUSHI_Q := 2.0
const NUSHI_DAYS := 2.0
const NUSHI_HP := 2.0
const NUSHI_ATK := 1.25
const NUSHI_SCALE := 1.3
const NUSHI_REWARD := 3 ## drops (always), and × experience and coins
const NUSHI_COOL := 5.0 ## days
const NUSHI_V_DOWN := 0.6
const NUSHI_H_UP := 6.0
const NUSHI_MAX := 3
const NUSHI_AURA := 40.0
const NUSHI_XP := 15.0
const NUSHI_TAME := -0.2

# --- 宵蛾 ----------------------------------------------------------------------------------
const MOTH := &"evemoth"
const MOTH_P := 1.15
const MOTH_TWO := 1.4
const TAME_M := 0.10 ## calming chance per m

static func sp_index(sp: StringName) -> int:
	return SPECIES.find(sp)

static func region(x: float, z: float) -> int:
	var cx := clampi(int(floorf((x + HALF) / REGION)), 0, GRID - 1)
	var cz := clampi(int(floorf((z + HALF) / REGION)), 0, GRID - 1)
	return cz * GRID + cx

static func region_center(r: int) -> Vector3:
	return Vector3(-HALF + (r % GRID + 0.5) * REGION, 0.0, -HALF + (r / GRID + 0.5) * REGION)

static func neighbors(r: int) -> Array:
	var out := []
	var cx := r % GRID
	var cz := r / GRID
	for dz in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			if (dx != 0 or dz != 0) and cx + dx >= 0 and cx + dx < GRID and cz + dz >= 0 and cz + dz < GRID:
				out.append((cz + dz) * GRID + cx + dx)
	return out

static func region_tier(r: int) -> int:
	return MonsterDB.tier_at(region_center(r))

## 「北東の、里から歩いてだいぶ遠く」
static func region_words(r: int) -> String:
	var c := region_center(r)
	if r in VILLAGE_REGIONS:
		return "風見の里のまわり"
	return "%sの、%s" % [HistoryData.DIR_NAMES[HistoryData.dir_between(TerrainGen.SPAWN_POS, c)],
		HistoryData.BAND_NAMES[HistoryData.band_for(Vector2(c.x, c.z).length())]]

static func form_name(sp: StringName, form: StringName) -> String:
	if form == &"base" or not FORM_NAMES.has(sp):
		return MonsterDB.BASE[sp]["name"] if MonsterDB.BASE.has(sp) else ""
	return FORM_NAMES[sp].get(form, "")
