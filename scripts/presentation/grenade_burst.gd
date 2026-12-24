class_name GrenadeBurst
extends Node3D

const SMOKE_RADIUS := 3.8
const SMOKE_TIME := 17.0
const EFFECT_LIFETIMES: Array[float] = [13.0, SMOKE_TIME + 2.5, 1.75]
const FragVisual := preload("res://scripts/presentation/frag_blast_visual.gd")
const AUDIO: Array[String] = [
	"res://assets/audio/grenades/frag.wav",
	"res://assets/audio/grenades/smoke.wav",
	"res://assets/audio/grenades/flash.wav",
]
var kind: int
var vehicle_blast := false
var _age := 0.0


func _ready() -> void:
	var frag := kind == GrenadeModel.Kind.FRAG
	var sound := AudioStreamPlayer3D.new()
	sound.stream = load(AUDIO[kind]) as AudioStream
	sound.bus = &"SFX"
	sound.unit_size = 5.0 if frag else 3.5
	sound.max_distance = 60.0 if frag else 45.0
	if vehicle_blast:
		sound.pitch_scale = 0.80
		sound.unit_size = 8.0
	add_child(sound)
	sound.play()
	if frag:
		var visual := FragVisual.new()
		visual.vehicle_blast = vehicle_blast
		add_child(visual)
	elif kind == GrenadeModel.Kind.SMOKE:
		add_to_group("grenade_smoke")
		_cloud(Color(0.64, 0.66, 0.65), true)
		_billow(Color(0.64, 0.66, 0.65))
	else:
		_flash_pop()
		_cloud(Color(0.76, 0.82, 0.87), false)
		_flash_sparks()


func _physics_process(delta: float) -> void:
	_age += delta
	if _age >= EFFECT_LIFETIMES[kind]:
		queue_free()
	elif kind == GrenadeModel.Kind.SMOKE and _age >= SMOKE_TIME - 2.6:
		($Cloud as CPUParticles3D).emitting = false


func smoke_radius() -> float:
	return SMOKE_RADIUS * smoothstep(0.0, 1.2, _age) * (1.0 - smoothstep(SMOKE_TIME - 2.0, SMOKE_TIME + 0.9, _age))


func smoke_center() -> Vector3:
	return global_position + Vector3.UP * 1.15


static func blocks_sight(observer: Node3D, eye: Vector3, target: Vector3) -> bool:
	for cloud: GrenadeBurst in observer.get_tree().get_nodes_in_group("grenade_smoke"):
		if cloud.get_world_3d() != observer.get_world_3d():
			continue
		var center := cloud.smoke_center()
		var closest := Geometry3D.get_closest_point_to_segment(center, eye, target)
		var radius := cloud.smoke_radius()
		if radius > 0.8 and center.distance_squared_to(closest) < radius * radius:
			return true
	return false


static func density_at(observer: Node3D, point: Vector3) -> float:
	var density := 0.0
	for cloud: GrenadeBurst in observer.get_tree().get_nodes_in_group("grenade_smoke"):
		if cloud.get_world_3d() != observer.get_world_3d():
			continue
		var radius := cloud.smoke_radius()
		if radius > 0.1:
			density = maxf(density, (1.0 - smoothstep(radius * 0.52, radius, point.distance_to(cloud.smoke_center()))) * smoothstep(0.1, 2.4, radius))
	return density


func _flash_pop() -> void:
	var color := Color(0.88, 0.95, 1)
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = 16.0
	light.omni_range = 15.0
	add_child(light)
	create_tween().tween_property(light, "light_energy", 0.0, 0.30)
	_glare(color, 5.0, 0.95, 0.24)
	_glare(Color.WHITE, 1.9, 2.6, 0.30)


func _glare(color: Color, size: float, energy: float, duration: float) -> void:
	var falloff := Gradient.new()
	falloff.offsets = PackedFloat32Array([0.0, 0.2, 0.5, 1.0])
	falloff.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.55), Color(1, 1, 1, 0.16), Color(1, 1, 1, 0)])
	var disc := GradientTexture2D.new()
	disc.gradient = falloff
	disc.fill = GradientTexture2D.FILL_RADIAL
	disc.fill_from = Vector2(0.5, 0.5)
	disc.fill_to = Vector2(1.0, 0.5)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.billboard_keep_scale = true
	material.proximity_fade_enabled = true
	material.proximity_fade_distance = 2.0
	material.albedo_texture = disc
	material.albedo_color = Color(color.r * energy, color.g * energy, color.b * energy, 1.0)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	quad.material = material
	var core := MeshInstance3D.new()
	core.mesh = quad
	core.position.y = 0.6
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(core)
	var fade := create_tween().set_parallel()
	fade.tween_property(core, "scale", Vector3.ONE * 1.35, duration)
	fade.tween_property(material, "albedo_color:a", 0.0, duration).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)


func _cloud(tint: Color, lasting: bool) -> void:
	var puff := CPUParticles3D.new()
	puff.name = "Cloud"
	puff.position.y = 0.75 if lasting else 0.04
	puff.amount = 76 if lasting else 24
	puff.lifetime = 3.9 if lasting else 1.18
	puff.one_shot = not lasting
	puff.explosiveness = 0.0 if lasting else 0.92
	puff.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	puff.emission_sphere_radius = 2.0 if lasting else 0.15
	puff.direction = Vector3.UP
	puff.spread = 84
	puff.gravity = Vector3.UP * 0.05
	puff.initial_velocity_min = 0.36
	puff.initial_velocity_max = 0.94 if lasting else 1.8
	puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.16, 0.62, 1.0])
	fade.colors = PackedColorArray([Color(tint, 0), Color(tint, 0.87), Color(tint, 0.64), Color(tint, 0)])
	puff.color_ramp = fade
	puff.mesh = _smoke_mesh(Vector2(4.1, 3.4) if lasting else Vector2(1.7, 1.4), tint)
	add_child(puff)


## The first gush fills the blocking radius while the steady cloud builds up.
func _billow(tint: Color) -> void:
	var gush := CPUParticles3D.new()
	gush.name = "Billow"
	gush.position.y = 0.35
	gush.amount = 34
	gush.lifetime = 3.2
	gush.one_shot = true
	gush.explosiveness = 0.86
	gush.direction = Vector3.UP
	gush.spread = 88.0
	gush.initial_velocity_min = 0.8
	gush.initial_velocity_max = 4.2
	gush.damping_min = 1.6
	gush.damping_max = 2.4
	gush.gravity = Vector3.ZERO
	var growth := Curve.new()
	growth.add_point(Vector2(0.0, 0.12))
	growth.add_point(Vector2(0.38, 0.9))
	growth.add_point(Vector2(1.0, 1.0))
	gush.scale_amount_curve = growth
	gush.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.06, 0.6, 1.0])
	fade.colors = PackedColorArray([Color(tint, 0), Color(tint, 0.9), Color(tint, 0.7), Color(tint, 0)])
	gush.color_ramp = fade
	gush.mesh = _smoke_mesh(Vector2(3.6, 3.0), tint)
	add_child(gush)
	gush.emitting = true


static func add_canister_vapor(canister: Node3D, smoke: bool) -> void:
	var vapor := CPUParticles3D.new()
	vapor.name = "CanisterVapor"
	vapor.position.y = 0.069 * GrenadeModel.GAMEPLAY_SCALE
	vapor.amount = 20 if smoke else 12
	vapor.lifetime = 0.85
	vapor.direction = Vector3.UP
	vapor.spread = 21.0 if smoke else 38.0
	vapor.initial_velocity_min = 0.5
	vapor.initial_velocity_max = 1.25
	vapor.gravity = Vector3.UP * 0.19
	vapor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.17, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0.16), Color(1, 1, 1, 0.54), Color(1, 1, 1, 0)])
	vapor.color_ramp = fade
	vapor.mesh = _smoke_mesh(Vector2(0.42, 0.40), Color(0.83, 0.84, 0.83))
	canister.add_child(vapor)
	var duration := SMOKE_TIME - 1.0 if smoke else 1.1
	var settle := canister.create_tween()
	settle.tween_interval(duration)
	settle.tween_property(vapor, "emitting", false, 0.0)
	settle.tween_interval(vapor.lifetime)
	settle.tween_callback(canister.queue_free)


static func _smoke_mesh(size: Vector2, tint: Color) -> QuadMesh:
	var mesh := QuadMesh.new()
	mesh.size = size
	var material := ShaderMaterial.new()
	material.shader = FragVisual.PLUME_SHADER
	var smoke_color := Vector3(tint.r, tint.g, tint.b)
	material.set_shader_parameter("soot", smoke_color * 0.72)
	material.set_shader_parameter("lit_dust", smoke_color * 1.06)
	material.set_shader_parameter("puff_profile", FragVisual.SMOKE_TEXTURE)
	material.set_shader_parameter("smoke_profile", 0.8)
	material.set_shader_parameter("contact_depth", clampf(size.y * 0.3, 0.12, 1.0))
	mesh.material = material
	return mesh


func _flash_sparks() -> void:
	var particles := CPUParticles3D.new()
	particles.amount = 34
	particles.lifetime = 0.6
	particles.one_shot = true
	particles.explosiveness = 1
	particles.direction = Vector3.UP
	particles.spread = 100
	particles.initial_velocity_min = 2.5
	particles.initial_velocity_max = 8.0
	particles.gravity = Vector3.DOWN * 6
	particles.mesh = FragVisual.spark_mesh(Color(0.9, 0.95, 1.0), Vector2(0.055, 0.10))
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(particles)
