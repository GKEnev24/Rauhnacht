class_name Menu
extends CanvasLayer
## Title screen, pause menu and settings.

signal new_game
signal resume_save
signal closed

var in_title := true
var _box := VBoxContainer.new()
var _shade := ColorRect.new()
var _head := VBoxContainer.new()
var _root := Control.new()
var _foot: Label


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = "shader_type canvas_item;\nvoid fragment() { COLOR = vec4(0.015, 0.03, 0.07, mix(0.88, 0.0, smoothstep(0.05, 0.62, UV.x)) + 0.25 * smoothstep(0.7, 1.0, UV.y)); }"
	_shade.material = m
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_shade)
	_head.position = Vector2(130, 170)
	_head.add_theme_constant_override("separation", -8)
	_head.add_child(Look.label("A Light for", 52, Look.GOLD, 400, true))
	_head.add_child(Look.label("Hollowpine", 128))
	_root.add_child(_head)
	_box.position = Vector2(118, 480)
	_box.custom_minimum_size.x = 520
	_box.add_theme_constant_override("separation", 4)
	_root.add_child(_box)
	_foot = Look.label("", 19, Look.DIM)
	_foot.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_foot.offset_left = 140
	_foot.offset_top = -64
	_root.add_child(_foot)
	visible = false


func open(title: bool) -> void:
	in_title = title
	visible = true
	_head.visible = title
	_foot.text = "WASD move    Shift run    Mouse look    E use    F flare    Esc pause    ·    gamepad supported"
	_box.position.y = 480 if title else 330
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_main()


func close() -> void:
	visible = false
	closed.emit()


func _clear() -> void:
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()


func _add(text: String, fn: Callable) -> Button:
	var b := Look.button(text, 34)
	b.pressed.connect(fn)
	_box.add_child(b)
	return b


func _main() -> void:
	_clear()
	if in_title:
		if Game.has_save():
			_add("Continue", func() -> void: resume_save.emit())
			_add("New story", _confirm_new)
		else:
			_add("Begin", func() -> void: new_game.emit())
		_add("Settings", _settings)
		_add("Quit", func() -> void: get_tree().quit())
	else:
		_box.add_child(Look.label("Paused", 60))
		_add("Return to the snow", close)
		_add("Settings", _settings)
		_add("Save and leave to title", func() -> void:
			get_tree().paused = false
			Game.save()
			get_tree().reload_current_scene())
	_focus_first()


func _confirm_new() -> void:
	_clear()
	_box.add_child(Look.label("This replaces your saved story.", 30, Look.DIM))
	_add("Start again from the beginning", func() -> void: new_game.emit())
	_add("Keep my story", _main)
	_box.get_child(2).grab_focus()


func _focus_first() -> void:
	for c in _box.get_children():
		if c is Button:
			c.grab_focus()
			return


func _settings() -> void:
	_clear()
	_box.add_child(Look.label("Settings", 48))
	_cycle("Graphics", "quality", ["Low", "Medium", "High", "Ultra"])
	_cycle("Text speed", "text_speed", ["Slow", "Normal", "Fast"])
	_toggle("Fullscreen", "fullscreen")
	_toggle("V-sync", "vsync")
	_toggle("Invert look", "invert_y")
	_slider("Master volume", "master", 1.0)
	_slider("Music", "music", 1.0)
	_slider("Effects", "sfx", 1.0)
	_slider("Look sensitivity", "sensitivity", 2.5)
	_add("Back", _main)
	_focus_first()


func _cycle(text: String, key: String, names: Array) -> void:
	var show := func() -> String: return "%s:  %s" % [text, names[Game.settings[key]]]
	var b := _add(show.call(), func() -> void: pass)
	b.add_theme_font_size_override("font_size", 27)
	b.pressed.connect(func() -> void:
		Game.set_setting(key, (Game.settings[key] + 1) % names.size())
		b.text = show.call())


func _toggle(text: String, key: String) -> void:
	var show := func() -> String: return "%s:  %s" % [text, "On" if Game.settings[key] else "Off"]
	var b := _add(show.call(), func() -> void: pass)
	b.add_theme_font_size_override("font_size", 27)
	b.pressed.connect(func() -> void:
		Game.set_setting(key, not Game.settings[key])
		b.text = show.call())


func _slider(text: String, key: String, top: float) -> void:
	var h := HBoxContainer.new()
	var l := Look.label(text, 27)
	l.custom_minimum_size.x = 260
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 22)
	pad.add_child(l)
	h.add_child(pad)
	var s := HSlider.new()
	s.min_value = 0.0 if top <= 1.0 else 0.2
	s.max_value = top
	s.step = 0.05
	s.value = Game.settings[key]
	s.custom_minimum_size = Vector2(260, 42)
	s.value_changed.connect(func(v: float) -> void: Game.set_setting(key, v))
	s.focus_entered.connect(func() -> void: l.add_theme_color_override("font_color", Look.GOLD))
	s.focus_exited.connect(func() -> void: l.add_theme_color_override("font_color", Look.CREAM))
	h.add_child(s)
	_box.add_child(h)


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		if not in_title:
			close()
		else:
			_main()
