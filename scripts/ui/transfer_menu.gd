class_name TransferMenu
extends GameMenu
## 転送石 (4-3): where to go — the marker stones and the village.

var devices: BaseDevices
var _list: VBoxContainer
var _note: Label

func _build() -> void:
	body.add_child(heading("転送石"))
	_note = label("", 16, DIM_INK)
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(_note)
	body.add_child(rule())
	var sl := scroll_list()
	body.add_child(sl[0])
	_list = sl[1]
	body.add_child(label("Esc：閉じる　　標の石からは、その石の［E］でここへ戻れる", 14, DIM_INK))

func _refresh() -> void:
	clear(_list)
	var why := devices.transfer_block()
	_note.text = "行き先を選ぶ（一度使うと %d 秒待つ）。" % int(BaseData.XFER_COOL) + ("\n" + why if why != "" else "")
	var first: Button = null
	var dests := devices.destinations()
	for d in dests:
		var dist := Vector2(d[1].x - devices.player.global_position.x, d[1].z - devices.player.global_position.z).length()
		var b := row(d[0], "%dm" % roundi(dist), _go.bind(d), why != "")
		_list.add_child(b)
		if first == null:
			first = b
	if dests.size() == 1:
		_list.add_child(label("標の石（設備）を旅先に置くと、ここから行ける。", 16, DIM_INK))
	if first:
		first.grab_focus()

func _go(d: Array) -> void:
	if devices.transfer_block() != "":
		_refresh()
		return
	close()
	devices.transfer_to(d[1], d[0], d[2])
