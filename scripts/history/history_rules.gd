class_name HistoryRules
extends RefCounted
## Rules of the world history that need no nodes: whether the player can start a piece of research
## (and why not), and which subject an explorer takes up.

## ctx: {levels: {study: lv}, items: {item: n}, in_dungeon: bool,
##       where: &"site" / &"office" / &"lab" / &"none", near: subject id at the site (or &"")}
## Returns {ok, reason, yield}: reason is the line shown under the button (also when ok and an
## explorer would hand the research over).
static func can_start(h: HistoryService, subject: StringName, ctx: Dictionary) -> Dictionary:
	var s := HistoryData.subject(subject)
	if s.is_empty():
		return _no("研究できない")
	var info := h.subject_info(subject)
	if info["stage"] == 0:
		return _no("まだ見つけていない")
	if info["stage"] >= 3:
		return _no("もう解明した")
	if ctx.get("in_dungeon", false):
		return _no("ダンジョンの中では始められない")
	var studying = info["studying"]
	if studying != null and studying["actor"].get("id") == h.me()["id"]:
		return _no("研究中（あと %s）" % HistoryData.mmss(studying["ready_t"] - h.now()))
	if studying != null and studying["actor"]["kind"] == "player": # someone else in the shared world
		return _no("%sさんが研究中（あと %s）" % [studying["actor"]["name"], HistoryData.about_min(studying["ready_t"] - h.now())])
	var lv: int = ctx.get("levels", {}).get(s["study"], 1)
	if lv < s["lv"]:
		return _no("%s Lv%d で解明できる" % [StudyData.name_of(s["study"]), s["lv"]])
	var short := missing_items(s, ctx.get("items", {}))
	if not short.is_empty():
		return _no("素材が足りない（%s）" % "、".join(short))
	var where: StringName = ctx.get("where", &"none")
	if s["where"] == &"site":
		if where != &"site" or ctx.get("near", &"") != subject:
			return _no("現地で始める（%sの近くへ）" % HistoryData.name_of(subject))
	elif not where in [&"office", &"lab"]:
		return _no("里の記録所で始める")
	if h.free_slots() <= 0:
		var names: Array[String] = []
		for r in h.studies_running():
			if r["actor"].get("id") == h.me()["id"]:
				names.append(HistoryData.name_of(r["subject"]))
		return _no("研究席がいっぱい（%sを研究中）" % "・".join(names))
	if studying != null:
		return {"ok": true, "yield": true, "reason": "%sが研究中（あと %s）— 先に始めれば譲ってもらえる" % [studying["actor"]["name"], HistoryData.about_min(studying["ready_t"] - h.now())]}
	return {"ok": true, "yield": false, "reason": ""}

static func _no(reason: String) -> Dictionary:
	return {"ok": false, "yield": false, "reason": reason}

## "光る胞子 あと2" for each material that is short.
static func missing_items(s: Dictionary, items: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for id in s["cost"]:
		var lack: int = s["cost"][id] - int(items.get(id, 0))
		if lack > 0:
			out.append("%s あと%d" % [ItemDB.get_item(id).name, lack])
	return out

## True when the player has the level and the materials for `subject` (wherever they stand).
static func player_ready(subject: StringName, ctx: Dictionary) -> bool:
	var s := HistoryData.subject(subject)
	if s.is_empty():
		return false
	return int(ctx.get("levels", {}).get(s["study"], 1)) >= s["lv"] and missing_items(s, ctx.get("items", {})).is_empty()

## The subject explorer `npc_id` may take up now, or &"". Keeps the player's fun (4-4):
## only things the player found and left alone, after the grace time, at most three in all,
## one at a time, the hardest first.
static func npc_pick(h: HistoryService, npc_id: String, ctx: Dictionary) -> StringName:
	var e := HistoryData.explorer(npc_id)
	if e.is_empty():
		return &""
	if h.npc_solves() >= HistoryData.NPC_MAX_SOLVES:
		return &""
	for r in h.studies_running():
		if r["actor"]["kind"] == "npc":
			return &""
	var best: StringName = &""
	var best_lv := -1
	for s in HistoryData.SUBJECTS:
		var id: StringName = s["id"]
		if not s["kind"] in e["study"]:
			continue
		var info := h.subject_info(id)
		if info["stage"] != 1 or info["studying"] != null or info["player_started"]:
			continue
		var grace := HistoryData.NPC_GRACE * (2.0 if player_ready(id, ctx) else 1.0)
		if h.now() < float(info["found_t"]) + grace:
			continue
		if s["lv"] > best_lv: # SUBJECTS is in number order: ties keep the smaller number
			best = id
			best_lv = s["lv"]
	return best
