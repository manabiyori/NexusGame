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
	return str(a.get("name", "?")) if a is Dictionary else "?"

static func _site_name(id: String) -> String:
	for b in DungeonSites.BIG:
		if String(b[1]) == id:
			return b[2]
	return "ダンジョン"

## "第12日"
static func day_label(t: float) -> String:
	return "第%d日" % HistoryData.day_of(t)
