extends SceneTree
## Godot --headless --fixed-fps 60 --path . --script res://tests/auirel_npc_reaction_smoke.gd

const PISTOL := preload("res://scenes/objects/pistol_weapon.tscn")
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	change_scene_to_file("res://scenes/levels/auirel.tscn")
	await scene_changed
	var player := current_scene.get_node("TestPlayer") as CharacterBody3D
	var population := current_scene.get_node("Population")
	player.set_physics_process(false)
	if not population.ready_to_live:
		await population.population_ready
	var citizen := population.actors[&"citizen"] as AuirelAmbientActor
	var salesman := population.actors[&"salesman"] as AuirelAmbientActor
	var bouncer := population.actors[&"bouncer"] as AuirelAmbientActor

	player.global_position = citizen.global_position + Vector3(1.6, 0.05, 0.0)
	await _frames(2)
	_check(citizen.interact(player) and not citizen._speech.text.is_empty(), "A pedestrian answers when spoken to")
	var first := citizen._speech.text
	citizen._event_cooldown = 0.0
	_check(citizen.interact(player) and citizen._speech.text != first, "Asking again gives another line")
	player.set("robber_mask_on", true)
	citizen._event_cooldown = 0.0
	citizen.interact(player)
	_check(citizen._speech.text in AuirelDialogue.MASKED_STRANGER, "A masked player gets a wary answer")
	player.set("robber_mask_on", false)
	citizen._start_stop(0)

	# Every role that can be spoken to has something to say.
	for role: StringName in population.actors:
		if role not in [&"dealer", &"detective"]:
			_check(AuirelDialogue.GREETINGS.has(role), "%s has greeting lines" % role)

	var weapon := PISTOL.instantiate() as PistolWeapon
	player.equip_pistol(weapon)
	await _frames(20)
	_check(player._is_pistol_drawn(), "The pistol is drawn")
	player.global_position = salesman.global_position + Vector3(0.0, 0.05, 2.2)
	salesman.rotation.y = 0.0
	for frame: int in 60:
		await physics_frame
		if salesman.mode == &"held_up":
			break
	_check(salesman.mode == &"held_up" and salesman.velocity.length() < 0.1, "The salesman freezes at gunpoint")
	_check(not salesman.interact(player), "Nobody chats with a weapon in their face")
	_check(citizen.mode not in [&"fear", &"flee"], "People outside do not see a weapon through the walls")
	player.global_position = Vector3(-41.0, 0.1, 4.0)
	await _frames(260)
	_check(salesman.mode != &"held_up", "The salesman recovers once the weapon is gone")

	player.global_position = bouncer.global_position + Vector3(0.0, 0.05, 2.0)
	bouncer.rotation.y = 0.0
	await _frames(40)
	_check(bouncer._speech.text in AuirelDialogue.GUNPOINT[&"bouncer"], "The bouncer tells the player to put it away")
	citizen.global_position = Vector3(-9.0, 0.16, -2.4)
	citizen._start_stop(0)
	player.global_position = citizen.global_position + citizen.global_basis.z * 3.0
	await _frames(40)
	_check(citizen.mode in [&"fear", &"flee"], "A pedestrian who sees the weapon panics before any shot")
	await _check_open_doors(population)
	print("Auirel NPC reaction smoke: %d failures" % _failures)
	quit(1 if _failures > 0 else 0)


## Leaves that swing into a passage must not cut the staff off from their stops.
func _check_open_doors(population: Node) -> void:
	var navigation := population.navigation as AuirelCrowdNavigation
	for door: AuirelRearDoors in get_nodes_in_group(AuirelRearDoors.INTERIOR_GROUP):
		door.target_open = true
	await _frames(60)
	for door: AuirelRearDoors in get_nodes_in_group(AuirelRearDoors.INTERIOR_GROUP):
		navigation.refresh_near(door.global_position)
	for actor: AuirelAmbientActor in population.actors.values():
		var last: Vector3 = actor._stops[-1].global_position
		for stop: Node3D in actor._stops:
			_check(not navigation.path(last, stop.global_position, actor.uses_public_routes()).is_empty(),
				"%s can walk to %s with every door open" % [actor.role, stop.name])
			last = stop.global_position


func _frames(count: int) -> void:
	for index: int in count:
		await physics_frame


func _check(ok: bool, message: String) -> void:
	if ok:
		return
	_failures += 1
	push_error("FAIL: " + message)
