extends SceneTree
## Traffic drives around a car left in its lane, and waits for oncoming cars.
## Run with --headless --fixed-fps 60 --script res://tests/street_car_passing_smoke.gd

const APPROACH := 26.0
const TIME_LIMIT := 1500

var _failures := 0
var _lane: Path3D
var _car: StreetCar
var _parked: StreetCar
var _oncoming: StreetCar


func _initialize() -> void:
	_run.call_deferred()


func _check(passed: bool, label: String) -> void:
	print(("PASS: " if passed else "FAIL: ") + label)
	if not passed:
		_failures += 1


func _run() -> void:
	change_scene_to_file("res://scenes/levels/auirel.tscn")
	await scene_changed
	await current_scene.get_node("Population").population_ready
	for frame: int in 10:
		await physics_frame
	_lane = current_scene.get_node("Vehicles/DistrictLane") as Path3D
	_car = _lane.car
	_parked = current_scene.find_child("ParkedCar", true, false) as StreetCar
	current_scene.get_node("Population").process_mode = Node.PROCESS_MODE_DISABLED
	current_scene.get_node("PoliceDispatch").process_mode = Node.PROCESS_MODE_DISABLED
	for vehicle: StreetCar in get_nodes_in_group(StreetCar.VEHICLE_GROUP):
		if vehicle != _car and vehicle != _parked:
			_oncoming = vehicle
			vehicle.remove_from_group(StreetCar.VEHICLE_GROUP)
			vehicle.freeze = true
			vehicle.global_position = Vector3(0, -60, 0)
	await _check_pass(44.0, "eastbound on the main street")
	await _check_pass(112.0, "on the avenue")
	await _check_pass(215.0, "westbound on the main street")
	await _check_pass(44.0, "left at its bumper", 5.4)
	await _check_waits()
	print("Street car passing smoke: %d failure(s)" % _failures)
	quit(mini(_failures, 1))


func _place(vehicle: StreetCar, distance: float) -> void:
	var point: Vector3 = _lane._point(distance)
	var heading: Vector3 = (_lane._point(distance + 1.0) - point).normalized()
	vehicle.place_on_road(Transform3D(Basis(Vector3.UP, atan2(heading.x, heading.z)), point + Vector3.UP * 0.055))


func _set_up(blocked_at: float, approach: float = APPROACH) -> void:
	_place(_parked, blocked_at)
	_place(_car, blocked_at - approach)
	_lane._progress = blocked_at - approach
	_lane._passing = StreetCarPassing.new()


func _check_pass(blocked_at: float, label: String, approach: float = APPROACH) -> void:
	_set_up(blocked_at, approach)
	var parked_from := _parked.global_position
	var health := _car.damage.health
	var frames := 0
	while frames < TIME_LIMIT and _lane._progress < blocked_at + 20.0:
		await physics_frame
		frames += 1
	var aside: float = Vector2(_car.global_position.x - _lane._point(_lane._progress).x,
		_car.global_position.z - _lane._point(_lane._progress).z).length()
	_check(frames < TIME_LIMIT and aside < 1.0, "Traffic passes a standing car %s and returns to its lane (%.1f s, %.2f m)" % [label, frames / 60.0, aside])
	_check(is_equal_approx(_car.damage.health, health) and _parked.global_position.distance_to(parked_from) < 0.4,
		"It touches nothing %s" % label)


func _check_waits() -> void:
	_set_up(44.0)
	_oncoming.add_to_group(StreetCar.VEHICLE_GROUP)
	_oncoming.freeze = false
	# Standing on the oncoming side, right where the pass would go.
	_place(_oncoming, _lane.curve.get_closest_offset(_lane.to_local(Vector3(6.0, 0.0, 2.7))))
	var pulled_out := false
	for frame: int in 900:
		await physics_frame
		pulled_out = pulled_out or _lane._passing.shift > 0.0
	_check(not pulled_out and _car.is_stopped(), "Traffic waits while the oncoming side is taken")
	_oncoming.global_position = Vector3(0, -60, 0)
	_oncoming.freeze = true
	_oncoming.remove_from_group(StreetCar.VEHICLE_GROUP)
	var passed := false
	for frame: int in TIME_LIMIT:
		await physics_frame
		passed = passed or _lane._progress > 60.0
	_check(passed, "It goes once the oncoming side is free")
