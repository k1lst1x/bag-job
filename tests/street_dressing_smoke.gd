extends SceneTree
## Placement of Auirel's shop fronts, wall art, and street props.
## Run with --headless --script res://tests/street_dressing_smoke.gd

const ImpactSurface := preload("res://scripts/presentation/bullet_impact_surface.gd")
const STOP_CLEARANCE := 0.95

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(passed: bool, label: String) -> void:
	print(("PASS: " if passed else "FAIL: ") + label)
	if not passed:
		_failures += 1


func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var streets := (load("res://scenes/levels/auirel_world_collision.tscn") as PackedScene).instantiate() as Node3D
	world.add_child(streets)
	var city := (load("res://assets/levels/jewelry_district/auirel_architecture.glb") as PackedScene).instantiate() as Node3D
	world.add_child(city)
	var dressing := StreetDressing.new()
	world.add_child(dressing)
	await physics_frame
	await physics_frame
	_check(dressing.find_children("Shop *", "MeshInstance3D", false, false).size() == StreetDressing.SHOPS.size(), "Every shop gets a front")
	_check_props(world, dressing)
	_check_stops()
	_check_art(city)
	print("Street dressing smoke: %d failure(s)" % _failures)
	quit(mini(_failures, 1))


func _check_props(world: Node3D, dressing: StreetDressing) -> void:
	var body := dressing.get_node("SolidProps") as StaticBody3D
	var space := world.get_world_3d().direct_space_state
	var shapes := body.find_children("*", "CollisionShape3D", false, false)
	_check(shapes.size() == StreetDressing.SOLID_PROPS.size(), "Every solid prop has a collision box")
	for index: int in shapes.size():
		var shape := shapes[index] as CollisionShape3D
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = shape.shape
		query.transform = shape.global_transform.translated(Vector3.UP * 0.06)
		query.collision_mask = 1
		query.exclude = [body.get_rid()]
		query.margin = 0.0
		var blockers := space.intersect_shape(query, 4)
		var foot := shape.global_position
		var ray := PhysicsRayQueryParameters3D.create(foot, foot + Vector3.DOWN * 2.0, 1, [body.get_rid()])
		var ground := space.intersect_ray(ray)
		var grounded := not ground.is_empty() and absf(ground.position.y - StreetDressing.SIDEWALK) < 0.03
		_check(blockers.is_empty() and grounded, "%s stands clear on the sidewalk" % [StreetDressing.SOLID_PROPS[index]])


func _check_stops() -> void:
	var state := (load("res://scenes/levels/auirel_population.tscn") as PackedScene).get_state()
	var crowded: Array[String] = []
	for node: int in state.get_node_count():
		if state.get_node_type(node) != &"Marker3D":
			continue
		for property: int in state.get_node_property_count(node):
			if state.get_node_property_name(node, property) != &"position":
				continue
			var stop: Vector3 = state.get_node_property_value(node, property)
			for entry: Array in StreetDressing.SOLID_PROPS:
				var pose := StreetDressing.wall_pose(entry[1], entry[2], 0.0, entry[3])
				var size: Vector3 = StreetDressing.PROP_SIZES[entry[0]]
				var local := (pose.affine_inverse() * stop).abs()
				var gap := Vector2(maxf(0.0, local.x - size.x * 0.5), maxf(0.0, local.z - size.z * 0.5)).length()
				if gap < STOP_CLEARANCE:
					crowded.append("%s near %s" % [entry, stop])
	_check(crowded.is_empty(), "Props leave room at every resident's stop %s" % [crowded])


func _check_art(city: Node3D) -> void:
	for entry: Array in StreetDressing.POSTERS + StreetDressing.GRAFFITI:
		var cell_height := 4.0 / 3.0
		if entry[3] is String:
			var cell: Rect2 = StreetDressing.TAG_CELLS[entry[3]]
			cell_height = cell.size.y / cell.size.x
		var pose := StreetDressing.wall_pose(entry[0], entry[1], entry[2] - StreetDressing.SIDEWALK, 0.0)
		var flat := true
		# The art keeps a margin inside its cell, so test most of the quad.
		for corner: Vector2 in [Vector2.ZERO, Vector2(-0.4, -0.4), Vector2(0.4, -0.4), Vector2(-0.4, 0.4), Vector2(0.4, 0.4)]:
			var spot := Vector3(corner.x * entry[4], corner.y * entry[4] * cell_height, 0.0)
			if entry[3] in ["LOOT", "NO COPS"]:
				spot.y *= 0.6
			var hit := ImpactSurface.intersect(city, pose * (spot + Vector3.BACK * 1.2), pose * (spot + Vector3.FORWARD * 0.3))
			flat = flat and not hit.is_empty() and absf((pose.affine_inverse() * (hit.position as Vector3)).z) < 0.012
		_check(flat, "%s lies on bare wall" % [entry])
