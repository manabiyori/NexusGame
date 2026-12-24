class_name DiscoveryWorld
extends Node3D
## Places all discoveries in the world and runs the "調べる" interaction.

signal found(def: DiscoveryDef, at: Vector3)

var player: Player
var prompt: Node
var popup: Node
var _target: Discoverable
var _sfx: AudioStreamPlayer

## p_placed: 前もって DiscoveryPlacer.place した結果（空ならここで計算する）
func build(gen: TerrainGen, landmarks: Dictionary, veg_points: Dictionary, p_player: Player, walk: Walkability = null, p_placed: Dictionary = {}, pacer: Pacer = null) -> void:
	player = p_player
	var placed := p_placed if not p_placed.is_empty() else DiscoveryPlacer.place(Discovery.all_defs(), gen, landmarks, veg_points, walk)
	for def in Discovery.all_defs():
		var d := Discoverable.new()
		d.setup(def, placed[def.id])
		add_child(d)
		if Discovery.is_discovered(def.id):
			d.mark_found()
		if pacer and pacer.due():
			await pacer.wait()
	prompt = load("res://scenes/ui/interact_prompt.tscn").instantiate()
	popup = load("res://scenes/ui/discovery_popup.tscn").instantiate()
	add_child(prompt)
	add_child(popup)
	_sfx = AudioStreamPlayer.new()
	_sfx.stream = load("res://assets/sfx/discover.wav")
	_sfx.volume_db = -4.0
	add_child(_sfx)

func discoverables() -> Array:
	return get_children().filter(func(c): return c is Discoverable)

func position_of(id: StringName) -> Vector3:
	for d in discoverables():
		if d.def.id == id:
			return d.world_pos
	return Vector3.INF

func _physics_process(_delta: float) -> void:
	if player == null:
		return
	var reach := player.combat.studies.reach_radius() if player.combat else Discoverable.RADIUS
	_target = InteractionPicker.pick(player.global_position, discoverables(), Discovery, reach) as Discoverable
	if _target and player.input_enabled:
		prompt.show_prompt(_target.radius > Discoverable.RADIUS)
	else:
		prompt.visible = false
	if _target and player.input_enabled and Input.is_action_just_pressed("interact"):
		_examine(_target)

func _examine(d: Discoverable) -> void:
	if not Discovery.register(d.def.id):
		return
	d.mark_found()
	player.play_oneshot("Interact")
	_sfx.play()
	_burst(d.world_pos + Vector3.UP)
	popup.show_discovery(d.def, Discovery.count(), Discovery.total())
	found.emit(d.def, d.world_pos)

func _burst(at: Vector3) -> void:
	var p := GPUParticles3D.new()
	p.one_shot = true
	p.amount = 60
	p.lifetime = 1.6
	p.explosiveness = 0.9
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 180.0
	pm.initial_velocity_min = 1.5
	pm.initial_velocity_max = 4.0
	pm.gravity = Vector3(0, 0.6, 0)
	pm.scale_min = 0.06
	pm.scale_max = 0.16
	pm.damping_min = 1.0
	pm.damping_max = 2.0
	p.process_material = pm
	var m := QuadMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true
	mat.albedo_texture = Fx.soft_dot()
	mat.albedo_color = Color(1, 0.95, 0.65)
	mat.emission_enabled = true
	mat.emission = Color(1, 0.9, 0.5)
	mat.emission_energy_multiplier = 4.0
	m.material = mat
	p.draw_pass_1 = m
	add_child(p)
	p.global_position = at
	p.emitting = true
	get_tree().create_timer(2.5).timeout.connect(p.queue_free)
