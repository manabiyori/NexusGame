extends Node3D
## World root: builds the Primeval Forest from the fixed seed, restores the save, autosaves.
## Dev args: --look=female:hair:color, --skip-title, --no-monsters, --give=id:n,..., --place=x,z,tx,tz, --trace=<path>, --cam= / --camrel= debug camera, --teleport-to=<id>, --reset-save, --time=<0..1>

const AUTOSAVE_SEC := 60.0

var gen: TerrainGen
var _autosave := 0.0
## True while the title screen is shown over the world (nothing is saved then).
var in_title := false
var monsters: MonsterSpawner
var combat_hud: CombatHud
var village: Village
var interact_hub: InteractHub
var inventory_menu: InventoryMenu
var skill_menu: SkillMenu
var dungeons: DungeonRun
var shop_menu: ShopMenu
var gathering := Gathering.new()
var build: BuildSystem
var build_bar: BuildBar
var storage_menu: StorageMenu
var story: StoryDirector
var horse: Horse ## the elder's horse, once given
var _clock := 0.0

@onready var player: Player = $Player
@onready var env: EnvironmentController = $WorldEnvironment

func _ready() -> void:
	gen = TerrainGen.new(GameConfig.NEXUS_SEED)
	var args := OS.get_cmdline_user_args()
	if args.has("--reset-save"):
		Discovery.reset()
	Discovery.load_state()
	var t0 := Time.get_ticks_msec()
	$Terrain.build(gen)
	var t1 := Time.get_ticks_msec()
	var walk := Walkability.new(gen)
	$Landmarks.build(gen, walk)
	dungeons = DungeonRun.new()
	dungeons.name = "Dungeons"
	add_child(dungeons)
	dungeons.setup(self, gen, player, walk, $Landmarks.positions.values())
	dungeons.entered.connect(func(_s): $Minimap.visible = false)
	dungeons.left.connect(func(_s): $Minimap.visible = true)
	var t2 := Time.get_ticks_msec()
	var clear_spots: Array = $Landmarks.positions.values() + [Village.CENTER]
	for s in dungeons.sites:
		clear_spots.append(s["pos"])
	$Vegetation.build(gen, clear_spots)
	print("[world] terrain %d ms, landmarks %d ms, vegetation %d ms" % [t1 - t0, t2 - t1, Time.get_ticks_msec() - t2])
	player.gen = gen
	$Discoveries.build(gen, $Landmarks.positions, $Vegetation.points, player, walk)
	$Exploration.build(gen, player)
	$Minimap.setup($Exploration, player)
	$WorldMap.setup($Exploration, player, $Discoveries)
	$HUD.setup(player, $CameraRig, $Discoveries)
	$Journal.player = player
	add_to_group("world")
	_build_adventure()
	story = StoryDirector.new()
	story.name = "Story"
	add_child(story)
	story.setup(self)
	_restore(args)
	$Discoveries.found.connect(func(_d, _at): save_game())
	$PauseMenu.save_requested.connect(save_game)
	$PauseMenu.quality_changed.connect(_on_quality_changed)
	$PauseMenu.title_requested.connect(func(): $Title.open(self))
	_dev_args(args)
	$CameraRig.global_position = player.global_position
	creator = CharacterCreate.new()
	creator.name = "CharacterCreate"
	add_child(creator)
	creator.chosen.connect(_on_look_chosen)
	$Title.play_started.connect(_maybe_create_character)
	if TitleScreen.should_show(args) and not TitleScreen.skip_next:
		$Title.open(self, true)
	else:
		_maybe_create_character.call_deferred()
	TitleScreen.skip_next = false

var creator: CharacterCreate

## First start (or a save from before phase 3): choose how the hero looks.
func _maybe_create_character() -> void:
	if not has_look():
		creator.open()
	else:
		story.begin()

func _on_look_chosen(l: HeroLook) -> void:
	_look_chosen = true
	player.apply_look(l)
	save_game()
	story.begin()

## Combat layer: monsters, combat HUD, death and respawn.
func _build_adventure() -> void:
	monsters = MonsterSpawner.new()
	monsters.name = "Monsters"
	add_child(monsters)
	monsters.build(gen, player)
	monsters.safe_zones = [[TerrainGen.SPAWN_POS, MonsterSpawner.VILLAGE_SAFE]]
	if OS.get_cmdline_user_args().has("--no-monsters"):
		monsters.process_mode = Node.PROCESS_MODE_DISABLED
	combat_hud = CombatHud.new()
	combat_hud.name = "CombatHud"
	add_child(combat_hud)
	combat_hud.setup(player.combat)
	player.combat.died.connect(_on_player_died)
	village = Village.new()
	village.name = "Village"
	add_child(village)
	village.build(gen)
	interact_hub = InteractHub.new()
	interact_hub.name = "InteractHub"
	add_child(interact_hub)
	interact_hub.setup(player, $Discoveries)
	inventory_menu = InventoryMenu.new()
	inventory_menu.name = "InventoryMenu"
	inventory_menu.combat = player.combat
	add_child(inventory_menu)
	skill_menu = SkillMenu.new()
	skill_menu.name = "SkillMenu"
	skill_menu.combat = player.combat
	add_child(skill_menu)
	skill_menu.closed.connect(save_game)
	shop_menu = ShopMenu.new()
	shop_menu.name = "ShopMenu"
	shop_menu.combat = player.combat
	add_child(shop_menu)
	village.shop_requested.connect(shop_menu.open_shop)
	shop_menu.rested.connect(_on_rested)
	shop_menu.closed.connect(save_game)
	gathering.setup($Vegetation.points[&"tree"], $Vegetation.points[&"rock"])
	player.combat.swing_hook = _on_swing
	player.combat.area_struck.connect(func(at: Vector3, reach: float):
		for i in 10:
			var a := TAU * i / 10.0
			Burst.spawn(self, at + Vector3(cos(a) * reach * 0.8, 0.9, sin(a) * reach * 0.8), Color(1.0, 0.88, 0.55), 6))
	player.combat.technique_used.connect(func(id: StringName): combat_hud.toast(PlayerCombat.NAMES[id]))
	build = BuildSystem.new()
	build.name = "Building"
	add_child(build)
	build.setup(gen, player)
	build_bar = BuildBar.new()
	build_bar.name = "BuildBar"
	add_child(build_bar)
	build_bar.setup(build)
	storage_menu = StorageMenu.new()
	storage_menu.name = "StorageMenu"
	storage_menu.combat = player.combat
	storage_menu.store = build.storage
	add_child(storage_menu)
	storage_menu.closed.connect(save_game)
	build.chest_opened.connect(storage_menu.open)
	build.bed_used.connect(_on_bed)
	build.campfire_used.connect(_on_campfire)
	build.base_changed.connect(_on_base_changed)
	$WorldMap.places = func():
		var out := [[Village.CENTER, "風見の里", Color(1.0, 0.85, 0.5)]] + dungeons.map_places()
		if build.base_pos() != Vector3.INF:
			out.append([build.base_pos(), "拠点", Color(1.0, 0.55, 0.3)])
		return out

func _on_base_changed(pos: Vector3) -> void:
	monsters.safe_zones = [[TerrainGen.SPAWN_POS, MonsterSpawner.VILLAGE_SAFE]]
	if pos != Vector3.INF:
		monsters.safe_zones.append([pos, 32.0])
		if build.active: # placed just now (not loaded from the save)
			combat_hud.toast("拠点ができた。倒れてもここで目覚める")

func _on_bed() -> void:
	player.combat.stats.heal(player.combat.stats.max_hp())
	combat_hud.show_fade("ぐっすり眠った", "HPがすべて回復した", func():
		env.day.time_of_day = 0.3
		save_game(), 0.2)

func _on_campfire() -> void:
	player.combat.stats.heal(player.combat.stats.max_hp())
	player.play_oneshot("Interact", 0.6)
	combat_hud.toast("焚き火で体を休めた。HPが回復した")
	save_game()

func _on_swing() -> void:
	var r := gathering.hit(player.global_position, player.facing(), _clock)
	if r.is_empty():
		return
	var at: Vector3 = r["at"]
	var top := Vector3(at.x, player.global_position.y + 1.6, at.z)
	if r.has("depleted"):
		DamageNumber.spawn(self, top, "もう取れない", Color(0.75, 0.75, 0.75))
		return
	var it := ItemDB.get_item(r["item"])
	if randf() < player.combat.skills.bonus(&"gather_bonus"):
		r["count"] += 1
	player.combat.inv.add(r["item"], r["count"])
	DamageNumber.spawn(self, top, "+%d %s" % [r["count"], it.name], Color(0.85, 1.0, 0.75))
	Burst.spawn(self, top - Vector3.UP * 0.6, Color(0.75, 0.6, 0.4) if r["item"] == &"wood" else Color(0.8, 0.8, 0.78), 16)

## Where the player wakes up after falling in battle or using a return feather.
func respawn_point() -> Vector3:
	var base := build.base_pos() if build else Vector3.INF
	if base != Vector3.INF:
		var b := base + Vector3(1.6, 0, 1.6)
		return Vector3(b.x, maxf(gen.height_at(b.x, b.z), base.y) + 0.3, b.z)
	var p := TerrainGen.SPAWN_POS + Vector3(0, 0, 4)
	return Vector3(p.x, gen.height_at(p.x, p.z) + 0.3, p.z)

func _on_player_died() -> void:
	if horse and player.riding():
		horse.dismount()
	var c := player.combat
	var lost := roundi(c.inv.coins * maxf(0.0, 0.1 - c.skills.bonus(&"death_loss_cut")))
	combat_hud.show_fade("力尽きた…", ("晶貨を %d 落とした。　" % lost if lost > 0 else "") + ("拠点で" if build.base_pos() != Vector3.INF else "里で") + "目を覚ます…", func():
		c.inv.coins -= lost
		c.revive()
		dungeons.leave(true)
		player.clear_oneshot()
		player.place_at(respawn_point())
		$CameraRig.global_position = player.global_position
		save_game(), 2.4)

func _on_rested() -> void:
	combat_hud.show_fade("ぐっすり眠った", "HPがすべて回復した", func():
		env.day.time_of_day = 0.3
		save_game(), 0.2)

func return_home() -> void:
	combat_hud.show_fade("", "", func():
		dungeons.leave(true)
		player.place_at(respawn_point())
		$CameraRig.global_position = player.global_position, 0.2)

func _restore(args: PackedStringArray) -> void:
	var out := SaveBridge.restore(Discovery.extra.get("state", {}), $Exploration.grid, env.day)
	var pos: Vector3 = out["player_pos"]
	pos.y = maxf(pos.y, gen.height_at(pos.x, pos.z) + 0.3)
	player.place_at(pos)
	var hero = Discovery.extra.get("hero", {})
	if hero is Dictionary:
		if hero.get("skills") is Dictionary: # before stats: skills set the max HP the saved HP is checked against
			player.combat.skills.from_dict(hero["skills"])
		if hero.get("powers") is Dictionary:
			player.combat.powers.from_dict(hero["powers"])
		if hero.get("stats") is Dictionary:
			player.combat.stats.from_dict(hero["stats"])
		if hero.get("inv") is Dictionary:
			player.combat.inv.from_dict(hero["inv"])
	build.from_data(Discovery.extra.get("build", {}))
	var sd = Discovery.extra.get("story")
	story.restore(sd if sd is Dictionary else {}, not (sd is Dictionary) and Discovery.extra.has("state"))
	if story.story.horse_given:
		var hd = Discovery.extra.get("horse")
		spawn_horse(village.horse_spot())
		if hd is Dictionary:
			horse.from_dict(hd)
	var dd = Discovery.extra.get("dungeons", {})
	if dd is Dictionary:
		dungeons.from_data(dd)
	var look_d = Discovery.extra.get("look")
	for a in args:
		if a.begins_with("--look="): # dev: --look=female:hair:color
			var p := a.substr(7).split(":")
			look_d = {"sex": p[0], "hair": int(p[1]) if p.size() > 1 else 0, "hair_color": int(p[2]) if p.size() > 2 else 0}
			_look_chosen = true
	if look_d is Dictionary:
		var l := HeroLook.new()
		l.from_dict(look_d)
		player.apply_look(l)
	for a in args:
		if a.begins_with("--time="):
			env.day.time_of_day = a.substr(7).to_float()

func save_game() -> void:
	if in_title:
		return
	var at := dungeons.outside_pos() if dungeons.in_dungeon() else player.global_position
	Discovery.extra["state"] = SaveBridge.capture(at, $Exploration.grid, env.day)
	Discovery.extra["dungeons"] = dungeons.to_data()
	Discovery.extra["hero"] = {"stats": player.combat.stats.to_dict(), "inv": player.combat.inv.to_dict(), "skills": player.combat.skills.to_dict(), "powers": player.combat.powers.to_dict()}
	Discovery.extra["build"] = build.to_data()
	Discovery.extra["story"] = story.to_dict()
	if horse:
		Discovery.extra["horse"] = horse.to_dict()
	if has_look():
		Discovery.extra["look"] = player.hero.look.to_dict()
	Discovery.save_state()

## False until the player has chosen a look (new game, or a save from before phase 3).
func has_look() -> bool:
	return Discovery.extra.has("look") or _look_chosen

var _look_chosen := false

## Puts the elder's horse into the world (once), standing at `at`.
func spawn_horse(at: Vector3) -> void:
	if horse == null:
		horse = Horse.new()
		horse.name = "Horse"
		horse.setup(player, gen)
		add_child(horse)
	horse.global_position = at
	horse.rotation.y = PI * 0.75

func _call_horse() -> void:
	if horse == null:
		combat_hud.toast("まだ馬を持っていない")
	elif dungeons.in_dungeon():
		combat_hud.toast("ダンジョンの中には馬を呼べない")
	elif not player.riding():
		horse.call_to(player)
		combat_hud.toast("口笛を吹いた")

func _process(delta: float) -> void:
	if not in_title and Input.is_action_just_pressed("call_horse") and player.input_enabled and not UiState.any_open():
		_call_horse()
	_clock += delta
	_autosave += delta
	if _autosave >= AUTOSAVE_SEC:
		_autosave = 0.0
		save_game()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_game()

func _on_quality_changed(level: Quality.Level) -> void:
	env.apply_quality(level)
	$Vegetation.apply_quality()

func _dev_args(args: PackedStringArray) -> void:
	for a in args:
		if a.begins_with("--tour="): # dev: visit every landmark on foot, log falls
			_tour.call_deferred(a.substr(7))
		if a.begins_with("--teleport-to="): # stand 2m from a discovery
			var at: Vector3 = $Discoveries.position_of(StringName(a.substr(14)))
			if at != Vector3.INF:
				player.place_at(Vector3(at.x + 2.0, gen.height_at(at.x + 2.0, at.z) + 0.3, at.z))
		elif a.begins_with("--place="): # stand at x,z facing toward tx,tz
			var v := a.substr(8).split_floats(",")
			player.place_at(Vector3(v[0], gen.height_at(v[0], v[1]) + 0.3, v[1]))
			$CameraRig.global_position = player.global_position
			$CameraRig.yaw = atan2(-(v[2] - v[0]), -(v[3] - v[1]))
		elif a.begins_with("--enter="): # dev: walk into a dungeon (site id) after a few seconds
			var sid := StringName(a.substr(8))
			get_tree().create_timer(4.0).timeout.connect(func(): dungeons.enter(dungeons.site(sid)))
		elif a.begins_with("--warp="): # dev: --warp=goal after --enter
			var kind := StringName(a.substr(7))
			get_tree().create_timer(9.0).timeout.connect(func(): dungeons.warp(kind))
		elif a == "--horse": # dev: have the elder's horse, standing beside the player
			story.story.horse_given = true
			spawn_horse(player.global_position + Vector3(2.5, 0, 0))
		elif a == "--ride": # dev: with --horse, start in the saddle after a moment
			get_tree().create_timer(3.0).timeout.connect(func(): if horse: horse.mount(player))
		elif a == "--boss": # dev: after --enter=big_*, go straight to the boss hall
			get_tree().create_timer(8.0).timeout.connect(func(): dungeons.dev_boss())
		elif a == "--flow": # dev: after --enter, clear a floor, descend and leave (prints [flow])
			get_tree().create_timer(9.0).timeout.connect(func(): dungeons.dev_flow())
		elif a.begins_with("--power="): # dev: --power=wind_ride,root_climb
			for id in a.substr(8).split(","):
				player.combat.powers.grant(StringName(id))
		elif a.begins_with("--level="): # dev: start at this level
			player.combat.stats.level = clampi(a.substr(8).to_int(), 1, PlayerStats.MAX_LEVEL)
			player.combat.stats.hp = player.combat.stats.max_hp()
			player.combat.stats.changed.emit()
		elif a.begins_with("--learn="): # dev: --learn=sw_edge,sw_spin
			for id in a.substr(8).split(","):
				player.combat.skills.learn(StringName(id), player.combat.stats.level)
		elif a.begins_with("--open="): # dev: open a menu after a few seconds (skills)
			var which := a.substr(7)
			get_tree().create_timer(6.0).timeout.connect(func(): if which == "skills": skill_menu.open())
		elif a.begins_with("--give="): # dev: --give=wood:40,stone:20
			for part in a.substr(7).split(","):
				var kv := part.split(":")
				player.combat.inv.add(StringName(kv[0]), kv[1].to_int() if kv.size() > 1 else 1)
		elif a.begins_with("--build-demo="): # dev: a small house of every piece at x,z
			var v := a.substr(13).split_floats(",")
			_build_demo(Vector3(v[0], 0, v[1]))
		elif a.begins_with("--trace="): # log player state twice a second
			_trace.call_deferred(a.substr(8))
		elif a.begins_with("--cam=") or a.begins_with("--camrel="):
			var rel := a.begins_with("--camrel=")
			var v := a.substr(9 if rel else 6).split_floats(",")
			if rel: # y values are relative to the ground
				v[1] += gen.height_at(v[0], v[2])
				v[4] += gen.height_at(v[3], v[5])
			var cam := Camera3D.new()
			cam.far = 2000.0
			add_child(cam)
			cam.global_position = Vector3(v[0], v[1], v[2])
			cam.look_at(Vector3(v[3], v[4], v[5]))
			cam.make_current()

## Dev: lays out a 2x2-cell house with every kind of piece, snapped like the player would.
func _build_demo(at: Vector3) -> void:
	var c := Vector3(floorf(at.x / 3.0) * 3.0, 0, floorf(at.z / 3.0) * 3.0)
	var plan := [
		[&"floor", c + Vector3(1.5, 0, 1.5), 0], [&"floor", c + Vector3(4.5, 0, 1.5), 0],
		[&"floor", c + Vector3(1.5, 0, 4.5), 0], [&"floor", c + Vector3(4.5, 0, 4.5), 0],
		[&"door_wall", c + Vector3(1.5, 0, 0.2), 0], [&"window_wall", c + Vector3(4.5, 0, 0.2), 0],
		[&"wall", c + Vector3(0.2, 0, 1.5), 0], [&"stone_wall", c + Vector3(0.2, 0, 4.5), 0],
		[&"wall", c + Vector3(5.8, 0, 1.5), 0], [&"window_wall", c + Vector3(5.8, 0, 4.5), 0],
		[&"wall", c + Vector3(1.5, 0, 5.8), 0], [&"wall", c + Vector3(4.5, 0, 5.8), 0],
		[&"roof", c + Vector3(1.5, 0, 1.5), 2], [&"roof", c + Vector3(4.5, 0, 1.5), 2],
		[&"roof", c + Vector3(1.5, 0, 4.5), 0], [&"roof", c + Vector3(4.5, 0, 4.5), 0],
		[&"chest", c + Vector3(1.0, 0, 5.0), 0], [&"bed", c + Vector3(4.5, 0, 4.2), 0],
		[&"campfire", c + Vector3(3.0, 0, -3.0), 0], [&"torch", c + Vector3(-0.8, 0, -0.8), 0],
		[&"fence", c + Vector3(7.5, 0, 0.0), 1], [&"fence", c + Vector3(7.5, 0, 3.0), 1],
		[&"stairs", c + Vector3(-1.5, 0, 7.5), 2],
	]
	for e in plan:
		var t: StringName = e[0]
		var p: Vector3 = e[1]
		var y := gen.height_at(p.x, p.z)
		var hit := Vector3(p.x, y, p.z)
		if BuildCatalog.kind_of(t) == &"object":
			var f = BuildGrid._floor_in(BuildGrid._cell_center(hit), build.pieces)
			if f != null:
				hit.y = f["pos"].y
		var s := BuildGrid.snap(t, hit, Vector3.UP, build.pieces, gen.height_at, e[2])
		build.load_pieces([{"type": t, "pos": s["pos"], "rot": s["rot"]}])

## Dev: write player position / swimming / stamina / on-floor every 0.5 s until quit.
func _trace(path: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	var ap: AnimationPlayer = player.model.find_child("AnimationPlayer", true, false)
	f.store_line("anims: %s" % [ap.get_animation_list() if ap else []])
	while is_inside_tree():
		f.store_line("%.1f pos=%s ground=%.2f swim=%s floor=%s stamina=%.1f" % [Time.get_ticks_msec() / 1000.0,
			player.global_position.snappedf(0.01), gen.height_at(player.global_position.x, player.global_position.z),
			player.swimming, player.is_on_floor(), player.stamina.value]
			+ (" anim=%s" % ap.current_animation if ap else "")
			+ " hp=%d lv=%d coins=%d monsters=%d" % [player.combat.stats.hp, player.combat.stats.level, player.combat.inv.coins, monsters.live_count()])
		f.flush()
		await get_tree().create_timer(0.5).timeout

## Dev: hop near each landmark, walk toward it for 8s, record whether the player ever fell through the ground.
func _tour(log_path: String) -> void:
	var lines: PackedStringArray = []
	var stops: Array = [[&"spawn", TerrainGen.SPAWN_POS + Vector3(0, 0, -30)]]
	for k in $Landmarks.positions:
		stops.append([k, $Landmarks.positions[k]])
	for s in stops:
		var target: Vector3 = s[1]
		var dir := Vector3(target.x, 0, target.z).normalized()
		if dir == Vector3.ZERO:
			dir = Vector3.BACK
		var start := target - dir * 28.0
		start.y = gen.height_at(start.x, start.z) + 0.5
		player.place_at(start)
		$CameraRig.global_position = start
		var d := target - start
		$CameraRig.yaw = atan2(-d.x, -d.z)
		Input.action_press("move_forward")
		var min_clear := INF
		var t := 0.0
		while t < 8.0:
			await get_tree().physics_frame
			t += get_physics_process_delta_time()
			var p := player.global_position
			min_clear = minf(min_clear, p.y - gen.height_at(p.x, p.z))
		Input.action_release("move_forward")
		var moved := Vector2(player.global_position.x - start.x, player.global_position.z - start.z).length()
		var fell := min_clear < -1.0
		lines.append("%s: moved %.1fm, min ground clearance %.2fm, %s" % [s[0], moved, min_clear, "FELL" if fell else "ok"])
	var f := FileAccess.open(log_path, FileAccess.WRITE)
	f.store_string("\n".join(lines) + "\n")
	f.close()
