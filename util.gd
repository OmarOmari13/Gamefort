class_name Util

static func mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 1.0
	return m

static func box(s: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = s
	return b

# Cartoon part with a dark outline (inverted-hull trick).
static func part(parent: Node, mesh: Mesh, c: Color, pos := Vector3.ZERO, outline := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat(c)
	mi.position = pos
	parent.add_child(mi)
	if outline:
		var o := MeshInstance3D.new()
		o.mesh = mesh
		var om := StandardMaterial3D.new()
		om.albedo_color = Color(0.05, 0.04, 0.06)
		om.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		om.cull_mode = BaseMaterial3D.CULL_FRONT
		o.material_override = om
		o.scale = Vector3.ONE * 1.07
		mi.add_child(o)
	return mi
