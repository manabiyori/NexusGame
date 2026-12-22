class_name WeaponVisual
extends RefCounted
## Builds the sword mesh held in the player's right hand, styled per weapon.

const LOOKS := {
	&"branch_blade": {"len": 0.55, "width": 0.05, "metal": Color(0.62, 0.6, 0.55), "grip": Color(0.35, 0.24, 0.14), "glow": Color(0, 0, 0)},
	&"iron_sword": {"len": 0.8, "width": 0.07, "metal": Color(0.72, 0.74, 0.78), "grip": Color(0.2, 0.14, 0.1), "glow": Color(0, 0, 0)},
	&"heartwood_sword": {"len": 0.9, "width": 0.075, "metal": Color(0.62, 0.5, 0.32), "grip": Color(0.15, 0.25, 0.12), "glow": Color(0.25, 0.45, 0.1)},
	&"rootfang_blade": {"len": 0.95, "width": 0.09, "metal": Color(0.86, 0.8, 0.64), "grip": Color(0.22, 0.15, 0.08), "glow": Color(0.2, 0.7, 0.15)},
	&"crystalwing_blade": {"len": 1.2, "width": 0.11, "metal": Color(0.85, 0.7, 1.0), "grip": Color(0.2, 0.12, 0.3), "glow": Color(0.8, 0.45, 1.8)},
	&"cloudcrane_blade": {"len": 1.3, "width": 0.1, "metal": Color(0.9, 0.95, 1.0), "grip": Color(0.3, 0.42, 0.6), "glow": Color(0.45, 0.8, 1.6)},
	&"galefeather_blade": {"len": 0.95, "width": 0.07, "metal": Color(0.75, 0.82, 0.95), "grip": Color(0.25, 0.3, 0.45), "glow": Color(0.2, 0.4, 0.8)},
	&"tidebone_sword": {"len": 1.05, "width": 0.08, "metal": Color(0.82, 0.92, 0.95), "grip": Color(0.25, 0.35, 0.42), "glow": Color(0.2, 0.55, 0.9)},
	&"mioakari_blade": {"len": 1.2, "width": 0.09, "metal": Color(0.7, 0.9, 1.0), "grip": Color(0.15, 0.22, 0.32), "glow": Color(0.35, 0.95, 1.6)},
	&"namegiver_blade": {"len": 1.25, "width": 0.1, "metal": Color(0.88, 0.86, 1.0), "grip": Color(0.35, 0.28, 0.12), "glow": Color(0.7, 0.85, 1.6)},
	&"weaver_needle": {"len": 1.15, "width": 0.06, "metal": Color(0.86, 0.74, 0.46), "grip": Color(0.3, 0.28, 0.4), "glow": Color(0.5, 0.5, 0.9)},
	&"storm_crystal_blade": {"len": 1.1, "width": 0.1, "metal": Color(0.55, 0.75, 1.0), "grip": Color(0.12, 0.12, 0.2), "glow": Color(0.3, 0.6, 1.6)},
}

static func make(id: StringName) -> Node3D:
	var look: Dictionary = LOOKS.get(id, LOOKS[&"branch_blade"])
	var root := Node3D.new()
	root.name = "Sword"
	var metal := StandardMaterial3D.new()
	metal.albedo_color = look["metal"]
	metal.metallic = 0.85
	metal.roughness = 0.28
	var glow: Color = look["glow"]
	if glow.get_luminance() > 0.0:
		metal.emission_enabled = true
		metal.emission = glow
		metal.emission_energy_multiplier = 1.2
	var grip_mat := StandardMaterial3D.new()
	grip_mat.albedo_color = look["grip"]
	grip_mat.roughness = 0.8
	var L: float = look["len"]
	var W: float = look["width"]
	_part(root, _box(Vector3(0.035, 0.16, 0.035)), grip_mat, Vector3(0, 0.0, 0))
	_part(root, _box(Vector3(0.2, 0.03, 0.05)), grip_mat, Vector3(0, 0.09, 0))
	_part(root, _box(Vector3(W, L, 0.018)), metal, Vector3(0, 0.1 + L * 0.5, 0))
	var tip := PrismMesh.new()
	tip.size = Vector3(W, W * 1.4, 0.018)
	_part(root, tip, metal, Vector3(0, 0.1 + L + W * 0.7, 0))
	return root

static func _box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b

static func _part(root: Node3D, mesh: Mesh, mat: Material, pos: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	root.add_child(mi)
