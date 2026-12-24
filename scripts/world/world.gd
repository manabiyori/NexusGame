extends Node3D
## World root: builds the Primeval Forest from the fixed seed, restores the save, autosaves.
## Dev args: --history-skip=<sec>, --solve=<ids>, --found=<ids>, --history-walk=<routes|all>, --npc-off, --npc-fast, --open=chronicle|research|journey,
## --study=explore:5,tech:3, --base-skip=<sec>, --pen=mossling,..., --tower-reveal, --base-demo=x,z, --open=pen|lab|transfer|storage, --tools=lamp,scope,bearing, --frags=frag_01,..., --open=studies[:tech], --look=female:hair:color, --skip-title, --no-monsters, --give=id:n,..., --place=x,z,tx,tz, --trace=<path>, --cam= / --camrel= debug camera, --teleport-to=<id>, --reset-save, --time=<0..1>, --eco-skip=<days>, --eco-set=r:sp:p=,v=,m=,h=,q=, --season=0..3, --nushi=r:sp, --eco-off, --eco-lineup[=sp], --fell-near[=sec], --open=creatures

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
var realms: RealmRun ## 4-5〜4-7: the far realms
var realm_map: RealmMapMenu
var shop_menu: ShopMenu
var gathering := Gathering.new()
var build: BuildSystem
var build_bar: BuildBar
var storage_menu: StorageMenu
var story: StoryDirector
var horse: Horse ## the elder's horse, once given
var study_menu: StudyMenu
var study_notifier: StudyNotifier
var tools: FieldTools
var history_world: HistoryWorld
var explorers := ExplorerSim.new()
var research_menu: ResearchMenu
var devices: BaseDevices
var pen_menu: PenMenu
var lab_menu: LabMenu
var transfer_menu: TransferMenu
var eco: EcoService
var _clock := 0.0
## World-history notices waiting for a quiet moment: [kind ("toast"/"banner"), text, sub]
var _history_queue: Array = []
var _history_toast_gap := 0.0

@onready var player: Player = $Player
@onready var env: EnvironmentController = $WorldEnvironment

func _enter_tree() -> void:
	$Player.defer_body = true # 主人公の人形は最初の画面のあとで（起動の止まりを短く）

func _ready() -> void:
	BootTrace.mark("world")
	gen = TerrainGen.new(GameConfig.NEXUS_SEED)
	var args := OS.get_cmdline_user_args()
	if args.has("--reset-save"):
		Discovery.reset()
	# 世界づくりのあいだは止めて、「世界をつくっています…」を出す（画面とスマホの応答は止めない）
	_begin_loading()
	await get_tree().process_frame
	player.build_body()
	await get_tree().process_frame
	Discovery.load_state()
	_install_history(args)
	var pacer := Pacer.new(get_tree(), LOAD_BUDGET_MS)
	pacer.on_wait = _show_load
	var t0 := Time.get_ticks_msec()
	BootTrace.mark("prep")
	var prep := WorldPrep.new(gen, Discovery.all_defs())
	await prep.run_async(get_tree(), func(): _loader.show_progress(prep.progress() * 0.5, prep.step_name()))
	var pr: Dictionary = prep.result
	BootTrace.mark("terrain")
	_show_load()
	await $Terrain.build(gen, pacer, pr["slope"])
	var t1 := Time.get_ticks_msec()
	var walk: Walkability = pr["walk"]
	BootTrace.mark("landmarks")
	await $Landmarks.build(gen, walk, pr["landmarks"], pacer)
	await pacer.wait()
	BootTrace.mark("dungeons")
	dungeons = DungeonRun.new()
	dungeons.name = "Dungeons"
	add_child(dungeons)
	await dungeons.setup(self, gen, player, walk, $Landmarks.positions.values(), pr["dungeon_sites"], pacer)
	dungeons.entered.connect(func(_s): $Minimap.visible = false; BootTrace.mark("dungeon"))
	dungeons.left.connect(func(_s): $Minimap.visible = not realms.in_realm()) # the sky dungeon leads back into its realm
	BootTrace.mark("realms")
	realms = RealmRun.new()
	realms.name = "Realms"
	add_child(realms)
	await realms.setup(self, gen, player, walk, $Landmarks.positions.values(), dungeons.sites, pr["realm_sites"], pacer)
	realms.entered.connect(func(_s): $Minimap.visible = false; BootTrace.mark("realm"))
	realms.left.connect(func(_s): $Minimap.visible = true)
	var t2 := Time.get_ticks_msec()
	var clear_spots: Array = $Landmarks.positions.values() + [Village.CENTER]
	for s in dungeons.sites + realms.enabled_sites():
		clear_spots.append(s["pos"])
	BootTrace.mark("vegetation")
	await pacer.wait()
	await $Vegetation.build(gen, clear_spots, 26.0, pr["scatter"], pacer)
	print("[world] terrain %d ms, landmarks %d ms, vegetation %d ms" % [t1 - t0, t2 - t1, Time.get_ticks_msec() - t2])
	player.gen = gen
	BootTrace.mark("discoveries")
	await pacer.wait()
	await $Discoveries.build(gen, $Landmarks.positions, $Vegetation.points, player, walk, pr.get("discoveries", {}), pacer)
	await pacer.wait()
	$Exploration.build(gen, player, pr.get("map_base"))
	$Minimap.setup($Exploration, player)
	$WorldMap.setup($Exploration, player, $Discoveries)
	$HUD.setup(player, $CameraRig, $Discoveries)
	$Journal.player = player
	add_to_group("world")
	BootTrace.mark("adventure")
	await pacer.wait()
	await _build_adventure(pacer)
	await pacer.wait()
	BootTrace.mark("story")
	story = StoryDirector.new()
	story.name = "Story"
	add_child(story)
	story.setup(self)
	BootTrace.mark("restore")
	await pacer.wait()
	_restore(args)
	_restore_history(args)
	$Discoveries.found.connect(_on_discovered)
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
	_end_loading()
	if TitleScreen.should_show(args) and not TitleScreen.skip_next:
		BootTrace.mark("title")
		$Title.open(self, true)
	else:
		_maybe_create_character.call_deferred()
	TitleScreen.skip_next = false
	if TouchControls.wanted(): # スマホ: 指の操作
		touch = TouchControls.new()
		touch.name = "TouchControls"
		touch.camera = $CameraRig
		touch.busy = func(): return in_title or not player.input_enabled
		touch.has_button = _has_touch_button
		add_child(touch)
		$PauseMenu.add_shortcuts(touch)
		$Minimap.move_for_touch()

var touch: TouchControls

## 世界づくりの 1 回の区切り（ms）。スマホは PC の数倍かかるので、PC で小さめに。
const LOAD_BUDGET_MS := 40.0
## 世界をつくっている途中（止めてある・開発用のシャッターや自動操作も待つ）
var loading := false
var _loader: LoadingScreen
## 段階 -> [表示の割合, 名前]
const LOAD_STAGES := {"prep": [0.0, "高さ"], "terrain": [0.5, "地形"], "landmarks": [0.62, "目印"], "dungeons": [0.64, "ダンジョンの入口"],
	"realms": [0.66, "領域の門"], "vegetation": [0.68, "木と草"], "discoveries": [0.86, "発見物"], "adventure": [0.88, "魔物"], "village": [0.9, "里"], "menus": [0.91, "メニュー"], "building": [0.92, "建築"],
	"studies": [0.93, "研究"], "history": [0.94, "世界の歴史"], "base": [0.95, "拠点"], "eco": [0.96, "生き物"], "story": [0.97, "物語"],
	"restore": [0.98, "記録"]}

## 世界づくりで使う重い素材。計算のあいだに別のスレッドで読み始めておく（読み込みで止まらない）。
static func preload_paths() -> Array[String]:
	var out: Array[String] = []
	for t in ["Grass004", "Ground037", "Rock030", "Ground054", "Bark012"]:
		var ext := "png" if t == "Bark012" else "jpg"
		out.append("res://assets/textures/%s/Color.%s" % [t, ext])
		out.append("res://assets/textures/%s/NormalGL.%s" % [t, ext])
	for s in ["terrain", "water", "waterfall", "glow", "foliage", "grass", "map_view"]:
		out.append("res://shaders/%s.gdshader" % s)
	for k in Landmarks.SCENES:
		out.append(Landmarks.SCENES[k])
	out.append(HeroModel.ANIMS)
	for sex in HeroModel.BODY:
		out.append(HeroModel.BODY[sex])
		out.append("res://assets/characters/hero/hair/%s.gltf" % HeroModel.EYEBROWS[sex])
	for k in Village.KEEPER_LOOKS + [[&"male", 2, 3, &"elder_robe"]]:
		for p in OutfitDb.parts(k[0], k[3]):
			out.append(HeroModel.OUTFIT_DIR % p)
		var l := HeroLook.new()
		l.sex = k[0]
		l.hair = k[1]
		out.append(l.hair_file())
	out.append("res://scenes/ui/interact_prompt.tscn")
	out.append("res://scenes/ui/discovery_popup.tscn")
	var seen := {}
	var uniq: Array[String] = []
	for p in out:
		if not seen.has(p) and ResourceLoader.exists(p):
			seen[p] = true
			uniq.append(p)
	return uniq

## 作り直す前に、たくさんある草木と地形の欠片を少しずつ消す（一度に消すと止まるので）。
func dismantle() -> void:
	get_tree().paused = true
	var pacer := Pacer.new(get_tree(), LOAD_BUDGET_MS)
	var big: Array[Node] = []
	for holder in [$Vegetation, $Terrain]:
		for c in holder.get_children():
			if c.get_child_count() > 64: # 草木の当たり（形が何千もある）
				big.append(c)
			else:
				c.free()
			if pacer.due():
				await pacer.wait()
	for b in big:
		for c in b.get_children():
			c.free()
			if pacer.due():
				await pacer.wait()
		b.free()

func _begin_loading() -> void:
	for p in preload_paths(): # 起動の場面で読み終えていれば何もしない（作り直しのとき用）
		if not ResourceLoader.has_cached(p):
			ResourceLoader.load_threaded_request(p)
	loading = true
	get_tree().paused = true
	get_viewport().disable_3d = true
	_loader = LoadingScreen.new()
	_loader.name = "Loading"
	add_child(_loader)
	UiState.set_overlay(_loader, true)

func _show_load() -> void:
	var s: Array = LOAD_STAGES.get(BootTrace.stage, [_loader.fraction, ""])
	_loader.show_progress(s[0], s[1])

func _end_loading() -> void:
	loading = false
	get_tree().paused = false
	get_viewport().disable_3d = false
	UiState.set_overlay(_loader, false)
	_loader.queue_free()
	_loader = null

## スマホ: 力（晶護の盾）・技・道具のボタンは、持っているときだけ出す。
func _has_touch_button(action: String) -> bool:
	match action:
		"guard":
			return player.combat.powers.has(&"crystal_guard")
		"skill_1", "skill_2", "skill_3":
			return player.combat.skills.active_in_slot(int(action.right(1))) != &""
		"tool_use":
			return tools != null and not tools.studies.tools.is_empty()
	return true

var creator: CharacterCreate

## First start (or a save from before phase 3): choose how the hero looks.
func _maybe_create_character() -> void:
	if not has_look():
		BootTrace.mark("creator")
		creator.open()
	elif not dev_entry():
		story.begin()

func _on_look_chosen(l: HeroLook) -> void:
	_look_chosen = true
	BootTrace.mark("look_chosen")
	player.apply_look(l)
	save_game()
	if not dev_entry():
		story.begin()

## Dev runs that go straight somewhere (a realm, a dungeon, a flow, a test): the opening lines
## would cover the screen, so they are left for a normal start.
static func dev_entry() -> bool:
	for a in OS.get_cmdline_user_args():
		for p in ["--realm=", "--enter=", "--city-flow", "--deep-flow", "--chase-test", "--sky-dungeon", "--city-dungeon", "--deep-dungeon", "--flow", "--boss", "--cliff-test"]:
			if a.begins_with(p):
				return true
	return false

## Combat layer: monsters, combat HUD, death and respawn.
## 区切りごとに 1 フレーム待つ（段階の名前を記録して）
func _step(pacer: Pacer, id: String) -> void:
	if pacer:
		await pacer.wait()
	BootTrace.mark(id)

func _build_adventure(pacer: Pacer = null) -> void:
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
	await _step(pacer, "village")
	village = Village.new()
	village.name = "Village"
	add_child(village)
	await village.build(gen, pacer)
	await _step(pacer, "menus")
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
	await _step(pacer, "building")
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
	build.markers_changed.connect(_rebuild_safe_zones)
	build.notice.connect(combat_hud.toast)
	inventory_menu.store = build.storage
	await _step(pacer, "studies")
	_build_studies()
	await _step(pacer, "history")
	_build_history()
	await _step(pacer, "base")
	_build_base()
	await _step(pacer, "eco")
	_build_eco()
	$WorldMap.places = func():
		var out := [[Village.CENTER, "風見の里", Color(1.0, 0.85, 0.5)]] + dungeons.map_places() + realms.map_places()
		if build.base_pos() != Vector3.INF:
			out.append([build.base_pos(), "拠点", Color(1.0, 0.55, 0.3)])
		for pc in build.of_type(&"transfer_stone"):
			out.append([pc["pos"], "転送石", Color(1.0, 0.62, 0.35)])
		for pc in build.of_type(&"marker_stone"):
			out.append([pc["pos"], "標の石 %s" % devices.marker_name(pc), Color(1.0, 0.62, 0.35)])
		return out + history_world.map_places()
	$WorldMap.tower_marks = func(): return devices.tower_marks().map(func(t): return t["pos"])
	realm_map = RealmMapMenu.new()
	realm_map.name = "RealmMap"
	realm_map.run = realms
	add_child(realm_map)
	$WorldMap.alt_toggle = func() -> bool:
		if realm_map.closed_frame == Engine.get_process_frames():
			return true
		if realms.in_realm():
			if not UiState.any_open() and player.input_enabled:
				realm_map.open()
			return true
		return false
	shop_menu.realms = realms
	$Journal.realms = realms

## On the map or not: inside a dungeon or a far realm (4-5).
func in_area() -> bool:
	return dungeons.in_dungeon() or realms.in_realm()

## The base devices (4-3): kept creatures, the tower, the stones, the desk and their screens.
func _build_base() -> void:
	devices = BaseDevices.new()
	devices.name = "BaseDevices"
	add_child(devices)
	devices.setup(build, player, gen, combat_hud)
	devices.compass = $HUD.compass()
	devices.rig = $CameraRig
	devices.reveal = func(p: Vector3, r: float): $Exploration.reveal_at(p, r)
	devices.in_dungeon = in_area
	devices.tower_targets = _spot_targets
	devices.toast.connect(combat_hud.toast)
	devices.save_requested.connect(save_game)
	pen_menu = PenMenu.new()
	pen_menu.name = "PenMenu"
	pen_menu.combat = player.combat
	pen_menu.state = devices.state
	add_child(pen_menu)
	pen_menu.closed.connect(save_game)
	lab_menu = LabMenu.new()
	lab_menu.name = "LabMenu"
	lab_menu.combat = player.combat
	lab_menu.state = devices.state
	lab_menu.store_fn = build.material_store
	add_child(lab_menu)
	lab_menu.closed.connect(save_game)
	transfer_menu = TransferMenu.new()
	transfer_menu.name = "TransferMenu"
	transfer_menu.devices = devices
	add_child(transfer_menu)
	devices.open_pen = func(i: int): if not UiState.any_open(): pen_menu.open_pen(i)
	devices.open_lab = func(): if not UiState.any_open(): lab_menu.open()
	devices.open_transfer = func(): if not UiState.any_open(): transfer_menu.open()

## The living ecosystem (4-4): camps change with what the player does in each region.
func _build_eco() -> void:
	eco = EcoService.new()
	eco.name = "Ecosystem"
	add_child(eco)
	eco.setup(player, combat_hud, study_notifier)
	eco.busy = func(): return in_title or (story != null and story.dialogue.is_open())
	eco.save = save_game
	eco.base_info = func(): return [build.base_pos(), build.pieces.size()]
	monsters.eco = eco
	study_menu.forms_of = eco.state.forms_of
	monsters.is_night = func(): return env.day.is_night()
	devices.service.released.connect(eco.on_released)
	$Journal.eco = eco

## The five studies (L), their level-up banners and the tools made with 技術.
func _build_studies() -> void:
	var st := player.combat.studies
	study_menu = StudyMenu.new()
	study_menu.name = "StudyMenu"
	study_menu.combat = player.combat
	study_menu.studies = st
	study_menu.craft_context = _craft_context
	study_menu.stats = _study_stats
	add_child(study_menu)
	study_menu.closed.connect(save_game)
	study_menu.crafted.connect(_on_crafted)
	study_notifier = StudyNotifier.new()
	study_notifier.name = "StudyNotifier"
	add_child(study_notifier)
	study_notifier.setup(combat_hud, st)
	study_notifier.busy_extra = func(): return in_title or (story != null and story.dialogue.is_open())
	study_notifier.save = save_game
	st.leveled_up.connect(_on_study_level)
	$Exploration.ring_entered.connect(func(t: int): combat_hud.toast("遠くの地へ来た：第%d圏" % t))
	dungeons.fragment_found.connect(found_fragment)
	realms.fragment_found.connect(found_fragment)
	tools = FieldTools.new()
	tools.name = "FieldTools"
	tools.studies = st
	tools.player = player
	tools.camera = $CameraRig.cam
	tools.rig = $CameraRig
	tools.compass = $HUD.compass()
	tools.world_map = $WorldMap
	tools.view_pos = func(): return player.global_position
	tools.view_dir = func(): return -$CameraRig.cam.global_transform.basis.z
	tools.reveal = func(p: Vector3, r: float): $Exploration.reveal_at(p, r)
	tools.spot_targets = _spot_targets
	tools.bearing_targets = _bearing_targets
	tools.dungeon_found = func(id: StringName):
		if RealmData.kind_of(id) != &"":
			realms.mark_found(id, true)
		else:
			dungeons.mark_found(id, true)
	tools.toast.connect(combat_hud.toast)
	add_child(tools)

func _craft_context() -> Dictionary:
	return {"at_safe": MonsterSpawner.in_safe_zone(player.global_position, monsters.safe_zones), "in_dungeon": in_area()}

func _study_stats() -> Dictionary:
	var found := 0
	for s in dungeons.sites:
		if dungeons.state(s["id"])["found"]:
			found += 1
	return {"explore_pct": roundi($Exploration.grid.revealed_ratio() * 100.0), "found": Discovery.count(), "total": Discovery.total(),
		"dungeons_found": found, "dungeons_total": dungeons.sites.size(), "has_base": build.base_pos() != Vector3.INF}

func _on_crafted(t: StringName) -> void:
	combat_hud.toast("%sを作った" % StudyData.TOOLS[t]["name"])
	save_game()

func _on_study_level(id: StringName, _from: int, _to: int) -> void:
	if id == &"build":
		_rebuild_safe_zones() # 拠点の守り: the ward grows at once
	if devices:
		devices._refresh_creatures() # 見分ける目: rare ones get their mark at once

## Undiscovered things and unfound entrances, for the far-seeing tube.
func _spot_targets() -> Array:
	var out := []
	for d in $Discoveries.discoverables():
		if not Discovery.is_discovered(d.def.id):
			out.append({"id": d.def.id, "pos": d.world_pos, "kind": &"discovery", "name": d.def.display_name})
	for s in dungeons.sites:
		if not dungeons.state(s["id"])["found"]:
			out.append({"id": s["id"], "pos": s["pos"], "kind": &"dungeon", "name": s["name"]})
	for s in realms.enabled_sites():
		if not realms.state(s["kind"])["found"]:
			out.append({"id": s["id"], "pos": s["pos"], "kind": &"dungeon", "name": s["gate"]})
	return out

func _bearing_targets() -> Array:
	var out := []
	for d in $Discoveries.discoverables():
		if not Discovery.is_discovered(d.def.id):
			out.append({"id": d.def.id, "pos": d.world_pos})
	return out

func _on_discovered(def: DiscoveryDef, _at: Vector3) -> void:
	var c := player.combat
	var r := c.studies.on_discovery(def.id, def.category, def.placement in Discoverable.LANDMARKS)
	if r["coins"] > 0: # 遺物の目利き
		c.inv.coins += r["coins"]
		c.inv.changed.emit()
		combat_hud.toast("遺物の目利き：古い晶貨を %d 見つけた" % r["coins"])
	var frag := Studies.fragment_for_discovery(def.id)
	if frag != &"":
		found_fragment(frag)
	tools.on_registered(def.id)
	History.record_found(def.id)
	save_game()

## An inscription fragment turned up (a ruin, a deepest chest): archaeology +40 the first time.
func found_fragment(id: StringName) -> void:
	var st := player.combat.studies
	if not st.find_fragment(id):
		return
	var f := StudyData.fragment(id)
	if st.readable(id):
		combat_hud.toast("碑文の断片を見つけた（第%d片）" % f["no"])
		_say_fragment(f)
	else:
		combat_hud.toast("読めない古い文字を見つけた…（考古学 Lv%d で読める）" % f["need_lv"])

## Shows the text once the "新発見！" card is gone (they share the bottom of the screen).
## If another conversation is open, it is not shown (it stays in the study book).
func _say_fragment(f: Dictionary) -> void:
	var popup: CanvasLayer = $Discoveries.popup
	while is_inside_tree() and popup.visible:
		await get_tree().create_timer(0.25).timeout
	if not is_inside_tree() or story.dialogue.is_open():
		return
	story.dialogue.say("碑文　第%d片「%s」" % [f["no"], f["title"]], [f["text"]])

## Every place where no monster appears: the village, the base campfire (its ward grows with
## 建築), the rest huts of the world history and the marker stones (4-3). Everything that changes
## a zone calls this.
func _rebuild_safe_zones() -> void:
	monsters.safe_zones = MonsterSpawner.all_zones(build.base_pos(), player.combat.studies.base_safe_radius(),
		history_world.rest_zones() if history_world else [], build.marker_positions())

func _on_base_changed(pos: Vector3) -> void:
	_rebuild_safe_zones()
	if pos != Vector3.INF:
		if build.active: # placed just now (not loaded from the save)
			combat_hud.toast("拠点ができた。倒れてもここで目覚める")
			History.add_milestone("base", "")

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
	r["count"] += player.combat.studies.gather_bonus(r["item"]) # 木こりの腕・石切りの腕
	player.combat.studies.on_gather()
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
	var lost := c.studies.death_loss(c.inv.coins, build.base_pos() != Vector3.INF, c.skills.bonus(&"death_loss_cut"))
	combat_hud.show_fade("力尽きた…", ("晶貨を %d 落とした。　" % lost if lost > 0 else "") + ("拠点で" if build.base_pos() != Vector3.INF else "里で") + "目を覚ます…", func():
		c.inv.coins -= lost
		c.revive()
		dungeons.leave(true)
		realms.leave(true)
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
		realms.leave(true)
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
	realms.from_data(Discovery.extra.get("realms")) # none in a save from before 4-5: all as new
	var stud = Discovery.extra.get("studies")
	if stud is Dictionary:
		player.combat.studies.from_dict(stud)
	else:
		player.combat.studies.from_dict({})
		if Discovery.extra.has("state"): # a save from before the studies
			_migrate_studies()
	devices.load_state(Discovery.extra.get("base")) # none in a save from before 4-3: empty
	eco.state.from_dict(Discovery.extra.get("eco")) # none in a save from before 4-4: all as usual
	_rebuild_safe_zones()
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
	# a realm first: the sky dungeon's own way out leads into its realm, not onto the map
	var at := realms.outside_pos() if realms.in_realm() else (dungeons.outside_pos() if dungeons.in_dungeon() else devices.save_pos(player.global_position))
	Discovery.extra["state"] = SaveBridge.capture(at, $Exploration.grid, env.day)
	Discovery.extra["dungeons"] = dungeons.to_data()
	Discovery.extra["realms"] = realms.to_data()
	Discovery.extra["hero"] = {"stats": player.combat.stats.to_dict(), "inv": player.combat.inv.to_dict(), "skills": player.combat.skills.to_dict(), "powers": player.combat.powers.to_dict()}
	Discovery.extra["build"] = build.to_data()
	Discovery.extra["studies"] = player.combat.studies.to_dict()
	WorldMode.store(History, Discovery.extra)
	Discovery.extra["base"] = devices.state.to_dict()
	Discovery.extra["eco"] = eco.state.to_dict()
	Discovery.extra["story"] = story.to_dict()
	if horse:
		Discovery.extra["horse"] = horse.to_dict()
	if has_look():
		Discovery.extra["look"] = player.hero.look.to_dict()
	Discovery.save_state()

## Once, for a save from before the studies: experience from what the records already show.
func _migrate_studies() -> void:
	var info := {"cells": $Exploration.grid.revealed_count(), "landmarks": 0, "others": 0, "plants": 0, "ruins": 0,
		"dungeons_found": 0, "bosses": [], "pieces": build.pieces.size(), "types": [], "campfire": build.base_pos() != Vector3.INF}
	for id in Discovery.discovered_ids():
		var def := Discovery.get_def(id)
		if def == null:
			continue
		info["landmarks" if def.placement in Discoverable.LANDMARKS else "others"] += 1
		if def.category == &"plant":
			info["plants"] += 1
		elif def.category == &"ruin":
			info["ruins"] += 1
	for s in dungeons.sites:
		var st := dungeons.state(s["id"])
		if st["found"]:
			info["dungeons_found"] += 1
		if s["big"] and int(st.get("boss_kills", 0)) > 0:
			info["bosses"].append(s["id"])
	for pc in build.pieces:
		if not pc["type"] in info["types"]:
			info["types"].append(pc["type"])
	var studies := player.combat.studies
	studies.migrate(info)
	var parts: Array[String] = []
	var any := false
	for row in StudyData.STUDIES:
		var lv := studies.level(row[0])
		any = any or lv > 1
		parts.append("%s Lv%d" % [row[1], lv])
	if any:
		study_notifier.push("これまでの旅が学問になった", "　".join(parts) + "\n［L］学問帳で確かめる", Color(1.0, 0.9, 0.6), 7.0)

# --- world history (4-2) ------------------------------------------------------------------

## The history on the ground, the research screen, the record office and the notices.
func _build_history() -> void:
	var positions := {}
	for d in $Discoveries.discoverables():
		positions[d.def.id] = d.world_pos
	history_world = HistoryWorld.new()
	history_world.name = "HistoryWorld"
	add_child(history_world)
	history_world.setup(gen, player, {"positions": positions, "sites": dungeons.sites + realms.enabled_sites()})
	history_world.toast = combat_hud.toast
	history_world.in_dungeon = in_area
	history_world.changed.connect(_rebuild_safe_zones)
	history_world.research_requested.connect(open_research)
	history_world.chronicle_requested.connect(func(): if not UiState.any_open(): $Journal.open_chronicle())
	history_world.rested.connect(_on_history_rest)
	research_menu = ResearchMenu.new()
	research_menu.name = "ResearchMenu"
	research_menu.combat = player.combat
	research_menu.context = _research_ctx
	research_menu.toast = func(t: String): _history_queue.append(["toast", t, ""])
	add_child(research_menu)
	research_menu.closed.connect(save_game)
	research_menu.started.connect(func(_id): save_game())
	research_menu.chronicle_requested.connect(func():
		research_menu.close()
		$Journal.open_chronicle())
	village.records_requested.connect(func(): open_research(&"office"))
	player.combat.studies.species_star_up.connect(func(sp: StringName, star: int):
		if star == 1:
			History.record_found(sp))
	dungeons.power_gained.connect(func(pw: StringName):
		if pw == &"cloud_step":
			History.add_milestone("boss", String(DungeonSites.SKY_ID))
		for o in Story.ORDER:
			if o[1] == pw:
				History.add_milestone("boss", String(o[0])))

## Loads the history from the save (or starts it: a new game or a save from before 4-2).
func _restore_history(args: PackedStringArray) -> void:
	var hd = Discovery.extra.get("history")
	var used := false
	if _sh() is RemoteHistoryService:
		pass # loaded by _install_history; the finds of the save are sent after the first sync
	elif hd != null:
		used = History.from_dict(hd)
		if not used and hd is Dictionary and not hd.is_empty():
			Discovery.extra["history_unused"] = hd # another world's history: kept, not used
	else:
		History.from_dict({"world": GameConfig.NEXUS_SEED})
	var added := 0
	if _sh() is LocalHistoryService and History.records().is_empty():
		var found := []
		for id in Discovery.discovered_ids():
			found.append([id, Discovery.found_at(id)])
		for sp in StudyData.SPECIES:
			if player.combat.studies.species_stars(sp) >= 1:
				found.append([sp, 0])
		added = History.backfill(found)
		if added > 0:
			_history_queue.append(["toast", "これまでの発見が年代記に載った", ""])
	history_world.refresh(true)
	_rebuild_safe_zones()
	History.recorded.connect(_on_history_recorded)
	History.stage_changed.connect(_on_history_stage)
	History.route_opened.connect(_on_route_opened)
	History.facility_built.connect(_on_facility_built)
	if _sh() is RemoteHistoryService:
		_connect_shared()
	_history_dev_args(args)

# --- the shared world (4-8: みんなの世界) ------------------------------------------------

var _offline_label: Label

## History without its static type (it is the local or the shared service; see WorldMode).
func _sh():
	return History

var _offline_tick := 0.0

## Puts one's own history or the shared world's on History before anything uses it.
## Dev: --shared=fake (the stand-in server, joined on first use), --shared-name=<name>.
func _install_history(args: PackedStringArray) -> void:
	var fake := false
	var name := "テスト"
	for a in args:
		if a == "--shared=fake":
			fake = true
		elif a.begins_with("--shared-name="):
			name = a.substr(14).left(12)
	if fake:
		WorldMode.dev_fake_join(Discovery.extra, name)
	var mode := WorldMode.install(History, Discovery.extra, WorldMode.make_client(fake) if WorldMode.mode_of(Discovery.extra) == WorldMode.SHARED else null)
	print("[online] history: %s" % WorldMode.label(Discovery.extra))
	if mode == WorldMode.SHARED:
		var layer := CanvasLayer.new()
		layer.layer = 30
		add_child(layer)
		_offline_label = Label.new()
		_offline_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		_offline_label.offset_left = -360
		_offline_label.offset_right = -16
		_offline_label.offset_top = 50 # under the 図鑑 count
		_offline_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_offline_label.add_theme_font_size_override("font_size", 14)
		_offline_label.add_theme_color_override("font_color", Color(1.0, 0.82, 0.6, 0.85))
		_offline_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
		_offline_label.visible = false
		layer.add_child(_offline_label)

func _connect_shared() -> void:
	_sh().rejected.connect(_on_shared_rejected)
	_sh().caught_up.connect(_on_shared_caught_up)
	_sh().synced.connect(_on_shared_synced)
	_sh().blocked.connect(_on_shared_blocked)
	_sh().sync_now.call_deferred()

## The small "offline" note in the corner (the game goes on; writes wait).
func _shared_process(delta: float) -> void:
	if _offline_label == null:
		return
	_offline_tick -= delta
	if _offline_tick > 0.0:
		return
	_offline_tick = 0.2
	var off: bool = not _sh().is_online() and not in_title
	# hidden while a menu is open (the chronicle's counts sit in the same corner)
	_offline_label.visible = (off or _sh().blocked_reason() != "") and not UiState.any_open()
	if _sh().blocked_reason() != "":
		_offline_label.text = "書き込めません（新しい版が必要）"
	elif off:
		var n: int = _sh().pending_count()
		_offline_label.text = "オフライン" + ("（送信待ち %d）" % n if n > 0 else "")

## Someone else was first: the provisional record is gone; research materials come back.
func _on_shared_rejected(rec: Dictionary, reason: String, text: String) -> void:
	print("[online] rejected %s %s (%s): %s" % [rec["kind"], rec["subject"], reason, text])
	if rec["kind"] == "study_start":
		var s := HistoryData.subject(StringName(rec["subject"]))
		for id in s.get("cost", {}):
			player.combat.inv.add(id, s["cost"][id])
		text += "（素材は戻った）"
		print("[online] materials %s" % _dev_cost_counts(s.get("cost", {})))
	_history_queue.append(["toast", text, ""])
	history_world.refresh()
	save_game()

## Many records at once (coming back after a while): one notice; reading others' solves still teaches.
func _on_shared_caught_up(recs: Array) -> void:
	print("[online] caught up: %d records by others" % recs.size())
	for rec in recs:
		if rec["kind"] == "listed":
			var s := HistoryData.subject(StringName(rec["subject"]))
			if not s.is_empty():
				player.combat.studies.add_xp(s["study"], HistoryData.READ_XP)
		elif rec["kind"] == "facility_built" and str(rec["data"].get("facility", "")) == "lab":
			player.combat.studies.add_xp(&"tech", HistoryData.LAB_XP)
	history_world.refresh(true)
	_rebuild_safe_zones()
	_history_queue.append(["banner", WorldMode.caught_up_text(recs.size()), "年代記で読める"])
	save_game()

func _on_shared_synced() -> void:
	if _sh().need_backfill and _sh().is_online():
		var found := []
		for id in Discovery.discovered_ids():
			found.append([id, Discovery.found_at(id)])
		for sp in StudyData.SPECIES:
			if player.combat.studies.species_stars(sp) >= 1:
				found.append([sp, 0])
		var n: int = _sh().send_backfill(found)
		print("[online] backfill: %d finds sent" % n)
		if n > 0:
			_history_queue.append(["toast", WorldMode.backfill_text(n), ""])
		history_world.refresh(true)
		save_game()

func _on_shared_blocked(reason: String) -> void:
	print("[online] blocked: %s" % reason)
	if reason == "old_build":
		_history_queue.append(["banner", "みんなの世界は新しい版で遊ばれています", "新しい版を入れてください（ひとりの世界は「世界を選ぶ」から）"])
	else:
		_history_queue.append(["banner", "みんなの世界に入れませんでした", "タイトルの「世界を選ぶ」から入り直せます"])

func _levels() -> Dictionary:
	var st := player.combat.studies
	var out := {}
	for id in StudyData.ids():
		out[id] = st.level(id)
	return out

func _research_ctx() -> Dictionary:
	return {"levels": _levels(), "items": player.combat.inv.items, "in_dungeon": in_area()}

func _explorer_ctx() -> Dictionary:
	var positions := {}
	for d in $Discoveries.discoverables():
		positions[d.def.id] = d.world_pos
	return {"talked_elder": story.story.talked_elder, "discovered": Discovery.discovered_ids(), "positions": positions,
		"levels": _levels(), "items": player.combat.inv.items, "player_pos": player.global_position,
		"route_ends": history_world.route_ends()}

## Opens the research screen at a place (&"office", &"lab", or &"site" with the subject there).
func open_research(where: StringName, near: StringName = &"") -> void:
	if UiState.any_open() or not player.input_enabled or player.combat.stats.is_dead():
		return
	if in_area():
		combat_hud.toast("ここでは研究できない" if realms.in_realm() else "ダンジョンの中では研究できない")
		return
	research_menu.open_at(where, near)

func _history_process(delta: float) -> void:
	History.advance(delta)
	_shared_process(delta)
	if History.simulates_npcs() and History.now() >= float(History.npc["next_tick"]):
		explorers.tick(History, _explorer_ctx())
	_history_toast_gap -= delta
	if _history_queue.is_empty() or _history_busy():
		return
	var n: Array = _history_queue[0]
	if n[0] == "toast":
		if _history_toast_gap > 0.0:
			return
		_history_toast_gap = 1.2
		combat_hud.toast(n[1])
	else:
		study_notifier.push(n[1], n[2], Color(1.0, 0.9, 0.6))
	_history_queue.pop_front()

## Notices wait in dungeons, boss fights, conversations and fades.
func _history_busy() -> bool:
	return in_area() or combat_hud.boss_shown() or combat_hud.fading() or story.dialogue.is_open()

func _on_history_recorded(rec: Dictionary) -> void:
	var who: String = rec["actor"]["name"]
	var subject := StringName(rec["subject"])
	match rec["kind"]:
		"study_start":
			if rec["actor"]["kind"] == "npc" or not HistoryText.is_me(rec["actor"]): # 4-8: or another player
				_history_queue.append(["toast", "%sが%sの解明に取りかかった（あと %s）" % [HistoryText.who(rec["actor"]), HistoryData.name_of(subject), HistoryData.about_min(rec["data"]["ready_t"] - History.now())], ""])
		"study_yield":
			_history_queue.append(["toast", "%sは%sの研究をあなたに譲った" % [who, HistoryData.name_of(subject)], ""])
		"found":
			if rec["actor"]["kind"] == "player" and not HistoryText.is_me(rec["actor"]):
				_history_queue.append(["toast", "%sが%sを見つけた" % [HistoryText.who(rec["actor"]), HistoryData.name_of(subject)], ""])
		"route_walked":
			if HistoryText.is_me(rec["actor"]):
				player.combat.studies.add_xp(&"explore", HistoryData.WALK_XP)
				_history_queue.append(["toast", "%sを通り抜けた。まもなく何かができる" % HistoryData.name_of(subject), ""])
	if rec["kind"] == "study_start" and _sh() is RemoteHistoryService and HistoryText.is_me(rec["actor"]) and not _sh().is_online():
		_history_queue.append(["toast", "いまはオフライン。つながったら研究を始める（先に誰かが始めていたら素材は戻る）", ""])
	if rec["actor"]["kind"] == "player" and not in_title:
		save_game()

func _on_history_stage(subject: StringName, stage: int, _rec: Dictionary) -> void:
	if stage != 3:
		return
	var s := HistoryData.subject(subject)
	var info := History.subject_info(subject)
	if info["solver"] == History.me()["id"]:
		player.combat.studies.add_xp(s["study"], HistoryData.PLAYER_XP)
		_history_queue.append(["banner", "%sを解明した" % HistoryData.name_of(subject), s["learned"] + "\n世界図鑑に登録された"])
	else:
		player.combat.studies.add_xp(s["study"], HistoryData.READ_XP)
		var solver := {"id": info["solver"], "name": info["solver_name"], "kind": "player" if str(info["solver"]).begins_with("p-") else "npc"}
		_history_queue.append(["toast", "%sが%sを解明した。世界図鑑に登録された" % [HistoryText.who(solver), HistoryData.name_of(subject)], ""])

func _on_route_opened(route: StringName, variant: String) -> void:
	var r := HistoryData.route(route)
	_history_queue.append(["banner", "新しい道が開いた：%s" % r["name"], "川に橋がかかる" if variant == "bridge" else "里の外れに道しるべが立つ"])

func _on_facility_built(route: StringName, facility: String) -> void:
	var r := HistoryData.route(route)
	if facility == "lab":
		player.combat.studies.add_xp(&"tech", HistoryData.LAB_XP)
	_history_queue.append(["banner", "%sができた" % r["facility_name"], HistoryData.FACILITY_LINES.get(facility, "")])
	save_game()

func _on_history_rest(route: StringName) -> void:
	var wait := History.rest_wait(route)
	if wait > 0.0:
		combat_hud.toast("まだ休めない（あと %s）" % HistoryData.mmss(wait))
		return
	if player.combat.stats.hp >= player.combat.stats.max_hp() and player.stamina.value >= player.stamina.max:
		combat_hud.toast("いまは元気だ。休むのは疲れたときにしよう")
		return
	if not History.use_rest(route):
		return
	player.play_oneshot("Interact", 3.0)
	player.combat.stats.heal(player.combat.stats.max_hp())
	player.stamina.value = player.stamina.max
	combat_hud.toast("%sで体を休めた。HPとスタミナが回復した" % HistoryData.route(route)["facility_name"])
	save_game()

## Dev: --found=ids, --solve=ids, --history-skip=sec, --history-walk=all|routes, --npc-off, --npc-fast
## (in the order given).
func _history_dev_args(args: PackedStringArray) -> void:
	for a in args:
		if a == "--story-done": # dev: the opening was told and the elder was met
			story.story.intro_seen = true
			story.story.talked_elder = true
		elif a == "--npc-off":
			explorers.enabled = false
		elif a == "--npc-fast" and History.simulates_npcs():
			explorers.period = 5.0
			explorers.chance_override = 1.0
			explorers.ignore_start = true
			History.npc["next_tick"] = History.now() + 5.0
		elif a.begins_with("--found="):
			for id in a.substr(8).split(","):
				if Discovery.register(StringName(id)):
					for d in $Discoveries.discoverables():
						if d.def.id == StringName(id):
							d.mark_found()
				History.record_found(StringName(id))
		elif a.begins_with("--solve="):
			for id in a.substr(8).split(","):
				var sid := StringName(id)
				Discovery.register(sid)
				History.record_found(sid)
				if History.start_study(sid, {}, 0.0)["ok"]:
					History.advance(0.01)
		elif a.begins_with("--history-skip=") and History.simulates_npcs():
			var left := a.substr(15).to_float()
			while left > 0.0:
				History.advance(minf(left, 5.0))
				explorers.tick(History, _explorer_ctx())
				left -= 5.0
			print("[history] clock %.0f s, %d records" % [History.now(), History.records().size()])
		elif a.begins_with("--history-walk="):
			var which := a.substr(15)
			for id in HistoryData.route_ids():
				if which == "all" or String(id) in which.split(","):
					History.record_walked(id)
	history_world.refresh(true)

## Dev (--study-start=<id>): found (if not yet) and research started with the materials taken,
## like the research menu (no level or place check). Logs the materials before and after.
func _dev_study_start(sid: StringName) -> void:
	var s := HistoryData.subject(sid)
	if s.is_empty():
		return
	Discovery.register(sid)
	if History.stage_of(sid) < 1:
		History.record_found(sid)
	var inv := player.combat.inv
	for id in s["cost"]:
		if inv.count(id) < s["cost"][id]:
			print("[online] study-start %s: not enough %s" % [sid, id])
			return
	var r := History.start_study(sid)
	print("[online] study-start %s: %s" % [sid, "ok" if r["ok"] else str(r.get("reason", ""))])
	if r["ok"]:
		for id in s["cost"]:
			inv.remove(id, s["cost"][id])
		inv.changed.emit()
	print("[online] materials %s" % _dev_cost_counts(s["cost"]))

func _dev_cost_counts(cost: Dictionary) -> String:
	var out := []
	for id in cost:
		out.append("%s=%d" % [id, player.combat.inv.count(id)])
	return ",".join(out)

## False until the player has chosen a look (new game, or a save from before phase 3).
func has_look() -> bool:
	return Discovery.extra.has("look") or _look_chosen

var _look_chosen := false

## Dev (--cliff-test): the hero on the top of the steepest cliff with a flat top, monsters at its
## foot; after 15 s prints how far above the foot each kind got ([cliff] lines).
var _dev_flow_node: DevFlow

## The dev runner that plays by itself (--city-flow, --city-dungeon --flow, --chase-test).
func _dev_flow() -> DevFlow:
	if _dev_flow_node == null:
		_dev_flow_node = DevFlow.new()
		_dev_flow_node.name = "DevFlow"
		add_child(_dev_flow_node)
		_dev_flow_node.setup(self)
	return _dev_flow_node

func _dev_cliff_test() -> void:
	var h := gen.heights()
	var n := TerrainGen.RES
	var best := -1
	var best_d := 0.0
	for iz in range(8, n - 8):
		for ix in range(8, n - 8):
			var a := h[iz * n + ix]
			var d := h[iz * n + ix + 1] - a
			if d > best_d and a > TerrainGen.WATER_LEVEL + 1.0 and absf(h[iz * n + ix + 3] - h[iz * n + ix + 1]) < 4.0 and absf(h[iz * n + ix - 2] - a) < 3.0 and absf(h[iz * n + ix - 4] - a) < 3.0:
				best_d = d
				best = iz * n + ix
	var foot := Vector3((best % n) * TerrainGen.CELL - TerrainGen.HALF_SIZE, 0, (best / n) * TerrainGen.CELL - TerrainGen.HALF_SIZE)
	var top := foot + Vector3(5.0, 0, 0)
	top.y = gen.height_at(top.x, top.z) + 0.5
	foot.y = gen.height_at(foot.x - 2.0, foot.z)
	player.place_at(top)
	$CameraRig.global_position = top
	$CameraRig.yaw = PI * 0.5
	var ms := []
	for k in 8:
		var sp: StringName = [&"mossling", &"thornback", &"shellcrab", &"mossling"][k % 4]
		var p := foot + Vector3(-2.5 - (k % 2) * 1.5, 0, -6.0 + k * 1.7)
		p.y = gen.height_at(p.x, p.z) + 0.2
		var m := Monster.create(MonsterDB.spec(sp, 1), gen, p, player)
		monsters.add_child(m)
		ms.append([m, p.y, sp])
	print("[cliff] face %.1f m over 2 m at %s, top %.1f, foot %.1f" % [best_d, foot, top.y, foot.y])
	var worst := {}
	var t := 0.0
	while t < 15.0:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		for e in ms:
			if is_instance_valid(e[0]):
				worst[e[2]] = maxf(worst.get(e[2], -INF), (e[0] as Node3D).global_position.y - float(e[1]))
	print("[cliff] highest rise above the start after 15 s: ", worst)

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
	elif realms.in_realm():
		combat_hud.toast("ここには馬を呼べない")
	elif dungeons.in_dungeon():
		combat_hud.toast("ダンジョンの中には馬を呼べない")
	elif not player.riding():
		horse.call_to(player)
		combat_hud.toast("口笛を吹いた")

func _process(delta: float) -> void:
	if not in_title and Input.is_action_just_pressed("call_horse") and player.input_enabled and not UiState.any_open():
		_call_horse()
	_clock += delta
	if not in_title:
		_history_process(delta)
	_trace_process(delta)
	_autosave += delta
	if _autosave >= AUTOSAVE_SEC:
		_autosave = 0.0
		save_game()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED: # スマホは裏へ回ると閉じられることがある
		save_game()
		BootTrace.finish()
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		BootTrace.tick()

var _trace_t := 0.0
var _play_t := 0.0

## スマホ: 遊び始めて少ししたら「遊んでいる途中」に。あとは時々メモリを書き足す。
func _trace_process(delta: float) -> void:
	if not BootTrace.enabled():
		return
	if not in_title and BootTrace.stage in ["play", "look_chosen"] and not creator.visible:
		_play_t += delta
		if _play_t >= 8.0:
			BootTrace.mark("playing")
	_trace_t += delta
	if _trace_t >= 3.0:
		_trace_t = 0.0
		BootTrace.tick()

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
		elif a.begins_with("--realm="): # dev: --realm=sky: walk into a far realm after 4 s (the power is given)
			var rk := StringName(a.substr(8))
			if RealmData.NEEDS.get(rk, &"") != &"":
				player.combat.powers.grant(RealmData.NEEDS[rk])
			if rk == &"city": # the four powers and archaeology Lv5 at least
				for pw in [&"root_climb", &"wind_ride", &"water_breath", &"crystal_guard"]:
					player.combat.powers.grant(pw)
				if player.combat.studies.level(&"archaeo") < 5:
					player.combat.studies.set_level(&"archaeo", 5)
			get_tree().create_timer(4.0).timeout.connect(func(): realms.enter(realms.site(rk)))
		elif a == "--city-seals": # dev: before --realm=city, the steles P1..K1 read and the four seals held
			for sid in [&"P1", &"R1", &"W1", &"S1", &"K1"]:
				realms.progress.add_to(&"city", "steles", sid)
			for sl in CityLayout.SEALS:
				realms.progress.add_to(&"city", "seals", sl)
		elif a.begins_with("--city-read="): # dev: after --realm=city, read that stele (as with [E]) 1.5 s in
			var sid := StringName(a.substr(12))
			realms.entered.connect(func(_s): get_tree().create_timer(1.5).timeout.connect(func():
				if realms.city:
					realms.city.read_stele(sid)), CONNECT_ONE_SHOT)
		elif a == "--city-dungeon": # dev: after --realm=city, walk into 忘れ路の地下 (from its gate by the dry canal)
			realms.entered.connect(func(_s): get_tree().create_timer(1.0).timeout.connect(func():
				realms.warp(&"gate")
				dungeons.enter_city(player.global_position)), CONNECT_ONE_SHOT)
		elif a == "--deep-dungeon": # dev: after --realm=deep, swim into 沈み灯の塔 (from its gate at the sunken tower)
			realms.entered.connect(func(_s): get_tree().create_timer(1.0).timeout.connect(func():
				realms.warp(&"gate")
				dungeons.enter_deep(player.global_position)), CONNECT_ONE_SHOT)
		elif a.begins_with("--realm-warp="): # dev: --realm-warp=a5|b1|c1|boss after --realm
			var isl := StringName(a.substr(13))
			realms.entered.connect(func(_s): get_tree().create_timer(0.5).timeout.connect(func(): realms.warp(isl)), CONNECT_ONE_SHOT)
		elif a == "--realm-boss": # dev: after --realm, stand before the guardian
			realms.entered.connect(func(_s): get_tree().create_timer(0.5).timeout.connect(func(): realms.warp(&"boss")), CONNECT_ONE_SHOT)
		elif a == "--realm-done": # dev: every find, shrine and the mark at once (QA)
			realms.dev_done()
		elif a == "--sky-dungeon": # dev: after --realm=sky, walk into 風鳴りの空殿 (from its gate in 天原)
			realms.entered.connect(func(_s): get_tree().create_timer(1.0).timeout.connect(func():
				realms.warp(&"gate")
				dungeons.enter_sky(player.global_position)), CONNECT_ONE_SHOT)
		elif a.begins_with("--warp="): # dev: --warp=goal after --enter
			var kind := StringName(a.substr(7))
			get_tree().create_timer(9.0).timeout.connect(func(): dungeons.warp(kind))
		elif a == "--cliff-test": # dev: on top of a steep cliff, monsters below; prints how high they got
			get_tree().create_timer(3.0).timeout.connect(_dev_cliff_test)
		elif a == "--horse": # dev: have the elder's horse, standing beside the player
			story.story.horse_given = true
			spawn_horse(player.global_position + Vector3(2.5, 0, 0))
		elif a == "--ride": # dev: with --horse, start in the saddle after a moment
			get_tree().create_timer(3.0).timeout.connect(func(): if horse: horse.mount(player))
		elif a == "--boss": # dev: after --enter=big_*, go straight to the boss hall
			get_tree().create_timer(8.0).timeout.connect(func(): dungeons.dev_boss())
		elif a == "--flow": # dev: after --enter, clear a floor, descend and leave (prints [flow])
			if args.has("--city-dungeon"): # 忘れ路の地下: lamps, stairs, keeper, guardian, reward (prints [dflow])
				_dev_flow().city_dungeon_flow.call_deferred()
			elif args.has("--deep-dungeon"): # 沈み灯の塔: valves, stairs, keeper, guardian, reward (prints [dflow])
				_dev_flow().realm_dungeon_flow.call_deferred(&"deep")
			else:
				get_tree().create_timer(9.0).timeout.connect(func(): dungeons.dev_flow())
		elif a.begins_with("--city-flow"): # dev: with --realm=city, play the city through (prints [cflow]); =check reads a save back
			var check := a == "--city-flow=check"
			realms.entered.connect(func(_s): get_tree().create_timer(1.5).timeout.connect(func(): _dev_flow().city_flow(check)), CONNECT_ONE_SHOT)
		elif a.begins_with("--deep-flow"): # dev: with --realm=deep, play the deep through (prints [deepflow]); =check reads a save back
			var dcheck := a == "--deep-flow=check"
			realms.entered.connect(func(_s): get_tree().create_timer(1.5).timeout.connect(func(): _dev_flow().deep_flow(dcheck)), CONNECT_ONE_SHOT)
		elif a.begins_with("--chase-test"): # dev: monsters chase the hero up slopes, steps and bridges (prints [chase]); =land|sky|city
			var where := a.get_slice("=", 1) if a.contains("=") else "land"
			if where == "land":
				get_tree().create_timer(3.0).timeout.connect(func(): _dev_flow().chase_test(where))
			else:
				realms.entered.connect(func(_s): get_tree().create_timer(1.5).timeout.connect(func(): _dev_flow().chase_test(where)), CONNECT_ONE_SHOT)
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
			get_tree().create_timer(6.0).timeout.connect(func():
				if which == "skills":
					skill_menu.open()
				elif which == "chronicle":
					$Journal.open_chronicle()
				elif which == "journal":
					$Journal.toggle()
				elif which == "realm-map": # 4-5: the sketch map inside a realm (once inside)
					if realms.in_realm():
						realm_map.open()
					else:
						realms.entered.connect(func(_s): get_tree().create_timer(1.0).timeout.connect(realm_map.open), CONNECT_ONE_SHOT)
				elif which == "realms": # 4-5: the 世界図鑑's 三つの地 tab
					$Journal.open_realms()
				elif which == "craft": # 4-5: the smithy's 素材で作る
					shop_menu.open_shop(&"weapons", "鍛冶屋", "素材を持ってきたなら、打ってやろう。")
					shop_menu.show_craft()
				elif which == "creatures": # 4-4: the 生き物 tab with the 生態の地図
					$Journal.open_creatures()
				elif which == "research":
					research_menu.open_at(&"office")
				elif which == "journey":
					story.journey.open()
				elif which == "pen":
					pen_menu.open_pen(0)
				elif which == "lab":
					lab_menu.open()
				elif which == "transfer":
					transfer_menu.open()
				elif which == "storage":
					storage_menu.open()
				elif which.begins_with("studies"): # --open=studies:tech
					study_menu.open_on(StringName(which.get_slice(":", 1)) if which.contains(":") else &"explore"))
		elif a.begins_with("--study="): # dev: --study=explore:5,tech:3 (silently, at the start of that level)
			for part in a.substr(8).split(","):
				var kv := part.split(":")
				player.combat.studies.set_level(StringName(kv[0]), kv[1].to_int() if kv.size() > 1 else 1)
			_rebuild_safe_zones()
		elif a.begins_with("--tools="): # dev: --tools=scope,lamp (the first one is chosen)
			var st := player.combat.studies
			var list := a.substr(8).split(",")
			for id in list:
				if StudyData.TOOLS.has(StringName(id)) and not st.has_tool(StringName(id)):
					st.tools.append(StringName(id))
			st.tool_sel = StringName(list[0]) if st.has_tool(StringName(list[0])) else st.tool_sel
		elif a.begins_with("--frags="): # dev: --frags=frag_01,frag_03 (found, silently)
			for id in a.substr(8).split(","):
				if not StudyData.fragment(StringName(id)).is_empty() and not StringName(id) in player.combat.studies.frags:
					player.combat.studies.frags.append(StringName(id))
		elif a.begins_with("--give="): # dev: --give=wood:40,stone:20
			for part in a.substr(7).split(","):
				var kv := part.split(":")
				player.combat.inv.add(StringName(kv[0]), kv[1].to_int() if kv.size() > 1 else 1)
		elif a.begins_with("--study-start="): # dev: start research as the research menu does (materials taken; after --give)
			for id in a.substr(14).split(","):
				_dev_study_start(StringName(id))
		elif a.begins_with("--build-demo="): # dev: a small house of every piece at x,z
			var v := a.substr(13).split_floats(",")
			_build_demo(Vector3(v[0], 0, v[1]))
		elif a.begins_with("--base-demo="): # dev: a base with every device around x,z (4-3)
			var parts := a.substr(12).split(",")
			var at := Vector3(parts[0].to_float(), 0, parts[1].to_float())
			_base_demo(at)
			if parts.size() > 2 and parts[2] == "full":
				_base_demo_full(at)
		elif a.begins_with("--base-skip="): # dev: run the base clock (pens, desk) on by <sec>
			devices.state.advance(a.substr(12).to_float())
			print("[base] clock %.0f s" % devices.state.clock)
		elif a.begins_with("--pen="): # dev: --pen=mossling,thornback (tier 1, bond 10, into the pens)
			for sp in a.substr(6).split(","):
				if devices.state.add_creature(StringName(sp), 1).is_empty():
					print("[base] no room for ", sp)
		elif a.begins_with("--weaken-near"): # dev: after <sec> (default 8), stand by the nearest monster at 35% HP
			var wait := a.get_slice("=", 1).to_float() if a.contains("=") else 8.0
			get_tree().create_timer(wait).timeout.connect(func():
				var best: Monster = null
				for m in get_tree().get_nodes_in_group("monster"):
					if m is Monster and m.alive() and (best == null or m.global_position.distance_to(player.global_position) < best.global_position.distance_to(player.global_position)):
						best = m
				if best:
					best.hp = maxi(1, int(best.spec.hp * 0.35))
					best.brain.notice_scale = 0.0
					var p := best.global_position + Vector3(1.8, 0, 0)
					player.place_at(Vector3(p.x, gen.height_at(p.x, p.z) + 0.3, p.z))
					$CameraRig.global_position = player.global_position
					print("[base] weakened %s at %s" % [best.spec.id, best.global_position]))
		elif a == "--eco-off": # dev: monsters as before 4-4 (to compare)
			eco.off = true
		elif a.begins_with("--eco-skip="): # dev: run the eco clock on by <days>
			eco.state.advance(a.substr(11).to_float() * EcoData.DAY / eco.state.time_scale)
			print("[eco] clock %.0f s, season %d" % [eco.state.clock, eco.state.season()])
		elif a.begins_with("--eco-set="): # dev: --eco-set=12:mossling:p=1.4,v=0.9,m=0.3 (region visited)
			var parts := a.substr(10).split(":")
			var r := parts[0].to_int()
			var si := EcoData.sp_index(StringName(parts[1]))
			if parts.size() > 2 and si >= 0:
				eco.state.visit(r)
				for kv in parts[2].split(","):
					var x := kv.get_slice("=", 1).to_float()
					match kv.get_slice("=", 0):
						"p": eco.state.set_p(r, si, x)
						"v": eco.state.set_v(r, si, x)
						"m": eco.state.set_m(r, si, x)
						"h": eco.state.set_h(r, si, x)
						"q": eco.state.set_q(r, si, x)
		elif a.begins_with("--season="): # dev: --season=0..3 (the eco clock moves to that season)
			var span := EcoData.SEASON_DAYS * EcoData.DAY
			var want := clampi(a.substr(9).to_int(), 0, 3)
			eco.state.clock = (floorf(eco.state.clock / (span * 4.0)) * 4.0 + want) * span + 1.0
			eco.state.season_seen = eco.state.season_count()
		elif a.begins_with("--nushi="): # dev: --nushi=12:mossling (that region's 主 is ready to appear)
			var r := a.substr(8).get_slice(":", 0).to_int()
			var si := EcoData.sp_index(StringName(a.substr(8).get_slice(":", 1)))
			if si >= 0:
				eco.state.visit(r)
				eco.state.set_v(r, si, 1.0)
				eco.state.set_p(r, si, 1.2)
				eco.state.set_q(r, si, 5.0)
				eco.state.nushi["%d:%d" % [r, si]] = {"ready": EcoData.NUSHI_DAYS, "cool": 0.0}
				var camp := monsters.nushi_camp(r, si)
				print("[eco] 主 ready at region %d (%s), camp %s" % [r, EcoData.SPECIES[si], monsters._camps[camp]["pos"] if camp >= 0 else "none (first ring or no camp)"])
		elif a.begins_with("--eco-lineup"): # dev: --eco-lineup[=species] every form in a row ahead (looks check)
			var sp := StringName(a.get_slice("=", 1)) if a.contains("=") else &"mossling"
			_eco_lineup.call_deferred(sp)
		elif a.begins_with("--fell-near"): # dev: after <sec> (default 10), a 主 (else the nearest monster) falls to the player (rewards, eco)
			var wait2 := a.get_slice("=", 1).to_float() if a.contains("=") else 10.0
			get_tree().create_timer(wait2).timeout.connect(func():
				var best: Monster = null
				for m in get_tree().get_nodes_in_group("monster"): # a 主 first, else the nearest
					if m is Monster and m.alive() and (best == null or (m.spec.nushi and not best.spec.nushi) or (m.spec.nushi == best.spec.nushi and m.global_position.distance_to(player.global_position) < best.global_position.distance_to(player.global_position))):
						best = m
				if best:
					print("[eco] felled %s%s (region %d)" % [best.spec.prefix, best.spec.name, best.spec.region])
					best.take_hit(best.hp + 999, player.global_position))
		elif a == "--tower-reveal": # dev: climb the first tower after a moment
			get_tree().create_timer(3.0).timeout.connect(func():
				var tws := build.of_type(&"obs_tower")
				if tws.is_empty():
					print("[base] --tower-reveal: no tower (use --base-demo)")
				else:
					devices.climb(tws[0]))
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

## Dev (--eco-lineup): the usual, small, big, used-to-people and 主 forms of a species standing
## in a row 9 m ahead of the player, calm (they do not notice the player), plus two 宵蛾.
func _eco_lineup(sp: StringName) -> void:
	await get_tree().create_timer(1.0).timeout
	var fwd := -Vector3(sin($CameraRig.yaw), 0, cos($CameraRig.yaw))
	var side := fwd.cross(Vector3.UP).normalized()
	var looks := [[0.0, 0.0, false], [-1.0, 0.0, false], [1.0, 0.0, false], [0.0, 1.0, false], [1.0, 0.0, true]]
	for i in looks.size() + 1:
		var p: Vector3 = player.global_position + fwd * 9.0 + side * (i - 2.5) * 3.2
		p.y = gen.height_at(p.x, p.z) + 0.2
		var spec: MonsterSpec
		if i < looks.size():
			spec = EcoRules.apply(MonsterDB.spec(sp, 3), looks[i][0], looks[i][1], 1, looks[i][2])
			spec.region = EcoData.region(p.x, p.z)
		else:
			spec = MonsterDB.spec(EcoData.MOTH, 3)
		spec.notice = 0.0
		var m := Monster.create(spec, gen, p, player)
		add_child(m) # not under the spawner: still shown with --no-monsters
		m.add_to_group("eco_lineup")
		m.rotation.y = atan2(fwd.x, fwd.z)
		m._bar_show = 9999.0
	print("[eco] lineup of %s" % sp)
	await get_tree().create_timer(2.0).timeout
	for m in get_tree().get_nodes_in_group("eco_lineup"):
		if m is Monster:
			print("[eco]  %s%s scale %.2f at %s" % [m.spec.prefix, m.spec.name, m._vis["root"].scale.x, m.global_position.snappedf(0.1)])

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

## Dev: a base around `at` with a campfire, two chests, a pen hut, a tower, the desk, the transfer
## stone and a marker stone 70 m away, placed like the player would (rules not checked).
func _base_demo(at: Vector3) -> void:
	var plan := [[&"campfire", Vector3(0, 0, 0)], [&"chest", Vector3(-3, 0, 2)], [&"chest", Vector3(-4.5, 0, 2)],
		[&"pen_hut", Vector3(9, 0, -2)], [&"study_desk", Vector3(-4, 0, -4)], [&"transfer_stone", Vector3(3.5, 0, -6)],
		[&"obs_tower", Vector3(-12, 0, 8)], [&"marker_stone", Vector3(70, 0, 10)], [&"bed", Vector3(-7, 0, -2)],
		[&"torch", Vector3(2.5, 0, 2.5)]]
	for e in plan:
		var p: Vector3 = at + e[1]
		p.y = gen.height_at(p.x, p.z)
		var s := BuildGrid.snap(e[0], p, Vector3.UP, build.pieces, gen.height_at, 0)
		build.load_pieces([{"type": e[0], "pos": s["pos"], "rot": 0}])

## Dev (--base-demo=x,z,full): two more pen huts with nine creatures, then halls until the base
## has MAX_PIECES pieces (to measure the frame rate of a full base).
func _base_demo_full(at: Vector3) -> void:
	for off in [Vector3(20, 0, -2), Vector3(9, 0, 9)]:
		var p: Vector3 = at + off
		p.y = gen.height_at(p.x, p.z)
		build.load_pieces([{"type": &"pen_hut", "pos": p, "rot": 0}])
	for sp in [&"mossling", &"thornback", &"sporelamp", &"mossling", &"wisp", &"shellcrab", &"duskwing", &"mossling", &"thornback"]:
		devices.state.add_creature(sp, 2)
	var i := 0
	while build.pieces.size() + 16 <= BuildSystem.MAX_PIECES and i < 60:
		var c := at + Vector3(-30 - (i % 6) * 7.0, 0, -24 + (i / 6) * 7.0)
		c = Vector3(floorf(c.x / 3.0) * 3.0 + 1.5, 0, floorf(c.z / 3.0) * 3.0 + 1.5)
		c.y = BuildGrid._ground_y(c, gen.height_at)
		build.load_pieces(BuildGrid.set_parts(&"set_hall", c, 0))
		i += 1
	print("[base] demo: %d pieces, %d creatures" % [build.pieces.size(), devices.state.all_creatures().size()])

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
