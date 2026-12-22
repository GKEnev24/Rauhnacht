extends Node
## Autoload: input map, settings, and the saved state of a playthrough.

signal settings_changed

const SAVE := "user://save.json"
const CONFIG := "user://settings.cfg"

const NEW_GAME := {"step": 0, "lamps": [], "stars": [], "bells": [], "notes": [], "flags": {}, "pos": null, "ending": ""}

var state := NEW_GAME.duplicate(true)
var settings := {"quality": 2, "fullscreen": true, "vsync": true, "master": 0.9, "music": 0.8, "sfx": 0.9, "sensitivity": 1.0, "invert_y": false, "text_speed": 1}
## Automated tests set this so they never touch the player's own save or settings.
var sandbox := false


func _enter_tree() -> void:
	sandbox = OS.get_cmdline_user_args().has("--sandbox")
	_bind("forward", [KEY_W, KEY_UP], [], [[JOY_AXIS_LEFT_Y, -1.0]])
	_bind("back", [KEY_S, KEY_DOWN], [], [[JOY_AXIS_LEFT_Y, 1.0]])
	_bind("left", [KEY_A, KEY_LEFT], [], [[JOY_AXIS_LEFT_X, -1.0]])
	_bind("right", [KEY_D, KEY_RIGHT], [], [[JOY_AXIS_LEFT_X, 1.0]])
	_bind("look_up", [], [], [[JOY_AXIS_RIGHT_Y, -1.0]])
	_bind("look_down", [], [], [[JOY_AXIS_RIGHT_Y, 1.0]])
	_bind("look_left", [], [], [[JOY_AXIS_RIGHT_X, -1.0]])
	_bind("look_right", [], [], [[JOY_AXIS_RIGHT_X, 1.0]])
	_bind("run", [KEY_SHIFT], [JOY_BUTTON_LEFT_SHOULDER], [[JOY_AXIS_TRIGGER_LEFT, 1.0]])
	_bind("interact", [KEY_E], [JOY_BUTTON_A])
	_bind("flare", [KEY_F], [JOY_BUTTON_X], [], [MOUSE_BUTTON_RIGHT])
	_bind("advance", [KEY_E, KEY_SPACE, KEY_ENTER], [JOY_BUTTON_A], [], [MOUSE_BUTTON_LEFT])
	_bind("pause", [KEY_ESCAPE], [JOY_BUTTON_START])
	if not sandbox:
		var cfg := ConfigFile.new()
		if cfg.load(CONFIG) == OK:
			for k: String in settings:
				var v: Variant = cfg.get_value("settings", k, settings[k])
				if typeof(v) == typeof(settings[k]):
					settings[k] = v


func _ready() -> void:
	if not sandbox:
		apply_window()


func _bind(action: StringName, keys: Array, pads := [], axes := [], mouse := []) -> void:
	InputMap.add_action(action, 0.25)
	for k: Key in keys:
		var e := InputEventKey.new()
		e.physical_keycode = k
		InputMap.action_add_event(action, e)
	for b: JoyButton in pads:
		var e := InputEventJoypadButton.new()
		e.button_index = b
		InputMap.action_add_event(action, e)
	for a: Array in axes:
		var e := InputEventJoypadMotion.new()
		e.axis = a[0]
		e.axis_value = a[1]
		InputMap.action_add_event(action, e)
	for b: MouseButton in mouse:
		var e := InputEventMouseButton.new()
		e.button_index = b
		InputMap.action_add_event(action, e)


func set_setting(key: String, value: Variant) -> void:
	settings[key] = value
	if not sandbox:
		var cfg := ConfigFile.new()
		for k: String in settings:
			cfg.set_value("settings", k, settings[k])
		cfg.save(CONFIG)
		if key in ["fullscreen", "vsync"]:
			apply_window()
	settings_changed.emit()


func apply_window() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if settings.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if settings.vsync else DisplayServer.VSYNC_DISABLED)


func new_game() -> void:
	state = NEW_GAME.duplicate(true)


func flag(name: String) -> bool:
	return state.flags.get(name, false)


func set_flag(name: String) -> void:
	state.flags[name] = true


func save() -> void:
	if sandbox:
		return
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(state))
	else:
		push_error("Could not write the save file: %s" % error_string(FileAccess.get_open_error()))


func has_save() -> bool:
	return not _read_save().is_empty()


func load_save() -> bool:
	var d := _read_save()
	if d.is_empty():
		return false
	state = d
	return true


## Returns {} for a missing, damaged or incompatible file, so the menu just offers a new game.
func _read_save() -> Dictionary:
	if sandbox or not FileAccess.file_exists(SAVE):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	if not parsed is Dictionary:
		return {}
	var out := NEW_GAME.duplicate(true)
	for k: String in out:
		if not parsed.has(k):
			return {}
		if k != "pos" and typeof(parsed[k]) != typeof(out[k]) and not (k == "step" and parsed[k] is float):
			return {}
		out[k] = parsed[k]
	out.step = int(out.step)
	for k: String in ["stars", "bells", "notes"]:
		out[k] = out[k].map(func(v: Variant) -> int: return int(v))
	if out.pos != null and not (out.pos is Array and out.pos.size() == 3):
		out.pos = null
	return {} if out.step <= 0 else out
