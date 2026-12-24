class_name Village
extends Node3D
## 風見の里: the starting village on the spawn plateau. A wind-vane pillar in the middle and
## four stalls around it (smithy, armorer, general store, inn), each with a shopkeeper.

signal shop_requested(shop: StringName, title: String, greeting: String)
signal elder_talked
signal records_requested ## 里の記録所 (world history, 4-2)

const ELDER_NAME := "長老オルド"
const ELDER_AT := Vector3(3.2, 0, 3.4) ## offset from CENTER, beside the wind pillar

const CENTER := Vector3(0, 0, -8)
const RECORDS_AT := Vector3(8, 0, 1.0) ## the record office: east of the pillar, facing it
const CLEAR_RADIUS := 26.0
## [shop id, offset from CENTER, sign text, title, keeper colour, awning colour, greeting]
const STALLS := [
	[&"weapons", Vector3(-10, 0, -3), "武器", "鍛冶屋ガルドの武器", Color(0.35, 0.22, 0.16), Color(0.62, 0.16, 0.12),
		"「よう、旅の人。森の魔物は手強いぞ。いい剣を持っていきな」"],
	[&"armor", Vector3(-4, 0, -10), "防具", "ミルネの防具店", Color(0.2, 0.3, 0.45), Color(0.15, 0.3, 0.55),
		"「いらっしゃい。守りを固めておけば、遠くの森まで行けるわ」"],
	[&"goods", Vector3(4, 0, -10), "道具", "トトの道具屋", Color(0.25, 0.4, 0.22), Color(0.2, 0.45, 0.2),
		"「癒し草はいかが？　魔物が落とした物も買い取るよ」"],
	[&"inn", Vector3(10, 0, -3), "宿", "宿屋　風見亭", Color(0.5, 0.35, 0.2), Color(0.75, 0.55, 0.2),
		"「おつかれさま。ひと晩泊まっていくかい？」"],
]

## [offset from CENTER, roof colour] cottages around the stalls
const HOUSES := [
	[Vector3(-17, 0, -11), Color(0.45, 0.2, 0.16)],
	[Vector3(0, 0, -21), Color(0.25, 0.3, 0.38)],
	[Vector3(17, 0, -11), Color(0.42, 0.28, 0.18)],
	[Vector3(-19, 0, 7), Color(0.3, 0.33, 0.3)],
	[Vector3(19, 0, 7), Color(0.45, 0.2, 0.16)],
]

var gen: TerrainGen
var _vane: Node3D
var _vane_speed := 0.9
var _marks_ring: Node3D ## 4章: a small glowing orb per realm mark, circling the pillar
var _marks := -1
var elder: HeroModel
var _keepers: Array[AnimationPlayer] = []
var _wood: StandardMaterial3D
var _dark_wood: StandardMaterial3D
var _stone: StandardMaterial3D

## pacer: 区切って作る（人形 1 体ずつなど）
func build(p_gen: TerrainGen, pacer: Pacer = null) -> void:
	gen = p_gen
	_wood = _mat(Color(0.48, 0.34, 0.22), 0.85)
	_dark_wood = _mat(Color(0.3, 0.2, 0.13), 0.9)
	_stone = _mat(Color(0.52, 0.52, 0.5), 0.95)
	_plaza(CENTER)
	_pillar(CENTER)
	for h in HOUSES:
		_house(CENTER + h[0], h[1])
		if pacer and pacer.due():
			await pacer.wait()
	for s in STALLS:
		_stall(s)
		if pacer and pacer.due():
			await pacer.wait()
	_elder()
	if pacer and pacer.due():
		await pacer.wait()
	_record_office()
	for a in 6:
		var p := CENTER + Vector3(cos(a * TAU / 6.0 + 0.3), 0, sin(a * TAU / 6.0 + 0.3)) * 16.0
		_lamp_post(p)
	# the village is ~300 separate boxes: join each building's plain parts (seen from far away too)
	for c in get_children():
		if c is Node3D:
			MeshBaker.bake(c)
			if pacer and pacer.due():
				await pacer.wait()
	MeshBaker.bake(self)

func _ground(p: Vector3) -> Vector3:
	return Vector3(p.x, gen.height_at(p.x, p.z), p.z)

static func _mat(c: Color, rough: float, emit := Color(0, 0, 0), e := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	if e > 0.0:
		m.emission_enabled = true
		m.emission = emit
		m.emission_energy_multiplier = e
	return m

func _box(parent: Node3D, size: Vector3, mat: Material, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	return _mi(parent, b, mat, pos, rot)

func _cyl(parent: Node3D, r: float, h: float, mat: Material, pos: Vector3, rot := Vector3.ZERO, r_top := -1.0) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = r if r_top < 0.0 else r_top
	c.bottom_radius = r
	c.height = h
	c.radial_segments = 12
	return _mi(parent, c, mat, pos, rot)

func _mi(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot
	parent.add_child(mi)
	return mi

func _solid(parent: Node3D, size: Vector3, pos: Vector3) -> void:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	cs.position = pos
	body.add_child(cs)
	parent.add_child(body)

func _pillar(at: Vector3) -> void:
	var root := Node3D.new()
	add_child(root)
	root.position = _ground(at)
	_cyl(root, 1.6, 0.5, _stone, Vector3(0, 0.1, 0), Vector3.ZERO, 1.4)
	_cyl(root, 1.1, 0.4, _stone, Vector3(0, 0.5, 0), Vector3.ZERO, 0.9)
	_cyl(root, 0.16, 6.5, _dark_wood, Vector3(0, 3.6, 0), Vector3.ZERO, 0.11)
	_solid(root, Vector3(1.8, 1.0, 1.8), Vector3(0, 0.5, 0))
	_vane = Node3D.new()
	_vane.position = Vector3(0, 6.6, 0)
	root.add_child(_vane)
	_marks_ring = Node3D.new()
	_marks_ring.name = "MarkLights"
	_marks_ring.position = Vector3(0, 4.6, 0)
	root.add_child(_marks_ring)
	var sail := _mat(Color(0.88, 0.84, 0.72), 0.7)
	sail.cull_mode = BaseMaterial3D.CULL_DISABLED
	for i in 4:
		var arm := Node3D.new()
		arm.rotation_degrees = Vector3(0, 0, i * 90.0)
		_vane.add_child(arm)
		_box(arm, Vector3(0.06, 1.5, 0.06), _wood, Vector3(0, 0.75, 0))
		_box(arm, Vector3(0.45, 1.2, 0.02), sail, Vector3(0.24, 0.85, 0.0))
	_cyl(_vane, 0.12, 0.3, _dark_wood, Vector3(0, 0, 0), Vector3(90, 0, 0))
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.78, 0.5)
	light.light_energy = 1.6
	light.omni_range = 14.0
	light.position = Vector3(0, 3.2, 0)
	root.add_child(light)
	var lamp := _mat(Color(1, 0.85, 0.6), 0.3, Color(1.0, 0.7, 0.35), 3.0)
	var orb := SphereMesh.new()
	orb.radius = 0.22
	orb.height = 0.44
	for a in 4:
		_mi(root, orb, lamp, Vector3(cos(a * PI / 2) * 0.35, 3.0, sin(a * PI / 2) * 0.35))

func _plaza(at: Vector3) -> void:
	var g := Gradient.new()
	g.set_color(0, Color(0.5, 0.42, 0.32, 1.0))
	g.add_point(0.75, Color(0.5, 0.42, 0.32, 0.9))
	g.set_color(g.get_point_count() - 1, Color(0.5, 0.42, 0.32, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	var m := StandardMaterial3D.new()
	m.albedo_texture = gt
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 1.0
	var q := PlaneMesh.new()
	q.size = Vector2(34, 34)
	var mi := _mi(self, q, m, _ground(at) + Vector3(0, 0.04, 0))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _house(at: Vector3, roof_c: Color) -> void:
	var root := Node3D.new()
	add_child(root)
	root.position = _ground(at)
	var face_to := _ground(CENTER)
	face_to.y = root.position.y
	root.look_at_from_position(root.position, face_to, Vector3.UP)
	var plaster := _mat(Color(0.86, 0.82, 0.72), 0.95)
	var roof := _mat(roof_c, 0.85)
	var glow := _mat(Color(1.0, 0.8, 0.5), 0.4, Color(1.0, 0.7, 0.35), 1.2)
	_box(root, Vector3(5.2, 0.6, 4.4), _stone, Vector3(0, 0.1, 0))
	_box(root, Vector3(4.8, 2.7, 4.0), plaster, Vector3(0, 1.75, 0))
	_solid(root, Vector3(4.8, 3.2, 4.0), Vector3(0, 1.6, 0))
	for px in [-2.38, 2.38]:
		for pz in [-1.98, 1.98]:
			_box(root, Vector3(0.18, 2.8, 0.18), _dark_wood, Vector3(px, 1.8, pz))
	_box(root, Vector3(4.9, 0.18, 0.2), _dark_wood, Vector3(0, 3.05, -1.98))
	_box(root, Vector3(4.9, 0.14, 0.2), _dark_wood, Vector3(0, 1.85, -1.98))
	var prism := PrismMesh.new()
	prism.size = Vector3(5.8, 2.0, 4.8)
	_mi(root, prism, roof, Vector3(0, 4.1, 0))
	_box(root, Vector3(0.6, 1.4, 0.6), _stone, Vector3(1.4, 4.6, 0.8))
	_box(root, Vector3(1.0, 1.9, 0.12), _dark_wood, Vector3(0, 1.35, -2.02))
	for wx in [-1.5, 1.5]:
		_box(root, Vector3(0.7, 0.7, 0.08), glow, Vector3(wx, 1.95, -2.03))
		_box(root, Vector3(0.85, 0.1, 0.14), _dark_wood, Vector3(wx, 1.55, -2.05))
	# crates and a barrel by the door
	_box(root, Vector3(0.7, 0.7, 0.7), _wood, Vector3(-2.0, 0.35 + 0.4, -2.6), Vector3(0, 15, 0))
	_box(root, Vector3(0.5, 0.5, 0.5), _wood, Vector3(-1.9, 1.0 + 0.4, -2.55), Vector3(0, -10, 0))
	_cyl(root, 0.35, 0.9, _dark_wood, Vector3(2.1, 0.45 + 0.4, -2.6))

func _lamp_post(at: Vector3) -> void:
	var root := Node3D.new()
	add_child(root)
	root.position = _ground(at)
	_cyl(root, 0.08, 2.4, _dark_wood, Vector3(0, 1.2, 0))
	_box(root, Vector3(0.6, 0.06, 0.06), _dark_wood, Vector3(0.25, 2.35, 0))
	var lamp := _mat(Color(1, 0.85, 0.6), 0.3, Color(1.0, 0.7, 0.35), 3.0)
	_box(root, Vector3(0.22, 0.3, 0.22), lamp, Vector3(0.5, 2.15, 0))

func _stall(s: Array) -> void:
	var root := Node3D.new()
	add_child(root)
	root.position = _ground(CENTER + s[1])
	var face_to := _ground(CENTER)
	face_to.y = root.position.y
	root.look_at_from_position(root.position, face_to, Vector3.UP) # -Z faces the pillar
	var cloth := _mat(s[5], 0.9)
	cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	var cloth2 := _mat(Color(0.92, 0.88, 0.78), 0.9)
	# floor boards
	_box(root, Vector3(3.4, 0.12, 2.8), _wood, Vector3(0, 0.06, 0.1))
	# counter
	_box(root, Vector3(2.8, 0.95, 0.7), _wood, Vector3(0, 0.48, -0.75))
	_box(root, Vector3(3.0, 0.08, 0.85), _dark_wood, Vector3(0, 0.98, -0.75))
	_solid(root, Vector3(2.8, 1.0, 0.7), Vector3(0, 0.5, -0.75))
	# posts and back wall
	for px in [-1.55, 1.55]:
		for pz in [-1.15, 1.25]:
			_cyl(root, 0.08, 2.8, _dark_wood, Vector3(px, 1.4, pz))
	_box(root, Vector3(3.1, 2.3, 0.1), _dark_wood, Vector3(0, 1.2, 1.3))
	_solid(root, Vector3(3.1, 2.3, 0.2), Vector3(0, 1.2, 1.3))
	# awning with a striped, scalloped front edge
	_box(root, Vector3(3.6, 0.06, 2.9), cloth, Vector3(0, 2.85, 0.05), Vector3(-9, 0, 0))
	for i in 8:
		var x := -1.575 + i * 0.45
		_box(root, Vector3(0.45, 0.32, 0.03), cloth if i % 2 == 0 else cloth2, Vector3(x, 2.88, -1.38))
	# sign
	_box(root, Vector3(1.3, 0.5, 0.07), _dark_wood, Vector3(0, 3.35, -1.2))
	var sign := Label3D.new()
	sign.text = s[2]
	sign.font = UiFont.get_font()
	sign.font_size = 96
	sign.pixel_size = 0.004
	sign.modulate = Color(1.0, 0.9, 0.62)
	sign.outline_size = 0
	sign.position = Vector3(0, 3.35, -1.245)
	sign.rotation_degrees = Vector3(0, 180, 0)
	root.add_child(sign)
	_wares(root, s[0])
	_keeper(root, s[4])
	var talk := Interactable.make("話す", 2.6, func(): _talk(s))
	talk.position = Vector3(0, 0, -1.9)
	root.add_child(talk)

func _wares(root: Node3D, shop: StringName) -> void:
	match shop:
		&"weapons":
			var ids := [&"iron_sword", &"heartwood_sword", &"storm_crystal_blade"]
			for i in 3:
				var sw := WeaponVisual.make(ids[i])
				sw.position = Vector3(-0.8 + i * 0.8, 1.04, -0.75)
				sw.rotation_degrees = Vector3(-90, 20 - i * 20, 0)
				root.add_child(sw)
			for i in 2:
				var sw2 := WeaponVisual.make(ids[i])
				sw2.position = Vector3(-0.5 + i * 1.0, 1.0, 1.2)
				sw2.rotation_degrees = Vector3(0, 0, 8)
				root.add_child(sw2)
		&"armor":
			var leather := _mat(Color(0.45, 0.3, 0.18), 0.8)
			var mail := _mat(Color(0.55, 0.6, 0.62), 0.35)
			mail.metallic = 0.7
			for i in 2:
				var torso := Node3D.new()
				torso.position = Vector3(-0.7 + i * 1.4, 1.0, 1.0)
				root.add_child(torso)
				_cyl(torso, 0.05, 1.1, _dark_wood, Vector3(0, 0.55, 0))
				_box(torso, Vector3(0.6, 0.65, 0.3), leather if i == 0 else mail, Vector3(0, 1.0, 0))
				_box(torso, Vector3(0.85, 0.12, 0.3), leather if i == 0 else mail, Vector3(0, 1.3, 0))
			var shield := CylinderMesh.new()
			shield.top_radius = 0.35
			shield.bottom_radius = 0.35
			shield.height = 0.05
			_mi(root, shield, mail, Vector3(0, 1.25, -0.7), Vector3(70, 0, 0))
		&"goods":
			var jar := _mat(Color(0.55, 0.35, 0.25), 0.6)
			var herb := _mat(Color(0.35, 0.65, 0.3), 0.9)
			var elixir := _mat(Color(0.3, 0.75, 0.6), 0.2, Color(0.2, 0.8, 0.6), 0.6)
			for i in 5:
				_cyl(root, 0.12, 0.28, jar if i % 2 == 0 else elixir, Vector3(-1.0 + i * 0.5, 1.16, -0.8), Vector3.ZERO, 0.08)
			var bunch := SphereMesh.new()
			bunch.radius = 0.16
			bunch.height = 0.26
			for i in 4:
				_mi(root, bunch, herb, Vector3(-0.9 + i * 0.6, 1.9, 1.15))
		&"inn":
			var blanket := _mat(Color(0.7, 0.3, 0.25), 0.95)
			for i in 2:
				_box(root, Vector3(0.8, 0.2, 1.9), blanket, Vector3(-3.0 - i * 1.0, 0.1, 0.5))
			_box(root, Vector3(0.5, 0.7, 0.5), _wood, Vector3(-0.9, 1.33, -0.75))
			var cup := _mat(Color(0.85, 0.85, 0.8), 0.4)
			for i in 3:
				_cyl(root, 0.05, 0.12, cup, Vector3(0.2 + i * 0.3, 1.08, -0.8))

## Shopkeepers are dressed heroes: [sex, hair, hair colour, armour look].
const KEEPER_LOOKS := [[&"male", 1, 1, &"scale_mail"], [&"female", 1, 2, &"leather_vest"],
	[&"male", 0, 3, &"traveler_coat"], [&"female", 0, 4, &"traveler_coat"]]

func _keeper(root: Node3D, _color: Color) -> void:
	var spec: Array = KEEPER_LOOKS[_keepers.size() % KEEPER_LOOKS.size()]
	var l := HeroLook.new()
	l.sex = spec[0]
	l.hair = spec[1]
	l.hair_color = spec[2]
	var npc := HeroModel.new()
	npc.position = Vector3(0, 0.12, 0.35)
	root.add_child(npc) # the base character faces +Z; the stall's front is -Z
	npc.rotation_degrees = Vector3(0, 180, 0)
	npc.build(l)
	npc.set_outfit(OutfitDb.parts(l.sex, spec[3]), OutfitDb.tint(spec[3]), OutfitDb.skin(l.sex, spec[3]))
	Quality.lighten_npc(npc)
	var ap := npc.anim
	ap.play("Idle")
	ap.seek(randf() * 2.0)
	_keepers.append(ap)

func _talk(s: Array) -> void:
	var idx := STALLS.find(s)
	if idx >= 0 and idx < _keepers.size() and _keepers[idx].has_animation("Idle_Talking"):
		_keepers[idx].play("Idle_Talking", 0.3)
		get_tree().create_timer(3.0).timeout.connect(func(): _keepers[idx].play("Idle", 0.4))
	shop_requested.emit(s[0], s[3], s[6])

## The elder of the village, who sets the hero on the path of the four powers.
func _elder() -> void:
	var root := Node3D.new()
	add_child(root)
	root.position = _ground(CENTER + ELDER_AT)
	root.rotation.y = 0.35
	var l := HeroLook.new()
	l.sex = &"male"
	l.hair = 2
	l.hair_color = 3
	elder = HeroModel.new()
	root.add_child(elder)
	elder.build(l)
	elder.set_outfit(OutfitDb.parts(l.sex, &"elder_robe"), OutfitDb.tint(&"elder_robe"), OutfitDb.skin(l.sex, &"elder_robe"))
	elder.scale = Vector3.ONE * 0.97
	Quality.lighten_npc(elder)
	elder.anim.play("Idle")
	_cyl(root, 0.035, 1.9, _dark_wood, Vector3(-0.45, 0.95, 0.15), Vector3(0, 0, 6), 0.03) # walking staff
	var knot := _mat(Color(0.75, 0.9, 1.0), 0.3, Color(0.5, 0.8, 1.0), 1.5)
	var orb := SphereMesh.new()
	orb.radius = 0.07
	orb.height = 0.14
	_mi(root, orb, knot, Vector3(-0.55, 1.92, 0.15))
	var talk := Interactable.make("話す：" + ELDER_NAME, 2.6, func():
		if elder.anim.has_animation("Idle_Talking"):
			elder.anim.play("Idle_Talking", 0.3)
			get_tree().create_timer(4.0).timeout.connect(func(): elder.anim.play("Idle", 0.4))
		elder_talked.emit())
	talk.position = Vector3(0, 1.0, 0)
	root.add_child(talk)

## 里の記録所: a roofed notice board where research is started and the chronicle is read.
func _record_office() -> void:
	var b := HistoryPieces.record_board()
	add_child(b)
	b.position = _ground(CENTER + RECORDS_AT)
	b.rotation.y = -PI * 0.5 # the front (+Z) faces the pillar
	var sign := Label3D.new()
	sign.text = "記録所"
	sign.font = UiFont.get_font()
	sign.font_size = 72
	sign.pixel_size = 0.004
	sign.modulate = Color(1.0, 0.9, 0.62)
	sign.position = Vector3(0, 2.55, 0.12)
	b.add_child(sign)
	var use := Interactable.make("記録所：研究・世界年代記", 2.4, func(): records_requested.emit())
	use.position = Vector3(0, 0.2, 1.0)
	b.add_child(use)

func records_position() -> Vector3:
	return _ground(CENTER + RECORDS_AT)

## The vane turns faster as the wind returns (0 = weak, 1 = fully restored).
func set_wind(k: float) -> void:
	_vane_speed = lerpf(0.25, 1.8, clampf(k, 0.0, 1.0))

## The realm marks held (0..3): that many small lights circle the pillar (no light sources).
func set_marks(n: int) -> void:
	if n == _marks or _marks_ring == null:
		return
	_marks = n
	for k in _marks_ring.get_children():
		k.queue_free()
	var cols := [Color(0.75, 0.92, 1.0), Color(0.45, 0.95, 0.95), Color(0.85, 0.78, 1.0)]
	for i in clampi(n, 0, 3):
		var a := TAU * i / 3.0
		var m := StandardMaterial3D.new()
		m.albedo_color = cols[i]
		m.emission_enabled = true
		m.emission = cols[i]
		m.emission_energy_multiplier = 3.0
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var orb := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.16
		sm.height = 0.32
		sm.radial_segments = 12
		sm.rings = 6
		orb.mesh = sm
		orb.material_override = m
		orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		orb.position = Vector3(cos(a) * 1.1, sin(i * 2.1) * 0.25, sin(a) * 1.1)
		_marks_ring.add_child(orb)

func marks_shown() -> int:
	return _marks_ring.get_child_count() if _marks_ring else 0

## Where the elder's horse waits when it is first given (beside the pillar square).
func horse_spot() -> Vector3:
	return _ground(CENTER + ELDER_AT + Vector3(3.0, 0, 1.5)) + Vector3.UP * 0.2

func elder_position() -> Vector3:
	return _ground(CENTER + ELDER_AT)

func _process(delta: float) -> void:
	if _vane:
		_vane.rotation.z += delta * _vane_speed
	if _marks_ring and _marks > 0:
		_marks_ring.rotation.y += delta * 0.7
