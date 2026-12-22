class_name MonsterVisuals
extends RefCounted
## Builds each original species from simple shapes. Returns {root, parts: {name: Node3D}, tint: [materials]}.
## `tint` materials get an emission flash for windups and hits.
## 4-4: `traits` {"v": build (−1 small … +1 big), "m": used to people, "nushi": bool} change the
## colours (albedo only) and add or take away small decorations; {} gives the usual looks.

static func build(id: StringName, tier: int, traits := {}) -> Dictionary:
	var out: Dictionary
	match id:
		&"thornback":
			out = _thornback(tier, traits)
		&"sporelamp":
			out = _sporelamp(tier, traits)
		&"evemoth":
			out = _evemoth(tier)
		_:
			out = _build_other(id, tier, traits)
	if traits.get("nushi", false):
		out["parts"]["crown"] = _crown(out["root"], out["height"] + 0.35)
	return out

static func _build_other(id: StringName, tier: int, traits: Dictionary) -> Dictionary:
	match id:
		&"duskwing":
			return _duskwing(tier)
		&"shellcrab":
			return _shellcrab(tier)
		&"wisp":
			return _wisp(tier)
		&"cloudpuff":
			return _cloudpuff(tier)
		&"galewing":
			return _galewing(tier)
		&"isletortoise":
			return _isletortoise(tier)
		&"nameless":
			return _nameless(tier)
		&"gearwarden":
			return _gearwarden(tier)
		&"needlefin":
			return _needlefin(tier)
		&"lanternjaw":
			return _lanternjaw(tier)
		&"whorlshell":
			return _whorlshell(tier)
	return _mossling(tier, traits)

# --- 4-4 forms --------------------------------------------------------------------------------

static func _vv(traits: Dictionary) -> float:
	var v := clampf(float(traits.get("v", 0.0)), -1.0, 1.0)
	return maxf(v, 0.6) if traits.get("nushi", false) else v

## The usual colour moved toward the big / small colour by how big / small it is.
static func _form_col(c: Color, small: Color, big: Color, vv: float) -> Color:
	return c.lerp(big, vv) if vv > 0.0 else c.lerp(small, -vv)

static func _cheeks(parent: Node3D, pos: Vector3, traits: Dictionary) -> void:
	if float(traits.get("m", 0.0)) < EcoData.FORM_AT or traits.get("nushi", false):
		return
	var pink := _mat(Color(1.0, 0.7, 0.65), 0.6, Color(1.0, 0.55, 0.55), 0.3)
	for sx in [-1.0, 1.0]:
		_mesh(parent, _sphere(0.07, 8), pink, Vector3(sx * pos.x, pos.y, pos.z), Vector3(1.0, 0.75, 0.6))

## Three small golden orbs slowly circling over a 主's head (glowing material, no light).
static func _crown(root: Node3D, y: float) -> Node3D:
	var crown := Node3D.new()
	crown.position.y = y
	root.add_child(crown)
	var gold := _mat(Color(1.0, 0.82, 0.3), 0.3, Color(1.0, 0.75, 0.25), 1.1)
	for i in 3:
		var a := TAU * i / 3.0
		_mesh(crown, _sphere(0.08, 8), gold, Vector3(cos(a) * 0.32, 0.0, sin(a) * 0.32))
	return crown

static func _mat(c: Color, rough := 0.85, emit := Color(0, 0, 0), emit_e := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.emission_enabled = true
	m.emission = emit
	m.emission_energy_multiplier = emit_e
	return m

static func _mesh(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, scale := Vector3.ONE, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.scale = scale
	mi.rotation_degrees = rot
	parent.add_child(mi)
	return mi

static func _sphere(r: float, segs := 16) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = segs
	s.rings = segs / 2
	return s

static func _cyl(top: float, bottom: float, h: float, segs := 10) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = segs
	return c

## Tier darkens/saturates colors so stronger monsters read differently.
static func _tier_tint(c: Color, tier: int) -> Color:
	return c.lerp(Color(0.45, 0.12, 0.3), 0.12 * (tier - 1))

static func _eyes(parent: Node3D, y: float, z: float, sep: float, r: float, glow: Color) -> void:
	var eye := _mat(Color(0.02, 0.02, 0.02), 0.2, glow, 1.6)
	for sx in [-1.0, 1.0]:
		_mesh(parent, _sphere(r, 8), eye, Vector3(sx * sep, y, z))

static func _mossling(tier: int, traits := {}) -> Dictionary:
	var vv := _vv(traits)
	var root := Node3D.new()
	var body_pivot := Node3D.new()
	root.add_child(body_pivot)
	var moss := _mat(_form_col(_tier_tint(Color(0.3, 0.52, 0.2), tier), Color(0.38, 0.50, 0.45), Color(0.18, 0.42, 0.16), vv), 0.95)
	var moss_dark := _mat(_form_col(_tier_tint(Color(0.2, 0.36, 0.14), tier), Color(0.28, 0.38, 0.34), Color(0.1, 0.28, 0.09), vv), 0.95)
	var body := _mesh(body_pivot, _sphere(0.45), moss, Vector3(0, 0.45, 0), Vector3(1, 0.88, 1))
	var tufts := 4 if vv <= -EcoData.FORM_AT else 7
	for i in tufts:
		var a := TAU * i / tufts
		_mesh(body_pivot, _sphere(0.14, 8), moss_dark, Vector3(cos(a) * 0.36, 0.55 + sin(a * 2.0) * 0.12, sin(a) * 0.36))
	if vv >= EcoData.FORM_AT:
		for i in 3: # thicker moss low on the sides
			var a := TAU * i / 3.0 + 0.5
			_mesh(body_pivot, _sphere(0.12, 8), moss_dark, Vector3(cos(a) * 0.42, 0.28, sin(a) * 0.42))
		var petal := _mat(Color(0.97, 0.92, 0.62), 0.5, Color(0.95, 0.9, 0.6), 0.35)
		for f in [Vector3(-0.14, 0.9, 0.2), Vector3(0.24, 0.84, 0.12), Vector3(0.04, 0.9, -0.16)]:
			_mesh(body_pivot, _sphere(0.1, 8), petal, f, Vector3(1.0, 0.7, 1.0))
	_cheeks(body_pivot, Vector3(0.22, 0.48, -0.38), traits)
	var leaf := _mat(Color(0.45, 0.68, 0.25), 0.7)
	_mesh(body_pivot, _sphere(0.18, 8), leaf, Vector3(-0.2, 0.9, 0.05), Vector3(0.5, 1.4, 0.25), Vector3(0, 0, 25))
	_mesh(body_pivot, _sphere(0.18, 8), leaf, Vector3(0.2, 0.9, 0.05), Vector3(0.5, 1.4, 0.25), Vector3(0, 0, -25))
	_eyes(body_pivot, 0.55, -0.38, 0.14, 0.07, Color(0.9, 1.0, 0.6))
	return {"root": root, "parts": {"body": body_pivot}, "tint": [moss, moss_dark], "height": 1.0, "radius": 0.45}

static func _thornback(tier: int, traits := {}) -> Dictionary:
	var vv := _vv(traits)
	var big := vv >= EcoData.FORM_AT
	var root := Node3D.new()
	var body_pivot := Node3D.new()
	root.add_child(body_pivot)
	var hide := _mat(_form_col(_tier_tint(Color(0.3, 0.2, 0.14), tier), Color(0.42, 0.32, 0.20), Color(0.20, 0.13, 0.10), vv), 0.9)
	var belly := _mat(_form_col(_tier_tint(Color(0.42, 0.32, 0.22), tier), Color(0.52, 0.42, 0.30), Color(0.30, 0.22, 0.16), vv), 0.9)
	var bone := _mat(Color(0.86, 0.8, 0.66), 0.5)
	_mesh(body_pivot, _sphere(0.5), hide, Vector3(0, 0.75, 0.1), Vector3(1.0, 0.95, 1.7))
	_mesh(body_pivot, _sphere(0.38), belly, Vector3(0, 0.6, 0.15), Vector3(0.95, 0.7, 1.5))
	var head := Node3D.new()
	head.position = Vector3(0, 0.75, -0.75)
	body_pivot.add_child(head)
	_mesh(head, _sphere(0.32), hide, Vector3(0, 0, -0.1), Vector3(0.9, 0.85, 1.25))
	_mesh(head, _cyl(0.12, 0.16, 0.22), belly, Vector3(0, -0.08, -0.45), Vector3.ONE, Vector3(90, 0, 0))
	for sx in [-1.0, 1.0]:
		_mesh(head, _cyl(0.0, 0.04, 0.3, 6), bone, Vector3(sx * 0.15, -0.08, -0.45), Vector3.ONE * (1.5 if big else 1.0), Vector3(-60, 0, sx * 20))
	_eyes(head, 0.08, -0.32, 0.16, 0.045, Color(1.0, 0.45, 0.2))
	_cheeks(head, Vector3(0.20, -0.02, -0.30), traits)
	var spikes := 10 if big else (5 if vv <= -EcoData.FORM_AT else 7)
	for i in spikes:
		var z := -0.45 + i * 0.96 / (spikes - 1)
		var h := (0.35 + 0.15 * sin(PI * i / (spikes - 1))) * (1.4 if big else 1.0)
		_mesh(body_pivot, _cyl(0.0, 0.06, h, 6), bone, Vector3(0, 1.18 + h * 0.4, z), Vector3.ONE, Vector3(18, 0, 0))
	var legs := []
	for lp in [Vector3(-0.28, 0.3, -0.45), Vector3(0.28, 0.3, -0.45), Vector3(-0.28, 0.3, 0.6), Vector3(0.28, 0.3, 0.6)]:
		var leg := Node3D.new()
		leg.position = lp + Vector3(0, 0.25, 0)
		root.add_child(leg)
		_mesh(leg, _cyl(0.08, 0.06, 0.55), hide, Vector3(0, -0.27, 0))
		legs.append(leg)
	return {"root": root, "parts": {"body": body_pivot, "head": head, "legs": legs}, "tint": [hide, belly], "height": 1.5, "radius": 0.7}

static func _sporelamp(tier: int, traits := {}) -> Dictionary:
	var vv := _vv(traits)
	var root := Node3D.new()
	var body_pivot := Node3D.new()
	root.add_child(body_pivot)
	var stalk := _mat(_tier_tint(Color(0.75, 0.72, 0.6), tier), 0.8)
	var cap := _mat(_form_col(_tier_tint(Color(0.35, 0.22, 0.45), tier), Color(0.50, 0.40, 0.60), Color(0.20, 0.15, 0.50), vv), 0.6, Color(0.2, 0.6, 0.9), 0.5)
	var spot := _mat(Color(0.6, 1.0, 0.9), 0.3, Color(0.4, 1.0, 0.85), 3.0)
	_mesh(body_pivot, _cyl(0.14, 0.22, 1.1), stalk, Vector3(0, 0.55, 0))
	var head := Node3D.new()
	head.position = Vector3(0, 1.15, 0)
	body_pivot.add_child(head)
	_mesh(head, _sphere(0.6, 18), cap, Vector3(0, 0.05, 0), Vector3(1, 0.55, 1))
	var spots := 12 if vv >= EcoData.FORM_AT else (6 if vv <= -EcoData.FORM_AT else 9)
	for i in spots:
		var a := TAU * i / spots
		_mesh(head, _sphere(0.07, 6), spot, Vector3(cos(a) * 0.42, 0.2, sin(a) * 0.42))
	_mesh(head, _sphere(0.11, 8), spot, Vector3(0, 0.34, 0))
	_eyes(body_pivot, 0.85, -0.18, 0.08, 0.05, Color(0.5, 1.0, 0.9))
	_cheeks(body_pivot, Vector3(0.14, 0.78, -0.17), traits)
	for i in 5:
		var a := TAU * i / 5.0
		_mesh(body_pivot, _cyl(0.02, 0.06, 0.5, 6), stalk, Vector3(cos(a) * 0.25, 0.1, sin(a) * 0.25), Vector3.ONE, Vector3(sin(a) * 50, 0, -cos(a) * 50))
	var light := OmniLight3D.new()
	light.light_color = Color(0.45, 1.0, 0.85)
	light.light_energy = 0.8
	light.omni_range = 4.0
	light.shadow_enabled = false
	light.position = Vector3(0, 1.3, 0)
	body_pivot.add_child(light)
	return {"root": root, "parts": {"body": body_pivot, "head": head, "light": light}, "tint": [cap, stalk], "height": 1.6, "radius": 0.5,
		"light_mult": 1.2 if vv >= EcoData.FORM_AT else 1.0}

## 宵蛾 (4-4) — a pale night moth that comes to the lights of the 胞子灯. Its wings glow softly
## (their own material, so the windup flash does not touch them); no light of its own.
static func _evemoth(tier: int) -> Dictionary:
	var root := Node3D.new()
	var body := Node3D.new()
	body.position.y = 1.5
	root.add_child(body)
	var fur := _mat(_tier_tint(Color(0.35, 0.3, 0.25), tier), 0.9)
	var wing := _mat(Color(0.92, 0.88, 0.62), 0.6, Color(0.9, 0.8, 0.3), 0.8)
	wing.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mesh(body, _sphere(0.16, 10), fur, Vector3.ZERO, Vector3(0.8, 0.8, 1.4))
	_mesh(body, _sphere(0.1, 8), fur, Vector3(0, 0.04, -0.26))
	for sx in [-1.0, 1.0]:
		_mesh(body, _cyl(0.005, 0.012, 0.3, 4), fur, Vector3(sx * 0.06, 0.18, -0.36), Vector3.ONE, Vector3(-35, 0, -sx * 20))
	_eyes(body, 0.06, -0.34, 0.05, 0.03, Color(1.0, 0.85, 0.4))
	var wings := []
	for sx in [-1.0, 1.0]:
		var w := Node3D.new()
		w.position = Vector3(sx * 0.08, 0.02, 0)
		body.add_child(w)
		_mesh(w, _sphere(0.45, 12), wing, Vector3(sx * 0.42, 0, 0.02), Vector3(1.0, 0.04, 0.8))
		wings.append(w)
	return {"root": root, "parts": {"body": body, "wing_l": wings[0], "wing_r": wings[1]}, "tint": [fur], "height": 1.6, "radius": 0.35}

## 影羽 — a dark, sharp-winged flier that dives at intruders.
static func _duskwing(tier: int) -> Dictionary:
	var root := Node3D.new()
	var body := Node3D.new()
	body.position.y = 1.4
	root.add_child(body)
	var fur := _mat(_tier_tint(Color(0.16, 0.14, 0.2), tier), 0.9)
	var membrane := _mat(_tier_tint(Color(0.28, 0.2, 0.34), tier), 0.7)
	membrane.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mesh(body, _sphere(0.3), fur, Vector3.ZERO, Vector3(0.9, 0.85, 1.3))
	_mesh(body, _sphere(0.2, 10), fur, Vector3(0, 0.12, -0.32))
	for sx in [-1.0, 1.0]:
		_mesh(body, _cyl(0.0, 0.07, 0.22, 6), fur, Vector3(sx * 0.1, 0.32, -0.3), Vector3.ONE, Vector3(0, 0, -sx * 15))
	_eyes(body, 0.16, -0.48, 0.08, 0.04, Color(1.0, 0.3, 0.5))
	var wings := []
	for sx in [-1.0, 1.0]:
		var w := Node3D.new()
		w.position = Vector3(sx * 0.2, 0.05, 0)
		body.add_child(w)
		var q := PrismMesh.new()
		q.size = Vector3(1.1, 0.7, 0.02)
		q.left_to_right = 0.0 if sx > 0 else 1.0
		_mesh(w, q, membrane, Vector3(sx * 0.6, 0, 0.05), Vector3.ONE, Vector3(90, 0, 0))
		wings.append(w)
	return {"root": root, "parts": {"body": body, "wing_l": wings[0], "wing_r": wings[1]}, "tint": [fur, membrane], "height": 1.8, "radius": 0.5}

## 岩殻蟹 — a crab whose shell is a slab of living rock.
static func _shellcrab(tier: int) -> Dictionary:
	var root := Node3D.new()
	var body := Node3D.new()
	root.add_child(body)
	var shell := _mat(_tier_tint(Color(0.46, 0.43, 0.4), tier), 0.95)
	var flesh := _mat(_tier_tint(Color(0.62, 0.32, 0.22), tier), 0.7)
	var moss := _mat(Color(0.3, 0.45, 0.22), 0.95)
	_mesh(body, _sphere(0.6, 12), shell, Vector3(0, 0.6, 0), Vector3(1.5, 0.6, 1.2))
	for i in 5:
		var a := TAU * i / 5.0
		_mesh(body, _sphere(0.2, 6), shell, Vector3(cos(a) * 0.45, 0.88, sin(a) * 0.35), Vector3(1.2, 0.7, 1.0))
	_mesh(body, _sphere(0.16, 8), moss, Vector3(0.2, 0.98, 0.1), Vector3(1.6, 0.4, 1.2))
	_eyes(body, 0.78, -0.62, 0.16, 0.06, Color(1.0, 0.8, 0.3))
	var claws := []
	for sx in [-1.0, 1.0]:
		var c := Node3D.new()
		c.position = Vector3(sx * 0.7, 0.55, -0.5)
		body.add_child(c)
		_mesh(c, _cyl(0.08, 0.1, 0.45, 8), flesh, Vector3(0, 0, -0.2), Vector3.ONE, Vector3(90, 0, 0))
		_mesh(c, _sphere(0.22, 10), flesh, Vector3(0, 0.02, -0.5), Vector3(0.8, 0.7, 1.3))
		_mesh(c, _cyl(0.0, 0.07, 0.3, 6), shell, Vector3(0, 0.1, -0.78), Vector3.ONE, Vector3(-80, 0, 0))
		claws.append(c)
	var legs := []
	for sx in [-1.0, 1.0]:
		for k in 3:
			var l := Node3D.new()
			l.position = Vector3(sx * 0.75, 0.5, -0.15 + k * 0.3)
			root.add_child(l)
			_mesh(l, _cyl(0.04, 0.05, 0.7, 6), flesh, Vector3(sx * 0.25, -0.2, 0), Vector3.ONE, Vector3(0, 0, sx * 55))
			legs.append(l)
	return {"root": root, "parts": {"body": body, "claws": claws, "legs": legs}, "tint": [shell, flesh], "height": 1.1, "radius": 0.75}

## 鬼火 — a cold floating flame that spits sparks from afar.
static func _wisp(tier: int) -> Dictionary:
	var root := Node3D.new()
	var body := Node3D.new()
	body.position.y = 1.1
	root.add_child(body)
	var core := _mat(Color(0.75, 0.9, 1.0), 0.2, Color(0.5, 0.8, 1.0), 4.0)
	var halo := _mat(_tier_tint(Color(0.3, 0.55, 1.0, 0.45), tier), 0.2, Color(0.3, 0.55, 1.0), 2.0)
	halo.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mesh(body, _sphere(0.22, 12), core, Vector3.ZERO)
	_mesh(body, _sphere(0.42, 14), halo, Vector3(0, 0.08, 0), Vector3(1, 1.3, 1))
	_mesh(body, _cyl(0.0, 0.25, 0.6, 10), halo, Vector3(0, 0.5, 0))
	_eyes(body, 0.05, -0.2, 0.08, 0.045, Color(0.1, 0.2, 0.6))
	var light := OmniLight3D.new()
	light.light_color = Color(0.5, 0.75, 1.0)
	light.light_energy = 1.4
	light.omni_range = 5.0
	light.shadow_enabled = false
	body.add_child(light)
	return {"root": root, "parts": {"body": body, "light": light}, "tint": [halo], "height": 1.6, "radius": 0.45}

# --- 4-5 浮遊大陸 ------------------------------------------------------------------------------

## 雲綿 — a drifting puff of cloud with a sky-blue heart; bumps into intruders.
static func _cloudpuff(tier: int) -> Dictionary:
	var root := Node3D.new()
	var body := Node3D.new()
	body.position.y = 1.0
	root.add_child(body)
	var fluff := _mat(_tier_tint(Color(0.96, 0.97, 1.0), tier).lerp(Color(0.96, 0.97, 1.0), 0.6), 1.0)
	var heart := _mat(Color(0.55, 0.85, 1.0), 0.3, Color(0.45, 0.8, 1.0), 2.2)
	_mesh(body, _sphere(0.42, 14), fluff, Vector3(0, 0, 0))
	_mesh(body, _sphere(0.34, 12), fluff, Vector3(0.3, 0.12, 0.08))
	_mesh(body, _sphere(0.30, 12), fluff, Vector3(-0.28, 0.08, 0.1))
	_mesh(body, _sphere(0.14, 10), heart, Vector3(0, 0.02, -0.26))
	_eyes(body, 0.12, -0.38, 0.12, 0.045, Color(0.1, 0.15, 0.3))
	for i in 4: # little tufts underneath
		var a := TAU * i / 4.0 + 0.4
		_mesh(body, _sphere(0.1, 8), fluff, Vector3(cos(a) * 0.22, -0.36, sin(a) * 0.22), Vector3(1, 1.4, 1))
	return {"root": root, "parts": {"body": body, "heart": heart}, "tint": [fluff], "height": 1.1, "radius": 0.5}

## 嵐羽 — a slate-blue hawk that keeps watch between the islands and dives at speed.
static func _galewing(tier: int) -> Dictionary:
	var root := Node3D.new()
	var body := Node3D.new()
	body.position.y = 1.6
	root.add_child(body)
	var plume := _mat(_tier_tint(Color(0.35, 0.42, 0.6), tier), 0.8)
	var white := _mat(Color(0.94, 0.96, 1.0), 0.8)
	var tip := _mat(Color(0.45, 0.7, 1.0), 0.6, Color(0.3, 0.6, 1.0), 0.6)
	var beak := _mat(Color(0.95, 0.85, 0.5), 0.4)
	_mesh(body, _sphere(0.3, 12), plume, Vector3.ZERO, Vector3(0.8, 0.8, 1.5))
	_mesh(body, _sphere(0.18, 10), plume, Vector3(0, 0.12, -0.42))
	_mesh(body, _cyl(0.0, 0.06, 0.22, 6), beak, Vector3(0, 0.08, -0.64), Vector3.ONE, Vector3(-90, 0, 0))
	_eyes(body, 0.17, -0.55, 0.08, 0.035, Color(1.0, 0.85, 0.3))
	for i in 3: # tail
		_mesh(body, BoxMesh.new(), white, Vector3((i - 1) * 0.08, 0.02, 0.55), Vector3(0.1, 0.02, 0.4), Vector3(0, (i - 1) * 15, 0))
	var wings := []
	for sx in [-1.0, 1.0]:
		var w := Node3D.new()
		w.position = Vector3(sx * 0.18, 0.08, 0)
		body.add_child(w)
		for k in 3:
			var span := 0.75 - k * 0.15
			_mesh(w, BoxMesh.new(), white if k == 0 else plume, Vector3(sx * span * 0.5, -k * 0.01, -0.1 + k * 0.16), Vector3(span, 0.03, 0.2))
		_mesh(w, BoxMesh.new(), tip, Vector3(sx * 0.82, 0.0, -0.05), Vector3(0.18, 0.03, 0.16))
		wings.append(w)
	return {"root": root, "parts": {"body": body, "wing_l": wings[0], "wing_r": wings[1]}, "tint": [plume, white], "height": 1.8, "radius": 0.45}

## 島亀 — a slow tortoise with sky crystals growing from its shell; fires blades of wind.
static func _isletortoise(tier: int) -> Dictionary:
	var root := Node3D.new()
	var body := Node3D.new()
	root.add_child(body)
	var shell := _mat(_tier_tint(Color(0.62, 0.6, 0.5), tier), 0.9)
	var plate := _mat(_tier_tint(Color(0.38, 0.36, 0.3), tier), 0.9)
	var skin := _mat(Color(0.55, 0.62, 0.55), 0.85)
	var crystal_m := _mat(Color(0.7, 0.9, 1.0, 0.9), 0.1, Color(0.5, 0.85, 1.0), 1.4)
	crystal_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mesh(body, _sphere(0.75, 14), shell, Vector3(0, 0.6, 0), Vector3(1.2, 0.7, 1.4))
	for i in 6:
		var a := TAU * i / 6.0
		_mesh(body, BoxMesh.new(), plate, Vector3(cos(a) * 0.5, 0.95, sin(a) * 0.58), Vector3(0.36, 0.08, 0.36), Vector3(0, rad_to_deg(-a), 0))
	var crystal := Node3D.new()
	crystal.position = Vector3(0, 1.05, 0.05)
	body.add_child(crystal)
	for i in 3:
		var pm := PrismMesh.new()
		pm.size = Vector3(0.16, 0.55 - i * 0.1, 0.16)
		_mesh(crystal, pm, crystal_m, Vector3((i - 1) * 0.22, 0.25, (i % 2) * 0.12), Vector3.ONE, Vector3(0, 0, (i - 1) * -14))
	var head := Node3D.new()
	head.position = Vector3(0, 0.55, -0.95)
	body.add_child(head)
	_mesh(head, _cyl(0.12, 0.14, 0.35, 8), skin, Vector3(0, 0, 0.12), Vector3.ONE, Vector3(-70, 0, 0))
	_mesh(head, _sphere(0.22, 10), skin, Vector3(0, 0.06, -0.12))
	_eyes(head, 0.12, -0.3, 0.1, 0.04, Color(0.6, 0.9, 1.0))
	var legs := []
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var l := Node3D.new()
			l.position = Vector3(sx * 0.6, 0.4, sz * 0.55)
			root.add_child(l)
			_mesh(l, _cyl(0.13, 0.16, 0.4, 8), skin, Vector3(0, -0.2, 0))
			legs.append(l)
	return {"root": root, "parts": {"body": body, "head": head, "legs": legs, "crystal": crystal, "crystal_mat": crystal_m},
		"tint": [shell, skin], "height": 1.4, "radius": 0.8}

# --- 4-6 忘却都市 --------------------------------------------------------------------------------

## 名なしの影 — a dweller whose name was forgotten: a long narrowing robe, a white mask with no face
## but two thin slits, strips of cloth that flutter; no feet, it floats a little over the stones.
static func _nameless(tier: int) -> Dictionary:
	var root := Node3D.new()
	var body := Node3D.new()
	body.position.y = 0.3
	root.add_child(body)
	var robe := _mat(_tier_tint(Color(0.3, 0.3, 0.4), tier), 0.95)
	var robe_dark := _mat(Color(0.18, 0.18, 0.26), 0.95)
	var mask := _mat(Color(0.95, 0.95, 0.98), 0.35, Color(0.75, 0.85, 1.0), 0.5)
	var slit := _mat(Color(0.05, 0.05, 0.08), 0.5, Color(0.6, 0.8, 1.0), 1.2)
	_mesh(body, _cyl(0.22, 0.5, 1.35, 12), robe, Vector3(0, 0.68, 0))
	_mesh(body, _cyl(0.12, 0.24, 0.3, 10), robe_dark, Vector3(0, 1.48, 0)) # the collar
	_mesh(body, _cyl(0.0, 0.36, 0.55, 10), robe, Vector3(0, 1.95, 0.04)) # the hood
	var face := Node3D.new()
	face.position = Vector3(0, 1.72, -0.12)
	body.add_child(face)
	_mesh(face, _sphere(0.2, 12), mask, Vector3.ZERO, Vector3(0.9, 1.1, 0.7))
	for sx in [-1.0, 1.0]:
		_mesh(face, BoxMesh.new(), slit, Vector3(sx * 0.07, 0.03, -0.13), Vector3(0.09, 0.015, 0.02))
	var cloth := Node3D.new()
	cloth.position = Vector3(0, 0.25, 0)
	body.add_child(cloth)
	var strips := []
	for i in 6:
		var a := TAU * i / 6.0 + 0.3
		var s := Node3D.new()
		s.position = Vector3(cos(a) * 0.42, 0.1, sin(a) * 0.42)
		s.rotation.y = -a
		cloth.add_child(s)
		var m := _mesh(s, BoxMesh.new(), robe_dark, Vector3(0, -0.22, 0), Vector3(0.18, 0.5, 0.02))
		m.position.x = 0.02
		strips.append(s)
	return {"root": root, "parts": {"body": body, "cloth": cloth, "strips": strips, "mask": mask}, "tint": [robe, mask],
		"height": 2.0, "radius": 0.5}

## 歯車番 — an old keeper of stone and brass: a block of a body edged in brass, round arms and legs,
## a toothed wheel turning on its back and one reddish eye.
static func _gearwarden(tier: int) -> Dictionary:
	var root := Node3D.new()
	var body := Node3D.new()
	root.add_child(body)
	var stone := _mat(_tier_tint(Color(0.45, 0.45, 0.5), tier), 0.9)
	var brass := _mat(Color(0.75, 0.6, 0.3), 0.35)
	brass.metallic = 0.6
	var eye := _mat(Color(0.3, 0.05, 0.02), 0.3, Color(1.0, 0.35, 0.2), 2.2)
	_mesh(body, BoxMesh.new(), stone, Vector3(0, 1.45, 0), Vector3(1.2, 1.1, 0.8))
	for y in [0.92, 1.98]:
		_mesh(body, BoxMesh.new(), brass, Vector3(0, y, 0), Vector3(1.26, 0.08, 0.86))
	_mesh(body, BoxMesh.new(), stone, Vector3(0, 2.15, -0.05), Vector3(0.6, 0.38, 0.55)) # the head
	_mesh(body, _sphere(0.09, 8), eye, Vector3(0, 2.17, -0.33))
	var arms := []
	for sx in [-1.0, 1.0]:
		var a := Node3D.new()
		a.position = Vector3(sx * 0.72, 1.85, 0)
		body.add_child(a)
		_mesh(a, _cyl(0.14, 0.16, 1.0, 8), stone, Vector3(0, -0.5, 0))
		_mesh(a, _sphere(0.2, 8), brass, Vector3(0, -1.02, 0))
		arms.append(a)
	var legs := []
	for sx in [-1.0, 1.0]:
		var l := Node3D.new()
		l.position = Vector3(sx * 0.35, 0.9, 0)
		root.add_child(l)
		_mesh(l, _cyl(0.17, 0.2, 0.85, 8), stone, Vector3(0, -0.45, 0))
		_mesh(l, BoxMesh.new(), brass, Vector3(0, -0.86, -0.06), Vector3(0.36, 0.1, 0.5))
		legs.append(l)
	var gear := Node3D.new()
	gear.position = Vector3(0, 1.55, 0.5)
	body.add_child(gear)
	_mesh(gear, _cyl(0.55, 0.55, 0.1, 18), brass, Vector3.ZERO, Vector3.ONE, Vector3(90, 0, 0))
	_mesh(gear, _cyl(0.16, 0.16, 0.16, 8), stone, Vector3.ZERO, Vector3.ONE, Vector3(90, 0, 0))
	for i in 12:
		var a2 := TAU * i / 12.0
		_mesh(gear, BoxMesh.new(), brass, Vector3(cos(a2) * 0.62, sin(a2) * 0.62, 0), Vector3(0.14, 0.14, 0.1), Vector3(0, 0, rad_to_deg(a2)))
	return {"root": root, "parts": {"body": body, "arm_l": arms[0], "arm_r": arms[1], "legs": legs, "gear": gear, "eye": eye},
		"tint": [stone], "height": 2.4, "radius": 0.8}

# --- 4-7 深海領域 --------------------------------------------------------------------------------

## 潮針魚 — a thin silver fish with a needle for a nose, fins like blades and a small pale-yellow
## eye. They come in threes and dart in all at once.
static func _needlefin(tier: int) -> Dictionary:
	var root := Node3D.new()
	var body := Node3D.new()
	body.position.y = 0.4
	root.add_child(body)
	var silver := _mat(_tier_tint(Color(0.7, 0.8, 0.9), tier), 0.25)
	silver.metallic = 0.55
	var back := _mat(_tier_tint(Color(0.32, 0.42, 0.58), tier), 0.4)
	var fin := _mat(Color(0.75, 0.88, 1.0, 0.75), 0.3, Color(0.35, 0.65, 0.95), 0.4)
	fin.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mesh(body, _sphere(0.22, 14), silver, Vector3.ZERO, Vector3(1.0, 1.0, 2.6))
	_mesh(body, _sphere(0.2, 12), back, Vector3(0, 0.06, 0.05), Vector3(0.8, 0.7, 2.3))
	_mesh(body, _cyl(0.0, 0.05, 0.55, 6), silver, Vector3(0, 0.0, -0.78), Vector3.ONE, Vector3(-90, 0, 0)) # the needle
	var dorsal := PrismMesh.new()
	dorsal.size = Vector3(0.04, 0.3, 0.5)
	_mesh(body, dorsal, fin, Vector3(0, 0.3, 0.05))
	for sx in [-1.0, 1.0]:
		_mesh(body, BoxMesh.new(), fin, Vector3(sx * 0.2, -0.08, -0.12), Vector3(0.22, 0.02, 0.12), Vector3(0, 0, sx * -25))
	_eyes(body, 0.06, -0.38, 0.13, 0.04, Color(1.0, 0.92, 0.55))
	var tail := Node3D.new()
	tail.position = Vector3(0, 0, 0.55)
	body.add_child(tail)
	_mesh(tail, _sphere(0.18, 10), fin, Vector3(0, 0, 0.16), Vector3(0.15, 1.3, 1.0))
	return {"root": root, "parts": {"body": body, "tail": tail}, "tint": [silver, back], "height": 0.8, "radius": 0.35}

## 灯もらい — a dark, big-headed fish of the deep: a wide mouth lined with glassy teeth and a rod
## curving over its head with a glowing bait (emission only, no light). The bait goes out when it falls.
static func _lanternjaw(tier: int) -> Dictionary:
	var root := Node3D.new()
	var body := Node3D.new()
	body.position.y = 0.7
	root.add_child(body)
	var skin := _mat(_tier_tint(Color(0.15, 0.17, 0.25), tier), 0.7)
	var belly := _mat(Color(0.28, 0.3, 0.4), 0.8)
	var tooth := _mat(Color(0.9, 0.95, 1.0), 0.15, Color(0.5, 0.7, 0.8), 0.3)
	var bait := _mat(Color(0.6, 1.0, 0.9), 0.2, Color(0.6, 1.0, 0.9), 2.5)
	_mesh(body, _sphere(0.55, 16), skin, Vector3.ZERO, Vector3(1.2, 1.0, 1.3))
	_mesh(body, _sphere(0.4, 12), skin, Vector3(0, 0.02, 0.62), Vector3(0.8, 0.8, 1.2)) # the back half
	var jaw := Node3D.new()
	jaw.position = Vector3(0, -0.18, -0.35)
	body.add_child(jaw)
	_mesh(jaw, _sphere(0.5, 14), belly, Vector3(0, -0.08, -0.15), Vector3(1.15, 0.38, 0.95))
	for i in 8:
		var a := lerpf(-1.1, 1.1, i / 7.0)
		var pm := PrismMesh.new()
		pm.size = Vector3(0.08, 0.2, 0.06)
		_mesh(jaw, pm, tooth, Vector3(sin(a) * 0.48, 0.1, -0.15 - cos(a) * 0.42))
	for i in 6: # the upper teeth
		var a2 := lerpf(-0.9, 0.9, i / 5.0)
		var pm2 := PrismMesh.new()
		pm2.size = Vector3(0.07, 0.16, 0.05)
		_mesh(body, pm2, tooth, Vector3(sin(a2) * 0.5, -0.2, -0.55 - cos(a2) * 0.18), Vector3.ONE, Vector3(180, 0, 0))
	var lure := Node3D.new()
	lure.position = Vector3(0, 0.5, -0.2)
	body.add_child(lure)
	var rod := _mat(Color(0.2, 0.22, 0.3), 0.6)
	var at := Vector3.ZERO
	for k in 4: # a curving rod, each piece bending forward a little more
		var ang := deg_to_rad(15.0 + k * 22.0)
		var dir := Vector3(0, cos(ang), -sin(ang))
		_mesh(lure, _cyl(0.025, 0.035, 0.28, 6), rod, at + dir * 0.14, Vector3.ONE, Vector3(-rad_to_deg(ang), 0, 0))
		at += dir * 0.28
	_mesh(lure, _sphere(0.1, 10), bait, at + Vector3(0, -0.05, -0.02))
	_eyes(body, 0.22, -0.55, 0.26, 0.06, Color(0.7, 0.9, 0.6))
	var tail := Node3D.new()
	tail.position = Vector3(0, 0, 1.1)
	body.add_child(tail)
	_mesh(tail, _sphere(0.3, 10), skin, Vector3(0, 0, 0.2), Vector3(0.15, 1.2, 1.0))
	return {"root": root, "parts": {"body": body, "jaw": jaw, "lure": lure, "bait": bait, "tail": tail}, "tint": [skin, belly],
		"height": 1.4, "radius": 0.7}

## 渦殻 — a shell creature of the sea floor: a spiral of five pearly whorls on a soft blue body,
## two eye stalks; the mouth of its shell glows blue just before it spits a bubble.
static func _whorlshell(tier: int) -> Dictionary:
	var root := Node3D.new()
	var body := Node3D.new()
	root.add_child(body)
	var soft := _mat(_tier_tint(Color(0.4, 0.45, 0.6), tier), 0.6)
	var pearl := _mat(_tier_tint(Color(0.78, 0.68, 0.72), tier), 0.25)
	pearl.metallic = 0.25
	var mouth := _mat(Color(0.1, 0.2, 0.3), 0.3, Color(0.4, 0.85, 1.0), 0.3)
	_mesh(body, _sphere(0.5, 14), soft, Vector3(0, 0.22, 0), Vector3(1.3, 0.45, 1.6))
	var shell := Node3D.new()
	shell.position = Vector3(0, 0.75, 0.1)
	body.add_child(shell)
	for i in 5: # the whorls: each smaller, turning round the shell's axis and rising
		var a := i * 1.35
		var r := 0.48 - i * 0.075
		_mesh(shell, _sphere(r, 14), pearl, Vector3(cos(a) * (0.22 - i * 0.03), i * 0.13, sin(a) * (0.22 - i * 0.03)), Vector3(1.0, 0.85, 1.0))
	_mesh(shell, TorusMesh.new(), mouth, Vector3(0, -0.05, -0.42), Vector3(0.3, 0.3, 0.3), Vector3(90, 0, 0))
	var eyes := Node3D.new()
	eyes.position = Vector3(0, 0.35, -0.55)
	body.add_child(eyes)
	var eye := _mat(Color(0.02, 0.02, 0.04), 0.2, Color(0.6, 0.95, 1.0), 1.6)
	for sx in [-1.0, 1.0]:
		_mesh(eyes, _cyl(0.035, 0.05, 0.4, 6), soft, Vector3(sx * 0.16, 0.2, 0), Vector3.ONE, Vector3(-15, 0, sx * -15))
		_mesh(eyes, _sphere(0.07, 8), eye, Vector3(sx * 0.21, 0.4, -0.05))
	return {"root": root, "parts": {"body": body, "shell": shell, "eyes": eyes, "mouth": mouth}, "tint": [soft, pearl],
		"height": 1.2, "radius": 0.8}
