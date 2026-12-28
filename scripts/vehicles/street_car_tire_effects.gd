class_name StreetCarTireEffects
extends Node3D
## Skid marks and smoke for sliding tires. Marks reuse a fixed ring of quads.

const MARK_COUNT := 220
const MARK_STEP := 0.22
const MARK_WIDTH := 0.17
const MARK_HEIGHT := 0.012

var _marks: MultiMesh
var _next_mark := 0
var _last_points: Array[Vector3] = [Vector3.INF, Vector3.INF, Vector3.INF, Vector3.INF]
var _smoke: Array[CPUParticles3D] = []


func _ready() -> void:
	var strip := PlaneMesh.new()
	strip.size = Vector2.ONE
	var rubber := StandardMaterial3D.new()
	rubber.albedo_color = Color(0.045, 0.042, 0.04, 0.55)
	rubber.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rubber.roughness = 0.95
	strip.material = rubber
	_marks = MultiMesh.new()
	_marks.transform_format = MultiMesh.TRANSFORM_3D
	_marks.mesh = strip
	_marks.instance_count = MARK_COUNT
	_marks.visible_instance_count = 0
	var trail := MultiMeshInstance3D.new()
	trail.name = "SkidMarks"
	trail.top_level = true
	trail.multimesh = _marks
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(trail)
	trail.global_transform = Transform3D.IDENTITY
	for wheel: int in 4:
		_smoke.append(_make_smoke())


func update(wheels: Array[VehicleWheel3D], slips: Array[bool]) -> void:
	for index: int in wheels.size():
		var wheel := wheels[index]
		var sliding := slips[index] and wheel.is_in_contact()
		_smoke[index].emitting = sliding
		if not sliding:
			_last_points[index] = Vector3.INF
			continue
		var normal := wheel.get_contact_normal()
		var point := wheel.get_contact_point() + normal * MARK_HEIGHT
		_smoke[index].global_position = point + normal * 0.25
		var last := _last_points[index]
		if not last.is_finite():
			_last_points[index] = point
			continue
		var travel := (point - last).slide(normal)
		if travel.length() < MARK_STEP:
			continue
		_lay_mark((point + last) * 0.5, travel, normal)
		_last_points[index] = point


func mark_count() -> int:
	return _marks.visible_instance_count


func _lay_mark(center: Vector3, travel: Vector3, normal: Vector3) -> void:
	var along := travel.normalized()
	var pose := Basis(normal.cross(along) * MARK_WIDTH, normal, travel)
	_marks.set_instance_transform(_next_mark, Transform3D(pose, center))
	_next_mark = (_next_mark + 1) % MARK_COUNT
	_marks.visible_instance_count = mini(MARK_COUNT, _marks.visible_instance_count + 1)


func _make_smoke() -> CPUParticles3D:
	var smoke := CPUParticles3D.new()
	smoke.top_level = true
	smoke.emitting = false
	smoke.amount = 26
	smoke.lifetime = 0.9
	smoke.local_coords = false
	smoke.direction = Vector3.UP
	smoke.spread = 55.0
	smoke.gravity = Vector3(0.0, 0.5, 0.0)
	smoke.initial_velocity_min = 0.3
	smoke.initial_velocity_max = 0.9
	smoke.scale_amount_min = 0.7
	smoke.scale_amount_max = 1.2
	smoke.angle_max = 360.0
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var growth := Curve.new()
	growth.add_point(Vector2(0.0, 0.3))
	growth.add_point(Vector2(1.0, 1.0))
	smoke.scale_amount_curve = growth
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.15, 1.0])
	fade.colors = PackedColorArray([Color(0.86, 0.85, 0.82, 0.0), Color(0.86, 0.85, 0.82, 0.24), Color(0.86, 0.85, 0.82, 0.0)])
	smoke.color_ramp = fade
	var falloff := Gradient.new()
	falloff.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	falloff.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.55), Color(1, 1, 1, 0)])
	var puff := GradientTexture2D.new()
	puff.gradient = falloff
	puff.fill = GradientTexture2D.FILL_RADIAL
	puff.fill_from = Vector2(0.5, 0.5)
	puff.fill_to = Vector2(1.0, 0.5)
	var material := StandardMaterial3D.new()
	material.albedo_texture = puff
	material.vertex_color_use_as_albedo = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	# Fade where a puff meets the road, which would otherwise slice it flat.
	material.proximity_fade_enabled = true
	material.proximity_fade_distance = 0.45
	var quad := QuadMesh.new()
	quad.size = Vector2(0.9, 0.9)
	quad.material = material
	smoke.mesh = quad
	add_child(smoke)
	return smoke
