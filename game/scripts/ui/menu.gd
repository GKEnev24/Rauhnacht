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


func _ready() -> void:
	layer = 10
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
	visible = false
	open = ""


func close() -> void:
	if open in ["", "title", "death", "credits"]:
		return
	hide_all()
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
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
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if what != "title":
		get_tree().paused = true


func _unhandled_input(e: InputEvent) -> void:
	if open == "":
		return
	if e.is_action_pressed("pause") or e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		match open:
			"settings":
				title() if _from_title else pause()
			"confirm":
				title()
			"title", "death", "credits":
				pass
			_:
				close()
	elif open == "journal":
		for i in TABS.size():
			if e.is_action_pressed(TABS[i].to_lower()):
				get_viewport().set_input_as_handled()
				close() if i == _tab or e is InputEventJoypadButton else journal(i)
				return
		if e is InputEventJoypadButton and e.pressed and e.button_index in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
			journal(posmod(_tab + (1 if e.button_index == JOY_BUTTON_RIGHT_SHOULDER else -1), TABS.size()))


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
	_shade_left()
	var v := _column(700)
	v.add_child(Look.label("Rauhnacht", 150, Look.BONE, "black"))
	v.add_child(Look.label("Kaltental, Christmas Eve 1648", 30, Look.BRASS, "caps"))
	v.add_child(Look.gap(56))
	if Game.has_save():
		_add(v, "Continue", func() -> void: start.emit(false))
	_add(v, "New game", func() -> void:
		if Game.has_save():
			_confirm()
		else:
			start.emit(true))
	_add(v, "Settings", func() -> void: settings())
	_add(v, "Credits", func() -> void: credits(false))
	_add(v, "Quit", func() -> void: Game.leave())
	_focus_first(v)


## Night behind a column of words on the left.
func _shade_left() -> void:
	var g := TextureRect.new()
	var gt := GradientTexture2D.new()
	gt.gradient = Gradient.new()
	gt.gradient.colors = PackedColorArray([Color(0, 0, 0, 0.88), Color(0, 0, 0, 0.0)])
	gt.fill_to = Vector2(0.72, 0)
	g.texture = gt
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(Look.fill(g))


func _add(v: Control, text: String, what: Callable, size := 34) -> Button:
	var b := Look.button(text, size)
	b.pressed.connect(what)
	v.add_child(b)
	return b


func _confirm() -> void:
	_show("confirm", 0.6)
	var v := _column(760)
	v.add_child(Look.label("Begin again?", 60, Look.BONE, "caps"))
	v.add_child(Look.para("Your saved journey will be replaced.", 28, Look.DIM))
	v.add_child(Look.gap(30))
	_add(v, "Keep my journey", func() -> void: title())
	_add(v, "Start over", func() -> void: start.emit(true))
	_focus_first(v)


# ---- Pause ----

func pause() -> void:
	_from_title = false
	_show("pause", 0.72)
	_shade_left()
	var v := _column(620)
	v.add_child(Look.label("Paused", 72, Look.BONE, "caps"))
	var m: int = Game.state.mission
	if m < Saga.MISSIONS.size():
		v.add_child(Look.label("%s   %s" % [Saga.MISSIONS[m][1], Saga.MISSIONS[m][0]], 28, Look.BRASS, "caps"))
		var now: String = story.hud.objective_text() if story else ""
		if now != "":
			v.add_child(Look.para(now, 25, Look.DIM))
	v.add_child(Look.gap(22))
	_add(v, "Resume", close)
	for i in TABS.size():
		_add(v, TABS[i], func() -> void: journal(i))
	_add(v, "Settings", func() -> void: settings())
	_add(v, "Reload checkpoint", func() -> void: retry.emit())
	_add(v, "Quit to title", func() -> void: to_title.emit())
	_focus_first(v)
	var c := _column(640, 1.0, -780.0)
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
	for k: Array in [["move", "Walk"], ["sprint", "Sprint"], ["light", "Light attack, execute a broken enemy"], ["heavy", "Heavy attack, hold to charge"], ["dodge", "Dodge"], ["parry", "Parry"], ["lock", "Lock on to an enemy"], ["heal", "Drink a flask"], ["interact", "Use, talk, rest"]] + books:
		var cap := Look.cap(Look.key(k[0]))
		cap.size_flags_horizontal = Control.SIZE_SHRINK_END
		g.add_child(cap)
		g.add_child(Look.label(k[1], 23))


# ---- Settings ----

## [heading], or [kind, words, key, choices or range, what it does]
const SETTINGS := [
	["Game"],
	["words", "Difficulty", "difficulty", ["Story", "Adventure", "Hard"], ["For the story. Enemies hit softly, wait longer and leave wide openings to parry.", "The way the game is meant to be played. Fights ask for attention, not for perfection.", "Enemies hit harder and press you in pairs. Parries and dodges must be exact."]],
	["words", "Subtitles", "subtitles", ["Off", "On"], "Shows what people say."],
	["words", "Camera shake", "shake", ["Off", "On"], "The picture trembles under heavy blows. Turn it off if it bothers you."],
	["share", "Camera speed", "sensitivity", [0.2, 3.0], "How fast the view follows the mouse or the right stick."],
	["words", "Invert camera height", "invert_y", ["Off", "On"], "Pushing up looks down, as in a cockpit."],
	["Picture"],
	["words", "Graphics", "quality", ["Low", "Medium", "High", "Ultra"], ["For older graphics cards. Short sight for trees and shadows.", "Fewer trees close by and simpler shadows.", "The best picture for its price. Start here.", "Everything at once, with the softest shadows and the smoothest edges. It asks much more of the graphics card."]],
	["words", "Frame limit", "fps", ["30", "60", "120", "None"], "The most pictures the game draws in a second. A lower limit keeps the graphics card cooler and quieter."],
	["words", "Full screen", "fullscreen", ["Off", "On"], "Off puts the game in a window."],
	["words", "Vertical sync", "vsync", ["Off", "On"], "Stops the picture from tearing when the view turns."],
	["Sound"],
	["share", "Master volume", "master", [0.0, 1.0], "Everything you hear."],
	["share", "Music", "music", [0.0, 1.0], "Strings, bells and drums."],
	["share", "Effects", "sfx", [0.0, 1.0], "Steps, steel, wind and fire."],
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
	v.add_child(Look.label("Settings", 64, Look.BONE, "caps"))
	var about := Look.panel(30)
	about.custom_minimum_size = Vector2(440, 300)
	about.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(about)
	var side := VBoxContainer.new()
	side.add_theme_constant_override("separation", 10)
	about.add_child(side)
	var name_ := Look.para("", 36, Look.BONE, "caps")
	var words := Look.para("", 26, Look.DIM)
	side.add_child(name_)
	side.add_child(Look.rule())
	side.add_child(words)
	for q: Array in SETTINGS:
		if q.size() == 1:
			v.add_child(Look.gap(14))
			v.add_child(Look.label(q[0], 25, Look.BRASS, "caps"))
			v.add_child(Look.rule())
			continue
		var k: String = q[2]
		var on_off: bool = Game.settings[k] is bool
		var d := Dial.words(q[1], q[3], int(Game.settings[k])) if q[0] == "words" else Dial.share(q[1], q[3][0], q[3][1], Game.settings[k])
		var tell := func() -> void:
			name_.text = q[1]
			words.text = q[4][d.value] if q[4] is Array else q[4]
		d.focus_entered.connect(tell)
		d.changed.connect(func(to: Variant) -> void:
			Game.set_setting(k, bool(to) if on_off else to)
			tell.call())
		v.add_child(d)
	v.add_child(Look.gap(16))
	_add(v, "Back", func() -> void: title() if _from_title else pause()).focus_entered.connect(func() -> void:
		name_.text = "Back"
		words.text = "Everything you change here is kept at once.")
	_focus_first(v)


# ---- Journal ----

func journal(tab := 0) -> void:
	_from_title = false
	_tab = tab
	_show("journal", 0.93)
	var m := MarginContainer.new()
	for s: String in ["left", "right"]:
		m.add_theme_constant_override("margin_" + s, 110)
	m.add_theme_constant_override("margin_top", 48)
	m.add_theme_constant_override("margin_bottom", 44)
	_root.add_child(Look.fill(m))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	m.add_child(v)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	for i in TABS.size():
		var b := Look.button(TABS[i], 34, true)
		if i == tab:
			for st: String in ["font_color", "font_focus_color", "font_hover_color"]:
				b.add_theme_color_override(st, Look.BRASS)
			b.draw.connect(func() -> void: Look.diamond(b, Vector2(b.size.x / 2, b.size.y + 14), 7.0, Look.BRASS))
		b.pressed.connect(func() -> void: journal(i))
		if not Game.gamepad:
			top.add_child(Look.cap(Look.key(TABS[i].to_lower()), 17))
		top.add_child(b)
		top.add_child(Look.wide(14))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)
	for q: Array in [["Level", Game.state.level, Look.BONE], ["Skill points", Game.state.points, Look.BRASS if Game.state.points > 0 else Look.BONE], ["Silver ore", Game.state.ore, Look.FROST]]:
		top.add_child(Look.wide(16))
		top.add_child(Look.label(q[0], 22, Look.DIM))
		top.add_child(Look.label(str(q[1]), 32, q[2], "text", 600))
	v.add_child(top)
	v.add_child(Look.rule())
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 40)
	v.add_child(body)
	match tab:
		0: _map(body)
		1: _skills(body)
		2: _quests(body)
		3: _inventory(body)
	v.add_child(Look.rule())
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 34)
	if Game.gamepad:
		foot.add_child(Look.hint("parry", "", 21))
		foot.add_child(Look.hint("light", "Turn the page", 21))
	foot.add_child(Look.hint("pause", "Back to the game", 21))
	var push := Control.new()
	push.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(push)
	var back := _add(foot, "Leave", close, 28)
	v.add_child(foot)
	if tab == 0:
		back.grab_focus.call_deferred()


func _side(body: HBoxContainer) -> VBoxContainer:
	var p := Look.panel(28)
	p.custom_minimum_size.x = 460
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)
	body.add_child(p)
	return v


func _skills(body: HBoxContainer) -> void:
	var tree := HBoxContainer.new()
	tree.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tree.add_theme_constant_override("separation", 26)
	body.add_child(tree)
	var side := _side(body)
	var first: Button = null
	for br: Array in [["Blade", "b"], ["Winter", "w"], ["Blood", "r"]]:
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 0)
		var head := Look.label(br[0], 32, Look.BRASS, "caps")
		head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(head)
		col.add_child(Look.gap(8))
		for i in range(1, 7):
			var id: String = br[1] + str(i)
			var own := Game.has(id)
			var can: bool = not own and (i == 1 or Game.has(br[1] + str(i - 1)))
			if i > 1:
				var c := CenterContainer.new()
				var ln := ColorRect.new()
				ln.color = Look.BRASS if own else Color(Look.FAINT, 0.5)
				ln.custom_minimum_size = Vector2(2, 16)
				c.add_child(ln)
				col.add_child(c)
			var b := Look.button("", 27)
			b.custom_minimum_size.y = 100
			var st := Look.box(Color(Look.BRASS, 0.17) if own else Color(0.03, 0.032, 0.038, 0.72 if can else 0.45), 0, Look.BRASS if own else (Color(Look.BONE, 0.55) if can else Color(Look.FAINT, 0.35)))
			b.add_theme_stylebox_override("normal", st)
			var lit := st.duplicate() as StyleBoxFlat
			lit.bg_color = Color(Look.BLOOD, 0.30)
			lit.border_color = Look.BONE
			lit.set_border_width_all(2)
			for s: String in ["hover", "focus", "pressed", "hover_pressed"]:
				b.add_theme_stylebox_override(s, lit)
			var inner := VBoxContainer.new()
			inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
			inner.alignment = BoxContainer.ALIGNMENT_CENTER
			inner.add_theme_constant_override("separation", -2)
			b.add_child(Look.fill(inner))
			inner.offset_left = 50
			inner.offset_right = -14
			inner.add_child(Look.label(Rules.SKILLS[id][1], 27, Look.BONE if own or can else Look.FAINT, "caps"))
			var says := Look.para(Rules.SKILLS[id][2], 20, Look.DIM if own or can else Look.FAINT)
			says.add_theme_constant_override("line_spacing", -4)
			inner.add_child(says)
			b.draw.connect(func() -> void:
				var at := Vector2(26, b.size.y / 2)
				Look.diamond(b, at, 10.0, Look.BRASS if own or can else Look.FAINT)
				if not own:
					Look.diamond(b, at, 7.5, Look.INK))
			b.focus_entered.connect(func() -> void: _skill_side(side, id, own, can))
			b.pressed.connect(func() -> void: _learn(id, can))
			col.add_child(b)
			if first == null or can and not first.has_meta("can"):
				first = b
				if can:
					b.set_meta("can", true)
		tree.add_child(col)
	first.grab_focus.call_deferred()


func _skill_side(side: VBoxContainer, id: String, own: bool, can: bool) -> void:
	for c in side.get_children():
		side.remove_child(c)
		c.queue_free()
	var s: Array = Rules.SKILLS[id]
	side.add_child(Look.label(s[0], 22, Look.BRASS, "caps"))
	side.add_child(Look.para(s[1], 42, Look.BONE, "caps"))
	side.add_child(Look.para(s[2], 28))
	side.add_child(Look.gap(12))
	if own:
		side.add_child(Look.para("Learned", 24, Look.BRASS))
	elif not can:
		side.add_child(Look.para("Learn the skill above it first.", 24, Look.DIM, "italic"))
	elif Game.state.points < 1:
		side.add_child(Look.para("You need a skill point. Fight, find and finish things to earn experience.", 24, Look.DIM, "italic"))
	else:
		side.add_child(Look.hint("light", "Learn for one skill point", 23))
	side.add_child(Look.gap(10))
	side.add_child(Look.label("Next level", 22, Look.BRASS, "caps"))
	var bar := Control.new()
	bar.custom_minimum_size.y = 8
	bar.draw.connect(func() -> void:
		bar.draw_rect(Rect2(Vector2.ZERO, bar.size), Color(Look.BONE, 0.14))
		bar.draw_rect(Rect2(0, 0, bar.size.x * clampf(Game.state.xp / float(Game.xp_needed()), 0, 1), bar.size.y), Look.BRASS))
	side.add_child(bar)
	side.add_child(Look.para("%d of %d experience" % [Game.state.xp, Game.xp_needed()], 22, Look.DIM))


func _learn(id: String, can: bool) -> void:
	if can and Game.state.points > 0:
		Game.state.points -= 1
		Game.state.skills.append(id)
		Sound.play("level", -4.0)
		if player:
			player.refresh()
		journal(1)
	else:
		Sound.play("deny", -8.0)


## The axe itself, turned slowly in its own small studio.
func _axe_view(mesh: String, known: bool) -> Control:
	var c := SubViewportContainer.new()
	c.custom_minimum_size = Vector2(540, 190)
	c.stretch = true
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	c.add_child(vp)
	var e := WorldEnvironment.new()
	e.environment = Environment.new()
	e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.environment.ambient_light_color = Color("8090b0") if known else Color.BLACK
	e.environment.ambient_light_energy = 0.7
	e.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	vp.add_child(e)
	var w := Mats.weapon(mesh)
	w.position = Vector3(-0.02, 0, 0)
	w.rotation = Vector3(0, 0, -PI / 2)
	vp.add_child(w)
	w.rotate_x(PI / 2)
	if known:
		for l: Array in [[Vector3(-0.6, -0.7, -1), Color("ffd9b0"), 2.4], [Vector3(0.8, -0.2, -0.6), Color("9cc4ff"), 1.6]]:
			var d := DirectionalLight3D.new()
			d.light_color = l[1]
			d.light_energy = l[2]
			vp.add_child(d)
			d.basis = Basis.looking_at(l[0])
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 0.62
	cam.position = Vector3(0.06, 0, 2)
	vp.add_child(cam)
	return c


func _map(body: HBoxContainer) -> void:
	var holder := AspectRatioContainer.new()
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(holder)
	var pic := TextureRect.new()
	pic.texture = load("res://assets/land/map.jpg")
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_SCALE
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	pic.material = Mats.shader("map")
	holder.add_child(pic)
	var side := _side(body)
	var over := Control.new()
	over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.add_child(Look.fill(over))
	# The bell the pointer rests on in the list
	var chosen := [-1]
	var ink := Color(0.15, 0.09, 0.05)
	var paper := Color(0.84, 0.76, 0.60, 0.85)
	var at := func(x: float, z: float) -> Vector2: return Vector2((x + 768.0) / 1536.0, (z + 768.0) / 1536.0) * over.size
	over.draw.connect(func() -> void:
		var f := Look.font("caps")
		for q: float in [10.0, 16.0]:
			over.draw_rect(Rect2(Vector2.ZERO, over.size).grow(-q), Color(ink, 0.55), false, 1.5)
		# A rose for the four winds
		var c := over.size * Vector2(0.90, 0.885)
		over.draw_arc(c, 30, 0, TAU, 48, Color(ink, 0.7), 1.5, true)
		for i in 8:
			var d := Vector2.UP.rotated(i * TAU / 8)
			var n := d.orthogonal()
			var long := 44.0 if i % 2 == 0 else 24.0
			over.draw_colored_polygon(PackedVector2Array([c + d * long, c + n * 6, c]), ink)
			over.draw_colored_polygon(PackedVector2Array([c + d * long, c, c - n * 6]), paper)
		over.draw_string(f, c + Vector2(-20, -48), "N", HORIZONTAL_ALIGNMENT_CENTER, 40, 24, ink)
		var dia := func(p: Vector2, r: float, c: Color) -> void:
			Look.diamond(over, p, r + 4.0, ink)
			over.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0)]), c)
		for i in valley.land.camps.size():
			var q: Array = valley.land.camps[i]
			dia.call(at.call(q[1], q[3]), 6.0, Color("a08a68") if i in Game.state.camps else Color("c9432a"))
		for i in valley.land.shrines.size():
			var q: Array = valley.land.shrines[i]
			if i in Game.state.shrines:
				var p: Vector2 = at.call(q[1], q[3])
				dia.call(p, 8.0, Color("e8b45e"))
				if chosen[0] == i:
					over.draw_arc(p, 20, 0, TAU, 40, Look.BLOOD, 3.0, true)
				var w := f.get_string_size(q[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
				p.x = clampf(p.x, w / 2 + 8, over.size.x - w / 2 - 8)
				over.draw_string_outline(f, p + Vector2(-w / 2, 31), q[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 7, paper)
				over.draw_string(f, p + Vector2(-w / 2, 31), q[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, ink)
		var g: Vector3 = get_tree().get_first_node_in_group("director").goal_on_map()
		if g != Vector3.INF:
			dia.call(at.call(g.x, g.z), 9.0, Look.BLOOD)
		if player and player.global_position.y > -50.0:
			var p: Vector2 = at.call(player.global_position.x, player.global_position.z)
			var d := Vector2(sin(player.facing), cos(player.facing))
			var n := Vector2(-d.y, d.x)
			for q: Array in [[1.45, ink], [1.0, Color.WHITE]]:
				var z: float = q[0]
				over.draw_colored_polygon(PackedVector2Array([p + d * 16 * z, p - d * 10 * z + n * 10 * z, p - d * 5 * z, p - d * 10 * z - n * 10 * z]), q[1]))
	side.add_child(Look.label("Kaltental", 42, Look.BONE, "caps"))
	for k: Array in [[Color.WHITE, "You"], [Look.BLOOD, "Where the story leads"], [Color("e8b45e"), "Bell shrine"], [Color("c9432a"), "Percht camp"], [Color("a08a68"), "Camp you have cleared"]]:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		var dot := Control.new()
		dot.draw.connect(func() -> void: Look.diamond(dot, dot.size / 2, 8.0, k[0]))
		dot.custom_minimum_size = Vector2(16, 16)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(dot)
		h.add_child(Look.label(k[1], 22, Look.DIM))
		side.add_child(h)
	side.add_child(Look.gap(8))
	side.add_child(Look.rule())
	side.add_child(Look.label("Travel by bell", 28, Look.BRASS, "caps"))
	if valley.land.shrines.size() > 0 and Game.state.shrines.is_empty():
		side.add_child(Look.para("Rest at a bell shrine, and you can come back to it from anywhere.", 24, Look.DIM, "italic"))
	elif not _may_travel():
		side.add_child(Look.para("Not now. Finish what is in front of you.", 24, Look.DIM, "italic"))
	else:
		for i in valley.land.shrines.size():
			if i in Game.state.shrines:
				var b := _add(side, valley.land.shrines[i][0], func() -> void:
					close()
					travel.emit(i), 25)
				b.focus_entered.connect(func() -> void:
					chosen[0] = i
					over.queue_redraw())
				b.focus_exited.connect(func() -> void:
					chosen[0] = -1
					over.queue_redraw())


func _may_travel() -> bool:
	return story and story.inside == "" and not story.busy and not story.chasing and not story.quiet and not Game.flag("no_rest") and player and not player.fighting()


# ---- Quests and inventory: a list on the left, the chosen entry on the right ----

## rows: ["title"] is a heading; [id, words, note, colour, fill] is an entry. fill draws its page.
func _book(body: HBoxContainer, page: String, rows: Array) -> void:
	var sc := ScrollContainer.new()
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.follow_focus = true
	body.add_child(sc)
	Look.scroll(sc)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 2)
	sc.add_child(list)
	var side := _side(body)
	side.get_parent().custom_minimum_size.x = 640
	var first: Button = null
	for q: Array in rows:
		if q.size() == 1:
			list.add_child(Look.gap(10))
			list.add_child(Look.label(q[0], 24, Look.BRASS, "caps"))
			continue
		var b := Look.button(q[1], 28)
		b.add_theme_color_override("font_color", q[3])
		var n := Look.label(q[2], 23, Look.DIM)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		b.add_child(n)
		n.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
		n.offset_left = -170
		n.offset_right = -22
		list.add_child(b)
		b.focus_entered.connect(func() -> void:
			_entry[page] = q[0]
			for c in side.get_children():
				side.remove_child(c)
				c.queue_free()
			(q[4] as Callable).call(side))
		if first == null or _entry.get(page, "") == q[0]:
			first = b
	if first:
		first.grab_focus.call_deferred()


func _page(side: Control, kind: String, title_: String, words: String) -> void:
	side.add_child(Look.label(kind, 22, Look.BRASS, "caps"))
	side.add_child(Look.para(title_, 42, Look.BONE, "caps"))
	side.add_child(Look.rule())
	side.add_child(Look.para(words, 27))


func _quests(body: HBoxContainer) -> void:
	var m: int = Game.state.mission
	var rows := [["Now"]]
	if m < Saga.MISSIONS.size():
		rows.append(["m%d" % m, Saga.MISSIONS[m][0], Saga.MISSIONS[m][1], Look.BONE, func(s: Control) -> void:
			_page(s, "Main story", Saga.MISSIONS[m][0], Lore.QUESTS[m][0])
			var now: String = story.hud.objective_text() if story else ""
			if now != "":
				s.add_child(Look.gap(6))
				s.add_child(Look.label("Next", 22, Look.BRASS, "caps"))
				s.add_child(Look.para(now, 27, Look.BONE))])
	if m >= 1:
		rows.append(["In the valley"])
		var land := valley.land
		rows.append(["camps", "Percht camps", "%d of %d" % [Game.state.camps.size(), land.camps.size()], Look.BONE, func(s: Control) -> void:
			_page(s, "Side quest", "Percht camps", "Drive the masked ones out of their camps and open what they have hoarded. Every camp gives silver and experience.")
			for i in land.camps.size():
				s.add_child(_tally(land.camps[i][0], i in Game.state.camps))])
		rows.append(["names", "Lost names", "%d of %d" % [Game.state.names.size(), Lore.NAMES.size()], Look.BONE, func(s: Control) -> void:
			_page(s, "Side quest", "Lost names", "Every child taken since the famine left something behind in the snow, with a small blue flame beside it. Someone should say their names aloud.")])
		if Game.flag("board"):
			rows.append(["hunts", "Ottilie's board", "%d of %d" % [Game.state.hunts.size(), Wilds.HUNTS.size()], Look.BONE, func(s: Control) -> void:
				_page(s, "Side quest", "Ottilie's board", "The ones who have been out there longest have names now. Each is worth a skill point and silver.")
				for i in Wilds.HUNTS.size():
					s.add_child(_tally(Rules.foe(Wilds.HUNTS[i][0]).name, i in Game.state.hunts))])
		rows.append(["bells", "Bell shrines", "%d of %d" % [Game.state.shrines.size(), land.shrines.size()], Look.BONE, func(s: Control) -> void:
			_page(s, "Side quest", "Bell shrines", "Rest at each of the eight small bells. They fill your flasks, and you can travel between them on the map.")
			for i in land.shrines.size():
				s.add_child(_tally(land.shrines[i][0], i in Game.state.shrines))])
	if m > 0:
		rows.append(["Behind you"])
		for i in range(mini(m, Saga.MISSIONS.size()) - 1, -1, -1):
			rows.append(["m%d" % i, Saga.MISSIONS[i][0], "Done", Look.DIM, func(s: Control) -> void:
				_page(s, "Finished", Saga.MISSIONS[i][0], Lore.QUESTS[i][1])])
	_book(body, "quests", rows)


func _tally(words: String, done: bool) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	var mark := Control.new()
	mark.custom_minimum_size = Vector2(18, 18)
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mark.draw.connect(func() -> void:
		Look.diamond(mark, mark.size / 2, 8.0, Look.BRASS)
		if not done:
			Look.diamond(mark, mark.size / 2, 5.5, Look.INK))
	h.add_child(mark)
	h.add_child(Look.label(words, 25, Look.DIM if done else Look.BONE))
	return h


func _inventory(body: HBoxContainer) -> void:
	var rows := [["Carried"]]
	var a: Dictionary = Rules.AXES[Game.state.axe - 1]
	rows.append(["axe", a.name, "Axe", Look.BONE, _axe_page])
	rows.append(["flasks", "Flasks", "%d of %d" % [player.flasks if player else Game.state.flasks, Game.state.flasks + (1 if Game.has("r3") else 0)], Look.BONE, func(s: Control) -> void:
		_page(s, "Healing", "Flasks", "Hanne's draught. One swallow closes more than half your wounds. Any bell shrine fills them again, and Hanne will sell you more for silver.")
		s.add_child(Look.hint("heal", "Drink", 23))])
	rows.append(["ore", "Silver ore", str(Game.state.ore), Look.BONE, func(s: Control) -> void:
		_page(s, "Material", "Silver ore", "They do not like silver. It goes into the axe, or to Hanne for another flask. Look for it in camps, in chests, and where the rock shines blue beside the old roads.")])
	if not Game.state.abilities.is_empty():
		rows.append(["Powers"])
		for i in Rules.ABILITY_ORDER.size():
			var id: String = Rules.ABILITY_ORDER[i]
			if id in Game.state.abilities:
				var ab: Dictionary = Rules.ABILITIES[id]
				rows.append([id, ab.name, "%d wrath" % int(Rules.cost(id)), Look.BONE, func(s: Control) -> void:
					_page(s, "Power", ab.name, ab.text + " Wrath fills as you fight.")
					s.add_child(Look.hint("ability_%d" % (i + 1), "Use", 23))])
	var kept := Lore.KEEPSAKES.filter(func(k: Array) -> bool: return Game.state.mission >= k[0])
	if not kept.is_empty():
		rows.append(["Keepsakes"])
		for k: Array in kept:
			rows.append([k[1], k[1], "", Look.BONE, func(s: Control) -> void: _page(s, "Keepsake", k[1], k[2])])
	if not Game.state.names.is_empty():
		rows.append(["Lost names"])
		for i: int in Game.state.names:
			var n: Array = Lore.NAMES[i]
			rows.append(["n%d" % i, n[0], "", Look.BONE, func(s: Control) -> void: _page(s, "Lost name", n[0], n[1])])
	_book(body, "inventory", rows)


func _axe_page(side: Control) -> void:
	var a: Dictionary = Rules.AXES[Game.state.axe - 1]
	_page(side, "Weapon, %d damage" % int(a.dmg), a.name, a.text)
	side.add_child(_axe_view(a.mesh, true))
	if Game.state.axe >= 5:
		side.add_child(Look.para("There is nothing left to teach it.", 25, Look.DIM, "italic"))
		return
	var b: Dictionary = Rules.AXES[Game.state.axe]
	side.add_child(Look.rule())
	side.add_child(Look.label("Next: %s, %d damage" % [b.name, int(b.dmg)], 28, Look.BRASS, "caps"))
	side.add_child(Look.para(b.text, 23, Look.DIM))
	var u := _add(side, "Work in %d silver ore. You have %d" % [int(b.ore), int(Game.state.ore)], func() -> void:
		if Game.forge():
			Sound.play("forge", 0.0)
			if player:
				player.refresh()
			journal(3), 26)
	u.disabled = Game.state.ore < b.ore or Game.state.mission < 1 or player != null and player.fighting()


# ---- Death and the end ----

func death() -> void:
	_from_title = false
	_show("death", 0.0)
	create_tween().tween_property(_dim, "color:a", 0.88, 1.2)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	_root.add_child(Look.fill(v))
	var l := Look.label("The snow keeps you", 92, Look.BLOOD, "black")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	v.add_child(Look.ornament(620))
	var s := Look.label(Lore.DEATHS[randi() % Lore.DEATHS.size()], 27, Look.DIM, "italic")
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(s)
	v.add_child(Look.gap(40))
	for b: Array in [["Rise", func() -> void: retry.emit()], ["Quit to title", func() -> void: to_title.emit()]]:
		var c := CenterContainer.new()
		var x := Look.button(b[0], 34, true)
		x.custom_minimum_size.x = 340
		x.pressed.connect(b[1])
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
