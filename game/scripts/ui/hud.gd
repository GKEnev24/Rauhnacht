class_name Hud
extends CanvasLayer
## Everything drawn over the game: dialogue, prompts, objective, flame gauge, fades and pages.

signal speaking(who: String)
signal _advance

const VOICES := {"Wren": 1.62, "Anselm": 0.74, "Marta": 1.22, "Osric": 0.92, "Bram": 0.62, "Pip": 1.95, "Ines": 1.34, "Tomas": 0.84, "The Hush": 0.36}
const NAME_COLOURS := {"Wren": Color("ffb469"), "Anselm": Color("9cc4ee"), "Marta": Color("f0a58f"), "Osric": Color("a9d6a0"), "Bram": Color("9fc3cc"), "Pip": Color("ffd97a"), "Ines": Color("d9a5d0"), "Tomas": Color("d6b48a"), "The Hush": Color("8ea6e6")}

var player: Player
var busy := false
var marker: Variant = null
var gamepad := false

var _root := Control.new()
var _fade := ColorRect.new()
var _bars: Array[ColorRect] = []
var _dialogue := PanelContainer.new()
var _name: Label
var _text := RichTextLabel.new()
var _next: Label
var _prompt: Label
var _prompt_box := PanelContainer.new()
var _objective := VBoxContainer.new()
var _obj_title: Label
var _obj_text: Label
var _gauge: Gauge
var _mark: Marker
var _toast: Label
var _card: VBoxContainer
var _card_a: Label
var _card_b: Label
var _narration: Label
var _page := PanelContainer.new()
var _page_text: Label
var _choice := VBoxContainer.new()
var _frost := TextureRect.new()
var _toast_tween: Tween
var _letters := 0


func _ready() -> void:
	layer = 5
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	# Cold creeps in from the edges as the flame sinks
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(0.75, 0.86, 1, 0), Color(0.75, 0.86, 1, 0.10), Color(0.85, 0.93, 1, 0.75)])
	g.offsets = PackedFloat32Array([0.45, 0.72, 1.0])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.08, 1.08)
	_frost.texture = gt
	_frost.set_anchors_preset(Control.PRESET_FULL_RECT)
	_frost.modulate.a = 0.0
	_frost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_frost)

	_mark = Marker.new()
	_mark.set_anchors_preset(Control.PRESET_FULL_RECT)
	_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_mark)

	_gauge = Gauge.new()
	_gauge.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_gauge.position = Vector2(48, -148)
	_gauge.offset_top = -148
	_gauge.offset_left = 48
	_gauge.visible = false
	_root.add_child(_gauge)

	_objective.position = Vector2(52, 44)
	_objective.add_theme_constant_override("separation", 2)
	_obj_title = Look.label("", 19, Look.GOLD, 600)
	_obj_text = Look.label("", 27)
	_objective.add_child(_obj_title)
	_objective.add_child(_obj_text)
	_objective.modulate.a = 0.0
	_root.add_child(_objective)

	_prompt = Look.label("", 26)
	_prompt_box.add_theme_stylebox_override("panel", Look.panel(Color(0.03, 0.05, 0.1, 0.72), Color(0.94, 0.75, 0.38, 0.35), 12))
	_prompt_box.add_child(_prompt)
	_anchor_bottom(_prompt_box, 0.76)
	_prompt_box.visible = false
	_root.add_child(_prompt_box)

	_toast = Look.label("", 27, Look.CREAM, 400, true)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_toast.offset_top = 150
	_toast.offset_left = 420
	_toast.offset_right = -420
	_toast.modulate.a = 0.0
	_root.add_child(_toast)

	for i in 2:
		var b := ColorRect.new()
		b.color = Color.BLACK
		b.set_anchors_preset(Control.PRESET_TOP_WIDE if i == 0 else Control.PRESET_BOTTOM_WIDE)
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_root.add_child(b)
		_bars.append(b)

	_dialogue.add_theme_stylebox_override("panel", Look.panel())
	_dialogue.custom_minimum_size = Vector2(1120, 178)
	_anchor_bottom(_dialogue, 0.95)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	_name = Look.label("", 25, Look.GOLD, 700)
	v.add_child(_name)
	_text.bbcode_enabled = false
	_text.fit_content = true
	_text.scroll_active = false
	_text.custom_minimum_size = Vector2(1060, 88)
	_text.add_theme_font_override("normal_font", Look.font())
	_text.add_theme_font_size_override("normal_font_size", 30)
	_text.add_theme_color_override("default_color", Look.CREAM)
	_text.add_theme_constant_override("line_separation", 5)
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_text)
	_next = Look.label("", 18, Look.DIM)
	_next.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_child(_next)
	_dialogue.add_child(v)
	_dialogue.visible = false
	_root.add_child(_dialogue)

	_fade.color = Color(0.012, 0.02, 0.045)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_fade)

	_narration = Look.label("", 37, Look.CREAM, 400, true)
	_narration.set_anchors_preset(Control.PRESET_FULL_RECT)
	_narration.offset_left = 260
	_narration.offset_right = -260
	_narration.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_narration.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_narration.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_narration.add_theme_constant_override("line_spacing", 12)
	_narration.modulate.a = 0.0
	_root.add_child(_narration)

	_card = VBoxContainer.new()
	_card.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_card.grow_vertical = Control.GROW_DIRECTION_BOTH
	_card.add_theme_constant_override("separation", 6)
	_card_a = Look.label("", 26, Look.GOLD, 600)
	_card_b = Look.label("", 74)
	for l: Label in [_card_a, _card_b]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_card.add_child(l)
	_card.add_child(Rule.new())
	_card.modulate.a = 0.0
	_root.add_child(_card)

	var paper := Look.panel(Color("ecdfc0"), Color("8a6a3c"), 54)
	paper.set_corner_radius_all(3)
	_page.add_theme_stylebox_override("panel", paper)
	_page.custom_minimum_size = Vector2(760, 420)
	_page.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_page.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_page.grow_vertical = Control.GROW_DIRECTION_BOTH
	_page_text = Look.label("", 29, Color("3b2a1c"), 400, true)
	_page_text.add_theme_color_override("font_shadow_color", Color.TRANSPARENT)
	_page_text.add_theme_constant_override("line_spacing", 7)
	_page_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_page_text.custom_minimum_size = Vector2(650, 0)
	_page.add_child(_page_text)
	_page.visible = false
	_root.add_child(_page)

	_choice.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_choice.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_choice.grow_vertical = Control.GROW_DIRECTION_BOTH
	_choice.add_theme_constant_override("separation", 14)
	_root.add_child(_choice)


func _anchor_bottom(c: Control, at: float) -> void:
	c.anchor_left = 0.5
	c.anchor_right = 0.5
	c.anchor_top = at
	c.anchor_bottom = at
	c.grow_horizontal = Control.GROW_DIRECTION_BOTH
	c.grow_vertical = Control.GROW_DIRECTION_BEGIN


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.4):
		gamepad = true
	elif event is InputEventKey or event is InputEventMouseButton:
		gamepad = false
	if busy and _choice.get_child_count() == 0 and event.is_action_pressed("advance") and not event.is_echo():
		get_viewport().set_input_as_handled()
		_advance.emit()


func key(action: String) -> String:
	return ({"interact": "A", "flare": "X", "advance": "A", "run": "LB"} if gamepad else {"interact": "E", "flare": "F", "advance": "E", "run": "Shift"})[action]


func _process(delta: float) -> void:
	if player == null:
		return
	var show := player.controls and player.target != null and not busy
	_prompt_box.visible = show
	if show:
		_prompt.text = "[ %s ]   %s" % [key("interact"), player.target.prompt]
	_gauge.visible = player.has_lantern and player.controls and not busy
	_gauge.level = player.flame
	_gauge.warm = player.safe
	_gauge.danger = player.wisp_drain > 0.0
	var frost := clampf((0.42 - player.flame) / 0.42, 0.0, 1.0) if player.has_lantern and player.controls else 0.0
	_frost.modulate.a = lerpf(_frost.modulate.a, maxf(frost, player.ice_strain() * 0.6), 1.0 - exp(-3.0 * delta))
	_mark.target = marker if player.controls and not busy else null


# --- dialogue ------------------------------------------------------------------------


func say(lines: Array) -> void:
	busy = true
	_dialogue.visible = true
	_dialogue.modulate.a = 0.0
	create_tween().tween_property(_dialogue, "modulate:a", 1.0, 0.18)
	for line: Array in lines:
		await _say_line(line[0], line[1])
	speaking.emit("")
	_dialogue.visible = false
	busy = false


func _say_line(who: String, text: String) -> void:
	_name.text = who
	_name.visible = who != ""
	_name.add_theme_color_override("font_color", NAME_COLOURS.get(who, Look.GOLD))
	_text.add_theme_font_override("normal_font", Look.font(400, who == "" or who == "The Hush"))
	_text.add_theme_color_override("default_color", Color("b9c8ee") if who == "The Hush" else (Look.DIM.lightened(0.35) if who == "" else Look.CREAM))
	_text.text = text
	_text.visible_characters = 0
	_next.text = ""
	speaking.emit(who)
	var rate: float = [28.0, 46.0, 90.0][Game.settings.text_speed] * (0.4 if who == "The Hush" else 1.0)
	var skip := [false]
	var on_skip := func() -> void: skip[0] = true
	_advance.connect(on_skip)
	var shown := 0.0
	var last := 0
	while _text.visible_characters < text.length() and not skip[0]:
		await get_tree().process_frame
		var hold := 0.28 if last > 0 and last < text.length() and text[last - 1] in ".,?!—" else 1.0
		shown += get_process_delta_time() * rate * hold
		_text.visible_characters = mini(int(shown), text.length())
		if int(shown) > last:
			last = int(shown)
			_letters += 1
			if VOICES.has(who) and _letters % 3 == 0 and last <= text.length() and text[mini(last, text.length()) - 1] != " ":
				Sound.play("voice_%d" % (randi() % 5), -15.0, VOICES[who] * randf_range(0.93, 1.09))
	_advance.disconnect(on_skip)
	_text.visible_characters = -1
	speaking.emit("")
	_next.text = "%s  ▸" % key("advance")
	await get_tree().create_timer(0.08).timeout
	await _advance


func choose(options: Array) -> int:
	busy = true
	var mouse := Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var picked := [-1]
	for i in options.size():
		var b := Look.button(options[i], 34)
		b.add_theme_stylebox_override("normal", Look.panel(Color(0.03, 0.05, 0.1, 0.78), Color(1, 1, 1, 0.12), 20))
		b.add_theme_stylebox_override("hover", Look.panel(Color(0.10, 0.09, 0.10, 0.92), Look.GOLD, 20))
		b.add_theme_stylebox_override("focus", Look.panel(Color(0.10, 0.09, 0.10, 0.92), Look.GOLD, 20))
		b.custom_minimum_size.x = 720
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.pressed.connect(func() -> void: picked[0] = i)
		_choice.add_child(b)
	_choice.get_child(0).grab_focus()
	while picked[0] < 0:
		await get_tree().process_frame
	for c in _choice.get_children():
		_choice.remove_child(c)
		c.queue_free()
	Input.mouse_mode = mouse
	busy = false
	return picked[0]


func page(text: String) -> void:
	busy = true
	Sound.play("page")
	_page_text.text = text
	_page.visible = true
	_page.reset_size()
	_page.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_page.modulate.a = 0.0
	create_tween().tween_property(_page, "modulate:a", 1.0, 0.3)
	await get_tree().create_timer(0.4).timeout
	await _advance
	Sound.play("page", -4.0, 1.15)
	_page.visible = false
	busy = false


# --- titles, fades and narration ----------------------------------------------------------


func fade_in(seconds := 1.2) -> void:
	await create_tween().tween_property(_fade, "color:a", 0.0, seconds).finished


func fade_out(seconds := 1.2) -> void:
	await create_tween().tween_property(_fade, "color:a", 1.0, seconds).finished


func black(on := true) -> void:
	_fade.color.a = 1.0 if on else 0.0


## Lines of narration, one at a time. Any key hurries them along.
func narrate(lines: Array, seconds := 5.2) -> void:
	busy = true
	for l: String in lines:
		_narration.text = l
		await create_tween().tween_property(_narration, "modulate:a", 1.0, 0.9).finished
		var hurry := [false]
		var f := func() -> void: hurry[0] = true
		_advance.connect(f)
		var t := 0.0
		while t < seconds and not hurry[0]:
			await get_tree().process_frame
			t += get_process_delta_time()
		_advance.disconnect(f)
		await create_tween().tween_property(_narration, "modulate:a", 0.0, 0.7).finished
	busy = false


func chapter(number: String, title: String) -> void:
	_card_a.text = number.to_upper()
	_card_b.text = title
	Sound.play("chapter", -4.0)
	var t := create_tween()
	t.tween_property(_card, "modulate:a", 1.0, 1.1)
	t.tween_interval(2.8)
	t.tween_property(_card, "modulate:a", 0.0, 1.2)


func objective(title: String, text: String) -> void:
	if _obj_text.text == text and _obj_title.text == title.to_upper():
		return
	var t := create_tween()
	t.tween_property(_objective, "modulate:a", 0.0, 0.25)
	t.tween_callback(func() -> void:
		_obj_title.text = title.to_upper()
		_obj_text.text = text
		if text != "":
			Sound.play("quest", -10.0))
	if text != "":
		t.tween_property(_objective, "modulate:a", 1.0, 0.6)


func show_objective(on: bool) -> void:
	_objective.visible = on


func toast(text: String, seconds := 4.5) -> void:
	if _toast_tween:
		_toast_tween.kill()
	_toast.text = text
	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast, "modulate:a", 1.0, 0.4)
	_toast_tween.tween_interval(seconds)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.8)


func letterbox(on: bool) -> void:
	var h := 104.0 if on else 0.0
	var t := create_tween().set_parallel()
	t.tween_property(_bars[0], "offset_bottom", h, 0.7).set_trans(Tween.TRANS_CUBIC)
	t.tween_property(_bars[1], "offset_top", -h, 0.7).set_trans(Tween.TRANS_CUBIC)


# --- small drawn widgets ----------------------------------------------------------------------


class Rule extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(420, 26)
		size_flags_horizontal = Control.SIZE_SHRINK_CENTER

	func _draw() -> void:
		var c := size / 2.0
		for s: int in [-1, 1]:
			draw_line(c + Vector2(18 * s, 0), c + Vector2(200 * s, 0), Color(Look.GOLD, 0.65), 1.5, true)
		draw_colored_polygon(Hud.star_points(c, 10.0), Look.GOLD)


static func star_points(c: Vector2, r: float) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in 10:
		p.append(c + Vector2.UP.rotated(i * PI / 5.0) * (r if i % 2 == 0 else r * 0.42))
	return p


class Gauge extends Control:
	## How much flame is left in the lantern.
	var level := 1.0
	var warm := false
	var danger := false
	var _shown := 1.0

	func _init() -> void:
		custom_minimum_size = Vector2(100, 100)
		size = Vector2(100, 100)

	func _process(delta: float) -> void:
		_shown = lerpf(_shown, level, 1.0 - exp(-6.0 * delta))
		queue_redraw()

	func _draw() -> void:
		var c := Vector2(50, 50)
		var t := Time.get_ticks_msec() * 0.001
		draw_circle(c, 47, Color(0.03, 0.05, 0.1, 0.62), true, -1, true)
		draw_arc(c, 42, 0, TAU, 64, Color(1, 1, 1, 0.12), 5, true)
		var col := Look.GOLD if _shown > 0.3 else Color("ff6f4a")
		if danger:
			col = col.lerp(Color("7f9cff"), 0.5 + 0.5 * sin(t * 9.0))
		if _shown > 0.005:
			draw_arc(c, 42, -PI / 2, -PI / 2 + TAU * _shown, 64, col, 5, true)
		var h := (0.55 + 0.45 * _shown) * (1.0 + 0.04 * sin(t * 9.0))
		for layer: Array in [[1.0, Color("ff8a3a")], [0.62, Color("ffd36e")], [0.32, Color("fff4d0")]]:
			var pts := PackedVector2Array()
			for i in 24:
				var a := TAU * i / 24.0
				var y := -cos(a)
				var w := sin(a) * (0.62 + 0.38 * y) * 15.0
				var up := y * (19.0 if y > 0 else 25.0)
				pts.append(c + Vector2((w + sin(t * 7.0) * maxf(-y, 0.0) * 1.5) * layer[0], 6.0 + (up * layer[0] + 13.0 * (1.0 - layer[0])) * h))
			draw_colored_polygon(pts, layer[1])
		if warm:
			draw_arc(c, 48.5, 0, TAU, 64, Color(Look.GOLD, 0.35 + 0.25 * sin(t * 3.0)), 2, true)


class Marker extends Control:
	## A small star over the current goal, pinned to the screen edge when it is out of view.
	var target: Variant = null
	var _a := 0.0

	func _process(delta: float) -> void:
		_a = move_toward(_a, 1.0 if target != null else 0.0, delta * 2.0)
		if _a > 0.0 or target != null:
			queue_redraw()

	func _draw() -> void:
		var cam := get_viewport().get_camera_3d()
		if target == null or cam == null:
			return
		var p: Vector3 = target
		var d := cam.global_position.distance_to(p)
		var s := cam.unproject_position(p)
		var behind := cam.is_position_behind(p)
		var box := Rect2(Vector2(70, 130), size - Vector2(140, 330))
		var mid := size / 2.0
		if behind:
			s = mid - (s - mid).normalized() * size.length()
		if not box.has_point(s):
			var v := s - mid
			var k := minf(absf((box.size.x / 2.0) / (v.x if v.x != 0.0 else 0.001)), absf((box.size.y / 2.0) / (v.y if v.y != 0.0 else 0.001)))
			s = box.get_center() + v * k
			s = s.clamp(box.position, box.end)
		var a := _a * clampf((d - 3.5) / 3.0, 0.0, 1.0) * 0.9
		if a <= 0.01:
			return
		var bob := Vector2(0, sin(Time.get_ticks_msec() * 0.003) * 3.0)
		draw_circle(s + bob, 17, Color(0.02, 0.04, 0.09, 0.5 * a), true, -1, true)
		draw_colored_polygon(Hud.star_points(s + bob, 11.0), Color(Look.GOLD, a))
		draw_string(Look.font(), s + bob + Vector2(-40, 38), "%d m" % int(d), HORIZONTAL_ALIGNMENT_CENTER, 80, 18, Color(Look.CREAM, a * 0.85))
