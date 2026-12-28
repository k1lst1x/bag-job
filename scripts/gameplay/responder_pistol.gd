extends BerettaWeapon
## World-mounted sidearm for the street officer and jewelry-store guard.

var clear_aim: Callable


func _ready() -> void:
	super._ready()
	shot_audio.unit_size = 9.0
	shot_audio.max_distance = 75.0
	shot_audio.max_polyphony = 2


func _on_pistol_shot(muzzle: Transform3D) -> void:
	if not clear_aim.is_valid():
		return
	var direction: Vector3 = clear_aim.call(muzzle)
	if not direction.is_zero_approx():
		_on_fired(Transform3D(Basis.looking_at(direction), muzzle.origin))


func _apply_character_damage(target: Node, hit: WeaponHit) -> void:
	target.call("apply_weapon_damage", 12.0 * hit.hitbox.get_damage_multiplier(), String(hit.zone))
