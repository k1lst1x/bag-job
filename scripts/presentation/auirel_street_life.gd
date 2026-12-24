class_name AuirelStreetLife
extends Node3D
## Cars and passers-by on the streets the player can see but never reach.
## Pure decoration without physics or navigation, drawn as one batch per model.

const LIBRARY := "res://assets/levels/jewelry_district/street_life/"
const SHADER := preload("res://scripts/presentation/street_life.gdshader")
const PAVEMENT := 0.144
## One batch spans the whole district, so without its own layer every indoor lamp
## would draw the entire crowd into its shadow map.
const LAYER := 1 << 15
const CAR_SPACING := 7.0
const CAR_ACCELERATION := 2.4
const PANIC_RADIUS := 75.0
const PANIC_TIME := 14.0
const PANIC_PACE := 2.6

## Corner points as (x, corner radius, z). Lanes keep right and never cross each
## other or the DistrictLane used by the physical traffic and police.
const CAR_LOOPS := [
	[Vector3(-55.9, 4.4, -118), Vector3(-55.9, 5, -53.4), Vector3(48.1, 5, -53.4), Vector3(48.1, 4.8, -118),
		Vector3(38.3, 4.8, -118), Vector3(38.3, 3, -58.8), Vector3(-47, 3, -58.8), Vector3(-47, 4.4, -118)],
	[Vector3(-47, 4.4, 111), Vector3(-47, 3, 52.5), Vector3(38.3, 3, 52.5), Vector3(38.3, 4.8, 111),
		Vector3(48.1, 4.8, 111), Vector3(48.1, 5, 47.1), Vector3(-55.9, 5, 47.1), Vector3(-55.9, 4.4, 111)],
]
## Pavements around whole blocks, clear of lamps, planters and walls. The last two
## squeeze between lamps and planters, so nobody overtakes there.
const NARROW_WALK_LOOPS := 2
const STEADY_WALKERS := 4
const WALK_LOOPS := [
	[Vector3(-60.9, 1.2, -47.2), Vector3(-60.9, 1.2, 41.6), Vector3(-75.4, 1.2, 41.6), Vector3(-75.4, 1.2, -47.2)],
	[Vector3(-62.2, 1.2, 40.6), Vector3(-62.2, 1.2, -46.2), Vector3(-77.0, 1.2, -46.2), Vector3(-77.0, 1.2, 40.6)],
	[Vector3(54.0, 1.2, 41.6), Vector3(54.0, 1.2, -46.6), Vector3(76.0, 1.2, -46.6), Vector3(76.0, 1.2, 41.6)],
	[Vector3(55.2, 1.2, -45.4), Vector3(55.2, 1.2, 40.6), Vector3(78.4, 1.2, 40.6), Vector3(78.4, 1.2, -45.4)],
	[Vector3(-35, 1.2, -62.95), Vector3(29, 1.2, -62.95), Vector3(29, 1.2, -82.6), Vector3(-35, 1.2, -82.6)],
	[Vector3(34.6, 1.0, 56.66), Vector3(-31.5, 1.2, 56.66), Vector3(-31.5, 1.2, 76.2), Vector3(34.6, 1.2, 76.2)],
]
## Model, the pace its clip was animated for, and which side of the path it keeps.
## Everyone in the middle shares one pace, so only the slow and the fast get passed.
const WALKERS := [
	["regular_citizen", 1.0, 0.0], ["office_worker", 1.08, 0.0], ["regular_citizen_2", 0.95, 0.0],
	["courier", 0.89, 0.0], ["elderly_man", 0.43, -0.34], ["jogger", 2.7, 0.34],
]
const CLOTHES := [
	Color(1, 1, 1), Color(0.72, 0.80, 0.98), Color(0.98, 0.78, 0.68), Color(0.76, 0.94, 0.78),
	Color(0.62, 0.62, 0.68), Color(1, 0.92, 0.70), Color(0.86, 0.72, 0.92),
]

@export_range(0, 12) var cars_per_loop := 6
@export_range(0, 14) var walkers_per_loop := 7

var movers: Array[Mover] = []
var _cars: MultiMesh
var _crowds: Array[MultiMesh] = []


class Track:
	var curve: Curve3D
	var length: float
	var pace_limits := PackedFloat32Array()


class Mover:
	var track: Track
	var distance: float
	var speed: float
	var pace: float
	var stride := 1.0
	var side := 0.0
	var phase := 0.0
	var tint: Color
	var batch: MultiMesh
	var slot: int
	var is_car: bool
	var ahead: Mover
	var fear := 0.0
	var position: Vector3


func _ready() -> void:
	if not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		set_process(false)
		return
	var random := RandomNumberGenerator.new()
	random.seed = 7
	_add_cars(random)
	_add_walkers(random)
	advance(0.0)
	for lamp: Node in get_tree().get_nodes_in_group(&"auirel_lamps"):
		(lamp as Light3D).shadow_caster_mask &= ~LAYER
	var population := get_node_or_null("../Population")
	if population != null:
		population.gunfire_reported.connect(func(origin: Vector3, _suspect: CharacterBody3D) -> void: scare(origin))


func _process(delta: float) -> void:
	advance(minf(delta, 0.1))


func _exit_tree() -> void:
	for mover: Mover in movers:
		mover.ahead = null # Each loop refers back to itself.
	movers.clear()


func scare(origin: Vector3) -> void:
	for mover: Mover in movers:
		if not mover.is_car and mover.position.distance_to(to_local(origin)) < PANIC_RADIUS:
			mover.fear = PANIC_TIME


func advance(delta: float) -> void:
	for mover: Mover in movers:
		if mover.is_car:
			var gap := INF
			if mover.ahead != mover:
				gap = fposmod(mover.ahead.distance - mover.distance, mover.track.length)
			_drive(mover, gap, delta)
		else:
			mover.fear = maxf(0.0, mover.fear - delta)
			var hurry := PANIC_PACE if mover.fear > 0.0 else 1.0
			mover.speed = move_toward(mover.speed, minf(mover.pace * hurry, 4.0), delta * 3.0)
			mover.phase = fposmod(mover.phase + mover.speed * delta / mover.stride, 1.0)
		mover.distance = fposmod(mover.distance + mover.speed * delta, mover.track.length)
		_place(mover)


func _drive(mover: Mover, gap: float, delta: float) -> void:
	var limits := mover.track.pace_limits
	var target := minf(mover.pace, limits[int(mover.distance) % limits.size()])
	target = minf(target, sqrt(2.0 * CAR_ACCELERATION * maxf(0.0, gap - CAR_SPACING)))
	mover.speed = move_toward(mover.speed, target, delta * CAR_ACCELERATION * (1.6 if target < mover.speed else 0.7))


func _place(mover: Mover) -> void:
	var curve := mover.track.curve
	mover.position = curve.sample_baked(mover.distance)
	var reach := 1.3 if mover.is_car else 0.3
	var front := curve.sample_baked(fposmod(mover.distance + reach, mover.track.length))
	var back := curve.sample_baked(fposmod(mover.distance - reach, mover.track.length))
	var heading := front - back
	var facing := Basis(Vector3.UP, atan2(heading.x, heading.z))
	mover.batch.set_instance_transform(mover.slot, Transform3D(facing, (front + back) * 0.5 + facing.x * mover.side))
	mover.batch.set_instance_custom_data(mover.slot, Color(mover.phase, mover.tint.r, mover.tint.g, mover.tint.b))


func _add_cars(random: RandomNumberGenerator) -> void:
	_cars = _add_batch(load(LIBRARY + "street_car.res"), cars_per_loop * CAR_LOOPS.size(), 0.62)
	var slot := 0
	for corners: Array in CAR_LOOPS:
		var track := _make_track(corners, 0.03)
		_limit_pace(track)
		var line: Array[Mover] = []
		for index: int in cars_per_loop:
			var mover := _add_mover(track, _cars, slot, true)
			mover.distance = track.length * (index + random.randf_range(-0.28, 0.28)) / cars_per_loop
			mover.pace = random.randf_range(7.5, 10.5)
			mover.tint = StreetCarVisuals.COLORS[(slot * 3 + 5) % StreetCarVisuals.COLORS.size()]
			line.append(mover)
			slot += 1
		_chain(line)


func _add_walkers(random: RandomNumberGenerator) -> void:
	var kinds := PackedInt32Array()
	var counts := PackedInt32Array()
	counts.resize(WALKERS.size())
	for person: int in walkers_per_loop * WALK_LOOPS.size():
		var narrow := person / walkers_per_loop >= WALK_LOOPS.size() - NARROW_WALK_LOOPS
		var kind := person % (STEADY_WALKERS if narrow else WALKERS.size())
		kinds.append(kind)
		counts[kind] += 1
	var strides := PackedFloat32Array()
	for index: int in WALKERS.size():
		var mesh := load(LIBRARY + WALKERS[index][0] + ".res") as ArrayMesh
		_crowds.append(_add_batch(mesh, counts[index], 0.12))
		strides.append(WALKERS[index][1] * float(mesh.get_meta(&"cycle")))
	var used := PackedInt32Array()
	used.resize(WALKERS.size())
	var person := 0
	for corners: Array in WALK_LOOPS:
		var track := _make_track(corners, PAVEMENT)
		var shared_pace := random.randf_range(0.92, 1.08)
		for index: int in walkers_per_loop:
			var kind := kinds[person]
			var mover := _add_mover(track, _crowds[kind], used[kind], false)
			used[kind] += 1
			mover.distance = track.length * (index + random.randf_range(-0.35, 0.35)) / walkers_per_loop
			mover.side = WALKERS[kind][2]
			mover.pace = shared_pace if is_zero_approx(mover.side) else float(WALKERS[kind][1])
			mover.stride = strides[kind]
			mover.phase = random.randf()
			mover.tint = CLOTHES[random.randi() % CLOTHES.size()]
			mover.speed = mover.pace
			person += 1


func _add_mover(track: Track, batch: MultiMesh, slot: int, is_car: bool) -> Mover:
	var mover := Mover.new()
	mover.track = track
	mover.batch = batch
	mover.slot = slot
	mover.is_car = is_car
	movers.append(mover)
	return mover


func _chain(line: Array[Mover]) -> void:
	for index: int in line.size():
		line[index].ahead = line[(index + 1) % line.size()]


func _add_batch(mesh: ArrayMesh, count: int, gloss: float) -> MultiMesh:
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter(&"gloss", gloss)
	if mesh.has_meta(&"positions"):
		var positions := mesh.get_meta(&"positions") as Texture2D
		material.set_shader_parameter(&"animated", true)
		material.set_shader_parameter(&"frames", float(positions.get_height()))
		material.set_shader_parameter(&"positions", positions)
		material.set_shader_parameter(&"normals", mesh.get_meta(&"normals"))
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = mesh
	batch.instance_count = count
	var view := MultiMeshInstance3D.new()
	view.multimesh = batch
	view.material_override = material
	view.layers = LAYER
	view.custom_aabb = AABB(Vector3(-140, -0.5, -125), Vector3(282, 3, 243))
	add_child(view)
	return batch


## A closed path with rounded corners.
static func _make_track(corners: Array, height: float) -> Track:
	var curve := Curve3D.new()
	curve.bake_interval = 0.25
	for index: int in corners.size() + 1:
		var corner: Vector3 = corners[index % corners.size()]
		var before: Vector3 = corners[posmod(index - 1, corners.size())]
		var after: Vector3 = corners[(index + 1) % corners.size()]
		var at := Vector3(corner.x, height, corner.z)
		var inward := (Vector3(before.x, height, before.z) - at).normalized()
		var outward := (Vector3(after.x, height, after.z) - at).normalized()
		curve.add_point(at + inward * corner.y, Vector3.ZERO, -inward * corner.y * 0.55)
		if index < corners.size():
			curve.add_point(at + outward * corner.y, -outward * corner.y * 0.55, Vector3.ZERO)
	var track := Track.new()
	track.curve = curve
	track.length = curve.get_baked_length()
	return track


## Speed limits per metre: slow through bends, with room to brake before them.
static func _limit_pace(track: Track) -> void:
	var count := int(track.length)
	track.pace_limits.resize(count)
	for metre: int in count:
		var here := track.curve.sample_baked(metre)
		var near := track.curve.sample_baked(fposmod(metre + 2.0, track.length))
		var far := track.curve.sample_baked(fposmod(metre + 4.0, track.length))
		track.pace_limits[metre] = lerpf(14.0, 3.4, clampf((near - here).angle_to(far - near) / 0.35, 0.0, 1.0))
	for step: int in count * 2:
		var metre := posmod(-step, count)
		var next: float = track.pace_limits[(metre + 1) % count]
		track.pace_limits[metre] = minf(track.pace_limits[metre], sqrt(next * next + 2.0 * CAR_ACCELERATION))
