class_name MeshLods
extends RefCounted
## Reads the importer's detail levels, which surface_get_arrays leaves out.
## Pass the result to add_surface_from_arrays when rebuilding a mesh.


static func read(mesh: ArrayMesh, surface: int) -> Dictionary:
	var levels := {}
	var data := RenderingServer.mesh_get_surface(mesh.get_rid(), surface)
	var wide: bool = data.get("vertex_count", 0) > 65536
	for level: Dictionary in data.get("lods", []):
		var bytes: PackedByteArray = level["index_data"]
		var indices := PackedInt32Array()
		if wide:
			indices = bytes.to_int32_array()
		else:
			indices.resize(bytes.size() / 2)
			for index: int in indices.size():
				indices[index] = bytes.decode_u16(index * 2)
		if not indices.is_empty():
			levels[float(level["edge_length"])] = indices
	return levels
