class_name MonsterDB
extends RefCounted
## Original monster species of the Primeval Forest, scaled by distance from the village.

const BASE := {
	&"mossling": {"name": "苔玉", "hp": 22, "attack": 9, "defense": 1, "xp": 6, "coins": Vector2i(4, 8),
		"drop": &"moss_tuft", "drop_chance": 0.5, "speed": 3.2, "notice": 12.0, "attack_range": 1.6, "windup": 0.55, "recover": 0.9},
	&"thornback": {"name": "棘背猪", "hp": 60, "attack": 14, "defense": 4, "xp": 18, "coins": Vector2i(10, 16),
		"drop": &"thorn", "drop_chance": 0.45, "speed": 4.2, "notice": 16.0, "attack_range": 2.4, "windup": 0.8, "recover": 1.3, "charge": true},
	&"sporelamp": {"name": "胞子灯", "hp": 38, "attack": 10, "defense": 2, "xp": 14, "coins": Vector2i(8, 12),
		"drop": &"glow_spore", "drop_chance": 0.4, "speed": 1.6, "notice": 15.0, "attack_range": 10.0, "windup": 1.0, "recover": 2.6, "ranged": true},
	# 4-4: comes at night to the lights of a region full of 胞子灯 (EcoData; not a camp species)
	&"evemoth": {"name": "宵蛾", "hp": 18, "attack": 8, "defense": 0, "xp": 9, "coins": Vector2i(5, 9),
		"drop": &"moth_dust", "drop_chance": 0.45, "speed": 4.6, "notice": 14.0, "attack_range": 3.0, "windup": 0.5, "recover": 1.0},
	# deep places only (dungeons)
	&"duskwing": {"name": "影羽", "hp": 26, "attack": 11, "defense": 1, "xp": 12, "coins": Vector2i(6, 10),
		"drop": &"dusk_feather", "drop_chance": 0.4, "speed": 5.4, "notice": 16.0, "attack_range": 2.6, "windup": 0.6, "recover": 1.1, "charge": true},
	&"shellcrab": {"name": "岩殻蟹", "hp": 80, "attack": 15, "defense": 8, "xp": 22, "coins": Vector2i(10, 18),
		"drop": &"rock_shell", "drop_chance": 0.45, "speed": 2.4, "notice": 12.0, "attack_range": 2.0, "windup": 0.9, "recover": 1.2},
	&"wisp": {"name": "鬼火", "hp": 30, "attack": 12, "defense": 2, "xp": 18, "coins": Vector2i(8, 14),
		"drop": &"wisp_ember", "drop_chance": 0.4, "speed": 2.2, "notice": 16.0, "attack_range": 11.0, "windup": 0.9, "recover": 2.2, "ranged": true},
	# 4-5 浮遊大陸 only (RealmRun; never in the overworld camps)
	&"cloudpuff": {"name": "雲綿", "hp": 34, "attack": 12, "defense": 1, "xp": 16, "coins": Vector2i(8, 12),
		"drop": &"cloud_cotton", "drop_chance": 0.5, "speed": 3.4, "notice": 14.0, "attack_range": 1.8, "windup": 0.5, "recover": 0.8},
	&"galewing": {"name": "嵐羽", "hp": 48, "attack": 16, "defense": 3, "xp": 24, "coins": Vector2i(10, 16),
		"drop": &"gale_feather", "drop_chance": 0.4, "speed": 5.8, "notice": 18.0, "attack_range": 2.6, "windup": 0.6, "recover": 1.2, "charge": true},
	&"isletortoise": {"name": "島亀", "hp": 120, "attack": 18, "defense": 12, "xp": 36, "coins": Vector2i(14, 22),
		"drop": &"sky_crystal", "drop_chance": 0.4, "speed": 1.8, "notice": 15.0, "attack_range": 9.0, "windup": 1.1, "recover": 2.4, "ranged": true},
	# 4-6 忘却都市 only
	&"nameless": {"name": "名なしの影", "hp": 70, "attack": 20, "defense": 6, "xp": 34, "coins": Vector2i(14, 20),
		"drop": &"lore_thread", "drop_chance": 0.45, "speed": 3.6, "notice": 15.0, "attack_range": 2.2, "windup": 0.7, "recover": 1.2},
	&"gearwarden": {"name": "歯車番", "hp": 150, "attack": 26, "defense": 16, "xp": 52, "coins": Vector2i(20, 30),
		"drop": &"old_gear", "drop_chance": 0.4, "speed": 2.0, "notice": 12.0, "attack_range": 2.6, "windup": 1.2, "recover": 1.8},
	# 4-7 深海領域 only (swim: 3D in the water, no gravity; on dry ground they walk)
	&"needlefin": {"name": "潮針魚", "hp": 30, "attack": 14, "defense": 2, "xp": 18, "coins": Vector2i(8, 12),
		"drop": &"thin_fin", "drop_chance": 0.5, "speed": 5.2, "notice": 16.0, "attack_range": 2.2, "windup": 0.55, "recover": 1.0, "charge": true, "swim": true},
	&"lanternjaw": {"name": "灯もらい", "hp": 90, "attack": 22, "defense": 6, "xp": 40, "coins": Vector2i(16, 24),
		"drop": &"lure_pearl", "drop_chance": 0.4, "speed": 3.0, "notice": 20.0, "attack_range": 3.0, "windup": 1.0, "recover": 1.6, "charge": true, "swim": true},
	&"whorlshell": {"name": "渦殻", "hp": 130, "attack": 20, "defense": 14, "xp": 44, "coins": Vector2i(18, 26),
		"drop": &"whorl_shell", "drop_chance": 0.45, "speed": 1.6, "notice": 14.0, "attack_range": 10.0, "windup": 1.2, "recover": 2.4, "ranged": true},
}
## Species of the realms (4-5〜4-7): fixed numbers, no ecosystem, no taming.
const REALM := [&"cloudpuff", &"galewing", &"isletortoise", &"nameless", &"gearwarden", &"needlefin", &"lanternjaw", &"whorlshell"]
## Species that live in the open world (the rest appear only in dungeons).
const OVERWORLD := [&"mossling", &"thornback", &"sporelamp"]
const TIER_STEP := 180.0 ## m from the village per strength tier
const MAX_TIER := 4

static func ids() -> Array:
	return BASE.keys()

## 1 near the village, up to MAX_TIER at the far edges of the forest.
static func tier_at(p: Vector3) -> int:
	var d := Vector2(p.x - TerrainGen.SPAWN_POS.x, p.z - TerrainGen.SPAWN_POS.z).length()
	return clampi(1 + int(d / TIER_STEP), 1, MAX_TIER)

static func spec(id: StringName, tier: int) -> MonsterSpec:
	var b: Dictionary = BASE[id]
	var k := 1.0 + 0.35 * (tier - 1)
	var s := MonsterSpec.new()
	s.id = id
	s.tier = tier
	s.name = b["name"]
	s.hp = roundi(b["hp"] * k)
	s.attack = roundi(b["attack"] * k)
	s.defense = roundi(b["defense"] * k)
	s.xp = roundi(b["xp"] * k * k)
	s.coins = Vector2i(roundi(b["coins"].x * k), roundi(b["coins"].y * k))
	s.drop = b["drop"]
	s.drop_chance = b["drop_chance"]
	s.speed = b["speed"]
	s.notice = b["notice"]
	s.attack_range = b["attack_range"]
	s.windup = b["windup"]
	s.recover = b["recover"]
	s.ranged = b.get("ranged", false)
	s.charge = b.get("charge", false)
	s.swim = b.get("swim", false)
	s.tameable = not id in REALM
	if id == &"isletortoise":
		s.shot_color = Color(0.7, 0.9, 1.0)
	elif id == &"whorlshell": # a pale-blue bubble
		s.shot_color = Color(0.55, 0.92, 1.0)
	return s
