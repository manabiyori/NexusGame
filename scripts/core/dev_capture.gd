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

func _ready() -> void:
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
	if _perf_log != "":
		RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	set_process(_shot != "" or _fps_log != "" or _perf_log != "")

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

func _process(delta: float) -> void:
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
		# behave like the user closing the window (lets the world save)
		get_tree().root.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST)
		get_tree().quit()
