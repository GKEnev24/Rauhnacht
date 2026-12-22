class_name Menu
extends CanvasLayer
## Title, pause, journal (skills, axe, map, names), settings, death and credits. Opening one pauses the game.

signal start(fresh: bool)
signal travel(shrine: int)
signal retry
signal to_title
signal closed

var valley: Valley
var player: Player
## Where a journal page was opened: "" anywhere, "shrine" or "smith" allow more.
var place := ""
var open := ""
var _root := Control.new()
var _dim := ColorRect.new()
var _tabs := ["Skills", "Axe", "Map", "Names"]
var _tab := 0


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_dim.color = Color(0.01, 0.012, 0.016, 0.86)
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
	open = what
	_dim.color.a = dim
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
		if e.is_action_pressed("journal") or e.is_action_pressed("map"):
			get_viewport().set_input_as_handled()
			close()
		elif e is InputEventJoypadButton and e.pressed and e.button_index in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
			journal(posmod(_tab + (1 if e.button_index == JOY_BUTTON_RIGHT_SHOULDER else -1), 4), place)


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
	var g := TextureRect.new()
	var gt := GradientTexture2D.new()
	gt.gradient = Gradient.new()
	gt.gradient.colors = PackedColorArray([Color(0, 0, 0, 0.88), Color(0, 0, 0, 0.0)])
	gt.fill_to = Vector2(0.72, 0)
	g.texture = gt
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(Look.fill(g))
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
	_add(v, "Quit", func() -> void: get_tree().quit())
	_focus_first(v)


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
	var v := _column(560)
	v.add_child(Look.label("Paused", 72, Look.BONE, "caps"))
	v.add_child(Look.gap(24))
	_add(v, "Resume", close)
	_add(v, "Skills and axe", func() -> void: journal(0))
	_add(v, "Map", func() -> void: journal(2))
	_add(v, "Settings", func() -> void: settings())
	_add(v, "Reload checkpoint", func() -> void: retry.emit())
	_add(v, "Quit to title", func() -> void: to_title.emit())
	_focus_first(v)
	var c := _column(620, 1.0, -760.0)
	c.add_child(Look.label("Controls", 34, Look.BRASS, "caps"))
	c.add_child(Look.gap(8))
	for k: Array in [["move", "Walk"], ["sprint", "Sprint"], ["light", "Light attack, execute a broken enemy"], ["heavy", "Heavy attack, hold to charge"], ["dodge", "Dodge"], ["parry", "Parry"], ["lock", "Lock on to an enemy"], ["heal", "Drink a flask"], ["interact", "Use, talk, rest"], ["journal", "Skills, axe, names"], ["map", "Map"]]:
		c.add_child(Look.hint(k[0], k[1], 22))


# ---- Settings ----

func settings(keep := "") -> void:
	_show("settings", 0.9 if not _from_title else 0.78)
	var v := _column(900, 0.5, -450.0)
	v.add_child(Look.label("Settings", 64, Look.BONE, "caps"))
	v.add_child(Look.gap(16))
	_pick(v, "Difficulty", "difficulty", ["Story", "Hard", "Merciless"], keep)
	_pick(v, "Graphics", "quality", ["Low", "Medium", "High", "Ultra"], keep)
	_tick(v, "Full screen", "fullscreen")
	_tick(v, "Vertical sync", "vsync")
	_slide(v, "Master volume", "master", 0.0, 1.0)
	_slide(v, "Music", "music", 0.0, 1.0)
	_slide(v, "Effects", "sfx", 0.0, 1.0)
	_slide(v, "Voices", "voice", 0.0, 1.0)
	_slide(v, "Camera speed", "sensitivity", 0.2, 3.0)
	_tick(v, "Invert camera height", "invert_y")
	_tick(v, "Subtitles", "subtitles")
	_tick(v, "Camera shake", "shake")
	v.add_child(Look.gap(14))
	_add(v, "Back", func() -> void: title() if _from_title else pause())
	if keep == "":
		_focus_first(v)


func _row(v: Control, words: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.custom_minimum_size.y = 46
	var l := Look.label(words, 26, Look.BONE)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	v.add_child(h)
	return h


func _change(k: String, val: Variant) -> void:
	Game.set_setting(k, val)


func _pick(v: Control, words: String, k: String, names: Array, keep: String) -> void:
	var h := _row(v, words)
	for i in names.size():
		var b := Look.button(names[i], 23, true)
		b.modulate = Color.WHITE if Game.settings[k] == i else Color(1, 1, 1, 0.5)
		if Game.settings[k] == i:
			b.add_theme_color_override("font_color", Look.BRASS)
			b.add_theme_color_override("font_focus_color", Look.BRASS)
		b.pressed.connect(func() -> void:
			_change(k, i)
			settings(k))
		h.add_child(b)
		if keep == k and Game.settings[k] == i:
			b.grab_focus.call_deferred()


func _tick(v: Control, words: String, k: String) -> void:
	var h := _row(v, words)
	var b := Look.button("On" if Game.settings[k] else "Off", 23, true)
	b.custom_minimum_size.x = 100
	b.pressed.connect(func() -> void:
		_change(k, not Game.settings[k])
		b.text = "On" if Game.settings[k] else "Off")
	h.add_child(b)


func _slide(v: Control, words: String, k: String, lo: float, hi: float) -> void:
	var h := _row(v, words)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = 0.05
	s.value = Game.settings[k]
	s.custom_minimum_size = Vector2(330, 30)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var groove := Look.box(Color(1, 1, 1, 0.12), 0, Color(0, 0, 0, 0))
	groove.content_margin_top = 2
	groove.content_margin_bottom = 2
	var done := Look.box(Look.BLOOD, 0, Color(0, 0, 0, 0))
	done.content_margin_top = 2
	done.content_margin_bottom = 2
	s.add_theme_stylebox_override("slider", groove)
	s.add_theme_stylebox_override("grabber_area", done)
	s.add_theme_stylebox_override("grabber_area_highlight", done)
	var n := Look.label("", 23, Look.DIM)
	n.custom_minimum_size.x = 74
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var show_value := func(x: float) -> void: n.text = "%d%%" % roundi(x * 100)
	show_value.call(s.value)
	s.value_changed.connect(func(x: float) -> void:
		_change(k, x)
		show_value.call(x))
	h.add_child(s)
	h.add_child(n)


# ---- Journal ----

func journal(tab := 0, where := "") -> void:
	_tab = tab
	place = where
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
	for i in 4:
		var b := Look.button(_tabs[i], 34, true)
		if i == tab:
			b.add_theme_color_override("font_color", Look.BRASS)
			b.add_theme_color_override("font_focus_color", Look.BRASS)
		b.pressed.connect(func() -> void: journal(i, place))
		top.add_child(b)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)
	top.add_child(Look.label("Level %d     %d skill points     %d silver ore" % [Game.state.level, Game.state.points, Game.state.ore], 24, Look.DIM))
	v.add_child(top)
	v.add_child(Look.rule())
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 40)
	v.add_child(body)
	match tab:
		0: _skills(body)
		1: _axe(body)
		2: _map(body)
		3: _names(body)
	v.add_child(Look.rule())
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_END
	var back := _add(foot, "Leave", close, 28)
	v.add_child(foot)
	if tab in [0, 1]:
		pass
	else:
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
				ln.custom_minimum_size = Vector2(2, 30)
				c.add_child(ln)
				col.add_child(c)
			var b := Look.button(Rules.SKILLS[id][1], 27, true)
			var st := Look.box(Color(Look.BRASS, 0.20) if own else Color(1, 1, 1, 0.035), 20, Look.BRASS if own else (Color(Look.BONE, 0.5) if can else Color(Look.FAINT, 0.35)))
			b.add_theme_stylebox_override("normal", st)
			b.add_theme_color_override("font_color", Look.BONE if own or can else Look.FAINT)
			var lit := st.duplicate() as StyleBoxFlat
			lit.border_color = Look.BLOOD
			lit.set_border_width_all(2)
			for s: String in ["hover", "focus", "pressed", "hover_pressed"]:
				b.add_theme_stylebox_override(s, lit)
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
	side.add_child(Look.para("Next level: %d of %d" % [Game.state.xp, Game.xp_needed()], 21, Look.FAINT))


func _learn(id: String, can: bool) -> void:
	if can and Game.state.points > 0:
		Game.state.points -= 1
		Game.state.skills.append(id)
		Sound.play("level", -4.0)
		if player:
			player.refresh()
		journal(0, place)
	else:
		Sound.play("deny", -8.0)


func _axe(body: HBoxContainer) -> void:
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 12)
	body.add_child(list)
	for i in 5:
		var a: Dictionary = Rules.AXES[i]
		var now: bool = Game.state.axe == i + 1
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", Look.box(Color(Look.BRASS, 0.16) if now else Color(1, 1, 1, 0.03), 18, Look.BRASS if now else Color(Look.FAINT, 0.35)))
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 26)
		h.add_child(_axe_view(a.mesh, Game.state.axe > i))
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_theme_constant_override("separation", 0)
		v.add_child(Look.label(a.name if Game.state.axe >= i else "Not yet forged", 31, Look.BONE if Game.state.axe > i else Look.DIM, "caps"))
		v.add_child(Look.para(a.text if Game.state.axe >= i else "Work the axe up to this step.", 22, Look.DIM))
		h.add_child(v)
		var d := Look.label("%d damage" % int(a.dmg), 23, Look.BONE if now else Look.DIM)
		d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(d)
		p.add_child(h)
		list.add_child(p)
	var side := _side(body)
	side.add_child(Look.label("The axe", 22, Look.BRASS, "caps"))
	side.add_child(Look.para(Rules.AXES[Game.state.axe - 1].name, 42, Look.BONE, "caps"))
	if Game.state.axe >= 5:
		side.add_child(Look.para("There is nothing left to teach it.", 26))
	else:
		var need: int = Rules.AXES[Game.state.axe].ore
		side.add_child(Look.para("The next step needs %d silver ore. You carry %d." % [need, Game.state.ore], 26))
		side.add_child(Look.gap(10))
		if place in ["shrine", "smith"]:
			var b := _add(side, "Forge the next step", func() -> void: _forge(need), 28)
			b.disabled = Game.state.ore < need
			if not b.disabled:
				b.grab_focus.call_deferred()
		else:
			side.add_child(Look.para("Take the ore to Korbinian's smithy, or work at the stone of any bell shrine.", 24, Look.DIM, "italic"))
	if Game.state.axe >= 5 or place == "" or Game.state.ore < Rules.AXES[mini(Game.state.axe, 4)].ore:
		_focus_first(_root)


func _forge(need: int) -> void:
	if Game.state.ore < need:
		return
	Game.state.ore -= need
	Game.state.axe += 1
	Sound.play("forge", 0.0)
	if player:
		player.refresh()
	journal(1, place)


## The axe itself, turned slowly in its own small studio.
func _axe_view(mesh: String, known: bool) -> Control:
	var c := SubViewportContainer.new()
	c.custom_minimum_size = Vector2(230, 112)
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
	w.rotation = Vector3(0, 0.45, -PI / 2)
	w.position = Vector3(-0.02, 0, 0)
	w.rotation = Vector3(PI / 2 * 0.0, 0, -PI / 2)
	vp.add_child(w)
	var pivot := w
	pivot.rotate_x(PI / 2)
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
	holder.add_child(pic)
	var side := _side(body)
	var over := Control.new()
	over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.add_child(Look.fill(over))
	var at := func(x: float, z: float) -> Vector2: return Vector2((x + 768.0) / 1536.0, (z + 768.0) / 1536.0) * over.size
	over.draw.connect(func() -> void:
		var f := Look.font("caps")
		over.draw_rect(Rect2(Vector2.ZERO, over.size), Color(0.78, 0.6, 0.33, 0.35), false, 1.0)
		var dia := func(p: Vector2, r: float, c: Color) -> void:
			over.draw_circle(p, r + 3, Color(0, 0, 0, 0.55), true, -1, true)
			over.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0)]), c)
		for i in valley.land.camps.size():
			var q: Array = valley.land.camps[i]
			dia.call(at.call(q[1], q[3]), 6.0, Look.FAINT if i in Game.state.camps else Color("c9583a"))
		for i in valley.land.shrines.size():
			var q: Array = valley.land.shrines[i]
			if i in Game.state.shrines:
				var p: Vector2 = at.call(q[1], q[3])
				dia.call(p, 8.0, Look.BRASS)
				var w := f.get_string_size(q[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
				p.x = clampf(p.x, w / 2 + 8, over.size.x - w / 2 - 8)
				over.draw_string_outline(f, p + Vector2(-w / 2, 28), q[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 19, 6, Color(0, 0, 0, 0.8))
				over.draw_string(f, p + Vector2(-w / 2, 28), q[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Look.BONE)
		var g: Vector3 = get_tree().get_first_node_in_group("director").goal_on_map()
		if g != Vector3.INF:
			dia.call(at.call(g.x, g.z), 9.0, Look.BLOOD)
		if player and player.global_position.y > -50.0:
			var p: Vector2 = at.call(player.global_position.x, player.global_position.z)
			var d := Vector2(sin(player.facing), cos(player.facing))
			var n := Vector2(-d.y, d.x)
			over.draw_colored_polygon(PackedVector2Array([p + d * 13, p - d * 8 + n * 8, p - d * 4, p - d * 8 - n * 8]), Color.WHITE))
	side.add_child(Look.label("Kaltental", 42, Look.BONE, "caps"))
	for k: Array in [[Color.WHITE, "You"], [Look.BLOOD, "Where the story leads"], [Look.BRASS, "Bell shrine"], [Color("c9583a"), "Percht camp"]]:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		var dot := ColorRect.new()
		dot.color = k[0]
		dot.custom_minimum_size = Vector2(12, 12)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(dot)
		h.add_child(Look.label(k[1], 22, Look.DIM))
		side.add_child(h)
	side.add_child(Look.gap(8))
	side.add_child(Look.rule())
	if place == "shrine":
		side.add_child(Look.label("Travel by bell", 28, Look.BRASS, "caps"))
		for i in valley.land.shrines.size():
			if i in Game.state.shrines:
				_add(side, valley.land.shrines[i][0], func() -> void:
					close()
					travel.emit(i), 25)
	else:
		side.add_child(Look.para("Rest at a bell shrine to travel to any other bell you have rung.", 24, Look.DIM, "italic"))


func _names(body: HBoxContainer) -> void:
	var sc := ScrollContainer.new()
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(sc)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 14)
	sc.add_child(grid)
	for i in Lore.NAMES.size():
		var n: Array = Lore.NAMES[i]
		var have: bool = i in Game.state.names
		var p := PanelContainer.new()
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p.add_theme_stylebox_override("panel", Look.box(Color(1, 1, 1, 0.035), 16, Color(Look.BRASS, 0.4) if have else Color(Look.FAINT, 0.25)))
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 0)
		v.add_child(Look.label(n[0] if have else "A name not yet found", 27, Look.BONE if have else Look.FAINT, "caps"))
		if have:
			v.add_child(Look.para(n[1], 21, Look.DIM))
		p.add_child(v)
		grid.add_child(p)
	var side := _side(body)
	side.add_child(Look.para("Lost names", 42, Look.BONE, "caps"))
	side.add_child(Look.para("Every child taken since the famine left something behind in the snow. Found: %d of %d." % [Game.state.names.size(), Lore.NAMES.size()], 25))
	side.add_child(Look.para("Someone should say them aloud.", 25, Look.DIM, "italic"))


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
