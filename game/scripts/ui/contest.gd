class_name Contest
extends Control
## What people do out of doors for a few coins: ice-stock on the lakes, a match with the crossbow, a ride or a sledge run against the hour glass.
## Runs over the game; `over` says that it has ended, one way or another.

signal over

const STAKE := 10
## How often in one chapter a place pays more than it takes.
const PAID := 1

var player: Player
var ways: Waysides
var which := 0
var _words := ""
var _shown := 0.0
var _left := false


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_PAUSABLE


## Whether it can begin; says why not.
func fits() -> bool:
	if Game.state.coins < STAKE:
		ways.story.hud.gain("You need %d coins for that." % STAKE, Look.DIM, "coins")
		return false
	return true


func say_words(s: String) -> void:
	_words = s
	_shown = 0.0


func finish() -> void:
	if not _left:
		_left = true
		over.emit()


## True while this place still gives more than the stake back, this chapter.
func _pays(key: String) -> bool:
	var had := int(Waysides.best(key))
	var n := had % 100 if had / 100 == int(Game.state.mission) else 0
	if n >= PAID:
		return false
	Game.state.records[key] = float(int(Game.state.mission) * 100 + n + 1)
	return true


## The first time that one of a kind is won everywhere is worth a skill point.
func _won(kind: String, all: int) -> void:
	var key := "%s%d" % [kind, which]
	if Waysides.found(key):
		return
	Game.state.finds.append(key)
	Game.add_coins(7)
	if Waysides.count(kind) == all:
		Game.state.points += 1
		ways.story.hud.gain("Won everywhere. A skill point", Look.BRASS, "points")


func _process(dt: float) -> void:
	_shown += dt
	queue_redraw()


## Words in the lower middle, lines of the score above them on the left, keys below.
func _page(score: Array, keys: Array) -> void:
	var c := Vector2(size.x / 2.0, size.y - 215.0)
	var f := Look.font("text")
	if _words != "":
		draw_texture_rect(Look.soft(), Rect2(c + Vector2(-420, -80), Vector2(840, 140)), false, Color(0, 0, 0, 0.9))
	if not keys.is_empty():
		# As wide as the keys and no higher: on snow a larger shade would be a hole in the ground
		var long := 0.0
		for q: Array in keys:
			long += Look.key_width(Look.key(q[0]), 28.0) + 44.0 + f.get_string_size(q[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		for i in 2:
			draw_texture_rect(Look.soft(), Rect2(c.x - keys.size() * 95.0 - 110.0, c.y + 58.0, long + 220.0, 108.0), false, Color(0, 0, 0, 0.9))
	draw_string(f, c + Vector2(-450, 0), _words, HORIZONTAL_ALIGNMENT_CENTER, 900, 30, Color(Look.BONE, clampf(_shown * 4.0, 0.0, 1.0)))
	var x := c.x - keys.size() * 95.0
	for q: Array in keys:
		var k := Look.key(q[0])
		var wide := Look.key_width(k, 28.0)
		Look.draw_key(self, k, Vector2(x + wide / 2, c.y + 112), 28.0)
		draw_string(f, Vector2(x + wide + 10, c.y + 119), q[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Look.BONE)
		x += wide + 34 + f.get_string_size(q[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	var top := Vector2(64, 330)
	if not score.is_empty():
		draw_texture_rect(Look.soft(), Rect2(top + Vector2(-180, -120), Vector2(660, 190 + 44 * score.size())), false, Color(0, 0, 0, 0.72))
	for s: Array in score:
		draw_string_outline(f, top, s[0], HORIZONTAL_ALIGNMENT_LEFT, 230, 24, 7, Color(0, 0, 0, 0.5))
		draw_string_outline(Look.font("text", 600), top + Vector2(190, 1), str(s[1]), HORIZONTAL_ALIGNMENT_RIGHT, 110, 29, 8, Color(0, 0, 0, 0.5))
		draw_string(f, top, s[0], HORIZONTAL_ALIGNMENT_LEFT, 230, 24, Color(Look.BONE, 0.9))
		draw_string(Look.font("text", 600), top + Vector2(190, 1), str(s[1]), HORIZONTAL_ALIGNMENT_RIGHT, 110, 29, s[2] if s.size() > 2 else Look.BONE)
		top.y += 42.0


func _pressed(a: String) -> bool:
	return Input.is_action_just_pressed(a) or player.bot.get("tap_" + a, false)


# ---- Things that stand there ----

static func _part(root: Node3D, mesh: Mesh, stuff: String, at: Vector3, turn := Vector3.ZERO, snow := 0.0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = Mats.surface(stuff, snow)
	m.position = at
	m.rotation = turn
	m.visibility_range_end = 200.0
	root.add_child(m)
	return m


static func _drum(r: float, h: float, r2 := -1.0, sides := 36) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r if r2 < 0.0 else r2
	c.bottom_radius = r
	c.height = h
	c.radial_segments = sides
	c.rings = 1
	return c


static func _box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


## An ice-stock: a turned disc with an iron hoop, and a handle that leans a little. Ours has a red rag round the neck.
static func stock(ours: bool) -> Node3D:
	var n := Node3D.new()
	_part(n, _drum(0.126, 0.030), "beam", Vector3(0, 0.016, 0))
	_part(n, _drum(0.137, 0.034), "iron", Vector3(0, 0.046, 0))
	_part(n, _drum(0.130, 0.020, 0.105), "beam", Vector3(0, 0.072, 0))
	_part(n, _drum(0.105, 0.016, 0.034), "beam", Vector3(0, 0.089, 0))
	var arm := Node3D.new()
	arm.position = Vector3(0, 0.094, 0)
	arm.rotation.x = 0.16
	n.add_child(arm)
	_part(arm, _drum(0.022, 0.05, 0.015, 16), "plank_old", Vector3(0, 0.02, 0))
	_part(arm, _drum(0.0145, 0.20, 0.013, 16), "plank_old", Vector3(0, 0.13, 0))
	_part(arm, _drum(0.013, 0.03, 0.021, 16), "plank_old", Vector3(0, 0.245, 0))
	_part(arm, _drum(0.021, 0.014, 0.010, 16), "plank_old", Vector3(0, 0.267, 0))
	if ours:
		_part(arm, _drum(0.0195, 0.034, 0.018, 16), "wool", Vector3(0, 0.065, 0))
	return n


## Snow that a broom has thrown aside: thirty metres along z, never the same height for long, with crumbs that rolled off it.
static func _bank(seed_: int) -> ArrayMesh:
	var n := FastNoiseLite.new()
	n.seed = seed_
	n.frequency = 1.0
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	const LONG := 300
	const ROUND := 14
	for i in LONG + 1:
		var z := i * 0.105
		var wide := 0.42 + 0.16 * n.get_noise_1d(z * 0.55) + 0.05 * n.get_noise_1d(z * 3.0 + 50.0)
		var high := (0.17 + 0.09 * n.get_noise_1d(z * 0.8 + 90.0)) * smoothstep(0.0, 0.8, minf(z, LONG * 0.105 - z))
		for k in ROUND + 1:
			var u := k / float(ROUND) * 2.0 - 1.0
			var lump := n.get_noise_2d(u * 1.7 * wide * 4.0, z * 2.6) * 0.075 + n.get_noise_2d(u * wide * 16.0, z * 10.0) * 0.030
			var hump := pow(cos(u * PI * 0.5), 1.4)
			s.set_uv(Vector2(u * wide, z))
			s.add_vertex(Vector3(u * wide + 0.10 * n.get_noise_1d(z * 0.9 + 20.0), hump * (high + lump) - 0.03 * absf(u), z))
	for i in LONG:
		for k in ROUND:
			var a := i * (ROUND + 1) + k
			for q: int in [a, a + 1, a + ROUND + 1, a + 1, a + ROUND + 2, a + ROUND + 1]:
				s.add_index(q)
	s.generate_normals()
	return s.commit()


## The lane is swept: banks of snow on both sides, a line to stand at, and a branch of fir behind the end.
static func lane(root: Node3D, at: Vector3, dir: Vector3) -> void:
	var turn := atan2(dir.x, dir.z)
	var side := dir.cross(Vector3.UP)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(at.x * 7.0)
	for s: float in [-1.0, 1.0]:
		var bank := _part(root, _bank(rng.randi()), "snow", at + side * s * (Stock.WIDE + 0.52) - dir * 1.8 + Vector3.DOWN * 0.02, Vector3(0, turn, 0))
		bank.material_override = Mats.shader("snowpack", {"albedo_tex": Mats.tex("snow"), "normal_tex": Mats.tex("snow", "n"), "white": 0.56})
	_part(root, _box(Vector3(2.2, 0.02, 0.07)), "plank_old", at + dir * 0.95 + Vector3.UP * 0.012, Vector3(0, turn, 0))


## A target of boards on two posts, painted long ago. Its middle is 1.35 m above the ground.
static func butt(root: Node3D, at: Vector3, turn: float) -> void:
	var n := Node3D.new()
	root.add_child(n)
	n.position = at
	n.rotation.y = turn
	for s: float in [-1.0, 1.0]:
		_part(n, _box(Vector3(0.10, 2.1, 0.10)), "beam", Vector3(s * 0.50, 0.95, -0.09), Vector3.ZERO, 0.4)
	_part(n, _box(Vector3(1.24, 0.09, 0.13)), "beam", Vector3(0, 2.02, -0.09), Vector3.ZERO, 1.0)
	# Straw behind, the painted face before it
	var face := MeshInstance3D.new()
	face.mesh = _drum(Match.R + 0.05, 0.09, -1.0, 48)
	face.material_override = Mats.shader("butt", {"albedo_tex": Mats.tex("plank_old"), "normal_tex": Mats.tex("plank_old", "n"), "radius": Match.R, "seed": at.x})
	face.position = Vector3(0, Match.HIGH, 0)
	face.rotation.x = PI / 2.0
	n.add_child(face)
	var wall := StaticBody3D.new()
	wall.collision_mask = 0
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(1.2, 1.7, 0.10)
	c.shape = b
	c.position = Vector3(0, 1.25, 0)
	wall.add_child(c)
	n.add_child(wall)
	wall.set_meta("butt", true)


## Where a ride begins: a post with a horseshoe over a board, and a lantern. A sledge run has a plain board.
static func post(root: Node3D, at: Vector3, turn: float, shod := true) -> void:
	var n := StaticBody3D.new()
	n.collision_mask = 0
	root.add_child(n)
	n.position = at
	n.rotation.y = turn + PI
	_part(n, _box(Vector3(0.14, 2.6, 0.14)), "beam", Vector3(0, 1.1, 0), Vector3.ZERO, 0.4)
	_part(n, _box(Vector3(0.92, 0.36, 0.05)), "plank_old", Vector3(0.22, 1.86, 0.10), Vector3(0, 0, -0.03), 0.3)
	if shod:
		var shoe := TorusMesh.new()
		shoe.inner_radius = 0.070
		shoe.outer_radius = 0.105
		shoe.rings = 28
		shoe.ring_segments = 8
		var iron := _part(n, shoe, "iron", Vector3(0, 1.46, 0.085), Vector3(PI / 2.0, 0, 0))
		iron.scale = Vector3(1, 0.45, 1.15)
	var c := CollisionShape3D.new()
	var s := CylinderShape3D.new()
	s.radius = 0.15
	s.height = 2.4
	c.shape = s
	c.position.y = 1.2
	n.add_child(c)
	_part(n, _drum(0.075, 0.17, 0.125, 14), "iron", Vector3(0, 2.46, 0))
	Fire.make(n, Vector3(0.0, 2.52, 0.0), 0.2, 2.4, 12.0)


# ---- Ice-stock ----

## Three stocks each, twice over. Whoever lies nearest to the block has three points, and two more for every other stock that lies nearer
## than the best of the other side. The block goes where it is knocked.
class Stock extends Contest:
	const LONG := 22.0
	const WIDE := 1.9
	## What the ice takes off the speed, m/s for each second.
	const DRAG := 1.3
	const SLOW := 4.7
	const FAST := 10.2
	const ROUND := 0.137

	var here := Vector3.ZERO
	var dir := Vector3.ZERO
	## Each: node, p (across, along), v, r, m, who (0 the block, 1 he, 2 the other), out
	var things: Array[Dictionary] = []
	var score := [0, 0]
	var state := "wait"
	var aim := 0.0
	var power := 0.0
	var _rise := 1.0
	var _end := 0
	var _thrown := 0
	var _t := 0.0
	var _turn := 1
	var _lens := Camera3D.new()
	var _next: Node3D
	var _hand: Vector3
	var _slide: AudioStreamPlayer3D
	var _rival: Actor

	func _ready() -> void:
		super()
		var r: Array = Waysides.RINKS[which]
		here = Vector3(r[0], ways.at(r[0], r[1]).y, r[1])
		dir = Vector3(sin(r[2]), 0, cos(r[2]))
		_rival = ways._up["rink%d" % which].rival
		player.control = false
		player.enter("cast")
		player.global_position = here + dir * 0.35 - side() * 0.42 + Vector3.UP * 0.03
		player.facing = r[2]
		player.add_child(_lens)
		_lens.top_level = true
		_lens.fov = 50
		_lens.far = 6000
		_lens.global_transform = player.cam.global_transform
		_lens.make_current()
		Game.state.coins -= STAKE
		_lay_out()

	func side() -> Vector3:
		return dir.cross(Vector3.UP)

	func _exit_tree() -> void:
		for q in things:
			q.node.queue_free()
		if _next:
			_next.queue_free()
		if is_instance_valid(player) and player.is_inside_tree():
			_lens.queue_free()
			player.cam.make_current()
			player.control = true
			if player.state == "cast":
				player.enter("move")
		if is_instance_valid(_rival):
			_rival.watch = null

	func _add(node: Node3D, p: Vector2, r: float, m: float, who: int) -> Dictionary:
		ways.add_child(node)
		var q := {"node": node, "p": p, "v": Vector2.ZERO, "r": r, "m": m, "who": who, "out": false, "spin": 0.0, "turn": 0.0}
		things.append(q)
		return q

	func _lay_out() -> void:
		for q in things:
			q.node.queue_free()
		things.clear()
		_thrown = 0
		var block := Node3D.new()
		Contest._part(block, Contest._drum(0.055, 0.075, 0.050, 20), "cutwood", Vector3(0, 0.038, 0))
		Contest._part(block, Contest._drum(0.0565, 0.014, -1.0, 20), "wool", Vector3(0, 0.05, 0))
		_add(block, Vector2(0, LONG), 0.056, 0.35, 0)
		_turn = 1 if _end == 0 else 2
		_ready_up()

	func _ready_up() -> void:
		state = "aim" if _turn == 1 else "think"
		_t = 0.0
		power = 0.0
		_rise = 1.0
		_next = Contest.stock(_turn == 1)
		ways.add_child(_next)
		_place()
		if _turn == 1:
			say_words("Hold, and let go when it is strong enough")

	func _where(p: Vector2) -> Vector3:
		return here + dir * p.y - side() * p.x

	func _place() -> void:
		for q in things:
			q.node.global_position = _where(q.p)
			q.node.rotation.y = q.turn + Waysides.RINKS[which][2]
		if _next:
			var pull := 0.0 if state != "charge" else power * 0.35
			_next.global_position = _where(Vector2(0, 0.95 - pull))
			_next.rotation.y = Waysides.RINKS[which][2] + aim

	## Speed after which it comes to rest so far away.
	static func pace(far: float) -> float:
		return sqrt(2.0 * DRAG * maxf(far, 0.1))

	func _throw(way: float, speed: float) -> void:
		_next.queue_free()
		_next = null
		var q := _add(Contest.stock(_turn == 1), Vector2(0, 0.95), ROUND, 1.0, _turn)
		q.v = Vector2(sin(way), cos(way)) * speed
		q.spin = randf_range(-1.6, 1.6)
		_slide = Sound.emitter("slide", -2.0, 60.0, false)
		q.node.add_child(_slide)
		_slide.play()
		_thrown += 1
		state = "run"
		_t = 0.0
		say_words("")
		if _turn == 1:
			player.person.play("pickup", 0.1, 1.9)
		elif is_instance_valid(_rival):
			_rival.act("pickup", 1.9)

	## What the other one does: lays his beside the block, or strikes away what lies there.
	func _think() -> void:
		var block := things[0]
		var mine := _nearest(1)
		var his := _nearest(2)
		var far: Vector2 = block.p - Vector2(0, 0.95)
		var skill: float = [1.9, 1.5, 1.15, 1.35, 1.0][which]
		if mine < 0.45 and mine < his and randf() < 0.65:
			for q in things:
				if q.who == 1 and not q.out and q.p.distance_to(block.p) == mine:
					far = q.p - Vector2(0, 0.95)
			_throw(atan2(far.x, far.y) + randfn(0.0, 0.007 * skill), pace(far.length() + 4.5))
		else:
			_throw(atan2(far.x, far.y) + randfn(0.0, 0.010 * skill), pace(far.length() - 0.22) * (1.0 + randfn(0.0, 0.022 * skill)))

	## How near the best stock of one side lies.
	func _nearest(who: int) -> float:
		var least := 99.0
		for q in things:
			if q.who == who and not q.out:
				least = minf(least, q.p.distance_to(things[0].p))
		return least

	func _physics_process(dt: float) -> void:
		_t += dt
		player.t = 0.0
		if player.state != "cast" or player.fighting():
			ways.story.hud.gain("The game is broken off. You have your stake back.", Look.DIM, "stock")
			Game.state.coins += STAKE
			finish()
			return
		if is_instance_valid(_rival):
			_rival.watch = _next if state in ["aim", "charge", "think"] else (things[-1].node if not things.is_empty() else null)
		if player.person.current != "pickup" or _t > 1.0:
			player.person.loop("idle", 0.3)
		match state:
			"aim", "charge":
				var turn := Input.get_axis("left", "right") + Input.get_axis("look_left", "look_right")
				aim = clampf(aim + turn * 0.10 * dt, -0.10, 0.10)
				if _pressed("dodge") and state == "aim":
					ways.story.hud.gain("You leave the stake on the ice.", Look.DIM, "stock")
					finish()
					return
				if state == "aim" and player.held("light") and _t > 0.4:
					state = "charge"
				elif state == "charge":
					power += _rise * dt / 1.7
					if power >= 1.0 or power <= 0.0:
						_rise = -_rise
						power = clampf(power, 0.0, 1.0)
					if not player.held("light"):
						_throw(aim + randfn(0.0, 0.002 + 0.03 * Game.tipsy()), lerpf(SLOW, FAST, power))
						aim = 0.0
			"think":
				if _t > 1.5:
					_think()
			"run":
				for i in 4:
					step(dt / 4.0)
				if things.all(func(q: Dictionary) -> bool: return q.v == Vector2.ZERO):
					state = "rest"
					_t = 0.0
					if _slide:
						_slide.stop()
					var near := _nearest(_turn)
					say_words("%.1f m from the block" % near if near < 90.0 else "Into the snow with it")
			"rest":
				if _t > 1.3:
					if _thrown >= 6:
						_count()
					else:
						_turn = 3 - _turn
						_ready_up()
			"count":
				if _t > 3.4:
					if _end < 1:
						_end += 1
						_lay_out()
					else:
						_settle()
		_place()
		_look(dt)

	## One moment on the ice.
	func step(dt: float) -> void:
		for q in things:
			if q.v == Vector2.ZERO:
				continue
			var v: float = q.v.length()
			q.v = q.v.normalized() * maxf(v - DRAG * dt, 0.0) if v > DRAG * dt else Vector2.ZERO
			q.p += q.v * dt
			q.turn += q.spin * dt * minf(v, 1.0)
			# The banks swallow what runs into them, and the block comes back to its place
			if absf(q.p.x) > WIDE - q.r * 0.3 or q.p.y > LONG + 7.0 or q.p.y < 0.0:
				q.v = Vector2.ZERO
				if q.who == 0:
					q.p = Vector2(0, LONG)
				else:
					q.out = true
		for i in things.size():
			for j in range(i + 1, things.size()):
				var a := things[i]
				var b := things[j]
				var d: Vector2 = b.p - a.p
				var gap: float = d.length() - a.r - b.r
				if gap >= 0.0 or a.out or b.out or d.length() < 0.0001:
					continue
				var n := d.normalized()
				a.p += n * gap * b.m / (a.m + b.m)
				b.p -= n * gap * a.m / (a.m + b.m)
				var hit: float = (a.v - b.v).dot(n)
				if hit <= 0.0:
					continue
				var k: float = 1.82 * hit / (a.m + b.m)
				a.v -= n * k * b.m
				b.v += n * k * a.m
				a.spin += randf_range(-2.0, 2.0)
				b.spin += randf_range(-3.0, 3.0)
				if is_inside_tree():
					Sound.play_at("clack", a.node, clampf(-16.0 + hit * 4.0, -16.0, 2.0), randf_range(0.94, 1.06) * (1.5 if a.who == 0 else 1.0), 60.0)

	## Points of one end: [his, the other's].
	static func points(all: Array) -> Array:
		var block: Vector2 = all[0].p
		var far := [[], []]
		for q: Dictionary in all:
			if q.who > 0 and not q.out:
				far[q.who - 1].append(q.p.distance_to(block))
		for f: Array in far:
			f.sort()
		if far[0].is_empty() and far[1].is_empty():
			return [0, 0]
		var first := 0 if far[1].is_empty() or not far[0].is_empty() and far[0][0] < far[1][0] else 1
		var limit: float = far[1 - first][0] if not far[1 - first].is_empty() else INF
		var out := [0, 0]
		out[first] = 1 + 2 * far[first].filter(func(d: float) -> bool: return d < limit).size()
		return out

	func _count() -> void:
		var p := points(things)
		score[0] += p[0]
		score[1] += p[1]
		state = "count"
		_t = 0.0
		Sound.play("name" if p[0] > p[1] else "drip", -6.0)
		say_words("%d points for you" % p[0] if p[0] > 0 else ("%d points for %s" % [p[1], _name()] if p[1] > 0 else "Nobody has a stock left on the ice"))

	func _name() -> String:
		return _rival.get_meta("rival") if is_instance_valid(_rival) else "the other one"

	func _settle() -> void:
		var hud := ways.story.hud
		if score[0] > score[1]:
			var pays := _pays("rinkpaid%d" % which)
			Game.add_coins(STAKE * (2 if pays else 1))
			Game.add_xp(30)
			Sound.play("victory", -6.0)
			ways.story.moment("deed", null, ["%d to %d" % score, "You win", 3.4, Look.BRASS, "stock"])
			_won("rink", Waysides.RINKS.size())
			if which == 0:
				ways.story.bark("man_2", "Beaten on my own ice. I shall say that the sun was in my eyes.")
		elif score[0] == score[1]:
			Game.add_coins(STAKE)
			hud.banner("%d to %d" % score, "Nobody wins", 3.0, Look.BONE, "stock")
		else:
			hud.banner("%d to %d" % score, "%s wins" % _name(), 3.0, Look.DIM, "stock")
			if which == 0:
				ways.story.bark("man_2", "Seventy winters, lad. The ice and I know one another.")
		Waysides.record("rink", score[0])
		finish()

	func _look(dt: float) -> void:
		var from := here - dir * 2.3 + side() * 0.35 + Vector3.UP * 1.95
		var to := _where(Vector2(sin(aim) * 14.0, 13.0))
		if state in ["run", "rest"] and not things.is_empty():
			var z: float = things[-1].p.y
			from = _where(Vector2(0.5, clampf(z - 4.2, -2.3, LONG - 5.0))) + Vector3.UP * lerpf(1.95, 2.3, clampf(z / LONG, 0.0, 1.0))
			to = _where(Vector2(0, maxf(z + 1.0, minf(z + 9.0, LONG))))
		elif state == "count":
			from = _where(Vector2(0.9, LONG - 3.0)) + Vector3.UP * 2.6
			to = _where(things[0].p)
		var k := 1.0 - exp(-(3.2 if _t > 0.02 else 60.0) * dt)
		_lens.global_position = _lens.global_position.lerp(from, k)
		var want := Basis.looking_at((to - _lens.global_position).normalized(), Vector3.UP)
		_lens.global_basis = _lens.global_basis.orthonormalized().slerp(want, k)

	func _input(e: InputEvent) -> void:
		if e is InputEventMouseMotion and state in ["aim", "charge"]:
			aim = clampf(aim + e.relative.x * 0.00022 * Game.settings.sensitivity, -0.10, 0.10)

	func _draw() -> void:
		if state == "":
			return
		_page([["You", score[0], Look.BRASS], [_name(), score[1]], ["Round", "%d of 2" % (_end + 1)], ["Stocks left", "%d" % (6 - _thrown)]], [["light", "Hold and slide"], ["dodge", "Give up"]] if state in ["aim", "charge"] else [])
		if state in ["aim", "charge"]:
			var c := Vector2(size.x / 2.0, size.y - 178.0)
			draw_rect(Rect2(c - Vector2(210, 0), Vector2(420, 10)), Color(0.02, 0.02, 0.025, 0.8))
			draw_rect(Rect2(c - Vector2(210, 0), Vector2(420 * power, 10)), Look.BRASS)
			draw_rect(Rect2(c - Vector2(210, 0), Vector2(420, 10)), Color(Look.BONE, 0.3), false, 1.0)


# ---- The shooting match ----

## Five bolts, three targets. A ring farther away counts more, and the arrow falls on its way.
class Match extends Contest:
	const FAR := [16.0, 27.0, 40.0]
	## So far to the right of the lane: every board can be seen past the one before it.
	const BESIDE := [-3.6, 0.0, 4.4]
	const WORTH := [1, 2, 3]
	const R := 0.46
	const HIGH := 1.35
	const SHOTS := 5
	const PRIZES := [[45, "Third prize", 1.3], [70, "Second prize", 1.7], [95, "The crown", 2.5]]

	var here := Vector3.ZERO
	var dir := Vector3.ZERO
	var sum := 0
	var shots := 0
	var _own := 0
	var _lent := false
	var _t := 0.0
	var _done := -1.0
	var _last := ""

	func _ready() -> void:
		super()
		var b: Array = Waysides.BUTTS[which]
		here = ways.at(b[0], b[1])
		dir = Vector3(sin(b[2]), 0, cos(b[2]))
		_own = Game.count("bolt")
		_lent = not Game.owns("crossbow")
		if _lent:
			Game.state.gear.append("crossbow")
		Game.state.goods["bolt"] = SHOTS
		Game.state.coins -= STAKE
		player.stuck.connect(_hit)
		player.yaw = b[2] + PI
		player.facing = b[2]
		player.pitch = 0.0
		say_words("Raise the crossbow. The far board counts three times")

	func _exit_tree() -> void:
		Game.state.goods["bolt"] = _own
		if _lent:
			Game.state.gear.erase("crossbow")
		if player.stuck.is_connected(_hit):
			player.stuck.disconnect(_hit)

	## Where the board of that number stands on that ground.
	static func stand(place: int, i: int) -> Vector2:
		var b: Array = Waysides.BUTTS[place]
		var way := Vector2(sin(b[2]), cos(b[2]))
		return Vector2(b[0], b[1]) + way * FAR[i] + Vector2(-way.y, way.x) * BESIDE[i]

	## What a hit so far from the middle is worth.
	static func rings(off: float) -> int:
		return clampi(10 - int(off / (R / 10.0)), 0, 10) if off < R else 0

	func _hit(at: Vector3, what: Object) -> void:
		var best := 0
		var word := "Past it"
		for i in FAR.size():
			var o := ways.at(stand(which, i).x, stand(which, i).y) + Vector3.UP * HIGH
			var d := at - o
			if absf(d.dot(dir)) < 0.4:
				var n := rings((d - dir * d.dot(dir)).length())
				if n > 0:
					best = n * WORTH[i]
					word = "%d rings on the %s board: %d" % [n, ["near", "middle", "far"][i], best]
		sum += best
		say_words(word)
		if best > 0:
			Sound.play("piece", -2.0, 0.7)
		if what is Node and (what as Node).has_meta("butt"):
			_last = word

	func _physics_process(dt: float) -> void:
		_t += dt
		if _done >= 0.0:
			_done -= dt
			if _done < 0.0:
				_settle()
			return
		shots = SHOTS - Game.count("bolt")
		if shots >= SHOTS:
			_done = 2.4
		elif ((player.global_position - here) * Vector3(1, 0, 1)).length() > 3.4 or player.fighting() or not player.alive() or player.state != "aim" and _pressed("dodge") and _t > 0.5:
			ways.story.hud.gain("You have left the line. The match is over.", Look.DIM, "target")
			finish()

	func _settle() -> void:
		var hud := ways.story.hud
		var prize := []
		for p: Array in PRIZES:
			if sum >= p[0]:
				prize = p
		if prize.is_empty():
			hud.banner("%d rings" % sum, "No prize this time", 3.0, Look.DIM, "target")
		else:
			var pays := _pays("buttspaid%d" % which)
			Game.add_coins(roundi(STAKE * prize[2]) if pays else STAKE)
			Game.add_xp(30)
			Sound.play("victory", -6.0)
			ways.story.moment("deed", null, ["%d rings" % sum, prize[1], 3.6, Look.BRASS, "target"])
			if sum >= PRIZES[1][0]:
				_won("butts", Waysides.BUTTS.size())
		if Waysides.record("butts", sum):
			hud.gain("Your best match so far", Look.BRASS, "target")
		finish()

	func _draw() -> void:
		_page([["Rings", sum, Look.BRASS], ["Bolts", SHOTS - shots], ["To win", PRIZES[0][0]], ["The crown", PRIZES[2][0]]], [["aim", "Hold to aim"], ["light", "Shoot"], ["dodge", "Leave"]] if _done < 0.0 else [])


# ---- The ride ----

## Along a road, between torches, before the sand has run out.
class Ride extends Contest:
	## Seconds for each hundred metres: gold, silver, bronze.
	const PACE := [8.3, 9.4, 11.2]
	const WIDE := 5.0

	## What it is called in the book, which road it follows from where, points of the road between two gates, and how many gates.
	var kind := "ride"
	var icon := "horseshoe"
	var way_of: Array = []
	var every := 7
	var count := 12
	var pace: Array = PACE

	var gates: Array[Vector3] = []
	var at := 0
	var clock := 0.0
	var long := 0.0
	var _torches: Array[Node3D] = []
	var _off := 0.0

	func fits() -> bool:
		return Mare.may(player)

	func _ready() -> void:
		super()
		_choose()
		for i in count + 1:
			var a: Array = way_of[i * every]
			gates.append(ways.at(a[0], a[1]))
		for i in range(1, count * every + 1):
			long += Vector2(way_of[i][0], way_of[i][1]).distance_to(Vector2(way_of[i - 1][0], way_of[i - 1][1]))
		_set_out((gates[1] - gates[0]) * Vector3(1, 0, 1))
		_light()

	func _choose() -> void:
		var q: Array = Waysides.RIDES[which]
		way_of = Waysides.road(q[1]).slice(q[2])

	func _set_out(way: Vector3) -> void:
		var mare: Mare = ways.story.main.mare
		mare.visible = true
		mare.global_position = ways.valley.terrain.ground(gates[0] - way.normalized() * 7.0)
		mare.rotation.y = atan2(way.x, way.z)
		player.yaw = mare.rotation.y + PI
		player.pitch = -0.12
		mare.wind = 1.0
		mare.blown = false
		mare.mount()
		say_words("The sand runs when you pass the first torches")

	func _exit_tree() -> void:
		for t in _torches:
			if is_instance_valid(t):
				t.queue_free()

	func mark() -> Array:
		return ["gate", gates[mini(at, count)], 1e9]

	## Torches on both sides of the next three gates.
	func _light() -> void:
		while _torches.size() < mini(at + 3, count + 1):
			var i := _torches.size()
			var way := ((gates[mini(i + 1, count)] - gates[maxi(i - 1, 0)]) * Vector3(1, 0, 1)).normalized()
			var side := way.cross(Vector3.UP)
			var n := Node3D.new()
			ways.add_child(n)
			for s: float in [-1.0, 1.0]:
				var o := gates[i] + side * s * WIDE
				Valley.torch(n, ways.at(o.x, o.z), 2.3, 0.5, 3.6, 15.0)
			_torches.append(n)

	static func allowed(metres: float, rank: int, by: Array = PACE) -> float:
		return metres / 100.0 * by[rank]

	## Off the mare one may get up again; off a sledge the run is over.
	func _lost() -> bool:
		return _off > 5.0 or player.fighting() and player.state != "ride"

	func _physics_process(dt: float) -> void:
		if at > 0:
			clock += dt
		_off = _off + dt if player.state != "ride" else 0.0
		var p := player.global_position
		var gap := ((gates[at] - p) * Vector3(1, 0, 1)).length()
		if _lost() or gap > 330.0 or not player.alive() or clock > allowed(long, 2, pace) * 1.5:
			ways.story.hud.gain("The %s is over." % ("ride" if kind == "ride" else "run"), Look.DIM, icon)
			finish()
			return
		var way := ((gates[mini(at + 1, count)] - gates[maxi(at - 1, 0)]) * Vector3(1, 0, 1)).normalized()
		var d := (p - gates[at]) * Vector3(1, 0, 1)
		if d.dot(way) > 0.0 and absf(d.dot(way.cross(Vector3.UP))) < WIDE + 1.5 and d.length() < 12.0:
			at += 1
			Sound.play("piece", -4.0, 0.8 + 0.04 * at)
			if at == 1:
				say_words("Ride!" if kind == "ride" else "Let it run!")
			elif at > 1:
				say_words("")
			if at >= 3 and is_instance_valid(_torches[at - 3]):
				_torches[at - 3].queue_free()
			if at > count:
				at = count
				_settle()
				return
			_light()

	func _settle() -> void:
		var hud := ways.story.hud
		var rank := 3
		for i in 3:
			if clock <= allowed(long, i, pace):
				rank = i
				break
		var key := kind + str(which)
		var was := Waysides.best(key)
		if was == 0.0 or clock < was:
			Game.state.records[key] = snappedf(clock, 0.01)
			if was > 0.0:
				hud.gain("Your best time here", Look.BRASS, icon)
		if rank == 3:
			hud.banner(Contest.time(clock), "Too slow for a prize", 3.0, Look.DIM, icon)
		else:
			Sound.play("victory", -4.0)
			ways.story.moment("deed", null, [Contest.time(clock), ["Gold", "Silver", "Bronze"][rank], 3.6, Look.BRASS, icon])
			# Every medal is paid once
			for i in range(2, rank - 1, -1):
				var medal := "%s%d%d" % ["medal" if kind == "ride" else kind + "_medal", which, i]
				if not Waysides.found(medal):
					Game.state.finds.append(medal)
					Game.add_coins([13, 8, 5][i])
					Game.add_xp([60, 40, 25][i])
			if rank <= 1:
				_won(kind, _all())
		finish()

	func _all() -> int:
		return Waysides.RIDES.size()

	func _keys() -> Array:
		return [["sprint", "Gallop"], ["dodge", "Get off"]]

	func _draw() -> void:
		var rank := 0
		while rank < 2 and clock > allowed(long, rank, pace):
			rank += 1
		var left := allowed(long, rank, pace) - clock
		_page([["Time", Contest.time(clock), Look.BRASS], [["Gold", "Silver", "Bronze"][rank], Contest.time(maxf(left, 0.0)), Look.BONE if left > 6.0 else Color("e0402f")], ["Torches", "%d of %d" % [at, count]]], _keys() if at < 2 else [])
		var cam := player.cam
		var q := gates[at] + Vector3.UP * 2.6
		if not cam.is_position_behind(q):
			var o := cam.unproject_position(q)
			if Rect2(Vector2(120, 120), size - Vector2(240, 420)).has_point(o):
				Look.diamond(self, o, 9.0, Look.BRASS)


# ---- Sledge runs ----

## Down a mountain road on a horn sledge. Whoever brakes too late is in the snow, and whoever brakes too often gets no prize.
class Run extends Ride:
	var sledge: Sledge

	func _choose() -> void:
		var q: Array = Waysides.RUNS[which]
		kind = "run"
		icon = "sledge"
		every = 4
		count = 11
		pace = [q[4], q[4] * 1.14, q[4] * 1.4]
		var road := Waysides.road(q[1])
		for i in every * count + 1:
			way_of.append(road[q[2] + i * q[3]])

	func _all() -> int:
		return Waysides.RUNS.size()

	func _lost() -> bool:
		return _off > 0.4

	func _set_out(way: Vector3) -> void:
		sledge = Sledge.new()
		sledge.player = player
		sledge.valley = ways.valley
		ways.add_child(sledge)
		sledge.global_position = ways.valley.terrain.ground(gates[0] - way.normalized() * 5.0)
		sledge.rotation.y = atan2(way.x, way.z)
		player.yaw = sledge.rotation.y + PI
		player.pitch = -0.16
		sledge.mount()
		say_words("Push off. The sand runs when you pass the first torches")

	func _keys() -> Array:
		return [["forward", "Push off"], ["left", "Lean left"], ["right", "Lean right"], ["back", "Brake"]]


static func time(sec: float) -> String:
	return "%d:%04.1f" % [int(sec) / 60, fmod(sec, 60.0)]
