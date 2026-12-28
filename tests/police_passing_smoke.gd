extends SceneTree
## Cruisers get around cars left on the road, or continue on foot.
## Run with --headless --fixed-fps 60 --script res://tests/police_passing_smoke.gd

const Traffic := preload("res://scripts/vehicles/street_car_traffic.gd")

var _failures := 0
var _lane: Path3D
var _parked: StreetCar
var _player: CharacterBody3D
var _units: Array[AuirelPoliceUnit] = []
var _away := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(passed: bool, label: String) -> void:
	print(("PASS: " if passed else "FAIL: ") + label)
	if not passed:
		_failures += 1


func _run() -> void:
	seed(90)
	change_scene_to_file("res://scenes/levels/auirel.tscn")
	await scene_changed
	var population := current_scene.get_node("Population")
	await population.population_ready
	await _frames(10)
	_lane = current_scene.get_node("Vehicles/DistrictLane") as Path3D
	_parked = current_scene.find_child("ParkedCar", true, false) as StreetCar
	_player = current_scene.get_node("TestPlayer") as CharacterBody3D
	_player.set_physics_process(false)
	_player.maximum_health = 100000.0
	_player._health = _player.maximum_health
	population.process_mode = Node.PROCESS_MODE_DISABLED
	for resident: AuirelAmbientActor in population.actors.values():
		resident.global_position.y -= 50.0 # Nobody on the crossings.
	var dispatch := current_scene.get_node("PoliceDispatch") as AuirelPoliceDispatch
	dispatch.set_physics_process(false)
	_units = dispatch.units
	_lane.set_physics_process(false)
	await _send_away(_lane.car)
	await _check_patrol()
	await _check_call_past_a_sideways_car()
	await _check_bumper_to_bumper()
	await _check_convoy()
	await _check_closed_road()
	print("Police passing smoke: %d failure(s)" % _failures)
	quit(mini(_failures, 1))


func _frames(count: int) -> void:
	for frame: int in count:
		await physics_frame


func _send_away(vehicle: StreetCar) -> void:
	vehicle.remove_from_group(StreetCar.VEHICLE_GROUP)
	vehicle.set_drive(0.0, 0.0, true)
	vehicle.set_physics_process(false) # It would return a car that fell off the map.
	vehicle.freeze = true
	await _frames(2) # A moving body would write its old place back.
	vehicle.global_position = Vector3(20.0 * _away, -60, 0)
	_away += 1
	await _frames(1)


func _place(vehicle: StreetCar, distance: float, turned: float = 0.0, aside: float = 0.0) -> void:
	var point := Traffic.lane_point(_lane, distance)
	var heading := (Traffic.lane_point(_lane, distance + 1.0) - point).normalized()
	point += Vector3.UP.cross(heading) * aside + Vector3.UP * 0.055
	vehicle.set_physics_process(true)
	vehicle.place_on_road(Transform3D(Basis(Vector3.UP, atan2(heading.x, heading.z) + turned), point))
	if not vehicle.is_in_group(StreetCar.VEHICLE_GROUP):
		vehicle.add_to_group(StreetCar.VEHICLE_GROUP)


## Leaves `unit` alone on the road, or with the units named after it.
func _use(cruisers: Array[AuirelPoliceUnit]) -> void:
	for unit: AuirelPoliceUnit in _units:
		var used := unit in cruisers
		unit.set_physics_process(used)
		unit.following_unit = _units[1] if unit == _units[0] and cruisers.size() == 2 else null
		if not used:
			await _send_away(unit.car)


func _start(unit: AuirelPoliceUnit, distance: float) -> void:
	_place(unit.car, distance)
	unit.progress = distance
	unit._passing = StreetCarPassing.new()
	unit.state = AuirelPoliceUnit.State.PATROL
	unit._patrol_time = 1000.0
	unit._incident = Vector3.INF
	unit.emergency.set_response(false)


func _call(unit: AuirelPoliceUnit, stop: float) -> void:
	unit.answer_call(Traffic.lane_point(_lane, stop), _player, stop)


## Drives until past `goal`. Returns seconds, or INF when it never gets there.
func _drive_past(unit: AuirelPoliceUnit, goal: float, limit: int = 1500) -> float:
	for frame: int in limit:
		await physics_frame
		if unit.progress > goal and unit.progress < goal + 40.0:
			return frame / 60.0
	return INF


func _untouched(unit: AuirelPoliceUnit, from: Vector3, health: float) -> bool:
	return _parked.global_position.distance_to(from) < 0.4 and is_equal_approx(unit.car.damage.health, health)


func _check_patrol() -> void:
	for unit: AuirelPoliceUnit in _units:
		await _use([unit])
		for spot: Array in [[44.0, "on the main street"], [112.0, "on the avenue"]]:
			_place(_parked, spot[0])
			_start(unit, spot[0] - 26.0)
			await _frames(2)
			var from := _parked.global_position
			var health := unit.car.damage.health
			var seconds := await _drive_past(unit, spot[0] + 20.0)
			var off := unit.car.global_position - Traffic.lane_point(_lane, unit.progress)
			off.y = 0.0
			_check(is_finite(seconds) and off.length() < 1.0,
				"%s on patrol passes a standing car %s and returns to its lane (%.1f s, %.2f m)" % [unit.car.name, spot[1], seconds, off.length()])
			_check(_untouched(unit, from, health), "It touches nothing")


func _check_call_past_a_sideways_car() -> void:
	for unit: AuirelPoliceUnit in _units:
		await _use([unit])
		_place(_parked, 44.0, PI / 2.0)
		_start(unit, 16.0)
		await _frames(2)
		var from := _parked.global_position
		var health := unit.car.damage.health
		_call(unit, 74.0)
		var seconds := await _drive_past(unit, 60.0)
		_check(is_finite(seconds) and seconds < 14.0,
			"%s answering a call gets around a car left across its lane (%.1f s)" % [unit.car.name, seconds])
		_check(_untouched(unit, from, health), "It touches nothing")


func _check_bumper_to_bumper() -> void:
	for unit: AuirelPoliceUnit in _units:
		await _use([unit])
		_start(unit, 30.0)
		_place(_parked, 35.6)
		await _frames(2)
		var from := _parked.global_position
		var health := unit.car.damage.health
		var seconds := await _drive_past(unit, 52.0)
		_check(is_finite(seconds) and _untouched(unit, from, health),
			"%s backs away from a car at its bumper and passes it (%.1f s)" % [unit.car.name, seconds])


func _check_convoy() -> void:
	await _use(_units)
	_place(_parked, 46.0)
	_start(_units[0], 22.0)
	_start(_units[1], 11.0)
	await _frames(2)
	var from := _parked.global_position
	var health := _units[0].car.damage.health + _units[1].car.damage.health
	_call(_units[0], 88.0)
	_call(_units[1], 78.0)
	var arrived := {}
	for frame: int in 2400:
		await physics_frame
		for unit: AuirelPoliceUnit in _units:
			if unit.progress > 60.0 and unit.progress < 100.0 and unit.car.is_stopped():
				arrived[unit] = true
		if arrived.size() == 2:
			break
	_check(arrived.size() == 2, "Both cruisers on a call pass the same car (%d of 2)" % arrived.size())
	_check(_parked.global_position.distance_to(from) < 0.4
		and is_equal_approx(health, _units[0].car.damage.health + _units[1].car.damage.health), "They touch nothing")


func _check_closed_road() -> void:
	# The convoy may be unloading, so take the crew back first.
	var unit := _units[0]
	for frame: int in 4000:
		await physics_frame
		if unit.state == AuirelPoliceUnit.State.ON_SCENE:
			unit._head_back()
		if unit.state == AuirelPoliceUnit.State.PATROL:
			break
	_check(unit.state == AuirelPoliceUnit.State.PATROL, "The crew boards again")
	await _use([unit])
	_place(_parked, 44.0, PI / 2.0, 2.25)
	_start(unit, 16.0)
	var arrivals := unit.arrival_count
	await _frames(2)
	_call(unit, 100.0)
	var on_foot := false
	for frame: int in 1500:
		await physics_frame
		if unit.arrival_count > arrivals:
			on_foot = unit.crew.all(func(officer: AuirelPoliceOfficer) -> bool: return officer.seat_index < 0)
			break
	_check(on_foot and unit.progress < 44.0, "A crew stopped by a closed road continues on foot")
