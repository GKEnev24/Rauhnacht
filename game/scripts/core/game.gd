extends Node
## Autoload: input map, settings, and the saved state of a playthrough.

signal settings_changed

signal gained(what: String, amount: int)

const SAVE := "user://rauhnacht.json"
## Pictures a second at the most; more than a screen shows only heats the graphics card.
const FPS: Array[int] = [30, 60, 120, 0]
const CONFIG := "user://settings.cfg"

## Everything a playthrough remembers.
const NEW_GAME := {"mission": 0, "step": 0, "xp": 0, "points": 0, "level": 1, "skills": [], "ore": 0, "axe": 1, "abilities": [], "flasks": 3, "shrines": [], "camps": [], "names": [], "hunts": [], "chests": [], "flags": {}, "pos": null, "inside": "", "ending": "", "time": 0.0, "deaths": 0}

var state := NEW_GAME.duplicate(true)
var settings := {"quality": 2, "fullscreen": true, "vsync": true, "fps": 1, "master": 0.9, "music": 0.7, "sfx": 0.9, "voice": 1.0, "sensitivity": 1.0, "invert_y": false, "subtitles": true, "subtitle_size": 1, "difficulty": 1, "shake": true}
## Automated tests set this so they never touch the player's own save or settings.
var sandbox := false
var save_path := SAVE
## Tests pick endings with this; -1 asks the player.
var autoplay := -1
var gamepad := false


func _enter_tree() -> void:
	sandbox = OS.get_cmdline_user_args().has("--sandbox")
	if OS.get_cmdline_user_args().has("--flow"):
		save_path = "user://flow_test.json"
	_bind("forward", [KEY_W], [], [[JOY_AXIS_LEFT_Y, -1.0]])
	_bind("back", [KEY_S], [], [[JOY_AXIS_LEFT_Y, 1.0]])
	_bind("left", [KEY_A], [], [[JOY_AXIS_LEFT_X, -1.0]])
	_bind("right", [KEY_D], [], [[JOY_AXIS_LEFT_X, 1.0]])
	_bind("look_up", [], [], [[JOY_AXIS_RIGHT_Y, -1.0]])
	_bind("look_down", [], [], [[JOY_AXIS_RIGHT_Y, 1.0]])
	_bind("look_left", [], [], [[JOY_AXIS_RIGHT_X, -1.0]])
	_bind("look_right", [], [], [[JOY_AXIS_RIGHT_X, 1.0]])
	_bind("sprint", [KEY_SHIFT], [JOY_BUTTON_LEFT_STICK])
	_bind("dodge", [KEY_SPACE], [JOY_BUTTON_B])
	_bind("light", [], [JOY_BUTTON_RIGHT_SHOULDER], [], [MOUSE_BUTTON_LEFT])
	_bind("heavy", [], [], [[JOY_AXIS_TRIGGER_RIGHT, 1.0]], [MOUSE_BUTTON_RIGHT])
	_bind("parry", [KEY_Q], [JOY_BUTTON_LEFT_SHOULDER])
	_bind("lock", [KEY_TAB], [JOY_BUTTON_RIGHT_STICK], [], [MOUSE_BUTTON_MIDDLE])
	_bind("heal", [KEY_R], [JOY_BUTTON_X])
	_bind("interact", [KEY_E], [JOY_BUTTON_A])
	_bind("ability_1", [KEY_1], [JOY_BUTTON_DPAD_UP])
	_bind("ability_2", [KEY_2], [JOY_BUTTON_DPAD_RIGHT])
	_bind("ability_3", [KEY_3], [JOY_BUTTON_DPAD_DOWN])
	_bind("ability_4", [KEY_4], [JOY_BUTTON_DPAD_LEFT])
	_bind("map", [KEY_M], [JOY_BUTTON_BACK])
	_bind("skills", [KEY_K])
	_bind("quests", [KEY_J])
	_bind("inventory", [KEY_I])
	_bind("skip", [KEY_SPACE, KEY_ENTER], [JOY_BUTTON_A], [], [MOUSE_BUTTON_LEFT])
	_bind("pause", [KEY_ESCAPE], [JOY_BUTTON_START])
	if not sandbox:
		var cfg := ConfigFile.new()
		if cfg.load(CONFIG) == OK:
			for k: String in settings:
				var v: Variant = cfg.get_value("settings", k, settings[k])
				if typeof(v) == typeof(settings[k]):
					settings[k] = v


## Ends the program at once. The engine's own way out now and then locks up while it takes the graphics apart, and leaves
## a frozen game behind; saves and settings are written the moment they change, so nothing is lost.
func leave() -> void:
	OS.kill(OS.get_process_id())


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		leave()


func _ready() -> void:
	get_tree().auto_accept_quit = false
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
		if key in ["fullscreen", "vsync", "fps"]:
			apply_window()
	settings_changed.emit()


func apply_window() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if settings.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if settings.vsync else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = FPS[clampi(settings.fps, 0, 3)]


func _input(e: InputEvent) -> void:
	if e is InputEventJoypadButton or e is InputEventJoypadMotion and absf(e.axis_value) > 0.4:
		gamepad = true
	elif e is InputEventKey or e is InputEventMouseButton:
		gamepad = false


func new_game() -> void:
	state = NEW_GAME.duplicate(true)


func flag(name: String) -> bool:
	return state.flags.get(name, false)


func set_flag(name: String) -> void:
	state.flags[name] = true


func has(skill: String) -> bool:
	return skill in state.skills


## Works the silver into the axe. False when there is not enough, or nothing left to do.
func forge() -> bool:
	if state.axe >= 5 or state.ore < Rules.AXES[state.axe].ore:
		return false
	state.ore -= Rules.AXES[state.axe].ore
	state.axe += 1
	return true


func add_xp(n: int) -> void:
	state.xp += n
	gained.emit("xp", n)
	while state.xp >= xp_needed():
		state.xp -= xp_needed()
		state.level += 1
		state.points += 1
		gained.emit("level", state.level)


func xp_needed() -> int:
	return 70 + 45 * int(state.level)


func add_ore(n: int) -> void:
	state.ore += n
	gained.emit("ore", n)


func learn(ability: String) -> void:
	if not ability in state.abilities:
		state.abilities.append(ability)
		gained.emit("ability", Rules.ABILITY_ORDER.find(ability))


var _kept := {}


func save() -> void:
	_kept = state.duplicate(true)
	if sandbox and save_path == SAVE:
		return
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(state))
	else:
		push_error("Could not write the save file: %s" % error_string(FileAccess.get_open_error()))


## Back to the last checkpoint after a death.
func reload() -> void:
	if not _kept.is_empty():
		var deaths: int = state.deaths
		state = _kept.duplicate(true)
		state.deaths = deaths


func has_save() -> bool:
	return not _read_save().is_empty()


## The saved journey without entering it, or {}.
func peek() -> Dictionary:
	return _read_save()


func load_save() -> bool:
	var d := _read_save()
	if d.is_empty():
		return false
	state = d
	_kept = d.duplicate(true)
	return true


## Returns {} for a missing, damaged or incompatible file, so the menu just offers a new game.
func _read_save() -> Dictionary:
	if sandbox and save_path == SAVE or not FileAccess.file_exists(save_path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if not parsed is Dictionary:
		return {}
	var out := NEW_GAME.duplicate(true)
	for k: String in out:
		var v: Variant = parsed.get(k)
		if k == "pos":
			out[k] = v if v is Array and v.size() == 3 else null
		elif out[k] is int and v is float:
			out[k] = int(v)
		elif typeof(v) == typeof(out[k]):
			out[k] = v
		else:
			return {}
	for k: String in ["shrines", "camps", "names", "hunts", "chests"]:
		out[k] = out[k].map(func(v: Variant) -> int: return int(v))
	return out
