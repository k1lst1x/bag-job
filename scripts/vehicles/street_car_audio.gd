class_name StreetCarAudio
extends Node3D

const LATCH := preload("res://assets/vehicles/street_car/door_latch.wav")
const IGNITION := preload("res://assets/vehicles/street_car/ignition.wav")
const CRASH := preload("res://assets/vehicles/street_car/crash.wav")
const HORN := preload("res://assets/vehicles/street_car/horn.wav")

@onready var engine: AudioStreamPlayer3D = $Engine
@onready var tires: AudioStreamPlayer3D = $Tires
@onready var latch: AudioStreamPlayer3D = $Latch
@onready var ignition: AudioStreamPlayer3D = $Ignition
@onready var horn: AudioStreamPlayer3D = $Horn

const GEAR_TOPS: Array[float] = [5.5, 10.0, 14.5, 18.5]
const SHIFT_BACK := 0.8

var running := false
var _gear := 0
var _impact: AudioStreamPlayer3D
var _rpm := 0.0


## 0 with the engine off, about 0.15 at idle, 1 at the shift point.
func revs() -> float:
	return 0.15 + 0.85 * _rpm if running else 0.0


func start_engine(with_ignition: bool) -> void:
	running = true
	if with_ignition:
		ignition.stream = IGNITION
		ignition.play()
	engine.volume_db = -26.0
	engine.play()


func stop_engine() -> void:
	running = false


func play_latch() -> void:
	latch.stream = LATCH
	latch.pitch_scale = randf_range(0.91, 1.06)
	latch.play()


func crash(speed: float) -> void:
	if _impact == null:
		_impact = AudioStreamPlayer3D.new()
		_impact.name = "Impact"
		_impact.stream = CRASH
		_impact.bus = &"SFX"
		_impact.unit_size = 4.0
		_impact.max_distance = 45.0
		_impact.position = Vector3(0.0, 0.7, 0.0)
		add_child(_impact)
	_impact.volume_db = lerpf(-15.0, -3.0, clampf((speed - 5.0) / 10.0, 0.0, 1.0))
	_impact.pitch_scale = randf_range(0.9, 1.08)
	_impact.play()


func honk() -> void:
	if not horn.playing:
		horn.stream = HORN
		horn.play()


func update_motion(speed: float, throttle: float, steer_amount: float, hard_braking: bool, delta: float) -> void:
	_rpm = lerpf(_rpm, _engine_load(speed, throttle), 1.0 - exp(-5.0 * delta))
	var engine_volume := (-22.0 + _rpm * 8.0) if running else -58.0
	if engine.playing:
		engine.pitch_scale = 0.96 + 1.25 * _rpm
		engine.volume_db = move_toward(engine.volume_db, engine_volume, delta * 51.0)
		if not running and engine.volume_db <= -56.0:
			engine.stop()
	if speed > 0.85 and not tires.playing:
		tires.volume_db = -54.0
		tires.play()
	if tires.playing:
		var slip := (steer_amount * 8.0 + (5.0 if hard_braking else 0.0)) * clampf(speed / 7.0, 0.0, 1.0)
		var tire_volume := lerpf(-52.0, -24.0, clampf(speed / 13.0, 0.0, 1.0)) + slip
		tires.pitch_scale = 0.62 + minf(speed, 15.0) * 0.049
		tires.volume_db = move_toward(tires.volume_db, tire_volume, delta * 75.0)
		if speed < 0.3 and tires.volume_db < -50.0:
			tires.stop()


## Revs climb inside each gear and fall at the upshift.
func _engine_load(speed: float, throttle: float) -> float:
	while _gear < GEAR_TOPS.size() - 1 and speed > GEAR_TOPS[_gear]:
		_gear += 1
	while _gear > 0 and speed < GEAR_TOPS[_gear - 1] * SHIFT_BACK:
		_gear -= 1
	return clampf(speed / GEAR_TOPS[_gear] * 0.72 + throttle * 0.28, 0.0, 1.0)
