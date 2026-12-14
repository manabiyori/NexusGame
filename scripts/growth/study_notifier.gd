class_name StudyNotifier
extends Node
## Level-up banners for the studies, one after another. Waits while another banner, a boss
## fight, a conversation or a fade is on screen. Saves once after each banner.

var hud: CombatHud
var studies: Studies
var busy_extra: Callable ## -> bool: other reasons to wait (a conversation, the title screen)
var save: Callable
var _queue: Array = [] ## [title, sub, color, seconds]
var _sfx: AudioStreamPlayer

func setup(p_hud: CombatHud, p_studies: Studies) -> void:
	hud = p_hud
	studies = p_studies
	studies.leveled_up.connect(_on_level)
	_sfx = AudioStreamPlayer.new()
	_sfx.stream = load("res://assets/sfx/discover.wav")
	_sfx.volume_db = -4.0
	add_child(_sfx)

func _on_level(id: StringName, from: int, to: int) -> void:
	var b := studies.banner_for(id, from, to)
	push(b["title"], b["sub"], StudyData.color_of(id))

func push(title: String, sub: String, color: Color, secs: float = 3.5) -> void:
	_queue.append([title, sub, color, secs])

func pending() -> int:
	return _queue.size()

func _busy() -> bool:
	return hud.banner_busy() or hud.boss_shown() or hud.fading() or (busy_extra.is_valid() and busy_extra.call())

func _process(_delta: float) -> void:
	if _queue.is_empty() or hud == null or _busy():
		return
	var b: Array = _queue.pop_front()
	hud.banner(b[0], b[1], b[2], b[3])
	_sfx.play()
	if save.is_valid():
		save.call()
