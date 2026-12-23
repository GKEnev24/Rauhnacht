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
	_add(v, "Quit", func() -> void: Game.leave())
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
	for i in TABS.size():
		_add(v, TABS[i], func() -> void: journal(i))
	_add(v, "Settings", func() -> void: settings())
	_add(v, "Reload checkpoint", func() -> void: retry.emit())
	_add(v, "Quit to title", func() -> void: to_title.emit())
	_focus_first(v)
	var c := _column(620, 1.0, -760.0)
	c.add_child(Look.label("Controls", 34, Look.BRASS, "caps"))
	c.add_child(Look.gap(8))
	for k: Array in [["move", "Walk"], ["sprint", "Sprint"], ["light", "Light attack, execute a broken enemy"], ["heavy", "Heavy attack, hold to charge"], ["dodge", "Dodge"], ["parry", "Parry"], ["lock", "Lock on to an enemy"], ["heal", "Drink a flask"], ["interact", "Use, talk, rest"], ["map", "Map"], ["skills", "Skills"], ["quests", "Quests"], ["inventory", "Inventory"]]:
		c.add_child(Look.hint(k[0], k[1], 22))


# ---- Settings ----

func settings(keep := "") -> void:
	_show("settings", 0.9 if not _from_title else 0.78)
	var v := _column(900, 0.5, -450.0)
	v.add_child(Look.label("Settings", 64, Look.BONE, "caps"))
	v.add_child(Look.gap(16))
	_pick(v, "Difficulty", "difficulty", ["Story", "Adventure", "Hard"], keep)
	_pick(v, "Graphics", "quality", ["Low", "Medium", "High", "Ultra"], keep)
	_pick(v, "Pictures a second", "fps", ["30", "60", "120", "No limit"], keep)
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
			b.add_theme_color_override("font_color", Look.BRASS)
			b.add_theme_color_override("font_focus_color", Look.BRASS)
		b.pressed.connect(func() -> void: journal(i))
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
		0: _map(body)
		1: _skills(body)
		2: _quests(body)
		3: _inventory(body)
	v.add_child(Look.rule())
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_END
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
	side.add_child(Look.label("Travel by bell", 28, Look.BRASS, "caps"))
	if valley.land.shrines.size() > 0 and Game.state.shrines.is_empty():
		side.add_child(Look.para("Rest at a bell shrine, and you can come back to it from anywhere.", 24, Look.DIM, "italic"))
	elif not _may_travel():
		side.add_child(Look.para("Not now. Finish what is in front of you.", 24, Look.DIM, "italic"))
	else:
		for i in valley.land.shrines.size():
			if i in Game.state.shrines:
				_add(side, valley.land.shrines[i][0], func() -> void:
					close()
					travel.emit(i), 25)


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
		var h := HBoxContainer.new()
		var b := Look.button(q[1], 28)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_color_override("font_color", q[3])
		h.add_child(b)
		var n := Look.label(q[2], 22, Look.DIM)
		n.custom_minimum_size.x = 130
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		h.add_child(n)
		h.add_child(Look.gap(1))
		list.add_child(h)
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


func _tally(words: String, done: bool) -> Label:
	var l := Look.label(("Done   " if done else "Open   ") + words, 23, Look.DIM if done else Look.BONE)
	return l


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
