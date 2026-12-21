extends RefCounted
class_name FleetVisual

# Original procedural geometry in metres, -Z forward. Shared contact layout
# for the current spec chassis. Only the four wheels and wing flap move.
const RADIUS := FormulaGTVehicle.Wheel.RADIUS_M
const CARBON := Color(0.055, 0.065, 0.085)
const METAL := Color(0.51, 0.56, 0.61)

static func build(parent: Node3D, paint: Color, variant: int) -> Node3D:
	var root := Node3D.new()
	root.name = "FleetVisual"
	parent.add_child(root)
	var style := clampi(variant, 0, 3)
	var trim := Color("#ffc526") if style == 0 else Color("#edf6ff")
	var body := _batch()
	var width: float = [0.44, 0.36, 0.48, 0.40][style]
	var nose: float = [0.26, 0.20, 0.30, 0.24][style]
	var rake: float = [0.08, 0.13, 0.05, 0.11][style]
	_box(body, Vector3(1.62,0.06,2.22), Vector3(0,-0.36,0.05), CARBON)
	_box(body, Vector3(1.14,0.06,0.93), Vector3(0,-0.28,1.61), CARBON, -0.17)
	_box(body, Vector3(0.59,0.34,2.51), Vector3(0,-0.14,0.13), paint)
	_box(body, Vector3(nose,0.21,1.36), Vector3(0,-0.15,-1.66), paint, -rake)
	_box(body, Vector3(0.07,0.025,1.28), Vector3(0,-0.034,-1.66), trim, -rake)
	_box(body, Vector3(1.88,0.05,0.43), Vector3(0,-0.35,-2.13), CARBON, -0.12)
	_box(body, Vector3(1.51,0.07,0.3), Vector3(0,0.26,1.96), CARBON, -0.12)
	_box(body, Vector3(0.11,0.61,0.12), Vector3(0,-0.01,1.92), CARBON)
	_box(body, Vector3(0.32,0.36,1.15), Vector3(0,0.08,0.98), paint, 0.24)
	_box(body, Vector3(0.19,0.13,0.06), Vector3(0,0.28,0.38), CARBON)
	_box(body, Vector3(0.43,0.06,0.72), Vector3(0,0.045,-0.11), CARBON)
	_box(body, Vector3(0.25,0.17,0.24), Vector3(0,0.14,0.04), trim)
	_box(body, Vector3(0.24,0.065,0.04), Vector3(0,0.15,-0.09), CARBON)
	_box(body, Vector3(0.24,0.13,0.045), Vector3(0,0.11,-0.32), METAL)
	_box(body, Vector3(0.04,0.23,0.04), Vector3(0,0.14,-0.46), CARBON, 0.27)
	_box(body, Vector3(0.49,0.04,0.04), Vector3(0,0.25,-0.43), CARBON)
	for side: float in [-1.0, 1.0]:
		_box(body, Vector3(width,0.34,1.49), Vector3(side*0.49,-0.14,0.17), paint, rake)
		_box(body, Vector3(width*0.8,0.18,0.05), Vector3(side*0.49,-0.09,-0.58), CARBON)
		_box(body, Vector3(0.055,0.03,1.39), Vector3(side*0.59,0.038,0.17), trim, rake)
		_box(body, Vector3(0.04,0.04,0.72), Vector3(side*0.23,0.25,-0.08), CARBON)
		_box(body, Vector3(0.27,0.03,0.04), Vector3(side*0.37,0.075,-0.46), CARBON)
		_box(body, Vector3(0.13,0.07,0.08), Vector3(side*0.5,0.11,-0.46), trim)
		_box(body, Vector3(0.04,0.22,0.45), Vector3(side*0.92,-0.28,-2.13), paint)
		_box(body, Vector3(0.04,0.45,0.48), Vector3(side*0.74,0.25,1.96), paint)
		for axle: float in [-1.42, 1.42]:
			for h: float in [-0.24,-0.06]:
				_box(body, Vector3(0.78,0.035,0.05), Vector3(side*0.44,h,axle), METAL)
	_mesh(root, "Body", body.commit())
	var flap := Node3D.new()
	flap.name = "RearFlap"
	flap.position = Vector3(0,0.39,1.98)
	root.add_child(flap)
	var blade := _batch()
	_box(blade, Vector3(1.42,0.05,0.22), Vector3.ZERO, trim)
	_mesh(flap, "Blade", blade.commit())
	var wheel := _wheel(paint)
	for i in range(4):
		var pivot := Node3D.new()
		pivot.name = FormulaGTVehicle.WHEEL_IDS[i]
		var offset: Vector3 = FormulaGTVehicle.WHEEL_OFFSETS[i]
		pivot.position = Vector3(offset.x, RADIUS-0.494, offset.z)
		root.add_child(pivot)
		_mesh(pivot, "Wheel", wheel)
	return root

static func _wheel(paint: Color) -> ArrayMesh:
	var batch := _batch()
	for radius: float in [RADIUS,0.216,0.155]:
		var cylinder := CylinderMesh.new()
		cylinder.radial_segments = 16
		cylinder.rings = 0
		cylinder.top_radius = radius
		cylinder.bottom_radius = radius
		cylinder.height = 0.32 - radius*0.1
		_append(batch, cylinder, Transform3D(Basis(Vector3.BACK, PI/2), Vector3.ZERO),
			Color("#191b20") if radius == RADIUS else (METAL if radius > 0.2 else CARBON))
	_box(batch, Vector3(0.317,0.14,0.04), Vector3(0,0.08,0), paint)
	return batch.commit()

static func _mesh(parent: Node3D, label: String, mesh: ArrayMesh) -> void:
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = mesh
	parent.add_child(part)

static func _batch() -> SurfaceTool:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	surface.set_material(material)
	return surface

static func _box(batch: SurfaceTool, size: Vector3, center: Vector3, color: Color, pitch: float = 0.0) -> void:
	var primitive := BoxMesh.new()
	primitive.size = size
	_append(batch, primitive, Transform3D(Basis(Vector3.RIGHT,pitch),center), color)

static func _append(batch: SurfaceTool, mesh: PrimitiveMesh, pose: Transform3D, color: Color) -> void:
	var arrays := mesh.get_mesh_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	for index in arrays[Mesh.ARRAY_INDEX]:
		batch.set_color(color)
		batch.set_normal(pose.basis*normals[index])
		batch.add_vertex(pose*points[index])
