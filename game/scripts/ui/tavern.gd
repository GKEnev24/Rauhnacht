class_name Tavern
extends Control
## Games for coins at a candlelit table: Six Bones, the House of Fortune and Nine Men's Morris. Each table asks, waits for
## `picked`, and plays on; when the page is closed the table is simply gone, and a stake on it with it.

## An answer: a button on the side counts from 0, a place on the table from 100.
signal picked(what: int)

const PURSE := 60
const DIE := 0.034
## Which side of a die is up when it is turned like this (see die.gdshader).
const UP := {1: Vector3.UP, 6: Vector3.DOWN, 2: Vector3.RIGHT, 5: Vector3.LEFT, 3: Vector3.BACK, 4: Vector3.FORWARD}
const GAMES := {
	"bones": ["Six Bones", "dice", "Throw six dice and keep what counts: a one is 100, a five is 50, three alike a hundred times their number, three ones 1000. Every further one alike doubles it. Five in a row 500 or 750, six in a row 1500. Throw the rest again, or write down what you have. A throw in which nothing counts takes everything since the last line."],
	"house": ["The House of Fortune", "house", "Everyone throws two dice in turn. An empty room takes a coin from you; a full one gives you its coins. The wedding in the middle, seven, only ever takes. The lucky pig, two, empties every room but the wedding, and the king, twelve, empties the whole house. Four has no room."],
	"mill": ["Nine Men's Morris", "mill", "Nine pieces each. Set them down in turn, then push them along the lines. Three in a row are a mill, and a mill takes one piece from the other side. Whoever has only three left may jump anywhere. Two pieces left, or no way to move, and the game is lost."],
}
## The help beside a table: how it goes, what the second column is called, and its rows: [dice or a word, what it means].
## The worth of dice is worked out by the game itself.
const HELP := {
	"bones": [["Both of you put in the same stake. Whoever first has 3000 points takes it.",
		"On your turn you throw six dice. Click the ones you want to keep. At least one has to count.",
		"Then choose: throw the other dice again for more points, or write down what you have and end your turn.",
		"If nothing in a throw counts, all points of this turn are lost, and the dice go across. What is written down is safe.",
		"If all six dice count, you take them all up again and go on.",
		"The fewer dice you throw, the likelier it is that nothing counts. With one or two left it is often wiser to write down."], "What counts", [
		[[1], "Each one"], [[5], "Each five"], [[1, 1, 1], "Three ones"], [[2, 2, 2], "Three twos"], [[6, 6, 6], "Three sixes. Others in the same way"], [[4, 4, 4, 4], "Every further one alike doubles it"],
		[[1, 2, 3, 4, 5], "Five in a row"], [[2, 3, 4, 5, 6], "Five in a row, up to the six"], [[1, 2, 3, 4, 5, 6], "Six in a row"]]],
	"house": [["You choose what one coin on the board stands for. Then you throw two dice in turn.",
		"Add both dice up: that is the number of the room.",
		"If the room is empty, you put a coin in it. If a coin lies there, it is yours.",
		"You may stop before any throw of yours. What lies in the house then stays there."], "The rooms", [
		["2", "The lucky pig: you take everything, but not the wedding"], ["4", "Has no room. Nothing happens"], ["7", "The wedding: you always put a coin in"], ["12", "The king: you take everything, the wedding too"],
		["Others", "Empty: put a coin in. Full: take it"]]],
	"mill": [["Each of you has nine pieces. In turn you set them down on the free points.",
		"When all are set, you push one piece at a time along a line to the next free point.",
		"Three of yours in a row on a line are a mill. Each time you close one, you take a piece from the other side.",
		"Whoever has only three pieces left may jump to any free point.",
		"Whoever has two pieces left, or cannot move, has lost."], "Good to know", [
		["Open", "Move a piece out of a mill and back in, and it takes again"], ["Block", "Two of theirs in a row: put yours on the third point"], ["Room", "The points where four lines meet give the most ways to move"]]],
}

var menu: Menu
var _help: Control
var _focus: Control
var who := ""
var game := ""
var stake := 0
var side := VBoxContainer.new()
var world := Node3D.new()
var lens := Camera3D.new()
var _view := SubViewportContainer.new()
var _over := Control.new()
var _notes: Array[String] = []
var _purse := Label.new()
var _top := 0.0
## The place that was chosen last: it stays chosen when the places are drawn anew.
var _last := -1


static func sit(m: Menu, game_: String, who_: String) -> Tavern:
	var t: Tavern = {"bones": SixBones, "house": House, "mill": Mill}[game_].new()
	t.menu = m
	t.game = game_
	t.who = who_
	return t


func _ready() -> void:
	size_flags_horizontal = SIZE_EXPAND_FILL
	size_flags_vertical = SIZE_EXPAND_FILL
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 34)
	add_child(Look.fill(row))
	_view.stretch = true
	_view.size_flags_horizontal = SIZE_EXPAND_FILL
	_view.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_child(_view)
	_view.add_child(_room())
	_over.mouse_filter = MOUSE_FILTER_IGNORE
	_view.add_child(Look.fill(_over))
	var p := Look.panel(28)
	p.custom_minimum_size.x = 500
	side.add_theme_constant_override("separation", 9)
	p.add_child(side)
	row.add_child(p)
	# The view has no size before the next picture
	await _wait(0.05)
	_play()


## The table under its candle, in a world of its own.
func _room() -> SubViewport:
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.add_child(world)
	var e := WorldEnvironment.new()
	e.environment = Environment.new()
	e.environment.background_mode = Environment.BG_COLOR
	e.environment.background_color = Color("050404")
	e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.environment.ambient_light_color = Color("7d8aa8")
	e.environment.ambient_light_energy = 0.32
	e.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.environment.ssao_enabled = true
	world.add_child(e)
	var t := Mats.prop("WoodenTable_01")
	world.add_child(t)
	for m: MeshInstance3D in t.find_children("*", "MeshInstance3D", true, false):
		_top = maxf(_top, (m.transform * m.get_aabb()).end.y)
	t.position.y = -_top
	for q: Array in [["wooden_candlestick", -0.335, -0.24, 0.3, 1.0], ["brass_goblets", 0.40, -0.27, 1.1, 0.55]]:
		var o := Mats.prop(q[0])
		o.position = Vector3(q[1], 0, q[2])
		o.rotation.y = q[3]
		o.scale = Vector3.ONE * q[4]
		world.add_child(o)
	Fire.make(world, Vector3(-0.335, 0.215, -0.24), 0.07, 0.0, 1.0)
	for q: Array in [[Vector3(-0.31, 0.36, -0.18), Color("ffb066"), 0.55, 0.012], [Vector3(0.7, 0.9, 0.7), Color("ff9a55"), 0.30, 0.05]]:
		var l := OmniLight3D.new()
		l.position = q[0]
		l.light_color = q[1]
		l.light_energy = q[2]
		l.light_size = q[3]
		l.omni_range = 3.0
		l.shadow_enabled = true
		l.shadow_blur = 1.6
		world.add_child(l)
	lens.fov = 39
	world.add_child(lens)
	lens.look_at_from_position(Vector3(0, 0.74, 0.54), Vector3(0, 0, -0.005))
	return vp


## A board with something cut into it; tools/make_boards.py draws them.
func _board(name_: String, wide: float) -> void:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(wide, 0.016, wide)
	m.mesh = b
	m.position.y = 0.008
	m.material_override = Mats.shader("carved", {"albedo_tex": Mats.tex("plank_old"), "normal_tex": Mats.tex("plank_old", "n"), "cut_tex": load("res://assets/fx/board_%s.png" % name_), "wide": wide})
	world.add_child(m)


func _coin(at: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.0125
	c.bottom_radius = 0.0125
	c.height = 0.0022
	c.radial_segments = 28
	c.rings = 0
	m.mesh = c
	m.material_override = Mats.shader("coin", {"seed": randf() * 40.0})
	m.position = at
	m.rotation = Vector3(randf_range(-0.05, 0.05), randf() * TAU, randf_range(-0.05, 0.05))
	world.add_child(m)
	return m


## How it is played, over the table and as often as he likes. The game waits behind it, stake and all.
func help() -> void:
	Sound.play("ui_select", -8.0)
	if _help:
		_help.queue_free()
		_help = null
		(get_child(0) as Control).focus_behavior_recursive = FOCUS_BEHAVIOR_INHERITED
		var to: Array = [_focus] if is_instance_valid(_focus) and _focus.is_visible_in_tree() else side.get_children().filter(func(c: Node) -> bool: return c is Button and not c.disabled)
		if not to.is_empty():
			to[0].grab_focus()
		return
	_focus = get_viewport().gui_get_focus_owner()
	(get_child(0) as Control).focus_behavior_recursive = FOCUS_BEHAVIOR_DISABLED
	_help = Look.panel(34)
	_help.mouse_filter = MOUSE_FILTER_STOP
	_help.add_theme_stylebox_override("panel", Look.box(Color(0.03, 0.032, 0.038, 0.985), 34))
	add_child(Look.fill(_help))
	var q: Array = HELP[game]
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	_help.add_child(v)
	v.add_child(Look.label("How to play %s" % GAMES[game][0], 38, Look.BONE, "caps"))
	v.add_child(Look.rule())
	var row := HBoxContainer.new()
	row.size_flags_vertical = SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 56)
	v.add_child(row)
	var cols := []
	for title: String in ["How it goes", q[1]]:
		var col := VBoxContainer.new()
		col.size_flags_horizontal = SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 14)
		col.add_child(Look.label(title, 28, Look.BRASS, "caps"))
		row.add_child(col)
		cols.append(col)
	for i in q[0].size():
		cols[0].add_child(_line(Look.label(str(i + 1), 28, Look.BRASS, "text", 600), 34, q[0][i]))
	for r: Array in q[2]:
		var dice: bool = r[0] is Array
		cols[1].add_child(_line(_faces(r[0]) if dice else Look.label(r[0], 26, Look.BRASS, "text", 600), 236 if dice else 92, r[1], str(SixBones.worth(r[0])) if dice else ""))
	var b := Look.mark(Look.button("Back to the table", 28), "back", 28)
	b.size_flags_horizontal = SIZE_SHRINK_BEGIN
	b.pressed.connect(help)
	v.add_child(b)
	b.grab_focus()


func _line(first: Control, wide: float, words: String, worth_ := "") -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	first.custom_minimum_size.x = wide
	first.size_flags_vertical = SIZE_SHRINK_BEGIN
	h.add_child(first)
	var l := Look.para(words, 25)
	l.size_flags_horizontal = SIZE_EXPAND_FILL
	h.add_child(l)
	if worth_ != "":
		h.add_child(Look.label(worth_, 30, Look.BRASS, "text", 600))
	return h


## Dice as they lie on the table, seen from above.
static func _faces(v: Array) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = 36
	c.draw.connect(func() -> void:
		var bone := StyleBoxFlat.new()
		bone.bg_color = Color("ddd0b4")
		bone.set_corner_radius_all(6)
		for i in v.size():
			var o := Vector2(i * 39.0, 1.0)
			c.draw_style_box(bone, Rect2(o, Vector2(34, 34)))
			var n: int = v[i]
			var pips := [Vector2.ZERO] if n % 2 == 1 else []
			if n > 1:
				pips += [Vector2(-1, -1), Vector2(1, 1)]
			if n > 3:
				pips += [Vector2(1, -1), Vector2(-1, 1)]
			if n == 6:
				pips += [Vector2(-1, 0), Vector2(1, 0)]
			for p: Vector2 in pips:
				c.draw_circle(o + Vector2(17, 17) + p * 9.0, 3.3, Color("241a12"), true, -1, true))
	return c


## The help is closed by the same key, or by the one that would otherwise leave the table.
func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_H or _help and (e.is_action_pressed("pause") or e.is_action_pressed("ui_cancel")):
		get_viewport().set_input_as_handled()
		help()


func _wait(sec: float) -> void:
	var t := create_tween()
	t.tween_interval(sec)
	await t.finished


# ---- The page beside the table ----

func _clear() -> void:
	for c in side.get_children():
		side.remove_child(c)
		c.queue_free()


func note(words: String) -> void:
	_notes.append(words)
	if _notes.size() > 5:
		_notes.pop_front()


func _name() -> String:
	return Director.NAMES[who]


## The heading, the score, what has happened, and what can be done now. Waits for the answer.
func ask(score: Array, options: Array) -> int:
	show_page(score, options)
	return await picked


func show_page(score: Array, options := []) -> void:
	_clear()
	side.add_child(Look.label(GAMES[game][0], 38, Look.BONE, "caps"))
	side.add_child(Look.label("against %s" % _name(), 24, Look.DIM, "italic"))
	side.add_child(Look.rule())
	for s: Array in score:
		var h := HBoxContainer.new()
		var l := Look.label(s[0], 25, Look.DIM)
		l.size_flags_horizontal = SIZE_EXPAND_FILL
		h.add_child(l)
		h.add_child(Look.label(str(s[1]), 30, s[2] if s.size() > 2 else Look.BONE, "text", 600))
		side.add_child(h)
	if not score.is_empty():
		side.add_child(Look.rule())
	for i in _notes.size():
		side.add_child(Look.para(_notes[i], 23, Look.BONE if i == _notes.size() - 1 else Look.DIM))
	var push := Control.new()
	push.size_flags_vertical = SIZE_EXPAND_FILL
	side.add_child(push)
	var first: Button = null
	for i in options.size():
		var o: Array = options[i]
		var b := Look.mark(Look.button(o[1], 27), o[0], 28)
		b.disabled = o.size() > 2 and not o[2]
		b.pressed.connect(func() -> void: picked.emit(i))
		side.add_child(b)
		if first == null and not b.disabled:
			first = b
	if first and get_viewport().gui_get_focus_owner() == null:
		first.grab_focus.call_deferred()


## Places on the table that can be chosen, each with a ring round it while it is.
func places(at: Array, ids: Array, r := 34.0, marked := []) -> void:
	unplace()
	for i in at.size():
		var b := Button.new()
		for st: String in ["normal", "hover", "focus", "pressed", "hover_pressed"]:
			b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		b.size = Vector2(r, r) * 2.0
		b.position = lens.unproject_position(at[i]) - b.size / 2.0
		var on: bool = ids[i] in marked
		b.draw.connect(func() -> void:
			if b.has_focus():
				b.draw_arc(b.size / 2.0, r * 0.92, 0, TAU, 48, Look.BONE, 3.0, true)
			elif on:
				b.draw_arc(b.size / 2.0, r * 0.92, 0, TAU, 48, Look.BRASS, 3.0, true)
			else:
				b.draw_arc(b.size / 2.0, r * 0.92, 0, TAU, 48, Color(Look.BRASS, 0.28), 1.5, true))
		b.mouse_entered.connect(b.grab_focus)
		b.focus_entered.connect(func() -> void: Sound.play("ui_move", -16.0))
		b.pressed.connect(func() -> void:
			_last = ids[i]
			picked.emit(100 + ids[i]))
		_over.add_child(b)
		if ids[i] == _last and _help == null:
			b.grab_focus()
	if _over.get_child_count() > 0 and get_viewport().gui_get_focus_owner() == null:
		(_over.get_child(0) as Button).grab_focus()


func unplace() -> void:
	for c in _over.get_children():
		_over.remove_child(c)
		c.queue_free()


# ---- Money ----

## What the other side can still lose before the next chapter.
func purse() -> int:
	var p: Array = Game.state.purses.get(who, [-1, PURSE])
	return int(p[1]) if int(p[0]) == Game.state.mission else (150 if Game.has("g3") else PURSE)


func _pay(n: int) -> void:
	Game.state.purses[who] = [Game.state.mission, purse() - n]


## How much to play for: 0 when he gets up.
func bid(choices: Array) -> int:
	if purse() < choices[0]:
		note("%s turns out his pockets. He has nothing left to lose tonight." % _name())
	var rows := []
	for n: int in choices:
		rows.append(["coins", "Play for %d coins" % n, Game.state.coins >= n and purse() >= n])
	rows.append(["quit", "Leave the table"])
	if _notes.is_empty():
		_notes = [GAMES[game][2]]
	var a: int = await ask([["Your coins", Game.state.coins, Look.BRASS], ["%s's coins" % _name(), purse()]], rows)
	_notes.clear()
	return choices[a] if a < choices.size() else 0


func stakes() -> Array:
	return [5, 10, 20, 50] if Game.has("g3") else [5, 10, 20]


func settle(won: bool) -> void:
	if won:
		var n := stake + mini(roundi(stake * (1.5 if Game.has("g6") else 1.0)), purse())
		_pay(n - stake)
		Game.add_coins(n)
		Game.add_xp(30 if Game.has("g6") else 15)
		Sound.play("coins", 0.0)
		note("You win, and take %d coins off the table." % n)
	else:
		var back := ceili(stake * 0.34) if Game.has("g4") else 0
		_pay(back - stake)
		note("%s wins, and the coins go across the table." % _name() + (" He pushes %d back to you." % back if back > 0 else ""))
		if back > 0:
			Game.add_coins(back)
		Sound.play("deny", -10.0)
	stake = 0


func _play() -> void:
	pass


# ---- Dice ----

class Die extends MeshInstance3D:
	var value := 1

	func _init() -> void:
		var b := BoxMesh.new()
		b.size = Vector3.ONE * DIE
		b.subdivide_width = 7
		b.subdivide_height = 7
		b.subdivide_depth = 7
		mesh = b
		material_override = Mats.shader("die", {"half_size": DIE / 2.0, "seed": randf() * 30.0})

	## Out of the hand and over the wood, until it lies where it should with its number up.
	func throw(to: Vector3, n: int) -> Tween:
		value = n
		var lie := Quaternion(UP[n], Vector3.UP) if n != 6 else Quaternion(Vector3.RIGHT, PI)
		var end := Quaternion(Vector3.UP, randf() * TAU) * lie
		var from := Vector3(randf_range(-0.03, 0.10), 0.13, 0.36)
		var axis := (to - from).cross(Vector3.DOWN).normalized()
		var spin := randf_range(9.0, 15.0)
		var t := create_tween()
		t.tween_method(func(k: float) -> void:
			var left := pow(1.0 - k, 1.7)
			position = to.lerp(from, left) + Vector3.UP * 0.13 * pow(1.0 - k, 1.4) * absf(cos(k * PI * 3.0))
			quaternion = Quaternion(axis, -spin * left) * end, 0.0, 1.0, randf_range(0.75, 1.15))
		return t


func _cast(dice: Array, at: Array, values: Array) -> void:
	Sound.play("dice", -2.0, randf_range(0.92, 1.08))
	for i in dice.size():
		(dice[i] as Die).throw(at[i], values[i])
	await _wait(1.25)


# ---- Six Bones: who is first to the goal with six dice ----

class SixBones extends Tavern:
	const GOAL := 3000
	## How likely it is that nothing counts, by the number of dice thrown; and what a good throw brings.
	const DEAD := [0.0, 0.667, 0.444, 0.278, 0.157, 0.077, 0.031]
	const GAIN := [0.0, 75.0, 90.0, 115.0, 150.0, 210.0, 390.0]
	var dice: Array[Die] = []

	## What a set of dice is worth if all of it is kept: 0 when one of them counts for nothing.
	static func worth(v: Array) -> int:
		var n := [0, 0, 0, 0, 0, 0, 0]
		for x: int in v:
			n[x] += 1
		if v.is_empty():
			return 0
		var best := 0
		for run: Array in [[[1, 2, 3, 4, 5, 6], 1500], [[2, 3, 4, 5, 6], 750], [[1, 2, 3, 4, 5], 500]]:
			if run[0].all(func(x: int) -> bool: return n[x] > 0):
				var rest := v.duplicate()
				for x: int in run[0]:
					rest.erase(x)
				var more := worth(rest)
				if rest.is_empty() or more > 0:
					best = maxi(best, run[1] + more)
		var sum := 0
		for x in range(1, 7):
			if n[x] >= 3:
				sum += (1000 if x == 1 else x * 100) * (1 << (n[x] - 3))
			elif x == 1:
				sum += n[x] * 100
			elif x == 5:
				sum += n[x] * 50
			elif n[x] > 0:
				return best
		return maxi(best, sum)

	## Every way to keep something: [which dice, what they are worth].
	static func ways(v: Array) -> Array:
		var out := []
		for bits in range(1, 1 << v.size()):
			var pick := range(v.size()).filter(func(i: int) -> bool: return bits & (1 << i) != 0)
			var w := worth(pick.map(func(i: int) -> int: return v[i]))
			if w > 0:
				out.append([pick, w])
		return out

	## What the other side keeps, and whether it throws on: [which, worth, on].
	static func choose(v: Array, turn: int, have: int) -> Array:
		var best := []
		var most := -1.0
		for w: Array in ways(v):
			var left: int = v.size() - w[0].size()
			if left == 0:
				left = 6
			var sum: int = turn + w[1]
			var go: float = (1.0 - DEAD[left]) * (sum + GAIN[left])
			var on := have + sum < GOAL and (sum < 300 or go > sum * 1.02)
			var value := maxf(go, sum) if on else float(sum)
			if have + sum >= GOAL:
				value = 1e6
			if value > most:
				most = value
				best = [w[0], w[1], on]
		return best

	func _play() -> void:
		_board("tray", 0.52)
		for i in 6:
			var d := Die.new()
			world.add_child(d)
			dice.append(d)
			d.position = Vector3(-0.10 + 0.04 * i, 0.016 + DIE / 2, 0.19)
			d.quaternion = Quaternion(Vector3.UP, i * 1.3)
		while true:
			stake = await bid(stakes())
			if stake == 0:
				menu.shop(who)
				return
			Game.state.coins -= stake
			var mine := 0
			var theirs := 0
			while true:
				mine += await _turn(mine, theirs)
				if mine >= GOAL:
					break
				theirs += await _theirs(mine, theirs)
				if theirs >= GOAL:
					break
			settle(mine >= GOAL)

	func _score(mine: int, theirs: int, turn: int) -> Array:
		return [["Played to", GOAL], ["You", mine], [_name(), theirs], ["This turn", turn, Look.BRASS]]

	func _spots(n: int) -> Array:
		var out := []
		for i in n:
			out.append(Vector3(-0.085 + 0.085 * (i % 3) + randf_range(-0.014, 0.014), 0.016 + DIE / 2, -0.055 + 0.085 * (i / 3) + randf_range(-0.014, 0.014)))
		return out

	## Lays kept dice in a row along the edge.
	func _aside(d: Die, i: int) -> void:
		create_tween().tween_property(d, "position", Vector3(0.205, 0.016 + DIE / 2, -0.17 + 0.05 * i), 0.25).set_trans(Tween.TRANS_SINE)

	func _throw(free: Array, loaded: bool) -> Array:
		var v := []
		for d: Die in free:
			v.append(1 if loaded and d == dice[0] and randf() < 0.3 else randi_range(1, 6))
		await _cast(free, _spots(free.size()), v)
		return v

	func _turn(mine: int, theirs: int) -> int:
		var turn := 0
		var free: Array = dice.duplicate()
		var again: bool = Game.has("g1") and not has_meta("again")
		while true:
			show_page(_score(mine, theirs, turn))
			var v := await _throw(free, Game.has("g5"))
			if ways(v).is_empty():
				note("Nothing counts. %s" % ("You lose the %d of this turn." % turn if turn > 0 else "The dice go across."))
				Sound.play("deny", -10.0)
				if again and await ask(_score(mine, theirs, turn), [["g1", "Steady hand: throw them again"], ["done", "Let it go"]]) == 0:
					again = false
					set_meta("again", true)
					continue
				await _wait(1.2)
				return 0
			var keep := []
			while true:
				var w := worth(keep.map(func(i: int) -> int: return v[i]))
				var left: int = free.size() - keep.size()
				if left == 0:
					left = 6
				places(free.map(func(d: Die) -> Vector3: return d.position), range(free.size()), 40.0, keep)
				var on := "Keep %d, throw %d again" % [w, left] if w > 0 else "Choose what counts"
				if Game.has("g2") and w > 0:
					on += "  (%d%% to lose it)" % roundi(DEAD[left] * 100)
				var a: int = await ask(_score(mine, theirs, turn + w), [["dice", on, w > 0], ["done", "Write down %d" % (turn + w), w > 0]])
				if a >= 100:
					if a - 100 in keep:
						keep.erase(a - 100)
					else:
						keep.append(a - 100)
					continue
				unplace()
				turn += w
				var kept := keep.map(func(i: int) -> Die: return free[i])
				for d: Die in kept:
					_aside(d, 6 - free.size() + kept.find(d))
				free = free.filter(func(d: Die) -> bool: return d not in kept)
				if a == 1:
					note("You write down %d." % turn)
					return turn
				if free.is_empty():
					note("All six count. You take them all up again.")
					free = dice.duplicate()
				break
		return 0

	func _theirs(mine: int, theirs: int) -> int:
		var turn := 0
		var free: Array = dice.duplicate()
		while true:
			show_page(_score(mine, theirs, turn))
			await _wait(0.5)
			var v := await _throw(free, false)
			var c := choose(v, turn, theirs)
			if c.is_empty():
				note("Nothing counts for %s." % _name())
				show_page(_score(mine, theirs, 0))
				await _wait(1.2)
				return 0
			turn += c[1]
			var kept: Array = c[0].map(func(i: int) -> Die: return free[i])
			for d: Die in kept:
				_aside(d, 6 - free.size() + kept.find(d))
			free = free.filter(func(d: Die) -> bool: return d not in kept)
			if not c[2]:
				note("%s writes down %d." % [_name(), turn])
				show_page(_score(mine, theirs + turn, 0))
				await _wait(1.2)
				return turn
			note("%s keeps %d and throws again." % [_name(), c[1]])
			show_page(_score(mine, theirs, turn))
			await _wait(0.9)
			if free.is_empty():
				free = dice.duplicate()
		return 0


# ---- The House of Fortune: a board of rooms, two dice, and the coins that lie in them ----

class House extends Tavern:
	## Where each room is on the board, from its middle, as a share of its width.
	const ROOMS := {12: Vector2(0.0, -0.33), 9: Vector2(-0.30, -0.10), 10: Vector2(0.0, -0.10), 11: Vector2(0.30, -0.10), 6: Vector2(-0.30, 0.125), 7: Vector2(0.0, 0.125), 8: Vector2(0.30, 0.125), 3: Vector2(-0.30, 0.35), 2: Vector2(0.0, 0.35), 5: Vector2(0.30, 0.35)}
	const WIDE := 0.50
	var rooms := {}
	var dice: Array[Die] = []

	## What a throw does to the rooms: how many coins the thrower gets, or -1 for one he puts down.
	static func fall(n: int, full: Dictionary) -> int:
		if n == 4:
			return 0
		var got := 0
		if n == 7:
			full[7] = full.get(7, 0) + 1
			return -1
		if n in [2, 12]:
			for r: int in full.keys():
				if r != 7 or n == 12:
					got += full[r]
					full[r] = 0
			return got
		if full.get(n, 0) > 0:
			got = full[n]
			full[n] = 0
			return got
		full[n] = 1
		return -1

	func _play() -> void:
		_board("house", WIDE)
		for i in 2:
			var d := Die.new()
			world.add_child(d)
			dice.append(d)
			d.position = Vector3(0.295 + 0.045 * i, DIE / 2, 0.06)
		var full := {}
		while true:
			var worth_ := await bid([1, 2, 5])
			if worth_ == 0:
				menu.shop(who)
				return
			while true:
				if await ask(_score(worth_, full), [["dice", "Throw", Game.state.coins >= worth_], ["quit", "Take your coins and stop"]]) != 0:
					break
				await _one(true, worth_, full)
				if purse() < worth_:
					note("%s has nothing left to put in." % _name())
					break
				await _one(false, worth_, full)
			# Whoever gets up leaves what lies in the house
			for r: int in rooms:
				for c: Node3D in rooms[r]:
					c.queue_free()
			rooms.clear()
			full.clear()

	func _score(each: int, full: Dictionary) -> Array:
		var sum := 0
		for r: int in full:
			sum += full[r]
		return [["A coin stands for", each], ["Your coins", Game.state.coins, Look.BRASS], ["%s's coins" % _name(), purse()], ["In the house", sum * each]]

	func _one(me: bool, each: int, full: Dictionary) -> void:
		show_page(_score(each, full))
		var v := [randi_range(1, 6), randi_range(1, 6)]
		await _cast(dice, [Vector3(0.30 + randf_range(-0.008, 0.008), DIE / 2, 0.0), Vector3(0.325, DIE / 2, 0.08 + randf_range(-0.01, 0.01))], v)
		var n: int = v[0] + v[1]
		var name_ := "You" if me else _name()
		var got := fall(n, full)
		var s := "" if me else "s"
		if got < 0:
			_give(me, -each)
			var at: Vector2 = ROOMS[n] * WIDE
			var c := _coin(Vector3(at.x + randf_range(-0.018, 0.018), 0.017 + 0.0024 * rooms.get(n, []).size(), at.y + 0.018 + randf_range(-0.010, 0.010)))
			rooms.get_or_add(n, []).append(c)
			note("%s throw%s %d and put%s a coin in the %s." % [name_, s, n, s, "wedding" if n == 7 else "room"])
		elif got == 0:
			note("%s throw%s %d%s" % [name_, s, n, ". Four has no room." if n == 4 else ", and the house is empty."])
		else:
			_give(me, got * each)
			for r: int in rooms:
				if r == n or n == 12 or n == 2 and r != 7:
					for c: Node3D in rooms[r]:
						c.queue_free()
					rooms[r] = []
			note("%s throw%s %d and take%s %s." % [name_, s, n, s, "the coin" if got == 1 else "%d coins" % got])
		Sound.play("coins" if got > 0 else "piece", -4.0)
		show_page(_score(each, full))
		await _wait(0.7)

	## The coins of both are real from the first throw on.
	func _give(me: bool, n: int) -> void:
		if me:
			Game.state.coins += n
		else:
			_pay(-n)


# ---- Nine Men's Morris ----

class Mill extends Tavern:
	const RING := [0.21, 0.14, 0.07]
	const AT := [Vector2(-1, -1), Vector2(0, -1), Vector2(1, -1), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), Vector2(-1, 1), Vector2(-1, 0)]
	static var near: Array = []
	static var rows: Array = []
	var men := {}

	## Points are counted ring by ring, eight on each, from a corner round.
	static func _lines() -> void:
		if not near.is_empty():
			return
		for p in 24:
			var r := p / 8
			var k := p % 8
			var n := [r * 8 + (k + 1) % 8, r * 8 + (k + 7) % 8]
			if k % 2 == 1:
				if r > 0:
					n.append(p - 8)
				if r < 2:
					n.append(p + 8)
			near.append(n)
		for r in 3:
			for k in [0, 2, 4, 6]:
				rows.append([r * 8 + k, r * 8 + k + 1, r * 8 + (k + 2) % 8])
		for k in [1, 3, 5, 7]:
			rows.append([k, k + 8, k + 16])

	static func closes(b: Array, p: int, s: int) -> bool:
		return rows.any(func(l: Array) -> bool: return p in l and l.all(func(q: int) -> bool: return b[q] == s))

	## Those of one side that may be taken: none out of a mill while there are others.
	static func prey(b: Array, s: int) -> Array:
		var all := range(24).filter(func(p: int) -> bool: return b[p] == s)
		var loose := all.filter(func(p: int) -> bool: return not closes(b, p, s))
		return loose if not loose.is_empty() else all

	## Every move: [from or -1, to, taken or -1].
	static func moves(b: Array, s: int, hand: int) -> Array:
		_lines()
		var out := []
		var empty := range(24).filter(func(p: int) -> bool: return b[p] == 0)
		var steps := []
		if hand > 0:
			for to: int in empty:
				steps.append([-1, to])
		else:
			var own := range(24).filter(func(p: int) -> bool: return b[p] == s)
			for from: int in own:
				for to: int in (empty if own.size() == 3 else near[from]):
					if b[to] == 0:
						steps.append([from, to])
		for m: Array in steps:
			var c := b.duplicate()
			if m[0] >= 0:
				c[m[0]] = 0
			c[m[1]] = s
			if closes(c, m[1], s):
				for t: int in prey(c, 3 - s):
					out.append([m[0], m[1], t])
			else:
				out.append([m[0], m[1], -1])
		return out

	static func apply(b: Array, m: Array, s: int) -> Array:
		var c := b.duplicate()
		if m[0] >= 0:
			c[m[0]] = 0
		c[m[1]] = s
		if m[2] >= 0:
			c[m[2]] = 0
		return c

	static func value(b: Array, s: int) -> int:
		var sum := 0
		for p in 24:
			if b[p] != 0:
				var free := 0
				for q: int in near[p]:
					free += int(b[q] == 0)
				sum += (30 + free) * (1 if b[p] == s else -1)
		for l: Array in rows:
			var mine := 0
			var other := 0
			for p: int in l:
				mine += int(b[p] == s)
				other += int(b[p] == 3 - s)
			if other == 0:
				sum += [0, 0, 7, 12][mine]
			elif mine == 0:
				sum -= [0, 0, 7, 12][other]
		return sum

	static func search(b: Array, s: int, hands: Array, deep: int, low: int, high: int) -> int:
		if hands[s - 1] == 0 and b.count(s) < 3:
			return -9000 - deep
		if deep == 0:
			return value(b, s)
		var l := moves(b, s, hands[s - 1])
		if l.is_empty():
			return -9000 - deep
		for m: Array in l:
			var h := hands.duplicate()
			h[s - 1] = maxi(h[s - 1] - 1, 0)
			low = maxi(low, -search(apply(b, m, s), 3 - s, h, deep - 1, -high, -low))
			if low >= high:
				break
		return low

	## The other side looks a move or two ahead, and does not always see the best one.
	static func think(b: Array, s: int, hands: Array) -> Array:
		var best := []
		var most := -1000000
		for m: Array in moves(b, s, hands[s - 1]):
			var h := hands.duplicate()
			h[s - 1] = maxi(h[s - 1] - 1, 0)
			var v := -search(apply(b, m, s), 3 - s, h, 1, -1000000, 1000000) + randi_range(0, 6)
			if v > most:
				most = v
				best = m
		return best

	static func place(p: int) -> Vector3:
		var a: Vector2 = AT[p % 8] * RING[p / 8]
		return Vector3(a.x, 0.016, a.y)

	func _man(s: int, i: int) -> MeshInstance3D:
		var m := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.0145
		c.bottom_radius = 0.0165
		c.height = 0.011
		c.rings = 0
		m.mesh = c
		m.material_override = Mats.shader("man_white" if s == 1 else "man_black", {} if s == 1 else {"horn": 1.0, "tint": Color(0.10, 0.07, 0.05)})
		m.position = Vector3((-0.30 if s == 1 else 0.30), 0.0055, -0.17 + 0.042 * i)
		world.add_child(m)
		return m

	func _play() -> void:
		_lines()
		_board("mill", 0.50)
		while true:
			stake = await bid(stakes())
			if stake == 0:
				menu.shop(who)
				return
			Game.state.coins -= stake
			var end := await _match()
			if end == 0:
				Game.add_coins(stake)
				note("Round and round. You shake hands, and each takes his own back.")
				stake = 0
			else:
				settle(end == 1)

	func _score(b: Array, hands: Array) -> Array:
		return [["For", "%d coins" % stake], ["Your pieces, bone", b.count(1) + hands[0]], ["%s's, horn" % _name(), b.count(2) + hands[1]], ["Still in your hand", hands[0]]]

	func _match() -> int:
		for k: Variant in men:
			men[k].queue_free()
		men.clear()
		var piles := [[], []]
		for i in 9:
			piles[0].append(_man(1, i))
			piles[1].append(_man(2, i))
		var b := []
		b.resize(24)
		b.fill(0)
		var hands := [9, 9]
		var quiet := 0
		var s := 1
		note("You begin. Bone is yours.")
		var end := -1
		while end < 0:
			var l := moves(b, s, hands[s - 1])
			if hands[s - 1] == 0 and b.count(s) < 3 or l.is_empty():
				end = 3 - s
				break
			if quiet > 50:
				end = 0
				break
			var m: Array
			if s == 1:
				m = await _mine(b, hands, l)
			else:
				show_page(_score(b, hands))
				await _wait(0.6)
				m = think(b, 2, hands)
				note("%s %s%s" % [_name(), "sets one down." if m[0] < 0 else "moves.", " A mill, and one of yours is gone." if m[2] >= 0 else ""])
			var man: MeshInstance3D = piles[s - 1].pop_back() if m[0] < 0 else men[m[0]]
			men.erase(m[0])
			men[m[1]] = man
			hands[s - 1] = maxi(hands[s - 1] - 1, 0)
			var t := create_tween()
			t.tween_property(man, "position", place(m[1]) + Vector3.UP * 0.035, 0.18)
			t.tween_property(man, "position", place(m[1]) + Vector3.UP * 0.0055, 0.10)
			await t.finished
			Sound.play("piece", -4.0, randf_range(0.9, 1.1))
			quiet += 1
			if m[2] >= 0:
				quiet = 0
				men[m[2]].queue_free()
				men.erase(m[2])
			b = apply(b, m, s)
			s = 3 - s
		for p: Array in piles:
			for q: Node3D in p:
				q.queue_free()
		return end

	## His own move in up to three steps: which piece, where to, and what a mill takes.
	func _mine(b: Array, hands: Array, l: Array) -> Array:
		while true:
			var from := -1
			if hands[0] == 0:
				from = await _pick(b, hands, l.map(func(m: Array) -> int: return m[0]), "Choose a piece to move.", false)
			var to := await _pick(b, hands, l.filter(func(m: Array) -> bool: return m[0] == from).map(func(m: Array) -> int: return m[1]), "Set a piece down." if from < 0 else "Where to?", from >= 0)
			if to < 0:
				continue
			var left := l.filter(func(m: Array) -> bool: return m[0] == from and m[1] == to)
			if left.size() == 1:
				return left[0]
			var gone := await _pick(b, hands, left.map(func(m: Array) -> int: return m[2]), "A mill. Take one of theirs.", false)
			for m: Array in left:
				if m[2] == gone:
					return m
		return []

	func _pick(b: Array, hands: Array, points: Array, words: String, back: bool) -> int:
		var some := []
		for p: int in points:
			if p not in some:
				some.append(p)
		places(some.map(place), some, 26.0)
		var score := _score(b, hands)
		score.append(["Your turn", words, Look.BRASS])
		var a: int = await ask(score, [["back", "Another piece"]] if back else [])
		if _over.get_child_count() > 0 and a < 100:
			unplace()
			return -1
		unplace()
		return a - 100
