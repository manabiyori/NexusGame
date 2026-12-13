class_name SkillTree
extends RefCounted
## Three branches of skills bought with skill points (one per level gained).
## "max" ranks, "req" [[id, rank], ...] prerequisites, "fx" {stat: amount per rank},
## "active" marks a technique used with keys 1/2/3. The 極み nodes take many ranks so
## points keep a use all the way to level 999.

const BRANCHES := [[&"sword", "剣の道"], [&"guard", "守りの道"], [&"travel", "旅の道"]]

const NODES := {
	# 剣の道
	&"sw_edge": {"branch": &"sword", "name": "鋭い刃", "desc": "攻撃力 +4%", "max": 5, "fx": {&"attack_pct": 0.04}},
	&"sw_spin": {"branch": &"sword", "name": "回転斬り", "desc": "技［1］：周りの敵をまとめて斬る（スタミナ25）", "max": 1, "active": 1, "req": [[&"sw_edge", 1]]},
	&"sw_crit": {"branch": &"sword", "name": "会心の一撃", "desc": "会心（ダメージ2倍）の確率 +3%", "max": 5, "fx": {&"crit": 0.03}, "req": [[&"sw_edge", 2]]},
	&"sw_lunge": {"branch": &"sword", "name": "踏み込み斬り", "desc": "技［2］：一気に間合いを詰めて斬る（スタミナ30）", "max": 1, "active": 2, "req": [[&"sw_edge", 3]]},
	&"sw_charge": {"branch": &"sword", "name": "溜め斬り", "desc": "技［3］：力を溜めて大きく斬る（スタミナ35）", "max": 1, "active": 3, "req": [[&"sw_spin", 1], [&"sw_crit", 3]]},
	&"sw_master": {"branch": &"sword", "name": "剣の極み", "desc": "攻撃力 +1%（何度でも）", "max": 300, "fx": {&"attack_pct": 0.01}, "req": [[&"sw_charge", 1]]},
	# 守りの道
	&"gd_vigor": {"branch": &"guard", "name": "頑丈な体", "desc": "最大HP +6%", "max": 5, "fx": {&"hp_pct": 0.06}},
	&"gd_hide": {"branch": &"guard", "name": "硬い肌", "desc": "防御 +5%", "max": 5, "fx": {&"def_pct": 0.05}, "req": [[&"gd_vigor", 1]]},
	&"gd_roll": {"branch": &"guard", "name": "見切り", "desc": "前転の無敵時間 +0.05秒", "max": 3, "fx": {&"roll_iframe": 0.05}, "req": [[&"gd_vigor", 2]]},
	&"gd_regen": {"branch": &"guard", "name": "癒しの息", "desc": "HPの自然回復 +25%", "max": 4, "fx": {&"regen_pct": 0.25}, "req": [[&"gd_hide", 2]]},
	&"gd_thrift": {"branch": &"guard", "name": "転んでもただでは", "desc": "倒れた時に落とす晶貨 -2.5%", "max": 4, "fx": {&"death_loss_cut": 0.025}, "req": [[&"gd_roll", 1]]},
	&"gd_master": {"branch": &"guard", "name": "守りの極み", "desc": "最大HP +1%（何度でも）", "max": 300, "fx": {&"hp_pct": 0.01}, "req": [[&"gd_regen", 2], [&"gd_thrift", 1]]},
	# 旅の道
	&"tr_lungs": {"branch": &"travel", "name": "長い息", "desc": "スタミナ +8%", "max": 5, "fx": {&"stamina_pct": 0.08}},
	&"tr_swim": {"branch": &"travel", "name": "水かき", "desc": "泳ぐ速さ +6%", "max": 3, "fx": {&"swim_pct": 0.06}, "req": [[&"tr_lungs", 1]]},
	&"tr_gather": {"branch": &"travel", "name": "手際のよさ", "desc": "採集でたまに1つ多く取れる（+25%）", "max": 4, "fx": {&"gather_bonus": 0.25}, "req": [[&"tr_lungs", 1]]},
	&"tr_haggle": {"branch": &"travel", "name": "値切り上手", "desc": "店で買う値段 -4%", "max": 5, "fx": {&"shop_discount": 0.04}, "req": [[&"tr_gather", 1]]},
	&"tr_luck": {"branch": &"travel", "name": "旅の幸運", "desc": "拾う晶貨 +8%", "max": 5, "fx": {&"coin_pct": 0.08}, "req": [[&"tr_haggle", 2]]},
	&"tr_master": {"branch": &"travel", "name": "旅の極み", "desc": "得る経験値 +1%（何度でも）", "max": 300, "fx": {&"xp_pct": 0.01}, "req": [[&"tr_luck", 1], [&"tr_swim", 1]]},
}

signal changed

var ranks := {} ## StringName -> int

func rank(id: StringName) -> int:
	return ranks.get(id, 0)

func spent() -> int:
	var n := 0
	for id in ranks:
		n += ranks[id]
	return n

func points_available(level: int) -> int:
	return maxi(0, level - 1 - spent())

func can_learn(id: StringName, level: int) -> bool:
	if not NODES.has(id) or points_available(level) <= 0:
		return false
	var node: Dictionary = NODES[id]
	if rank(id) >= node["max"]:
		return false
	for req in node.get("req", []):
		if rank(req[0]) < req[1]:
			return false
	return true

func learn(id: StringName, level: int) -> bool:
	if not can_learn(id, level):
		return false
	ranks[id] = rank(id) + 1
	changed.emit()
	return true

func respec() -> void:
	ranks.clear()
	changed.emit()

func bonus(stat: StringName) -> float:
	var total := 0.0
	for id in ranks:
		var fx: Dictionary = NODES[id].get("fx", {})
		total += float(fx.get(stat, 0.0)) * ranks[id]
	return total

## Skill id bound to technique slot 1/2/3, or &"" if not learned.
func active_in_slot(slot: int) -> StringName:
	for id in NODES:
		if NODES[id].get("active", 0) == slot and rank(id) > 0:
			return id
	return &""

func to_dict() -> Dictionary:
	var d := {}
	for id in ranks:
		d[String(id)] = ranks[id]
	return d

func from_dict(d: Dictionary) -> void:
	ranks.clear()
	for k in d:
		var id := StringName(str(k))
		var v = d[k]
		if NODES.has(id) and (v is int or v is float) and int(v) > 0:
			ranks[id] = mini(int(v), NODES[id]["max"])
	changed.emit()
