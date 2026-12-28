class_name Journey
extends Control
## The way between two places, told on the map: he himself, as small as a carved piece on a board, walks along the road (or sits on the
## wagon), the clouds part before him, the hours pass, and now and then something stops him. Menu.journey() lays it over everything.

## {"at": where he stands now (Vector3.INF: arrived), "foes": who has stopped him}
signal done(end: Dictionary)

## Metres an hour on the road.
const PACE := {"foot": 6000.0, "wagon": 12000.0}
## Seconds that the shortest and the longest way take, and metres of the longest.
const SHORT := 4.0
const LONG := 12.0
const FAR := 26000.0
## What can happen on the way: how he travels when it does ("" for either way), a sign, what it is, what he sees, and what he can do: [words, sign, id].
const MISHAPS := {
	"robbers": ["", "camp", "Masks on the road", "Two of them stand in the middle of the road and do not move aside. A third is sitting in a tree, and thinks that nobody has seen him.",
		[["Take up the axe", "axe_1", "fight"], ["Throw them some coins", "coins", "pay"], ["Run for the trees", "r4", "run"]]],
	"storm": ["", "winter", "The White Wind", "First the far side of the valley is gone, then the near one, then your own hand.",
		[["Wait behind a rock until it is over", "hour", "shelter"], ["Bend your head and go on", "peak", "press"]]],
	"wheel": ["wagon", "wheel", "A broken wheel", "The wagon sits down on one side like a tired cow. Sepp looks at the wheel, and then he looks at you.",
		[["Lift it with him", "fist", "lift"], ["Let him do it. You have paid", "hour", "sit_by"]]],
	"sledge": ["foot", "sledge", "Somebody needs you", "A woman stands beside a sledge that has lost a runner. Her firewood lies all over the road, and it is beginning to snow.",
		[["Help her", "hammer", "mend"], ["Wish her luck and go on", "road", "pass"]]],
	"pack": ["foot", "inventory", "Something in the snow", "A pack, tied shut and nearly snowed in. There are no tracks that lead to it, and none that lead away.",
		[["Open it", "inventory", "open"], ["Leave it where it is", "road", "pass"]]],
	"wolves": ["", "paw", "Wolves", "They keep level with you behind the trees. Whenever you look, there is one more of them.",
		[["Light a torch and go slowly", "pyre", "torch"], ["Throw them your meat", "venison", "feed"], ["Do not stop, do not look round", "r4", "dash"]]],
	"tree": ["", "log", "A fir across the road", "It has come down in the night, roots and all, and it lies exactly where the road is narrowest.",
		[["Cut a way through", "axe_2", "cut"], ["Look for a way round", "road", "round"]]],
	"fire": ["foot", "pyre", "A fire beside the road", "Three carters sit round it, and one of them moves up without a word. Something is in the pot.",
		[["Sit down with them", "soup", "sit_down"], ["Thank them and go on", "road", "pass"]]],
}
const MEAT := ["venison", "hare"]
## What has to happen next, for a test: "" is chance, "none" is nothing.
static var fate := ""

var wilds: Wilds
var by := "foot"
var goal := ""
var way: PackedVector2Array
var free := false      # the story lets the hours pass
var fare := 0
var _chart := Chart.new()
var _marks := Control.new()
var _light := ColorRect.new()
var _stand: SubViewportContainer
var _cam: Camera3D
var _rig := Node3D.new()
var _him: Person
var _mare: Steed
var _panel: PanelContainer
var _left: Label
var _clock: Label
var _haste: Control
var _at := 0.0
var _long := 0.0
var _pace := 0.0
var _step := 0.0
var _turn := 0.0
var _seen := 0.0
var _hurry := false
var _halted := false
var _over := false
## Along the way, in metres: what happens there.
var _due := []


## The way there, how he goes, what is written about it.
static func make(wilds_: Wilds, way_: PackedVector2Array, by_: String, goal_: String, fare_ := 0) -> Journey:
	var j := Journey.new()
	j.wilds = wilds_
	j.way = way_
	j.by = by_
	j.goal = goal_
	j.fare = fare_
	return j


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	free = wilds.time_is_his()
	_long = maxf(Track.length(way), 1.0)
	_pace = _long / lerpf(SHORT, LONG, clampf(_long / FAR, 0.0, 1.0))
	_plan()
	_chart.valley = wilds.valley
	_chart.still = true
	_chart.way = way
	_chart.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(Look.fill(_chart))
	_light.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_light.color = Color.WHITE
	var mix_ := CanvasItemMaterial.new()
	mix_.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
	_light.material = mix_
	_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marks.draw.connect(_draw_tracks)
	add_child(Look.fill(_marks))
	add_child(Look.fill(_light))
	_carve()
	_words()
	await get_tree().process_frame
	if is_inside_tree():
		# The map takes a scale of its own first
		_chart.zoom(1.0, size / 2.0)
		_chart.zoom(size.y / clampf(_long * 0.55, 3800.0, 8200.0) / _chart._scale, size / 2.0)
		_go(0.0)


func _exit_tree() -> void:
	get_tree().root.disable_3d = false


## Where on the way something will happen, if it does: on the open road, not at anybody's door.
func _plan() -> void:
	if fate == "none" or Game.state.mission < 1:
		return
	for part: Vector2 in [Vector2(0.22, 0.50), Vector2(0.56, 0.80)]:
		if fate == "" and randf() > (clampf(_long / 8000.0, 0.0, 0.7) if part.x < 0.5 else (0.35 if _long > 14000.0 else 0.0)) or _long < 1200.0 or fate != "" and not _due.is_empty():
			continue
		for go in 14:
			var s := _long * randf_range(part.x, part.y)
			if _open(_point(s)):
				_due.append([s, fate if fate != "" else _which()])
				break


func _open(p: Vector2) -> bool:
	return maxf(absf(p.x), absf(p.y)) > Terrain.HALF + 60.0 \
		and wilds.valley.wide.plan.places.all(func(q: Array) -> bool: return p.distance_to(Vector2(q[1], q[3])) > q[4] + 170.0) \
		and Waysides.steads().all(func(q: Array) -> bool: return p.distance_to(Vector2(q[1], q[3])) > q[4] + 45.0) \
		and Waysides.CAMPS.all(func(q: Array) -> bool: return p.distance_to(Vector2(q[1], q[2])) > 170.0)


func _which() -> String:
	var night := Town.hour() < 6.5 or Town.hour() > 17.5
	var list := []
	for id: String in MISHAPS:
		if MISHAPS[id][0] in ["", by] and not (id == "robbers" and Game.state.mission < 2) and not _due.any(func(q: Array) -> bool: return q[1] == id):
			list.append_array([id, id, id] if id == "robbers" and night else ([id, id] if id in ["robbers", "wolves"] else [id]))
	return list.pick_random()


func _point(s: float) -> Vector2:
	for i in way.size() - 1:
		var d := way[i].distance_to(way[i + 1])
		if s <= d and d > 0.0:
			return way[i].lerp(way[i + 1], maxf(s, 0.0) / d)
		s -= d
	return way[-1]


# ---- The piece on the board ----

## He as he is dressed now, on a turned foot of wood with a brass rim; or the wagon with him on the seat.
func _carve() -> void:
	var riding := by == "wagon"
	var foot := Node3D.new()
	_rig.add_child(foot)
	_him = Person.create("matthias")
	_him.armor([Game.state.body, Game.state.arms].filter(func(q: String) -> bool: return q != ""))
	_him.settled = 0.0
	_him.indoors = true
	for r: Array in [[0.0, 0.10, "wood", Color("5a3a22")], [0.10, 0.045, "brass", Color("c79a55")]]:
		var m := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.height = r[1]
		c.top_radius = 1.0 if r[2] == "wood" else 0.95
		c.bottom_radius = c.top_radius + 0.04
		c.radial_segments = 96
		m.mesh = c
		var mat := StandardMaterial3D.new()
		mat.albedo_color = r[3]
		mat.metallic = 0.9 if r[2] == "brass" else 0.0
		mat.roughness = 0.34 if r[2] == "brass" else 0.55
		m.material_override = mat
		m.position.y = r[0] + r[1] / 2.0
		m.scale = Vector3(1.25, 1, 3.3) if riding else Vector3(0.62, 1, 0.62)
		foot.add_child(m)
	if riding:
		_mare = Steed.make(func(_x: float, _z: float) -> float: return 0.145)
		_mare.position = Vector3(0, 0.145, 1.75)
		foot.add_child(_mare)
		var cart := Mats.building("wagon_whole", 0.12)
		cart.position = Vector3(0, 0.145, -1.55)
		cart.rotation.y = PI
		foot.add_child(cart)
		_him.position = Vector3(0.0, 0.145 + SEAT.y, SEAT.z)
		_him.loop("sit", 0.0)
	else:
		_him.position.y = 0.145
	foot.add_child(_him)
	_stand = wilds.story.main.menu._studio(_rig, true, Vector2.ONE * (500.0 if riding else 280.0), 7.4 if riding else 2.7, Vector3.ZERO)
	_cam = _stand.find_children("*", "Camera3D", true, false)[0]
	_cam.basis = Basis(Vector3.RIGHT, -0.86)
	add_child(_stand)
	_stand.size = _stand.custom_minimum_size


## Where he sits on the wagon: the board behind the horse.
const SEAT := Vector3(0.0, 0.47, 0.02)


# ---- On the way ----

func _process(dt: float) -> void:
	# Nothing of the world is seen meanwhile, so it need not be painted
	get_tree().root.disable_3d = true
	if _chart._scale == 0.0 or _over:
		return
	_haste.modulate.a = 0.0 if _halted or _hurry else 1.0
	if not _halted:
		_go(dt * (10.0 if _hurry else 1.0))
	_stir(dt)


func _go(dt: float) -> void:
	var to := minf(_at + _pace * dt * smoothstep(-0.02, 0.06, minf(_at, _long - _at) / _long + 0.02), _long)
	if not _due.is_empty() and to >= _due[0][0]:
		to = _due[0][0]
	if free and Game.state.hour >= 0.0:
		Game.state.hour += (to - _at) / PACE[by]
	# He sees what he passes, not only where he stops
	while _seen < to:
		_seen = minf(_seen + 90.0, to)
		var q := _point(_seen)
		Fog.walk(Vector3(q.x, 0, q.y))
	_step += to - _at
	_at = to
	var p := _point(_at)
	_chart.look_at_place(p)
	_stand.position = _chart.spot(p.x, p.y) - _stand.size / 2.0
	_marks.queue_redraw()
	_left.text = "%s km" % String.num((_long - _at) / 1000.0, 1)
	var h := Town.hour()
	_clock.text = "%d:%02d" % [int(h), int(h * 6.0) % 6 * 10]
	var day := smoothstep(5.8, 8.0, h) * (1.0 - smoothstep(16.2, 18.8, h))
	_light.color = Color(0.40, 0.48, 0.70).lerp(Color.WHITE, day)
	_stand.modulate = Color(0.66, 0.72, 0.90).lerp(Color.WHITE, day)
	if not _due.is_empty() and _at >= _due[0][0]:
		_halt(_due.pop_front()[1])
	elif _at >= _long - 0.5:
		_end({"at": Vector3.INF})


## The figure's own movement: it really walks over the board of its little world, and the eye goes with it.
func _stir(dt: float) -> void:
	var a := _point(_at + _pace * 0.05)
	var b := _point(_at - _pace * 0.05)
	if a.distance_to(b) > 1.0:
		_turn = lerp_angle(_turn, atan2(a.x - b.x, a.y - b.y), 1.0 - exp(-6.0 * dt))
	_rig.rotation.y = _turn
	var speed := 0.0 if _halted else (2.2 if _mare else 1.45)
	_rig.position += Vector3(sin(_turn), 0, cos(_turn)) * speed * dt
	if _mare:
		_mare.speed = move_toward(_mare.speed, speed, dt * 4.0)
		_mare.go(dt)
	elif speed > 0.0:
		_him.go("walk_f", speed, 0.2)
	else:
		_him.loop("idle", 0.3)
	_cam.position = _rig.position + Vector3(0, 0.9, 0) + _cam.basis.z * 12.0
	_foot_t -= dt
	if speed > 0.0 and _foot_t <= 0.0:
		_foot_t = 0.36 if _mare else 0.52
		Sound.play("hoof" if _mare else "step_snow_%d" % (randi() % 4), -15.0 if _mare else -13.0, randf_range(0.94, 1.06))


var _foot_t := 0.0


## The soft shadow of the piece, and the prints or the ruts behind it.
func _draw_tracks() -> void:
	if _chart._scale == 0.0:
		return
	var gap := 13.0 / _chart._scale
	var n := int(_at / gap)
	for i in range(maxi(n - 90, 0), n):
		var s := (i + 0.5) * gap
		var p := _point(s)
		var d := (_point(s + gap) - p).normalized()
		var k := clampf((i - n + 90) / 45.0, 0.0, 1.0) * 0.72
		var at := _chart.spot(p.x, p.y)
		var side := d.orthogonal() * 3.2
		if _mare:
			for e: float in [-1.0, 1.0]:
				_marks.draw_line(at + side * e - d * 5.0, at + side * e + d * 5.0, Color(Chart.INK, k), 1.8, true)
		else:
			at += side * (1.0 if i % 2 else -1.0)
			_marks.draw_line(at - d * 2.6, at + d * 2.6, Color(Chart.INK, k), 3.4, true)
	var q := _point(_at)
	var c := _chart.spot(q.x, q.y)
	var r := Vector2(108, 76) if _mare else Vector2(50, 36)
	_marks.draw_texture_rect(Look.soft(), Rect2(c + Vector2(13, 16) - r, r * 2.0), false, Color(0, 0, 0, 0.72))


## Below: where to, how far still, what time it is, and how to be there sooner.
func _words() -> void:
	var p := Look.panel(18)
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	p.offset_bottom = -34
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 22)
	p.add_child(h)
	h.add_child(Look.pic("wheel" if by == "wagon" else "road", 38, Look.BRASS))
	h.add_child(Look.label("To " + goal, 34, Look.BONE, "caps"))
	_left = Look.label("", 26, Look.DIM)
	_left.custom_minimum_size.x = 92
	h.add_child(_left)
	h.add_child(Look.pic("glass", 30, Look.BRASS))
	_clock = Look.label("", 26, Look.DIM)
	_clock.custom_minimum_size.x = 64
	h.add_child(_clock)
	_haste = Look.hint("interact", "Hurry on", 22)
	h.add_child(_haste)
	add_child(p)


func _unhandled_input(e: InputEvent) -> void:
	if not _halted and (e.is_action_pressed("interact") or e.is_action_pressed("ui_accept") or e.is_action_pressed("pause")):
		_hurry = true
	if e.is_action_pressed("pause") or e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()


func _end(end: Dictionary) -> void:
	if _over:
		return
	_over = true
	var t := create_tween()
	t.tween_property(self, "modulate:a", 0.0, 0.35)
	t.tween_callback(func() -> void: done.emit(end))


# ---- What stops him ----

func _halt(id: String) -> void:
	_halted = true
	_hurry = false
	var q: Array = MISHAPS[id]
	Sound.play("percht_%d" % (randi() % 3) if id == "robbers" else ("wolf" if id == "wolves" else ("break" if id == "wheel" else "tell")), -6.0)
	var rows := []
	for w: Array in q[4]:
		rows.append([_price(w[0], w[2]), w[1], _can(w[2]), func() -> void: _choose(w[2])])
	_show(q[1], q[2], q[3], rows)


## A slip of paper beside the figure, with what he can do.
func _show(icon: String, title: String, words: String, rows: Array) -> void:
	if _panel:
		_panel.queue_free()
	_panel = Look.panel(30)
	add_child(_panel)
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 0.5
	_panel.anchor_bottom = 0.5
	_panel.offset_left = 200
	_panel.offset_right = 820
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	_panel.add_child(v)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 18)
	top.add_child(Look.medal(icon, 76))
	var head := Look.para(title, 36, Look.BRASS, "caps")
	head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(head)
	v.add_child(top)
	v.add_child(Look.para(words, 26))
	v.add_child(Look.gap(4))
	var first: Button
	for r: Array in rows:
		var b := Look.mark(Look.button(r[0], 27), r[1], 28)
		b.disabled = not r[2]
		b.pressed.connect(r[3])
		v.add_child(b)
		if first == null and r[2]:
			first = b
	if first:
		first.grab_focus.call_deferred()
	_panel.modulate.a = 0.0
	create_tween().tween_property(_panel, "modulate:a", 1.0, 0.25)


func _toll() -> int:
	return clampi(ceili(Game.state.coins * 0.2), 4, 40)


func _meat() -> String:
	for m: String in MEAT:
		if Game.count(m) > 0:
			return m
	return ""


func _price(words: String, what: String) -> String:
	return "%s (%d)" % [words, _toll()] if what == "pay" else words


func _can(what: String) -> bool:
	return Game.state.coins >= _toll() if what == "pay" else (_meat() != "" if what == "feed" else true)


func _later(hours: float) -> void:
	if free and Game.state.hour >= 0.0:
		Game.state.hour += hours


## Hurt on the way, but never to death: nobody dies on a map.
func _bleed(part: float) -> void:
	var p := wilds.player
	p.hp = maxf(p.hp - p.max_hp * part, minf(p.hp, p.max_hp * 0.2))


func _choose(what: String) -> void:
	Sound.play("ui_select", -6.0)
	var end := ""
	match what:
		"fight":
			_stop(["reaver", "runner"] if randf() < 0.6 else ["shield", "runner"])
			return
		"pay":
			var n := _toll()
			Game.add_coins(-n)
			Sound.play("coins", -4.0)
			end = "They count it twice. Then the road is free, and one of them wishes you a blessed Christmas. That is the worst of it."
		"run":
			if randf() < 0.45:
				_show("camp", "Not fast enough", "The one in the tree was waiting for exactly that.", [["Take up the axe", "axe_1", true, func() -> void: _stop(["runner", "runner"])]])
				return
			_later(0.7)
			end = "You run until you hear nothing but yourself. It has cost you the better part of an hour, and the road is a long way back."
		"shelter":
			_later(3.0)
			end = "Three hours with your back against a rock. When it is over, the world is new, and nobody has walked on it yet."
		"press":
			_bleed(0.25)
			end = "You have lost no time. You have lost the feeling in both feet, and some skin."
		"lift":
			_later(0.5)
			var back := ceili(fare / 3.0)
			if back > 0:
				Game.add_coins(back)
			end = "It takes half an hour and all your back. Sepp says nothing, and gives you a third of the fare."
		"sit_by":
			_later(2.0)
			end = "It takes him two hours. He whistles all the time, and always the same four notes."
		"mend":
			_later(1.0)
			Game.add_xp(30)
			Game.add_goods("bread", 1)
			end = "You carve her a new runner out of a branch. She has nothing but bread to give, and she gives it."
		"open":
			if Game.state.mission >= 2 and randf() < 0.3:
				_show("camp", "It was bait", "Straw. Somebody has filled it with straw, and somebody is laughing behind you.", [["Take up the axe", "axe_1", true, func() -> void: _stop(["runner", "runner"])]])
				return
			var gift: String = ["bread", "bread", "juniper", "sage", "schnapps"].pick_random()
			Game.add_goods(gift, 1)
			Game.add_coins(randi_range(1, 4))
			end = "%s, a few coins, and a child's mitten. You take the first two." % Rules.GOODS[gift].name
		"torch":
			_later(1.0)
			end = "They do not like it, and they do not leave. They only stay where the light ends, for a whole hour."
		"feed":
			Game.state.goods[_meat()] -= 1
			end = "Behind you there is a great noise about it. Ahead of you there is none."
		"dash":
			if randf() < 0.5:
				_bleed(0.18)
				end = "One of them tries it, and gets hold of your leg before you get hold of your axe. It limps away, and so do you."
			else:
				end = "You do not look round. When you do at last, there is nothing there but the wood."
		"cut":
			_later(0.6)
			Game.add_xp(15)
			end = "Good wood, and nobody here to burn it. After half an hour there is a gap that a cart could pass."
		"round":
			_later(1.2)
			if by == "foot":
				Game.add_goods("sage", 1)
				end = "The wood is steep and full of holes, but in one of them there is sage, green under the snow."
			else:
				end = "Sepp leads the horse, and you push. It is more than an hour before you see the road again."
		"sit_down":
			_later(1.0)
			wilds.player.hp = minf(wilds.player.hp + wilds.player.max_hp * 0.3, wilds.player.max_hp)
			end = "Barley, and something that may have been a hare. " + _heard()
		_:
			_on()
			return
	_show(_icon_of(what), "Further", end, [["Go on", "road", true, _on]])


func _icon_of(what: String) -> String:
	for id: String in MISHAPS:
		for w: Array in MISHAPS[id][4]:
			if w[2] == what:
				return w[1]
	return "road"


## At a fire one hears of places: the nearest that he does not know yet is on the map from now on.
func _heard() -> String:
	var p := _point(_at)
	var best := []
	for q: Array in wilds.valley.wide.plan.places:
		if not Fog.seen(q[1], q[3]) and not "town:" + String(q[0]) in Game.state.known and (best.is_empty() or p.distance_to(Vector2(q[1], q[3])) < p.distance_to(Vector2(best[1], best[3]))):
			best = q
	if best.is_empty():
		return "They ask you about the roads, and you know them all."
	Waysides.know("town:" + String(best[0]))
	return "They come from %s, and one of them draws the way for you in the snow." % best[0]


func _on() -> void:
	if _panel:
		_panel.queue_free()
		_panel = null
	_halted = false


func _stop(foes: Array) -> void:
	var p := _point(_at)
	var on := _point(_at + 8.0) - p
	_end({"at": Vector3(p.x, 0, p.y), "face": atan2(on.x, on.y), "foes": foes})
