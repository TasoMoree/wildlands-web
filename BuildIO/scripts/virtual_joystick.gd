extends Control

signal direction_changed(direction: Vector2)

var direction := Vector2.ZERO
var _active_touch := -1
var _mouse_active := false

func _ready() -> void:
	custom_minimum_size = Vector2(148, 148)
	mouse_filter = Control.MOUSE_FILTER_STOP
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_active_touch = event.index
			_set_direction(event.position)
		elif event.index == _active_touch:
			_active_touch = -1
			_reset_direction()
	elif event is InputEventScreenDrag:
		if event.index == _active_touch:
			_set_direction(event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_mouse_active = true
			_set_direction(event.position)
		else:
			_mouse_active = false
			_reset_direction()
	elif event is InputEventMouseMotion and _mouse_active:
		_set_direction(event.position)

func _set_direction(local_position: Vector2) -> void:
	var offset := local_position - size * 0.5
	var radius := minf(size.x, size.y) * 0.34
	if radius <= 1.0:
		return
	direction = offset / radius
	if direction.length() > 1.0:
		direction = direction.normalized()
	direction_changed.emit(direction)
	queue_redraw()
	accept_event()

func _reset_direction() -> void:
	direction = Vector2.ZERO
	direction_changed.emit(direction)
	queue_redraw()

func _draw() -> void:
	var center := size * 0.5
	var radius := minf(size.x, size.y) * 0.43
	draw_circle(center + Vector2(0, 5), radius, Color(0.03, 0.12, 0.16, 0.22))
	draw_circle(center, radius, Color(0.09, 0.20, 0.23, 0.58))
	draw_arc(center, radius, 0.0, TAU, 56, Color(1.0, 1.0, 1.0, 0.64), 3.0, true)
	var knob := center + direction * radius * 0.58
	draw_circle(knob + Vector2(0, 3), radius * 0.44, Color(0.02, 0.10, 0.15, 0.30))
	draw_circle(knob, radius * 0.41, Color(0.91, 0.94, 0.84, 0.94))
	draw_arc(knob, radius * 0.41, 0.0, TAU, 40, Color(0.20, 0.39, 0.38, 0.90), 2.0, true)
