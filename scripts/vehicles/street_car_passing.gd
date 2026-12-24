class_name StreetCarPassing
extends RefCounted
## Lets a traffic car drive around vehicles standing in its lane, using the
## oncoming side once no other car can reach that stretch in time.

const SIDE_STEP := 3.3
const PACE := 3.6
const PATIENCE := 3.0
const LANE_HALF_WIDTH := 1.6
## Centre to centre. Leaves enough road to steer out behind a standing car.
const STOP_BEHIND := 12.0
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


func update(car: StreetCar, lane: Path3D, progress: float, delta: float) -> void:
	room = INF
	pace = INF
	var ahead := _cars_in_lane(car, lane, progress)
	if _passing:
		_continue_pass(ahead)
	else:
		_look_for_gap(car, lane, progress, ahead, delta)
	shift = move_toward(shift, SIDE_STEP if _passing else 0.0, delta * 2.4)
	var aside := car.global_position - _point(lane, progress)
	_out_of_lane = shift > 0.1 or (_out_of_lane and absf(aside.dot(Vector3.UP.cross(_heading(lane, progress)))) > 0.5)
	if _out_of_lane:
		pace = minf(pace, PACE)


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
		_passing = true


func _look_for_gap(car: StreetCar, lane: Path3D, progress: float, ahead: Array[Dictionary], delta: float) -> void:
	var last := 0.0
	for other: Dictionary in ahead:
		if other.gap < 2.0 or not other.standing:
			continue
		if last == 0.0:
			room = other.gap - STOP_BEHIND
		elif other.gap - last > QUEUE_GAP:
			break
		last = other.gap
	if last == 0.0 or not car.is_stopped():
		_waited = 0.0
		return
	_waited += delta
	if _waited < PATIENCE:
		return
	_waited = PATIENCE - 0.5 # Look again shortly if the road is not clear.
	if last <= MAX_QUEUE and _road_is_clear(car, lane, progress, last + CLEAR_AHEAD + 2.0):
		_passing = true
		_waited = 0.0
		room = INF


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
		aside.y = 0.0
		if aside.length() < LANE_HALF_WIDTH and gap > -CLEAR_AHEAD - 1.0 and gap < MAX_QUEUE + SCAN:
			found.append({"gap": gap, "standing": other.linear_velocity.length() < 0.4})
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.gap < b.gap)
	return found


func _road_is_clear(car: StreetCar, lane: Path3D, progress: float, distance: float) -> bool:
	if StreetCrossings.busy_between(car, lane, progress, distance):
		return false
	var heading := _heading(lane, progress)
	var path := PackedVector3Array()
	var step := 0.0
	while step <= distance:
		if heading.dot(_heading(lane, progress + step)) < 0.96:
			return false # Never pull out in a bend.
		path.append(_point(lane, progress + step) + Vector3.UP.cross(heading) * SIDE_STEP)
		step += 2.0
	var seconds := distance / PACE + 1.5
	var length := lane.curve.get_baked_length()
	for other: StreetCar in car.get_tree().get_nodes_in_group(StreetCar.VEHICLE_GROUP):
		if other == car:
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
