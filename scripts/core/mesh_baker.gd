class_name MeshBaker
extends RefCounted
## Joins plain parts into one mesh with a surface per material: looks the same, far fewer draws.
## A plain part is a MeshInstance3D straight under `root` with a PrimitiveMesh, a material
## override, default shadows, no children and no meta (anything tagged or animated stays).

## `cache`/`key`: when given, the joined mesh is kept in `cache[key]` and reused (for things built
## the same every time, like building pieces).
static func bake(root: Node3D, cache = null, key = null) -> MeshInstance3D:
	var parts: Array[MeshInstance3D] = []
	for c in root.get_children():
		if c is MeshInstance3D and c.get_child_count() == 0 and c.get_meta_list().is_empty() \
				and c.mesh is PrimitiveMesh and c.material_override != null and c.visible \
				and c.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
			parts.append(c)
	if parts.size() < 2:
		return null
	var mesh: ArrayMesh = cache.get(key) if cache != null else null
	if mesh == null:
		var by_mat := {} # Material -> SurfaceTool
		var order: Array[Material] = []
		for mi in parts:
			var m: Material = mi.material_override
			if not by_mat.has(m):
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				by_mat[m] = st
				order.append(m)
			(by_mat[m] as SurfaceTool).append_from(mi.mesh, 0, mi.transform)
		mesh = ArrayMesh.new()
		for m in order:
			(by_mat[m] as SurfaceTool).commit(mesh)
			mesh.surface_set_material(mesh.get_surface_count() - 1, m)
		if cache != null:
			cache[key] = mesh
	for mi in parts:
		root.remove_child(mi)
		mi.free()
	var joined := MeshInstance3D.new()
	joined.name = "Baked"
	joined.mesh = mesh
	root.add_child(joined)
	return joined
