class_name NameMenu
extends GameMenu
## 6-9: naming the city at the foot of the pillar. Three names and 「あとで」. `chosen` gives the id
## ("" for later). A name once chosen is never changed (RealmRun keeps that rule).

signal chosen(id: String)

const CHOICES := [
	["yunagi", "夕凪の都", "ゆうなぎのみやこ"],
	["kazemusubi", "風結びの都", "かぜむすびのみやこ"],
	["kaeribi", "還り灯の都", "かえりびのみやこ"],
]

static func city_name(id: String) -> String:
	for c in CHOICES:
		if c[0] == id:
			return c[1]
	return ""

func _build() -> void:
	panel.offset_left = -330
	panel.offset_right = 330
	panel.offset_top = -210
	panel.offset_bottom = 210
	body.add_child(heading("名のない都に、名を"))
	body.add_child(rule())
	body.add_child(label("呼ぶ名を、ひとつ選ぶ。一度つけた名は、変えられない。", 17, DIM_INK))
	for c in CHOICES:
		var id: String = c[0]
		body.add_child(row("%s（%s）" % [c[1], c[2]], "", func(): _pick(id)))
	body.add_child(row("あとで", "", func(): _pick(""), true))

func _refresh() -> void:
	var first := body.get_children().filter(func(n): return n is Button)
	if not first.is_empty():
		(first[0] as Button).grab_focus()

func _pick(id: String) -> void:
	close()
	chosen.emit(id)
