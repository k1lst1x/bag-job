extends SceneTree
## A guest keeps firing after a round restart, and the host follows the guest's fire selector.
## Run in two processes with -- --guest-host / -- --guest-client.

const PORT := 17991
const PICKUP := ^"Props/WeaponWall/AR15Pickup"

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var is_host := "--guest-host" in OS.get_cmdline_user_args()
	change_scene_to_file("res://scenes/greybox_test_room.tscn")
	await scene_changed
	await process_frame
	var world := current_scene as NetworkWorld
	_check((world.host_enet(PORT) if is_host else world.join_enet("127.0.0.1", PORT)) == OK, "ENet starts")
	var guest: CharacterBody3D
	guest = await _wait_for_guest(world)
	if guest == null:
		_finish()
		return
	if is_host:
		await create_timer(0.8).timeout
		_check(world.restart_round(), "Host restarts the round")
		await create_timer(0.8).timeout
		guest = await _wait_for_guest(world)
		_check(not guest._restart_input_blocked, "The host copy of the guest accepts input after a restart")
		_check(world.get_node(PICKUP).interact(guest) and guest._pistol is AR15Weapon, "Guest receives a rifle")
		_check(not guest._pistol.automatic, "The rifle starts in SEMI on the host")
		var serial: int = guest.robber_fire_serial
		_check(await _until(func() -> bool: return guest._pistol.automatic), "The guest's selector switches the host rifle to AUTO")
		_check(await _until(func() -> bool: return is_instance_valid(guest) and guest.robber_fire_serial > serial), "The guest fires after the restart in full auto")
		await create_timer(0.5).timeout
	else:
		_check(await _until(func() -> bool: return world.round_generation == 1), "Guest follows the restart")
		_check(await _until(func() -> bool:
			var own := _find_guest(world)
			return own != null and own._pistol is AR15Weapon), "Guest sees the rifle")
		guest = _find_guest(world)
		await create_timer(0.8).timeout
		guest._change_weapon_action()
		await create_timer(1.5).timeout
		world.request_weapon_fire()
		await create_timer(1.0).timeout
		world.request_weapon_fire_release()
		await create_timer(0.5).timeout
	_finish()


func _find_guest(world: NetworkWorld) -> CharacterBody3D:
	for actor: CharacterBody3D in world._peer_players.values():
		if actor.owner_peer_id != 1:
			return actor
	return null


func _wait_for_guest(world: NetworkWorld) -> CharacterBody3D:
	await _until(func() -> bool: return _find_guest(world) != null)
	var guest := _find_guest(world)
	_check(guest != null, "Guest joins")
	return guest


func _until(condition: Callable) -> bool:
	var deadline := Time.get_ticks_msec() + 15000
	while Time.get_ticks_msec() < deadline:
		if condition.call():
			return true
		await create_timer(0.02).timeout
	return false


func _check(passed: bool, label: String) -> void:
	print("%s: %s" % ["PASS" if passed else "FAIL", label])
	if not passed:
		_failures += 1


func _finish() -> void:
	print("Guest restart network smoke: %d failures" % _failures)
	quit(1 if _failures > 0 else 0)
