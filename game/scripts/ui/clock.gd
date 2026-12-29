class_name Clock
extends Control
## Letting the hours go by. A clock with all 24 hours, noon at the top: the dark hand shows what time it is, and he turns the brass one to the
## hour he wants. Then the dark hand runs round to it, while the sky behind the clock goes with it (Wilds.pass_time).

signal chosen(hours: float)

const R := 300.0
## Seconds until a held key repeats, and between two steps of half an hour.
const HOLD := 0.32
const BEAT := 0.07

var _now := 0.0      # the hour the dark hand shows, counted from the first day
var _goal := 0.0     # what he has chosen
var _shown := 0.0    # where the brass hand is: it follows
var _raw := 0.0      # under the mouse, between two half hours
var _held := 0.0
var _way := 0
var _drag := false
var _runs := false
var _face := ColorRect.new()
var _hands := Control.new()
var _time := Look.label("", 58, Look.BONE, "caps")
var _span := Look.label("", 27, Look.BRASS)
var _words: Array[Control] = []
## What it hides while it runs
var _others: Array[CanvasItem] = []


func _init() -> void:
	_now = Game.state.hour
	_goal = _now
	_shown = _now
	_raw = _now


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_face.material = Mats.shader("clock")
	_put(_face, 0.0, R * 1.25, R * 2.5)
	_put(_hands, 0.0, R * 1.25, R * 2.5)
	_hands.draw.connect(_draw_hands)
	_put(_time, R + 26.0, 0.0, 70.0)
	_put(_span, R + 96.0, 0.0, 34.0)
	for l: Label in [_time, _span]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var title := Look.label("Pass the time", 54, Look.BONE, "caps")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_put(title, -R - 122.0, 0.0, 66.0)
	_words.append(title)
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foot.add_theme_constant_override("separation", 14)
	if Game.gamepad:
		foot.add_child(Look.hint_key("LS", "Turn the hand", 22))
	else:
		foot.add_child(Look.hint("left", "", 22))
		foot.add_child(Look.hint("right", "Turn the hand", 22))
	for q: Array in [["interact", "Wait until then"], ["pause", "Not now"]]:
		foot.add_child(Look.wide(22))
		foot.add_child(Look.hint(q[0], q[1], 22))
	_put(foot, R + 148.0, 0.0, 40.0)
	_words.append(foot)
	resized.connect(func() -> void: pivot_offset = _middle())
	pivot_offset = _middle()
	_tell()


## Round the middle of the clock: how far below it, half its own height above that, how high.
func _put(c: Control, y: float, up: float, tall: float) -> void:
	add_child(c)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var wide := R * 1.25 if up > 0.0 else 700.0
	c.anchor_left = 0.5
	c.anchor_right = 0.5
	c.anchor_top = 0.5
	c.anchor_bottom = 0.5
	c.offset_left = -wide
	c.offset_right = wide
	c.offset_top = y - up - 24.0
	c.offset_bottom = c.offset_top + tall


func _middle() -> Vector2:
	return size / 2.0 - Vector2(0, 24)


func _process(dt: float) -> void:
	if _runs:
		var was := _now
		_now = Game.state.hour
		if floori(was) != floori(_now):
			Sound.play("ui_move", -14.0, 0.8)
		_tell()
	else:
		var way := int(Input.is_action_pressed("right") or Input.is_action_pressed("ui_right")) - int(Input.is_action_pressed("left") or Input.is_action_pressed("ui_left"))
		if way != _way:
			_way = way
			_held = -HOLD
			if way:
				_turn(way)
		elif way:
			_held += dt
			while _held > BEAT:
				_held -= BEAT
				_turn(way)
	_shown = lerpf(_shown, _goal, 1.0 - exp(-dt * 18.0))
	_face.material.set_shader_parameter("pointed", fposmod(_now if _runs else _shown, 24.0))
	_hands.queue_redraw()


## On to the next half hour, never to one that is past nor further than a day.
func _turn(way: int) -> void:
	_aim_at(floorf(_goal * 2.0 + 0.01) / 2.0 + 0.5 if way > 0 else ceilf(_goal * 2.0 - 0.01) / 2.0 - 0.5)
	_raw = _goal


func _aim_at(to: float) -> void:
	to = clampf(to, _now, _now + 24.0)
	if absf(to - _goal) > 0.001:
		_goal = to
		Sound.play("ui_move", -12.0, 1.0 + 0.12 * sin(to * PI))
		_tell()


func _tell() -> void:
	var at := _now if _runs else _goal
	var h := fposmod(at + 0.001, 24.0)
	_time.text = "%d:%02d" % [int(h), int(h * 60.0) % 60]
	var part := "night" if h < 5.5 or h >= 18.5 else ("early morning" if h < 8.5 else ("day" if h < 14.0 else ("afternoon" if h < 16.5 else "evening")))
	if _runs or _goal - _now < 0.01:
		_span.text = part.capitalize() if _runs else "It is this late now"
	else:
		_span.text = "In %s, %s" % [length(_goal - _now), part]


## "2 hours 20 minutes"
static func length(hours: float) -> String:
	var m := maxi(roundi(hours * 60.0), 1)
	var out: PackedStringArray = []
	for q: Array in [[m / 60, "hour"], [m % 60, "minute"]]:
		if q[0] > 0:
			out.append("%d %s%s" % [q[0], q[1], "" if q[0] == 1 else "s"])
	return " ".join(out)


func _gui_input(e: InputEvent) -> void:
	if _runs:
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		_drag = e.pressed and e.position.distance_to(_middle()) < R * 1.05
		if _drag:
			_follow(e.position)
	elif e is InputEventMouseMotion and _drag:
		_follow(e.position)
	elif e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_turn(1 if e.button_index == MOUSE_BUTTON_WHEEL_UP else -1)


## The hand goes to the mouse the shorter way round; it stops at now and at a whole day.
func _follow(at: Vector2) -> void:
	var d := at - _middle()
	if d.length() < 30.0:
		return
	_raw = clampf(_raw + wrapf(12.0 + atan2(d.x, -d.y) / TAU * 24.0 - _raw, -12.0, 12.0), _now, _now + 24.0)
	_aim_at(roundf(_raw * 2.0) / 2.0)


func _unhandled_input(e: InputEvent) -> void:
	if _runs or e.is_echo():
		return
	if e.is_action_pressed("interact") or e.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		if _goal - _now > 0.01:
			Sound.play("ui_select", -8.0)
			chosen.emit(_goal - _now)


## From the menu to the world: the words go, the clock grows smaller, and its dark hand sets off.
func run(over: Node) -> void:
	_runs = true
	_drag = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Nothing else to read meanwhile; only the dark that falls over a village stays
	for c in over.get_children():
		if c is CanvasItem and c.visible and not c is ColorRect:
			c.visible = false
			_others.append(c)
	reparent(over, false)
	Look.fill(self)
	var t := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(self, "scale", Vector2.ONE * 0.74, 0.6)
	for w in _words:
		t.tween_property(w, "modulate:a", 0.0, 0.25)


func leave() -> void:
	for c in _others:
		if is_instance_valid(c):
			c.visible = true
	_others.clear()
	var t := create_tween()
	t.tween_interval(0.35)
	t.tween_property(self, "modulate:a", 0.0, 0.4)
	t.tween_callback(queue_free)


static func _to(hour: float) -> Vector2:
	return Vector2.UP.rotated((hour - 12.0) / 24.0 * TAU)


func _draw_hands() -> void:
	var m := _hands.size / 2.0
	var ink := Color(0.13, 0.085, 0.05)
	# The hours between now and then
	var span := clampf(_shown - _now, 0.0, 24.0)
	if span > 0.02:
		var n := maxi(ceili(span * 4.0), 2)
		var fan := PackedVector2Array()
		for i in n + 1:
			fan.append(m + _to(_now + span * i / n) * R * 0.735)
		for i in n:
			_hands.draw_colored_polygon(PackedVector2Array([m, fan[i], fan[i + 1]]), Color(0.72, 0.42, 0.10, 0.26))
	var f := Look.font("caps", 600)
	for i in 24:
		var d := _to(i)
		var great := i % 6 == 0
		_hands.draw_line(m + d * R * (0.675 if great else 0.70), m + d * R * 0.735, ink, 4.0 if great else 2.0, true)
		_hands.draw_line(m + _to(i + 0.5) * R * 0.718, m + _to(i + 0.5) * R * 0.735, Color(ink, 0.7), 1.5, true)
		var tall := 32 if great else 20
		var words := str(i)
		var w := f.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, tall).x
		_hands.draw_string(f, m + d * R * (0.60 if great else 0.632) + Vector2(-w / 2.0, (f.get_ascent(tall) - f.get_descent(tall)) / 2.0), words, HORIZONTAL_ALIGNMENT_LEFT, -1, tall, ink)
	# The sun at noon and the moon at midnight
	var sun := m + _to(12.0) * R * 0.828
	for i in 12:
		var d := Vector2.UP.rotated(i * TAU / 12.0)
		_hands.draw_line(sun + d * 11.0, sun + d * (17.0 if i % 2 else 15.0), Color("ffe9a8"), 2.0, true)
	_hands.draw_circle(sun, 8.5, Color("fff0bd"), true, -1, true)
	var moon := m + _to(0.0) * R * 0.828
	var horn := PackedVector2Array()
	for i in 17:
		horn.append(moon + Vector2(10, 0).rotated(lerpf(PI * 0.32, PI * 1.68, i / 16.0)))
	for i in 17:
		horn.append(moon + Vector2(4.4, 0) + Vector2(8.2, 0).rotated(lerpf(PI * 1.62, PI * 0.38, i / 16.0)))
	_hands.draw_colored_polygon(horn, Color("dfe8fa"))
	# The minutes have a small dial of their own, and their hand whirls
	var small := m + Vector2(0, R * 0.30)
	_hands.draw_circle(small, R * 0.155, Color(0.42, 0.31, 0.18, 0.25), true, -1, true)
	_hands.draw_arc(small, R * 0.155, 0, TAU, 48, ink, 2.0, true)
	for i in 12:
		var d := Vector2.UP.rotated(i * TAU / 12.0)
		_hands.draw_line(small + d * R * (0.115 if i % 3 == 0 else 0.13), small + d * R * 0.148, ink, 1.5, true)
	var minute := Vector2.UP.rotated(fposmod(_now if _runs else _shown, 1.0) * TAU)
	_hands.draw_line(small - minute * R * 0.03, small + minute * R * 0.125, ink, 3.0, true)
	_hands.draw_circle(small, 4.0, ink, true, -1, true)
	_hand(m, _to(_shown), R * 0.70, Color(0.55, 0.30, 0.07), Color(0.93, 0.68, 0.30))
	_hand(m, _to(_now), R * 0.56, ink, Color(0.28, 0.21, 0.16))
	_hands.draw_circle(m, 15.0, Color(0.30, 0.17, 0.05), true, -1, true)
	_hands.draw_circle(m, 12.0, Color(0.80, 0.57, 0.27), true, -1, true)
	_hands.draw_circle(m - Vector2(3, 4), 4.5, Color(1.0, 0.88, 0.62, 0.8), true, -1, true)


## A forged hand: a leaf with a ridge, one half in the light, a ring near the point, and its shadow on the enamel.
func _hand(m: Vector2, d: Vector2, long: float, dark: Color, light: Color) -> void:
	var s := d.orthogonal()
	var leaf := func(at: Vector2, side: float) -> PackedVector2Array:
		return PackedVector2Array([at - d * 46.0, at - d * 40.0 + s * side * 7.0, at + s * side * 5.0, at + d * long * 0.62 + s * side * 9.0, at + d * long])
	for side: float in [-1.0, 1.0]:
		_hands.draw_colored_polygon(leaf.call(m + Vector2(4, 7), side), Color(0, 0, 0, 0.28))
	for side: float in [-1.0, 1.0]:
		var half: PackedVector2Array = leaf.call(m, side)
		_hands.draw_colored_polygon(half, light if (s * side).dot(Vector2(-0.58, -0.81)) > 0.0 else dark)
		_hands.draw_polyline(half, Color(dark, 0.9), 1.5, true)
