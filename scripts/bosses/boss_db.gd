class_name BossDB
extends RefCounted
## The four guardians at the bottom of the big dungeons. Original creatures of PROJECT: NEXUS.
##
## Attack kinds (see Boss): slam = ring around itself, charge = rush in a line,
## spikes = bursts under the player's feet, volley = a fan of shots, wave = a ring that
## grows outward (jump or roll through it), summon = calls helpers.
## Phase two (at half HP) adds the "p2" moves and speeds every telegraph up.

const ALL_FOUR_GEAR := &"windward_garb"

const BOSSES := {
	&"big_forest": {
		"id": &"root_beast", "name": "根喰いの古獣", "hp": 900, "attack": 30, "defense": 6,
		"xp": 900, "coins": Vector2i(200, 260), "speed": 3.4, "radius": 2.0, "height": 3.6, "box": Vector3(3.6, 3.6, 6.4), "box_z": -0.4,
		"power": &"root_climb", "gear": &"rootfang_blade", "color": Color(0.45, 0.9, 0.4),
		"p1": [
			{"kind": &"slam", "range": 5.0, "windup": 1.1, "recover": 1.3, "radius": 5.5, "mult": 1.2},
			{"kind": &"charge", "range": 16.0, "windup": 1.0, "act": 0.9, "recover": 1.5, "mult": 1.0},
		],
		"p2": [
			{"kind": &"spikes", "range": 18.0, "windup": 1.2, "recover": 1.0, "count": 4, "radius": 2.2, "mult": 1.1},
			{"kind": &"summon", "range": 30.0, "windup": 0.9, "recover": 0.8, "count": 2, "minion": &"mossling"},
		],
	},
	&"big_meadow": {
		"id": &"storm_horn", "name": "嵐角の大獣", "hp": 1500, "attack": 38, "defense": 10,
		"xp": 1800, "coins": Vector2i(320, 400), "speed": 4.2, "radius": 1.6, "height": 3.8, "box": Vector3(2.8, 4.0, 6.0), "box_z": -0.6,
		"power": &"wind_ride", "gear": &"stormhide_mail", "color": Color(0.55, 0.8, 1.0),
		"p1": [
			{"kind": &"charge", "range": 16.0, "windup": 0.95, "act": 1.0, "recover": 1.4, "mult": 1.1},
			{"kind": &"wave", "range": 7.0, "windup": 1.1, "recover": 1.2, "radius": 12.0, "mult": 1.0},
		],
		"p2": [
			{"kind": &"volley", "range": 18.0, "windup": 0.9, "recover": 1.0, "count": 5, "mult": 0.8},
			{"kind": &"charge", "range": 16.0, "windup": 0.8, "act": 1.0, "recover": 0.6, "mult": 1.1},
		],
	},
	&"big_river": {
		"id": &"bog_maw", "name": "沼の大顎", "hp": 2300, "attack": 50, "defense": 14,
		"xp": 3000, "coins": Vector2i(460, 560), "speed": 3.0, "radius": 2.1, "height": 2.8, "box": Vector3(4.2, 2.6, 6.4), "box_z": -0.2,
		"power": &"water_breath", "gear": &"marshscale_mail", "color": Color(0.4, 0.95, 0.8),
		"p1": [
			{"kind": &"slam", "range": 5.5, "windup": 1.0, "recover": 1.2, "radius": 6.0, "mult": 1.3},
			{"kind": &"volley", "range": 18.0, "windup": 1.0, "recover": 1.2, "count": 3, "mult": 0.8},
		],
		"p2": [
			{"kind": &"spikes", "range": 18.0, "windup": 1.1, "recover": 0.9, "count": 5, "radius": 2.4, "mult": 1.1},
			{"kind": &"summon", "range": 30.0, "windup": 0.9, "recover": 0.8, "count": 2, "minion": &"shellcrab"},
		],
	},
	&"big_highland": {
		"id": &"crystal_warden", "name": "晶翼の守り手", "hp": 3200, "attack": 62, "defense": 18,
		"xp": 4500, "coins": Vector2i(640, 760), "speed": 3.6, "radius": 1.1, "height": 4.2, "box": Vector3(2.2, 4.4, 2.2), "box_z": 0.0,
		"power": &"crystal_guard", "gear": &"crystalwing_blade", "color": Color(0.85, 0.6, 1.0),
		"p1": [
			{"kind": &"volley", "range": 18.0, "windup": 0.9, "recover": 1.1, "count": 5, "mult": 0.8},
			{"kind": &"spikes", "range": 18.0, "windup": 1.1, "recover": 1.0, "count": 3, "radius": 2.4, "mult": 1.1},
		],
		"p2": [
			{"kind": &"wave", "range": 8.0, "windup": 1.0, "recover": 1.0, "radius": 13.0, "mult": 1.0},
			{"kind": &"charge", "range": 16.0, "windup": 0.85, "act": 0.9, "recover": 1.0, "mult": 1.2},
			{"kind": &"summon", "range": 30.0, "windup": 0.9, "recover": 0.8, "count": 2, "minion": &"wisp"},
		],
	},
	# 4-5 浮遊大陸: the guardian at the bottom of 風鳴りの空殿, under 天原 (grants 雲踏み)
	&"big_sky": {
		"id": &"canopy_wyrm", "name": "天蓋の石竜", "hp": 3400, "attack": 64, "defense": 19,
		"xp": 5000, "coins": Vector2i(700, 840), "speed": 3.8, "radius": 1.8, "height": 4.0, "box": Vector3(3.0, 3.8, 6.0), "box_z": 0.2,
		"power": &"cloud_step", "gear": &"wyrmstone_mantle", "color": Color(0.62, 0.86, 1.0),
		"p1": [
			{"kind": &"charge", "range": 16.0, "windup": 1.0, "act": 1.0, "recover": 1.4, "mult": 1.1},
			{"kind": &"volley", "range": 18.0, "windup": 0.9, "recover": 1.1, "count": 5, "mult": 0.8},
		],
		"p2": [
			{"kind": &"wave", "range": 8.0, "windup": 1.0, "recover": 1.0, "radius": 13.0, "mult": 1.0},
			{"kind": &"slam", "range": 5.5, "windup": 0.9, "recover": 1.0, "radius": 6.0, "mult": 1.25},
			{"kind": &"summon", "range": 30.0, "windup": 0.8, "recover": 0.8, "count": 2, "minion": &"galewing"},
		],
	},
	# 4-5 浮遊大陸: the guardian of the highest island (RealmRun; grants no power)
	&"realm_sky": {
		"id": &"cloud_crane", "name": "雲居の大鶴", "hp": 3800, "attack": 66, "defense": 20,
		"xp": 5500, "coins": Vector2i(760, 900), "speed": 4.4, "radius": 1.5, "height": 4.4, "box": Vector3(2.6, 4.4, 4.0), "box_z": 0.0,
		"power": &"", "gear": &"cloudcrane_blade", "color": Color(0.7, 0.9, 1.0),
		"p1": [
			{"kind": &"charge", "range": 16.0, "windup": 0.9, "act": 1.0, "recover": 1.3, "mult": 1.1},
			{"kind": &"wave", "range": 8.0, "windup": 1.0, "recover": 1.1, "radius": 13.0, "mult": 1.0},
		],
		"p2": [
			{"kind": &"volley", "range": 18.0, "windup": 0.8, "recover": 0.9, "count": 7, "mult": 0.8},
			{"kind": &"spikes", "range": 18.0, "windup": 1.0, "recover": 0.9, "count": 5, "radius": 2.4, "mult": 1.1},
			{"kind": &"summon", "range": 30.0, "windup": 0.8, "recover": 0.8, "count": 2, "minion": &"cloudpuff"},
		],
	},
	# 4-6 忘却都市: the guardian of the hall of the pillar (RealmRun; two pieces of gear, no power)
	&"realm_city": {
		"id": &"nameless_warden", "name": "名なしの守衛", "hp": 6000, "attack": 84, "defense": 28,
		"xp": 11000, "coins": Vector2i(1300, 1500), "speed": 3.8, "radius": 1.4, "height": 5.0, "box": Vector3(2.6, 5.0, 2.6), "box_z": 0.0,
		"power": &"", "gear": &"namegiver_blade", "gear2": &"weaver_robe", "color": Color(0.85, 0.8, 1.0),
		"p1": [
			{"kind": &"slam", "range": 6.0, "windup": 1.0, "recover": 1.1, "radius": 6.5, "mult": 1.3},
			{"kind": &"charge", "range": 16.0, "windup": 0.85, "act": 0.9, "recover": 1.1, "mult": 1.2},
			{"kind": &"volley", "range": 18.0, "windup": 0.9, "recover": 1.0, "count": 6, "mult": 0.8},
		],
		"p2": [
			{"kind": &"wave", "range": 8.0, "windup": 0.9, "recover": 0.9, "radius": 14.0, "mult": 1.1},
			{"kind": &"spikes", "range": 18.0, "windup": 1.0, "recover": 0.9, "count": 6, "radius": 2.4, "mult": 1.1},
			{"kind": &"summon", "range": 30.0, "windup": 0.8, "recover": 0.8, "count": 2, "minion": &"nameless"},
		],
	},
	# 4-6 忘却都市: the guardian at the bottom of 忘れ路の地下, under the dry canal (gear, no power)
	&"big_city": {
		"id": &"thread_binder", "name": "千糸の綴じ手", "hp": 4600, "attack": 74, "defense": 24,
		"xp": 7000, "coins": Vector2i(900, 1060), "speed": 3.6, "radius": 1.9, "height": 3.4, "box": Vector3(4.0, 3.2, 4.0), "box_z": 0.0,
		"power": &"", "gear": &"threadbound_mail", "color": Color(0.95, 0.8, 0.5),
		"p1": [
			{"kind": &"volley", "range": 18.0, "windup": 0.9, "recover": 1.1, "count": 5, "mult": 0.8},
			{"kind": &"slam", "range": 5.5, "windup": 1.0, "recover": 1.1, "radius": 6.0, "mult": 1.25},
		],
		"p2": [
			{"kind": &"spikes", "range": 18.0, "windup": 1.0, "recover": 0.9, "count": 5, "radius": 2.4, "mult": 1.1},
			{"kind": &"charge", "range": 16.0, "windup": 0.85, "act": 0.9, "recover": 1.1, "mult": 1.15},
			{"kind": &"summon", "range": 30.0, "windup": 0.8, "recover": 0.8, "count": 2, "minion": &"gearwarden"},
		],
	},
	# 4-7 深海領域: the guardian of 記憶の間, an air dome at the bottom (RealmRun; gear, no power).
	# Its minions are called into the dome's air, so they walk (Monster.water_top stays INF).
	&"realm_deep": {
		"id": &"abyss_whorl", "name": "深淵の渦殻", "hp": 4600, "attack": 74, "defense": 24,
		"xp": 7500, "coins": Vector2i(900, 1060), "speed": 3.0, "radius": 2.2, "height": 3.6, "box": Vector3(4.4, 3.4, 5.6), "box_z": -0.2,
		"power": &"", "gear": &"tidewarden_mail", "color": Color(0.45, 0.9, 1.0),
		"p1": [
			{"kind": &"slam", "range": 5.8, "windup": 1.0, "recover": 1.2, "radius": 6.5, "mult": 1.3},
			{"kind": &"volley", "range": 18.0, "windup": 1.0, "recover": 1.1, "count": 4, "mult": 0.8},
		],
		"p2": [
			{"kind": &"spikes", "range": 18.0, "windup": 1.0, "recover": 0.9, "count": 6, "radius": 2.4, "mult": 1.1},
			{"kind": &"wave", "range": 8.0, "windup": 1.0, "recover": 1.0, "radius": 14.0, "mult": 1.0},
			{"kind": &"summon", "range": 30.0, "windup": 0.9, "recover": 0.8, "count": 3, "minion": &"needlefin"},
		],
	},
	# 4-7 深海領域: the guardian at the top of 沈み灯の塔, the sunken tower of 青の回廊 (gear, no power)
	&"big_deep": {
		"id": &"tide_ray", "name": "潮翼の大鱏", "hp": 4400, "attack": 72, "defense": 22,
		"xp": 6800, "coins": Vector2i(860, 1000), "speed": 4.0, "radius": 2.4, "height": 2.8, "box": Vector3(5.0, 2.4, 4.4), "box_z": 0.0,
		"power": &"", "gear": &"mioakari_blade", "color": Color(0.5, 0.85, 1.0),
		"p1": [
			{"kind": &"charge", "range": 16.0, "windup": 0.9, "act": 0.9, "recover": 1.2, "mult": 1.1},
			{"kind": &"volley", "range": 18.0, "windup": 0.9, "recover": 1.1, "count": 5, "mult": 0.8},
		],
		"p2": [
			{"kind": &"wave", "range": 8.0, "windup": 0.9, "recover": 1.0, "radius": 13.0, "mult": 1.05},
			{"kind": &"spikes", "range": 18.0, "windup": 1.0, "recover": 0.9, "count": 5, "radius": 2.4, "mult": 1.1},
			{"kind": &"summon", "range": 30.0, "windup": 0.8, "recover": 0.8, "count": 2, "minion": &"whorlshell"},
		],
	},
}

static func get_boss(site_id: StringName) -> Dictionary:
	return BOSSES.get(site_id, {})

## The spec the player's sword reads (defense) — bosses use their own numbers for the rest.
static func spec(site_id: StringName) -> MonsterSpec:
	var d := get_boss(site_id)
	var s := MonsterSpec.new()
	s.id = d["id"]
	s.name = d["name"]
	s.tier = 9
	s.hp = d["hp"]
	s.attack = d["attack"]
	s.defense = d["defense"]
	s.xp = d["xp"]
	s.coins = d["coins"]
	s.speed = d["speed"]
	return s
