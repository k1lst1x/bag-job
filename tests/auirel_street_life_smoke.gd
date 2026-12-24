extends SceneTree
## Godot --headless --fixed-fps 60 --path . --script res://tests/auirel_street_life_smoke.gd

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	change_scene_to_file("res://scenes/levels/auirel.tscn")
	await scene_changed
	for frame: int in 4:
		await physics_frame
	var life := current_scene.get_node("StreetLife") as AuirelStreetLife
	var population := current_scene.get_node("Population")
	life.set_process(false)
	_check(life.movers.size() == (life.cars_per_loop * AuirelStreetLife.CAR_LOOPS.size()
		+ life.walkers_per_loop * AuirelStreetLife.WALK_LOOPS.size()), "Every car and passer-by is placed")
	_check(life.find_children("*", "CollisionObject3D", true, false).is_empty(), "Street life adds no physics bodies")
	_check_routes(life)
	_check_traffic(life)
	_check_panic(life, population)
	print("Auirel street life smoke: %d failures" % _failures)
	quit(1 if _failures > 0 else 0)


## Sweeps the real bodies' size along every route through the static city.
func _check_routes(life: AuirelStreetLife) -> void:
	var space := life.get_world_3d().direct_space_state
	var query := PhysicsShapeQueryParameters3D.new()
	query.collision_mask = 1
	var car := BoxShape3D.new()
	car.size = Vector3(1.75, 1.0, 4.0)
	var person := CapsuleShape3D.new()
	person.radius = 0.25
	person.height = 1.6
	var seen: Dictionary = {}
	for mover: AuirelStreetLife.Mover in life.movers:
		var lane := [mover.track, mover.side]
		if seen.has(lane):
			continue
		seen[lane] = true
		query.shape = car if mover.is_car else person
		var blocked := ""
		for metre: int in int(mover.track.length):
			var at := mover.track.curve.sample_baked(metre)
			var ahead := mover.track.curve.sample_baked(fposmod(metre + 0.5, mover.track.length)) - at
			var facing := Basis(Vector3.UP, atan2(ahead.x, ahead.z))
			query.transform = Transform3D(facing, at + Vector3.UP * 0.95 + facing.x * mover.side)
			for hit: Dictionary in space.intersect_shape(query, 4):
				if not hit.collider is CharacterBody3D and not hit.collider is StreetCar:
					blocked = "%s at %s" % [hit.collider.name, at]
		_check(blocked.is_empty(), "%s route is clear of the city: %s" % ["Car" if mover.is_car else "Walking", blocked])


func _check_traffic(life: AuirelStreetLife) -> void:
	var cars: Array[AuirelStreetLife.Mover] = []
	for mover: AuirelStreetLife.Mover in life.movers:
		if mover.is_car:
			cars.append(mover)
	var travelled := 0.0
	var closest := INF
	for tick: int in 1800:
		life.advance(0.1)
		travelled += cars[0].speed * 0.1
		for index: int in cars.size():
			for other: int in range(index + 1, cars.size()):
				closest = minf(closest, cars[index].position.distance_to(cars[other].position))
	_check(travelled > 600.0, "Cars keep moving (%.0f m in three minutes)" % travelled)
	_check(closest > 4.3, "Cars never touch each other (closest %.2f m)" % closest)


func _check_panic(life: AuirelStreetLife, population: Node) -> void:
	var walker: AuirelStreetLife.Mover
	for mover: AuirelStreetLife.Mover in life.movers:
		if not mover.is_car and mover.position.x < -58.0 and mover.position.x > -64.0:
			walker = mover
			break
	_check(walker != null, "Someone is walking along the west pavement")
	if walker == null:
		return
	population.gunfire_reported.emit(walker.position, null)
	for tick: int in 20:
		life.advance(0.1)
	_check(walker.fear > 0.0, "Nearby gunfire frightens distant passers-by")
	for tick: int in 200:
		life.advance(0.1)
	_check(walker.fear == 0.0 and walker.speed <= walker.pace + 0.01, "They calm down again")


func _check(ok: bool, message: String) -> void:
	if ok:
		return
	_failures += 1
	push_error("FAIL: " + message)
