extends SceneTree
## --headless --fixed-fps 60 --path . --script res://tests/dealer_shop_smoke.gd
## Interruptions while either Auirel dealer's menu is open.

var _failures: int = 0
var _player: CharacterBody3D
var _shop: DealerShop


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	change_scene_to_file("res://scenes/levels/auirel.tscn")
	await scene_changed
	await _frames(5)
	_player = current_scene.get_node("TestPlayer") as CharacterBody3D
	_shop = current_scene.get_node("DealerShop") as DealerShop
	var population := current_scene.get_node("Population") as Node3D
	for frame: int in 900:
		await physics_frame
		if population.ready_to_live:
			break
	_check(population.ready_to_live, "The street population is ready")
	await _street_dealer(population)
	await _arms_dealer()
	print("Dealer shop smoke: %d failures" % _failures)
	quit(1 if _failures > 0 else 0)


func _street_dealer(population: Node3D) -> void:
	var dealer := population.actors[&"dealer"] as AuirelAmbientActor
	var citizen := population.actors[&"citizen"] as AuirelAmbientActor
	for role: StringName in [&"officer", &"citizen"]:
		population.actors[role].set_physics_process(false)
	population.actors[&"officer"].position = Vector3(30, 0.15, -2.4)
	citizen.position = Vector3(30, 0.15, -4.0)
	dealer.position = Vector3(-17, 0.15, -2.4)
	dealer._event_cooldown = 30
	dealer._moving = true
	dealer._play(&"Walk")
	_player.position = Vector3(-15.0, 0.15, -2.4)
	Input.action_press("crouch")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_player.set_server_input(Vector2.ZERO, false, false, _player._look_yaw, 0.0, Vector2.ZERO, true)
	dealer.set_physics_process(false)
	await _frames(40)
	var crouched: bool = _player.is_crouching
	_look_at(dealer.global_position + Vector3.UP * 1.5)
	_check(_shop.open_for(_player, dealer), "The menu opens within reach of the Street Dealer")
	_shop.close_shop()
	dealer.set_physics_process(true)
	_check(dealer.interact(_player) and dealer.current_action == &"Idle", "The dealer stops walking when his menu opens")
	await _frames(45)
	_check(_shop.visible, "A crouched customer keeps the menu open")
	_check(_player.is_crouching == crouched, "Opening the menu keeps the customer's stance")
	citizen.position = (_player.position + dealer.position) * 0.5
	await _frames(20)
	_check(_shop.visible, "A passer-by between the pair does not close the menu")
	citizen.position = Vector3(30, 0.15, -4.0)
	await _frames(14 * 60)
	_check(_shop.visible and dealer.mode == &"offer", "The dealer waits while the customer browses past the greeting time")
	Input.action_release("crouch")
	_player.position.x = -12.0
	await _frames(3)
	_check(not _shop.visible, "Walking out of reach still closes the menu")
	dealer.mode = &"hide"
	_check(dealer.get_prompt().contains("unavailable") and not dealer.can_shop(_player), "A hiding dealer reads as unavailable")


func _arms_dealer() -> void:
	var dealer := current_scene.get_node("ArmsDealer") as ArmsDealerAnimation
	var sales := dealer.get_node("CollisionBody") as ArmsDealerSales
	_player.position = dealer.global_position + Vector3.BACK * 1.6
	_player.velocity = Vector3.ZERO
	await _frames(20)
	_player.pocket_cash = 1000
	_player.selected_weapon_slot = 3
	_player.grenade_throw_phase = _player.GrenadeThrow.PRIMED
	_check(_shop.open_for(_player, sales), "The Arms Dealer opens his menu")
	_check(_player.grenade_throw_phase == _player.GrenadeThrow.IDLE, "Opening a menu puts a primed grenade away")
	for item: int in [ArmsDealerSales.Item.FLASH, ArmsDealerSales.Item.PISTOL]:
		if not _shop.visible:
			_shop.open_for(_player, sales)
		(_shop._list.get_child(item) as Button).pressed.emit()
		await process_frame
		_shop._buy.pressed.emit()
		_check(sales.shop_purchase_pending(), "The order for item %d is accepted" % item)
		await _frames(20)
		_shop.close_shop()
		await _frames(10)
		_check(_shop.open_for(_player, sales) and _shop._selected == item, "Reopening mid-sale returns to the ordered item %d" % item)
		for frame: int in 900:
			await physics_frame
			if not sales.shop_purchase_pending():
				break
		_check(not sales.shop_purchase_pending(), "Reopening the menu does not stall item %d" % item)
		_shop.close_shop()
		await _frames(150)
	_check(_player.grenade_stock.z == 1 and _player.owns_weapon(PistolWeapon.Kind.PISTOL) and _player.pocket_cash == 450,
		"Both reopened sales deliver once and charge once")


func _look_at(point: Vector3) -> void:
	_player.camera.look_at(point)
	_player.interaction_ray.force_raycast_update()


func _frames(count: int) -> void:
	for frame: int in count:
		await physics_frame


func _check(passed: bool, label: String) -> void:
	print("%s: %s" % ["PASS" if passed else "FAIL", label])
	if not passed:
		_failures += 1
