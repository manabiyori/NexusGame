class_name RealmMapMenu
extends GameMenu
## [M] inside a far realm: a small sketch map drawn with circles and lines (no images). The
## floating land from above: islands visited are filled, the rest shown as outlines only with
## 探索 「空の地図欄」, shrines as flags, rising winds as arrows (with that study), the hero as an
## arrow. Unopened chests and unexamined finds are never shown.

var run: RealmRun
var _canvas: Control
var _title: Label
var _legend: Label
var closed_frame := -1

func _build() -> void:
	close_action = "toggle_map"
	panel.offset_left = -520
	panel.offset_right = 520
	panel.offset_top = -330
	panel.offset_bottom = 330
	_title = heading("")
	body.add_child(_title)
	body.add_child(rule())
	_canvas = Control.new()
	_canvas.custom_minimum_size = Vector2(980, 490)
	_canvas.draw.connect(_draw_map)
	body.add_child(_canvas)
	_legend = label("", 15, DIM_INK)
	_legend.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(_legend)
	closed.connect(func(): closed_frame = Engine.get_process_frames())

func _refresh() -> void:
	_title.text = "%s の略図" % RealmData.NAMES.get(run.kind, "")
	if run.kind == &"city":
		_legend.text = "□ 区　● 読んだ碑　金の縁 息の印を受け取った区　◎ 忘れ路の地下　◇ 篝火　▲ あなた　　［M］閉じる"
		_canvas.queue_redraw()
		return
	var full: bool = run.player.combat.studies.unlocked(&"sky_map")
	_legend.text = "● 行った島　◇ 祠　△ 上昇気流　◎ 風鳴りの空殿　▲ あなた" + ("" if full else "　　（探索「空の地図欄」で、まだ行っていない島も見える）") + "　　［M］閉じる"
	_canvas.queue_redraw()

func _draw_map() -> void:
	if run != null and run.kind == &"city" and run.city != null:
		_draw_city()
		return
	if run == null or run.kind != &"sky" or run.sky == null:
		return
	var full: bool = run.player.combat.studies.unlocked(&"sky_map")
	var seen: Array = run.state(&"sky").get("isles", [])
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for i in SkyLayout.ISLANDS:
		lo = Vector2(minf(lo.x, i["at"].x - i["r"]), minf(lo.y, i["at"].z - i["r"]))
		hi = Vector2(maxf(hi.x, i["at"].x + i["r"]), maxf(hi.y, i["at"].z + i["r"]))
	var outline := SkyLand.outline(60)
	for q in outline:
		lo = Vector2(minf(lo.x, q.x), minf(lo.y, q.y))
		hi = Vector2(maxf(hi.x, q.x), maxf(hi.y, q.y))
	var size := _canvas.size
	# the land runs along +z: lay it out left to right
	var k := minf((size.x - 60.0) / (hi.y - lo.y), (size.y - 40.0) / (hi.x - lo.x))
	var to := func(p: Vector3) -> Vector2:
		return Vector2(30.0 + (p.z - lo.y) * k, size.y - 20.0 - (p.x - lo.x) * k)
	var font := UiFont.get_font()
	_canvas.draw_rect(Rect2(Vector2.ZERO, size), Color(0.1, 0.14, 0.2, 0.6))
	# 天原, the great land
	var land_seen: bool = SkyLand.ID in seen
	if land_seen or full:
		var poly := PackedVector2Array()
		for q in outline:
			poly.append(to.call(Vector3(q.x, 0, q.y)))
		if land_seen:
			_canvas.draw_colored_polygon(poly, Color(0.55, 0.75, 0.5, 0.7))
		poly.append(poly[0])
		_canvas.draw_polyline(poly, Color(0.75, 0.9, 0.7, 0.9), 1.5)
		var mid: Vector2 = to.call(SkyLand.CENTRE)
		_canvas.draw_string(font, mid + Vector2(-20, 6), SkyLand.NAME, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1.0, 0.95, 0.8))
		if land_seen:
			var gp: Vector2 = to.call(SkyLand.rel(SkyLand.GATE))
			_canvas.draw_string(font, gp + Vector2(-6, 6), "◎", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.7, 0.9, 1.0))
			for sh in SkyLayout.PADS.filter(func(p): return p.get("shrine", false)):
				_canvas.draw_string(font, to.call(sh["at"]) + Vector2(-6, 6), "◇", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 1, 1))
	for l in SkyLayout.LINKS:
		if (l[0] in seen and l[1] in seen) or full:
			_canvas.draw_line(to.call(SkyLayout.island(l[0])["at"]), to.call(SkyLayout.island(l[1])["at"]), Color(0.8, 0.9, 1.0, 0.25), 1.5)
	for i in SkyLayout.ISLANDS:
		var c: Vector2 = to.call(i["at"])
		var rr: float = i["r"] * k
		var zone_c: Color = {&"A": Color(0.6, 0.85, 0.6), &"B": Color(0.6, 0.78, 0.95), &"C": Color(0.95, 0.85, 0.6), &"M": Color(0.75, 0.9, 0.7)}[i["zone"]]
		if i.get("cloud", false) and not i["id"] in seen:
			continue
		if i["id"] in seen:
			_canvas.draw_circle(c, rr, Color(zone_c, 0.85))
		elif full:
			_canvas.draw_arc(c, rr, 0, TAU, 24, Color(zone_c, 0.6), 1.5)
		else:
			continue
		if i.get("shrine", false):
			_canvas.draw_string(font, c + Vector2(-6, 6), "◇", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 1, 1))
	for w in SkyLayout.WINDS:
		if full or w["from"] in seen:
			var p: Vector2 = to.call(Vector3(w["x"], 0, w["z"]))
			_canvas.draw_string(font, p + Vector2(-6, 6), "△", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.85, 0.95, 1.0))
	for z in SkyLayout.ZONE_NAMES:
		if z == &"M":
			continue # named on the land itself
		var ids := SkyLayout.ISLANDS.filter(func(i): return i["zone"] == z and (i["id"] in seen or full))
		if ids.is_empty():
			continue
		var at: Vector2 = to.call(ids[0]["at"])
		_canvas.draw_string(font, at + Vector2(-20, -ids[0]["r"] * k - 8), SkyLayout.ZONE_NAMES[z], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1.0, 0.95, 0.8))
	var pp := run.player.global_position - run.sky.origin
	var me: Vector2 = to.call(pp)
	var f := run.player.facing()
	var dir := Vector2(f.z, -f.x)
	var side := Vector2(-dir.y, dir.x)
	_canvas.draw_colored_polygon(PackedVector2Array([me + dir * 11.0, me - dir * 6.0 + side * 6.0, me - dir * 6.0 - side * 6.0]), Color(1.0, 0.5, 0.35))

## 忘却都市: the plaza and the four quarters from above (north up), the streets remembered (solid)
## or not (dotted), the steles read, the seals held (a gold rim), the hero. Below the plaza: the
## hall of the pillar and the archive.
func _draw_city() -> void:
	var st := run.state(&"city")
	var size := _canvas.size
	var font := UiFont.get_font()
	_canvas.draw_rect(Rect2(Vector2.ZERO, size), Color(0.1, 0.1, 0.16, 0.7))
	var lp := run.player.global_position - run.city.origin
	var under := lp.y < -8.0
	var k := (size.y - 40.0) / (80.0 if under else 270.0)
	var mid := size * 0.5
	var to := func(p: Vector3) -> Vector2: return mid + Vector2(p.x, p.z) * k
	var ink := Color(0.85, 0.82, 1.0)
	var gold := Color(1.0, 0.85, 0.5)
	if under:
		_canvas.draw_rect(Rect2(to.call(Vector3(-CityLayout.HALL_HALF, 0, -CityLayout.HALL_HALF)), Vector2.ONE * CityLayout.HALL_HALF * 2.0 * k), Color(0.4, 0.38, 0.55, 0.8))
		_canvas.draw_circle(to.call(Vector3.ZERO), CityLayout.PILLAR_R * k, Color(0.8, 0.8, 0.95))
		var ar := Rect2(to.call(CityLayout.ARCHIVE - Vector3(8, 0, 6)), Vector2(16, 12) * k)
		if st["archive"]:
			_canvas.draw_rect(ar, Color(0.45, 0.4, 0.6, 0.8))
		_canvas.draw_rect(ar, ink, false, 1.5)
		_canvas.draw_string(font, to.call(Vector3(-6, 0, 14)), CityLayout.area(&"hall")["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, gold)
	else:
		for g in CityLayout.ghosts():
			if not String(g["id"]).begins_with("street"):
				continue
			var on := run.city.is_remembered(g["id"])
			for part in g["parts"]:
				if part.has("a"):
					var a: Vector2 = to.call(part["a"])
					var b: Vector2 = to.call(part["b"])
					if on:
						_canvas.draw_line(a, b, Color(0.7, 0.68, 0.85), maxf(part["w"] * k, 2.0))
					else:
						_canvas.draw_dashed_line(a, b, Color(0.8, 0.85, 1.0, 0.5), 1.5, 6.0)
		for a in CityLayout.AREAS:
			if a["id"] in [&"hall", &"archive"]:
				continue
			var c: Vector2 = to.call(a["at"])
			var held: bool = a.has("seal") and a["seal"] in st["seals"]
			if a["id"] == &"plaza":
				_canvas.draw_circle(c, CityLayout.PLAZA_R * k, Color(0.42, 0.4, 0.55, 0.85))
			else:
				var h: Vector2 = a["half"] * k
				_canvas.draw_rect(Rect2(c - h, h * 2.0), Color(0.36, 0.34, 0.5, 0.8))
				_canvas.draw_rect(Rect2(c - h, h * 2.0), gold if held else ink, false, 3.0 if held else 1.0)
			_canvas.draw_string(font, c + Vector2(-30, 6), a["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1.0, 0.95, 0.85))
		_canvas.draw_string(font, to.call(CityLayout.DUNGEON_GATE) + Vector2(-6, 6), "◎", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.9, 0.85, 1.0))
		_canvas.draw_string(font, to.call(CityLayout.BONFIRE) + Vector2(-6, 6), "◇", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1.0, 0.8, 0.5))
	for s in CityLayout.STELES:
		if (s["at"].y < -8.0) == under and s["id"] in st["steles"]:
			_canvas.draw_circle(to.call(s["at"]), 4.0, gold)
	var me: Vector2 = to.call(lp)
	var f := run.player.facing()
	var dir := Vector2(f.x, f.z).normalized()
	var side := Vector2(-dir.y, dir.x)
	_canvas.draw_colored_polygon(PackedVector2Array([me + dir * 11.0, me - dir * 6.0 + side * 6.0, me - dir * 6.0 - side * 6.0]), Color(1.0, 0.5, 0.35))
