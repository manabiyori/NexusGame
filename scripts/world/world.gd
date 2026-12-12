extends Node3D
## World root: builds terrain from the fixed seed.
## Dev arg: --cam=x,y,z,tx,ty,tz places a debug camera (for screenshots).

var gen: TerrainGen

func _ready() -> void:
	gen = TerrainGen.new(GameConfig.NEXUS_SEED)
	var args := OS.get_cmdline_user_args()
	if args.has("--reset-save"):
		Discovery.reset()
	Discovery.load_state()
	var t0 := Time.get_ticks_msec()
	$Terrain.build(gen)
	var t1 := Time.get_ticks_msec()
	$Landmarks.build(gen)
	var t2 := Time.get_ticks_msec()
	$Vegetation.build(gen, $Landmarks.positions.values())
	print("[world] landmarks ", $Landmarks.positions)
	print("[world] terrain %d ms, landmarks %d ms, vegetation %d ms" % [t1 - t0, t2 - t1, Time.get_ticks_msec() - t2])
	var p: Player = $Player
	p.gen = gen
	var s := TerrainGen.SPAWN_POS
	p.place_at(Vector3(s.x, gen.height_at(s.x, s.z) + 0.5, s.z))
	$Discoveries.build(gen, $Landmarks.positions, $Vegetation.points, p)
	$Exploration.build(gen, p)
	$Minimap.setup($Exploration, p)
	$WorldMap.setup($Exploration, p, $Discoveries)
	$HUD.setup(p, $CameraRig, $Discoveries)
	$Journal.player = p
	for a in args:
		if a.begins_with("--teleport-to="): # dev: stand 2m from a discovery
			var at: Vector3 = $Discoveries.position_of(StringName(a.substr(14)))
			if at != Vector3.INF:
				p.place_at(Vector3(at.x + 2.0, gen.height_at(at.x + 2.0, at.z) + 0.3, at.z))
	$CameraRig.global_position = p.global_position
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cam=") or a.begins_with("--camrel="):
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
