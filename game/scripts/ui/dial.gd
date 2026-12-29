class_name Dial
extends Button
## One line of the settings: a name on the left, on the right a value that left and right change. Either one of several words or a share of a bar.

signal changed(to: Variant)

const WIDE := 340.0
const WAYS := {-1: "ui_left", 1: "ui_right"}

var names: Array = []
var low := 0.0
var high := 1.0
var value: Variant
var _by_mouse := false
var _held := 0.0


static func words(id: String, title: String, options: Array, now: int) -> Dial:
	var d := Dial.new()
	d.names = options
	d.value = now
	return d._dress(id, title)


static func share(id: String, title: String, from: float, to: float, now: float) -> Dial:
	var d := Dial.new()
	d.low = from
	d.high = to
	d.value = now
	return d._dress(id, title)


func _dress(id: String, title: String) -> Dial:
	text = title
	Look.dress(self, 26, false, "text")
	Look.mark(self, id, 28)
	custom_minimum_size.y = 41
	pressed.connect(func() -> void:
		# A click is answered where it falls; a key or a pad goes on to the next word
		if not names.is_empty() and not _by_mouse:
			put(posmod(value + 1, names.size())))
	focus_exited.connect(queue_redraw)
	return self


func _gui_input(e: InputEvent) -> void:
	if e is InputEventJoypadMotion or e is InputEventJoypadButton:
		# A leaning stick sends many events: it counts once here, and _process repeats it while it is held
		_by_mouse = false
		for way: int in WAYS:
			if Input.is_action_just_pressed_by_event(WAYS[way], e):
				_held = -0.4
				_step(way)
				accept_event()
	elif e.is_action_pressed("ui_left", true) or e.is_action_pressed("ui_right", true):
		_step(1 if e.is_action_pressed("ui_right", true) else -1)
		accept_event()
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		_by_mouse = true
		if e.pressed:
			_click(e.position.x)
	elif e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT and names.is_empty():
		_click(e.position.x)
	elif e is InputEventKey:
		_by_mouse = false


func _process(dt: float) -> void:
	if not (names.is_empty() and Game.gamepad and has_focus()):
		return
	for way: int in WAYS:
		if Input.is_action_pressed(WAYS[way]):
			_held += dt
			if _held > 0.06:
				_held = 0.0
				_step(way)


func _step(way: int) -> void:
	put(clampi(value + way, 0, names.size() - 1) if not names.is_empty() else value + way * 0.05)


func _click(x: float) -> void:
	var from := size.x - WIDE
	if names.is_empty():
		if x > from - 20.0:
			put(low + (high - low) * clampf((x - from) / (WIDE - 100.0), 0.0, 1.0))
	else:
		put(posmod(value + (-1 if x > from and x < from + WIDE * 0.35 else 1), names.size()))


func put(to: Variant) -> void:
	if names.is_empty():
		to = clampf(snappedf(to, 0.05), low, high)
	if to == value:
		return
	value = to
	Sound.play("ui_move", -10.0)
	changed.emit(value)
	queue_redraw()


func _draw() -> void:
	var lit := has_focus()
	var from := size.x - WIDE
	var y := size.y / 2.0
	var f := Look.font("text", 500)
	if names.is_empty():
		var w := WIDE - 100.0
		var k := (float(value) - low) / (high - low)
		draw_rect(Rect2(from, y - 2, w, 4), Color(Look.INKED, 0.35) if lit else Color(Look.BONE, 0.16))
		draw_rect(Rect2(from, y - 2, w * k, 4), Look.INKED if lit else Color(Look.BRASS, 0.6))
		Look.diamond(self, Vector2(from + w * k, y), 8.0, Look.INKED if lit else Look.DIM)
		draw_string(f, Vector2(size.x - 90, y + 8), "%d%%" % roundi(float(value) * 100), HORIZONTAL_ALIGNMENT_RIGHT, 74, 24, Look.INKED if lit else Look.DIM)
	else:
		draw_string(f, Vector2(from + 24, y + 3), names[value], HORIZONTAL_ALIGNMENT_CENTER, WIDE - 40, 25, Look.INKED if lit else Look.DIM)
		for q: float in [-1.0, 1.0]:
			var on: bool = lit and (value > 0 if q < 0 else value < names.size() - 1)
			var c := Vector2(from + 4 if q < 0 else size.x - 16, y)
			draw_polyline(PackedVector2Array([c + Vector2(-q * 5, -8), c + Vector2(q * 4, 0), c + Vector2(-q * 5, 8)]), Look.INKED if on else Color(Look.FAINT, 0.6), 2.0, true)
		# One mark for each word there is
		var n := names.size()
		for i in n:
			draw_rect(Rect2(from + 4 + WIDE / 2 - n * 12 + i * 24, size.y - 10, 18, 2), (Look.INKED if lit else Look.BRASS) if i == value else Color(Look.INKED if lit else Look.BONE, 0.22))
