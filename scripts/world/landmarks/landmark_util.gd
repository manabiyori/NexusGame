class_name LandmarkUtil
extends RefCounted
## Helpers for building landmark geometry with collision.

static func add_mesh(parent: Node3D, mesh: Mesh, xf: Transform3D, shape: Shape3D = null, mat: Material = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.transform = xf
	if mat:
		mi.material_override = mat
	parent.add_child(mi)
	if shape:
		var body := StaticBody3D.new()
		# Physics bodies must not be scaled (non-uniform scale breaks collision); shapes carry the size.
		body.transform = Transform3D(xf.basis.orthonormalized(), xf.origin)
		var cs := CollisionShape3D.new()
		cs.shape = shape
		body.add_child(cs)
		parent.add_child(body)
	return mi

static func stone_material() -> StandardMaterial3D:
	var m := VegetationMeshes.rock_material().duplicate() as StandardMaterial3D
	m.albedo_color = Color(1.25, 1.2, 1.08)
	return m

static func glow_light(parent: Node3D, pos: Vector3, color: Color, range_m: float, energy: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = color
	l.omni_range = range_m
	l.light_energy = energy
	l.shadow_enabled = false
	parent.add_child(l)
	return l
