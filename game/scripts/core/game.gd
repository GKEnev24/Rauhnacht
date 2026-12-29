extends Node
## Autoload: input map, settings, and the saved state of a playthrough.

signal settings_changed

signal gained(what: String, amount: int)

const SAVE := "user://rauhnacht.json"
## Pictures a second at the most; more than a screen shows only heats the graphics card.
const FPS: Array[int] = [30, 60, 120, 1000]
const CONFIG := "user://settings.cfg"

## The keys the player may change: a key by its place on the board, or a mouse button as a number below zero.
const KEYS := {"forward": KEY_W, "back": KEY_S, "left": KEY_A, "right": KEY_D, "sprint": KEY_SHIFT, "sneak": KEY_CTRL, "interact": KEY_E, "light": -MOUSE_BUTTON_LEFT, "heavy": -MOUSE_BUTTON_RIGHT, "dodge": KEY_SPACE, "parry": KEY_Q, "lock": KEY_TAB, "heal": KEY_R, "aim": KEY_F, "stow": KEY_X, "ability_1": KEY_1, "ability_2": KEY_2, "ability_3": KEY_3, "ability_4": KEY_4, "map": KEY_M, "skills": KEY_K, "quests": KEY_J, "inventory": KEY_I, "wait": KEY_T, "photo": KEY_P}
const BUTTONS: Array[int] = [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_XBUTTON1, MOUSE_BUTTON_XBUTTON2]

## Everything a playthrough remembers.
const NEW_GAME := {"tale": 2, "hour": -1.0, "mission": 0, "step": 0, "waves": 0, "xp": 0, "points": 0, "level": 1, "skills": [], "ore": 0, "coins": 12, "goods": {}, "gear": ["axe"], "weapon": "axe", "body": "", "arms": "", "meal": {}, "drunk": 0.0, "purses": {}, "axe": 1, "abilities": [], "flasks": 3, "shrines": [], "camps": [], "names": [], "hunts": [], "chests": [], "flags": {}, "tasks": {}, "job": {}, "finds": [], "known": [], "records": {}, "seen": "", "marks": [], "track": "", "paths": {}, "home": {}, "stable": [], "steed": "", "dog_coat": 0, "pos": null, "inside": "", "ending": "", "time": 0.0, "deaths": 0}

var state := NEW_GAME.duplicate(true)
var settings := {"quality": 2, "fullscreen": true, "vsync": true, "fps": 1, "master": 0.9, "music": 0.7, "sfx": 0.9, "voice": 1.0, "wind": 0.7, "sensitivity": 1.0, "invert_y": false, "subtitles": true, "subtitle_size": 1, "difficulty": 1, "shake": true, "small_map": false}
var keys := KEYS.duplicate()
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
	_bind("forward", [], [], [[JOY_AXIS_LEFT_Y, -1.0]])
	_bind("back", [], [], [[JOY_AXIS_LEFT_Y, 1.0]])
	_bind("left", [], [], [[JOY_AXIS_LEFT_X, -1.0]])
	_bind("right", [], [], [[JOY_AXIS_LEFT_X, 1.0]])
	_bind("look_up", [], [], [[JOY_AXIS_RIGHT_Y, -1.0]])
	_bind("look_down", [], [], [[JOY_AXIS_RIGHT_Y, 1.0]])
	_bind("look_left", [], [], [[JOY_AXIS_RIGHT_X, -1.0]])
	_bind("look_right", [], [], [[JOY_AXIS_RIGHT_X, 1.0]])
	_bind("sprint", [], [JOY_BUTTON_LEFT_STICK])
	_bind("sneak", []) # a stick pushed gently does the same
	_bind("dodge", [], [JOY_BUTTON_B])
	_bind("light", [], [JOY_BUTTON_RIGHT_SHOULDER])
	_bind("heavy", [], [], [[JOY_AXIS_TRIGGER_RIGHT, 1.0]])
	_bind("parry", [], [JOY_BUTTON_LEFT_SHOULDER])
	_bind("lock", [], [JOY_BUTTON_RIGHT_STICK])
	_bind("heal", [], [JOY_BUTTON_X])
	_bind("interact", [], [JOY_BUTTON_A])
	_bind("aim", [], [], [[JOY_AXIS_TRIGGER_LEFT, 1.0]])
	_bind("ability_1", [], [JOY_BUTTON_DPAD_UP])
	_bind("ability_2", [], [JOY_BUTTON_DPAD_RIGHT])
	_bind("ability_3", [], [JOY_BUTTON_DPAD_DOWN])
	_bind("ability_4", [], [JOY_BUTTON_DPAD_LEFT])
	_bind("map", [], [JOY_BUTTON_BACK])
	_bind("stow", [], [JOY_BUTTON_Y])
	_bind("skills", [])
	_bind("quests", [])
	_bind("inventory", [])
	_bind("photo", [])
	_bind("wait", [])
	_bind("skip", [KEY_SPACE, KEY_ENTER], [JOY_BUTTON_A], [], [MOUSE_BUTTON_LEFT])
	_bind("pause", [KEY_ESCAPE], [JOY_BUTTON_START])
	if not sandbox:
		read_settings(CONFIG)
	_use_keys()


## Older files know fewer settings, and none of the keys: whatever is missing or makes no sense keeps its first value.
func read_settings(path: String) -> void:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return
	for k: String in settings:
		var v: Variant = cfg.get_value("settings", k, settings[k])
		if typeof(v) == typeof(settings[k]):
			settings[k] = v
	for a: String in KEYS:
		var c: Variant = cfg.get_value("keys", a, KEYS[a])
		keys[a] = c if c is int and (c > 0 or -c in BUTTONS) else KEYS[a]
	# This action came later: its first key may be in use for something else already
	if cfg.has_section("keys") and not cfg.has_section_key("keys", "sneak"):
		for c: int in [KEY_CTRL, KEY_C, KEY_X, KEY_Z, KEY_V]:
			keys.sneak = 0
			if keys.find_key(c) == null:
				keys.sneak = c
				break
	# Two actions on one key can only come from a damaged file
	if keys.values().any(func(c: int) -> bool: return keys.values().count(c) > 1):
		keys = KEYS.duplicate()


func write_settings(path: String) -> void:
	var cfg := ConfigFile.new()
	for k: String in settings:
		cfg.set_value("settings", k, settings[k])
	for a: String in keys:
		cfg.set_value("keys", a, int(keys[a]))
	cfg.save(path)


## Ends the program at once. The engine's own way out now and then locks up while it takes the graphics apart, and leaves
## a frozen game behind; saves and settings are written the moment they change, so nothing is lost.
func leave() -> void:
	OS.kill(OS.get_process_id())


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		leave()
	elif not sandbox and what in [NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_FOCUS_OUT]:
		_pace(what == NOTIFICATION_APPLICATION_FOCUS_IN)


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


## The key or mouse button in an event as a number for `keys`, or 0 if it cannot be used.
func code_of(e: InputEvent) -> int:
	if e is InputEventKey and not e.physical_keycode in [KEY_ESCAPE, KEY_META]:
		return e.physical_keycode
	if e is InputEventMouseButton and e.button_index in BUTTONS:
		return -e.button_index
	return 0


## Gives an action a new key. If another action has it already, the two change places; returns that action or "".
func rebind(action: String, code: int) -> String:
	var other: Variant = keys.find_key(code)
	if other != null:
		keys[other] = keys[action]
	keys[action] = code
	_use_keys()
	_save_settings()
	return other if other != null and other != action else ""


func reset_keys() -> void:
	keys = KEYS.duplicate()
	_use_keys()
	_save_settings()


func _use_keys() -> void:
	for a: String in keys:
		for e in InputMap.action_get_events(a):
			if e is InputEventKey or e is InputEventMouseButton:
				InputMap.action_erase_event(a, e)
		_give(a, keys[a])
	# The wheel button locks on as well, while nothing else wants it
	if keys.find_key(-MOUSE_BUTTON_MIDDLE) == null:
		_give("lock", -MOUSE_BUTTON_MIDDLE)


func _give(action: String, code: int) -> void:
	if code < 0:
		var b := InputEventMouseButton.new()
		b.button_index = -code as MouseButton
		InputMap.action_add_event(action, b)
	else:
		var k := InputEventKey.new()
		k.physical_keycode = code as Key
		InputMap.action_add_event(action, k)


func _save_settings() -> void:
	if not sandbox:
		write_settings(CONFIG)


func set_setting(key: String, value: Variant) -> void:
	settings[key] = value
	_save_settings()
	if not sandbox and key in ["fullscreen", "vsync", "fps"]:
		apply_window()
	settings_changed.emit()


## Whether the mouse turns the camera or moves over a page.
var mouse_held := false


## A check that runs unseen never takes the real mouse: somebody may be working with it.
func hold_mouse(on: bool) -> void:
	mouse_held = on
	if not sandbox:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if on else Input.MOUSE_MODE_VISIBLE


func apply_window() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if settings.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if settings.vsync else DisplayServer.VSYNC_DISABLED)
	_pace(true)


## Never more pictures than the screen can show: the rest are thrown away, and the graphics card runs at full load for them. Few while nobody looks.
## With vertical sync the screen itself keeps the time. A limit of the same number beside it runs a hair faster or slower, and every few
## seconds a picture is shown twice.
func _pace(watched: bool) -> void:
	var shown := DisplayServer.screen_get_refresh_rate()
	var most := roundi(shown) if shown > 20.0 else 60
	var limit: int = FPS[clampi(settings.fps, 0, 3)]
	Engine.max_fps = 15 if not watched else (0 if settings.vsync and limit >= most else mini(limit, most))


func _input(e: InputEvent) -> void:
	if e is InputEventJoypadButton or e is InputEventJoypadMotion and absf(e.axis_value) > 0.4:
		gamepad = true
	elif e is InputEventKey or e is InputEventMouseButton:
		gamepad = false


func new_game() -> void:
	state = NEW_GAME.duplicate(true)
	Fog.read("")


## Seconds of play since the start; it stands still while the game is paused. Rests between attacks are counted by it.
var clock := 0.0


func _physics_process(delta: float) -> void:
	clock += delta


## The next step of the world. The tree's own signal also comes while the game is paused; whoever counts, runs or falls by it would go on
## behind the menu.
func tick() -> void:
	await get_tree().physics_frame
	while get_tree().paused:
		await get_tree().physics_frame


func flag(name: String) -> bool:
	return state.flags.get(name, false)


func set_flag(name: String) -> void:
	state.flags[name] = true


func has(skill: String) -> bool:
	return skill in state.skills


## Works the silver into the axe. False when there is not enough, or nothing left to do.
func forge() -> bool:
	if state.axe >= 5 or state.ore < Rules.forging():
		return false
	state.ore -= Rules.forging()
	state.axe += 1
	return true


func add_xp(n: int) -> void:
	if has("y2"):
		n = ceili(n * 1.15)
	if Nights.on(10):
		n = ceili(n * 1.5)
	if Homestead.rested():
		n = ceili(n * 1.25)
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


func add_coins(n: int) -> void:
	if n == 0:
		return
	state.coins += n
	gained.emit("coins", n)


# ---- Trade: what he owns, wears and has in his stomach ----

func owns(id: String) -> bool:
	# What hangs on the tree at home, or is on its way there, is not bought twice
	return id in state.gear or Rules.GOODS[id].kind == "trim" and (count(id) > 0 or Yule.hung(id))


func count(id: String) -> int:
	return int(state.goods.get(id, 0))


## False when the purse is too light, or he has the thing already.
func buy(id: String) -> bool:
	var g: Dictionary = Rules.GOODS[id]
	if state.coins < Rules.asks(id) or owns(id):
		return false
	state.coins -= Rules.asks(id)
	if g.kind in Rules.KEPT:
		state.gear.append(id)
		if id == "map":
			Fog.charted()
	elif g.has("ore"):
		add_ore(g.ore)
	elif g.kind != "service":
		state.goods[id] = count(id) + g.get("pack", 1)
	return true


## What was found, shot or caught.
func add_goods(id: String, n: int) -> void:
	state.goods[id] = count(id) + n
	gained.emit("goods:" + id, n)


func sell(id: String) -> void:
	if count(id) > 0:
		state.goods[id] = count(id) - 1
		add_coins(Rules.fetches(id))


## Over a fire raw things become a meal.
func cook(id: String) -> void:
	if count(id) > 0:
		state.goods[id] = count(id) - 1
		add_goods(Rules.GOODS[id].cooks, 1)


func sell_ore(n: int) -> void:
	n = mini(n, state.ore)
	state.ore -= n
	if n > 0:
		add_coins(n * Rules.pays())


## Puts a thing on, or off again; a weapon is only changed for another.
func wear(id: String) -> void:
	var kind: String = Rules.GOODS[id].kind
	state[kind] = "" if state[kind] == id and kind != "weapon" else id


func too_drunk(id: String) -> bool:
	return state.drunk + _strength(id) > Rules.FULL


func _strength(id: String) -> float:
	return Rules.GOODS[id].get("drunk", 0.0) * (0.5 if has("m5") else 1.0)


## Uses one up. What lasts takes the place of the last thing of its kind.
func use_up(id: String) -> bool:
	if count(id) < 1 or too_drunk(id):
		return false
	state.goods[id] = count(id) - 1
	var g: Dictionary = Rules.GOODS[id]
	if g.kind != "now":
		state.meal[g.kind] = [id, Rules.LASTS * (2.0 if has("m3") else 1.0)]
	state.drunk += _strength(id)
	if g.has("sober"):
		state.drunk = 0.0
	return true


## Fills the pipe with one of a herb and lights it.
func smoke(id: String) -> bool:
	var filled := "pipe_" + id
	if count(id) < 1 or not Rules.GOODS.has(filled) or not owns("pipe") or too_drunk(filled):
		return false
	state.goods[id] = count(id) - 1
	state.meal["pipe"] = [filled, Rules.LASTS * (2.0 if has("m3") else 1.0)]
	state.drunk += _strength(filled)
	return true


## Time passes. Returns what has just worn off, or "".
func digest(dt: float) -> String:
	state.drunk = maxf(state.drunk - dt / 260.0, 0.0)
	for kind: String in state.meal:
		state.meal[kind][1] -= dt
		if state.meal[kind][1] <= 0.0:
			var id: String = state.meal[kind][0]
			state.meal.erase(kind)
			return id
	return ""


## All that armor, food and drink add up to for one thing (see Rules.GOODS).
func boon(what: String) -> float:
	var sum := 0.0
	for id: String in [state.body, state.arms]:
		if id != "":
			sum += Rules.GOODS[id].gives.get(what, 0.0) * (1.25 if what in ["guard", "brace"] and has("m6") else 1.0)
	for kind: String in state.meal:
		sum += Rules.GOODS[state.meal[kind][0]].gives.get(what, 0.0)
	return sum


## How unsteady he is, from 0 to 1. The first glass does nothing.
func tipsy() -> float:
	return clampf((state.drunk - 0.5) / 1.3, 0.0, 1.0)


func learn(ability: String) -> void:
	if not ability in state.abilities:
		state.abilities.append(ability)
		gained.emit("ability", Rules.ABILITY_ORDER.find(ability))


var _kept := {}


func save() -> void:
	state.seen = Fog.text()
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
	Fog.read(state.seen)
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
		if k in ["waves", "tale", "hour", "coins", "goods", "gear", "weapon", "body", "arms", "meal", "drunk", "purses", "tasks", "job", "finds", "known", "records", "seen", "marks", "track", "paths", "home", "stable", "steed", "dog_coat"] and not parsed.has(k):
			continue # saved before 4.3
		var v: Variant = parsed.get(k)
		if k == "pos":
			out[k] = v if v is Array and v.size() == 3 else null
		elif out[k] is int and v is float:
			out[k] = int(v)
		elif typeof(v) == typeof(out[k]):
			out[k] = v
		else:
			return {}
	if not parsed.has("tale"):
		out.mission = _moved(out.mission, out.step)
	# Until 5.0 the smith's mare came to everybody after the first mission: whoever had her keeps her
	if not parsed.has("steed") and out.mission >= 1:
		out.stable = ["vroni"]
		out.steed = "vroni"
	out.stable = out.stable.filter(func(id: Variant) -> bool: return Stable.HORSES.has(id))
	if not out.steed in out.stable:
		out.steed = "" if out.stable.is_empty() else out.stable[0]
	# Things this version does not know are left behind
	out.gear = out.gear.filter(func(id: Variant) -> bool: return Rules.GOODS.has(id))
	for k: String in Rules.GEAR:
		if not out[k] in out.gear:
			out[k] = "axe" if k == "weapon" else ""
	for id: Variant in out.goods.keys():
		if not Rules.GOODS.has(id):
			out.goods.erase(id)
	for kind: Variant in out.meal.keys():
		var m: Variant = out.meal[kind]
		if not (m is Array and m.size() == 2 and Rules.GOODS.has(m[0]) and Rules.GOODS[m[0]].has("gives")):
			out.meal.erase(kind)
	for who: Variant in out.purses.keys():
		var p: Variant = out.purses[who]
		if not (Rules.SHOPS.has(who) and p is Array and p.size() == 2 and p.all(func(n: Variant) -> bool: return n is float)):
			out.purses.erase(who)
	out.finds = out.finds.filter(func(k: Variant) -> bool: return k is String)
	out.known = out.known.filter(func(k: Variant) -> bool: return k is String)
	for k: Variant in out.records.keys():
		if not out.records[k] is float:
			out.records.erase(k)
	out.marks = out.marks.filter(func(m: Variant) -> bool: return m is Array and m.size() == 2 and m.all(func(v: Variant) -> bool: return v is float))
	for id: Variant in out.paths.keys():
		if not out.paths[id] is float:
			out.paths.erase(id)
	for id: Variant in out.home.keys():
		if not out.home[id] is float:
			out.home.erase(id)
	out.job = Jobs.sound(out.job, out.tasks.get("job"))
	for id: Variant in out.tasks.keys():
		if id is String and id == "job" and not out.job.is_empty():
			continue
		var known := Folk.TASKS.filter(func(q: Dictionary) -> bool: return q.id == id)
		if known.is_empty() or not out.tasks[id] is float or out.tasks[id] >= Folk.steps(known[0], out.paths).size():
			out.tasks.erase(id)
	for k: String in ["shrines", "camps", "names", "hunts", "chests"]:
		out[k] = out[k].map(func(v: Variant) -> int: return int(v))
	return out


## Five chapters were added in 4.3. An older save keeps its place; one that had only just reached a new chapter's spot plays it.
static func _moved(mission: int, step: int) -> int:
	var add := 0
	for first: int in [10, 12, 14, 16, 18]:
		if mission > first or mission == first and step > 0:
			add += 1
	return mission + add
