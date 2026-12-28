class_name Chart
extends Control
## The country on paper, as far as he has seen it. The wheel or the triggers bring it nearer, dragging, the walking keys or the
## right stick move it. The right button, or the button that stows the axe, puts down a mark of his own and takes it away again.

## A bell on the map was clicked.
signal picked(shrine: int)
## He has put a mark on it, or taken one away.
signal marked

const MARKS := 12

const LAND := Vector2(30720, 30720)
const VALLEY := 1536.0
## Where the valley lies on the whole sheet: corner and size.
const HEART := Vector4(0.5 - VALLEY / LAND.x / 2.0, 0.5 - VALLEY / LAND.y / 2.0, VALLEY / LAND.x, VALLEY / LAND.y)
const TASK := Color("8a6a2c")
const HOME := Color("8a3f1c")
const GAME := Color("5d6f7a")
const INK := Color(0.15, 0.09, 0.05)
const PAPER := Color("e6d6b0")
const BELL := Color("e8b45e")
const CAMP := Color("c9432a")
const CLEARED := Color("a08a68")
const PLACE := Color("d9c493")
const MARK := Color("35586e")
const LAKES := ["Moosheim Water", "The Long Mere", "Karfels Tarn", "The Kar Lake", "Alder Water", "The Silver Water", "Erlau Mere", "The Mist Lake", "Falkenau Water", "The Moor Eye", "Glass Tarn"]
## What is drawn as a house, and how many metres of it.
const HOUSES := {"house_a": 10.0, "house_b": 9.0, "house_c": 11.0, "house_d": 10.0, "inn": 15.0, "manor": 17.0, "farm": 11.0, "smithy": 9.0, "church": 18.0, "abbey": 34.0, "town_ruin": 9.0, "ruin": 10.0, "shrine": 5.0, "modular_fort_01": 22.0}

var valley: Valley
var player: Player
## Where the neighbours' tasks lead.
var tasks: Array = []
## Where somebody waits who has something to ask.
var seekers: Array = []
var goal := Vector3.INF
## The way to what the compass follows, and the seal at its end.
var way := PackedVector2Array()
var aim := []
## The bell the pointer rests on, here or in the list beside the map
var chosen := -1
var _paper := TextureRect.new()
## The valley itself is drawn finer than the country round it, and lies on top.
var _heart := TextureRect.new()
var _signs := Control.new()
## The spot in the middle of the view, and how many units of the screen a metre takes
var _middle := Vector2.ZERO
var _scale := 0.0
var _glide: Tween
var _dragged := 0.0
var _cross := false
## Shown by a journey: it moves by itself, and what the player holds or presses does not move it.
var still := false


func _ready() -> void:
	clip_contents = true
	for q: Array in [[_paper, "wide_map", {"span": LAND / VALLEY, "seen": Fog.picture(), "clouds": Fog.CLOUDS, "veiled": 1.0}], [_heart, "map", {"laid": 1.0, "seen": Fog.picture(), "clouds": Fog.CLOUDS, "veiled": 1.0, "part": HEART}]]:
		q[0].texture = load("res://assets/land/%s.jpg" % q[1])
		q[0].expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		q[0].stretch_mode = TextureRect.STRETCH_SCALE
		q[0].material = Mats.shader("map", q[2])
		q[0].mouse_filter = Control.MOUSE_FILTER_IGNORE
	_signs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_paper)
	add_child(_heart)
	add_child(Look.fill(_signs))
	_signs.draw.connect(_draw_signs)
	if player and player.global_position.y > -50.0:
		_middle = Vector2(player.global_position.x, player.global_position.z)
	elif goal.y > -50.0 and goal != Vector3.INF:
		_middle = Vector2(goal.x, goal.z)
	resized.connect(func() -> void: zoom(1.0, size / 2.0))


## Where a place in the valley lies on the screen.
func spot(x: float, z: float) -> Vector2:
	return size / 2.0 + (Vector2(x, z) - _middle) * _scale


## Nearer (more than 1) or farther; what lies under the pointer stays there.
func zoom(by: float, at: Vector2) -> void:
	if size.x < 1.0 or size.y < 1.0:
		return
	if _scale == 0.0:
		_scale = maxf(size.x, size.y) / VALLEY
	var under := _middle + (at - size / 2.0) / _scale
	_scale = clampf(_scale * by, size.x / LAND.x, 2.4)
	look_at_place(under - (at - size / 2.0) / _scale)


func look_at_place(to: Vector2) -> void:
	# The paper never leaves the view; when it is smaller than the view it lies in the middle
	var free := (LAND - size / _scale).max(Vector2.ZERO) / 2.0
	_middle = to.clamp(-free, free)
	_paper.size = LAND * _scale
	_paper.position = spot(-LAND.x / 2.0, -LAND.y / 2.0)
	_heart.size = Vector2(VALLEY, VALLEY) * _scale
	_heart.position = spot(-VALLEY / 2.0, -VALLEY / 2.0)
	_signs.queue_redraw()


## Rests on a bell, and glides to it if it lies near the edge or outside.
func choose(i: int) -> void:
	chosen = i
	_signs.queue_redraw()
	if i < 0 or _scale == 0.0:
		return
	var q: Array = valley.land.shrines[i]
	if not Rect2(Vector2.ZERO, size).grow(-110.0).has_point(spot(q[1], q[3])):
		_stop()
		_glide = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_glide.tween_method(look_at_place, _middle, Vector2(q[1], q[3]), 0.35)


func _stop() -> void:
	if _glide:
		_glide.kill()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		if e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_stop()
			zoom(1.18 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.18, e.position)
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				_stop()
				_dragged = 0.0
			elif _dragged < 8.0 and _bell_at(e.position) >= 0:
				picked.emit(_bell_at(e.position))
		elif e.button_index == MOUSE_BUTTON_RIGHT and e.pressed:
			mark(e.position)
		accept_event()
	elif e is InputEventMouseMotion:
		if e.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_dragged += e.relative.length()
			look_at_place(_middle - e.relative / _scale)
			mouse_default_cursor_shape = Control.CURSOR_DRAG
		else:
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if _bell_at(e.position) >= 0 else Control.CURSOR_ARROW


## A mark where there is none, none where there is one.
func mark(p: Vector2) -> void:
	var all: Array = Game.state.marks
	for i in range(all.size() - 1, -1, -1):
		if spot(all[i][0], all[i][1]).distance_to(p) < 20.0:
			all.remove_at(i)
			Sound.play("ui_move", -8.0, 0.8)
			_after_mark()
			return
	var at := _middle + (p - size / 2.0) / _scale
	if maxf(absf(at.x) / LAND.x, absf(at.y) / LAND.y) > 0.5:
		return
	if all.size() >= MARKS:
		all.remove_at(0)
	all.append([snappedf(at.x, 0.1), snappedf(at.y, 0.1)])
	Sound.play("ui_select", -6.0)
	_after_mark()


func _after_mark() -> void:
	_signs.queue_redraw()
	marked.emit()


func _bell_at(p: Vector2) -> int:
	for i: int in Game.state.shrines:
		var q: Array = valley.land.shrines[i]
		if spot(q[1], q[3]).distance_to(p) < 24.0:
			return i
	return -1


func _process(dt: float) -> void:
	if _scale == 0.0 or still:
		return
	var way := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	if not Game.gamepad:
		way = Input.get_vector("left", "right", "forward", "back")
	var near := 0.0
	for pad in Input.get_connected_joypads():
		near += Input.get_joy_axis(pad, JOY_AXIS_TRIGGER_RIGHT) - Input.get_joy_axis(pad, JOY_AXIS_TRIGGER_LEFT)
	if way != Vector2.ZERO:
		_stop()
		look_at_place(_middle + way * 900.0 * dt / _scale)
	if Game.gamepad and Input.is_action_just_pressed("stow"):
		mark(size / 2.0)
	if Game.gamepad != _cross:
		_cross = Game.gamepad
		_signs.queue_redraw()
	if absf(near) > 0.15:
		_stop()
		zoom(exp(near * 1.6 * dt), size / 2.0)


## Roofs that are not of red tiles; as in tools/draw_map.py.
const ROOF := {"church": Color("4a5c8a"), "abbey": Color("4a5c8a"), "manor": Color("78344a"), "inn": Color("ce782e"), "smithy": Color("5c4a46"), "modular_fort_01": Color("78706e")}


## A house so wide, or a wall, which lies along its own length and begins at its zero.
static func roof_of(name_: String, wide: float) -> Rect2:
	return Rect2(0.0, 0.0, wide * 0.17, wide) if name_ == "modular_fort_01" else Rect2(-wide / 2.0, -wide * 0.4, wide, wide * 0.8)


func _draw_signs() -> void:
	var sheet := Rect2(_paper.position, _paper.size).intersection(Rect2(Vector2.ZERO, size))
	for q: float in [10.0, 16.0]:
		_signs.draw_rect(sheet.grow(-q), Color(INK, 0.55), false, 1.5)
	# A rose for the four winds
	var c := sheet.end - Vector2(76, 82)
	_signs.draw_arc(c, 30, 0, TAU, 48, Color(INK, 0.7), 1.5, true)
	for i in 8:
		var d := Vector2.UP.rotated(i * TAU / 8)
		var n := d.orthogonal()
		var long := 44.0 if i % 2 == 0 else 24.0
		_signs.draw_colored_polygon(PackedVector2Array([c + d * long, c + n * 6, c]), INK)
		_signs.draw_colored_polygon(PackedVector2Array([c + d * long, c, c - n * 6]), PAPER)
	_signs.draw_string(Look.font("caps"), c + Vector2(-20, -48), "N", HORIZONTAL_ALIGNMENT_CENTER, 40, 24, INK)
	# Houses, as they stand
	for q: Array in valley.wide.sites:
		if Rect2(Vector2.ZERO, size).grow(160.0 * _scale + 10.0).has_point(spot(q[1], q[3])):
			for b: Array in q[6]:
				if HOUSES.has(b[0]) and Fog.seen(b[1], b[2]):
					var wide: float = maxf(HOUSES[b[0]] * _scale, 3.4)
					_signs.draw_set_transform(spot(b[1], b[2]), -float(b[3]))
					var roof := roof_of(b[0], wide)
					_signs.draw_rect(roof.grow(1.0), INK)
					_signs.draw_rect(roof, ROOF.get(b[0], Color("b4452f")))
	_signs.draw_set_transform(Vector2.ZERO)
	# Seals first, then each name where it covers none of them
	var taken: Array[Rect2] = [Rect2(c - Vector2(46, 74), Vector2(92, 120))]
	var names: Array = []
	for i in valley.land.camps.size() if _scale > 0.3 else 0:
		var q: Array = valley.land.camps[i]
		var p := spot(q[1], q[3])
		if not Fog.seen(q[1], q[3]):
			continue
		seal(_signs, p, 14.0, "camp", CLEARED if i in Game.state.camps else CAMP)
		taken.append(Rect2(p, Vector2.ZERO).grow(16))
		if _scale > 1.1:
			names.append([q[0], p, 20, false])
	for i: int in Game.state.shrines:
		var q: Array = valley.land.shrines[i]
		var p := spot(q[1], q[3])
		seal(_signs, p, 16.0, "bell", BELL)
		taken.append(Rect2(p, Vector2.ZERO).grow(18))
		if chosen == i:
			_signs.draw_arc(p, 23, 0, TAU, 40, Look.BLOOD, 3.0, true)
		names.push_front([q[0], p, 23, chosen == i])
	for i in valley.land.shrines.size():
		var q: Array = valley.land.shrines[i]
		if not i in Game.state.shrines and maxf(absf(q[1]), absf(q[3])) > VALLEY / 2.0 and (Fog.seen(q[1], q[3]) or "town:" + String(q[0]) in Game.state.known):
			var p := spot(q[1], q[3])
			_signs.draw_circle(p, 5.0, INK)
			names.append([q[0], p, 20, false])
	if _scale < 0.3 and not 1 in Game.state.shrines:
		names.append(["Kaltental", spot(0, 300), 22, false])
	for q: Array in Waysides.signs():
		var p := spot(q[0], q[1])
		if q.size() > 5:
			# Beside the roads: small, and paler once he has been there; the smallest only from nearer by, and none over the whole country, where they would cover the roads
			if _scale < 0.09 or q[6] < 9.0 and _scale < 0.16 or not sheet.has_point(p):
				continue
			var r: float = q[6] * clampf(_scale * 2.2, 0.62, 1.25)
			seal(_signs, p, r, q[2], CLEARED if q[3] else (CAMP if q[5] in ["barricade", "burnt", "tower", "robbers"] else PLACE))
			taken.append(Rect2(p, Vector2.ZERO).grow(r))
			if _scale > (0.5 if q[6] > 9.0 else 0.9):
				names.append([q[4], p, 17, false])
			continue
		seal(_signs, p, 12.0, q[2], CLEARED if q[3] else (CAMP if q[2] == "camp" else GAME))
		taken.append(Rect2(p, Vector2.ZERO).grow(14))
		if _scale > 0.3:
			names.append([q[4], p, 20, false])
	for i in LAKES.size():
		var at := spot(valley.wide.plan.lakes[i][0], valley.wide.plan.lakes[i][1])
		if sheet.has_point(at) and _scale > 0.1 and Fog.seen(valley.wide.plan.lakes[i][0], valley.wide.plan.lakes[i][1]):
			var f := Look.font("caps")
			var tall := 20 if _scale < 0.3 else 28
			_signs.draw_string(f, at - Vector2(f.get_string_size(LAKES[i], HORIZONTAL_ALIGNMENT_LEFT, -1, tall).x / 2.0, 0), LAKES[i], HORIZONTAL_ALIGNMENT_LEFT, -1, tall, Color("e4eef0"))
	# The way he is on, as far as he can know it: dashes over what he has seen
	var on := true
	for i in way.size() - 1:
		var n := maxi(int(way[i].distance_to(way[i + 1]) * _scale / 9.0), 1)
		for k in n:
			on = not on
			var a := way[i].lerp(way[i + 1], k / float(n))
			if on and Fog.seen(a.x, a.y):
				var from := spot(a.x, a.y)
				var b := way[i].lerp(way[i + 1], (k + 1) / float(n))
				if sheet.has_point(from):
					_signs.draw_line(from, spot(b.x, b.y), Color(Look.BLOOD, 0.9), 3.0, true)
	for m: Array in Game.state.marks:
		var p := spot(m[0], m[1])
		seal(_signs, p, 14.0, "flag", MARK)
		taken.append(Rect2(p, Vector2.ZERO).grow(16))
	for i: int in Carter.STOPS:
		if i != Carter.HOME and _scale > 0.05 and Fog.seen(Carter.STOPS[i][0], Carter.STOPS[i][1]):
			var p := spot(Carter.STOPS[i][0], Carter.STOPS[i][1])
			seal(_signs, p, 9.0 if _scale < 0.3 else 12.0, "wheel", PLACE)
			taken.append(Rect2(p, Vector2.ZERO).grow(12))
	for i: int in Smuggler.NOOKS:
		if _scale > 0.05 and Smuggler.found(i):
			var p := spot(Smuggler.NOOKS[i][0], Smuggler.NOOKS[i][1])
			seal(_signs, p, 9.0 if _scale < 0.3 else 12.0, "pipe", PLACE)
			taken.append(Rect2(p, Vector2.ZERO).grow(12))
	for i: int in Stable.YARDS:
		if _scale > 0.05 and Fog.seen(Stable.YARDS[i][0], Stable.YARDS[i][1]):
			var p := spot(Stable.YARDS[i][0], Stable.YARDS[i][1])
			seal(_signs, p, 9.0 if _scale < 0.3 else 12.0, "horseshoe", PLACE)
			taken.append(Rect2(p, Vector2.ZERO).grow(12))
	var house := spot(Valley.HOME.x, Valley.HOME.z)
	seal(_signs, house, 13.0 if _scale < 0.3 else 17.0, "house", HOME)
	taken.append(Rect2(house, Vector2.ZERO).grow(16))
	names.append(["Home", house, 20, false])
	for q: Vector3 in seekers:
		var p := spot(q.x, q.z)
		seal(_signs, p, 11.0 if _scale < 0.3 else 14.0, "subtitles", TASK)
		taken.append(Rect2(p, Vector2.ZERO).grow(14))
	for q: Vector3 in tasks:
		var p := spot(q.x, q.z)
		seal(_signs, p, 15.0, "quests", TASK)
		taken.append(Rect2(p, Vector2.ZERO).grow(17))
	if goal != Vector3.INF and goal.y > -50.0:
		var p := spot(goal.x, goal.z)
		seal(_signs, p, 19.0, "story", Look.BLOOD)
		taken.append(Rect2(p, Vector2.ZERO).grow(21))
	if not aim.is_empty() and aim[0] != Vector3.INF and aim[0].y > -50.0:
		_signs.draw_arc(spot(aim[0].x, aim[0].z), 23.0, 0, TAU, 40, Look.BLOOD, 2.5, true)
	if player and player.global_position.y > -50.0:
		var p := spot(player.global_position.x, player.global_position.z)
		you(_signs, p, player.facing)
		taken.append(Rect2(p, Vector2.ZERO).grow(20))
	if Game.gamepad and not still:
		for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			_signs.draw_line(size / 2.0 + d * 7.0, size / 2.0 + d * 20.0, Look.BLOOD, 2.5, true)
	for q: Array in names:
		if sheet.has_point(q[1]):
			_name(q[0], q[1], q[2], q[3], taken, sheet)


## A name on a slip of paper: under its seal, or above, right or left of it if that is free.
func _name(text: String, p: Vector2, tall: int, lit: bool, taken: Array[Rect2], sheet: Rect2) -> void:
	var f := Look.font("caps")
	var s := Vector2(f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, tall).x + 18, tall + 6)
	var best := Rect2()
	for at: Vector2 in [Vector2(-s.x / 2, 21), Vector2(-s.x / 2, -21 - s.y), Vector2(23, -s.y / 2), Vector2(-23 - s.x, -s.y / 2), Vector2(-s.x / 2, 44), Vector2(-s.x / 2, -44 - s.y)]:
		var r := Rect2(p + at, s)
		if sheet.grow(-18).encloses(r) and not taken.any(func(o: Rect2) -> bool: return o.intersects(r)):
			best = r
			break
	if best.size == Vector2.ZERO:
		return
	taken.append(best)
	_signs.draw_rect(best, Look.BLOOD if lit else Color(PAPER, 0.92))
	_signs.draw_rect(best, Color(INK, 0.7), false, 1.5)
	_signs.draw_string(f, best.position + Vector2(9, (s.y + f.get_ascent(tall) - f.get_descent(tall)) / 2.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, tall, Look.BONE if lit else INK)


## A wax seal with a sign pressed into it.
static func seal(c: CanvasItem, at: Vector2, r: float, id: String, wax: Color) -> void:
	c.draw_circle(at, r + 1.5, INK, true, -1, true)
	c.draw_circle(at, r - 1.0, wax, true, -1, true)
	Look.sign(c, id, at, r * 0.70, Color("f6ead2") if wax.get_luminance() < 0.3 else INK)


## The arrow that stands for the player.
static func you(c: CanvasItem, p: Vector2, facing: float) -> void:
	var d := Vector2(sin(facing), cos(facing))
	var n := Vector2(-d.y, d.x)
	for q: Array in [[1.45, INK], [1.0, Color.WHITE]]:
		var z: float = q[0]
		c.draw_colored_polygon(PackedVector2Array([p + d * 16 * z, p - d * 10 * z + n * 10 * z, p - d * 5 * z, p - d * 10 * z - n * 10 * z]), q[1])
