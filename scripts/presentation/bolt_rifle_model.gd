class_name BoltRifleModel
extends HK416Model
## Reciprocating bolt shared by the AK-103 and SCAR-L views.

@onready var bolt: Node3D = $Model/BoltGroup
@onready var _bolt_home := bolt.position

var _bolt_cycle: Tween
var _shot_serial := -1


func play_shot() -> void:
	pass


func cycle_bolt(travel: float, seconds: float) -> void:
	reset_bolt()
	bolt.position.z += travel
	_bolt_cycle = create_tween()
	_bolt_cycle.tween_property(bolt, ^"position", _bolt_home, seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func sample_shot(serial: int, already_visible: bool = true) -> bool:
	var fired := already_visible and _shot_serial >= 0 and _shot_serial != serial
	_shot_serial = serial
	if fired:
		play_shot()
	return fired


func reset_bolt() -> void:
	if _bolt_cycle != null:
		_bolt_cycle.kill()
		_bolt_cycle = null
	bolt.position = _bolt_home
