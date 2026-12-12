extends Node3D
## World root: builds terrain from the fixed seed.
## Dev arg: --cam=x,y,z,tx,ty,tz places a debug camera (for screenshots).

var gen: TerrainGen

func _ready() -> void:
	gen = TerrainGen.new(GameConfig.NEXUS_SEED)
	$Terrain.build(gen)
	var p: Player = $Player
	p.gen = gen
	var s := TerrainGen.SPAWN_POS
	p.place_at(Vector3(s.x, gen.height_at(s.x, s.z) + 0.5, s.z))
	$CameraRig.global_position = p.global_position
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cam="):
			var v := a.substr(6).split_floats(",")
			var cam := Camera3D.new()
			cam.far = 2000.0
			add_child(cam)
			cam.global_position = Vector3(v[0], v[1], v[2])
			cam.look_at(Vector3(v[3], v[4], v[5]))
			cam.make_current()
