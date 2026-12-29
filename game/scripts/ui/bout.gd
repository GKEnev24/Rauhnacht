class_name Bout
extends Contest
## Bare hands behind the inn, in a ring of ropes, for a few coins. Nobody is killed here. Straight punches, a wide one that everybody can
## see coming, arms before the face, a lean out of the way: whoever is out of breath stands open. Whoever goes down gets up again, once.

const R := 3.0
const REACH := 1.28
const NEAR := 0.92
## What each blow does: damage, what it costs in breath, how fast it is thrown, when it is over.
const BLOWS := {"jab": [5.0, 7.0, 1.2, 0.42], "cross": [8.0, 10.0, 1.1, 0.52], "haymaker": [16.0, 22.0, 1.3, 0.86]}
## Those who wait in the ring: name, body, what they stand, how much they hit, how often they cover, how long they rest, what they throw, how often they get up.
const MEN := [
	["Xaver the carter", "man_1", 62.0, 0.75, 0.20, 1.7, [["jab"], ["jab", "cross"], ["haymaker"]], 0],
	["Toni the tanner", "farmer_b", 74.0, 0.85, 0.30, 1.5, [["jab", "cross"], ["haymaker"], ["jab", "jab"]], 0],
	["Rupp the miner", "farmer_a", 88.0, 1.0, 0.38, 1.3, [["jab", "cross"], ["jab", "haymaker"], ["haymaker"], ["jab", "jab", "cross"]], 1],
	["Balthasar, never beaten", "soldier", 100.0, 1.1, 0.46, 1.1, [["jab", "cross", "haymaker"], ["jab", "jab", "cross"], ["cross", "haymaker"], ["haymaker"]], 1],
]


class Boxer:
	var body: Node3D
	var person: Person
	var at := Vector3.ZERO
	var hp := 100.0
	var top := 100.0
	var wind := 100.0
	var hits := 1.0
	var st := "on"
	var t := 0.0
	var ends := 0.0
	var lands := -1.0
	var push := Vector3.ZERO
	var go := Vector3.ZERO
	var rises := 1

	func enter(s: String, secs := 0.0) -> void:
		st = s
		t = 0.0
		ends = secs
		lands = -1.0

	func punch(blow: String, slow := 1.0) -> void:
		var b: Array = Bout.BLOWS[blow]
		var fast: float = b[2] * slow
		enter(blow, b[3] / slow)
		lands = Person.moves[blow].hit[0] / fast
		wind = maxf(wind - b[1], 0.0)
		person.play(blow, 0.07, fast)
		Sound.play_at("swing", body, -12.0, 1.35 if blow != "haymaker" else 0.95)

	func ready() -> bool:
		return st == "on" or st == "cover"


var here := Vector3.ZERO
var me: Boxer
var foe: Boxer
var state := "greet"
var _t := 0.0
var _lens := Camera3D.new()
var _rival: Actor
var _crowd: Array = []
var _queue := ""
var _last := -9.0
var _second := false
var _rest := 1.6
var _plan: Array = []
var _covers := 0.0
var _circle := 1.0
var _count := 0
var _pushes := 0
var _seen: Vector3
var _turn := 0.0
var _won_ := false
var _gore := [0.0, 0.0]


## The ring: eight posts, two ropes, trodden snow. People keep out of it.
static func ring(root: Node3D, ways: Waysides, i: int) -> void:
	var b: Array = Waysides.BOUTS[i]
	var tops: Array[Vector3] = []
	for k in 8:
		var a := (k + 0.5) * TAU / 8.0
		var p := ways.at(b[0] + sin(a) * (R + 0.75), b[1] + cos(a) * (R + 0.75))
		var n := StaticBody3D.new()
		n.collision_mask = 0
		root.add_child(n)
		n.global_position = p
		_part(n, _drum(0.055, 1.75, 0.048, 14), "beam", Vector3(0, 0.45, 0), Vector3(0, a, 0), 0.4)
		tops.append(p)
	for k in 8:
		var p := tops[k]
		var q := tops[(k + 1) % 8]
		var wall := StaticBody3D.new()
		wall.collision_mask = 0
		root.add_child(wall)
		wall.global_transform = Transform3D(Basis.looking_at(q - p), (p + q) / 2.0)
		var c := CollisionShape3D.new()
		var s := BoxShape3D.new()
		s.size = Vector3(0.12, 2.4, p.distance_to(q))
		c.shape = s
		wall.add_child(c)
		for high: float in [0.62, 1.12]:
			# A rope hangs a little between its posts
			var was := p + Vector3.UP * high
			for j in range(1, 7):
				var f := j / 6.0
				var now := p.lerp(q, f) + Vector3.UP * (high - 0.09 * 4.0 * f * (1.0 - f))
				var m := _part(root, _drum(0.014, was.distance_to(now) + 0.01, -1.0, 8), "rope", Vector3.ZERO)
				m.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, (now - was).normalized())), (was + now) / 2.0)
				was = now


func _ready() -> void:
	super()
	var b: Array = Waysides.BOUTS[which]
	here = ways.at(b[0], b[1])
	var up: Dictionary = ways._up["bout%d" % which]
	_rival = up.rival
	_crowd = up.crowd
	var man: Array = MEN[which]
	var out := (player.global_position - here) * Vector3(1, 0, 1)
	out = out.normalized() if out.length() > 0.5 else Vector3.FORWARD
	me = Boxer.new()
	me.body = player
	me.person = player.person
	me.at = here + out * 1.5
	foe = Boxer.new()
	foe.body = _rival
	foe.person = _rival.person
	foe.at = here - out * 1.2
	foe.hp = man[2]
	foe.top = man[2]
	foe.hits = man[3] * [0.7, 1.0, 1.25][Game.settings.difficulty]
	foe.rises = man[7]
	_gore = [me.person.gore, foe.person.gore]
	_seen = foe.at
	_rival.halt()
	_rival.watch = null
	player.control = false
	player.enter("cast")
	player.arm("")
	player.velocity = Vector3.ZERO
	player.person.gaze = _rival
	_rival.person.gaze = player
	Game.state.coins -= STAKE
	player.add_child(_lens)
	_lens.top_level = true
	_lens.fov = 52
	_lens.far = 6000
	_lens.global_transform = player.cam.global_transform
	_lens.make_current()
	for a: Actor in _crowd:
		a.watch = _rival
	for q: Boxer in [me, foe]:
		q.person.loop("fists", 0.4)
	say_words("%s spits into his hands" % man[0].get_slice(",", 0))


func _exit_tree() -> void:
	if is_instance_valid(player) and player.is_inside_tree():
		_lens.queue_free()
		player.person.gore = _gore[0]
		player.person.gaze = null
		var b: Array = Waysides.BOUTS[which]
		var spot := ways.at(b[0] + sin(b[2]) * (R + 1.9), b[1] + cos(b[2]) * (R + 1.9))
		player.global_position = spot + Vector3.UP * 0.05
		player.facing = b[2] + PI
		player.yaw = b[2]
		player.velocity = Vector3.ZERO
		player.cam.make_current()
		player.control = true
		if player.state == "cast":
			player.enter("move")
		player.refresh()
	if is_instance_valid(_rival):
		_rival.person.gaze = null
		_rival.person.gore = _gore[1]
		_rival.put(here, Waysides.BOUTS[which][2], "arms_folded")
	for a: Variant in _crowd:
		if is_instance_valid(a):
			a.watch = null


func _physics_process(dt: float) -> void:
	_t += dt
	player.t = 0.0
	if player.state != "cast" or player.fighting():
		ways.story.hud.gain("The fight is broken off. You have your stake back.", Look.DIM, "fist")
		Game.state.coins += STAKE
		finish()
		return
	match state:
		"greet":
			if _t > 1.5:
				state = "fight"
				_t = 0.0
				Sound.play("piece", 0.0, 0.5)
				say_words("")
		"fight":
			_mine(dt)
			_theirs(dt)
		"count":
			_counting()
		"over":
			if _t > 2.6:
				_settle()
				return
	_live(me, foe, dt)
	_live(foe, me, dt)
	_apart()
	for q: Boxer in [me, foe]:
		var to: Vector3 = (foe if q == me else me).at - q.at
		q.body.global_position = Vector3(q.at.x, ways.at(q.at.x, q.at.z).y, q.at.z)
		if q.st != "down":
			q.body.facing = lerp_angle(q.body.facing, atan2(to.x, to.z), minf(12.0 * dt, 1.0))
		# The player turns his body himself
		if q == foe:
			q.body.rotation.y = q.body.facing
	_look(dt)


# ---- He ----

func _mine(dt: float) -> void:
	if _pressed("interact") and _t > 0.6:
		ways.story.hud.gain("You climb out over the rope and leave the stake behind.", Look.DIM, "fist")
		finish()
		return
	for a: String in ["light", "heavy", "dodge"]:
		if _pressed(a):
			_queue = a
			_last = _t
	if _t - _last > 0.35:
		_queue = ""
	var v: Vector2 = player.bot.get("move", Vector2.ZERO) if not player.bot.is_empty() else Input.get_vector("left", "right", "forward", "back")
	var look := (foe.at - me.at).normalized()
	me.go = (look * -v.y + look.cross(Vector3.UP) * v.x) * (1.0 + 0.4 * float(player.held("sprint")))
	if not me.ready():
		return
	match _queue:
		"dodge":
			_queue = ""
			var away := me.go.normalized() if me.go.length() > 0.3 else -look
			_slip(me, away)
		"light":
			_queue = ""
			if me.wind >= 4.0:
				_second = not _second if _t - _since < 0.9 else false
				_since = _t
				me.punch("cross" if _second else "jab")
				_warned()
		"heavy":
			_queue = ""
			if me.wind >= 12.0:
				me.punch("haymaker")
				_warned()
		_:
			if player.held("parry"):
				if me.st != "cover":
					me.enter("cover")
			elif me.st == "cover":
				me.enter("on")


var _since := -9.0


func _slip(b: Boxer, away: Vector3) -> void:
	b.enter("slip", 0.42)
	b.wind = maxf(b.wind - 9.0, 0.0)
	b.push = away * 2.7
	b.person.play("slip", 0.06, 1.15)


# ---- The other ----

## He sees a blow coming as well as anybody, and now and then he has his arms up in time.
func _warned() -> void:
	if foe.ready() and me.at.distance_to(foe.at) < REACH + 0.3 and randf() < MEN[which][4] and foe.wind > 5.0:
		foe.enter("cover")
		_covers = 0.55


func _theirs(dt: float) -> void:
	var to := me.at - foe.at
	var d := to.length()
	var way := to / maxf(d, 0.01)
	_covers -= dt
	if foe.st == "cover" and _covers <= 0.0:
		foe.enter("on")
	if foe.st != "on":
		foe.go = Vector3.ZERO
		return
	if _plan.is_empty():
		# Out of reach, round him, waiting; nobody hits a man who is getting up
		_rest -= dt
		var side := way.cross(Vector3.UP) * _circle
		if randf() < dt * 0.35 or (foe.at + side - here).length() > R:
			_circle = -_circle
		foe.go = side * 0.55 + way * clampf(d - 1.65, -1.0, 1.0)
		if _rest <= 0.0 and foe.wind > 30.0 and me.st != "down":
			_plan = (MEN[which][6].pick_random() as Array).duplicate()
	elif d > REACH - 0.14:
		# He comes in, and that is what gives him away
		foe.go = way * 1.9
		_rest -= dt
		if _rest < -2.2:
			_plan = []
			_rest = 0.4
	else:
		foe.go = Vector3.ZERO
		foe.punch(_plan.pop_front(), 0.74)
		if _plan.is_empty():
			_rest = MEN[which][5] * randf_range(0.8, 1.4) * [1.25, 1.0, 0.85][Game.settings.difficulty]


# ---- Both ----

func _live(b: Boxer, o: Boxer, dt: float) -> void:
	b.t += dt
	b.push = b.push.move_toward(Vector3.ZERO, 7.0 * dt)
	b.at += b.push * dt
	var fresh := 22.0 if b.st == "on" else (9.0 if b.st == "cover" else 4.0)
	b.wind = minf(b.wind + fresh * dt, 100.0)
	match b.st:
		"on", "cover":
			var slow := 1.25 if b.st == "on" else 0.55
			var v := b.go.limit_length(1.9) * slow
			b.at += v * dt
			if b.st == "cover":
				b.person.loop("cover", 0.09)
			elif v.length() < 0.15:
				b.person.loop("fists", 0.2)
			else:
				var f := (o.at - b.at).normalized()
				var ahead := v.dot(f)
				var side := v.dot(f.cross(Vector3.UP))
				b.person.go("fists_" + (("f" if ahead > 0.0 else "b") if absf(ahead) >= absf(side) else ("r" if side > 0.0 else "l")), v.length(), 0.18)
		"down":
			pass
		_:
			if b.lands >= 0.0 and b.t >= b.lands:
				b.lands = -1.0
				_land(b, o, b.st)
			if b.t >= b.ends:
				b.enter("on")


func _land(b: Boxer, o: Boxer, blow: String) -> void:
	var to := (o.at - b.at).normalized()
	if b.at.distance_to(o.at) > REACH + 0.1 or o.st == "down":
		return
	if o.st == "slip" and o.t < 0.34:
		# Past his ear: whoever has thrown a wide one into the air stands open
		if blow == "haymaker":
			_open(b, 0.9)
		return
	var dmg: float = BLOWS[blow][0] * b.hits
	if o.st == "cover":
		# Arms up at the last moment throw the fist aside
		if o.t < 0.24 and o == me:
			Sound.play_at("block", o.body, -4.0, 1.3)
			player.shake(0.12)
			_open(b, 0.85)
			return
		o.wind -= dmg * 2.3
		o.hp -= dmg * 0.12
		Sound.play_at("block", o.body, -9.0, 0.75)
		o.push = to * 0.7
		if o.wind <= 0.0:
			o.wind = 12.0
			_open(o, 1.1)
		_check(b, o)
		return
	if o.st == "open":
		dmg *= 1.5
	o.hp -= dmg
	Sound.play_at("hit_flesh", o.body, -5.0 if blow != "haymaker" else 0.0, 1.25 if blow == "jab" else (1.05 if blow == "cross" else 0.85))
	if randf() < 0.6 or blow == "haymaker":
		Sound.play_at("grunt", o.body, -10.0, 1.0 if o == me else 0.86)
	o.person.gore = minf(o.person.gore + dmg * 0.004, 0.45)
	if o == me or blow == "haymaker":
		player.shake(0.16 if blow != "haymaker" else 0.4)
	if b == me:
		player.hitstop(0.03 if blow != "haymaker" else 0.07)
	o.push = to * (0.5 if blow != "haymaker" else 1.5)
	if blow == "haymaker":
		o.enter("hurt", 0.62)
		o.person.play("hit_head", 0.05, 0.8)
	elif o.st != "haymaker" and o.st != "open":
		# Somebody who has begun a wide one is not stopped by a tap
		o.enter("hurt", 0.24)
		o.person.play("fists_hit", 0.05, 1.3)
	_check(b, o)


## Out of breath or out of balance: the arms hang, and every blow counts half as much again.
func _open(b: Boxer, secs: float) -> void:
	b.enter("open", secs)
	b.person.play("hit_chest", 0.08, 0.45)
	if b == foe:
		_plan = []
		_rest = maxf(_rest, 0.8)


func _check(b: Boxer, o: Boxer) -> void:
	if o.hp > 0.0 or state != "fight":
		return
	o.hp = 0.0
	o.enter("down")
	o.push = (o.at - b.at).normalized() * 1.2
	o.person.play("death_2", 0.08)
	Sound.play_at("slam", o.body, -13.0, 1.25)
	Fx.snow(o.body, o.body.global_position, 26, 0.8)
	for a: Actor in _crowd:
		if randf() < 0.6:
			a.act("call")
	b.enter("on")
	b.go = Vector3.ZERO
	o.go = Vector3.ZERO
	_plan = []
	state = "count"
	_count = 0
	_pushes = 0
	_t = 0.0


const NUMBERS := ["One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine", "Out"]


func _counting() -> void:
	var b := me if me.st == "down" else foe
	var n := int(_t / 0.75)
	if b == me and (_pressed("light") or _pressed("interact")):
		_pushes += 1
	if n > _count and _count < 10:
		_count = n
		say_words(NUMBERS[_count - 1])
		Sound.play("piece", -8.0, 0.6)
	var up: bool = _count >= 7 if b == foe else _pushes >= [9, 13, 17][Game.settings.difficulty]
	if b.rises > 0 and up and _count < 10:
		b.rises -= 1
		b.hp = b.top * (0.42 if b == me else 0.34)
		b.wind = 70.0
		b.person.play("getup", 0.25, 1.15)
		b.enter("rising", 1.35)
		state = "fight"
		_t = 0.0
		_rest = 2.4
		_queue = ""
		say_words("Up again")
	elif _count >= 10:
		state = "over"
		_won_ = b == foe
		_t = 0.0
		if _won_:
			for a: Actor in _crowd:
				a.act("call")


## Two bodies do not stand in one place, and the ropes hold.
func _apart() -> void:
	var to := (foe.at - me.at) * Vector3(1, 0, 1)
	var d := to.length()
	var least := NEAR if me.st != "down" and foe.st != "down" else 1.7
	if d < least:
		var by := (to / d if d > 0.01 else Vector3.RIGHT) * (least - d)
		me.at -= by * (0.5 if me.st != "down" else 0.0)
		foe.at += by * (0.5 if foe.st != "down" else 0.0)
	for q: Boxer in [me, foe]:
		var o := (q.at - here) * Vector3(1, 0, 1)
		if o.length() > R - 0.25:
			q.at = here + o.normalized() * (R - 0.25)


## Over his shoulder, and never so fast that the ring turns round the eyes.
func _look(dt: float) -> void:
	_seen = _seen.lerp(foe.at, minf(5.0 * dt, 1.0))
	var way := (_seen - me.at) * Vector3(1, 0, 1)
	way = way.normalized() if way.length() > 0.2 else Vector3.FORWARD
	var side := way.cross(Vector3.UP)
	var ground := ways.at(me.at.x, me.at.z)
	var from := ground - way * 1.95 + side * 1.75 + Vector3.UP * 1.66
	var to := ground.lerp(ways.at(_seen.x, _seen.z), 0.55) + Vector3.UP * 1.14
	var want := Transform3D(Basis.looking_at(to - from), from)
	_lens.global_transform = _lens.global_transform.interpolate_with(want, minf((3.0 if state == "greet" else 7.0) * dt, 1.0))
	_lens.h_offset = randf_range(-1.0, 1.0) * player._shake * 0.12
	_lens.v_offset = randf_range(-1.0, 1.0) * player._shake * 0.12


func _settle() -> void:
	var hud := ways.story.hud
	var name_: String = MEN[which][0].get_slice(",", 0)
	if _won_:
		var pays := _pays("boutpaid%d" % which)
		Game.add_coins(STAKE * (2 if pays else 1))
		Game.add_xp(40)
		Sound.play("victory", -6.0)
		ways.story.moment("deed", null, ["Won", "%s is counted out" % name_, 3.6, Look.BRASS, "fist"])
		_won("bout", Waysides.BOUTS.size())
	else:
		ways.story.moment("deed", null, ["Counted out", "%s helps you to your feet and keeps the coins" % name_, 3.6, Look.DIM, "fist"])
	finish()


func _draw() -> void:
	var keys := []
	if state == "count":
		keys = [["light", "Get up"]] if me.st == "down" and me.rises > 0 else []
	elif state != "over":
		keys = [["light", "Straight"], ["heavy", "Wide"], ["parry", "Cover"], ["dodge", "Lean away"], ["interact", "Give up"]]
	_page([], keys)
	# Both names over what is left of them, and his breath
	var f := Look.font("caps")
	for q: Array in [[me, "Matthias", -1.0], [foe, MEN[which][0].get_slice(",", 0), 1.0]]:
		var b: Boxer = q[0]
		var w := 360.0
		var x: float = size.x / 2.0 + (30.0 if q[2] > 0.0 else -30.0 - w)
		var y := 176.0
		draw_texture_rect(Look.soft(), Rect2(x - 60, y - 60, w + 120, 116), false, Color(0, 0, 0, 0.75))
		draw_string(f, Vector2(x, y - 12), q[1], HORIZONTAL_ALIGNMENT_LEFT if q[2] > 0.0 else HORIZONTAL_ALIGNMENT_RIGHT, w, 25, Look.BONE)
		for l: Array in [[y, 9.0, b.hp / b.top, Look.BLOOD], [y + 14.0, 4.0, b.wind / 100.0, Color(Look.BONE, 0.7)]]:
			draw_rect(Rect2(x, l[0], w, l[1]), Color(0, 0, 0, 0.6))
			var long: float = w * clampf(l[2], 0.0, 1.0)
			draw_rect(Rect2(x if q[2] > 0.0 else x + w - long, l[0], long, l[1]), l[3])
