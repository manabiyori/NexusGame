class_name HistoryText
extends RefCounted
## A record -> one line of the world chronicle (Appendix B). Records hold no sentences, so the
## same record reads the same everywhere (other languages, online).

## The whole sentence, with who did it ("セツが欠けた石板の仕組みを解明した").
static func line(rec: Dictionary) -> String:
	var a := actor_name(rec)
	var s := body(rec)
	match StringName(str(rec.get("kind", ""))):
		&"found", &"study_start", &"study_done", &"route_walked", &"rumor", &"milestone", &"ecology":
			return "%sが%s" % [a, s]
		&"study_yield":
			return "%sは%s" % [a, s]
		&"note":
			if str(rec.get("actor", {}).get("kind", "")) == "npc":
				return "%s「%s」" % [a, s]
	return s

## The sentence without the actor (the chronicle shows the name in its own colour).
static func body(rec: Dictionary) -> String:
	var subject := StringName(str(rec.get("subject", "")))
	var data: Dictionary = rec.get("data", {}) if rec.get("data") is Dictionary else {}
	var n := HistoryData.name_of(subject)
	match StringName(str(rec.get("kind", ""))):
		&"found":
			return "%sを見つけた" % n
		&"study_start":
			return "%sの解明に取りかかった" % n
		&"study_yield":
			return "%sの研究を%sに譲った" % [n, "あなた"]
		&"study_done":
			return "%sの仕組みを解明した" % n
		&"listed":
			var s := HistoryData.subject(subject)
			var who := str(data.get("solver_name", ""))
			if who != "" and str(data.get("solver", "")).begins_with("p-"):
				who = who_of(str(data["solver"]), who)
			return "世界図鑑に『%s』が登録された（%s）" % [n, ("解明：" + who) if who != "" else s.get("learned", "").left(12) + "…"]
		&"route_open":
			if str(data.get("variant", "trail")) == "bridge":
				return "%sに橋がかかった" % n
			return "新しい道『%s』が開かれた" % n
		&"route_walked":
			return "『%s』を初めて通り抜けた" % n
		&"facility_built":
			return "『%s』の先に%sができた" % [n, HistoryData.route(subject).get("facility_name", "")]
		&"rumor":
			var dir := StringName(str(data.get("dir", "n")))
			var band := clampi(int(data.get("band", 0)), 0, HistoryData.BAND_NAMES.size() - 1)
			return "%sのほう、%sで、%sがあるという噂を聞いた" % [HistoryData.DIR_NAMES.get(dir, "北"), HistoryData.BAND_NAMES[band],
				HistoryData.KIND_PHRASES.get(HistoryData.kind_of(subject), "見慣れないもの")]
		&"note":
			var li := int(data.get("line", -1))
			var lines: Array = HistoryData.NOTES.get(str(rec.get("actor", {}).get("id", "")), [])
			if li >= 0 and li < lines.size():
				return lines[li]
			return "世界年代記が書き始められた"
		&"milestone":
			if str(data.get("what", "")) == "base":
				return "拠点の焚き火をともした"
			if str(data.get("what", "")) in REALM_WHATS:
				return _realm(str(data.get("what", "")), str(data.get("id", "")))
			return "%sの主を倒した" % _site_name(str(data.get("id", "")))
		&"ecology":
			return _ecology(subject, data)
	return "（読めない記録）"

## 4-4 (Appendix B): 「北東の里から歩いてだいぶ遠くで、大きく育った苔玉（古苔玉）を見つけた」
static func _ecology(sp: StringName, data: Dictionary) -> String:
	if not MonsterDB.BASE.has(sp):
		return "（読めない記録）"
	var dir := StringName(str(data.get("dir", "n")))
	var band := clampi(int(data.get("band", 0)), 0, HistoryData.BAND_NAMES.size() - 1)
	var at := "%sの%sで、" % [HistoryData.DIR_NAMES.get(dir, "北"), HistoryData.BAND_NAMES[band]]
	var n: String = MonsterDB.BASE[sp]["name"]
	match str(data.get("what", "")):
		"shrunk":
			return "%s痩せた%s（%s）が増えているのに気づいた" % [at, n, EcoData.form_name(sp, &"small")]
		"grew":
			return "%s大きく育った%s（%s）を見つけた" % [at, n, EcoData.form_name(sp, &"big")]
		"tame_wild":
			return "%s人に慣れた%s（%s）を見つけた" % [at, n, EcoData.form_name(sp, &"tame")]
		"nushi_seen":
			return "%s%sの気配を感じた" % [at, EcoData.form_name(sp, &"nushi")]
		"nushi_down":
			return "%sを倒した" % EcoData.form_name(sp, &"nushi")
		"new_species":
			return "夜の森で%sを初めて見た" % n
	return "（読めない記録）"

static func actor_name(rec: Dictionary) -> String:
	var a = rec.get("actor", {})
	return who(a) if a is Dictionary else "?"

## 4-8: in the shared world (みんなの世界) other players read 「〇〇さん」 and only my own
## records are mine. The world sets these when it loads the history.
static var shared := false
static var my_id := ""

static func is_me(actor: Dictionary) -> bool:
	return str(actor.get("kind", "")) == "player" and (not shared or str(actor.get("id", "")) == my_id)

static func who_of(id: String, name: String) -> String:
	return who({"id": id, "name": name, "kind": "player"})

static func who(actor: Dictionary) -> String:
	var n := str(actor.get("name", "?"))
	if shared and str(actor.get("kind", "")) == "player" and str(actor.get("id", "")) != my_id:
		return n + "さん"
	return n

## 4-5〜4-7: the far realms' milestones (Appendix B-5).
const REALM_WHATS := ["realm_enter", "realm_boss", "realm_name", "realm_marks", "realm_land"]
const REALM_LINES := {
	"realm_enter": {"sky": "風の環をくぐり、浮遊大陸に降り立った", "deep": "水底の渦をくぐり、深海領域へ潜った", "city": "名のない門をくぐり、忘却都市に入った"},
	"realm_boss": {"sky": "雲居の大鶴を倒し、空の灯をともした", "deep": "深淵の渦殻を倒し、水底の記憶を持ち帰った", "city": "名なしの守衛を倒し、都の柱に触れた"},
	"realm_land": {"sky": "雲の上の大地『天原』に降り立った"},
}
const CITY_NAMES := {"yunagi": "夕凪の都", "kazemusubi": "風結びの都", "kaeribi": "還り灯の都"}

static func _realm(what: String, id: String) -> String:
	match what:
		"realm_name":
			return "名のない都に『%s』と名をつけた" % CITY_NAMES.get(id, "？")
		"realm_marks":
			return "三つの印をそろえた"
	return REALM_LINES.get(what, {}).get(id, "遠い地を旅した")

static func _site_name(id: String) -> String:
	if id == String(DungeonSites.SKY_ID):
		return DungeonSites.SKY_NAME
	if id == String(DungeonSites.CITY_ID):
		return DungeonSites.CITY_NAME
	if id == String(DungeonSites.DEEP_ID):
		return DungeonSites.DEEP_NAME
	for b in DungeonSites.BIG:
		if String(b[1]) == id:
			return b[2]
	return "ダンジョン"

## "第12日"
static func day_label(t: float) -> String:
	return "第%d日" % HistoryData.day_of(t)
