class_name WorldSelectMenu
extends VBoxContainer
## 4-8: the title's 「世界を選ぶ」. ひとりの世界 (one's own history) or みんなの世界 (the shared
## one, joined with a pass phrase). The hero is the same in both; only the history differs.

signal picked(mode: int)
signal join_requested
signal back

## make_item: (text, callback) -> Button; make_label: (text, size) -> Label (the title's look).
func build(make_item: Callable, make_label: Callable, extra: Dictionary) -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	add_theme_constant_override("separation", 6)
	var now := WorldMode.mode_of(extra)
	add_child(make_label.call("世界を選ぶ", 17))
	add_child(make_item.call("ひとりの世界" + ("　［いま］" if now == WorldMode.LOCAL else ""), func(): picked.emit(WorldMode.LOCAL)))
	var shared := "みんなの世界"
	if WorldMode.joined(extra):
		var n := WorldMode.shared_name(extra)
		shared += ("（%s）" % n if n != "" else "") + ("　［いま］" if now == WorldMode.SHARED else "")
	else:
		shared += "（合言葉で入る）"
	add_child(make_item.call(shared, func(): picked.emit(WorldMode.SHARED)))
	if WorldMode.joined(extra):
		add_child(make_item.call("べつの合言葉で入る", func(): join_requested.emit()))
	add_child(make_item.call("もどる", func(): back.emit()))
	add_child(make_label.call("みんなの世界：友だちや家族の発見や開いた道が年代記に届く。レベル・持ち物・地図はどちらも同じ", 13))
	get_child(1).grab_focus.call_deferred()
