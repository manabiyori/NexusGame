extends Node3D
## World root: builds the Primeval Forest from the fixed seed, restores the save, autosaves.
## Dev args: --skip-title, --no-monsters, --place=x,z,tx,tz, --trace=<path>, --cam= / --camrel= debug camera, --teleport-to=<id>, --reset-save, --time=<0..1>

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
var shop_menu: ShopMenu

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
	var t2 := Time.get_ticks_msec()
	$Vegetation.build(gen, $Landmarks.positions.values() + [Village.CENTER])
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
	_restore(args)
	$Discoveries.found.connect(func(_d, _at): save_game())
	$PauseMenu.save_requested.connect(save_game)
	$PauseMenu.quality_changed.connect(_on_quality_changed)
	$PauseMenu.title_requested.connect(func(): $Title.open(self))
	_dev_args(args)
	$CameraRig.global_position = player.global_position
	if TitleScreen.should_show(args) and not TitleScreen.skip_next:
		$Title.open(self, true)
	TitleScreen.skip_next = false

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
	shop_menu = ShopMenu.new()
	shop_menu.name = "ShopMenu"
	shop_menu.combat = player.combat
	add_child(shop_menu)
	village.shop_requested.connect(shop_menu.open_shop)
	shop_menu.rested.connect(_on_rested)
	shop_menu.closed.connect(save_game)

## Where the player wakes up after falling in battle or using a return feather.
func respawn_point() -> Vector3:
	var p := TerrainGen.SPAWN_POS + Vector3(0, 0, 4)
	return Vector3(p.x, gen.height_at(p.x, p.z) + 0.3, p.z)

func _on_player_died() -> void:
	var c := player.combat
	var lost := c.inv.coins / 10
	combat_hud.show_fade("力尽きた…", "晶貨を %d 落とした。　里で目を覚ます…" % lost if lost > 0 else "里で目を覚ます…", func():
		c.inv.coins -= lost
		c.revive()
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
		player.place_at(respawn_point())
		$CameraRig.global_position = player.global_position, 0.2)

func _restore(args: PackedStringArray) -> void:
	var out := SaveBridge.restore(Discovery.extra.get("state", {}), $Exploration.grid, env.day)
	var pos: Vector3 = out["player_pos"]
	pos.y = maxf(pos.y, gen.height_at(pos.x, pos.z) + 0.3)
	player.place_at(pos)
	var hero = Discovery.extra.get("hero", {})
	if hero is Dictionary:
		if hero.get("stats") is Dictionary:
			player.combat.stats.from_dict(hero["stats"])
		if hero.get("inv") is Dictionary:
			player.combat.inv.from_dict(hero["inv"])
	for a in args:
		if a.begins_with("--time="):
			env.day.time_of_day = a.substr(7).to_float()

func save_game() -> void:
	if in_title:
		return
	Discovery.extra["state"] = SaveBridge.capture(player.global_position, $Exploration.grid, env.day)
	Discovery.extra["hero"] = {"stats": player.combat.stats.to_dict(), "inv": player.combat.inv.to_dict()}
	Discovery.save_state()

func _process(delta: float) -> void:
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
