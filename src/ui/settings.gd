extends Node
## Options and key bindings, kept in user://settings.cfg.

const FILE := "user://settings.cfg"
const DEFAULTS := {"scale": .75, "shadows": 1, "master": .9, "music": .7, "sens": 1.0, "invert": false, "fov": 68.0, "sub_size": 24, "gore": 1, "grain": 1.0, "fullscreen": false, "bright": 1.0, "vsync": true, "meters": false, "crowd": 1.0}
const ACTIONS := {"forward": KEY_W, "back": KEY_S, "left": KEY_A, "right": KEY_D, "run": KEY_SHIFT, "sneak": KEY_CTRL, "use": KEY_E, "view": KEY_V, "light": KEY_F, "holster": KEY_H, "scrub": KEY_R, "notebook": KEY_N, "map": KEY_M, "watch": KEY_TAB, "handbrake": KEY_SPACE, "radio": KEY_Q, "deed": KEY_C, "take": KEY_T, "stow": KEY_G, "drop": KEY_X, "attack": -1, "aim": -2}
const NAMES := {"forward": "Walk forward / gas", "back": "Walk back / brake", "left": "Left", "right": "Right", "run": "Run", "sneak": "Move quietly", "use": "Use, talk, get in", "view": "First or third person", "light": "Flashlight", "holster": "Pockets", "scrub": "Clean (hold)", "notebook": "Notebook", "map": "Map", "watch": "Look at watch, and the way", "handbrake": "Handbrake", "radio": "Car radio", "deed": "Act (when it is offered)", "take": "Steal (when it is offered)", "stow": "Take out / put away", "drop": "Put down what you hold", "attack": "Strike / fire / use what you hold", "aim": "Aim / look closely"}
var v := DEFAULTS.duplicate()
var keys := ACTIONS.duplicate()
signal changed

func _ready() -> void:
	var c := ConfigFile.new()
	if c.load(FILE) == OK:
		for k: String in DEFAULTS:
			var x: Variant = c.get_value("options", k, DEFAULTS[k])
			if typeof(x) == typeof(DEFAULTS[k]): v[k] = x
		for k: String in ACTIONS:
			var x: Variant = c.get_value("keys", k, ACTIONS[k])
			if x is int: keys[k] = x
	bind(); apply()

func bind() -> void:
	for a: String in keys:
		if not InputMap.has_action(a): InputMap.add_action(a, .3)
		InputMap.action_erase_events(a)
		var code: int = keys[a]
		if code < 0: var m := InputEventMouseButton.new(); m.button_index = -code as MouseButton; InputMap.action_add_event(a, m)
		else: var k := InputEventKey.new(); k.physical_keycode = code as Key; InputMap.action_add_event(a, k)
	var pads := {"use": JOY_BUTTON_A, "view": JOY_BUTTON_Y, "sneak": JOY_BUTTON_B, "holster": JOY_BUTTON_X, "run": JOY_BUTTON_LEFT_STICK, "light": JOY_BUTTON_DPAD_UP, "scrub": JOY_BUTTON_DPAD_DOWN, "notebook": JOY_BUTTON_BACK, "handbrake": JOY_BUTTON_RIGHT_SHOULDER, "radio": JOY_BUTTON_DPAD_LEFT, "map": JOY_BUTTON_DPAD_RIGHT, "deed": JOY_BUTTON_LEFT_SHOULDER, "take": JOY_BUTTON_RIGHT_STICK}
	for a: String in pads: var j := InputEventJoypadButton.new(); j.button_index = pads[a]; InputMap.action_add_event(a, j)
	for q: Array in [["left", JOY_AXIS_LEFT_X, -1.0], ["right", JOY_AXIS_LEFT_X, 1.0], ["forward", JOY_AXIS_LEFT_Y, -1.0], ["back", JOY_AXIS_LEFT_Y, 1.0], ["attack", JOY_AXIS_TRIGGER_RIGHT, 1.0], ["aim", JOY_AXIS_TRIGGER_LEFT, 1.0]]: var m := InputEventJoypadMotion.new(); m.axis = q[1]; m.axis_value = q[2]; InputMap.action_add_event(q[0], m)

func key_name(a: String) -> String:
	var c: int = keys[a]
	return ["", "Left mouse", "Right mouse", "Middle mouse"][-c] if c < 0 and c > -4 else "Mouse %d" % -c if c < 0 else OS.get_keycode_string(c)

func rebind(a: String, code: int) -> void:
	for o: String in keys: if keys[o] == code and o != a: keys[o] = keys[a]  # swap, so nothing is ever unbound
	keys[a] = code
	bind(); store()

func put(k: String, x: Variant) -> void:
	v[k] = x; apply(); store()

func store() -> void:
	var c := ConfigFile.new()
	for k: String in v: c.set_value("options", k, v[k])
	for k: String in keys: c.set_value("keys", k, keys[k])
	c.save(FILE)

func apply() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(v.master, .0001)))
	var m := AudioServer.get_bus_index("Music")
	if m >= 0: AudioServer.set_bus_volume_db(m, linear_to_db(maxf(v.music, .0001)))
	if DisplayServer.get_name() != "headless":
		get_window().scaling_3d_scale = v.scale
		if OS.has_feature("template"): get_window().mode = Window.MODE_FULLSCREEN if v.fullscreen else Window.MODE_WINDOWED
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if v.vsync else DisplayServer.VSYNC_DISABLED)
	changed.emit()
