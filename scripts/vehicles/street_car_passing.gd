class_name StreetCarPassing
extends RefCounted
## Lets a traffic or police car drive around vehicles standing in its lane, using
## the oncoming side once no other car can reach that stretch in time. It backs
## up first when one stands too close to steer around.

const SIDE_STEP := 3.3
## As far over as the road allows. A car that needs more closes the road.
const MAX_SIDE_STEP := 5.2
const SIDE_ROOM := 1.4
const PACE := 3.6
const HURRY_PACE := 6.5
const PATIENCE := 3.0
const LANE_HALF_WIDTH := 0.8
const CAR_HALF_WIDTH := 0.92
const CAR_HALF_LENGTH := 2.4
## Centre to centre. Leaves enough road to steer out behind a standing car.
const STOP_BEHIND := 12.0
## Closer than this a car backs up, or stays when it cannot.
const BACK_UP_WITHIN := 10.0
const TOO_CLOSE := 7.5
const CLEAR_AHEAD := 6.5
const QUEUE_GAP := 12.0
const MAX_QUEUE := 30.0
const FASTEST_CAR := 12.0
## Average speed of a standing car that decides to pull out.
const PULLING_OUT := 5.0
const SCAN := 24.0

var shift := 0.0
## Room to the vehicle standing ahead, or INF.
var room := INF
var pace := INF
## The car should reverse instead of following the lane; see back_up.
var backing := false
## For cars on a call: less waiting, and faster once alongside.
var hurry := false
var _step := SIDE_STEP
var _waited := 0.0
var _passing := false
## Set until the car is really back in its lane, not just steering for it.
var _out_of_lane := false


func active() -> bool:
	return _passing or _out_of_lane


## Lane distance of the car. While it is out of its lane the nearest lane point
## can belong to the oncoming side, so follow the lane from the last one.
func track(car: StreetCar, lane: Path3D, progress: float) -> float:
	if not active():
		return lane.curve.get_closest_offset(lane.to_local(car.global_position))
	var offset := car.global_position - _point(lane, progress)
	return fposmod(progress + offset.dot(_heading(lane, progress)), lane.curve.get_baked_length())


## `until` is the distance to the car's own stop: it does not pass a vehicle
## standing at or beyond that.
func update(car: StreetCar, lane: Path3D, progress: float, delta: float, until: float = INF) -> void:
	room = INF
	pace = INF
	var ahead := _cars_in_lane(car, lane, progress)
	if _passing:
		_continue_pass(ahead)
	else:
		_look_for_gap(car, lane, progress, ahead, delta, until)
	shift = move_toward(shift, _step if _passing else 0.0, delta * 2.4)
	var aside := car.global_position - _point(lane, progress)
	_out_of_lane = shift > 0.1 or (_out_of_lane and absf(aside.dot(Vector3.UP.cross(_heading(lane, progress)))) > 0.5)
	if _out_of_lane:
		pace = minf(pace, HURRY_PACE if hurry and _passing and shift >= _step else PACE)


func back_up(car: StreetCar) -> void:
	car.set_drive(-0.45, 0.0)
	car.visuals.indicator = 0


func _continue_pass(ahead: Array[Dictionary]) -> void:
	_passing = false
	for other: Dictionary in ahead:
		var gap: float = other.gap
		if gap < -CLEAR_AHEAD or gap > STOP_BEHIND + 2.0:
			continue
		if not other.standing:
			if gap > CLEAR_AHEAD:
				continue # It has pulled away, so fall in behind it.
			if gap > -2.0:
				pace = 0.0 # Let it leave before moving back into the lane.
		_step = clampf(other.left + SIDE_ROOM, _step, MAX_SIDE_STEP)
		_passing = true


func _look_for_gap(car: StreetCar, lane: Path3D, progress: float, ahead: Array[Dictionary], delta: float,
		until: float) -> void:
	var first := 0.0
	var last := 0.0
	var step := SIDE_STEP
	var standing: Array[StreetCar] = []
	for other: Dictionary in ahead:
		if other.gap < 2.0 or not other.standing:
			continue
		if other.gap + CLEAR_AHEAD > until:
			break
		if last == 0.0:
			first = other.gap
			room = first - STOP_BEHIND
		elif other.gap - last > QUEUE_GAP:
			break
		last = other.gap
		step = maxf(step, other.left + SIDE_ROOM)
		standing.append(other.car)
	var patience := 1.0 if hurry else PATIENCE
	if backing:
		backing = last > 0.0 and first < STOP_BEHIND and _is_clear_behind(car)
		_waited = patience - 0.5
		return
	if last == 0.0 or not car.is_stopped():
		_waited = 0.0
		return
	_waited += delta
	if _waited < patience:
		return
	_waited = patience - 0.5 # Look again shortly if the road is not clear.
	if last > MAX_QUEUE or step > MAX_SIDE_STEP:
		return
	if first < BACK_UP_WITHIN and _is_clear_behind(car):
		backing = true
	elif first > TOO_CLOSE and _road_is_clear(car, lane, progress, last + CLEAR_AHEAD + 2.0, step, standing):
		_passing = true
		_step = step
		_waited = 0.0
		room = INF


static func _is_clear_behind(car: StreetCar) -> bool:
	return not car.test_move(car.global_transform, car.global_basis.z * -1.2, null, 0.02)


## Vehicles in this lane from just behind to `SCAN` ahead, nearest first.
func _cars_in_lane(car: StreetCar, lane: Path3D, progress: float) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var length := lane.curve.get_baked_length()
	for other: StreetCar in car.get_tree().get_nodes_in_group(StreetCar.VEHICLE_GROUP):
		if other == car:
			continue
		var at := lane.curve.get_closest_offset(lane.to_local(other.global_position))
		var gap := wrapf(at - progress, -length * 0.5, length * 0.5)
		var aside := other.global_position - _point(lane, at)
		# A car can stand at any angle, so measure how much of the lane it covers.
		var left := Vector3.UP.cross(_heading(lane, at))
		var middle := aside.dot(left)
		var reach := absf(other.global_basis.z.dot(left)) * CAR_HALF_LENGTH + absf(other.global_basis.x.dot(left)) * CAR_HALF_WIDTH
		if absf(middle) < LANE_HALF_WIDTH + reach and gap > -CLEAR_AHEAD - 1.0 and gap < MAX_QUEUE + SCAN:
			found.append({"car": other, "gap": gap, "left": middle + reach, "standing": other.linear_velocity.length() < 0.4})
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.gap < b.gap)
	return found


func _road_is_clear(car: StreetCar, lane: Path3D, progress: float, distance: float, side: float,
		standing: Array[StreetCar]) -> bool:
	if StreetCrossings.busy_between(car, lane, progress, distance):
		return false
	var heading := _heading(lane, progress)
	var path := PackedVector3Array()
	var step := 0.0
	while step <= distance:
		if heading.dot(_heading(lane, progress + step)) < 0.96:
			return false # Never pull out in a bend.
		path.append(_point(lane, progress + step) + Vector3.UP.cross(heading) * side)
		step += 2.0
	var seconds := distance / PACE + 1.5
	var length := lane.curve.get_baked_length()
	for other: StreetCar in car.get_tree().get_nodes_in_group(StreetCar.VEHICLE_GROUP):
		if other == car or other in standing:
			continue
		var at := lane.curve.get_closest_offset(lane.to_local(other.global_position))
		var speed := PULLING_OUT if other.is_stopped() else FASTEST_CAR
		var reach := 0.0
		while reach <= seconds * speed:
			# Lane traffic follows the loop; only the oncoming side matters.
			if heading.dot(_heading(lane, at + reach)) < 0.5 and _touches(path, _point(lane, fposmod(at + reach, length))):
				return false
			reach += 3.0
		for second: int in 5:
			if _touches(path, other.global_position + other.linear_velocity * second):
				return false
	return true


static func _touches(path: PackedVector3Array, point: Vector3) -> bool:
	for spot: Vector3 in path:
		if Vector2(spot.x - point.x, spot.z - point.z).length() < 2.6:
			return true
	return false


static func _point(lane: Path3D, distance: float) -> Vector3:
	return lane.to_global(lane.curve.sample_baked(fposmod(distance, lane.curve.get_baked_length()), true))


static func _heading(lane: Path3D, distance: float) -> Vector3:
	var heading := _point(lane, distance + 0.5) - _point(lane, distance - 0.5)
	heading.y = 0.0
	return heading.normalized()
