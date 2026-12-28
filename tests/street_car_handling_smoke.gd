extends SceneTree
## Player handling, traffic limits, and tire effects on an empty plane.
## Run with --headless --fixed-fps 60 --script res://tests/street_car_handling_smoke.gd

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
	_add_box(world, Vector3(600, 1, 600), Vector3(0, -0.5, 0))
	_add_box(world, Vector3(20, 4, 1), Vector3(-60, 2, 40))
	var car := (load("res://scenes/vehicles/street_car.tscn") as PackedScene).instantiate() as StreetCar
	world.add_child(car)
	_check_body(car)

	await _start(car, Vector3.ZERO)
	await _drive(car, 300, 1.0, 0.0)
	var traffic_speed := car.forward_speed()
	_check(traffic_speed <= StreetCar.FORWARD_LIMIT, "Traffic keeps its cautious top speed (%.1f m/s)" % traffic_speed)

	car.claim_for_player()
	await _start(car, Vector3.ZERO)
	_check(car.visuals.rotation.is_zero_approx(), "A standing car sits level on its springs")
	var dial_at_rest := (car.visuals.model.get_node("Interior/Speedometer") as Node3D).rotation.z
	var revs := 0.0
	var shifted := false
	for frame: int in 300:
		car.set_drive(1.0, 0.0)
		await physics_frame
		shifted = shifted or car.audio._rpm < revs - 0.05
		revs = maxf(revs, car.audio._rpm)
	var player_speed := car.forward_speed()
	_check(player_speed > traffic_speed + 2.0 and player_speed <= StreetCar.PLAYER_FORWARD_LIMIT,
		"The player's car outruns traffic (%.1f m/s)" % player_speed)
	var speedometer := car.visuals.model.get_node("Interior/Speedometer") as Node3D
	_check(speedometer.rotation.z > dial_at_rest + 1.5, "The speedometer needle climbs with speed")
	_check(shifted, "Engine revs fall at an upshift")
	_check(car._tire_effects.mark_count() == 0, "Straight driving leaves no skid marks")
	var tilt := await _drive(car, 120, 1.0, 1.0)
	_check(tilt < 8.0, "A full turn at speed keeps the car on its wheels (%.1f degrees)" % tilt)

	await _start(car, Vector3.ZERO)
	await _drive(car, 150, 1.0, 0.0)
	var start := car.global_position
	while car.forward_speed() > 0.5:
		await _drive(car, 1, -1.0, 0.0)
	var distance := start.distance_to(car.global_position)
	_check(distance > 4.0 and distance < 14.0, "The foot brake stops the car progressively (%.1f m)" % distance)

	await _start(car, Vector3.ZERO)
	await _drive(car, 150, 1.0, 0.0)
	var heading := car.global_basis.z
	tilt = await _drive(car, 100, 0.0, 1.0, true)
	var turned := rad_to_deg(heading.angle_to(car.global_basis.z))
	_check(turned > 30.0 and tilt < 10.0, "The handbrake swings the car around (%.0f degrees)" % turned)
	_check(car._tire_effects.mark_count() > 5, "Sliding tires leave skid marks")

	var crashes: Array[float] = []
	car.crashed.connect(func(speed: float) -> void: crashes.append(speed))
	await _start(car, Vector3(-60, 0, 0))
	await _drive(car, 300, 1.0, 0.0)
	_check(crashes.size() == 1 and car.audio._impact != null and car.damage.health < StreetCarDamage.MAX_HEALTH,
		"Hitting a wall damages the car and plays one crash")
	print("Street car handling: %d failure(s)" % _failures)
	quit(mini(_failures, 1))


func _check_body(car: StreetCar) -> void:
	var source := load("res://assets/vehicles/street_car/street_car.glb").instantiate() as Node3D
	var imported := (source.find_child("Body", true, false) as MeshInstance3D).mesh as ArrayMesh
	var original := MeshLods.read(imported, 0)
	source.free()
	var body := (car.visuals.model.get_node("Body") as MeshInstance3D).mesh as ArrayMesh
	_check(not original.is_empty() and MeshLods.read(body, 0).size() == original.size(),
		"The rebuilt body keeps its imported detail levels")
	var pale := 0
	for index: int in body.get_surface_count():
		if body.surface_get_material(index).resource_name != "M_Headliner":
			continue
		var arrays := body.surface_get_arrays(index)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for vertex: int in (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array):
			# Only the wheel tubs reach past the painted sides.
			if absf(vertices[vertex].x) > 0.915:
				pale += 1
	_check(pale == 0, "No pale lining shows around the wheels")


func _start(car: StreetCar, point: Vector3) -> void:
	car.place_on_road(Transform3D(Basis.IDENTITY, point + Vector3.UP * 0.05))
	car.start_engine()
	await _drive(car, 60, 0.0, 0.0)


## Returns the largest chassis tilt in degrees.
func _drive(car: StreetCar, frames: int, throttle: float, steer: float, handbrake: bool = false) -> float:
	var tilt := 0.0
	for frame: int in frames:
		car.set_drive(throttle, steer, handbrake)
		await physics_frame
		tilt = maxf(tilt, rad_to_deg(car.global_basis.y.angle_to(Vector3.UP)))
	return tilt


func _add_box(parent: Node3D, size: Vector3, center: Vector3) -> void:
	var body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	collision.shape = box
	body.add_child(collision)
	body.position = center
	parent.add_child(body)
