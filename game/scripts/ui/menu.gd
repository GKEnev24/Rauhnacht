class_name Menu
extends CanvasLayer
## Title, pause, the book (map, skills, quests, inventory), settings, death and credits. Opening one pauses the game.

## Each page also has a key of its own, named after it.
const TABS := ["Map", "Skills", "Quests", "Inventory"]

signal start(fresh: bool)
signal travel(shrine: int)
signal retry
signal to_title
signal closed

var valley: Valley
var player: Player
var story: Director
var open := ""
var _root := Control.new()
var _dim := ColorRect.new()
var _tab := 0
## The entry last looked at in quests and inventory.
var _entry := {}
## The skill learned a moment ago
var _fresh := ""


func _ready() -> void:
	layer = 10
	Input.set_custom_mouse_cursor(Look.piece("pointer") if DisplayServer.get_name() != "headless" else null)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_dim.color = Color(0.01, 0.012, 0.016, 0.86)
	_dim.material = ShaderMaterial.new()
	_dim.material.shader = load("res://shaders/backdrop.gdshader")
	add_child(Look.fill(_dim))
	add_child(Look.fill(_root))
	hide_all()


func _clear() -> void:
	for c in _root.get_children():
		_root.remove_child(c)
		c.queue_free()


func hide_all() -> void:
	_clear()
	_put_away()
	visible = false
	open = ""


func close() -> void:
	if open in ["", "title", "death", "credits", "loading"]:
		return
	hide_all()
	get_tree().paused = false
	Game.hold_mouse(true)
	closed.emit()


func _show(what: String, dim := 0.86) -> void:
	_clear()
	visible = true
	if open != what:
		_root.modulate.a = 0.0
		create_tween().tween_property(_root, "modulate:a", 1.0, 0.18)
	open = what
	_dim.color.a = dim
	_dim.visible = dim > 0.0 or what == "death"
	Game.hold_mouse(false)
	if what != "title":
		get_tree().paused = true


func _unhandled_input(e: InputEvent) -> void:
	if open == "":
		return
	if open == "photo" and not e.is_action_pressed("pause"):
		return
	if e.is_action_pressed("pause") or e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		match open:
			"settings":
				title() if _from_title else pause()
			"keys":
				settings()
			"confirm":
				title()
			"title", "death", "credits", "loading", "journey":
				pass
			_:
				close()
	elif open == "wait" and e.is_action_pressed("wait"):
		get_viewport().set_input_as_handled()
		close()
	elif open == "journal":
		for i in TABS.size():
			if e.is_action_pressed(TABS[i].to_lower()):
				get_viewport().set_input_as_handled()
				close() if i == _tab or e is InputEventJoypadButton else journal(i)
				return
		if e is InputEventJoypadButton and e.pressed and e.button_index in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
			journal(posmod(_tab + (1 if e.button_index == JOY_BUTTON_RIGHT_SHOULDER else -1), TABS.size()))
	elif open == "shop" and not e.is_echo():
		var pad: bool = e is InputEventJoypadButton and e.pressed
		var way := int(e.is_action_pressed("right") and not e is InputEventJoypadMotion or pad and e.button_index == JOY_BUTTON_RIGHT_SHOULDER) \
				- int(e.is_action_pressed("left") and not e is InputEventJoypadMotion or pad and e.button_index == JOY_BUTTON_LEFT_SHOULDER)
		if way:
			get_viewport().set_input_as_handled()
			var all := _counters(_keeper)
			_counter = all[posmod(all.find(_counter) + way, all.size())]
			Sound.play("ui_move", -6.0)
			shop(_keeper)


func _column(width: float, anchor := 0.0, left := 140.0) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.anchor_left = anchor
	v.anchor_right = anchor
	v.anchor_bottom = 1.0
	v.offset_left = left
	v.offset_right = left + width
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 6)
	_root.add_child(v)
	return v


func _focus_first(n: Node) -> void:
	for b in n.find_children("*", "Button", true, false):
		if not (b as Button).disabled:
			(b as Button).grab_focus.call_deferred()
			return


# ---- Title ----

var _from_title := false


func title() -> void:
	_from_title = true
	_show("title", 0.0)
	_shade()
	var v := _column(700, 1.0, -800.0)
	v.add_child(_middle(Look.label("Rauhnacht", 142, Look.BONE, "black")))
	v.add_child(_middle(Look.label("Kaltental, Christmas Eve 1648", 29, Look.BRASS, "caps")))
	v.add_child(Look.ornament(520))
	v.add_child(Look.gap(44))
	if Game.has_save():
		_word(v, "resume", "Continue", func() -> void: start.emit(false))
		var d := Game.peek()
		if not d.is_empty():
			var far: Array = Saga.MISSIONS[mini(d.mission, Saga.MISSIONS.size() - 1)]
			v.add_child(_middle(Look.label("%s, %s. Level %d" % [far[1], far[0], d.level], 23, Look.DIM, "italic")))
			v.add_child(Look.gap(8))
	_word(v, "new", "New game", func() -> void:
		if Game.has_save():
			_confirm()
		else:
			start.emit(true))
	_word(v, "settings", "Settings", func() -> void: settings())
	_word(v, "credits", "Credits", func() -> void: credits(false))
	_word(v, "quit", "Quit", func() -> void: Game.leave())
	_focus_first(v)


## What stands on the screen while the next scene is built. The scene that follows shows the same until it is ready.
static var veil := {}


func loading() -> void:
	_show("loading", 0.0)
	get_tree().paused = false
	_root.modulate.a = 1.0
	var black := ColorRect.new()
	black.color = Color("050608")
	black.name = "Veil"
	_root.add_child(Look.fill(black))
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 6)
	black.add_child(Look.fill(v))
	if veil.name == "":
		return
	var p := Look.pic("story", 96, Look.BRASS)
	v.add_child(p)
	v.add_child(Look.gap(8))
	for l: Label in [Look.label(veil.part, 28, Look.BRASS, "caps"), Look.label(veil.name, 72, Look.BONE, "caps")]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
	v.add_child(Look.ornament(620))
	var tip := Look.label(veil.tip, 27, Look.DIM, "italic")
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(tip)


## Lets the game show through again.
func unveil() -> void:
	veil = {}
	var black := _root.get_node_or_null("Veil")
	if black == null:
		return
	open = ""
	var t := create_tween()
	t.tween_property(black, "modulate:a", 0.0, 0.7)
	t.tween_callback(func() -> void:
		if open == "":
			hide_all()
		elif is_instance_valid(black):
			black.queue_free())


## Night behind a column of words on the right.
func _shade() -> void:
	var g := ColorRect.new()
	g.material = Mats.shader("column")
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(Look.fill(g))


static func _middle(l: Label) -> Label:
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


## A word in the middle of a column, on gold leaf when it is chosen.
func _word(v: Control, id: String, text: String, what: Callable, size := 32) -> Button:
	var b := Look.button(text, size, true)
	b.name = "Word_" + id
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.custom_minimum_size.x = 330
	b.pressed.connect(what)
	v.add_child(b)
	return b


func _add(v: Control, id: String, text: String, what: Callable, size := 34) -> Button:
	var b := Look.mark(Look.button(text, size), id, size)
	b.pressed.connect(what)
	v.add_child(b)
	return b


func _confirm() -> void:
	_show("confirm", 0.6)
	_shade()
	var v := _column(700, 1.0, -800.0)
	v.add_child(_middle(Look.label("Begin again?", 60, Look.BONE, "caps")))
	v.add_child(_middle(Look.para("Your saved journey will be replaced.", 28, Look.DIM)))
	v.add_child(Look.ornament(420))
	v.add_child(Look.gap(20))
	_word(v, "back", "Keep my journey", func() -> void: title())
	_word(v, "new", "Start over", func() -> void: start.emit(true))
	_focus_first(v)


# ---- Pause ----

func pause() -> void:
	_from_title = false
	_show("pause", 0.72)
	_shade()
	var v := _column(660, 1.0, -760.0)
	v.add_theme_constant_override("separation", 2)
	v.add_child(_middle(Look.label("Paused", 72, Look.BONE, "caps")))
	var m: int = Game.state.mission
	if m < Saga.MISSIONS.size():
		v.add_child(_middle(Look.label("%s   %s" % [Saga.MISSIONS[m][1], Saga.MISSIONS[m][0]], 28, Look.BRASS, "caps")))
		var now: String = story.hud.objective_text() if story else ""
		if now != "":
			v.add_child(_middle(Look.para(now, 25, Look.DIM, "italic")))
	v.add_child(Look.ornament(420))
	v.add_child(Look.gap(10))
	_word(v, "resume", "Resume", close)
	for i in TABS.size():
		_word(v, TABS[i].to_lower(), TABS[i], func() -> void: journal(i))
	_word(v, "b6", "Fighting", fighting)
	if story and story.main.wilds and story.main.wilds.may_wait():
		_word(v, "glass", "Pass the time", pass_time)
	_word(v, "photo", "Photo mode", photo)
	_word(v, "settings", "Settings", func() -> void: settings())
	_word(v, "reload", "Reload checkpoint", func() -> void: retry.emit())
	_word(v, "quit", "Quit to title", func() -> void: to_title.emit())
	_focus_first(v)
	var c := _column(640, 0.0, 110.0)
	var p := Look.panel(30)
	c.add_child(p)
	var in_ := VBoxContainer.new()
	in_.add_theme_constant_override("separation", 10)
	p.add_child(in_)
	in_.add_child(Look.label("Controls", 34, Look.BRASS, "caps"))
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 20)
	g.add_theme_constant_override("v_separation", 7)
	in_.add_child(g)
	var books := [["map", "Map, skills, quests, inventory"]] if Game.gamepad else [["map", "Map"], ["skills", "Skills"], ["quests", "Quests"], ["inventory", "Inventory"]]
	for k: Array in [["move", "Walk"], ["sprint", "Run: hold, or tap once"], ["light", "Light attack, finish a broken enemy"], ["heavy", "Heavy attack, hold to charge"], ["dodge", "Dodge, then strike back"], ["parry", "Parry, or hold to guard"], ["lock", "Lock on, or look toward the goal"], ["heal", "Drink a flask"], ["aim", "Raise the crossbow"], ["stow", "Stow or draw the axe"], ["interact", "Use, talk, rest"]] + books:
		var cap := Look.cap(Look.key(k[0]))
		cap.size_flags_horizontal = Control.SIZE_SHRINK_END
		g.add_child(cap)
		g.add_child(Look.label(k[1], 23))


# ---- Pictures ----

var _camera: Photo


## Everything stands still, the words are gone, and the camera goes where he likes.
func photo() -> void:
	_show("photo", 0.0)
	_camera = Photo.new()
	_camera.menu = self
	_camera.hud = story.hud
	_camera.player = player
	story.main.add_child(_camera)
	var c := _camera.words()
	c.anchor_top = 1.0
	c.anchor_bottom = 1.0
	c.anchor_right = 1.0
	c.offset_top = -92
	c.offset_bottom = -26
	_root.add_child(c)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _put_away() -> void:
	if is_instance_valid(_camera):
		_camera.queue_free()
	_camera = null


# ---- Fighting ----

## Every technique with its keys. What no fight has taught yet is there to be found out all the same.
func fighting() -> void:
	_show("fighting", 0.9)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 10)
	_root.add_child(Look.fill(v))
	var middle := func(c: Control, wide := 1500.0) -> void:
		c.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		c.custom_minimum_size.x = wide
		v.add_child(c)
	middle.call(Look.label("Fighting", 64, Look.BONE, "caps"))
	middle.call(Look.rule())
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 60)
	g.add_theme_constant_override("v_separation", 26)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.follow_focus = true
	sc.add_child(g)
	middle.call(sc, 1520.0)
	# What the tree has unlocked stands with the rest
	var own := Rules.SKILLS.keys().filter(func(id: String) -> bool: return Rules.SKILLS[id].size() > 4 and Game.has(id)).map(func(id: String) -> Array: return [id, Rules.SKILLS[id][1], Rules.SKILLS[id][4], Rules.SKILLS[id][2]])
	var taught := Rules.TECHNIQUES.filter(func(q: Array) -> bool: return Game.flag(q[0]))
	sc.custom_minimum_size.y = minf(122.0 * ceilf((2 + taught.size() + own.size()) / 2.0), 740.0)
	for q: Array in [["b1", "The Chain", ["light", "light", "light", "light"], "Four quick blows. The last is the hardest."], ["b3", "Parry and Strike Back", ["parry", "light"], "Parry just as the blow lands, then answer at once."]] + taught + own:
		var row := HBoxContainer.new()
		row.custom_minimum_size = Vector2(720, 96)
		row.add_theme_constant_override("separation", 22)
		row.add_child(Look.pic(q[0], 78, Look.BRASS))
		var words := VBoxContainer.new()
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.add_theme_constant_override("separation", 2)
		var top := HBoxContainer.new()
		var name_ := Look.label(q[1], 29, Look.BONE, "caps")
		name_.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(name_)
		top.add_child(Look.keys_of(q[2], 19, not q[0] in ["b3", "b8"]))
		words.add_child(top)
		words.add_child(Look.para(q[3], 22, Look.DIM))
		row.add_child(words)
		g.add_child(row)
	middle.call(Look.gap(10))
	var foot := VBoxContainer.new()
	middle.call(foot, 420.0)
	_add(foot, "back", "Back", pause)
	_focus_first(foot)


# ---- Settings ----

## [heading], or [kind, words, key, choices or range, what it does]
const SETTINGS := [
	["Game"],
	["words", "Difficulty", "difficulty", ["Story", "Adventure", "Hard"], ["For the story. Enemies hit softly, wait longer and leave wide openings to parry.", "The way the game is meant to be played. Fights ask for attention, not for perfection.", "Enemies hit harder and press you in pairs. Parries and dodges must be exact."]],
	["words", "Subtitles", "subtitles", ["Off", "On"], "Shows what people say."],
	["words", "Subtitle size", "subtitle_size", ["Small", "Normal", "Large"], "How large the words of the people are written."],
	["words", "Small map", "small_map", ["Off", "On"], "A round piece of your map in the corner of the screen. It turns with you: what lies ahead is up. Without it, the compass shows the way."],
	["words", "Camera shake", "shake", ["Off", "On"], "The picture trembles under heavy blows, and a gamepad with it. Turn it off if it bothers you."],
	["share", "Camera speed", "sensitivity", [0.2, 3.0], "How fast the view follows the mouse or the right stick."],
	["words", "Invert camera height", "invert_y", ["Off", "On"], "Pushing up looks down, as in a cockpit."],
	["Picture"],
	["words", "Graphics", "quality", ["Low", "Medium", "High", "Ultra"], ["For older graphics cards. Short sight for trees and shadows.", "Fewer trees close by and simpler shadows.", "The best picture for its price. Start here.", "Everything at once, with the softest shadows and the smoothest edges. It asks much more of the graphics card."]],
	["words", "Frame limit", "fps", ["30", "60", "120", "Screen"], "The most pictures the game draws in a second, and never more than the screen can show. A lower limit keeps the graphics card cooler and quieter."],
	["words", "Full screen", "fullscreen", ["Off", "On"], "Off puts the game in a window."],
	["words", "Vertical sync", "vsync", ["Off", "On"], "Stops the picture from tearing and keeps every movement even. Best left on."],
	["Sound"],
	["share", "Master volume", "master", [0.0, 1.0], "Everything you hear."],
	["share", "Music", "music", [0.0, 1.0], "Strings, bells and drums."],
	["share", "Effects", "sfx", [0.0, 1.0], "Steps, steel and fire, and everything else that is not music or speech."],
	["share", "Wind", "wind", [0.0, 1.0], "How loud the weather is: wind, storms, and the air in caves."],
	["share", "Voices", "voice", [0.0, 1.0], "What people say."],
]


func settings() -> void:
	_show("settings", 0.9 if not _from_title else 0.84)
	var h := HBoxContainer.new()
	h.anchor_left = 0.5
	h.anchor_right = 0.5
	h.anchor_bottom = 1.0
	h.offset_left = -720
	h.offset_right = 720
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 56)
	_root.add_child(h)
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = 900
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 0)
	h.add_child(v)
	v.add_child(Look.label("Settings", 50, Look.BONE, "caps"))
	var about := Look.panel(30)
	about.custom_minimum_size = Vector2(440, 420)
	about.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(about)
	var side := VBoxContainer.new()
	side.add_theme_constant_override("separation", 10)
	about.add_child(side)
	var sign := Look.pic("settings", 92, Look.BRASS)
	side.add_child(sign)
	var name_ := Look.para("", 36, Look.BONE, "caps")
	name_.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var words := Look.para("", 26, Look.DIM)
	side.add_child(name_)
	side.add_child(Look.rule())
	side.add_child(words)
	for q: Array in SETTINGS:
		if q.size() == 1:
			v.add_child(Look.gap(8))
			v.add_child(Look.label(q[0], 25, Look.BRASS, "caps"))
			v.add_child(Look.rule())
			continue
		var k: String = q[2]
		var on_off: bool = Game.settings[k] is bool
		var pic: String = {"subtitle_size": "subtitles", "wind": "winter", "small_map": "map"}.get(k, k)
		var d := Dial.words(pic, q[1], q[3], int(Game.settings[k])) if q[0] == "words" else Dial.share(pic, q[1], q[3][0], q[3][1], Game.settings[k])
		var tell := func() -> void:
			sign.texture = Look.icon(pic)
			name_.text = q[1]
			words.text = q[4][d.value] if q[4] is Array else q[4]
		d.focus_entered.connect(tell)
		d.changed.connect(func(to: Variant) -> void:
			Game.set_setting(k, bool(to) if on_off else to)
			tell.call())
		v.add_child(d)
	v.add_child(Look.gap(16))
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 40)
	v.add_child(foot)
	for q: Array in [["back", "Back", func() -> void: title() if _from_title else pause(), "Everything you change here is kept at once."], ["keys", "Change the keys", func() -> void: keys(), "Every key and mouse button of the game, to lay out as you like."]]:
		_add(foot, q[0], q[1], q[2]).focus_entered.connect(func() -> void:
			sign.texture = Look.icon(q[0])
			name_.text = q[1]
			words.text = q[3])
	_focus_first(v)


# ---- Keys ----

const HANDS := [
	[["Walking"], ["forward", "Forward", "go_up"], ["back", "Back", "go_down"], ["left", "Left", "go_left"], ["right", "Right", "go_right"], ["sprint", "Sprint", "r4"], ["sneak", "Walk softly", "sneak"], ["interact", "Use, talk, rest", "use"],
		["Books"], ["map", "Map", "map"], ["skills", "Skills", "skills"], ["quests", "Quests", "quests"], ["inventory", "Inventory", "inventory"], ["wait", "Pass the time", "hour"], ["photo", "Photo mode", "photo"]],
	[["Fighting"], ["light", "Light attack", "axe_1"], ["heavy", "Heavy attack", "b6"], ["dodge", "Dodge", "dodge"], ["parry", "Parry", "b2"], ["lock", "Lock on", "target"], ["heal", "Drink a flask", "flask"], ["aim", "Raise the crossbow", "crossbow"], ["stow", "Stow or draw the axe", "blade"],
		["Powers"], ["ability_1", "chain"], ["ability_2", "ember"], ["ability_3", "frost"], ["ability_4", "hour"]]]

## The action whose new key is awaited, or ""
var _asked := ""
var _told: Label


func keys() -> void:
	_show("keys", 0.9 if not _from_title else 0.84)
	_asked = ""
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 0)
	_root.add_child(Look.fill(v))
	var middle := func(c: Control) -> void:
		c.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		c.custom_minimum_size.x = 1440
		v.add_child(c)
	middle.call(Look.label("Keys", 64, Look.BONE, "caps"))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 80)
	middle.call(h)
	for side: Array in HANDS:
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 0)
		h.add_child(col)
		for q: Array in side:
			if q.size() == 1:
				col.add_child(Look.gap(16))
				col.add_child(Look.label(q[0], 25, Look.BRASS, "caps"))
				col.add_child(Look.rule())
			elif q.size() == 2:
				var has: bool = q[1] in Game.state.abilities
				col.add_child(_key_row(q[0], Rules.ABILITIES[q[1]].name if has else "A power still to come", q[1] if has else "lock"))
			else:
				col.add_child(_key_row(q[0], q[1], q[2]))
	middle.call(Look.gap(18))
	_told = Look.label("Choose a line, then press its new key or mouse button. A gamepad keeps its own buttons.", 25, Look.DIM, "italic")
	middle.call(_told)
	middle.call(Look.gap(8))
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 40)
	middle.call(foot)
	_add(foot, "back", "Back", func() -> void: settings())
	_add(foot, "reload", "Restore the first keys", func() -> void:
		Game.reset_keys()
		_tell_key("Every key is back where it was in the beginning."))
	_focus_first(h)


func _key_row(action: String, words: String, id: String) -> Button:
	var b := Look.mark(Look.dress(Button.new(), 27, false, "text"), id, 30)
	b.text = words
	b.name = action
	b.custom_minimum_size.y = 46
	b.add_to_group("key_rows")
	b.pressed.connect(func() -> void:
		_asked = action
		_tell_key("Press the new key for: %s. Escape leaves it as it is." % words))
	b.draw.connect(func() -> void:
		if _asked == action:
			b.draw_string(Look.font("italic"), Vector2(b.size.x - 320, b.size.y / 2 + 9), "Press a key", HORIZONTAL_ALIGNMENT_RIGHT, 300, 27, Look.INKED if b.has_focus() else Look.BRASS)
		else:
			var k := Look.key_name(Game.keys[action])
			var tall := 33.0
			Look.draw_key(b, k, Vector2(b.size.x - 20 - Look.key_width(k, tall, false) / 2, b.size.y / 2), tall, 1.0, false))
	return b


func _tell_key(words: String) -> void:
	_told.text = words
	get_tree().call_group("key_rows", "queue_redraw")


## While a key is awaited, nothing else hears what is pressed.
func _input(e: InputEvent) -> void:
	if _asked == "" or open != "keys" or e is InputEventMouseMotion:
		return
	get_viewport().set_input_as_handled()
	if not e.is_pressed() or e.is_echo():
		return
	var code := Game.code_of(e)
	var leave: bool = e is InputEventJoypadButton or e is InputEventKey and e.physical_keycode == KEY_ESCAPE
	if code == 0 and not leave:
		return
	var action := _asked
	_asked = ""
	if leave:
		_tell_key("Nothing was changed.")
		return
	var other := Game.rebind(action, code)
	Sound.play("ui_select", -8.0)
	_tell_key("%s now has this key." % _called(action) if other == "" else "%s and %s have changed places." % [_called(action), _called(other)])


## The name of an action on the page of keys.
func _called(action: String) -> String:
	return (_root.find_child(action, true, false) as Button).text


# ---- Journal ----

## Heights of the wall that all books are part of: the black strip with the names, the cornice, the strip with the keys.
const STRIP := 58.0
const CORNICE := 84.0
const FOOT := 46.0
## The strip with the keys, for whoever has more to say there.
var _foot: HBoxContainer


## A long wall of carved oak that fills the screen: names on top, keys at the bottom, and room for panels between them.
## names: [icon, words, key or ""], pick(i) opens one of them.
func _wall(names: Array, on: int, pick: Callable) -> HBoxContainer:
	var wall := Control.new()
	wall.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(Look.fill(wall))
	wall.draw.connect(func() -> void:
		var w := wall.size.x
		var h := wall.size.y
		wall.draw_rect(Rect2(0, 0, w, h), Color("060505"))
		wall.draw_texture_rect(Look.piece("oak"), Rect2(0, STRIP + CORNICE, w, h - STRIP - CORNICE - FOOT), true)
		wall.draw_texture_rect(Look.piece("cornice"), Rect2(0, STRIP, w, CORNICE), true)
		wall.draw_texture_rect(Look.brow(), Rect2(0, STRIP + CORNICE, w, 34), false))
	var top := HBoxContainer.new()
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_theme_constant_override("separation", 34)
	_root.add_child(Look.fill(top))
	top.anchor_bottom = 0.0
	top.offset_bottom = STRIP
	if Game.gamepad and names.size() > 1:
		top.add_child(Look.cap("LB", 17))
	for i in names.size():
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		if names[i][2] != "" and not Game.gamepad:
			h.add_child(Look.cap(names[i][2], 17))
		var b := Look.dress(Button.new(), 31, true)
		b.text = names[i][1]
		var bright := Color("f4d79a")
		for st: String in ["normal", "hover", "focus", "pressed", "hover_pressed"]:
			b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		b.add_theme_color_override("font_color", bright if i == on else Look.BRASS.darkened(0.25))
		for st: String in ["font_focus_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
			b.add_theme_color_override(st, bright)
		b.set_meta("stays", true)
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if i == on:
			b.draw.connect(func() -> void:
				for q: float in [0.0, 1.0]:
					Look.diamond(b, Vector2(-5.0 + q * (b.size.x + 10.0), b.size.y / 2.0 + 2.0), 5.0, bright))
		b.pressed.connect(pick.bind(i))
		h.add_child(b)
		top.add_child(h)
	if Game.gamepad and names.size() > 1:
		top.add_child(Look.cap("RB", 17))
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 0)
	_root.add_child(Look.fill(body))
	body.offset_left = 24
	body.offset_right = -24
	body.offset_top = STRIP + CORNICE
	body.offset_bottom = -FOOT
	_foot = HBoxContainer.new()
	_foot.add_theme_constant_override("separation", 34)
	_root.add_child(Look.fill(_foot))
	_foot.anchor_top = 1.0
	_foot.offset_top = -FOOT
	_foot.offset_left = 40
	_foot.offset_right = -40
	return body


## The keys: what can be done here on the left, how to leave on the right.
func _keys_below(left: Array, leave := "Back to the game") -> void:
	for q: Array in left:
		_foot.add_child(Look.hint_key(q[0], q[1], 21))
	var push := Control.new()
	push.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	push.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_foot.add_child(push)
	var b := Look.dress(Button.new(), 21, true, "text")
	b.text = leave
	b.focus_mode = Control.FOCUS_NONE
	b.set_meta("careful", true)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(close)
	_foot.add_child(b)
	_foot.add_child(Look.cap("B" if Game.gamepad else "ESC", 17))


## A twisted post between two panels.
func _post(body: HBoxContainer) -> void:
	var c := Control.new()
	c.custom_minimum_size.x = 20
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void: c.draw_texture_rect(Look.piece("post"), Rect2(Vector2.ZERO, c.size), true))
	body.add_child(c)


## Shields that hang in a row of tracery, one for each part of a book. tabs: [name, arms, icon]
func _shields(tabs: Array, on: int, pick: Callable) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	row.draw.connect(func() -> void:
		var x := 0.0
		while x < row.size.x:
			row.draw_texture_rect(Look.piece("niche"), Rect2(x, 0, 104, 84), false, Color(0.55, 0.55, 0.55))
			x += 104.0
		row.draw_rect(Rect2(0, 84, row.size.x, 28), Color("0b0705")))
	for i in tabs.size():
		var t: Array = tabs[i]
		var b := Button.new()
		b.name = "Shield%d" % i
		b.custom_minimum_size = Vector2(104, 112)
		b.set_meta("shield", true)
		b.set_meta("careful", true)
		for st: String in ["normal", "hover", "focus", "pressed", "hover_pressed"]:
			b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		b.draw.connect(func() -> void:
			var warm := b.has_focus() or b.is_hovered()
			b.draw_texture_rect(Look.piece("niche_on" if i == on or warm else "niche"), Rect2(0, 0, 104, 84), false, Color.WHITE if i == on or not warm else Color(0.72, 0.72, 0.72))
			b.draw_texture_rect(Look.piece("arms_" + t[1]), Rect2(24, 13, 56, 65), false, Color.WHITE if i == on or warm else Color(0.72, 0.70, 0.68))
			Look.sign(b, t[2], Vector2(52, 41), 17.0, Look.BONE)
			b.draw_string(Look.font("text", 550), Vector2(0, 105), t[0], HORIZONTAL_ALIGNMENT_CENTER, 104, 20, Color("f4d79a") if i == on else (Look.BONE if warm else Look.DIM)))
		b.focus_entered.connect(func() -> void: Sound.play("ui_move", -14.0))
		b.pressed.connect(func() -> void:
			Sound.play("ui_select", -8.0)
			pick.call(i))
		row.add_child(b)
	return row


## Sums on a red strip between two carved ends. sums: [icon, words, number, colour]
func _sill(sums: Array) -> Control:
	var c := PanelContainer.new()
	c.custom_minimum_size.y = 40
	c.add_theme_stylebox_override("panel", Look.slab("sill", Vector2(40, 12), 0.0))
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 9)
	c.add_child(h)
	for i in sums.size():
		if i > 0:
			h.add_child(Look.label("◆", 13, Look.BRASS.darkened(0.2)))
		h.add_child(Look.pic(sums[i][0], 24, sums[i][3]))
		h.add_child(Look.label(sums[i][1], 20, Color("cbb48a")))
		h.add_child(Look.label(str(sums[i][2]), 24, sums[i][3], "text", 600))
		h.add_child(Look.wide(4))
	return c


func _purse(all := true) -> Array:
	var out := [["coins", "Coins", Game.state.coins, Color("f0c860")], ["ore", "Silver ore", Game.state.ore, Look.FROST]]
	return out + [["level", "Level", Game.state.level, Look.BONE], ["points", "Skill points", Game.state.points, Color("f0c860") if Game.state.points > 0 else Look.BONE]] if all else out


func journal(tab := 0) -> void:
	_from_title = false
	_tab = tab
	_show("journal", 0.93)
	var body := _wall(TABS.map(func(t: String) -> Array: return [t.to_lower(), t, Look.key(t.to_lower())]), tab, func(i: int) -> void: journal(i))
	match tab:
		0: _map(body)
		1: _skills(body)
		2: _quests(body)
		3: _inventory(body)
	_keys_below(([["RS", "Move the map"], ["LT", ""], ["RT", "Farther, nearer"], ["Y", "Mark"]] if Game.gamepad else [["LMB", "Drag the map"], ["MMB", "Turn the wheel to come nearer"], ["RMB", "Mark"]]) if tab == 0 else [])


## A panel of dark cloth at the side.
func _side(body: HBoxContainer, scrolls := false, wide := 460.0) -> VBoxContainer:
	var p := Look.panel(28)
	p.custom_minimum_size.x = wide
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	if scrolls:
		var sc := ScrollContainer.new()
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		sc.follow_focus = true
		Look.scroll(sc)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sc.add_child(v)
		p.add_child(sc)
	else:
		p.add_child(v)
	body.add_child(p)
	return v


## Where the six skills of each branch sit on the tree, from its foot upwards. Each tree has a left, a middle and a right limb.
const LEFT := [Vector2(328, 634), Vector2(268, 526), Vector2(222, 414), Vector2(192, 300), Vector2(150, 188), Vector2(176, 68)]
const MIDDLE := [Vector2(580, 640), Vector2(566, 528), Vector2(592, 416), Vector2(568, 304), Vector2(590, 190), Vector2(580, 68)]
const RIGHT := [Vector2(832, 634), Vector2(892, 526), Vector2(938, 414), Vector2(968, 300), Vector2(1010, 188), Vector2(984, 68)]
const TREES := [["Fighter", "blade", {"b": LEFT, "w": MIDDLE, "r": RIGHT}, "blade"], ["Wanderer", "road", {"s": LEFT, "m": MIDDLE, "y": RIGHT}, "road"], ["Idler", "dice", {"f": LEFT, "g": MIDDLE, "h": RIGHT}, "idle"]]
## The skills that grow beside a limb, and how far from the one they grow from.
const TWIGS := {"b8": Vector2(122, -34), "b9": Vector2(124, -32), "b7": Vector2(124, -30), "w7": Vector2(-116, -32), "w8": Vector2(112, -32), "w9": Vector2(-114, -32), "r7": Vector2(-122, -34), "r8": Vector2(-122, -32), "r9": Vector2(-124, -30)}
const BRANCHES := {"b": ["Blade", "blade"], "w": ["Winter", "winter"], "r": ["Blood", "blood"], "s": ["Scavenger", "scavenger"], "y": ["Wayfarer", "road"], "m": ["Merchant", "trade"], "g": ["Gambler", "dice"], "f": ["Fisher", "fisher"], "h": ["Hunter", "hunter"]}
const ROOT := Vector2(580, 806)
var _tree := 0


## Where a skill sits on the tree it belongs to.
static func _seat(limbs: Dictionary, id: String) -> Vector2:
	if TWIGS.has(id):
		return _seat(limbs, Rules.needs(id)) + TWIGS[id]
	return limbs[id[0]][int(id[1]) - 1]


func _skills(body: HBoxContainer) -> void:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 0)
	body.add_child(col)
	var shields := _shields(TREES.map(func(t: Array) -> Array: return [t[0], t[3], t[1]]), _tree, func(i: int) -> void:
		_tree = i
		_entry.erase("skills")
		journal(1))
	col.add_child(shields)
	var cloth := Look.panel(0)
	cloth.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(cloth)
	# The tree was laid out larger than the room that is left for it
	var room := Control.new()
	room.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cloth.add_child(room)
	var limbs: Dictionary = TREES[_tree][2]
	var tree := Control.new()
	tree.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tree.size = Vector2(1160, 830)
	room.resized.connect(func() -> void:
		var k := minf(room.size.y / 830.0, 1.0)
		tree.scale = Vector2(k, k)
		tree.position = (room.size - tree.size * k) / 2.0)
	tree.draw.connect(_draw_tree.bind(tree, limbs))
	room.add_child(tree)
	_post(body)
	var side := _side(body, false, 520.0)
	var nodes := {}
	var first: Button = null
	for br: String in limbs:
		var head := HBoxContainer.new()
		head.alignment = BoxContainer.ALIGNMENT_END if limbs[br] == LEFT else BoxContainer.ALIGNMENT_BEGIN
		head.add_theme_constant_override("separation", 10)
		head.add_child(Look.pic(BRANCHES[br][1], 34, Look.BRASS))
		head.add_child(Look.label(BRANCHES[br][0], 30, Look.BRASS, "caps"))
		tree.add_child(head)
		head.size = Vector2(190, 40)
		head.position = limbs[br][0] + (Vector2(50, -76) if limbs[br] == MIDDLE else Vector2(-248 if limbs[br] == LEFT else 54, -20))
	for id: String in Rules.SKILLS:
		if not limbs.has(id[0]):
			continue
		var own := Game.has(id)
		var can := Rules.can_learn(id)
		var b := _skill_node(id, own, can, 35.0 if TWIGS.has(id) else (52.0 if id[1] == "6" else 43.0))
		b.position = _seat(limbs, id) - b.size / 2.0
		tree.add_child(b)
		nodes[id] = b
		b.focus_entered.connect(func() -> void:
			_entry["skills"] = id
			_skill_side(side, id, own, can))
		b.pressed.connect(func() -> void: _learn(id, can))
		if first == null or can and not first.has_meta("can"):
			first = b
			if can:
				b.set_meta("can", true)
	# The shields of the other trees hang above
	var doors := shields.get_children()
	# Up and down along a limb; left and right through everything at one height, twigs too
	for i in range(1, 7):
		var row := []
		for br: String in limbs:
			row.append(br + str(i))
		for id: String in TWIGS:
			if nodes.has(id) and Rules.needs(id)[1] == str(i):
				row.append(id)
		row.sort_custom(func(x: String, y: String) -> bool: return _seat(limbs, x).x < _seat(limbs, y).x)
		for k in row.size():
			var b: Button = nodes[row[k]]
			var from: String = Rules.needs(row[k]) if TWIGS.has(row[k]) else row[k]
			b.focus_neighbor_top = b.get_path_to(nodes[from[0] + str(i + 1)] if i < 6 else doors[_tree])
			b.focus_neighbor_bottom = b.get_path_to(nodes[from[0] + str(maxi(i - 1, 1))])
			b.focus_neighbor_left = b.get_path_to(nodes[row[maxi(k - 1, 0)]])
			b.focus_neighbor_right = b.get_path_to(nodes[row[mini(k + 1, row.size() - 1)]])
	for d: Button in doors:
		d.focus_neighbor_bottom = d.get_path_to(nodes[limbs.keys()[1] + "6"])
	first = nodes.get(_entry.get("skills", ""), first)
	first.grab_focus.call_deferred()


## The tree itself: brass as far as it has been climbed, bare wood above.
func _draw_tree(c: Control, limbs: Dictionary) -> void:
	var bare := Color("3a342d")
	for q: float in [-1.0, -0.45, 0.4, 1.0]:
		_limb(c, [ROOT + Vector2(0, -14), ROOT + Vector2(q * 60, -4), ROOT + Vector2(q * 130, 8)], 9.0, 1.5, bare)
	for br: String in limbs:
		var pts: Array = [ROOT, ROOT + Vector2(0, -52)] + limbs[br]
		_limb(c, pts, 17.0, 5.0, bare)
		for i in 5:
			var a: Vector2 = limbs[br][i].lerp(limbs[br][i + 1], 0.5)
			for out: float in [-1.0, 1.0]:
				var d := Vector2(out, -0.75 - 0.2 * (i % 2))
				_limb(c, [a, a + d * 26, a + Vector2(out * 62, -30 - 8 * (i % 3))], 5.0 - i * 0.5, 1.0, bare)
				_limb(c, [a + d * 24, a + Vector2(out * 34, -46)], 2.6, 1.0, bare)
		var climbed := 0
		while climbed < 6 and Game.has(br + str(climbed + 1)):
			climbed += 1
		if climbed > 0:
			_limb(c, pts.slice(0, 2 + climbed), 7.0, 4.0, Look.BRASS)
	for id: String in TWIGS:
		if limbs.has(id[0]):
			var from := _seat(limbs, Rules.needs(id))
			var to := _seat(limbs, id)
			var way := [from, from.lerp(to, 0.5) + Vector2(0, 9), to]
			_limb(c, way, 7.0, 4.0, bare)
			if Game.has(id):
				_limb(c, way, 4.0, 3.0, Look.BRASS)


func _limb(c: Control, pts: Array, from: float, to: float, color: Color) -> void:
	var k := Curve2D.new()
	for i in pts.size():
		var t: Vector2 = (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]) / 6.0
		k.add_point(pts[i], -t, t)
	var p := k.get_baked_points()
	for i in p.size() - 1:
		var w := lerpf(from, to, i / float(p.size()))
		c.draw_line(p[i], p[i + 1], color, w, true)
		c.draw_circle(p[i], w / 2.0, color, true, -1, true)


func _skill_node(id: String, own: bool, can: bool, r: float) -> Button:
	var b := Button.new()
	for st: String in ["normal", "hover", "focus", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	b.size = Vector2(r, r) * 2.0
	b.tooltip_text = ""
	b.focus_entered.connect(func() -> void: Sound.play("ui_move", -14.0))
	b.mouse_entered.connect(b.grab_focus)
	var ready_: bool = can and Game.state.points > 0
	b.draw.connect(func() -> void:
		var m := b.size / 2.0
		if b.has_focus():
			b.draw_circle(m, r + 11, Color(Look.GOLD, 0.28), true, -1, true)
			b.draw_arc(m, r + 9, 0, TAU, 64, Look.GOLD, 3.0, true)
		b.draw_texture_rect(Look.piece("medal_blue" if own else "medal_grey"), Rect2(m - Vector2(r, r), Vector2(r, r) * 2.0), false, Color.WHITE if own or can else Color(0.6, 0.6, 0.6))
		b.draw_arc(m, r - 1.5, 0, TAU, 64, Look.BRASS if own or ready_ else (Color("8d8678") if can else Color("4a453d")), 4.0 if own else 2.5, true)
		if own:
			b.draw_arc(m, r - 7, 0, TAU, 64, Color(Look.BRASS, 0.45), 1.0, true)
		if own or can:
			Look.sign(b, id, m, r * 0.68, Color("f3dfb4") if own else Look.BONE)
		else:
			Look.sign(b, "lock", m, r * 0.42, Color("6f685c")))
	# One that can be learned now breathes; one just learned rings
	if ready_ or id == _fresh:
		var ring := Control.new()
		ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(Look.fill(ring))
		ring.pivot_offset = b.size / 2.0
		ring.draw.connect(func() -> void: ring.draw_arc(ring.size / 2.0, r + 4, 0, TAU, 64, Look.BRASS, 3.0, true))
		var t := ring.create_tween()
		if ready_:
			t.set_loops()
			t.tween_property(ring, "modulate:a", 0.15, 0.9).set_trans(Tween.TRANS_SINE)
			t.tween_property(ring, "modulate:a", 1.0, 0.9).set_trans(Tween.TRANS_SINE)
		else:
			_fresh = ""
			t.tween_property(ring, "scale", Vector2(2.2, 2.2), 0.7).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
			t.parallel().tween_property(ring, "modulate:a", 0.0, 0.7)
	return b


func _skill_side(side: VBoxContainer, id: String, own: bool, can: bool) -> void:
	for c in side.get_children():
		side.remove_child(c)
		c.queue_free()
	var s: Array = Rules.SKILLS[id]
	if not own and not can:
		# What grows further up stays a surprise until the one before it is learned
		_portrait(side, "lock", s[0], "Not yet known", Look.DIM)
		side.add_child(Look.para("It shows itself when you have learned %s." % (Rules.SKILLS[Rules.needs(id)][1] if Game.has(Rules.needs(id)) or Rules.can_learn(Rules.needs(id)) else "what grows below it"), 28))
		_experience(side)
		return
	_portrait(side, id, s[0], s[1], Color("f3dfb4") if own else (Look.BONE if can else Look.DIM))
	side.add_child(Look.para(s[2], 28))
	if s.size() > 4:
		var keys := HBoxContainer.new()
		keys.add_theme_constant_override("separation", 14)
		keys.add_child(Look.label("Technique", 23, Look.BRASS, "caps"))
		keys.add_child(Look.keys_of(s[4], 21, id != "b8"))
		side.add_child(keys)
	side.add_child(Look.gap(8))
	if own:
		side.add_child(_noted("done", "Learned", Look.BRASS))
	elif Game.state.points < 1:
		side.add_child(_noted("points", "You need a skill point. Fight, find and finish things to earn experience.", Look.DIM))
	else:
		side.add_child(Look.hint("interact" if Game.gamepad else "light", "Learn for one skill point", 23))
	_experience(side)


func _experience(side: VBoxContainer) -> void:
	var push := Control.new()
	push.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_child(push)
	side.add_child(_noted("points", "Level %d. %s" % [Game.state.level, {0: "No skill point to spend", 1: "One skill point to spend"}.get(int(Game.state.points), "%d skill points to spend" % Game.state.points)], Color("f0c860") if Game.state.points > 0 else Look.DIM))
	side.add_child(_noted("xp", "%d of %d experience" % [Game.state.xp, Game.xp_needed()], Look.DIM))
	side.add_child(_measure(Game.state.xp / float(Game.xp_needed())))


## The head of a page that is about one thing: its icon, large, and its name.
func _portrait(side: Control, id: String, kind: String, title_: String, color: Color) -> void:
	var m: Control = Look.pic(id, 200, color) if Look.painted(id) else Look.medal(id, 168, color)
	m.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	side.add_child(m)
	side.add_child(Look.gap(4))
	for l: Label in [Look.para(title_, 40, Look.GOLD, "caps"), Look.label(kind, 24, Look.DIM, "italic")]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		side.add_child(l)
	side.add_child(Look.rule())


func _noted(id: String, words: String, color: Color) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	h.add_child(Look.pic(id, 26, color))
	var l := Look.para(words, 24, color)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	return h


func _measure(k: float) -> Control:
	var bar := Control.new()
	bar.custom_minimum_size.y = 8
	bar.draw.connect(func() -> void:
		bar.draw_rect(Rect2(Vector2.ZERO, bar.size), Color(Look.BONE, 0.14))
		bar.draw_rect(Rect2(0, 0, bar.size.x * clampf(k, 0, 1), bar.size.y), Look.BRASS))
	return bar


func _learn(id: String, can: bool) -> void:
	if can and Game.state.points > 0:
		Game.state.points -= 1
		Game.state.skills.append(id)
		_fresh = id
		Sound.play("level", -4.0)
		if player:
			player.refresh()
		journal(1)
	else:
		Sound.play("deny", -8.0)


## The axe itself, in its own small studio.
func _axe_view(mesh: String, known: bool) -> Control:
	var w := Fighter.blade(mesh)
	w.basis = Basis(Vector3.RIGHT, PI / 2) * Basis(Vector3.BACK, -PI / 2)
	var long: float = w.get_meta("top", 0.55) + 0.36
	w.position = Vector3(-(w.get_meta("top", 0.0) - 0.36) / 2.0 if w.has_meta("top") else -0.02, 0, 0)
	return _studio(w, known, Vector2(440, 190), maxf(0.62, long * 0.40), Vector3(0.0 if w.has_meta("top") else 0.06, 0, 2))


## Matthias, wearing something.
func _worn_view(id: String) -> Control:
	var p := Person.create("matthias")
	var on: Array = [Game.state.body, Game.state.arms].filter(func(q: String) -> bool: return q != "" and Rules.GOODS[q].kind != Rules.GOODS[id].kind)
	p.armor(on + [id])
	p.settled = 0.0
	p.indoors = true
	p.loop("idle", 0.0)
	p.rotation.y = 0.35
	return _studio(p, true, Vector2(440, 420), 0.98, Vector3(0, 1.26, 2.4))


func _studio(what: Node3D, known: bool, size: Vector2, wide: float, from: Vector3) -> Control:
	var c := SubViewportContainer.new()
	c.custom_minimum_size = size
	c.stretch = true
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	c.add_child(vp)
	var e := WorldEnvironment.new()
	e.environment = Environment.new()
	# Steel shows only what it reflects, so the studio has a sky
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color("b9c8e6")
	sky.sky_horizon_color = Color("ffe2bd")
	sky.ground_horizon_color = Color("6a5a48")
	sky.ground_bottom_color = Color("1c1a18")
	e.environment.sky = Sky.new()
	e.environment.sky.sky_material = sky
	e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.environment.ambient_light_energy = 1.1
	e.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	vp.add_child(e)
	vp.add_child(what)
	if known:
		for l: Array in [[Vector3(-0.6, -0.7, -1), Color("ffd9b0"), 2.4], [Vector3(0.8, -0.2, -0.6), Color("9cc4ff"), 1.6]]:
			var d := DirectionalLight3D.new()
			d.light_color = l[1]
			d.light_energy = l[2]
			vp.add_child(d)
			d.basis = Basis.looking_at(l[0])
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = wide
	cam.position = from
	vp.add_child(cam)
	return c


func _map(body: HBoxContainer) -> void:
	var chart := Chart.new()
	chart.valley = valley
	chart.player = player
	chart.goal = get_tree().get_first_node_in_group("director").goal_on_map()
	if story:
		for q: Array in story.main.wilds.folk.seekers():
			chart.seekers.append(q[1])
	chart.tasks = Folk.open().map(func(q: Dictionary) -> Vector3: return story.main.wilds.folk.target(q)) if story else []
	if story and player and player.global_position.y > -50.0:
		chart.aim = Track.aim(story)
		if chart.aim[0] != Vector3.INF and chart.aim[0].y > -50.0:
			chart.way = Track.way(story, player.global_position, chart.aim[0])
	var held := Control.new()
	held.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(held)
	held.add_child(Look.fill(chart))
	for q: Array in [["offset_left", 14.0], ["offset_top", 14.0], ["offset_right", -14.0], ["offset_bottom", -14.0]]:
		chart.set(q[0], q[1])
	var rim := Control.new()
	rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rim.draw.connect(func() -> void: rim.draw_style_box(Look.slab("frame", Vector2(56, 56)), Rect2(Vector2.ZERO, rim.size)))
	held.add_child(Look.fill(rim))
	_post(body)
	var side := _side(body, true)
	side.add_child(Look.label("Kaltental", 42, Look.BONE, "caps"))
	side.add_child(Look.para("You have seen %s of the country. The rest is drawn as you go." % ("%.1f %%" % (Fog.share() * 100.0)), 22, Look.DIM, "italic"))
	side.add_child(Look.hint("stow" if Game.gamepad else "heavy", "Put a mark on the map, or take it away", 22))
	var own := VBoxContainer.new()
	side.add_child(own)
	var fill := func() -> void:
		for c in own.get_children():
			c.queue_free()
		if story:
			_follow(own, "home", 24)
		if not Game.state.marks.is_empty() and story:
			_follow(own, "mark", 24)
			_add(own, "back", "Take away all %d marks" % Game.state.marks.size() if Game.state.marks.size() > 1 else "Take the mark away", func() -> void:
				Game.state.marks.clear()
				chart._after_mark(), 24)
	fill.call()
	chart.marked.connect(fill)
	side.add_child(Look.gap(8))
	side.add_child(Look.rule())
	if story and _may_travel():
		var onward: Dictionary = story.main.wilds.onward
		if not onward.is_empty():
			_add(side, "road", "Go on to %s" % onward.name, func() -> void:
				close()
				story.main.wilds.go_on(), 25)
		if story.main.wilds.may_wait():
			_add(side, "glass", "Pass the time", pass_time, 25)
	side.add_child(Look.label("Travel by bell", 28, Look.BRASS, "caps"))
	if valley.land.shrines.size() > 0 and Game.state.shrines.is_empty() and not Game.has("y6"):
		side.add_child(Look.para("Rest at a bell shrine, and you can come back to it from anywhere.", 24, Look.DIM, "italic"))
	elif not _may_travel():
		side.add_child(Look.para("Not now. Finish what is in front of you.", 24, Look.DIM, "italic"))
	else:
		for i in valley.land.shrines.size():
			if i in Game.state.shrines or Game.has("y6"):
				var b := _add(side, "bell", valley.land.shrines[i][0], func() -> void:
					close()
					travel.emit(i), 25)
				b.focus_entered.connect(chart.choose.bind(i))
				b.focus_exited.connect(chart.choose.bind(-1))
				# A click on the map finds the bell in the list; the list does the travelling
				chart.picked.connect(func(at: int) -> void:
					if at == i:
						b.grab_focus())
	side.add_child(Look.gap(8))
	side.add_child(Look.rule())
	side.add_child(Look.label("Signs on the map", 28, Look.BRASS, "caps"))
	for k: Array in [["", Color.WHITE, "You"], ["house", Chart.HOME, "Your house"], ["story", Look.BLOOD, "Where the story leads"], ["wheel", Chart.PLACE, "A wagon for hire"], ["horseshoe", Chart.PLACE, "Horses for sale"], ["pipe", Chart.PLACE, "The smuggler, after dark"], ["bell", Chart.BELL, "Bell shrine"], ["subtitles", Chart.TASK, "Somebody needs help"], ["quests", Chart.TASK, "A neighbour's task"], ["flag", Chart.MARK, "Your own mark"], ["camp", Chart.CAMP, "Percht camp"], ["camp", Chart.CLEARED, "Where you have been"], ["house", Chart.PLACE, "Farm or cottage"], ["cross", Chart.PLACE, "Chapel"], ["ember", Chart.PLACE, "Travellers' fire"], ["pyre", Chart.CAMP, "Taken by the masked"]]:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		var dot := Control.new()
		dot.draw.connect(func() -> void:
			if k[0] == "":
				dot.draw_colored_polygon(PackedVector2Array([Vector2(15, 4), Vector2(23, 25), Vector2(15, 20), Vector2(7, 25)]), k[1])
			else:
				Chart.seal(dot, dot.size / 2, 14.0, k[0], k[1]))
		dot.custom_minimum_size = Vector2(30, 30)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(dot)
		h.add_child(Look.label(k[2], 22, Look.DIM))
		side.add_child(h)


## The way to another place, walked by a small figure over the map (see Journey). What it was that ended it.
func journey(way: PackedVector2Array, by: String, goal: String, fare := 0) -> Dictionary:
	_show("journey", 1.0)
	_root.modulate.a = 1.0
	var j := Journey.make(story.main.wilds, way, by, goal, fare)
	_root.add_child(Look.fill(j))
	var end: Dictionary = await j.done
	close()
	return end


## A clock that he turns to the hour he wants; then it runs, while he waits.
func pass_time() -> void:
	_show("wait", 0.78)
	var clock := Clock.new()
	_root.add_child(Look.fill(clock))
	clock.chosen.connect(func(hours: float) -> void:
		clock.run(story.hud)
		close()
		story.main.wilds.pass_time(hours, clock))


func _may_travel() -> bool:
	return story and story.inside == "" and not story.busy and not story.chasing and not story.quiet and not Game.flag("no_rest") and player and not player.fighting()


# ---- Quests and inventory: a list on the left, the chosen entry on the right ----

## A list on parchment, and what is chosen on it on dark cloth beside it.
## rows: [heading], or [key, name, note, colour, what fills the page, icon, second note]. The colour says whether it can be had.
## tabs: [name, arms, icon, the headings it shows; none for all]. heads: what stands over the notes.
func _book(body: HBoxContainer, page: String, rows: Array, heads := [], tabs := [], sums := [], wide := 640.0) -> void:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 0)
	body.add_child(col)
	var part: int = _part.get(page, 0)
	if not tabs.is_empty():
		col.add_child(_shields(tabs.map(func(t: Array) -> Array: return t.slice(0, 3)), part, func(i: int) -> void:
			_part[page] = i
			_entry.erase(page)
			_turn(page)))
		var only: Array = tabs[part][3]
		var under := ""
		var shown := []
		for q: Array in rows:
			if q.size() == 1:
				under = q[0]
			if only.is_empty() or under in only:
				shown.append(q)
		rows = shown
	var band := Control.new()
	band.custom_minimum_size.y = 38
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.draw.connect(func() -> void:
		band.draw_texture_rect(Look.piece("band"), Rect2(Vector2.ZERO, band.size), true)
		var f := Look.font("caps", 600)
		band.draw_string(f, Vector2(76, 26), tabs[part][0] if not tabs.is_empty() else "", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color("d9dfee"))
		for i in heads.size():
			band.draw_string(f, Vector2(band.size.x - 56 - NOTE * (heads.size() - i), 26), heads[i], HORIZONTAL_ALIGNMENT_RIGHT, NOTE, 22, Color("d9dfee")))
	col.add_child(band)
	var sheet := Look.panel(18, "paper")
	sheet.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(sheet)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.follow_focus = true
	sheet.add_child(sc)
	Look.scroll(sc)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 0)
	sc.add_child(list)
	col.add_child(_sill(sums if not sums.is_empty() else _purse()))
	_post(body)
	var side := _side(body, false, wide)
	var first: Button = null
	var was: Array[Button] = [null]
	var leaf := Look.glow()
	leaf.modulate_color = Color(1, 1, 1, 0.55)
	leaf.set_content_margin_all(7)
	leaf.content_margin_left = 22
	for q: Array in rows:
		if q.size() == 1:
			var head := PanelContainer.new()
			var strip := Look.slab("strip", Vector2(14, 6))
			strip.content_margin_left = 24
			strip.content_margin_right = 90
			strip.content_margin_top = 3
			strip.content_margin_bottom = 4
			head.add_theme_stylebox_override("panel", strip)
			head.mouse_filter = Control.MOUSE_FILTER_IGNORE
			head.add_child(Look.ink(Look.label(q[0], 23, Look.INKED, "text", 600)))
			var room := MarginContainer.new()
			room.add_theme_constant_override("margin_top", 12)
			room.add_theme_constant_override("margin_bottom", 3)
			room.add_theme_constant_override("margin_right", 120)
			room.add_child(head)
			list.add_child(room)
			continue
		var color: Color = {Look.BONE: Look.INKED, Look.DIM: Color("5e4c35")}.get(q[3], Look.PALE)
		var b := Look.mark(Look.dress(Button.new(), 26, false, "text"), q[5], 42 if Look.painted(q[5]) else 32, Color.WHITE if Look.painted(q[5]) else (Color("a8977c") if Press.made(q[5]) != "" else color))
		b.text = q[1]
		b.add_theme_color_override("font_color", color)
		if color == Look.PALE:
			b.add_theme_color_override("icon_normal_color", Color(b.get_theme_color("icon_normal_color"), 0.6))
		list.add_child(b)
		var notes := [q[2]] + ([q[6]] if q.size() > 6 else [])
		b.draw.connect(func() -> void:
			b.draw_rect(Rect2(8, b.size.y - 1, b.size.x - 16, 1), Color(0.2, 0.12, 0.05, 0.20))
			var f := Look.font("text", 500)
			for i in notes.size():
				var wide_ := f.get_string_size(notes[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x
				b.draw_string(f, Vector2(b.size.x - 30 - NOTE * (notes.size() - 1 - i) - wide_, b.size.y / 2 + 8), notes[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 23, Look.INKED if b.has_focus() else color.lerp(Color("6b563a"), 0.4)))
		b.focus_entered.connect(func() -> void:
			_entry[page] = q[0]
			# The leaf stays, paler, where he has been reading
			if is_instance_valid(was[0]):
				was[0].remove_theme_stylebox_override("normal")
				was[0].add_theme_stylebox_override("normal", was[0].get_theme_stylebox("disabled"))
			was[0] = b
			b.add_theme_stylebox_override("normal", leaf)
			for c in side.get_children():
				side.remove_child(c)
				c.queue_free()
			(q[4] as Callable).call(side)
			_pair(side)
			_lay_out(side))
		# The pointer passes over other rows on its way to the page: only a click or the keys turn it.
		# What is open already is done by a second click: bought, sold, eaten
		b.set_meta("stays", true)
		var since := [0]
		b.focus_entered.connect(func() -> void: since[0] = Time.get_ticks_msec())
		var again := [false]
		b.button_down.connect(func() -> void: again[0] = Time.get_ticks_msec() - since[0] > 60)
		b.pressed.connect(func() -> void:
			if again[0]:
				for c in side.find_children("*", "Button", true, false):
					if not (c as Button).disabled and not c.has_meta("careful"):
						(c as Button).pressed.emit()
						return)
		if first == null or _entry.get(page, "") == q[0]:
			first = b
	if first == null:
		list.add_child(Look.gap(16))
		list.add_child(Look.ink(Look.label("   Nothing yet.", 26, Look.PALE, "italic"), Color("6b563a")))
		_lay_out(side)
		for b: Button in col.find_children("Shield%d" % part, "Button", true, false):
			b.grab_focus.call_deferred()
	else:
		first.grab_focus.call_deferred()
		# The list has no size before the next picture, and cannot be rolled to its place until then
		await get_tree().process_frame
		await get_tree().process_frame
		if is_instance_valid(first) and is_instance_valid(sc):
			sc.ensure_control_visible(first)


## How wide a note at the end of a row is.
const NOTE := 150.0
## Which part of each book is open.
var _part := {}


## Opens the same book again, at another part.
func _turn(page: String) -> void:
	match page:
		"inventory": journal(3)
		"quests": journal(2)
		_:
			_counter = _counters(_keeper)[_part[page]]
			shop(_keeper)


## Where the piece of the map lies, if this book has a place for it.
var _plate: Control


## The piece of the map that belongs to a page goes to its own place on the left.
func _lay_out(side: Control) -> void:
	if not is_instance_valid(_plate) or not _plate.is_inside_tree():
		return
	for c in _plate.get_children():
		c.queue_free()
	for c in side.find_children("*", "TextureRect", true, false):
		if c.has_meta("glimpse") and not c.is_queued_for_deletion():
			c.reparent(_plate)
			Look.fill(c)
			return
	if player and player.global_position.y > -50.0:
		_plate.add_child(Look.fill(_glimpse(player.global_position, "", Color.WHITE)))


func _page(side: Control, id: String, kind: String, title_: String, words: String) -> void:
	if _tab == 3 and not id.begins_with("axe"):
		_portrait(side, id, kind, title_, Look.BONE)
		side.add_child(Look.para(words, 28))
		return
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 22)
	h.add_child(Look.pic(id, 120) if Look.painted(id) else Look.medal(id, 112))
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 0)
	v.add_child(Look.para(title_, 40, Look.GOLD, "caps"))
	v.add_child(Look.label(kind, 24, Look.DIM, "italic"))
	h.add_child(v)
	side.add_child(h)
	side.add_child(Look.rule())
	side.add_child(Look.para(words, 27))


func _quests(body: HBoxContainer) -> void:
	var m: int = Game.state.mission
	var rows := [["Now"]]
	if m < Saga.MISSIONS.size():
		rows.append(["m%d" % m, Saga.MISSIONS[m][0], Saga.MISSIONS[m][1], Look.BONE, func(s: Control) -> void:
			_page(s, "story", "Main story", Saga.MISSIONS[m][0], Lore.QUESTS[m][0])
			var now: String = story.hud.objective_text() if story else ""
			if now != "":
				s.add_child(Look.gap(6))
				s.add_child(Look.label("Next", 22, Look.BRASS, "caps"))
				s.add_child(Look.para(now, 27, Look.BONE))
			if story and story.hud.goal != Vector3.INF and story.hud.goal.y > -50.0:
				s.add_child(_glimpse(story.hud.goal, "story", Look.BLOOD))
			_follow(s, ""), "story"])
	if m >= 1:
		var given := Folk.open()
		if not given.is_empty():
			rows.append(["For the neighbours"])
		for q: Dictionary in given:
			var s_: Dictionary = Folk.steps(q)[Folk.step_of(q.id)]
			rows.append(["t_" + q.id, q.name, "Followed" if Game.state.track == "task:" + q.id else Folk.giver(q), Look.BONE, func(s: Control) -> void:
				_page(s, "quests", "Task" if q.who != "" else "Paid work", q.name, s_.next + ".")
				if q.has("till"):
					s.add_child(Look.para(_hurry(q), 24, Look.DIM, "italic"))
				if s_.has("bring"):
					s.add_child(_measure(minf(Folk.carried(s_.bring) / float(s_.n), 1.0)))
				if story:
					s.add_child(_glimpse(story.main.wilds.folk.target(q), "quests", Color("8a6a2c")))
				_follow(s, "task:" + q.id), "quests"])
		if not Folk.leads().is_empty():
			rows.append(["Heard of"])
		for q: Dictionary in Folk.leads():
			var row: int = Folk.PEOPLE[q.who][0]
			var where: String = valley.wide.plan.places[row][0] if row != Town.KALTENTAL else "Kaltental"
			rows.append(["l_" + q.who, "%s in %s" % [Director.NAMES[q.who], where], "Followed" if Game.state.track == "talk:" + q.who else "", Look.BONE, func(s: Control) -> void:
				_page(s, "subtitles", "Somebody told you", "%s in %s" % [Director.NAMES[q.who], where], "They are looking for somebody who can help. What it is about, they will tell you themselves.")
				if story:
					s.add_child(_glimpse(story.main.wilds.folk.home(q.who), "subtitles", Color("8a6a2c")))
				_follow(s, "talk:" + q.who), "subtitles"])
		rows.append(["In the valley"])
		var land := valley.land
		rows.append(["camps", "Percht camps", "%d of %d" % [Game.state.camps.size(), land.camps.size()], Look.BONE, func(s: Control) -> void:
			_page(s, "camp", "Side quest", "Percht camps", "Drive the masked ones out of their camps and open what they have hoarded. Every camp gives silver and experience.")
			var near := _nearest_camp()
			if near >= 0:
				s.add_child(_glimpse(Vector3(land.camps[near][1], 0, land.camps[near][3]), "camp", Color("c9432a")))
				_follow(s, "camp")
			for i in land.camps.size():
				s.add_child(_tally(land.camps[i][0], i in Game.state.camps)), "camp"])
		rows.append(["names", "Lost names", "%d of %d" % [Game.state.names.size(), Lore.NAMES.size()], Look.BONE, func(s: Control) -> void:
			_page(s, "names", "Side quest", "Lost names", "Every child taken since the famine left something behind in the snow, with a small blue flame beside it. Someone should say their names aloud.")
			s.add_child(_measure(Game.state.names.size() / float(Lore.NAMES.size()))), "names"])
		rows.append(["crosses", "Wayside crosses", "%d of %d" % [Wilds.crosses_read(), Lore.CROSSES.size()], Look.BONE, func(s: Control) -> void:
			_page(s, "cross", "Side quest", "Wayside crosses", "Beside the old roads stand crosses for those who did not come home. Read them. Somebody still leaves a flask at each.")
			s.add_child(_measure(Wilds.crosses_read() / float(Lore.CROSSES.size()))), "cross"])
		if Game.flag("board"):
			rows.append(["hunts", "Ottilie's board", "%d of %d" % [Game.state.hunts.size(), Wilds.HUNTS.size()], Look.BONE, func(s: Control) -> void:
				_page(s, "board", "Side quest", "Ottilie's board", "The ones who have been out there longest have names now. Each is worth a skill point and silver.")
				for i in Wilds.HUNTS.size():
					s.add_child(_tally(Rules.foe(Wilds.HUNTS[i][0]).name, i in Game.state.hunts)), "board"])
		rows.append(["fir", "A tree for the house", "%d of %d" % [Yule.count(), Yule.TRIMS.size()], Look.BONE, func(s: Control) -> void:
			_page(s, "fir", "At home", "A tree for the house", "It wants eight things, and each of them is sold somewhere else." if Waysides.found("fir") else "There is a corner by the stove with nothing in it, and a young fir in the wood behind the house. Cut it, drag it home, and see what the country has to hang on it.")
			if not Waysides.found("fir"):
				s.add_child(_glimpse(Vector3(Yule.FIR.x, 0, Yule.FIR.y), "fir", Color("4f6b3a")))
				_follow(s, "fir")
				return
			for id: String in Yule.TRIMS:
				s.add_child(_tally("%s: %s" % [Rules.GOODS[id].name, Yule.seller(id)], Yule.hung(id))), "fir"])
		rows.append(["smudge", "The smoking nights", "%d of %d" % [mini(Smudge.nights(), Nights.ALL.size()), Nights.ALL.size()], Look.BONE, func(s: Control) -> void:
			_page(s, "smudge", "At home", "The smoking nights", "In the twelve nights, between nine and six, a pan of coals is carried through the house. It takes one of each herb. They grow by the roads, out of the snow, and two or three women would buy them from you instead.")
			for k: Array in Herbs.KINDS:
				s.add_child(_tally("%s: %d" % [Rules.GOODS[k[0]].name, Game.count(k[0])], Game.count(k[0]) > 0))
			s.add_child(_measure(minf(Smudge.nights() / float(Nights.ALL.size()), 1.0))), "smudge"])
		rows.append(["bells", "Bell shrines", "%d of %d" % [Game.state.shrines.size(), land.shrines.size()], Look.BONE, func(s: Control) -> void:
			_page(s, "bell", "Side quest", "Bell shrines", "Rest at each of the small bells, eight in the valley and one in every place beyond it. They fill your flasks, and you can travel between them on the map.")
			for i in land.shrines.size():
				s.add_child(_tally(land.shrines[i][0], i in Game.state.shrines)), "bell"])
	if m >= 1:
		_beyond(rows)
	if m > 0:
		rows.append(["Behind you"])
		for q: Dictionary in Folk.finished():
			rows.append(["t_" + q.id, q.name, Director.NAMES[q.who], Look.DIM, func(s: Control) -> void:
				_page(s, "done", "Finished", q.name, Folk.late(q)[1]), "done"])
		for i in range(mini(m, Saga.MISSIONS.size()) - 1, -1, -1):
			rows.append(["m%d" % i, Saga.MISSIONS[i][0], Saga.MISSIONS[i][1], Look.DIM, func(s: Control) -> void:
				_page(s, "done", "Finished", Saga.MISSIONS[i][0], Lore.QUESTS[i][1]), "done"])
	var plate := Look.panel(14)
	plate.custom_minimum_size.x = 420
	body.add_child(plate)
	_plate = Control.new()
	_plate.clip_contents = true
	_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_child(_plate)
	_post(body)
	_book(body, "quests", rows, ["Progress"], [["All", "all", "quests", []], ["The story", "main", "story", ["Now"]], ["Tasks", "task", "subtitles", ["For the neighbours", "Heard of"]], ["The valley", "side", "bell", ["In the valley"]], ["Beyond it", "road", "road", ["Beyond the valley"]], ["Finished", "past", "done", ["Behind you"]]])


## Lets the compass follow this, or the story again.
func _follow(side: Control, what: String, tall := 28) -> void:
	if story == null:
		return
	var on: bool = Game.state.track == what
	var offer := func(id: String, words: String, to: String) -> void:
		_add(side, id, words, func() -> void:
			Game.state.track = to
			story.hud._steer_t = 0.0
			story.main.wilds.save()
			journal(TABS.find("Map" if what in ["mark", "home"] else "Quests")), tall)
	if not on:
		offer.call("map", {"mark": "Follow the mark", "home": "Show me the way home"}.get(what, "Let the compass follow this"), what)
		return
	if what == "":
		side.add_child(_noted("done", "The compass follows the story", Look.BRASS))
	else:
		offer.call("story", "Follow the story again", "")
	offer.call("back", "Follow nothing", "none")


## What there is to find and to do outside the valley.
func _beyond(rows: Array) -> void:
	var W := Waysides
	rows.append(["Beyond the valley"])
	rows.append(["far", "Camps of the masked", "%d of %d" % [W.count("camp"), W.CAMPS.size()], Look.BONE, func(s: Control) -> void:
		_page(s, "camp", "Side quest", "Camps of the masked", "They have pitched their tents along the roads outside the valley, too. Four of the camps have a chief, and each chief is worth a skill point.")
		for i in W.CAMPS.size():
			if "camp%d" % i in Game.state.known:
				s.add_child(_tally(W.CAMPS[i][0], W.found("camp%d" % i)))
		_unseen(s, W.CAMPS.size() - Game.state.known.filter(func(k: String) -> bool: return k.begins_with("camp")).size()), "camp"])
	var been: int = W.count("stead")
	rows.append(["steads", "Beside the roads", "%d of %d" % [been, W.steads().size()], Look.BONE, func(s: Control) -> void:
		_page(s, "house", "Side quest", "Beside the roads", "Farms, chapels, fires, old diggings, plague fields, and houses that somebody else has moved into. Ring the bell of a place and what lies round it is marked on the map.")
		for q: Array in [["farm", "Farms"], ["cottage", "Cottages"], ["chapel", "Chapels"], ["fire", "Travellers' fires"], ["wood", "Woodcutters"], ["digging", "Old diggings"], ["graves", "Plague fields"], ["burnt", "Burnt farms"], ["barricade", "Barricades"], ["tower", "Watchtowers"]]:
			var all: Array = range(W.steads().size()).filter(func(i: int) -> bool: return W.steads()[i][5] == q[0])
			var seen: int = all.filter(func(i: int) -> bool: return W.found("stead%d" % i)).size()
			s.add_child(_tally("%s: %d of %d" % [q[1], seen, all.size()], seen == all.size())), "house"])
	rows.append(["jobs", "Notice boards", "%d done" % Jobs.done(), Look.BONE, func(s: Control) -> void:
		_page(s, "board", "For coins", "Notice boards", "In the cities and villages a board stands near the fire. There is always work on it: a road to clear, something to carry, something for the pot. One piece at a time, and other notices every day.")
		for n: int in Jobs.RANKS:
			s.add_child(_tally("%d done: %s" % [n, Jobs.RANKS[n]], Jobs.done() >= n)), "board"])
	rows.append(["wanted", "Wanted", "%d of %d" % [W.count("wanted"), Wanted.ALL.size()], Look.BONE, func(s: Control) -> void:
		_page(s, "wanted", "For coins", "Wanted", "On six of the notice boards somebody has a price on their head. Whoever is beaten will tell you why they did it. Then it is for you to say: the price, or their thanks.")
		for i in Wanted.ALL.size():
			s.add_child(_tally("%s: %s" % [valley.wide.plan.places[Wanted.ALL[i].board][0], ("%s, let go" if W.found("freed%d" % i) else "%s, handed over") % Wanted.ALL[i].name] if Wanted.settled(i) else "Somebody near %s" % valley.wide.plan.places[Wanted.ALL[i].board][0], Wanted.settled(i))), "wanted"])
	rows.append(["nights", "The twelve nights", "%d of %d" % [mini(Nights.kept(), 12), 12], Look.BONE, func(s: Control) -> void:
		_page(s, "nights", "Beyond the valley", "The twelve nights", "Between Christmas and Epiphany lie twelve nights that belong to no year. Each has a rule of its own, from nine in the evening until six. Whoever is still up and outdoors at midnight has kept it.")
		var t := Nights.now()
		if t >= 0:
			s.add_child(Look.para("Tonight: " + Nights.ALL[t][3], 26, Look.FROST))
		for i in Nights.ALL.size():
			s.add_child(_tally(Nights.ALL[i][0], Nights.kept() > i)), "nights"])
	rows.append(["carols", "Singers in the evening", "%d of %d" % [W.count("carol"), Jobs.PLACES.size()], Look.BONE, func(s: Control) -> void:
		_page(s, "music", "Beyond the valley", "Singers in the evening", "When it gets dark, four of them meet by the fire and sing the old carol of the rose, in every place that still has four people who dare to. Go near and listen to the end of a verse.")
		for i: int in Jobs.PLACES:
			s.add_child(_tally(valley.wide.plan.places[i][0], W.found("carol%d" % i)))
		s.add_child(Look.para("Whoever has heard them all has learned something that is on neither tree: a skill point.", 24, Look.DIM, "italic")), "music"])
	var drawn: Array = range(Sheets.ALL.size()).filter(Sheets.have)
	if not drawn.is_empty():
		rows.append(["sheets", "The regiment's pay", "%d of %d" % [Sheets.done(), Sheets.ALL.size()], Look.BONE, func(s: Control) -> void:
			_page(s, "sheet", "Side quest", "The regiment's pay", "A clerk has buried the pay of a whole regiment in eight places, and drawn each of them for his brother. The sheets lie at the bottom of chests and wagons along the roads. Neither map nor compass knows the places: hold the drawing against the country.")
			for i in Sheets.ALL.size():
				s.add_child(_tally(Sheets.ALL[i][3] if Sheets.have(i) else "A sheet that you have not found", Sheets.dug(i))), "sheet"])
		for i: int in drawn:
			if not Sheets.dug(i):
				rows.append(["sheet%d" % i, "Sheet %d: %s" % [i + 1, Sheets.ALL[i][3]], "Not dug up", Look.BONE, func(s: Control) -> void:
					_drawing(s, i), "sheet"])
	rows.append(["dog", "The dog by the grave", "At home" if Dog.ours() and Dog.at_home() else ("With you" if Dog.ours() else "Not found"), Look.BONE, func(s: Control) -> void:
		if not Dog.ours():
			_page(s, "paw", "Beyond the valley", "The dog by the grave", "West of the valley, on the road to Wolfsgrund, a dog has been sitting in a plague field since the autumn. He lets nobody near the smallest cross. They say he takes meat, if one goes slowly.")
			s.add_child(_glimpse(Dog.grave(), "paw", Color("8a6a2c")))
			_follow(s, "dog")
			return
		_page(s, "paw", "Your company", "Packan", "He walks at heel, leads you to what lies unfound beside the way, and growls when somebody waits ahead. When it comes to a fight he keeps out of it.")
		if story:
			_add(s, "back" if not Dog.at_home() else "paw", "Send him home" if not Dog.at_home() else "Call him", func() -> void:
				story.main.dog.send(not Dog.at_home())
				journal(TABS.find("Quests")), 28)
			s.add_child(Look.gap(6))
			var pic := TextureRect.new()
			pic.texture = load("res://assets/animals/coats/%d.jpg" % Dog.coat())
			pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			pic.custom_minimum_size = Vector2(584, 230)
			s.add_child(pic)
			s.add_child(Look.para(Paws.COATS[Dog.coat()][1] + ".", 25, Look.DIM))
			var g := GridContainer.new()
			g.columns = 2
			g.add_theme_constant_override("h_separation", 40)
			s.add_child(g)
			for i in Paws.COATS.size():
				_add(g, "done" if i == Dog.coat() else "paw", Paws.COATS[i][0], func() -> void:
					story.main.dog.dress(i)
					journal(TABS.find("Quests")), 25), "paw"])
	rows.append(["wagons", "Lost wagons", "%d of %d" % [W.count("wagon"), W.WAGONS.size()], Look.BONE, func(s: Control) -> void:
		_page(s, "letter", "Side quest", "Lost wagons", "Eighteen wagons never arrived. The baggage is still there, and so are the letters. A small lamp burns beside each of them, and nobody knows who fills it.")
		s.add_child(_measure(W.count("wagon") / float(W.WAGONS.size()))), "letter"])
	rows.append(["trails", "Four old names", "%d of %d" % [W.count("trail"), W.TRAILS.size()], Look.BONE, func(s: Control) -> void:
		_page(s, "paw", "Hunting", "Four old names", "Hunters talk about four animals, and no two of them tell it the same way. Find the first tracks beside a road and follow the prints in the snow. Go softly for the last hundred steps, and bring a crossbow.")
		for i in W.TRAILS.size():
			s.add_child(_tally(Beast.KINDS[W.TRAILS[i][0]].name, W.found("trail%d" % i))), "paw"])
	var caught := Angling.FISH.keys().filter(func(f: String) -> bool: return W.best("fish_" + f) > 0.0)
	rows.append(["scales", "The angler's book", "%d of %d" % [caught.size(), Angling.FISH.size()], Look.BONE, func(s: Control) -> void:
		_page(s, "fisher", "Fishing", "The angler's book", "Twelve lakes, eleven kinds of fish, and no lake holds them all. The heaviest of each kind is written down here.")
		for f: String in Angling.FISH:
			s.add_child(_tally("%s, %.2f kg" % [Rules.GOODS[f].name, W.best("fish_" + f)] if f in caught else "%s: %s" % [Rules.GOODS[f].name, _waters(f)], f in caught)), "fisher"])
	rows.append(["contests", "Matches and rides", "%d of %d" % [W.count("rink") + W.count("butts") + W.count("bout") + W.count("ride") + W.count("run"), W.RINKS.size() + W.BUTTS.size() + W.BOUTS.size() + W.RIDES.size() + W.RUNS.size()], Look.BONE, func(s: Control) -> void:
		_page(s, "horseshoe", "For coins", "Matches and rides", "Ice-stock on five lakes, crossbow butts outside six villages, a ring for bare hands behind four inns, seven roads where the mare may run as she likes, and seven that are steep enough for a sledge. Whoever wins everywhere at one of them gets a skill point.")
		for q: Array in [["rink", W.RINKS, "Ice-stock"], ["butts", W.BUTTS, "Shooting"]]:
			s.add_child(_tally("%s: won at %d of %d. Best: %d" % [q[2], W.count(q[0]), q[1].size(), int(W.best(q[0]))], W.count(q[0]) == q[1].size()))
		for i in W.BOUTS.size():
			s.add_child(_tally("Beaten: " + Bout.MEN[i][0].get_slice(",", 0), W.found("bout%d" % i)))
		for i in W.RIDES.size():
			var t := W.best("ride%d" % i)
			s.add_child(_tally(W.RIDES[i][0] + (", " + Contest.time(t) if t > 0.0 else ""), W.found("ride%d" % i)))
		for i in W.RUNS.size():
			var t := W.best("run%d" % i)
			s.add_child(_tally(W.RUNS[i][0] + (", " + Contest.time(t) if t > 0.0 else ""), W.found("run%d" % i))), "horseshoe"])


## One of the clerk's drawings, as large as the page allows, and what he wrote under it.
func _drawing(s: Control, i: int) -> void:
	var pic := TextureRect.new()
	pic.texture = load("res://assets/land/sheet_%d.jpg" % i)
	pic.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.custom_minimum_size = Vector2(584, 380)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s.add_child(pic)
	s.add_child(Look.gap(8))
	s.add_child(Look.label(Sheets.ALL[i][3], 30, Look.BRASS, "caps"))
	s.add_child(Look.para(Sheets.ALL[i][4], 25, Look.BONE, "italic"))


func _unseen(s: Control, n: int) -> void:
	if n > 0:
		s.add_child(Look.para("%d more that you have not come across." % n, 24, Look.DIM, "italic"))


## In which lakes a fish lives, in words.
func _waters(f: String) -> String:
	var out := []
	for i in Waysides.LAKES.size():
		if (Angling.FISH[f].how if i == 0 else float(Angling.WATERS[i].get(f, 0.0))) > 0.0:
			out.append(String(Waysides.LAKES[i]).trim_prefix("The "))
	return ", ".join(out)


## The camp not yet cleared that lies nearest, or -1.
func _nearest_camp() -> int:
	var best := -1
	var from := player.global_position if player else Vector3.ZERO
	var far := INF
	for i in valley.land.camps.size():
		var q: Array = valley.land.camps[i]
		var d := Vector2(q[1] - from.x, q[3] - from.z).length()
		if d < far and not i in Game.state.camps:
			far = d
			best = i
	return best


## A piece torn from the map, with one place in its middle, and the player if they are near.
func _glimpse(at: Vector3, id: String, wax: Color) -> Control:
	var tall := is_instance_valid(_plate) and _plate.is_inside_tree()
	var size := Vector2(392, 860) if tall else Vector2(584, 210)
	var abroad := maxf(absf(at.x), absf(at.z)) > 768.0
	var half := Chart.LAND / 2.0 if abroad else Vector2(768, 768)
	var wide := (1900.0 if tall else 2600.0) if abroad else (520.0 if tall else 640.0)
	var part := Vector2(wide, wide * size.y / size.x)
	var corner := (Vector2(at.x, at.z) - part / 2.0).clamp(-half, half - part)
	var cut := AtlasTexture.new()
	cut.atlas = load("res://assets/land/%s.jpg" % ("wide_map" if abroad else "map"))
	var px := cut.atlas.get_width() / (half.x * 2.0)
	cut.region = Rect2((corner + half) * px, part * px)
	var pic := TextureRect.new()
	pic.texture = cut
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_SCALE
	pic.custom_minimum_size = size
	pic.set_meta("glimpse", true)
	pic.material = Mats.shader("map")
	pic.clip_contents = true
	var veil := Cloudcover.new()
	pic.add_child(Look.fill(veil))
	veil.resized.connect(func() -> void: veil.lay(corner + part / 2.0, veil.size.x / part.x, veil.size / 2.0, veil.size / 2.0))
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var over := Control.new()
	over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.add_child(Look.fill(over))
	over.draw.connect(func() -> void:
		var spot := func(p: Vector3) -> Vector2: return (Vector2(p.x, p.z) - corner) / part * over.size
		over.draw_rect(Rect2(Vector2.ZERO, over.size), Color(0.15, 0.09, 0.05), false, 3.0)
		if id != "":
			Chart.seal(over, spot.call(at), 19.0, id, wax)
		if player and player.global_position.y > -50.0:
			var p: Vector2 = spot.call(player.global_position)
			if Rect2(Vector2.ZERO, over.size).grow(-16).has_point(p):
				Chart.you(over, p, player.facing))
	return pic


## A long list of what is done and what is not goes into two columns, or it would run off the page.
func _pair(side: Control) -> void:
	var list := side.get_children().filter(func(c: Node) -> bool: return c.has_meta("tally") and not c.is_queued_for_deletion())
	# Below a piece of the map there is less room
	if list.size() < (8 if side.get_children().any(func(c: Node) -> bool: return c.has_meta("glimpse") and not c.is_queued_for_deletion()) else 10):
		return
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 3 if list.size() > 20 else 7)
	side.add_child(grid)
	side.move_child(grid, list[0].get_index())
	for h: HBoxContainer in list:
		var l: Label = h.get_child(1)
		l.add_theme_font_size_override("font_size", 21)
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_theme_constant_override("separation", 8)
		h.reparent(grid)


func _tally(words: String, done: bool) -> Control:
	var h := HBoxContainer.new()
	h.set_meta("tally", true)
	h.add_theme_constant_override("separation", 14)
	if done:
		h.add_child(Look.pic("done", 24, Look.BRASS))
	else:
		var mark := Control.new()
		mark.custom_minimum_size = Vector2(24, 24)
		mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mark.draw.connect(func() -> void: mark.draw_arc(mark.size / 2, 7.0, 0, TAU, 28, Look.FAINT, 2.0, true))
		h.add_child(mark)
	h.add_child(Look.label(words, 25, Look.DIM if done else Look.BONE))
	return h


func _inventory(body: HBoxContainer) -> void:
	var rows := [["Carried"]]
	var a: Dictionary = Rules.AXES[Game.state.axe - 1]
	rows.append(["axe", a.name, "", Look.BONE, _axe_page, "axe_%d" % Game.state.axe, _worn("axe")])
	for id: String in Game.state.gear:
		if id != "axe":
			rows.append(_good_row(id))
	rows.append(["coins", "Coins", str(Game.state.coins), Look.BONE, func(s: Control) -> void:
		_page(s, "coins", "Money", "Coins", "Thalers, kreuzers, and some that nobody has heard of. The fallen carry a few, and so do chests. Korbinian, Ottilie, Hanne and the peddler in the square all take them."), "coins"])
	rows.append(["flasks", "Flasks", str(player.flasks if player else Game.state.flasks), Look.BONE, func(s: Control) -> void:
		_page(s, "flask", "Healing, %d carried" % (Game.state.flasks + (1 if Game.has("r3") else 0)), "Flasks", "Hanne's draught. One swallow closes more than half your wounds. Any bell shrine fills them again, and Hanne will sell you more for silver.")
		s.add_child(Look.hint("heal", "Drink", 23)), "flask"])
	rows.append(["ore", "Silver ore", str(Game.state.ore), Look.BONE, func(s: Control) -> void:
		_page(s, "ore", "Material", "Silver ore", "They do not like silver. It goes into the axe, or to Hanne for another flask. Look for it in camps, in chests, and where the rock shines blue beside the old roads."), "ore"])
	var food := Rules.GOODS.keys().filter(func(id: String) -> bool: return Game.count(id) > 0)
	for part: Array in BAGS:
		var in_ := food.filter(func(id: String) -> bool: return Rules.GOODS[id].kind in part[1])
		if not in_.is_empty():
			rows.append([part[0]])
			for id: String in in_:
				rows.append(_good_row(id))
	if not Game.state.abilities.is_empty():
		rows.append(["Powers"])
		for i in Rules.ABILITY_ORDER.size():
			var id: String = Rules.ABILITY_ORDER[i]
			if id in Game.state.abilities:
				var ab: Dictionary = Rules.ABILITIES[id]
				rows.append([id, ab.name, "%d wrath" % int(Rules.cost(id)), Look.BONE, func(s: Control) -> void:
					_page(s, id, "Power, %d wrath" % int(Rules.cost(id)), ab.name, ab.text + " Wrath fills as you fight.")
					s.add_child(Look.hint("ability_%d" % (i + 1), "Use", 23)), id])
	var kept := Lore.KEEPSAKES.filter(func(k: Array) -> bool: return Game.state.mission >= k[0])
	if not kept.is_empty():
		rows.append(["Keepsakes"])
		for k: Array in kept:
			rows.append([k[1], k[1], "", Look.BONE, func(s: Control) -> void: _page(s, k[3], "Keepsake", k[1], k[2]), k[3]])
	if not Game.state.names.is_empty():
		rows.append(["Lost names"])
		for i in Lore.NAMES.size():
			var n: Array = Lore.NAMES[i]
			if not i in Game.state.names:
				rows.append(["n%d" % i, "", "", Look.FAINT, func(s: Control) -> void: _page(s, "names", "Lost name", "Not found", "Look for a small blue flame in the snow."), "names"])
				continue
			rows.append(["n%d" % i, n[0], "", Look.BONE, func(s: Control) -> void: _page(s, "n%d" % i, "Lost name", n[0], n[1]), "n%d" % i])
	if Wilds.crosses_read() > 0:
		rows.append(["Wayside crosses"])
		for i in Lore.CROSSES.size():
			if Game.flag("cross%d" % i):
				var c: Array = Lore.CROSSES[i]
				rows.append(["cross%d" % i, c[0], "", Look.BONE, func(s: Control) -> void: _page(s, "cross", "Wayside cross", c[0], c[1]), "cross"])
	if Waysides.count("wagon") > 0:
		rows.append(["Letters"])
		for i in Waysides.WAGONS.size():
			if Waysides.found("wagon%d" % i):
				var w: Array = Waysides.WAGONS[i]
				rows.append(["wagon%d" % i, w[3], "", Look.BONE, func(s: Control) -> void: _page(s, "letter", "Letter", w[3], w[4]), "letter"])
	_book(body, "inventory", rows, ["Number", "Worth"], [["All", "all", "inventory", []], ["Gear", "arms", "blade", ["Carried", "Other things"]], ["Food", "food", "ham", ["Food and drink"]], ["Herbs", "herbs", "juniper", ["Herbs and tobacco"]], ["Game", "game", "hunter", ["Game, fish and hides"]], ["Powers", "power", "winter", ["Powers"]], ["Keepsakes", "keep", "ledger", ["Keepsakes", "Lost names"]], ["Writings", "book", "letter", ["Wayside crosses", "Letters"]]], [], 500.0)
	_post(body)
	_figure(body)


const BAGS := [["Food and drink", ["food", "drink"]], ["Herbs and tobacco", ["herb", "leaf", "pipe", "smoke"]], ["Game, fish and hides", ["meat", "fish", "pelt"]], ["Other things", ["ammo", "edge", "now", "trim", "service"]]]


## Whether he has it on or in his hand.
func _worn(id: String) -> String:
	return "In use" if id in [Game.state.weapon, Game.state.body, Game.state.arms] else ""


## He himself, under a carved canopy, with what he wears beside him and what he is worth in a fight below.
func _figure(body: HBoxContainer) -> void:
	var c := Control.new()
	c.custom_minimum_size.x = 500
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(c)
	const AT := Vector2(64, 0)
	var weapon: String = "axe_%d" % Game.state.axe if Game.state.weapon == "axe" else Game.state.weapon
	var slots := [[0, 0, weapon, "blade"], [0, 1, "crossbow" if Game.owns("crossbow") else "", "crossbow"], [0, 2, "bolt" if Game.count("bolt") > 0 else "", "bolt"], [0, 3, "flask", "flask"], [1, 0, Game.state.body, "plate"], [1, 1, Game.state.arms, "bracers"], [1, 2, "pipe" if Game.owns("pipe") else "", "pipe"], [1, 3, "hook" if Game.owns("hook") else "", "hook"]]
	c.draw.connect(func() -> void:
		c.draw_texture_rect(Look.piece("canopy"), Rect2(AT, Vector2(372, 660)), false)
		c.draw_texture_rect(Look.soft(), Rect2(AT + Vector2(76, 536), Vector2(220, 46)), false)
		for q: Array in slots:
			var r := Rect2(1.0 + q[0] * 437.0, 70.0 + q[1] * 118.0, 61, 61)
			c.draw_texture_rect(Look.piece("slot_blue" if q[2] != "" else "slot"), r, false)
			Look.sign(c, q[2] if q[2] != "" else q[3], r.get_center(), 27.0 if Look.painted(q[2]) else 20.0, Look.BONE if q[2] != "" else Color(1, 1, 1, 0.10))
			var n := str(player.flasks if player else Game.state.flasks) if q[2] == "flask" else (str(Game.count("bolt")) if q[2] == "bolt" else "")
			if n != "":
				c.draw_string_outline(Look.font("text", 600), r.end + Vector2(-38, -9), n, HORIZONTAL_ALIGNMENT_RIGHT, 30, 21, 6, Look.INK)
				c.draw_string(Look.font("text", 600), r.end + Vector2(-38, -9), n, HORIZONTAL_ALIGNMENT_RIGHT, 30, 21, Look.BONE)
		# What still works in him
		var m := AT + Vector2(98, 612)
		for kind: String in Game.state.meal:
			var e: Array = Game.state.meal[kind]
			c.draw_texture_rect(Look.piece("medal_gold"), Rect2(m - Vector2(24, 24), Vector2(48, 48)), false)
			Look.sign(c, e[0], m, 15.0, Look.BONE)
			c.draw_arc(m, 24, -PI / 2, -PI / 2 + TAU * clampf(e[1] / (Rules.LASTS * (2.0 if Game.has("m3") else 1.0)), 0.01, 1.0), 40, Color("f4d79a"), 2.5, true)
			m.x += 88.0)
	var he := Person.create("matthias")
	he.armor([Game.state.body, Game.state.arms].filter(func(id: String) -> bool: return id != ""))
	he.settled = 0.0
	he.indoors = true
	he.loop("idle", 0.0)
	he.rotation.y = 0.28
	if Game.state.mission >= 1:
		he.hold(Fighter.blade(Rules.AXES[Game.state.axe - 1].mesh if Game.state.weapon == "axe" else Rules.GOODS[Game.state.weapon].mesh), "r", 0.2)
	var view := _studio(he, true, Vector2(244, 498), 2.16, Vector3(0, 0.99, 2.6))
	c.add_child(view)
	view.position = AT + Vector2(64, 66)
	view.size = Vector2(244, 498)
	var p := Look.panel(20)
	c.add_child(Look.fill(p))
	p.offset_top = 664
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 34)
	g.add_theme_constant_override("v_separation", 8)
	p.add_child(g)
	var dmg: float = Rules.AXES[Game.state.axe - 1].dmg * (1.0 if Game.state.weapon == "axe" else float(Rules.GOODS[Game.state.weapon].dmg)) * (1.0 + Game.boon("dmg"))
	for q: Array in [["heart", "Health", "%d/%d" % [player.hp, player.max_hp] if player else "-"], ["blade", "Damage", str(roundi(dmg))], ["r2", "Breath", str(roundi(player.max_stamina())) if player else "-"], ["r1", "Protection", "%d%%" % roundi(Game.boon("guard") * 100.0)], ["winter", "Wrath", str(int(player.wrath)) if player else "-"], ["t_guard", "Blocking", "%+d%%" % roundi(Game.boon("brace") * 100.0)], ["level", "Level", str(Game.state.level)], ["xp", "Next in", str(Game.xp_needed() - Game.state.xp)]]:
		var h := HBoxContainer.new()
		h.custom_minimum_size.x = 205
		h.add_theme_constant_override("separation", 9)
		h.add_child(Look.pic(q[0], 26, Look.BRASS))
		var l := Look.label(q[1], 22, Look.DIM)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(l)
		h.add_child(Look.label(q[2], 23, Color("f4d79a"), "text", 550))
		g.add_child(h)


func _axe_page(side: Control) -> void:
	var a: Dictionary = Rules.AXES[Game.state.axe - 1]
	_page(side, "axe_%d" % Game.state.axe, "Weapon, %d damage" % int(a.dmg), a.name, a.text)
	side.add_child(_axe_view(a.mesh, true))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 22)
	for i in range(1, 6):
		row.add_child(Look.pic("axe_%d" % i, 58, Look.BONE if i == Game.state.axe else (Look.BRASS.darkened(0.3) if i < Game.state.axe else Color("3f3a33"))))
	side.add_child(row)
	if Game.state.weapon != "axe":
		_add(side, "axe", "Take it in hand", func() -> void: _put_on("axe"), 26)
	if Game.state.axe >= 5:
		side.add_child(Look.para("There is nothing left to teach it.", 25, Look.DIM, "italic"))
		return
	var b: Dictionary = Rules.AXES[Game.state.axe]
	side.add_child(Look.rule())
	side.add_child(Look.label("Next: %s, %d damage" % [b.name, int(b.dmg)], 28, Look.BRASS, "caps"))
	side.add_child(Look.para(b.text, 23, Look.DIM))
	var u := _add(side, "ore", "Work in %d silver ore. You have %d" % [Rules.forging(), int(Game.state.ore)], func() -> void:
		if Game.forge():
			Sound.play("forge", 0.0)
			if player:
				player.refresh()
			_again(), 26)
	u.disabled = Game.state.ore < Rules.forging() or Game.state.mission < 1 or player != null and player.fighting()


# ---- Trade ----

var _keeper := ""
## The page of the shop that is open: "buy", "sell" or "play".
var _counter := "buy"
const COUNTERS := {"buy": ["Buy", "trade"], "sell": ["Sell", "coins"], "play": ["Play", "dice"]}
## What came of the service he has just paid for: [which, words]
var _came := ["", ""]


## Opens the page that is open once more, with what has changed.
func _again() -> void:
	if open == "shop":
		shop(_keeper)
	else:
		journal(3)


## The pages that a trader has: everybody buys silver, not everybody has a table.
static func _counters(who: String) -> Array:
	return ["buy", "sell", "play"] if Rules.SHOPS[who].has("tables") else ["buy", "sell"]


## What a trader has, what they pay for, and what is played at their table: a page for each.
func shop(who: String) -> void:
	if open != "shop":
		_came = ["", ""]
	if open == "" or not _counter in _counters(who):
		_counter = "buy"
	_keeper = who
	_tab = 3
	_show("shop", 0.90)
	var s: Dictionary = Rules.SHOPS[who]
	var body := _wall([["trade", s.name, ""]], 0, func(_i: int) -> void: pass)
	var pages := _counters(who)
	var page := ("shop_" if _counter == "buy" else _counter + "_") + who
	_part[page] = pages.find(_counter)
	var tabs := pages.map(func(p: String) -> Array: return [COUNTERS[p][0], p, COUNTERS[p][1], []])
	_book(body, page, {"buy": _on_sale, "sell": _on_offer, "play": _at_table}[_counter].call(who), ["Price"], tabs, _purse(false))
	_keys_below([["LB" if Game.gamepad else Look.key("left"), ""], ["RB" if Game.gamepad else Look.key("right"), "Buy, sell" + (", play" if pages.size() > 2 else "")]], "Leave")


func _on_sale(who: String) -> Array:
	var s: Dictionary = Rules.SHOPS[who]
	var rows := []
	for part: String in s.goods:
		rows.append([part])
		for id: String in s.goods[part]:
			var own := Game.owns(id)
			var words := ("On the tree" if Yule.hung(id) else "Yours") if own else "%d coins" % Rules.asks(id)
			rows.append([id, Rules.GOODS[id].name, words, Look.BONE if own or Game.state.coins >= Rules.asks(id) else Look.FAINT, func(side: Control) -> void: _good_page(side, id, true), Rules.GOODS[id].get("icon", id)])
	if who == "korbinian":
		rows.append(["Your axe"])
		rows.append(["axe", Rules.AXES[Game.state.axe - 1].name, "Finished" if Game.state.axe >= 5 else "%d silver ore" % Rules.forging(), Look.BONE, _axe_page, "axe_%d" % Game.state.axe])
	if who == "hanne" and Game.state.flasks < 5:
		var need := 4 if Game.state.flasks == 3 else 8
		rows.append(["For silver"])
		rows.append(["more", "One More Flask", "%d silver ore" % need, Look.BONE if Game.state.ore >= need else Look.FAINT, func(side: Control) -> void:
			_page(side, "flask", "For good", "One More Flask", "Silver keeps the draught from freezing. Leave Hanne some, and you always carry one flask more.")
			var b := _add(side, "ore", "Give %d silver ore" % need, func() -> void:
				Game.state.ore -= need
				Game.state.flasks += 1
				if player:
					player.flasks = player.full_flasks()
				Sound.play("level", -4.0)
				shop(who), 28)
			b.disabled = Game.state.ore < need, "flask"])
	return rows


func _on_offer(who: String) -> Array:
	var s: Dictionary = Rules.SHOPS[who]
	# Silver is money everywhere
	var rows := [["Silver"]]
	rows.append(["sell", "Silver ore", "%d coins each" % Rules.pays(), Look.BONE if Game.state.ore > 0 else Look.FAINT, func(side: Control) -> void:
		_page(side, "ore", "You have %d" % Game.state.ore, "Sell silver ore", "It is weighed twice, and each piece brings %d coins. Korbinian needs it for the axe, and Hanne for another flask." % Rules.pays())
		for n: int in [1, 5] + ([Game.state.ore] if Game.state.ore > 1 and Game.state.ore != 5 else []):
			var b := _add(side, "coins", "Sell %s for %d coins" % [{1: "one", 5: "five"}.get(n, "all %d" % n), n * Rules.pays()], func() -> void:
				Game.sell_ore(n)
				Sound.play("coins", -4.0)
				shop(who), 28)
			b.disabled = Game.state.ore < n, "ore"])
	var wanted := Rules.GOODS.keys().filter(func(id: String) -> bool: return Game.count(id) > 0 and Rules.GOODS[id].kind in s.get("takes", []))
	if s.has("takes"):
		rows.append(["What you carry"])
	for id: String in wanted:
		rows.append(["sell_" + id, "%s (%d)" % [Rules.GOODS[id].name, Game.count(id)], Rules.coins(Rules.fetches(id)) + " each", Look.BONE, func(side: Control) -> void:
			_page(side, id, "You have %d" % Game.count(id), Rules.GOODS[id].name, Rules.GOODS[id].text)
			_add(side, "coins", "Sell one for " + Rules.coins(Rules.fetches(id)), func() -> void:
				Game.sell(id)
				Sound.play("coins", -4.0)
				shop(who), 28)
			var n := Game.count(id)
			if n > 1:
				_add(side, "coins", "Sell all %d for %s" % [n, Rules.coins(Rules.fetches(id) * n)], func() -> void:
					for i in n:
						Game.sell(id)
					Sound.play("coins", -4.0)
					shop(who), 28), id])
	if s.has("takes") and wanted.is_empty():
		rows.append(["Nothing that is wanted here: %s" % ", ".join(s.takes.map(func(kind: String) -> String: return {"meat": "game", "fish": "fish", "pelt": "hides and furs", "herb": "herbs"}[kind]))])
	return rows


func _at_table(who: String) -> Array:
	var s: Dictionary = Rules.SHOPS[who]
	var rows := [["At the table"]]
	for game: String in s.get("tables", []):
		var g: Array = Tavern.GAMES[game]
		rows.append([game, g[0], "for coins", Look.BONE, func(side: Control) -> void:
			_page(side, g[1], "A game for coins", g[0], g[2])
			_add(side, g[1], "Sit down", func() -> void: table(game, who), 28), g[1]])
	return rows


## The notices on the board of a place: what he has taken on, and what else there is.
func board(i: int) -> void:
	var folk: Folk = story.main.wilds.folk
	var body := _sheet("board", "board", "Notices at %s" % folk.places()[i][0])
	var rows := []
	var mine: Dictionary = Game.state.job
	_entry["board"] = "mine" if not mine.is_empty() else ""
	if not mine.is_empty():
		var s_: Dictionary = mine.steps[Folk.step_of("job")]
		rows.append(["Your work"])
		rows.append(["mine", mine.name, "Finished" if Jobs.due(i) else "Not done yet", Look.BONE, func(side: Control) -> void:
			_page(side, mine.icon, "You have taken this on", mine.name, s_.next + ".")
			if mine.has("till"):
				side.add_child(Look.para(_hurry(mine), 24, Look.DIM, "italic"))
			if s_.has("bring"):
				side.add_child(_tally("You have %d of %d" % [mini(Folk.carried(s_.bring), s_.n), s_.n], Folk.carried(s_.bring) >= s_.n))
			var b := _add(side, "coins", "Collect %d coins" % Jobs.pay(mine), func() -> void:
				Jobs.hand_in(folk)
				board(i), 28)
			b.disabled = not Jobs.due(i)
			var give_up := _add(side, "back", "Give it up", func() -> void:
				Jobs.drop(folk)
				board(i), 28)
			give_up.set_meta("careful", true), mine.icon])
	var hunted := Wanted.at_board(folk, i)
	rows.append(["Work for coins"])
	var list := (Jobs.offers(folk, i) + ([hunted] if not hunted.is_empty() else [])).filter(func(q: Dictionary) -> bool: return q.name != mine.get("name", ""))
	for k in list.size():
		var q: Dictionary = list[k]
		rows.append(["offer%d" % k, q.name, "%d coins" % q.pay, Look.BONE if mine.is_empty() else Look.FAINT, func(side: Control) -> void:
			_page(side, q.icon, "%d coins" % q.pay, q.name, q.text)
			side.add_child(Look.para(q.steps[0].next + ".", 27, Look.BONE))
			if q.has("time"):
				side.add_child(Look.para("Full pay within %d minutes, half of it after that." % roundi(q.time / 60.0), 24, Look.DIM, "italic"))
			side.add_child(_glimpse(folk.place(q.steps[0].at) if q.steps[0].has("at") else Jobs.where(folk, q.steps[0].board), q.icon, Color("8a6a2c")))
			var b := _add(side, "done", "Take this work", func() -> void:
				Jobs.take(folk, q)
				close(), 28)
			b.disabled = not mine.is_empty()
			if b.disabled:
				side.add_child(Look.para("One thing at a time: finish what you have taken on, or give it up.", 24, Look.DIM, "italic")), q.icon])
	_book(body, "board", rows, ["Pay"], [], _purse(false))


## A page of its own over the game: a sign, a title and the purse on top, how to leave it below. Returns where the book goes.
func _sheet(what: String, id: String, words: String) -> HBoxContainer:
	_show(what, 0.90)
	var body := _wall([[id, words, ""]], 0, func(_i: int) -> void: pass)
	_keys_below([], "Leave")
	return body


const KINDS_OF := {"village": "A village with an inn, a smithy and a church.", "city": "A town with walls, a market and a notice board.", "hamlet": "A handful of houses round a fire.", "abbey": "An abbey, and those who have fled to it.",
	"burnt": "What is left of a village, and those who have stayed.", "fort": "A fort on the pass, and its garrison.", "mine": "A mining village under the mountain.", "farm": "The last farm of the country."}


## Where the driver goes, the nearest first, and what he wants for it.
func wagon() -> void:
	var w: Wilds = story.main.wilds
	var body := _sheet("wagon", "wheel", "By Wagon")
	var list := []
	for i: int in Carter.STOPS:
		var metres := w.carter.far(i)
		if metres > 120.0:
			list.append([metres, i])
	list.sort()
	var rows := [["Where to?"]]
	for q: Array in list:
		var i: int = q[1]
		var cost := Carter.price(q[0])
		var name_ := Carter.title(i, w)
		var asks := Folk.TASKS.filter(func(t: Dictionary) -> bool: return Folk.PEOPLE[t.who][0] == i and Folk.step_of(t.id) == -2).size()
		rows.append(["stop%d" % i, name_, "%d coins" % cost, Look.BONE if Game.state.coins >= cost else Look.FAINT, func(side: Control) -> void:
			_page(side, "house" if i == Carter.HOME else "wheel", "%s km by road" % String.num(q[0] / 1000.0, 1), name_, "The stove, the bed, and Liesl." if i == Carter.HOME else ("Home, or nearly. The square, the inn and the forge." if i == Town.KALTENTAL else KINDS_OF[w.folk.places()[i][5]]))
			if asks > 0:
				side.add_child(_noted("subtitles", "Somebody there needs help" if asks == 1 else "%d people there need help" % asks, Look.BONE))
			side.add_child(_glimpse(w.carter.where(i), "house" if i == Carter.HOME else "wheel", Chart.PLACE))
			var b := _add(side, "coins", "Ride there for %d coins" % cost if Game.state.coins >= cost else "Costs %d coins. You have %d" % [cost, Game.state.coins], func() -> void:
				close()
				w.carter.ride(i), 28)
			b.disabled = Game.state.coins < cost, "house" if i == Carter.HOME else "wheel"])
	_book(body, "wagon", rows, ["Fare"], [], _purse(false))


## Horses: all of them at a dealer's, at home only his own. The one he chooses is the one that comes when he whistles.
func horses(selling: bool) -> void:
	var body := _sheet("horses", "horseshoe", "Horses for Sale" if selling else "Your Horses")
	var rows := []
	for part: Array in [["Yours", true], ["For sale", false]]:
		var list := Stable.HORSES.keys().filter(func(id: String) -> bool: return (id in Game.state.stable) == part[1])
		if list.is_empty() or not (selling or part[1]):
			continue
		rows.append([part[0]])
		for id: String in list:
			var cost := Stable.price(id)
			var words := ("You ride her" if Game.state.steed == id else "In the shed") if part[1] else "%d coins" % cost
			rows.append([id, Stable.HORSES[id].name, words, Look.BONE if part[1] or Game.state.coins >= cost else Look.FAINT, func(side: Control) -> void: _horse_page(side, id, selling), "horseshoe"])
	_book(body, "horses", rows, ["Price"], [], _purse(false))


func _horse_page(side: Control, id: String, selling: bool) -> void:
	var h: Dictionary = Stable.HORSES[id]
	for l: Label in [Look.para(h.name, 40, Look.GOLD, "caps"), Look.label(h.kind, 24, Look.DIM, "italic")]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		side.add_child(l)
	var steed := Steed.make(func(_x: float, _z: float) -> float: return 0.0, false, h.look)
	steed.alone = true
	steed.rotation.y = 1.25
	side.add_child(_studio(steed, true, Vector2(584, 350), 2.5, Vector3(0.12, 1.22, 5.0)))
	side.add_child(Look.para(h.text, 24, Look.DIM))
	for q: Array in [["r4", "Speed", (h.pace - 0.6) / 0.6], ["r2", "How long she can gallop", (h.wind - 0.2) / 1.4], ["y1", "How high she leaps", (h.leap - 0.6) / 0.6]]:
		side.add_child(_noted(q[0], q[1], Look.BONE))
		side.add_child(_measure(q[2]))
	var cost := Stable.price(id)
	if id in Game.state.stable:
		var on: bool = Game.state.steed == id
		_add(side, "horseshoe", "She comes when you whistle" if on else "Ride her from now on", func() -> void:
			Game.state.steed = id
			_led_out(selling), 28).disabled = on
	else:
		_add(side, "coins", "Buy for %d coins" % cost if Game.state.coins >= cost else "Costs %d coins. You have %d" % [cost, Game.state.coins], func() -> void:
			var first := not Stable.owned()
			if Stable.buy(id):
				Sound.play("coins", -4.0)
				_led_out(selling)
				story.moment("man", story.main.mare, [Stable.HORSES[id].name, "She is yours", 3.0, Look.BRASS, "horseshoe"])
				story.bark(Stable.LINES.sold[0], Stable.LINES.sold[1], "The horse dealer")
				if first:
					story.hud.tip("interact", "Hold to whistle for your horse", 9.0), 28).disabled = Game.state.coins < cost


func _led_out(selling: bool) -> void:
	Sound.play("snort", -8.0)
	story.main.wilds.stable.bring_out()
	story.main.wilds.save()
	horses(selling)


## What his own house does for him, and what could still be built into it.
func home() -> void:
	var body := _sheet("home", "house", "Your House")
	var rows := [["At home"]]
	var ready_ := Homestead.ready_()
	rows.append(["stock", "What has gathered", "Something" if not ready_.is_empty() else "Nothing yet", Look.BONE if not ready_.is_empty() else Look.FAINT, func(side: Control) -> void:
		_page(side, "chest", "While you were away", "What Has Gathered", "What you have built works on without you, for up to five days. A night's sleep is a day, too.")
		for id: String in ready_:
			side.add_child(_noted(id, "%d coins" % ready_[id] if id == "coins" else "%d x %s" % [ready_[id], Rules.GOODS[id].name], Look.BONE))
		_add(side, "done", "Take it all", func() -> void:
			Homestead.take()
			_kept(), 28).disabled = ready_.is_empty(), "chest"])
	var raw := Rules.GOODS.keys().filter(func(id: String) -> bool: return Rules.GOODS[id].has("cooks") and Game.count(id) > 0)
	rows.append(["stove", "The stove", "%d to cook" % raw.reduce(func(n: int, id: String) -> int: return n + Game.count(id), 0), Look.BONE if not raw.is_empty() else Look.FAINT, func(side: Control) -> void:
		_page(side, "roast", "For nothing", "The Stove", "Game and fish become meals here, as over any fire. You sleep beside it, too: lie down on the hide.")
		for id: String in raw:
			side.add_child(_noted(id, "%d x %s" % [Game.count(id), Rules.GOODS[id].name], Look.BONE))
		_add(side, "roast", "Cook all of it", func() -> void:
			for id: String in raw:
				while Game.count(id) > 0:
					Game.cook(id)
			Sound.play("ignite", -10.0)
			_kept(), 28).disabled = raw.is_empty(), "roast"])
	if Homestead.has("bench"):
		rows.append(["edge", "The workbench", "", Look.BONE, func(side: Control) -> void:
			_page(side, "whetstone", "For nothing", "Sharpen the Blade", Rules.GOODS.whetstone.text)
			for e: Array in effects("whetstone"):
				side.add_child(_noted(e[0], e[1], Look.BONE))
			_add(side, "whetstone", "Sharpen the blade", func() -> void:
				Game.state.goods["whetstone"] = Game.count("whetstone") + 1
				player.consume("whetstone")
				_kept(), 28), "whetstone"])
	if Homestead.has("herbs"):
		rows.append(["flasks", "The herb shelf", "", Look.BONE, func(side: Control) -> void:
			_page(side, "flask", "For nothing", "Fill the Flasks", "It is Hanne's draught, and it is Hanne's handwriting on the jar.")
			_add(side, "refill", "Fill the flasks", func() -> void:
				player.flasks = player.full_flasks()
				_kept(), 28).disabled = player.flasks >= player.full_flasks(), "flask"])
	if not Game.state.stable.is_empty():
		rows.append(["horses", "Your horses", Stable.ridden().name, Look.BONE, func(side: Control) -> void:
			_page(side, "horseshoe", "In the shed", "Your Horses", "The one you choose comes when you whistle. The others eat.")
			_add(side, "horseshoe", "Look at them", func() -> void: horses(false), 28), "horseshoe"])
	rows.append(["Build something"])
	for id: String in Homestead.WORKS:
		var q: Array = Homestead.WORKS[id]
		var own := Homestead.has(id)
		rows.append([id, q[0], "Yours" if own else "%d coins" % q[1], Look.BONE if own or Game.state.coins >= q[1] else Look.FAINT, func(side: Control) -> void:
			_page(side, q[2], "Yours for good" if own else "For the house", q[0], q[3])
			side.add_child(_noted("done", q[4], Look.BONE))
			if not own:
				_add(side, "coins", "Build it for %d coins" % q[1] if Game.state.coins >= q[1] else "Costs %d coins. You have %d" % [q[1], Game.state.coins], func() -> void:
					if Homestead.build(id):
						Sound.play("forge", -6.0)
						story.moment("deed", null, [q[0], "Built", 3.0, Look.BRASS, q[2]])
						_kept(), 28).disabled = Game.state.coins < q[1], q[2]])
	_book(body, "home", rows, ["Price"], [], _purse(false))


func _kept() -> void:
	Sound.play("ui_select", -8.0)
	story.main.wilds.save()
	home()


## How long a parcel still has.
static func _hurry(q: Dictionary) -> String:
	var t := Jobs.left(q)
	return "It is late. Half the pay is left." if t <= 0.0 else "Full pay for another %d minutes." % ceili(t / 60.0)


## A game for coins. Whoever gets up in the middle of it leaves the stake where it lies.
func table(game: String, who: String) -> void:
	_show("table", 0.94)
	var m := MarginContainer.new()
	for q: Array in [["left", 60], ["right", 60], ["top", 40], ["bottom", 34]]:
		m.add_theme_constant_override("margin_" + q[0], q[1])
	_root.add_child(Look.fill(m))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	m.add_child(v)
	var tavern := Tavern.sit(self, game, who)
	v.add_child(tavern)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 34)
	foot.add_child(Look.hint("pause", "Get up. A stake on the table stays there", 21))
	if not Game.gamepad:
		foot.add_child(Look.hint_key("H", "", 21))
	_add(foot, "subtitles", "How to play", tavern.help, 26)
	v.add_child(foot)


func _good_row(id: String) -> Array:
	var g: Dictionary = Rules.GOODS[id]
	return [id, g.name, str(Game.count(id)) if not g.kind in Rules.KEPT else "", Look.BONE, func(s: Control) -> void: _good_page(s, id, false), g.get("icon", id), _worn(id) if g.kind in Rules.GEAR else (str(Rules.fetches(id)) if g.has("sells") else "")]


func _here() -> Vector2:
	return Vector2(player.global_position.x, player.global_position.z) if player else Vector2.ZERO


## What is done for him at the counter; says what came of it.
func _served(id: String) -> String:
	match id:
		"round":
			var q := Waysides.rumour(_here())
			if q.is_empty():
				return "Nobody knows anything new"
			Fog.reveal(q[0], q[1], Fog.BELL * 0.6)
			var d := Vector2(q[0], q[1]) - _here()
			return "%s, %.1f km to the %s. It is on your map now" % [q[2], d.length() / 1000.0, ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"][wrapi(roundi(d.angle() / (PI / 4.0)), 0, 8)]]
		"bath":
			Game.state.drunk = 0.0
			Game.state.home["rested"] = maxf(float(Game.state.home.get("rested", 0.0)), Game.state.time + 1800.0)
			if player:
				player.hp = player.max_hp
			return "Clean, warm and rested"
		"lesson":
			var was: int = Game.state.level
			Game.add_xp(60)
			return "You have learned something" if Game.state.level == was else "You have learned something. A skill point is waiting"
	return ""


## In plain numbers what a thing does.
static func effects(id: String) -> Array:
	var g: Dictionary = Rules.GOODS[id]
	var out := []
	if g.has("mesh"):
		for q: Array in [["dmg", "damage", "blade"], ["post", "to an enemy's balance", "b5"], ["wind", "speed", "r4"]]:
			var k := roundi((g[q[0]] - 1.0) * 100.0)
			if k != 0:
				out.append([q[2], "%+d%% %s" % [k, q[1]]])
		if g.reach != 0.0:
			out.append(["b2", "Reaches further" if g.reach > 0.0 else "A shorter reach"])
	var says := {"guard": ["r1", "%d%% less harm from every blow"], "brace": ["t_guard", "Blocked blows cost %d%% less breath"], "breath": ["r2", "+%d breath"], "hp": ["heart", "+%d health"], "dmg": ["blade", "+%d%% damage"], "heal": ["r5", "Wounds close %d%% faster"], "wrath": ["winter", "%d%% more wrath"], "open": ["r6", "Blows hurt you %d%% more"]}
	for k: String in g.get("gives", {}):
		var n: float = g.gives[k]
		if k == "wind":
			out.append(["r2", "Breath comes back %d%% %s" % [roundi(absf(n) * 100.0), "faster" if n > 0.0 else "slower"]])
		else:
			out.append([says[k][0], says[k][1] % roundi(n if k in ["hp", "breath"] else n * 100.0)])
	match id:
		"round": out.append(["map", "Shows a place that you have not seen"])
		"bath": out.append_array([["heart", "All your health"], ["hour", "A quarter more experience for half an hour"]])
		"lesson": out.append(["xp", "+60 experience"])
	if g.kind in ["food", "drink", "edge", "smoke", "pipe"]:
		out.append(["y5", "Lasts %d minutes" % roundi(Rules.LASTS * (2.0 if Game.has("m3") else 1.0) / 60.0)])
	if g.has("drunk"):
		out.append(["ale", "Goes to your head" if g.drunk < 0.7 else "Goes straight to your head"])
	if Rules.GOODS.has("pipe_" + id):
		out.append_array(effects("pipe_" + id))
	if g.has("wrath"):
		out.append(["winter", "+%d wrath at once" % int(g.wrath)])
	return out


func _good_page(side: Control, id: String, buying: bool) -> void:
	var g: Dictionary = Rules.GOODS[id]
	var gear: bool = g.kind in Rules.GEAR
	var kind: String = {"herb": "For the coals or the pipe", "leaf": "For the pipe", "pipe": "In the pipe", "smoke": "In his coat", "weapon": "Weapon", "body": "Armor for the body", "arms": "Armor for the arms", "food": "Food", "drink": "Drink", "edge": "For the blade", "now": "Works at once", "tool": "Yours for good", "service": "Here and now", "ammo": "For the crossbow", "meat": "Raw meat", "fish": "Fish", "pelt": "To sell", "trim": "For the tree at home"}[g.kind]
	if gear:
		for l: Label in [Look.para(g.name, 40, Look.GOLD, "caps"), Look.label(kind, 24, Look.DIM, "italic")]:
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			side.add_child(l)
		side.add_child(_axe_view(g.mesh, true) if g.kind == "weapon" else _worn_view(id))
		side.add_child(Look.para(g.text, 24, Look.DIM))
	else:
		_page(side, g.get("icon", id), kind, g.name, g.text.replace("{aim}", Look.said("aim")))
	side.add_child(Look.rule())
	if g.has("sells"):
		side.add_child(_noted("coins", "Fetches " + Rules.coins(Rules.fetches(id)), Look.BONE))
	for e: Array in effects(id):
		side.add_child(_noted(e[0], e[1], Look.BONE))
	if buying and not Game.owns(id):
		var full: bool = g.has("fill") and player != null and player.flasks >= player.full_flasks()
		var b := _add(side, "coins", "Your flasks are full" if full else ("Buy for %d coins" % Rules.asks(id) if Game.state.coins >= Rules.asks(id) else "Costs %d coins. You have %d" % [Rules.asks(id), Game.state.coins]), func() -> void: _buy(id), 28)
		b.disabled = full or Game.state.coins < Rules.asks(id) or id == "round" and Waysides.rumour(_here()).is_empty()
		if g.kind in ["food", "drink", "ammo", "herb", "leaf", "edge"] and Game.state.coins >= Rules.asks(id) * 5:
			_add(side, "coins", "Buy five for %d coins" % (Rules.asks(id) * 5), func() -> void: _buy(id, 5), 28)
		if _came[0] == id:
			side.add_child(_noted("done", _came[1], Look.BRASS))
		# What is missing can be had for silver, here and now
		var short := ceili(float(Rules.asks(id) - Game.state.coins) / Rules.pays())
		if short > 0:
			if Game.state.ore >= short:
				_add(side, "ore", "Sell %d silver ore for %d coins" % [short, short * Rules.pays()], func() -> void:
					Game.sell_ore(short)
					Sound.play("coins", -4.0)
					_again(), 28)
			else:
				side.add_child(_noted("coins", "Traders pay for silver ore, hides, meat and fish. The dead carry coins, and so do those who need help.", Look.DIM))
	if gear and Game.owns(id):
		var on: bool = Game.state[g.kind] == id
		if g.kind == "weapon":
			var b := _add(side, id, "In your hand" if on else "Take it in hand", func() -> void: _put_on(id), 28)
			b.disabled = on or _at_odds()
		else:
			_add(side, id, "Take it off" if on else "Put it on", func() -> void: _put_on(id), 28).disabled = _at_odds()
	elif Game.count(id) > 0 and not buying and Rules.GOODS.has("pipe_" + id):
		if Game.owns("pipe"):
			var stop := Game.too_drunk("pipe_" + id)
			_add(side, "pipe", "Not another puff now" if stop else "Smoke it", func() -> void:
				if player.smoke(id):
					close()
				else:
					Sound.play("deny", -8.0), 28).disabled = stop or player == null or _at_odds() or player.small or player.state != "move"
		else:
			side.add_child(_noted("pipe", "To smoke it, you need a pipe. The peddler in the square sells them.", Look.DIM))
	elif Game.count(id) > 0 and g.kind in ["meat", "fish", "pelt", "ammo", "trim", "herb", "leaf"]:
		if buying:
			side.add_child(_noted("inventory", "You carry %d" % Game.count(id), Look.DIM))
		elif g.has("cooks"):
			var warm: bool = story != null and story.main.wilds != null and story.main.wilds.by_fire()
			var b := _add(side, g.cooks, "Roast it over the fire" if warm else "Roast it where a bell has been rung", func() -> void:
				Game.cook(id)
				Sound.play("ignite", -10.0)
				_again(), 28)
			b.disabled = not warm or _at_odds()
	elif Game.count(id) > 0:
		if buying:
			side.add_child(_noted("inventory", "You carry %d" % Game.count(id), Look.DIM))
		var verb: String = {"food": "Drink it" if id in ["tea", "soup"] else "Eat it", "drink": "Drink it", "edge": "Sharpen the blade"}.get(g.kind, "Use it")
		var stop: bool = Game.too_drunk(id) and g.has("drunk")
		var b := _add(side, id, "You cannot take another drop" if stop else verb, func() -> void: _use(id), 28)
		b.disabled = stop or _at_odds() or player != null and player.small


## Nobody changes his coat or sits down to eat in the middle of a fight.
func _at_odds() -> bool:
	return player != null and player.fighting()


func _buy(id: String, n := 1) -> void:
	if not Game.buy(id):
		Sound.play("deny", -8.0)
		return
	for i in n - 1:
		Game.buy(id)
	Sound.play("coins", -4.0)
	if Rules.GOODS[id].kind in ["weapon", "body", "arms"]:
		story.moment("deed", null, [Rules.GOODS[id].name, "Yours for good", 3.0, Look.BRASS, id])
	if Rules.GOODS[id].kind == "service":
		_came = [id, _served(id)]
	if Rules.GOODS[id].has("fill") and player:
		player.consume(id)
	_again()


func _put_on(id: String) -> void:
	Game.wear(id)
	Sound.play("ui_move", -2.0)
	if player:
		player.refresh()
	_again()


func _use(id: String) -> void:
	if player and player.consume(id):
		Sound.play("drink" if Rules.GOODS[id].kind == "drink" else "ui_move", -2.0)
		_again()
	else:
		Sound.play("deny", -8.0)


# ---- Death and the end ----

## After several deaths in one place an easier road is offered, never forced.
func death(easier := false) -> void:
	_from_title = false
	_show("death", 0.0)
	create_tween().tween_property(_dim, "color:a", 0.88, 1.2)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	_root.add_child(Look.fill(v))
	var skull := Look.medal("difficulty", 150, Look.BONE, "great_red")
	skull.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(skull)
	v.add_child(Look.gap(10))
	var l := Look.label("The snow keeps you", 92, Look.BLOOD, "black")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	v.add_child(Look.ornament(620))
	var s := Look.label(Lore.DEATHS[randi() % Lore.DEATHS.size()], 27, Look.DIM, "italic")
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(s)
	v.add_child(Look.gap(30))
	var m: int = Game.state.mission
	if m < Saga.MISSIONS.size():
		var now: String = story.hud.objective_text() if story else ""
		for q: Array in [["%s   %s" % [Saga.MISSIONS[m][1], Saga.MISSIONS[m][0]], 30, Look.BRASS, "caps"], [now, 26, Look.BONE, "text"]]:
			if q[0] != "":
				var t := Look.label(q[0], q[1], q[2], q[3])
				t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				v.add_child(t)
	v.add_child(Look.gap(30))
	var ways := [["new", "Rise", func() -> void: retry.emit()], ["quit", "Quit to title", func() -> void: to_title.emit()]]
	if easier:
		var to: int = Game.settings.difficulty - 1
		ways.insert(1, ["heart", "Rise, on %s difficulty" % SETTINGS[1][3][to], func() -> void:
			Game.set_setting("difficulty", to)
			retry.emit()])
	for b: Array in ways:
		var c := CenterContainer.new()
		var x := Look.button(b[1], 34, true)
		x.custom_minimum_size.x = 340
		x.pressed.connect(b[2])
		c.add_child(x)
		v.add_child(c)
	_focus_first(v)


func credits(ended: bool) -> void:
	_show("credits", 0.94)
	get_tree().paused = false
	var clip := Control.new()
	clip.clip_contents = true
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(Look.fill(clip))
	clip.offset_bottom = -110
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	clip.add_child(v)
	for c: Array in Lore.CREDITS:
		var l := Look.para(c[1], c[2], {"t": Look.BONE, "h": Look.BRASS, "p": Look.DIM}[c[0]], {"t": "black", "h": "caps", "p": "text"}[c[0]])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
		if c[0] != "h":
			v.add_child(Look.gap(16))
	var out := CenterContainer.new()
	out.anchor_top = 1.0
	out.anchor_right = 1.0
	out.anchor_bottom = 1.0
	out.offset_top = -90
	out.offset_bottom = -26
	_root.add_child(out)
	var b := Look.button("Return to title", 30, true)
	b.pressed.connect(func() -> void: to_title.emit() if ended else title())
	out.add_child(b)
	b.grab_focus.call_deferred()
	v.custom_minimum_size.x = minf(1200.0, _root.size.x - 200.0)
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_instance_valid(v):
		return
	v.position.x = (clip.size.x - v.size.x) / 2.0
	v.position.y = clip.size.y * 0.55
	var t := v.create_tween()
	t.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	t.tween_property(v, "position:y", -maxf(v.size.y - clip.size.y * 0.7, 0.0), 34.0)
