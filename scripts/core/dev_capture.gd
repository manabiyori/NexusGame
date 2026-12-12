extends Node
## Dev helper. Command-line user args (after `--`):
##   --shot=<path.png>   save a screenshot after --delay seconds, then quit
##   --delay=<sec>       default 3
##   --fps-log=<path>    write average FPS over the run to this file on quit
## Does nothing when no such args are given.

var _shot := ""
var _delay := 3.0
var _fps_log := ""
var _elapsed := 0.0
var _frames := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			_shot = a.substr(7)
		elif a.begins_with("--delay="):
			_delay = a.substr(8).to_float()
		elif a.begins_with("--fps-log="):
			_fps_log = a.substr(10)
	set_process(_shot != "" or _fps_log != "")

func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed > 1.0:
		_frames += 1
	if _elapsed >= _delay:
		if _shot != "":
			var img := get_viewport().get_texture().get_image()
			img.save_png(_shot)
		if _fps_log != "":
			var f := FileAccess.open(_fps_log, FileAccess.WRITE)
			f.store_string("%.1f\n" % (_frames / maxf(_elapsed - 1.0, 0.001)))
		# behave like the user closing the window (lets the world save)
		get_tree().root.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST)
		get_tree().quit()
