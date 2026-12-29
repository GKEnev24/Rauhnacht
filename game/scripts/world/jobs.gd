class_name Jobs
## Paid work from the notice boards outside Kaltental: masked ones to drive off a road, parcels to carry, meat, hides and fish to
## bring. There is always more of it, one piece at a time. A piece of work is a task like those of the neighbours (folk.gd), under the
## id "job", and Game.state.job holds it as long as it lasts.

const PLACES := [0, 1, 2, 5, 7, 8, 9, 11, 12, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 28, 29, 30, 31, 32, 34, 35, 36, 37, 38, 39, 40, 41, 44, 45, 46, 48, 49]
## So many pieces of work done, and people know his name: a skill point each time.
const RANKS := {5: "A man who can be asked", 15: "A name on the road", 30: "The one they send for"}
const RAIDS := [["cage", "The Road Is Shut", "Three carts have turned back this week. There are masks beside the road, and they have a cage with them. It was empty when it was last seen. The council would like it to stay so."],
	["effigy", "They Dance at Night", "They have put up one of their straw men beside the road and dance round it when it gets dark. Whoever passes is asked to join in. Nobody who joined in has come home."],
	["tent", "A Tent Too Close", "Somebody has pitched a tent within sight of our houses. They have been counting our windows. We have been counting them, too, and we would like there to be fewer."],
	["effigy", "The Carol from the Wood", "Every evening somebody out there sings with us, one line behind. The children think that it is an echo. It is not an echo. It knows verses that we do not."],
	["cage", "The Midwife's Way", "The midwife has to use this road, by night, and alone. She says she is not afraid. We are. Please see to it before the Hubers' child decides to come."]]
const PARCELS := [["Candles for %s", "Forty candles, and they are wanted before it gets dark. Keep them dry, and do not count them. There are forty."],
	["A Letter to %s", "The seal is unbroken, and it should still be when it gets there. The one who wrote it has not much time left to hear the answer."],
	["Medicine for %s", "Three small bottles in straw. Each of them is somebody's grandfather. Do not run on the ice."],
	["A Doll for %s", "It is for a girl who has stopped speaking. Her aunt sewed it in two nights. She says it must be there before the child goes to sleep."],
	["Salt for %s", "A small sack, for the bread and for the thresholds. They have run out, and they do not want to be without it after sunset."]]
const WANTS := {"meat": ["venison", 3, "Meat for the Pot", "Eleven people more than last week, and the same pot. Any game will do. We will not ask what it was."],
	"pelt": ["hide", 3, "Something Warm", "Hides or furs, for those who came over the pass with what they had on. The tailor works for nothing. The deer will not."],
	"fish": ["trout", 3, "Fish for the Fast", "The priest says no meat before Christmas, and the hunter says no meat after it either. Bring us fish."],
	"ore": ["ore", 4, "Silver for the Thresholds", "The old women want a little silver under each door. The council laughed at them until Tuesday. Now it is paying for it."]}

static var _boards := {}


## The work he has taken on, as a list that is empty or holds one.
static func open() -> Array:
	return [] if Game.state.job.is_empty() else [Game.state.job]


static func done() -> int:
	return int(Waysides.best("jobs"))


## Seconds left to bring a parcel for the full pay, or INF.
static func left(q: Dictionary) -> float:
	return q.till - Game.state.time if q.has("till") else INF


## What it brings now. Late is better than never, and is paid accordingly.
static func pay(q: Dictionary) -> int:
	return int(q.pay) if left(q) > 0.0 else int(ceilf(q.pay * 0.5))


## A save may hold anything. Numbers come back from it as fractions.
static func sound(q: Variant, step: Variant) -> Dictionary:
	if not (q is Dictionary and q.get("name") is String and q.get("steps") is Array and q.get("icon") is String and q.get("text") is String and q.get("pay") is float and q.get("xp") is float and q.get("from") is float and step is float):
		return {}
	if q.has("till") and not q.till is float or step < 0 or step >= q.steps.size() or not int(q.from) in PLACES:
		return {}
	for s: Variant in q.steps:
		if not (s is Dictionary and s.get("next") is String):
			return {}
		if s.has("board"):
			if not (s.board is float and int(s.board) in PLACES):
				return {}
			s.board = int(s.board)
			if s.has("bring") and not (s.bring in WANTS and s.get("n") is float):
				return {}
		elif not (s.get("foes") is Array and s.foes.all(func(k: Variant) -> bool: return k is String and Rules.FOES.has(k)) and s.get("at") is Array and s.at.size() == 3 and s.at.all(func(v: Variant) -> bool: return v is float) and s.get("thing") in ["cage", "effigy", "tent"]):
			return {}
		else:
			s.at[0] = int(s.at[0])
		if s.has("n"):
			s.n = int(s.n)
	if q.has("wanted"):
		if not (q.wanted is float and q.wanted >= 0 and q.wanted < Wanted.ALL.size() and q.steps.size() == 2):
			return {}
		q.wanted = int(q.wanted)
	q.from = int(q.from)
	q.pay = int(q.pay)
	q.xp = int(q.xp)
	q.id = "job"
	q.who = ""
	return q


## Three notices hang on a board, and others tomorrow, or when one of them has been seen to.
static func offers(folk: Folk, i: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([i, int(Game.state.hour / 24.0), done()])
	var out := [_parcel(folk, i, rng), _want(i, rng)]
	var raid := _raid(folk, i, rng)
	if not raid.is_empty():
		out.push_front(raid)
	return out


## A free place beside one of the roads that lead to a board: [road, how far along, metres to the side]. Empty if there is none.
static func site(folk: Folk, i: int, rng: RandomNumberGenerator) -> Array:
	var home := Vector2(folk.places()[i][1], folk.places()[i][3])
	var roads: Array = folk.wilds.valley.wide.plan.roads
	var near := []
	for k in roads.size():
		for end: int in [0, -1]:
			if Vector2(roads[k][end][0], roads[k][end][1]).distance_to(home) < 300.0:
				near.append([k, end == 0])
	for go in 60 if not near.is_empty() else 0:
		var r: Array = near[rng.randi() % near.size()]
		# The points of a road lie some sixteen metres apart
		var part: float = rng.randf_range(400.0, 1200.0) / (roads[r[0]].size() * 15.8)
		if part > 0.8:
			continue
		var at := [r[0], part if r[1] else 1.0 - part, rng.randf_range(13.0, 20.0) * (1.0 if rng.randf() < 0.5 else -1.0)]
		if _free(folk, folk.place(at)):
			return at
	return []


static func _raid(folk: Folk, i: int, rng: RandomNumberGenerator) -> Dictionary:
	var at := site(folk, i, rng)
	if at.is_empty():
		return {}
	var t: Array = RAIDS[rng.randi() % RAIDS.size()]
	var m: int = Game.state.mission
	var kinds: Array = [["runner", "runner", "reaver"], ["reaver", "marksman", "runner"], ["shield", "runner", "runner"]] if m < 8 else [["reaver", "ringer", "runner", "runner"], ["brute", "runner", "marksman"], ["shield", "reaver", "marksman", "runner"]]
	return _job(i, t[1], t[2], "camp", 11 + mini(m, 20) / 4 + rng.randi() % 4, 75, [{"at": at, "foes": kinds[rng.randi() % kinds.size()], "thing": t[0], "next": "Clear the road near %s" % folk.places()[i][0]}, {"board": i, "next": "Fetch your pay from the board at %s" % folk.places()[i][0]}])


## Level ground, with nothing else on it.
static func _free(folk: Folk, p: Vector3) -> bool:
	var land: Terrain = folk.wilds.valley.terrain
	for k in 8:
		var a := k * TAU / 8.0
		if absf(land.height(p.x + cos(a) * 7.0, p.z + sin(a) * 7.0) - p.y) > 1.5:
			return false
	for l: Array in land.lakes:
		if Vector2((p.x - l[0]) / (l[2] + 12.0), (p.z - l[1]) / (l[3] + 12.0)).length() < 1.0:
			return false
	var flat := Vector2(p.x, p.z)
	return folk.places().all(func(q: Array) -> bool: return flat.distance_to(Vector2(q[1], q[3])) > q[4] + 70.0) \
			and Waysides.steads().all(func(q: Array) -> bool: return flat.distance_to(Vector2(q[1], q[3])) > 70.0) \
			and Waysides.CAMPS.all(func(q: Array) -> bool: return flat.distance_to(Vector2(q[1], q[2])) > 110.0) and folk.TASKS.all(func(q: Dictionary) -> bool: return q.steps.all(func(s: Dictionary) -> bool: return not s.has("at") or folk.place(s.at).distance_to(p) > 90.0))


static func _parcel(folk: Folk, i: int, rng: RandomNumberGenerator) -> Dictionary:
	var here := Vector2(folk.places()[i][1], folk.places()[i][3])
	var far := func(k: int) -> float: return here.distance_to(Vector2(folk.places()[k][1], folk.places()[k][3]))
	var others := PLACES.filter(func(k: int) -> bool: return k != i)
	others.sort_custom(func(a: int, b: int) -> bool: return far.call(a) < far.call(b))
	var close := others.slice(0, 3).filter(func(k: int) -> bool: return far.call(k) < 6500.0)
	var to: int = close[rng.randi() % close.size()] if not close.is_empty() else others[0]
	var t: Array = PARCELS[rng.randi() % PARCELS.size()]
	var q := _job(i, t[0] % folk.places()[to][0], t[1], "letter", 6 + int(far.call(to) / 600.0), 50, [{"board": to, "next": "Carry it to the board at %s" % folk.places()[to][0]}])
	# On foot along the road without a rest, or on the mare with time to spare
	q.time = far.call(to) * 1.3 / 6.5 + 60.0
	return q


static func _want(i: int, rng: RandomNumberGenerator) -> Dictionary:
	var kind: String = WANTS.keys()[rng.randi() % WANTS.size()]
	var w: Array = WANTS[kind]
	var n: int = w[1] + rng.randi() % 3
	var what: String = {"meat": "pieces of game", "pelt": "hides or furs", "fish": "fish", "ore": "pieces of silver ore"}[kind]
	return _job(i, w[2], w[3], w[0], n * {"meat": 4, "pelt": 5, "fish": 4, "ore": 3}[kind], 55, [{"bring": kind, "n": n, "board": i, "next": "Bring %d %s to the board" % [n, what]}])


static func _job(from: int, name: String, text: String, icon: String, coins: int, xp: int, steps: Array) -> Dictionary:
	return {"id": "job", "who": "", "from": from, "name": name, "text": text, "icon": icon, "pay": coins, "xp": xp, "steps": steps}


static func take(folk: Folk, q: Dictionary) -> void:
	if q.has("time"):
		q.till = Game.state.time + q.time
	Game.state.job = q
	Game.state.tasks["job"] = 0
	folk.story.moment("deed", null, [q.name, "Work taken on", 3.4, Look.BONE, q.icon, q.steps[0].next])
	Sound.play("name", -9.0)
	folk.wilds.save()


## Whether the board at a place is where this work ends, and whether he has with him what it asks for.
static func due(i: int) -> bool:
	if Game.state.job.is_empty():
		return false
	var s: Dictionary = Game.state.job.steps[Folk.step_of("job")]
	return s.get("board", -1) == i and (not s.has("bring") or Folk.carried(s.bring) >= s.n)


static func hand_in(folk: Folk) -> void:
	var q: Dictionary = Game.state.job
	var s: Dictionary = q.steps[Folk.step_of("job")]
	if s.has("bring"):
		Folk._hand_over(s.bring, s.n)
	q.pay = pay(q)
	var n := done() + 1
	Game.state.records["jobs"] = float(n)
	Sound.play("coins", -4.0)
	folk._on(q)
	drop(folk)
	if RANKS.has(n):
		Game.state.points += 1
		folk.story.hud.gain("A skill point", Look.BRASS, "points")
		folk.story.moment("deed", null, [RANKS[n], "%d pieces of work done" % n, 4.0, Look.BRASS, "points"])
	folk.wilds.save()


## Over, or given up: whoever still waits there goes their way.
static func drop(folk: Folk) -> void:
	Game.state.job = {}
	Game.state.tasks.erase("job")
	if folk.wilds._live.has("task_job"):
		folk.wilds._leave("task_job")
	if folk._things.has("job"):
		folk._things["job"].queue_free()
		folk._things.erase("job")
	folk.wilds.save()


# ---- The board ----

## Where it stands: near the fire, facing it, clear of houses and of those who stand about.
static func where(folk: Folk, i: int) -> Vector3:
	if not _boards.has(i):
		_boards[i] = clear(folk, i, [6.8, 8.0, 9.4])
	return _boards[i]


## The place with the most room round the fire, at one of these distances from it.
static func clear(folk: Folk, i: int, fars: Array, not_by := Vector3.INF) -> Vector3:
	var c := folk._hearth(i)
	var best := c + Vector3(7, 0, 0)
	var room := -INF
	for far: float in fars:
		for k in 24:
			var p := c + Vector3(sin(k * TAU / 24.0), 0, cos(k * TAU / 24.0)) * far
			var free := 3.0
			if not_by != Vector3.INF:
				free = minf(free, Vector2(not_by.x - p.x, not_by.z - p.z).length() - 4.5)
			for who: String in Folk.PEOPLE:
				if Folk.PEOPLE[who][0] == i:
					var h := folk.home(who)
					free = minf(free, Vector2(h.x - p.x, h.z - p.z).length() - 2.4)
			for b: Array in folk.places()[i][6]:
				if b[0] != "fire":
					var wide: float = maxf(Town.HOUSES[b[0]][0], Town.HOUSES[b[0]][1] * 0.6) if Town.HOUSES.has(b[0]) else 1.0
					free = minf(free, Vector2(b[1] - p.x, b[2] - p.z).length() - wide - 1.2)
			for l: Array in folk.places()[i][8]:
				for q: Array in l:
					free = minf(free, Vector2(q[0] - p.x, q[1] - p.z).length() - 1.2)
			if free > room + 0.05:
				room = free
				best = p
	return folk.wilds.valley.terrain.ground(best)


static func stand(folk: Folk, i: int) -> Node3D:
	var at := where(folk, i)
	var c := folk._hearth(i)
	var o := StaticBody3D.new()
	folk.add_child(o)
	o.global_position = at
	o.rotation.y = atan2(c.x - at.x, c.z - at.z)
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(1.7, 2.2, 0.16)
	shape.position.y = 1.1
	o.add_child(shape)
	var parts := [["beam", Vector3(0.12, 2.7, 0.12), Vector3(-0.80, 0.95, 0), 0.0, 0.0], ["beam", Vector3(0.12, 2.7, 0.12), Vector3(0.80, 0.95, 0), 0.0, 0.0],
		["plank_old", Vector3(1.86, 0.035, 0.36), Vector3(0, 2.34, 0.13), 0.0, 0.62], ["plank_old", Vector3(1.86, 0.035, 0.36), Vector3(0, 2.34, -0.13), 0.0, -0.62],
		["snow", Vector3(1.84, 0.07, 0.35), Vector3(0, 2.385, 0.14), 0.0, 0.62], ["snow", Vector3(1.84, 0.07, 0.35), Vector3(0, 2.385, -0.14), 0.0, -0.62]]
	for k in 5:
		parts.append(["plank_old", Vector3(1.62 + 0.04 * (k % 2), 0.205, 0.035), Vector3(0.01 * (k % 3), 1.10 + k * 0.215, 0.05 + 0.004 * (k % 2)), 0.0, 0.0])
	# Seven sheets, some of them hanging by one nail
	for k in 7:
		var tilt := sin(k * 2.7 + i) * 0.09
		parts.append(["linen_in", Vector3(0.24 + 0.05 * (k % 3), 0.30 + 0.05 * (k % 2), 0.004), Vector3(-0.56 + (k % 4) * 0.37 + (0.16 if k > 3 else 0.0), 1.72 if k < 4 else 1.27, 0.078 + 0.002 * k), tilt, 0.0])
	for q: Array in parts:
		var m := MeshInstance3D.new()
		m.mesh = BoxMesh.new()
		m.mesh.size = q[1]
		m.material_override = Mats.surface(q[0], 0.0 if String(q[0]).ends_with("_in") else 0.35)
		m.position = q[2]
		m.rotation = Vector3(q[4], 0, q[3])
		m.visibility_range_end = 140.0
		o.add_child(m)
	# What is written on them can be made out from close by
	for k in 7:
		var l := Label3D.new()
		l.text = ["Kundmachung\n\nder Rat gibt\nbekannt dass\ndie Straße", "Gesucht\n\nwird seit\nSankt Nikolaus\nein Knabe", "Botengang\n\nzu tragen\nvor der Nacht\ngegen Lohn"][k % 3]
		l.font = load("res://assets/fonts/UnifrakturCook.ttf")
		l.font_size = 40
		l.pixel_size = 0.00075
		l.line_spacing = -8.0
		l.modulate = Color(0.13, 0.09, 0.06)
		l.outline_size = 0
		l.shaded = true
		l.double_sided = false
		l.position = Vector3(-0.56 + (k % 4) * 0.37 + (0.16 if k > 3 else 0.0), 1.72 if k < 4 else 1.27, 0.083 + 0.002 * k)
		l.rotation.z = sin(k * 2.7 + i) * 0.09
		l.visibility_range_end = 16.0
		o.add_child(l)
	return o
