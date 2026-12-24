class_name PaintedMesh
extends RefCounted
## Merges coloured primitives into one mesh, so a group of props is one draw call.

static var _paint: StandardMaterial3D

var _surface := SurfaceTool.new()


func _init() -> void:
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)


func add(shape: PrimitiveMesh, pose: Transform3D, color: Color) -> void:
	var arrays := shape.get_mesh_arrays()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var turn := pose.basis.inverse().transposed()
	_surface.set_color(color)
	for index: int in (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array):
		_surface.set_normal((turn * normals[index]).normalized())
		_surface.add_vertex(pose * vertices[index])


func box(size: Vector3, pose: Transform3D, color: Color) -> void:
	var shape := BoxMesh.new()
	shape.size = size
	add(shape, pose, color)


func cylinder(top: float, bottom: float, height: float, pose: Transform3D, color: Color, sides: int = 10) -> void:
	var shape := CylinderMesh.new()
	shape.top_radius = top
	shape.bottom_radius = bottom
	shape.height = height
	shape.radial_segments = sides
	shape.rings = 1
	add(shape, pose, color)


func blob(size: Vector3, pose: Transform3D, color: Color) -> void:
	var shape := SphereMesh.new()
	shape.radial_segments = 9
	shape.rings = 5
	add(shape, pose * Transform3D(Basis.from_scale(size), Vector3.ZERO), color)


func finish(label: String) -> MeshInstance3D:
	if _paint == null:
		_paint = StandardMaterial3D.new()
		_paint.vertex_color_use_as_albedo = true
		_paint.vertex_color_is_srgb = true
		_paint.roughness = 0.72
	_surface.set_material(_paint)
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = _surface.commit()
	return part
