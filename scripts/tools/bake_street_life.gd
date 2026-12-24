extends SceneTree
## Bakes the light meshes used by the distant street life from the full models.
## Needs a window (image data is not readable with --headless):
## Godot --path . --script res://scripts/tools/bake_street_life.gd

const OUTPUT := "res://assets/levels/jewelry_district/street_life/"
const FRAMES := 20
const WALKER_TRIANGLES := 6500
const CAR_TRIANGLES := 5200
## Detail below this size disappears before the reducer runs; stitches and lashes
## otherwise stay as thousands of separate islands it cannot collapse.
const WALKER_DETAIL := 0.013
const CAR_DETAIL := 0.045
const FACE_DETAIL := 0.011
const FACE := ["M_Skin", "M_EyeWhite", "M_Pupil", "M_Hair", "M_Brows", "M_LashBrow", "M_Cap"]
## The eyes give the faces their character, so the reducer never touches them.
const PROTECTED := ["M_Pupil", "M_EyeWhite"]
const WALKERS := {
	"regular_citizen": &"Walk", "regular_citizen_2": &"Walk", "office_worker": &"Walk",
	"courier": &"Walk", "elderly_man": &"Walk", "jogger": &"Jog",
}
## Clothing that takes the per-person tint. Skin, hair and shoes keep their colour.
const CLOTHING := ["Sweater", "Chinos", "Puffer", "Shirt", "Trousers", "M_Top", "Cargo", "Cardigan", "RunningTop", "Leggings"]
const WALKER_SKIPPED := ["M_GlassesLens", "M_GlassesFrame"]
const CAR_SKIPPED := ["M_Headliner", "M_DoorTrim", "M_SeatFabric", "M_Dashboard", "M_Carpet", "M_GaugeFace", "M_GaugeNeedle"]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUTPUT)
	for walker: String in WALKERS:
		await _bake_walker(walker, WALKERS[walker])
	_bake_car()
	quit()


func _bake_walker(walker: String, clip: StringName) -> void:
	var persona := (load("res://scenes/characters/%s.tscn" % walker) as PackedScene).instantiate() as Node3D
	root.add_child(persona)
	var animator := persona.get("_animation_player") as AnimationPlayer
	var resolved: StringName = persona.call("_resolve_animation", clip)
	assert(not resolved.is_empty(), "%s has no %s clip" % [walker, clip])
	animator.play(resolved)
	animator.pause()
	var length := animator.get_animation(resolved).length
	animator.seek(0.0, true)
	await process_frame
	await process_frame
	var meshes: Array[MeshInstance3D] = []
	for node: Node in persona.get_node("Model").find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh.is_visible_in_tree() and mesh.skin != null:
			meshes.append(mesh)
	var source := _gather(persona, meshes, WALKER_SKIPPED, CLOTHING)
	var baked := _simplify(source, WALKER_TRIANGLES, WALKER_DETAIL)
	var kept: PackedInt32Array = baked.kept
	var positions := Image.create_empty(kept.size(), FRAMES, false, Image.FORMAT_RGBAH)
	var normals := Image.create_empty(kept.size(), FRAMES, false, Image.FORMAT_RGBA8)
	for frame: int in FRAMES:
		animator.seek(length * frame / FRAMES, true)
		await process_frame
		await process_frame
		var pose := _gather(persona, meshes, WALKER_SKIPPED, CLOTHING)
		for index: int in kept.size():
			var point: Vector3 = pose.vertices[kept[index]]
			var normal: Vector3 = pose.normals[kept[index]] * 0.5 + Vector3.ONE * 0.5
			positions.set_pixel(index, frame, Color(point.x, point.y, point.z))
			normals.set_pixel(index, frame, Color(normal.x, normal.y, normal.z))
	var uvs := PackedVector2Array()
	for index: int in kept.size():
		uvs.append(Vector2((index + 0.5) / kept.size(), 0.5 / FRAMES))
	var mesh := _store_mesh(baked, uvs)
	mesh.set_meta(&"positions", ImageTexture.create_from_image(positions))
	mesh.set_meta(&"normals", ImageTexture.create_from_image(normals))
	mesh.set_meta(&"cycle", length)
	ResourceSaver.save(mesh, OUTPUT + walker + ".res", ResourceSaver.FLAG_COMPRESS)
	print("%s: %d -> %d triangles, %d vertices, cycle %.2f s" % [
		walker, source.indices.size() / 3, baked.indices.size() / 3, kept.size(), length])
	persona.queue_free()


func _bake_car() -> void:
	var model := (load("res://assets/vehicles/street_car/street_car.glb") as PackedScene).instantiate() as Node3D
	root.add_child(model)
	var meshes: Array[MeshInstance3D] = []
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		if (node as MeshInstance3D).is_visible_in_tree():
			meshes.append(node)
	var source := _gather(model, meshes, CAR_SKIPPED, ["M_Paint"])
	var baked := _simplify(source, CAR_TRIANGLES, CAR_DETAIL)
	ResourceSaver.save(_store_mesh(baked, PackedVector2Array()), OUTPUT + "street_car.res", ResourceSaver.FLAG_COMPRESS)
	print("street_car: %d -> %d triangles" % [source.indices.size() / 3, baked.indices.size() / 3])
	model.queue_free()


## Merges every visible surface into one vertex-coloured triangle list, in the root's space.
func _gather(space: Node3D, meshes: Array[MeshInstance3D], skipped: Array, tinted: Array) -> Dictionary:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var groups := PackedInt32Array()
	var labels := PackedStringArray([""])
	var group := 0
	for node: MeshInstance3D in meshes:
		var place := space.global_transform.affine_inverse() * node.global_transform
		var posed := node.bake_mesh_from_current_skeleton_pose() if node.skin != null else node.mesh as ArrayMesh
		for surface: int in posed.get_surface_count():
			var material := node.get_active_material(surface) as BaseMaterial3D
			var label := String(node.mesh.surface_get_material(surface).resource_name)
			if label in skipped:
				continue
			group += 1
			labels.append(label)
			var tint := _matches(label, tinted)
			var arrays := posed.surface_get_arrays(surface)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var facing: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] if arrays[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
			var image := _image_of(material)
			var base := vertices.size()
			for index: int in points.size():
				vertices.append(place * points[index])
				normals.append((place.basis * facing[index]).normalized())
				var color := _surface_color(material, label)
				if image != null and index < uvs.size():
					var uv := Vector2(fposmod(uvs[index].x, 1.0), fposmod(uvs[index].y, 1.0))
					color *= image.get_pixel(mini(int(uv.x * image.get_width()), image.get_width() - 1),
						mini(int(uv.y * image.get_height()), image.get_height() - 1))
				color.a = 1.0 if tint else 0.0
				colors.append(color)
				groups.append(group)
			var triangles: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			for index: int in triangles:
				indices.append(base + index)
	return {"vertices": vertices, "normals": normals, "colors": colors, "indices": indices, "groups": groups, "labels": labels}


var _images: Dictionary = {}


func _image_of(material: BaseMaterial3D) -> Image:
	if material == null or material.albedo_texture == null:
		return null
	if not _images.has(material.albedo_texture):
		var image := material.albedo_texture.get_image()
		if image.is_compressed():
			image.decompress()
		image.clear_mipmaps()
		image.resize(256, 256, Image.INTERPOLATE_LANCZOS) # Averages the weave away.
		_images[material.albedo_texture] = image
	return _images[material.albedo_texture]


func _surface_color(material: BaseMaterial3D, label: String) -> Color:
	if label == "M_Glass" or label == "M_GlassesLens":
		return Color(0.10, 0.13, 0.15)
	if label == "M_Paint":
		return Color.WHITE
	return material.albedo_color if material != null else Color.GRAY


## Merges vertices closer than the given detail size, reduces the triangle count, then drops unused vertices.
func _simplify(source: Dictionary, triangles: int, detail: float) -> Dictionary:
	var first: Dictionary = {}
	var remap := PackedInt32Array()
	remap.resize(source.vertices.size())
	for index: int in source.vertices.size():
		var group: int = source.groups[index]
		var cell := FACE_DETAIL if _matches(source.labels[group], FACE) else detail
		var point: Vector3 = source.vertices[index] / cell
		var key := Vector4i(roundi(point.x), roundi(point.y), roundi(point.z), group)
		if not first.has(key):
			first[key] = index
		remap[index] = first[key]
	var welded := PackedInt32Array()
	var protected := PackedInt32Array()
	for triangle: int in source.indices.size() / 3:
		var a := remap[source.indices[triangle * 3]]
		var b := remap[source.indices[triangle * 3 + 1]]
		var c := remap[source.indices[triangle * 3 + 2]]
		if a == b or b == c or c == a:
			continue
		if _matches(source.labels[source.groups[a]], PROTECTED):
			protected.append_array([a, b, c])
		else:
			welded.append_array([a, b, c])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = source.vertices
	arrays[Mesh.ARRAY_NORMAL] = source.normals
	arrays[Mesh.ARRAY_INDEX] = welded
	var tool := SurfaceTool.new()
	tool.create_from_arrays(arrays)
	var reduced := tool.generate_lod(1.0e6, triangles * 3)
	if reduced.is_empty():
		reduced = welded
	reduced.append_array(protected)
	var kept := PackedInt32Array()
	var slot: Dictionary = {}
	var indices := PackedInt32Array()
	for index: int in reduced:
		if not slot.has(index):
			slot[index] = kept.size()
			kept.append(index)
		indices.append(slot[index])
	var result := {"kept": kept, "indices": indices, "vertices": PackedVector3Array(),
		"normals": PackedVector3Array(), "colors": PackedColorArray()}
	for index: int in kept:
		result.vertices.append(source.vertices[index])
		result.normals.append(source.normals[index])
		result.colors.append(source.colors[index])
	return result


func _matches(label: String, parts: Array) -> bool:
	return parts.any(func(part: String) -> bool: return part in label)


func _store_mesh(baked: Dictionary, uvs: PackedVector2Array) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = baked.vertices
	arrays[Mesh.ARRAY_NORMAL] = baked.normals
	arrays[Mesh.ARRAY_COLOR] = baked.colors
	if not uvs.is_empty():
		arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = baked.indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
