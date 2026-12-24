extends Node
## Dev helper. Command-line user args (after `--`):
##   --shot=<path.png>   save a screenshot after --delay seconds, then quit
##   --delay=<sec>       default 3
##   --fps-log=<path>    write average FPS over the run to this file on quit
##   --perf-log=<path>   also write render/CPU/GPU monitors (averaged after the first second)
## Does nothing when no such args are given.

var _shot := ""
var _delay := 3.0
var _fps_log := ""
var _perf_log := ""
var _elapsed := 0.0
var _frames := 0
var _sum := {}

var _boot_usec := 0

func _ready() -> void:
	_boot_usec = Time.get_ticks_usec()
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			_shot = a.substr(7)
		elif a.begins_with("--delay="):
			_delay = a.substr(8).to_float()
		elif a.begins_with("--fps-log="):
			_fps_log = a.substr(10)
		elif a.begins_with("--perf-log="):
			_perf_log = a.substr(11)
		elif a.begins_with("--perf-hide="): # dev: hide world children by name (cost probing)
			_hide.call_deferred(a.substr(12).split(","))
		elif a.begins_with("--perf-off="): # dev: stop world children from running (cost probing)
			_off.call_deferred(a.substr(11).split(","))
	if _perf_log != "":
		RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	set_process(_shot != "" or _fps_log != "" or _perf_log != "")

func _off(names: PackedStringArray) -> void:
	await get_tree().create_timer(0.5).timeout
	var w := get_tree().get_first_node_in_group("world")
	if "list" in names:
		print("[perf-off] ", w.get_children().map(func(c): return c.name))
	for c in w.get_children():
		for n in names:
			if c.name.begins_with(n):
				c.process_mode = Node.PROCESS_MODE_DISABLED

func _hide(names: PackedStringArray) -> void:
	await get_tree().create_timer(0.5).timeout
	var w := get_tree().get_first_node_in_group("world")
	for n in names:
		if n == "shadow":
			for l in ["Sun", "Moon"]:
				w.get_node(l).shadow_enabled = false
		elif n.begins_with("vegshadow:"):
			var veg = w.get_node("Vegetation")
			for i in veg._instances.size():
				if str(veg._kinds[i]) == n.substr(10):
					veg._instances[i].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif n.begins_with("veg:"):
			var veg = w.get_node("Vegetation")
			for i in veg._instances.size():
				if str(veg._kinds[i]) == n.substr(4):
					veg._instances[i].visible = false
		elif w.has_node(n):
			w.get_node(n).visible = false
		else:
			for c in w.get_children():
				if c.name.begins_with(n) and c is Node3D:
					c.visible = false

## Textures used by the materials in the scene: [[bytes, "WxH format path"], ...]
func _scene_textures() -> Array:
	var seen := {}
	var mats := []
	var stack: Array[Node] = [get_tree().root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if n is GeometryInstance3D:
			mats.append(n.material_override)
			mats.append(n.material_overlay)
		if n is MeshInstance3D and n.mesh:
			for i in n.mesh.get_surface_count():
				mats.append(n.get_surface_override_material(i))
				mats.append(n.mesh.surface_get_material(i))
		if n is MultiMeshInstance3D and n.multimesh and n.multimesh.mesh:
			for i in n.multimesh.mesh.get_surface_count():
				mats.append(n.multimesh.mesh.surface_get_material(i))
	var texs := []
	for m in mats:
		if m == null or seen.has(m):
			continue
		seen[m] = true
		for p in m.get_property_list():
			var v = m.get(p.name)
			if v is Texture2D:
				texs.append(v)
		if m is ShaderMaterial and m.shader:
			for u in m.shader.get_shader_uniform_list():
				var v = m.get_shader_parameter(u.name)
				if v is Texture2D:
					texs.append(v)
	var out := []
	for t in texs:
		if seen.has(t):
			continue
		seen[t] = true
		var img: Image = t.get_image()
		if img == null:
			continue
		out.append([img.get_data_size(), "%dx%d %s mip=%s %s" % [img.get_width(), img.get_height(), img.get_format(), img.has_mipmaps(), t.resource_path]])
	return out

func _sample() -> Dictionary:
	var vp := get_viewport().get_viewport_rid()
	return {
		"draw_calls": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		"objects": Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
		"primitives": Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		"shadow_draws": RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
		"shadow_prims": RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME),
		"vis_draws": RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
		"process_ms": Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		"physics_ms": Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
		"render_cpu_ms": RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu(),
		"render_gpu_ms": RenderingServer.viewport_get_measured_render_time_gpu(vp),
		"nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		"physics_active": Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS),
		"physics_pairs": Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS),
		"video_mem_mb": Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
	}

## 1 フレームの最長の止まり（世界づくりの区切りを確かめる）
var _last_usec := 0
var _longest_usec := 0
var _longest_stage := ""
var _ready_ms := -1

func _track_stall() -> void:
	var now := Time.get_ticks_usec()
	if _last_usec > 0 and now - _last_usec > 150000:
		print("[stall] %.0f ms (%s)" % [(now - _last_usec) / 1000.0, BootTrace.stage])
	if _last_usec > 0 and now - _last_usec > _longest_usec:
		_longest_usec = now - _last_usec
		_longest_stage = BootTrace.stage
	_last_usec = now

static func world_loading(tree: SceneTree) -> bool:
	var w := tree.current_scene
	return w == null or w.get("loading") == true # null: 場面を切り替えている途中

func _process(delta: float) -> void:
	if _last_usec == 0 and _ready_ms < 0:
		_last_usec = _boot_usec
	_track_stall()
	if world_loading(get_tree()) and not OS.get_cmdline_user_args().has("--shot-loading"):
		return # 世界ができるまでは数えない（--delay は世界ができてから。--shot-loading なら起動から）
	if _ready_ms < 0:
		_ready_ms = Time.get_ticks_msec()
		print("[stall] world ready at %.1fs, longest frame so far %.0f ms (%s)" % [_ready_ms / 1000.0, _longest_usec / 1000.0, _longest_stage])
	_elapsed += delta
	if _elapsed > 1.0:
		_frames += 1
		if _perf_log != "":
			var s := _sample()
			for k in s:
				_sum[k] = _sum.get(k, 0.0) + float(s[k])
	if _elapsed >= _delay:
		if _shot != "":
			var img := get_viewport().get_texture().get_image()
			img.save_png(_shot)
		if _fps_log != "":
			var f := FileAccess.open(_fps_log, FileAccess.WRITE)
			f.store_string("%.1f\n" % (_frames / maxf(_elapsed - 1.0, 0.001)))
		if _perf_log != "":
			var f := FileAccess.open(_perf_log, FileAccess.WRITE)
			f.store_line("fps %.1f" % (_frames / maxf(_elapsed - 1.0, 0.001)))
			f.store_line("adapter %s" % RenderingServer.get_video_adapter_name())
			for k in _sum:
				f.store_line("%s %.2f" % [k, _sum[k] / maxf(_frames, 1)])
			# the biggest textures in video memory (what to shrink first)
			var counts := {}
			var stack: Array[Node] = [get_tree().root]
			while not stack.is_empty():
				var n: Node = stack.pop_back()
				stack.append_array(n.get_children())
				var key: String = n.get_script().resource_path.get_file() if n.get_script() else n.get_class()
				var c: Array = counts.get(key, [0, 0])
				c[0] += 1
				if n.is_processing() or n.is_physics_processing():
					c[1] += 1
				counts[key] = c
			var keys := counts.keys()
			keys.sort_custom(func(a, b): return counts[a][0] > counts[b][0])
			for k in keys.slice(0, 20):
				f.store_line("  nodes %s %d (processing %d)" % [k, counts[k][0], counts[k][1]])
			var tex := _scene_textures()
			tex.sort_custom(func(a, b): return a[0] > b[0])
			var all := 0
			for t in tex:
				all += t[0]
			f.store_line("scene textures %d  %.1fMB" % [tex.size(), all / 1048576.0])
			for t in tex.slice(0, 25):
				f.store_line("  %.1fMB %s" % [t[0] / 1048576.0, t[1]])
		print("[stall] longest frame %.0f ms (%s)" % [_longest_usec / 1000.0, _longest_stage])
		# behave like the user closing the window (lets the world save)
		get_tree().root.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST)
		get_tree().quit()
