extends SceneTree
## Headless check: godot --headless --fixed-fps 60 --path . --script tests/smoke.gd
## Drives the real touch layer with synthetic fingers and checks what the player does.

var _failures := 0


func _initialize() -> void:
	_run()


func _run() -> void:
	# Headless windows cannot be resized, so set the logical size: iPhone landscape, in points.
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	root.content_scale_size = Vector2i(844, 390)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _wait(30)
	var player: CharacterBody3D = main.get_node("Player")
	var touch: Control = main.get_node("HUD/TouchControls")
	var arm: Node3D = player.get_node("CameraArm")
	_check("stands on the sidewalk", player.is_on_floor() and absf(player.position.y - 0.08) < 0.05)

	var start := player.position
	_finger(0, Vector2(100, touch.size.y - 100), true)
	_drag(0, Vector2(100, touch.size.y - 180), Vector2(0, -80))
	await _wait(60)
	var walked := start.z - player.position.z
	_check("stick up walks forward (%.2f m)" % walked, walked > 1.8 and walked < 3.0)

	var yaw := arm.rotation.y
	_finger(1, Vector2(touch.size.x - 200, 100), true)
	_drag(1, Vector2(touch.size.x - 100, 100), Vector2(100, 0))
	await _wait(2)
	_check("second finger turns the camera while walking", absf(arm.rotation.y - yaw) > 0.5 and player.velocity.length() > 1.0)
	_drag(1, Vector2(touch.size.x - 200, 100), Vector2(-100, 0))
	_finger(1, Vector2.ZERO, false)

	_finger(2, touch.size - Vector2(146, 58), true)
	_finger(2, touch.size - Vector2(146, 58), false)
	await _wait(40)
	_check("RUN toggles running", player.velocity.length() > 5.0)
	_finger(2, touch.size - Vector2(146, 58), true)
	_finger(2, touch.size - Vector2(146, 58), false)

	_finger(3, touch.size - Vector2(62, 72), true)
	await _wait(12)
	_check("JUMP leaves the ground", player.position.y > 0.4)
	_finger(3, Vector2.ZERO, false)
	_finger(0, Vector2.ZERO, false)
	await _wait(80)
	_check("lifting the thumb stops", player.velocity.length() < 0.05 and player.is_on_floor())

	# Cross the street and back: curbs both ways, then into a building.
	player.position = Vector3(6, 0.1, 40)
	Input.action_press("move_left")
	await _wait(400)
	_check("crosses both curbs, stops at the wall (x %.2f)" % player.position.x, absf(player.position.x + 8.15) < 0.1)
	_check("still on the ground", player.is_on_floor())
	print("SMOKE ", "PASS" if _failures == 0 else "FAIL")
	quit(_failures)


func _finger(index: int, at: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = at
	event.pressed = pressed
	root.push_input(event, true)


func _drag(index: int, at: Vector2, relative: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = at
	event.relative = relative
	root.push_input(event, true)


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame


func _check(what: String, passed: bool) -> void:
	print("ok   " if passed else "FAIL ", what)
	if not passed:
		_failures += 1
