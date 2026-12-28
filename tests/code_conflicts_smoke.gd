extends SceneTree
## --headless --fixed-fps 60 --path . --script res://tests/code_conflicts_smoke.gd
## Two systems that used to overrule each other: key bindings, settings, damage, the pointer and doors.

var _failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var settings := root.get_node("GameSettings")
	var saved: int = settings.anti_aliasing
	settings.set_anti_aliasing(settings.AntiAliasing.TAA_FXAA)
	_check(settings.anti_aliasing == settings.AntiAliasing.TAA_FXAA, "TAA + FXAA can be selected in settings")
	settings.set_anti_aliasing(saved)
	change_scene_to_file("res://scenes/levels/auirel.tscn")
	await scene_changed
	await _frames(20)
	var player := current_scene.get_node("TestPlayer") as CharacterBody3D
	player.position += Vector3(1.5, 0, 0)
	await _frames(3)
	var before: Vector3 = player.global_position
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var press := InputEventAction.new()
	press.action = &"reset_position"
	press.pressed = true
	player._unhandled_input(press)
	await _frames(2)
	_check(player.global_position.distance_to(before) < 0.2, "R with empty hands does not teleport the player during a heist")
	await _responder_damage(player)
	await _pointer()
	print("Code conflicts smoke: %d failures" % _failures)
	quit(1 if _failures > 0 else 0)


func _responder_damage(player: CharacterBody3D) -> void:
	var population := current_scene.get_node("Population") as Node3D
	for frame: int in 900:
		await physics_frame
		if population.ready_to_live:
			break
	var officer := population.actors[&"officer"] as AuirelResponder
	var torso: DamageHitbox
	for box: DamageHitbox in (player.get_node("DamageHitboxes") as HumanoidHitboxController)._hitboxes:
		if box.body_part == "upper_torso":
			torso = box
	var hit := {"position": torso.global_position, "normal": Vector3.UP, "collider": torso}
	var health: float = player._health
	officer.sidearm._apply_character_damage(player, WeaponHit.new(officer.sidearm.profile, hit, Vector3.FORWARD, torso.global_position + Vector3.BACK))
	_check(is_equal_approx(health - player._health, 12.0 * torso.get_damage_multiplier()), "The street officer's pistol deals its own 12 HP, not the player pistol's 34")


func _pointer() -> void:
	var settings := root.get_node("SettingsMenu")
	var panel := Control.new()
	panel.add_to_group(settings.CURSOR_PANELS)
	current_scene.add_child(panel)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	settings.open_settings()
	settings.close_settings()
	_check(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "Closing settings over a game-over panel keeps the pointer")
	panel.free()


func _frames(count: int) -> void:
	for frame: int in count:
		await physics_frame


func _check(passed: bool, label: String) -> void:
	print("%s: %s" % ["PASS" if passed else "FAIL", label])
	if not passed:
		_failures += 1
