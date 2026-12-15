class_name EcoService
extends Node
## The living ecosystem in the world (4-4): runs the eco clock, makes the monsters of a camp from
## its region's numbers, hears kills, calmings and releases, and tells the player what changed
## (toasts, the 主's banner, biology experience, the world chronicle). The numbers live in EcoState.

signal form_seen(sp: StringName, form: StringName)
signal nushi_down(sp: StringName, region: int)
signal season_changed(phase: int)

const TOAST_GAP := 5.0

var state := EcoState.new()
var player: Player
var hud: CombatHud
var notifier: StudyNotifier
var busy: Callable ## -> bool: hold notices (a conversation, the title)
var save: Callable
var base_info: Callable ## -> [base position (Vector3.INF: none), pieces]
var off := false ## --eco-off: monsters as before 4-4
var _queue: Array = []
var _gap := 0.0
var _tick := 0.0

func setup(p_player: Player, p_hud: CombatHud, p_notifier: StudyNotifier) -> void:
	player = p_player
	hud = p_hud
	notifier = p_notifier

func studies() -> Studies:
	return player.combat.studies if player and player.combat else null

## A camp monster's numbers for region `r` (the 主 when `nushi`).
func make_spec(sp: StringName, tier: int, r: int, nushi := false) -> MonsterSpec:
	var spec := MonsterDB.spec(sp, tier)
	var s := EcoData.sp_index(sp)
	if off or s < 0:
		return spec
	EcoRules.apply(spec, state.vv(r, s, tier), state.m_of(r, s), state.season(), nushi)
	spec.region = r
	return spec

# --- events from the spawner and the pens ---------------------------------------------------

func on_killed(m: Monster, r: int) -> void:
	var s := EcoData.sp_index(m.spec.id)
	if off or s < 0:
		return
	if m.was_tamed:
		state.on_tamed(r, s, m.spec.nushi)
		return
	state.on_kill(r, s, m.spec.nushi)
	if m.spec.nushi:
		_on_nushi_down(m, r, s)

func _on_nushi_down(m: Monster, r: int, s: int) -> void:
	var sp := m.spec.id
	var nm := EcoData.form_name(sp, &"nushi")
	if state.first("nushi_xp:%s" % sp) and studies():
		studies().add_xp(&"biology", EcoData.NUSHI_XP)
	state.see_form(sp, &"nushi")
	_history("nushi_down", sp, r)
	if notifier:
		notifier.push("%sを倒した" % nm, "%sは、しばらく静かになる" % EcoData.region_words(r), Color(1.0, 0.82, 0.3))
	nushi_down.emit(sp, r)
	if save.is_valid():
		save.call()

## A kept creature went back to the wild (4-3 PenService.released).
func on_released(rec: Dictionary) -> void:
	var t = rec.get("traits", {})
	var home := int(t.get("reg", -1)) if t is Dictionary else -1
	state.on_released(StringName(str(rec.get("sp", ""))), home, float(rec.get("bond", 0.0)), state.base_region)

# --- the clock and what the player sees ---------------------------------------------------------

func _process(delta: float) -> void:
	if off or player == null:
		return
	state.advance(delta)
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.5
		if player.realm == &"": # 4-5: a far realm is no region of the map (the clock still runs)
			_look()
	_gap -= delta
	if not _queue.is_empty() and _gap <= 0.0 and not _busy():
		hud.toast(_queue.pop_front())
		_gap = TOAST_GAP

func _busy() -> bool:
	return hud == null or hud.banner_busy() or hud.boss_shown() or hud.fading() or (busy.is_valid() and busy.call())

func notify(text: String) -> void:
	if not text in _queue:
		_queue.append(text)

func _look() -> void:
	var pp := player.global_position
	state.visit(EcoData.region(pp.x, pp.z))
	if base_info.is_valid():
		var b: Array = base_info.call()
		state.base_region = EcoData.region(b[0].x, b[0].z) if b[0] != Vector3.INF else -1
		state.base_pieces = int(b[1])
	if state.season_count() != state.season_seen:
		if state.season_count() > state.season_seen:
			var ph := state.season()
			var sp: StringName = EcoData.SEASON_SPECIES[ph]
			notify("季節が移った：%s（%s）" % [EcoData.SEASONS[ph], ("%sが多い" % MonsterDB.BASE[sp]["name"]) if sp != &"" else "生き物がひっそりしている"])
			season_changed.emit(ph)
		state.season_seen = state.season_count()
	for n in get_tree().get_nodes_in_group("monster"):
		if not (n is Monster) or not n.alive():
			continue
		var m: Monster = n
		var d := m.global_position.distance_to(pp)
		if m.spec.id == EcoData.MOTH:
			if d < EcoData.SEE_RANGE and state.first("evemoth"):
				state.see_form(EcoData.MOTH, &"base")
				notify("夜の灯りに、宵蛾が寄ってきた")
				_history("new_species", EcoData.MOTH, EcoData.region(m.global_position.x, m.global_position.z))
			continue
		if m.spec.region < 0:
			continue
		if m.spec.nushi:
			if d < EcoData.NUSHI_AURA and not m.nushi_noticed:
				m.nushi_noticed = true
				state.see_form(m.spec.id, &"nushi")
				notify("%sに%sの気配がする" % [EcoData.region_words(m.spec.region), EcoData.form_name(m.spec.id, &"nushi")])
				if state.first("hist:%s:nushi" % m.spec.id):
					_history("nushi_seen", m.spec.id, m.spec.region)
			continue
		if d >= EcoData.SEE_RANGE:
			continue
		var seen := [m.spec.form] if m.spec.form != &"tame" else []
		if m.spec.m >= EcoData.FORM_AT:
			seen.append(&"tame")
		for f in seen:
			_saw(m.spec.id, f, m.spec.region)

## First sight of a form: toast, biology, chronicle (each once per species and form).
func _saw(sp: StringName, form: StringName, r: int) -> void:
	if not state.see_form(sp, form) or form == &"base":
		return
	notify(EcoData.FORM_TOASTS[form] % MonsterDB.BASE[sp]["name"])
	if state.first("xp:%s:%s" % [sp, form]) and studies():
		studies().add_xp(&"biology", EcoData.FORM_XP)
	if state.first("hist:%s:%s" % [sp, form]):
		_history({&"small": "shrunk", &"big": "grew", &"tame": "tame_wild"}[form], sp, r)
	form_seen.emit(sp, form)

func _history(what: String, sp: StringName, r: int) -> void:
	var c := EcoData.region_center(r)
	History.add_ecology(what, sp, HistoryData.dir_between(TerrainGen.SPAWN_POS, c), HistoryData.band_for(Vector2(c.x, c.z).length()))

# --- for the screens -------------------------------------------------------------------------

## The plain words for a region and species (biology Lv5).
func words(r: int, s: int) -> String:
	return EcoService.describe(state, r, s)

static func describe(st: EcoState, r: int, s: int) -> String:
	if not st.visited.has(r):
		return "まだ入ったことのない土地。"
	var n: String = MonsterDB.BASE[EcoData.SPECIES[s]]["name"]
	var p := st.p_of(r, s)
	var amount := "とても多い" if p >= 1.3 else ("多い" if p >= 1.05 else ("いつも通りいる" if p >= 0.75 else ("少ない" if p >= 0.4 else "ほとんどいない")))
	var tier := EcoData.region_tier(r)
	var vv := st.vv(r, s, tier)
	var build := "、大きく育っているようだ" if vv >= EcoData.FORM_AT else ("、小さく痩せているようだ" if vv <= -EcoData.FORM_AT else "")
	var tame := "。人に慣れている" if st.m_of(r, s) >= EcoData.FORM_AT else ""
	var nushi := "。主の気配あり" if st.nushi_ready(r, s) else ""
	return "%sが%s%s%s%s。" % [n, amount, build, tame, nushi]

## Numbers and the cause (biology Lv9).
static func detail(st: EcoState, r: int, s: int) -> String:
	if not st.visited.has(r):
		return ""
	var tier := EcoData.region_tier(r)
	var v := st.v_of(r, s)
	var form := EcoRules.form_of(st.vv(r, s, tier), st.m_of(r, s), false)
	var cause := "とくになし"
	if st.h_of(r, s) >= 8.0:
		cause = "狩りすぎ"
	elif v <= -EcoData.FORM_AT:
		cause = "狩りすぎのなごり"
	elif st.q_of(r, s) >= 2.0 and v > 0.05:
		cause = "放っておいた"
	elif st.m_of(r, s) >= 0.2:
		cause = "人の気配"
	if st.nushi_ready(r, s):
		cause += "（主が出る）"
	return "数 %.1f／体つき %+.1f（%s）／人慣れ %.1f／最後に倒してから %.1f日\n原因：%s" % [st.p_of(r, s), v,
		EcoData.FORM_LABELS[form], st.m_of(r, s), st.q_of(r, s), cause]
