class_name HumanoidMeshProfile
extends RefCounted
## Bone-local convex envelopes from the actual skin, shared by identical models.
## Mesh triangles follow their dominant region; blended joints are approximated.

const CHUNK_SIZE := 0.065

## While true, a build that names a callback runs on worker threads and reports
## through it. Loading screens use this to prepare a whole cast at once.
static var background: bool = false
static var _cache: Dictionary = {}
static var _jobs: Dictionary[String, Job] = {}


## Everything a worker needs, gathered on the main thread. Workers only do sums:
## creating shapes or meshes there corrupts the engine's lists of them.
class Job:
	var thread: Thread # Null until its turn comes.
	var cancelled := false
	var waiting: Array[Callable] = []
	var bone_count := 0
	var names: Array[StringName] = []
	var inverses: Array[Transform3D] = []
	var sources: Array[Dictionary] = []
	# One entry per source.
	var indices: Array[PackedInt32Array] = []
	var bind_slots: Array[PackedInt32Array] = []
	var bind_rests: Array[Array] = []
	# Results, one entry per region.
	var points: Array[PackedVector3Array] = []
	var surfaces: Array[TriangleMesh] = []
	var bounds: Array[AABB] = []
	var faces: Array[PackedVector3Array] = []
	var skin_faces: Array[PackedInt32Array] = []
	var chunks: Array[Array] = []


static func _resource_key(res: Resource) -> String:
	if res == null:
		return "0"
	if not res.resource_path.is_empty():
		return res.resource_path
	return str(res.get_instance_id())


static func _is_hittable_mesh(node: MeshInstance3D) -> bool:
	return node.skin != null and node.mesh != null and node.layers != PlayerViewLayers.FIRST_PERSON \
		and node.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY


## Returns the shapes by bone name. In the background it returns nothing yet and
## calls on_ready with them later.
static func build(skeleton: Skeleton3D, hitboxes: Array[DamageHitbox], on_ready: Callable = Callable()) -> Dictionary:
	var meshes: Array[MeshInstance3D] = []
	var key: String = ""
	for node: MeshInstance3D in skeleton.get_parent().find_children("*", "MeshInstance3D", true, false):
		if _is_hittable_mesh(node):
			meshes.append(node)
			key += "%s:%s:%s:" % [_resource_key(node.mesh), _resource_key(node.skin), skeleton.get_path_to(node)]
	for hitbox: DamageHitbox in hitboxes:
		key += str(hitbox.bone_index) + String(hitbox.bone_name) + ":"
	if _cache.has(key):
		return _cache[key]
	var in_background := background and on_ready.is_valid()
	if _jobs.has(key):
		if in_background:
			_jobs[key].waiting.append(on_ready)
			return {}
		_complete(key)
		return _cache[key]
	var job := _gather(skeleton, hitboxes, meshes)
	if in_background:
		job.waiting.append(on_ready)
		_jobs[key] = job
		_start_waiting_jobs()
		return {}
	_compute(job)
	_cache[key] = _collect_shapes(job)
	return _cache[key]


## Waits for all background work: at the end of loading, or early for a shot or
## armor that needs it right now.
static func finish_all() -> void:
	for key: String in _jobs.keys():
		if _jobs.has(key):
			_complete(key)


## Drops background work whose level is going away.
static func cancel_all() -> void:
	background = false
	for job: Job in _jobs.values():
		job.cancelled = true
	for job: Job in _jobs.values():
		if job.thread != null:
			job.thread.wait_to_finish()
	_jobs.clear()


## Leaves two cores to the game itself.
static func _start_waiting_jobs() -> void:
	var spare := maxi(1, OS.get_processor_count() - 2)
	for job: Job in _jobs.values():
		if job.thread != null:
			spare -= 1
	for job: Job in _jobs.values():
		if spare <= 0:
			return
		if job.thread == null:
			job.thread = Thread.new()
			job.thread.start(_compute.bind(job))
			spare -= 1


static func _complete(key: String) -> void:
	var job := _jobs[key]
	if job.thread == null: # Still queued, so do it here.
		_compute(job)
	else:
		job.thread.wait_to_finish()
	_jobs.erase(key)
	_start_waiting_jobs()
	var shapes := _collect_shapes(job)
	_cache[key] = shapes
	for on_ready: Callable in job.waiting:
		if on_ready.is_valid():
			on_ready.call(shapes)


static func _gather(skeleton: Skeleton3D, hitboxes: Array[DamageHitbox], meshes: Array[MeshInstance3D]) -> Job:
	var job := Job.new()
	job.bone_count = skeleton.get_bone_count()
	var regions: Dictionary = {} # Bone index -> position in job.names.
	for hitbox: DamageHitbox in hitboxes:
		var slot := job.names.find(hitbox.bone_name)
		if slot < 0:
			slot = job.names.size()
			job.names.append(hitbox.bone_name)
			job.inverses.append(Transform3D.IDENTITY)
		regions[hitbox.bone_index] = slot
		if hitbox.bone_index >= 0:
			job.inverses[slot] = skeleton.get_bone_global_rest(hitbox.bone_index).affine_inverse()
	for node: MeshInstance3D in meshes:
		# Animated props are not skin. Their helper bones would otherwise enlarge
		# body damage surfaces even when the prop moves or is scaled away.
		if String(node.name).begins_with("CH_Prop") or node.name in [&"CH_RingBox", &"CH_GuitarCase", &"CH_CaseLid", &"CH_CaseStrap"]:
			continue
		var skin: Skin = node.skin
		var bind_slots := PackedInt32Array()
		var bind_bones := PackedInt32Array()
		var bind_poses: Array[Transform3D] = []
		var bind_rests: Array[Transform3D] = []
		bind_bones.resize(skin.get_bind_count())
		bind_poses.resize(skin.get_bind_count())
		bind_rests.resize(skin.get_bind_count())
		bind_slots.resize(skin.get_bind_count())
		bind_slots.fill(-1)
		for bind: int in skin.get_bind_count():
			var bone := skeleton.find_bone(skin.get_bind_name(bind))
			if bone < 0:
				bone = skin.get_bind_bone(bind)
			bind_bones[bind] = bone
			bind_poses[bind] = skin.get_bind_pose(bind)
			if bone < 0:
				continue
			var region := _find_region(skeleton, bone, regions)
			if region < 0:
				continue
			bind_slots[bind] = regions[region]
			bind_rests[bind] = skeleton.get_bone_global_rest(bone) * skin.get_bind_pose(bind)
		for surface: int in node.mesh.get_surface_count():
			var arrays: Array = node.mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			if bones.is_empty():
				continue
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			if indices.is_empty():
				indices = PackedInt32Array(range(vertices.size()))
			job.sources.append({"vertices": vertices, "bones": bones, "weights": arrays[Mesh.ARRAY_WEIGHTS],
				"bind_bones": bind_bones, "bind_poses": bind_poses,
				"stride": floori(float(bones.size()) / float(vertices.size())),
				"path": skeleton.get_path_to(node)})
			job.indices.append(indices)
			job.bind_slots.append(bind_slots)
			job.bind_rests.append(bind_rests)
	return job


## Runs on a worker thread or directly. Touches nothing outside the job.
static func _compute(job: Job) -> void:
	for slot: int in job.names.size():
		job.points.append(PackedVector3Array())
		job.faces.append(PackedVector3Array())
		job.skin_faces.append(PackedInt32Array())
	for source: int in job.sources.size():
		if job.cancelled:
			return
		_sort_into_regions(job, source)
	for slot: int in job.names.size():
		if job.cancelled:
			return
		job.points[slot] = _without_inner_points(job.points[slot])
		var surface: TriangleMesh = null
		var bounds := AABB()
		var chunks: Array = []
		if job.points[slot].size() >= 4 and job.faces[slot].size() >= 3:
			surface = TriangleMesh.new()
			if not surface.create_from_faces(job.faces[slot]):
				surface = null
			chunks = _build_skin_chunks(job.faces[slot], job.skin_faces[slot], job.sources, job.bone_count)
			bounds = chunks[0].rest_bounds
			for chunk: Dictionary in chunks:
				bounds = bounds.merge(chunk.rest_bounds)
		job.surfaces.append(surface)
		job.bounds.append(bounds)
		job.chunks.append(chunks)


static func _sort_into_regions(job: Job, source_index: int) -> void:
	var source := job.sources[source_index]
	var vertices: PackedVector3Array = source.vertices
	var bones: PackedInt32Array = source.bones
	var weights: PackedFloat32Array = source.weights
	var stride: int = source.stride
	var bind_slots := job.bind_slots[source_index]
	var bind_rests: Array[Transform3D] = job.bind_rests[source_index]
	var rest_vertices := PackedVector3Array()
	rest_vertices.resize(vertices.size())
	var local_vertices := rest_vertices.duplicate()
	var vertex_slots := PackedInt32Array()
	vertex_slots.resize(vertices.size())
	vertex_slots.fill(-1)
	for vertex: int in vertices.size():
		var strongest := vertex * stride
		var most := weights[strongest]
		for offset: int in range(strongest + 1, strongest + stride):
			if weights[offset] > most:
				strongest = offset
				most = weights[offset]
		var bind := bones[strongest]
		var slot := bind_slots[bind]
		if slot < 0:
			continue
		var rest_point := bind_rests[bind] * vertices[vertex]
		var local_point := job.inverses[slot] * rest_point
		rest_vertices[vertex] = rest_point
		local_vertices[vertex] = local_point
		vertex_slots[vertex] = slot
		job.points[slot].append(local_point)
	var indices := job.indices[source_index]
	for triangle: int in range(0, indices.size(), 3):
		var a := indices[triangle]
		var b := indices[triangle + 1]
		var c := indices[triangle + 2]
		var slot := vertex_slots[a]
		var other := vertex_slots[b]
		var uniform := slot == other and slot == vertex_slots[c]
		if not uniform and other == vertex_slots[c]:
			slot = other
		if slot < 0:
			continue
		var references := job.skin_faces[slot]
		references.append(source_index)
		references.append(a)
		references.append(b)
		references.append(c)
		var corners := job.faces[slot]
		if uniform:
			corners.append(local_vertices[a])
			corners.append(local_vertices[b])
			corners.append(local_vertices[c])
		else:
			var inverse := job.inverses[slot]
			corners.append(inverse * rest_vertices[a])
			corners.append(inverse * rest_vertices[b])
			corners.append(inverse * rest_vertices[c])


static func _collect_shapes(job: Job) -> Dictionary:
	var shapes: Dictionary = {}
	for slot: int in job.names.size():
		if job.points[slot].size() < 4:
			continue
		var shape := ConvexPolygonShape3D.new()
		shape.points = job.points[slot]
		# Keep only hull vertices instead of thousands of interior mesh vertices.
		var hull := shape.get_debug_mesh()
		if hull != null and hull.get_surface_count() > 0:
			shape.points = hull.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		shapes[job.names[slot]] = shape
		if job.surfaces[slot] != null:
			shape.set_meta("hit_surface", job.surfaces[slot])
			shape.set_meta("hit_bounds", job.bounds[slot].grow(0.001))
			shape.set_meta("hit_faces", job.faces[slot])
			shape.set_meta("hit_skin_faces", job.skin_faces[slot])
			shape.set_meta("hit_skin_chunks", job.chunks[slot])
			shape.set_meta("hit_skin_sources", job.sources)
	return shapes


## Drops points that cannot be on the hull, so that the engine builds it quickly.
## Grows a rough hull from the farthest points (quickhull, stopped early) and
## keeps everything on or outside it.
static func _without_inner_points(points: PackedVector3Array) -> PackedVector3Array:
	const STEPS := 60
	const MARGIN := 0.00001
	if points.size() < 200:
		return points
	var corners := _first_tetrahedron(points)
	if corners.is_empty():
		return points
	var middle := (points[corners[0]] + points[corners[1]] + points[corners[2]] + points[corners[3]]) / 4.0
	var sides: Array[Vector3i] = []
	var planes: Array[Plane] = []
	var outside: Array[PackedInt32Array] = [] # Each point waits at one side it is beyond.
	var fresh: Array[Vector3i] = [Vector3i(corners[0], corners[1], corners[2]), Vector3i(corners[0], corners[1], corners[3]),
		Vector3i(corners[0], corners[2], corners[3]), Vector3i(corners[1], corners[2], corners[3])]
	var loose := PackedInt32Array(range(points.size()))
	var farthest := PackedInt32Array()
	var reach := PackedFloat32Array()
	for step: int in STEPS:
		var first_new := sides.size()
		for side: Vector3i in fresh:
			var plane := Plane(points[side.x], points[side.y], points[side.z])
			if plane.distance_to(middle) > 0.0:
				plane = -plane
				side = Vector3i(side.x, side.z, side.y)
			sides.append(side)
			planes.append(plane)
			outside.append(PackedInt32Array())
			farthest.append(-1)
			reach.append(0.0)
		for index: int in loose:
			var point := points[index]
			for side: int in range(first_new, sides.size()):
				var distance := planes[side].distance_to(point)
				if distance > -MARGIN:
					outside[side].append(index)
					if distance > reach[side]:
						reach[side] = distance
						farthest[side] = index
					break
		var best := 0
		for side: int in sides.size():
			if reach[side] > reach[best]:
				best = side
		if step == STEPS - 1 or reach[best] <= MARGIN:
			break
		var tip := farthest[best]
		# Replace every side the new corner can see with a fan around it.
		var edges: Dictionary[Vector2i, bool] = {}
		loose = PackedInt32Array()
		var kept := 0
		for side: int in sides.size():
			if planes[side].distance_to(points[tip]) > 0.0:
				var seen := sides[side]
				for edge: Vector2i in [Vector2i(seen.x, seen.y), Vector2i(seen.y, seen.z), Vector2i(seen.z, seen.x)]:
					if not edges.erase(Vector2i(edge.y, edge.x)):
						edges[edge] = true
				loose.append_array(outside[side])
				continue
			sides[kept] = sides[side]
			planes[kept] = planes[side]
			outside[kept] = outside[side]
			farthest[kept] = farthest[side]
			reach[kept] = reach[side]
			kept += 1
		sides.resize(kept)
		planes.resize(kept)
		outside.resize(kept)
		farthest.resize(kept)
		reach.resize(kept)
		fresh.clear()
		for edge: Vector2i in edges:
			fresh.append(Vector3i(edge.x, edge.y, tip))
	var used := PackedByteArray()
	used.resize(points.size())
	for side: int in sides.size():
		for corner: int in 3:
			used[sides[side][corner]] = 1
		for index: int in outside[side]:
			used[index] = 1
	var result := PackedVector3Array()
	for index: int in points.size():
		if used[index] == 1:
			result.append(points[index])
	return result


## Four points far apart, or none when the region is flat.
static func _first_tetrahedron(points: PackedVector3Array) -> PackedInt32Array:
	var a := 0
	for index: int in points.size():
		if points[index].y < points[a].y:
			a = index
	var b := a
	for index: int in points.size():
		if points[index].distance_squared_to(points[a]) > points[b].distance_squared_to(points[a]):
			b = index
	var along := points[a].direction_to(points[b])
	var c := a
	var most := 0.0
	for index: int in points.size():
		var away := (points[index] - points[a]).cross(along).length_squared()
		if away > most:
			most = away
			c = index
	var normal := (points[c] - points[a]).cross(along).normalized()
	var d := a
	most = 0.001
	for index: int in points.size():
		var height := absf((points[index] - points[a]).dot(normal))
		if height > most:
			most = height
			d = index
	return PackedInt32Array() if d == a else PackedInt32Array([a, b, c, d])


## Small groups of neighbouring triangles, each with the bind-space box of its
## vertices for every bone that moves them.
static func _build_skin_chunks(triangles: PackedVector3Array, faces: PackedInt32Array,
		sources: Array[Dictionary], bone_count: int) -> Array:
	var cells: Dictionary[Vector3i, int] = {}
	var chunk_faces: Array[PackedInt32Array] = []
	var rest_from := PackedVector3Array()
	var rest_to := PackedVector3Array()
	# Row per chunk, column per bone: where that pair keeps its box, or -1.
	var boxes := PackedInt32Array()
	var no_boxes := PackedInt32Array()
	no_boxes.resize(bone_count)
	no_boxes.fill(-1)
	var box_from := PackedVector3Array()
	var box_to := PackedVector3Array()
	var source_index := -1
	var vertices: PackedVector3Array
	var bones: PackedInt32Array
	var weights: PackedFloat32Array
	var bind_bones: PackedInt32Array
	var bind_poses: Array[Transform3D]
	var stride := 0
	var last_chunk := PackedInt32Array() # Triangles of a chunk share most vertices.
	for face: int in range(0, faces.size(), 4):
		if faces[face] != source_index:
			source_index = faces[face]
			var source := sources[source_index]
			vertices = source.vertices
			bones = source.bones
			weights = source.weights
			bind_bones = source.bind_bones
			bind_poses = source.bind_poses
			stride = source.stride
			last_chunk.resize(vertices.size())
			last_chunk.fill(-1)
		var first := (face >> 2) * 3
		var a := triangles[first]
		var b := triangles[first + 1]
		var c := triangles[first + 2]
		var cell := Vector3i(((a + b + c) / 3.0 / CHUNK_SIZE).floor())
		var chunk: int = cells.get(cell, -1)
		if chunk < 0:
			chunk = chunk_faces.size()
			cells[cell] = chunk
			chunk_faces.append(PackedInt32Array())
			rest_from.append(a)
			rest_to.append(a)
			boxes.append_array(no_boxes)
		chunk_faces[chunk].append(face)
		rest_from[chunk] = rest_from[chunk].min(a).min(b).min(c)
		rest_to[chunk] = rest_to[chunk].max(a).max(b).max(c)
		for corner: int in range(face + 1, face + 4):
			var vertex := faces[corner]
			if last_chunk[vertex] == chunk:
				continue
			last_chunk[vertex] = chunk
			for offset: int in range(vertex * stride, (vertex + 1) * stride):
				if weights[offset] <= 0.0:
					continue
				var bind := bones[offset]
				var bone := bind_bones[bind]
				if bone < 0:
					continue
				var point := bind_poses[bind] * vertices[vertex]
				var box := boxes[chunk * bone_count + bone]
				if box < 0:
					boxes[chunk * bone_count + bone] = box_from.size()
					box_from.append(point)
					box_to.append(point)
				else:
					box_from[box] = box_from[box].min(point)
					box_to[box] = box_to[box].max(point)
	var chunks: Array = []
	for chunk: int in chunk_faces.size():
		var bounds: Dictionary = {}
		for bone: int in bone_count:
			var box := boxes[chunk * bone_count + bone]
			if box >= 0:
				bounds[bone] = AABB(box_from[box], box_to[box] - box_from[box])
		chunks.append({"faces": chunk_faces[chunk], "bounds": bounds,
			"rest_bounds": AABB(rest_from[chunk], rest_to[chunk] - rest_from[chunk])})
	return chunks


static func _find_region(skeleton: Skeleton3D, bone: int, regions: Dictionary) -> int:
	var region := bone
	var bone_name := String(skeleton.get_bone_name(bone))
	if bone_name == "Chest":
		region = skeleton.find_bone("UpperChest")
	elif bone_name.ends_with("Shoulder"):
		region = skeleton.find_bone(bone_name.replace("Shoulder", "UpperArm"))
	while region >= 0 and not regions.has(region):
		region = skeleton.get_bone_parent(region)
	return region
