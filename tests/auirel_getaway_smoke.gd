extends SceneTree
## Godot --headless --fixed-fps 60 --path . --script res://tests/auirel_getaway_smoke.gd
## Whole job: bag every ring in the store, load one car, leave by the west exit.

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	create_timer(240.0).timeout.connect(func() -> void:
		push_error("FAIL: Auirel getaway check timed out")
		quit(1))
	change_scene_to_file("res://scenes/levels/auirel.tscn")
	await scene_changed
	var level := current_scene
	var player := level.get_node("TestPlayer") as CharacterBody3D
	var population := level.get_node("Population")
	var getaway := level.get_node("Getaway") as AuirelGetaway
	var results := level.get_node("HeistResults") as HeistResults
	var bags := level.get_node("JewelryBags")
	var car := level.get_node("Vehicles/ParkedCar") as StreetCar
	var carrier := player.get_node("Camera3D/LootCarrier") as LootCarrier
	player.set_physics_process(false)
	if not population.ready_to_live:
		await population.population_ready
	population.set_physics_process(false)
	for resident: AuirelAmbientActor in population.actors.values():
		resident.set_physics_process(false)

	var start := player.global_position
	player.global_position = Vector3(-41, 0.03, 4)
	await _frames(200)
	_check(not getaway.finished, "An empty-handed player cannot finish the job")

	# Fill bags the way a player does: one bag on the back until it is full.
	player.global_position = start
	await _frames(3)
	var total := 0
	var trays := 0
	for display: Node in level.get_node("Furniture/Showroom").get_children():
		if display is AuirelDisplayCase:
			display.break_glass()
	await _frames(3)
	var slot := 0
	var pickups: Array[AuirelJewelryPickup] = []
	_collect_pickups(level.get_node("Furniture/Showroom"), pickups)
	for pickup: AuirelJewelryPickup in pickups:
		if pickup.kind != &"ring":
			continue
		trays += 1
		total += pickup.quantity
		if carrier.worn_duffel != null and not carrier.worn_duffel.can_fit(pickup.quantity):
			_check(car.cargo.transfer(carrier, slot), "A full bag goes onto rear seat %d" % slot)
			slot += 1
		level.call("_collect_jewelry", pickup, player)
		_check(pickup.taken, "Tray %d is bagged" % trays)
		if carrier.worn_duffel == null:
			var fresh := bags.get_child(bags.get_child_count() - 1) as JewelryDuffel
			_check(carrier.try_interact(fresh), "The new bag goes on the back")
	print("rings=%d trays=%d bags=%d" % [total, trays, bags.get_child_count()])
	_check(total > 0 and level.get("rings") == total, "Every ring in the store is counted")
	_check(bags.get_child_count() <= 2, "The whole haul fits into two bags")
	_check(car.cargo.transfer(carrier, slot), "The last bag fits in the same car")
	_check(car.cargo.stowed_rings() == total, "The car holds every ring")

	# On foot in the exit without the loaded car, there is still nothing to pay for.
	player.global_position = Vector3(-41, 0.03, 4)
	await _frames(200)
	_check(not getaway.finished and getaway.carried_rings() == 0, "Loot left in a parked car does not count")

	var cash: int = player.pocket_cash
	# Leave flat out: the payout has to come before the wall at the edge of the map.
	car.place_on_road(Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-34, 0.055, 2.7)))
	car.driver = player
	car.collision_mask |= player.collision_mask & StreetCarSession.PLAYER_BOUNDARY_MASK # As when a player gets in.
	car.start_engine()
	await _frames(2) # The body takes its new place first.
	car.linear_velocity = Vector3.LEFT * StreetCar.PLAYER_FORWARD_LIMIT
	var engine := car.damage.health
	var waited := 0
	while not getaway.finished and waited < 300:
		waited += 1
		car.set_drive(1.0, 0.0)
		await physics_frame
	var expected := total * AuirelGetaway.RING_VALUE
	_check(getaway.finished and player.pocket_cash == cash + expected, "Driving the loaded car out pays once for every ring")
	_check(is_equal_approx(car.damage.health, engine), "The job ends before the car reaches the edge of the map")
	_check(results.visible and paused, "The results stop the job")
	car.driver = null
	paused = false
	await _frames(60)
	_check(player.pocket_cash == cash + expected, "Standing in the exit pays nothing more")
	print("Auirel getaway smoke: %d failures" % _failures)
	quit(1 if _failures > 0 else 0)


func _collect_pickups(node: Node, found: Array[AuirelJewelryPickup]) -> void:
	for child: Node in node.get_children():
		if child is AuirelJewelryPickup:
			found.append(child)
		_collect_pickups(child, found)


func _frames(count: int) -> void:
	for index: int in count:
		await physics_frame


func _check(ok: bool, message: String) -> void:
	if ok:
		return
	_failures += 1
	push_error("FAIL: " + message)
