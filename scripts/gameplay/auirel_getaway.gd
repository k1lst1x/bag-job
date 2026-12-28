class_name AuirelGetaway
extends Node3D
## Ends the offline Auirel job: loot that reaches the west exit is paid out once.

signal escaped(summary: Dictionary)

const RING_VALUE := 15
const NECKLACE_VALUE := 90
## Short enough to finish at top speed before the wall behind the zone.
const DRIVE_TIME := 0.2
const WALK_TIME := 2.5
const MINT := Color(0.55, 0.93, 0.76)

## Road area on the XZ plane, in level coordinates.
@export var zone := Rect2(-44.5, 0.0, 7.5, 9.6)

@onready var _level: Node3D = get_parent()
@onready var _player: CharacterBody3D = $"../TestPlayer"
@onready var _car: StreetCar = $"../Vehicles/ParkedCar"
@onready var _objective: Label = $"../HUD/Objective"

var finished := false
var hold := 0.0
var elapsed := 0.0
var _marker: Node3D


func _ready() -> void:
	if not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		set_physics_process(false)
		return
	_marker = _build_marker()
	add_child(_marker)
	_marker.hide()
	_objective.hide()


func _physics_process(delta: float) -> void:
	if finished:
		return
	elapsed += delta
	var taken := _value(_level.rings, _level.necklaces)
	_marker.visible = taken > 0
	_objective.visible = taken > 0 and not _player._is_dead
	if taken == 0 or _player._is_dead:
		hold = 0.0
		return
	var driving := _car.driver == _player
	var here := _contains(_player.global_position)
	var rings := carried_rings()
	var ready_to_go := here and _value(rings, _level.necklaces) > 0
	hold = hold + delta if ready_to_go else 0.0
	_objective.text = _objective_text(rings, taken, here)
	if ready_to_go and hold >= (DRIVE_TIME if driving else WALK_TIME):
		_finish(rings, taken, driving)


## Rings that leave with the player: on the back, or stowed in the car they drive.
## A loaded car already parked in the exit counts for a player on foot too.
func carried_rings() -> int:
	var total := 0
	var carrier := _player.loot_carrier as LootCarrier
	if carrier != null and carrier.worn_duffel != null:
		total += carrier.worn_duffel.ring_count
	if _car.driver == _player or _contains(_car.global_position):
		total += _car.cargo.stowed_rings()
	return total


func _finish(rings: int, taken: int, driving: bool) -> void:
	finished = true
	_objective.hide()
	_marker.hide()
	var payout := _value(rings, _level.necklaces)
	_player.pocket_cash += payout
	escaped.emit({
		"rings": rings, "necklaces": _level.necklaces, "payout": payout, "left_behind": taken - payout,
		"seconds": elapsed, "driving": driving, "cash": _player.pocket_cash,
		"police_calls": $"../PoliceDispatch".calls_sent,
	})


func _objective_text(rings: int, taken: int, here: bool) -> String:
	var secured := _value(rings, _level.necklaces)
	if here and secured > 0:
		return "Уходим…"
	var line := "С собой $%d" % secured
	if secured < taken:
		line += " из $%d — погрузи сумки в машину" % taken
	var center := zone.get_center()
	var distance := Vector2(_player.global_position.x, _player.global_position.z).distance_to(center)
	return "%s\nВыезд на западе улицы: %d м" % [line, roundi(distance)]


func _contains(point: Vector3) -> bool:
	return zone.has_point(Vector2(point.x, point.z))


static func _value(rings: int, necklaces: int) -> int:
	return rings * RING_VALUE + necklaces * NECKLACE_VALUE


func _build_marker() -> Node3D:
	var root := Node3D.new()
	root.name = "ExitMarker"
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.albedo_color = Color(MINT, 0.72)
	var center := zone.get_center()
	var half := zone.size * 0.5
	for side: float in [-1.0, 1.0]:
		_add_strip(root, paint, Vector3(center.x, 0.03, center.y + side * half.y), Vector2(zone.size.x, 0.16))
		_add_strip(root, paint, Vector3(center.x + side * half.x, 0.03, center.y), Vector2(0.16, zone.size.y))
	# Three chevrons point out of the block, along the westbound lane.
	for index: int in 3:
		for side: float in [-1.0, 1.0]:
			var arm := _add_strip(root, paint,
				Vector3(center.x + 1.9 - index * 1.9, 0.03, center.y + side * 0.62), Vector2(1.9, 0.26))
			arm.rotation.y = side * -0.82
	return root


func _add_strip(root: Node3D, paint: Material, at: Vector3, size: Vector2) -> MeshInstance3D:
	var strip := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = size
	strip.mesh = plane
	strip.material_override = paint
	strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	strip.position = at
	root.add_child(strip)
	return strip
