class_name StreetCrossings
extends RefCounted
## Auirel's two painted crossings and the right of way on them: cars stop for
## people already crossing, and people let a car that is too close go first.

const WALKER_GROUP := &"street_walkers"
## Road area of each crossing, from curb to curb.
const AREAS: Array[Rect2] = [Rect2(-41.8, -0.4, 6.0, 10.0), Rect2(24.6, -0.4, 6.0, 10.0)]
const CAR_HALF_LENGTH := 2.4
const STOP_GAP := 0.6
const LOOK_AHEAD := 13.0
const YIELD_SECONDS := 2.2


static func contains(point: Vector2) -> bool:
	return area_at(point) >= 0


static func area_at(point: Vector2) -> int:
	for index: int in AREAS.size():
		if AREAS[index].has_point(point):
			return index
	return -1


## Room left before a crossing somebody is using, or INF when the way is free.
## A car whose front is already on the crossing drives on and clears it.
static func room_to_stop(vehicle: StreetCar, lane: Path3D, progress: float) -> float:
	var busy: Array[Rect2] = []
	for area: Rect2 in AREAS:
		if _in_use(vehicle, area):
			busy.append(area)
	if busy.is_empty():
		return INF
	var ahead := CAR_HALF_LENGTH
	while ahead <= LOOK_AHEAD:
		var point := lane.to_global(lane.curve.sample_baked(fposmod(progress + ahead, lane.curve.get_baked_length()), true))
		for area: Rect2 in busy:
			if area.has_point(Vector2(point.x, point.z)):
				return INF if ahead <= CAR_HALF_LENGTH else ahead - CAR_HALF_LENGTH - STOP_GAP
		ahead += 0.4
	return INF


## True when somebody is on a crossing within `distance` ahead in the lane.
static func busy_between(vehicle: StreetCar, lane: Path3D, progress: float, distance: float) -> bool:
	for area: Rect2 in AREAS:
		if not _in_use(vehicle, area):
			continue
		var ahead := 0.0
		while ahead <= distance:
			var point := lane.to_global(lane.curve.sample_baked(fposmod(progress + ahead, lane.curve.get_baked_length()), true))
			if area.has_point(Vector2(point.x, point.z)):
				return true
			ahead += 1.0
	return false


static func _in_use(vehicle: StreetCar, area: Rect2) -> bool:
	for walker: AuirelAmbientActor in vehicle.get_tree().get_nodes_in_group(WALKER_GROUP):
		if walker.mode != &"dead" and area.has_point(Vector2(walker.global_position.x, walker.global_position.z)):
			return true
	return false


## True while someone about to step from `from` to `next` should wait at the curb.
static func must_wait(tree: SceneTree, from: Vector3, next: Vector3) -> bool:
	var index := area_at(Vector2(next.x, next.z))
	if index < 0 or contains(Vector2(from.x, from.z)):
		return false
	var reach := AREAS[index].grow(CAR_HALF_LENGTH)
	for car: StreetCar in tree.get_nodes_in_group(StreetCar.VEHICLE_GROUP):
		var velocity := car.linear_velocity
		if velocity.length() < 0.5:
			continue # Parked, or already waiting for people to cross.
		for step: int in 5:
			var at := car.global_position + velocity * (YIELD_SECONDS * step / 4.0)
			if reach.has_point(Vector2(at.x, at.z)):
				return true
	return false
