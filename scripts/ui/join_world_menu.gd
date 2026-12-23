class_name JoinWorldMenu
extends VBoxContainer
## 4-8: entering the shared world: a display name and the pass phrase the world's maker told you.
## On success `joined` carries the shared world's save (RemoteHistoryService.to_dict).

signal joined(shared: Dictionary)
signal back

var _name: LineEdit
var _code: LineEdit
var _msg: Label
var _busy := false
var _fake := false
var _session := {}
static var _dev_done := false

## make_item: (text, callback) -> Button; make_label: (text, size) -> Label.
func build(make_item: Callable, make_label: Callable, extra: Dictionary) -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_busy = false
	_fake = OS.get_cmdline_user_args().has("--shared=fake")
	var d = extra.get("shared_history")
	_session = d.get("session", {}) if d is Dictionary and d.get("session") is Dictionary else {}
	var old_name := str(d["me"].get("name", "")) if d is Dictionary and d.get("me") is Dictionary else ""
	var dev := dev_args(OS.get_cmdline_user_args())
	if dev["name"] != "":
		old_name = dev["name"]
	add_theme_constant_override("separation", 8)
	add_child(make_label.call("みんなの世界に入る（作り手から教わった合言葉で）", 15))
	add_child(make_label.call("名前（年代記に出る。12文字まで）", 14))
	_name = _field("名前", old_name, 12, false)
	add_child(make_label.call("合言葉", 14))
	_code = _field("合言葉", "", 64, true)
	add_child(make_item.call("参加する", _join))
	add_child(make_item.call("もどる", func(): if not _busy: back.emit()))
	_msg = make_label.call("", 15)
	add_child(_msg)
	if not Mobile.active(): # スマホは指で押したときにキーボードを出す（すぐ出すと画面が隠れる）
		_name.grab_focus.call_deferred()
	if dev["code"] != "" and not _dev_done: # dev: join at once with the given pass phrase (once a run)
		_dev_done = true
		_code.text = dev["code"]
		_join.call_deferred()

## Dev: --shared-name=<name> and --shared-code=<pass phrase> fill the fields (and join at once).
static func dev_args(args: PackedStringArray) -> Dictionary:
	var out := {"name": "", "code": ""}
	for a in args:
		if a.begins_with("--shared-name="):
			out["name"] = a.substr(14).strip_edges().left(12)
		elif a.begins_with("--shared-code="):
			out["code"] = a.substr(14).strip_edges()
	return out

func _field(hint: String, text: String, max_len: int, secret: bool) -> LineEdit:
	var e := LineEdit.new()
	e.placeholder_text = hint
	e.text = text
	e.max_length = max_len
	e.secret = secret and not Mobile.active() # スマホは打った字が見えるほうが入れやすい
	e.custom_minimum_size = Vector2(440, 56) if Mobile.active() else Vector2(380, 38)
	e.virtual_keyboard_enabled = true
	e.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	e.add_theme_font_size_override("font_size", 24 if Mobile.active() else 20)
	e.text_submitted.connect(func(_t): _join())
	add_child(e)
	return e

func _join() -> void:
	if _busy:
		return
	var nm := _name.text.strip_edges()
	if nm == "":
		_msg.text = RemoteHistoryService.join_message("invalid")
		return
	if _code.text.strip_edges() == "":
		_msg.text = "合言葉を入れてください"
		return
	var client = WorldMode.make_client(_fake)
	if not client.configured():
		_msg.text = "サーバーの設定がありません（server/supabase/config.cfg）"
		return
	_busy = true
	_msg.text = "つないでいます…"
	var svc := RemoteHistoryService.new()
	add_child(svc)
	svc.setup(client)
	client.restore(_session) # the same person as before on this PC
	var r: Dictionary = await svc.join_world(_code.text.strip_edges(), nm)
	if r["ok"]:
		var d := svc.to_dict()
		svc.queue_free()
		_msg.text = "「%s」に入りました" % r["world_name"]
		joined.emit(d)
		return
	svc.queue_free()
	_busy = false
	_msg.text = RemoteHistoryService.join_message(r["reason"])
