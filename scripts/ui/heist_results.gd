class_name HeistResults
extends CanvasLayer
## Pauses the finished job and offers another run or the trip home.

@export var getaway: AuirelGetaway

var _rows: GridContainer
var _title: Label
var _payout: Label
var _again: Button


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	_build()
	getaway.escaped.connect(show_results)


func show_results(summary: Dictionary) -> void:
	for child: Node in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	_title.text = "Ушли с добычей"
	_payout.text = "+$%d" % summary.payout
	var time := int(summary.seconds)
	_add_row("Кольца", str(summary.rings))
	_add_row("Ожерелья", str(summary.necklaces))
	_add_row("Время", "%d:%02d" % [time / 60, time % 60])
	_add_row("Вызовы полиции", str(summary.police_calls))
	if summary.left_behind > 0:
		_add_row("Осталось на месте", "$%d" % summary.left_behind)
	_add_row("Наличные", "$%d" % summary.cash)
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	show()
	_again.grab_focus()


func _input(event: InputEvent) -> void:
	# The pause menu has nothing to pause here, and restarting would drop the payout.
	if visible and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()


func _leave(travel: StringName) -> void:
	hide()
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	get_node("/root/SettingsMenu").call(travel)


func _build() -> void:
	var wash := ColorRect.new()
	wash.color = Color(0.02, 0.03, 0.04, 0.55)
	add_child(wash)
	wash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 400
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color("#171d22")
	frame.border_color = Color("#5c5142")
	frame.set_border_width_all(1)
	frame.set_corner_radius_all(8)
	frame.set_content_margin_all(24.0)
	panel.add_theme_stylebox_override(&"panel", frame)
	center.add_child(panel)
	var content := VBoxContainer.new()
	content.add_theme_constant_override(&"separation", 12)
	panel.add_child(content)
	_title = Label.new()
	_title.add_theme_font_size_override(&"font_size", 24)
	content.add_child(_title)
	_payout = Label.new()
	_payout.add_theme_font_size_override(&"font_size", 40)
	_payout.add_theme_color_override(&"font_color", Color("#a9e8cd"))
	content.add_child(_payout)
	_rows = GridContainer.new()
	_rows.columns = 2
	_rows.add_theme_constant_override(&"v_separation", 6)
	content.add_child(_rows)
	_again = Button.new()
	_again.text = "Ещё раз"
	_again.custom_minimum_size.y = 40
	_again.pressed.connect(_leave.bind(&"replay_auirel"))
	content.add_child(_again)
	var home := Button.new()
	home.text = "Вернуться на базу"
	home.custom_minimum_size.y = 40
	home.pressed.connect(_leave.bind(&"travel_between_levels"))
	content.add_child(home)


func _add_row(caption: String, value: String) -> void:
	var name_label := Label.new()
	name_label.text = caption
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.add_theme_color_override(&"font_color", Color("#a9a598"))
	_rows.add_child(name_label)
	var value_label := Label.new()
	value_label.text = value
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_rows.add_child(value_label)
