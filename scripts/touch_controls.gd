class_name TouchControls
extends Control
## Left half: a stick that appears under the thumb. Right half: drag to look.
## RUN is a toggle, JUMP is a tap. Every finger is tracked separately.

const STICK_RADIUS := 56.0
const BUTTON_RADIUS := 36.0
const LOOK_SPEED := 0.007
const ACTIONS: Array[StringName] = [&"move_left", &"move_right", &"move_forward", &"move_back"]

## Emitted with radians of camera movement.
signal looked(amount: Vector2)

var _stick_finger := -1
var _look_finger := -1
var _jump_finger := -1
var _stick_center := Vector2.ZERO
var _stick := Vector2.ZERO
var _running := false


func _notification(what: int) -> void:
	# iOS can swallow the finger-up event when the page loses focus.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_release_all()
	elif what == NOTIFICATION_RESIZED:
		_release_all()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_press(event.index, event.position)
		else:
			_release(event.index)
	elif event is InputEventScreenDrag:
		if event.index == _stick_finger:
			_move_stick(event.position)
		elif event.index == _look_finger:
			looked.emit(event.relative * LOOK_SPEED)


func _press(finger: int, at: Vector2) -> void:
	if at.distance_to(_jump_center()) < BUTTON_RADIUS * 1.25:
		_jump_finger = finger
		Input.action_press(&"jump")
	elif at.distance_to(_run_center()) < BUTTON_RADIUS * 1.25:
		_running = not _running
		_apply_run()
	elif at.x < size.x * 0.5 and _stick_finger == -1:
		_stick_finger = finger
		_stick_center = at
		_move_stick(at)
	elif at.x >= size.x * 0.5 and _look_finger == -1:
		_look_finger = finger
	queue_redraw()


func _release(finger: int) -> void:
	if finger == _stick_finger:
		_stick_finger = -1
		_stick = Vector2.ZERO
		_apply_stick()
	elif finger == _look_finger:
		_look_finger = -1
	elif finger == _jump_finger:
		_jump_finger = -1
		Input.action_release(&"jump")
	queue_redraw()


func _release_all() -> void:
	for finger: int in [_stick_finger, _look_finger, _jump_finger]:
		if finger != -1:
			_release(finger)
	queue_redraw()


func _move_stick(at: Vector2) -> void:
	_stick = ((at - _stick_center) / STICK_RADIUS).limit_length()
	_apply_stick()
	queue_redraw()


func _apply_stick() -> void:
	var strengths := [-_stick.x, _stick.x, -_stick.y, _stick.y]
	for i in ACTIONS.size():
		if strengths[i] > 0.0:
			Input.action_press(ACTIONS[i], strengths[i])
		else:
			Input.action_release(ACTIONS[i])


func _apply_run() -> void:
	if _running:
		Input.action_press(&"run")
	else:
		Input.action_release(&"run")


func _jump_center() -> Vector2:
	return size - Vector2(62, 72)


func _run_center() -> Vector2:
	return size - Vector2(146, 58)


func _draw() -> void:
	var center := _stick_center if _stick_finger != -1 else Vector2(100, size.y - 98)
	draw_circle(center, STICK_RADIUS, Color(0.08, 0.08, 0.14, 0.28))
	draw_arc(center, STICK_RADIUS, 0, TAU, 48, Color(1, 1, 1, 0.7), 2.0, true)
	draw_circle(center + _stick * STICK_RADIUS, 25, Color(1, 1, 1, 0.75))
	_draw_button(_jump_center(), "JUMP", _jump_finger != -1)
	_draw_button(_run_center(), "RUN", _running)


func _draw_button(center: Vector2, text: String, lit: bool) -> void:
	draw_circle(center, BUTTON_RADIUS, Color(0.95, 0.25, 0.55, 0.85) if lit else Color(0.08, 0.08, 0.14, 0.45))
	draw_arc(center, BUTTON_RADIUS, 0, TAU, 40, Color(1, 1, 1, 0.7), 2.0, true)
	draw_string(get_theme_default_font(), center + Vector2(-BUTTON_RADIUS, 5), text,
			HORIZONTAL_ALIGNMENT_CENTER, BUTTON_RADIUS * 2.0, 14, Color.WHITE)
