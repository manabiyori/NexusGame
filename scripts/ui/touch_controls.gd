class_name TouchControls
extends CanvasLayer
## スマホの指の操作。左半分をなぞると移動（その場に出るスティック）、右半分をなぞるとカメラ、
## 右下の丸いボタンで攻撃・ジャンプ・調べる・力・回避、右上でメニュー。
## 押すと今の入力アクション（attack・jump など）をそのまま押すので、ゲームの側は PC と同じ。
## スマホ（Mobile.active()）のときだけ作る。メニューや会話の画面が開いている間は隠す。

signal look(rel: Vector2)

const STICK_R := 80.0 ## スティックの半径（画面の点）
const DEAD := 0.12 ## これより小さなふれは無視
const SPRINT_AT := 1.3 ## 半径のこの倍まで指を離すと走る
const STICK_ZONE := 0.42 ## 左からこの割合までがスティックの場所
const MOVE := ["move_left", "move_right", "move_forward", "move_back"]
## [アクション, 表示, 右下からの位置, 半径]。力（晶護の盾）・技・道具は、持っているときだけ出す（has_button）。
const BUTTONS := [
	["attack", "攻撃", Vector2(-130, -125), 70.0],
	["jump", "ジャンプ", Vector2(-290, -88), 52.0],
	["dodge", "回避", Vector2(-108, -290), 48.0],
	["interact", "調べる", Vector2(-262, -238), 50.0],
	["guard", "力", Vector2(-410, -112), 44.0],
	["skill_1", "技1", Vector2(-400, -250), 40.0],
	["skill_2", "技2", Vector2(-235, -385), 40.0],
	["skill_3", "技3", Vector2(-380, -385), 40.0],
]
## [アクション, 表示, 右上からの位置, 半径]
const TOP_BUTTONS := [
	["pause", "メニュー", Vector2(-62, 96), 38.0],
	["toggle_map", "地図", Vector2(-160, 96), 36.0],
	["tool_use", "道具", Vector2(-258, 96), 36.0],
]

## 画面の大きさ（論理の点）。ノードが木に入ると自動で入る（テストでは手で入れる）。
var screen := Vector2(1440, 648)
var camera: FollowCamera
## 隠すかどうかを決める追加の条件（world が入れる: タイトル中・会話中など）
var busy := Callable()
## func(action) -> bool: そのボタンを出すか（world が入れる。空ならすべて出す）
var has_button := Callable()

## メニューや地図が開いている間は「閉じる」ボタンだけを出す。そのとき押すアクション（"" = 遊んでいる）
var close_with := ""

var _touches := {} ## index -> {"role": "stick"|"look"|"btn", "action", "origin", "pos"}
var _stick := Vector2.ZERO
var _pad: Control
var _font: Font
var _taps := {}
var _pending: Array[String] = [] ## action -> 残りフレーム（メニューの近道で押したもの）

static func wanted() -> bool:
	return Mobile.active()

func _ready() -> void:
	layer = 20
	process_priority = -100 # tap() の押下を、ほかの画面が読む前に
	process_mode = Node.PROCESS_MODE_ALWAYS
	_pad = Control.new()
	_pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pad.draw.connect(_draw_pad)
	add_child(_pad)
	_font = ThemeDB.fallback_font
	if ProjectSettings.get_setting("gui/theme/custom_font", "") != "":
		_font = load(ProjectSettings.get_setting("gui/theme/custom_font"))
	if camera:
		look.connect(camera.touch_look)
	var demo := OS.get_cmdline_user_args()
	for a in demo:
		if a.begins_with("--touch-walk="): # 開発用: 指で前へ倒したまま <秒>（スクショ用）
			_demo_walk.call_deferred(a.substr(13).to_float())
		elif a.begins_with("--touch-tap="): # 開発用: 2秒後に画面のボタンを1回押す（pause・toggle_map など）
			get_tree().create_timer(2.0).timeout.connect(tap.bind(a.substr(12)))

func _demo_walk(sec: float) -> void:
	await get_tree().create_timer(1.0).timeout
	var o := Vector2(screen.x * 0.15, screen.y * 0.7)
	handle(_ev_touch(9, o, true))
	handle(_ev_drag(9, o + Vector2(-STICK_R * 0.6, STICK_R * 0.6)))
	var from := camera.target.global_position if camera else Vector3.ZERO
	await get_tree().create_timer(sec).timeout
	handle(_ev_touch(9, o, false))
	if camera:
		print("[touch] walked %.1f m" % from.distance_to(camera.target.global_position))

static func _ev_touch(i: int, p: Vector2, down: bool) -> InputEventScreenTouch:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = p
	e.pressed = down
	return e

static func _ev_drag(i: int, p: Vector2) -> InputEventScreenDrag:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = p
	return e

## スティックの向き（-1..1、上が前 = y が負）。
static func stick_vector(origin: Vector2, pos: Vector2, radius: float) -> Vector2:
	var d := (pos - origin) / radius
	if d.length() < DEAD:
		return Vector2.ZERO
	return d.limit_length(1.0)

## ボタンの置き場所: action -> {"at": 中心, "r": 半径, "label": 表示}
func layout() -> Dictionary:
	if close_with != "":
		return {"close": {"at": Vector2(screen.x - 62, 96), "r": 40.0, "label": "閉じる"}}
	var out := {}
	for b in BUTTONS + TOP_BUTTONS:
		if has_button.is_valid() and not has_button.call(b[0]):
			continue
		var corner := screen if b in BUTTONS else Vector2(screen.x, 0)
		out[b[0]] = {"at": corner + b[2], "r": b[3], "label": b[1]}
	return out

func _button_at(p: Vector2) -> String:
	var lay := layout()
	for a in lay:
		if p.distance_to(lay[a]["at"]) <= lay[a]["r"] * 1.15:
			return a
	return ""

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		if handle(event):
			get_viewport().set_input_as_handled()

## 指の入力を1つ受ける。使ったら true。
func handle(event: InputEvent) -> bool:
	if event is InputEventScreenTouch:
		var i: int = event.index
		if event.pressed:
			var a := _button_at(event.position)
			if a == "close":
				_touches[i] = {"role": "tap"}
				tap(close_with)
			elif a != "":
				_touches[i] = {"role": "btn", "action": a}
				Input.action_press(a)
			elif close_with != "":
				return false
			elif event.position.x < screen.x * STICK_ZONE:
				_touches[i] = {"role": "stick", "origin": event.position, "pos": event.position}
				_set_stick(Vector2.ZERO, false)
			else:
				_touches[i] = {"role": "look"}
			_redraw()
			return true
		if not _touches.has(i):
			return false
		var t: Dictionary = _touches[i]
		_touches.erase(i)
		if t["role"] == "btn":
			Input.action_release(t["action"])
		elif t["role"] == "stick":
			_set_stick(Vector2.ZERO, false)
		_redraw()
		return true
	if event is InputEventScreenDrag:
		var i: int = event.index
		if not _touches.has(i):
			return false
		var t: Dictionary = _touches[i]
		if t["role"] == "stick":
			t["pos"] = event.position
			var raw: float = (event.position - t["origin"]).length() / STICK_R
			_set_stick(stick_vector(t["origin"], event.position, STICK_R), raw >= SPRINT_AT)
			_redraw()
		elif t["role"] == "look":
			look.emit(event.relative)
		return true
	return false

func _set_stick(v: Vector2, sprint: bool) -> void:
	_stick = v
	var strength := [maxf(-v.x, 0.0), maxf(v.x, 0.0), maxf(-v.y, 0.0), maxf(v.y, 0.0)]
	for k in 4:
		if strength[k] > 0.0:
			Input.action_press(MOVE[k], strength[k])
		else:
			Input.action_release(MOVE[k])
	if sprint:
		Input.action_press("sprint")
	else:
		Input.action_release("sprint")

## 指をすべて離したことにする（隠すとき）。
func release_all() -> void:
	for i in _touches:
		if _touches[i]["role"] == "btn":
			Input.action_release(_touches[i]["action"])
	_touches.clear()
	_set_stick(Vector2.ZERO, false)
	_redraw()

## メニューの近道など: アクションを一度だけ押す。次のフレームのはじめ（ほかのノードより先）に押し、
## その次のフレームで離す。タイマーやボタンから呼んでも、各画面の is_action_just_pressed に届く。
func tap(action: String) -> void:
	_pending.append(action)

var _redraw_t := 0.0

func _process(delta: float) -> void:
	_redraw_t += delta
	if _redraw_t > 0.5: # 力・技・道具のボタンが増えたとき
		_redraw_t = 0.0
		_redraw()
	for a in _taps.keys():
		_taps[a] -= 1
		if _taps[a] <= 0:
			_taps.erase(a)
			Input.action_release(a)
	for a in _pending:
		Input.action_press(a)
		_taps[a] = 1
	_pending.clear()
	if not is_inside_tree():
		return
	var s := _pad.get_rect().size
	if s != screen and s.x > 0:
		screen = s
		_redraw()
	var close := ""
	for o in UiState.open_objects():
		if close_action_for(o) != "":
			close = close_action_for(o)
	if close != close_with:
		release_all()
		close_with = close
		_redraw()
	var playing: bool = not UiState.any_open() and not get_tree().paused and not (busy.is_valid() and busy.call())
	var want_show := playing or close != ""
	if want_show != visible:
		visible = want_show
		if not want_show:
			release_all()

## 開いている画面を閉じるアクション（"" = 閉じるボタンを出さない: メニュー・会話・タイトルなどは自分のボタンや指で進む）
static func close_action_for(o: Object) -> String:
	if o == null or o.get_script() == null:
		return ""
	match o.get_script().resource_path.get_file():
		"world_map.gd":
			return "toggle_map"
		"journal.gd":
			return "toggle_journal"
	return "ui_cancel" if o is GameMenu else ""

func _notification(what: int) -> void:
	# スマホの「戻る」: メニューを開く・閉じる（アプリは終わらない）
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		tap("pause")

func _redraw() -> void:
	if _pad:
		_pad.queue_redraw()

func _draw_pad() -> void:
	var ring := Color(0.95, 0.93, 0.85, 0.35)
	var fill := Color(0.03, 0.06, 0.07, 0.35)
	var gold := Color(0.93, 0.82, 0.52, 0.9)
	# スティック
	var lay := layout()
	if close_with != "":
		_draw_buttons(lay)
		return
	var origin := Vector2(screen.x * 0.13, screen.y * 0.72)
	var active := false
	for i in _touches:
		if _touches[i]["role"] == "stick":
			origin = _touches[i]["origin"]
			active = true
	_pad.draw_circle(origin, STICK_R, fill)
	_pad.draw_arc(origin, STICK_R, 0, TAU, 48, ring if not active else gold, 2.0, true)
	_pad.draw_circle(origin + _stick * STICK_R, 30.0, Color(0.95, 0.93, 0.85, 0.55 if active else 0.3))
	_draw_buttons(lay)

func _draw_buttons(lay: Dictionary) -> void:
	var ink := Color(0.95, 0.93, 0.85, 0.85)
	var ring := Color(0.95, 0.93, 0.85, 0.35)
	var fill := Color(0.03, 0.06, 0.07, 0.35)
	var gold := Color(0.93, 0.82, 0.52, 0.9)
	var held := {}
	for i in _touches:
		if _touches[i]["role"] == "btn":
			held[_touches[i]["action"]] = true
	for a in lay:
		var b: Dictionary = lay[a]
		var on := held.has(a)
		_pad.draw_circle(b["at"], b["r"], Color(0.93, 0.82, 0.52, 0.35) if on else fill)
		_pad.draw_arc(b["at"], b["r"], 0, TAU, 40, gold if on else ring, 2.0, true)
		var fs := 26 if a == "attack" else (17 if String(b["label"]).length() >= 3 else 20)
		var w := _font.get_string_size(b["label"], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		_pad.draw_string_outline(_font, b["at"] + Vector2(-w * 0.5, fs * 0.36), b["label"], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0, 0, 0, 0.7))
		_pad.draw_string(_font, b["at"] + Vector2(-w * 0.5, fs * 0.36), b["label"], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
