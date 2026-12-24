extends SceneTree
## Residents cross Auirel's main street only at the painted crossings.
## Run with --headless --fixed-fps 60 --script res://tests/crosswalk_smoke.gd

const ROAD_NORTH := 0.4
const ROAD_SOUTH := 9.0
const FRAMES := 14400

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(passed: bool, label: String) -> void:
	print(("PASS: " if passed else "FAIL: ") + label)
	if not passed:
		_failures += 1


func _on_open_road(point: Vector3) -> bool:
	if point.z < ROAD_NORTH or point.z > ROAD_SOUTH or point.y > 0.1:
		return false
	return not StreetCrossings.AREAS.any(
		func(area: Rect2) -> bool: return area.grow(0.45).has_point(Vector2(point.x, point.z)))


func _run() -> void:
	change_scene_to_file("res://scenes/levels/auirel.tscn")
	await scene_changed
	var population := current_scene.get_node("Population") as Node3D
	await population.population_ready
	var walkers: Array[AuirelAmbientActor] = []
	for actor: AuirelAmbientActor in population.actors.values():
		if actor.uses_public_routes():
			walkers.append(actor)
	for actor: AuirelAmbientActor in walkers:
		var strays: Array[String] = []
		var stops := actor.profile.get_children()
		for index: int in stops.size():
			var from := stops[index - 1] as Marker3D
			var to := stops[index] as Marker3D
			if _on_open_road(to.global_position * Vector3(1, 0, 1)):
				strays.append(String(to.name))
			for point: Vector3 in actor.navigation.path(from.global_position, to.global_position, true):
				if _on_open_road(point):
					strays.append("%s-%s" % [from.name, to.name])
					break
		_check(strays.is_empty(), "%s's routine keeps to the crossings %s" % [actor.role, strays])
	var wandered: Dictionary = {}
	var crossed: Dictionary = {}
	var last_side: Dictionary = {}
	for frame: int in FRAMES:
		await physics_frame
		if frame % 6 != 0:
			continue
		for actor: AuirelAmbientActor in walkers:
			var at := actor.global_position
			if _on_open_road(at):
				wandered[actor.role] = wandered.get(actor.role, 0) + 1
			var side := -1 if at.z < ROAD_NORTH else (1 if at.z > ROAD_SOUTH else 0)
			if side != 0:
				if last_side.get(actor.role, side) != side:
					crossed[actor.role] = crossed.get(actor.role, 0) + 1
				last_side[actor.role] = side
	_check(wandered.is_empty(), "Nobody walks on the open road %s" % wandered)
	_check(crossed.size() >= 4, "Residents still cross the street %s" % crossed)
	print("Crosswalk smoke: %d failure(s)" % _failures)
	quit(mini(_failures, 1))
