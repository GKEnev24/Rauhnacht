class_name Country
## The small things between the places: lamps by the road, signposts, snares, wells, somebody's hoard, robbers round a fire.
## Nine hundred of them, from tools/make_country.py: [x, z, kind, turned by, what stands on a signpost].
## Game.state.finds holds "land12" for what has been done.

## kind: [icon, name on the map, what is offered]
const KINDS := {
	"lantern": ["lamp", "Road lamp", "Light the lamp"], "sign": ["signpost", "Signpost", "Read the signpost"], "cache": ["dig", "Something buried", "Dig in the snow"],
	"cart": ["wheel", "A cart in trouble", "Help with the wheel"], "snare": ["snare", "A snare", "Look at the snare"], "robbers": ["camp", "Robbers' fire", "Go through their things"],
	"cairn": ["cairn", "Cairn", "Lay a stone on it"], "well": ["spring", "Well", "Break the ice and drink"], "logs": ["log", "Fallen tree", "Cut it up"],
	"feeder": ["hayrack", "Hayrack", "Fill the hayrack"], "view": ["peak", "A height", "Look out over the country"],
}
## Metres round it where nothing grows; two for all the others.
const ROOM := {"robbers": 7.0, "cart": 5.5, "logs": 4.0, "feeder": 4.0, "view": 6.0, "well": 3.0}
## From how far the compass shows it.
const FAR := {"robbers": 95.0, "view": 240.0, "cart": 130.0, "lantern": 60.0}
const GANGS := [["robber", "robber"], ["runner", "runner"], ["robber", "poacher"], ["reaver", "runner"], ["robber", "robber", "poacher"], ["runner", "marksman"], ["shield", "robber"], ["reaver", "robber", "robber"]]
## What he says to the first of each kind.
const FIRST := {
	"lantern": ["matthias", "Somebody used to walk this road every evening, only to light these."],
	"cache": ["matthias", "Somebody buried this in a hurry, and meant to come back for it."],
	"snare": ["matthias", "A snare. Whoever set it has not come back to look."],
	"cairn": ["matthias", "One stone from everybody who got this far. Then here is mine."],
	"well": ["matthias", "The ice is a hand thick. The water under it does not care."],
	"feeder": ["matthias", "Hay for the deer. In a year like this, somebody still carried hay out for the deer."],
	"view": ["matthias", "From up here one would think that there was peace."],
	"logs": ["matthias", "Ash. That makes better bolts than anything Jakob sells."],
}
const CARTERS := [
	["farmer_a", ["man_1", "The wheel is off, and I am alone with it. You would not lend me a shoulder?"], ["man_1", "That is it! That is it. Here, take this. And keep away from the fires beside this road, those are no woodcutters."]],
	["farmer_b", ["man_2", "Two hours I have been standing here, and you are the first one who does not just wish me luck."], ["man_2", "She rolls! God keep your back, young man, you will need it at my age."]],
]
const SQUARE := 256.0

static var _all := []
static var _by := {}
static var _near := {}


static func all() -> Array:
	if _all.is_empty():
		_all = JSON.parse_string(FileAccess.get_file_as_string("res://assets/land/country.json"))
		for i in _all.size():
			(_by.get_or_add(Vector2i(floori(_all[i][0] / SQUARE), floori(_all[i][1] / SQUARE)), []) as Array).append(i)
	return _all


## Builds what is near and takes away what is not. Waysides calls it four times a second.
static func step(ways: Waysides, p: Vector3, sight: float) -> void:
	var list := all()
	var c := Vector2i(floori(p.x / SQUARE), floori(p.z / SQUARE))
	var now := {}
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			for i: int in _by.get(c + Vector2i(dx, dz), []):
				now[i] = true
	for i: int in _near:
		if not now.has(i) and ways._up.has("land%d" % i):
			ways._down("land%d" % i)
			if ways.wilds._live.has("gang%d" % i):
				ways.wilds._leave("gang%d" % i)
	_near = now
	for i: int in now:
		var q: Array = list[i]
		var key := "land%d" % i
		ways._thing(key, q[0], q[1], 125.0, p, build.bind(i, ways))
		var d := Vector2(q[0] - p.x, q[1] - p.z).length()
		if q[2] == "robbers":
			_gang(ways, i, d)
		if d < FAR.get(q[2], 48.0) * sight and not ways.found(key) and q[2] != "sign":
			ways._marks.append([q[2], Vector3(q[0], p.y, q[1]), 1e9])


static func _gang(ways: Waysides, i: int, d: float) -> void:
	var live := "gang%d" % i
	var gone := "gone%d" % i
	var wilds := ways.wilds
	if ways.found(gone):
		return
	var who: Array = GANGS[i % GANGS.size()]
	var here := ways.at(all()[i][0], all()[i][1])
	if d < 160.0 and not wilds._live.has(live):
		Person.expect(who.map(func(k: String) -> String: return Rules.foe(k).who))
	# From so far off nobody sees them come; nearer than that only where he is not looking
	if d < 125.0 and not wilds._live.has(live) and (d > 85.0 or ways.story.hud.dark() or not Paths.seen(here)):
		wilds._spawn(live, who, here, 2.7)
	elif d > 170.0 and wilds._live.has(live):
		wilds._leave(live)
	elif wilds._live.has(live) and wilds._all_dead(wilds._live[live]):
		wilds._live.erase(live)
		Game.state.finds.append(gone)
		Game.add_xp(35)
		wilds.save()


static func build(root: Node3D, spots: Array, i: int, ways: Waysides) -> void:
	var q: Array = all()[i]
	var kind: String = q[2]
	var turn: float = q[3]
	var at := ways.at(q[0], q[1])
	var key := "land%d" % i
	var done := ways.found(key)
	var p := ways.player
	var f := Vector3(sin(turn), 0, cos(turn))
	var a := Vector3(cos(turn), 0, -sin(turn))
	var rng := RandomNumberGenerator.new()
	rng.seed = 4100 + i
	var once := func() -> bool: return ways._on_road() and not ways.found(key)
	# Everything with one use: he does it, it is written down, and something comes of it
	var use := func(where: Vector3, pose: String, secs: float, then: Callable, r := 2.3) -> void:
		spots.append(ways.story.spot(where, KINDS[kind][2], func() -> void:
			Game.state.finds.append(key)
			if pose == "kneel_work":
				await p.reach(pose, secs, where, 0.7)
			else:
				p.act(pose, secs, at)
			_first(ways, kind)
			await p.get_tree().create_timer(secs * 0.55, false).timeout
			if is_instance_valid(root):
				then.call()
			ways.wilds.save(), r, once))
	match kind:
		"lantern":
			_lamp(root, spots, at, turn, i, ways, use)
		"sign":
			_sign(root, spots, at, turn, q[4], ways)
		"cache":
			var stump := rng.randf() < 0.5
			ways.valley.place("tree_stump_02" if stump else "boulder_01", at - f * 0.8, turn, 0.9 if stump else 0.7, -1, 0.8, true, root)
			_stick(root, ways.at(at.x + a.x * 0.5, at.z + a.z * 0.5), rng)
			if done:
				_hole(root, at + f * 0.35)
				return
			use.call(at + f * 0.35, "kneel_work", 2.0, func() -> void:
				_hole(root, at + f * 0.35)
				Fx.snow(p, at + f * 0.35 + Vector3.UP * 0.1, 26, 0.9)
				Sound.play_at("chest", p, -8.0, 1.2)
				_find(rng, 1.0))
		"cart":
			if done:
				return
			ways.valley.build(["wagon", at.x, at.y, at.z, turn + PI / 2.0], root)
			var wagon := root.get_child(root.get_child_count() - 1) as Node3D
			var level := wagon.transform
			wagon.rotate_object_local(Vector3.BACK, 0.10)
			wagon.position.y -= 0.06
			_wheel(root, ways.at(at.x + f.x * 2.6 + a.x * 1.3, at.z + f.z * 2.6 + a.z * 1.3) + Vector3.UP * 0.05, turn)
			var row: Array = CARTERS[i % CARTERS.size()]
			var o := ways.at(at.x + f.x * 2.4 - a.x * 0.9, at.z + f.z * 2.4 - a.z * 0.9)
			var man := Actor.make(ways.story.main, key, o, turn, "arms_folded", row[0])
			man.watch = p
			# Actors that are the place of a use go with it
			spots.append(ways.story.spot(man, KINDS[kind][2], func() -> void:
				Game.state.finds.append(key)
				p.act("kneel_work", 2.6, at)
				ways.story.bark(row[1][0], row[1][1], "A carter")
				await p.get_tree().create_timer(2.2, false).timeout
				if is_instance_valid(wagon):
					Sound.play_at("clack", p, 0.0, 0.7)
					wagon.create_tween().tween_property(wagon, "transform", level, 0.5).set_trans(Tween.TRANS_BACK)
				ways.story.bark(row[2][0], row[2][1], "A carter")
				Game.add_coins(5)
				Game.add_xp(35)
				ways.wilds.save(), 3.0, once))
		"snare":
			for s: float in [-1.0, 1.0]:
				Contest._part(root, Contest._box(Vector3(0.05, 0.62, 0.05)), "beam", ways.at(at.x + a.x * s * 0.34, at.z + a.z * s * 0.34) + Vector3.UP * 0.22, Vector3(0.05 * s, turn, 0.06 * s), 0.5)
			Contest._part(root, Contest._box(Vector3(0.78, 0.035, 0.035)), "beam", at + Vector3.UP * 0.52, Vector3(0, turn, 0.03), 0.6)
			ways.valley.place("dry_branches_medium_01", at - f * 0.9, turn + 1.2, 0.8, -1, 0.7, false, root)
			var loop := TorusMesh.new()
			loop.inner_radius = 0.105
			loop.outer_radius = 0.111
			loop.rings = 26
			loop.ring_segments = 5
			var wire := Contest._part(root, loop, "iron", at + Vector3.UP * 0.35, Vector3(PI / 2.0, turn, 0))
			wire.rotation = Vector3(PI / 2.0, turn, 0)
			if done:
				wire.queue_free()
				return
			use.call(at + f * 0.3, "kneel_work", 1.5, func() -> void:
				wire.queue_free()
				Sound.play_at("snip", p, -8.0, 0.8)
				Game.add_xp(8)
				if rng.randf() < 0.6:
					Game.add_goods("hare", 1)
				else:
					ways.story.hud.gain("Empty. It has bitten through the wire.", Look.DIM, "snare"))
		"robbers":
			Fire.make(root, at + Vector3.UP * 0.2, 0.8, 4.0, 16.0, false, true)
			ways.valley.place("stone_fire_pit", at, 0.0, 0.85, -1, 0.3, true, root)
			var t := ways.at(at.x - f.x * 5.0 + a.x * 1.5, at.z - f.z * 5.0 + a.z * 1.5)
			ways.valley.build(["tent", t.x, t.y, t.z, turn], root)
			ways.valley.place("dead_tree_trunk", ways.at(at.x + a.x * 2.4, at.z + a.z * 2.4), turn + 0.2, 0.55, -1, 0.5, true, root)
			var o := ways.at(at.x - f.x * 3.2 - a.x * 2.0, at.z - f.z * 3.2 - a.z * 2.0)
			ways.valley.place("wooden_crate_01", o, turn + 0.5, 0.8, -1, 0.4, true, root)
			ways.valley.place("wine_barrel_01", ways.at(o.x - a.x * 0.9, o.z - a.z * 0.9), turn, 0.8, -1, 0.4, true, root)
			spots.append(ways.story.spot(o + f * 0.8, KINDS[kind][2], func() -> void:
				if not ways.found("gone%d" % i):
					ways.story.hud.gain("Not while they are sitting here.", Look.DIM, "lock")
					return
				Game.state.finds.append(key)
				await p.reach("open", 1.5, o, 1.0)
				Sound.play_at("chest", p, -4.0)
				_find(rng, 1.8)
				ways.wilds.save(), 2.4, once))
		"cairn":
			var y := -0.06
			for n in 5:
				var size: float = [0.62, 0.46, 0.34, 0.24, 0.16][n]
				y = _stone(root, at + Vector3(rng.randf_range(-0.03, 0.03), y, rng.randf_range(-0.03, 0.03)), size, rng.randf() * TAU) - at.y
			if done:
				_stone(root, at + Vector3.UP * y, 0.11, 1.0)
				return
			use.call(at + f * 0.6, "pickup", 1.4, func() -> void:
				_stone(root, at + Vector3.UP * y, 0.11, 1.0)
				Sound.play_at("piece", p, -4.0, 0.7)
				Game.add_xp(12))
		"well":
			ways.valley.build(["well", at.x, at.y, at.z, turn], root)
			var o := at + f * 1.5
			spots.append(ways.story.spot(o, KINDS[kind][2], func() -> void:
				p.act("kneel_work", 1.8, at)
				Sound.play_at("splash", p, -10.0, 1.3)
				_first(ways, kind)
				p.hp = p.max_hp
				if not ways.found(key):
					Game.state.finds.append(key)
					Game.add_xp(12)
					ways.wilds.save(), 2.4, func() -> bool: return ways._on_road() and (not ways.found(key) or p.hp < p.max_hp - 1.0)))
		"logs":
			_tree(root, spots, at, turn, i, ways, rng)
		"feeder":
			_rack(root, spots, at, turn, done, ways, use, rng)
		"view":
			var y := -0.08
			for n in 3:
				var size: float = [0.8, 0.55, 0.38][n]
				y = _stone(root, at + Vector3(0.04 * n, y, 0), size, rng.randf() * TAU) - at.y
			Contest._part(root, Contest._box(Vector3(0.16, 3.1, 0.16)), "beam", at - f * 0.5 + Vector3.UP * 1.4, Vector3(0, turn, 0.015), 0.5)
			Contest._part(root, Contest._box(Vector3(1.15, 0.15, 0.14)), "beam", at - f * 0.5 + Vector3.UP * 2.35, Vector3(0, turn, 0.015), 0.8)
			use.call(at + f * 1.2, "arms_folded", 2.4, func() -> void:
				var before := Waysides.signs().size()
				Fog.reveal(at.x, at.z, Fog.HEIGHT)
				for c in Waysides.CAMPS.size():
					if Vector2(Waysides.CAMPS[c][1] - at.x, Waysides.CAMPS[c][2] - at.z).length() < Fog.HEIGHT:
						Waysides.know("camp%d" % c)
				Game.add_xp(25)
				Sound.play("choir", -14.0)
				ways.story.moment("view", null, ["A clear view", "", 4.0, Look.BONE, "peak", "%d places more on the map" % (Waysides.signs().size() - before)]), 2.8)


static func _first(ways: Waysides, kind: String) -> void:
	if FIRST.has(kind) and not ways.found("knew_" + kind):
		Game.state.finds.append("knew_" + kind)
		ways.story.bark(FIRST[kind][0], FIRST[kind][1])


## What lies in a hoard: coins always, and something with them.
static func _find(rng: RandomNumberGenerator, rich: float) -> void:
	Game.add_xp(15)
	Game.add_coins(roundi(rng.randi_range(2, 4) * rich))
	match rng.randi() % 6:
		0: Game.add_ore(2)
		1: Game.add_goods("schnapps", 1)
		2: Game.add_goods("ham", 1)
		3: Game.add_goods("bolt", 4)
		4: Game.add_goods("candle", 1)
		5: Game.add_goods("bread", 2)


## Lays a stone on what is at that height, and says how high the next one lies: a little bedded in it.
static func _stone(root: Node3D, at: Vector3, size: float, turn: float) -> float:
	var m := Mats.prop("boulder_01", 0.45)
	root.add_child(m)
	m.global_position = at
	m.rotation.y = turn
	m.scale = size * 0.62 * Vector3.ONE
	var low := INF
	var top := -INF
	for g: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		g.visibility_range_end = 130.0
		var box := g.global_transform * g.mesh.get_aabb()
		low = minf(low, box.position.y)
		top = maxf(top, box.end.y)
	m.global_position.y += at.y - low
	return at.y + (top - low) * 0.8


## A stick with a rag on it: whoever knows, knows.
static func _stick(root: Node3D, at: Vector3, rng: RandomNumberGenerator) -> void:
	var lean := rng.randf_range(-0.2, 0.2)
	Contest._part(root, Contest._box(Vector3(0.035, 1.1, 0.035)), "beam", at + Vector3.UP * 0.42, Vector3(lean, 0, 0.12), 0.4)
	Contest._part(root, Contest._box(Vector3(0.16, 0.11, 0.012)), "flag", at + Vector3(-0.02, 0.84, 0) + Vector3(0, 0, sin(lean) * 0.4), Vector3(0, 0.4, -0.2), 0.2)


## Dug-up earth in the snow.
static func _hole(root: Node3D, at: Vector3) -> void:
	for n in 7:
		var t := n * TAU / 7.0
		_stone(root, at + Vector3(sin(t) * 0.36, 0.02, cos(t) * 0.36), 0.16 + 0.05 * (n % 3), t * 3.0)


static func _wheel(root: Node3D, at: Vector3, turn: float) -> void:
	var n := Node3D.new()
	root.add_child(n)
	n.global_position = at
	n.rotation = Vector3(0.05, turn, 0.04)
	var rim := TorusMesh.new()
	rim.inner_radius = 0.40
	rim.outer_radius = 0.50
	rim.rings = 36
	rim.ring_segments = 6
	Contest._part(n, rim, "beam", Vector3.ZERO, Vector3.ZERO, 0.4)
	Contest._part(n, Contest._drum(0.10, 0.18, -1.0, 14), "beam", Vector3.ZERO, Vector3.ZERO, 0.4)
	for k in 4:
		Contest._part(n, Contest._box(Vector3(0.86, 0.045, 0.06)), "beam", Vector3.ZERO, Vector3(0, k * PI / 4.0, 0), 0.4)


static func _lamp(root: Node3D, spots: Array, at: Vector3, turn: float, i: int, ways: Waysides, use: Callable) -> void:
	var n := Node3D.new()
	root.add_child(n)
	n.global_position = at
	n.rotation.y = turn
	Contest._part(n, Contest._box(Vector3(0.13, 2.7, 0.13)), "beam", Vector3(0, 1.15, 0), Vector3.ZERO, 0.5)
	Contest._part(n, Contest._box(Vector3(0.09, 0.09, 0.80)), "beam", Vector3(0, 2.32, 0.34), Vector3.ZERO, 0.8)
	Contest._part(n, Contest._box(Vector3(0.06, 0.06, 0.50)), "beam", Vector3(0, 2.13, 0.19), Vector3(-0.75, 0, 0), 0.3)
	Contest._part(n, Contest._box(Vector3(0.015, 0.20, 0.015)), "iron", Vector3(0, 2.18, 0.64))
	var lamp := Mats.prop("wooden_lantern_01", 0.2)
	n.add_child(lamp)
	var tall := 0.0
	for m: MeshInstance3D in lamp.find_children("*", "MeshInstance3D", true, false):
		tall = maxf(tall, m.mesh.get_aabb().end.y)
		m.visibility_range_end = 150.0
	lamp.position = Vector3(0, 2.09 - tall, 0.64)
	var flame := func() -> void: Fire.make(n, lamp.position + Vector3.UP * tall * 0.36, 0.11, 2.8, 14.0)
	if ways.found("land%d" % i):
		flame.call()
		return
	use.call(at + Vector3(sin(turn), 0, cos(turn)) * 0.7, "open", 1.3, func() -> void:
		flame.call()
		Sound.play_at("ignite", ways.player, -8.0)
		Game.add_xp(10))


static func _sign(root: Node3D, spots: Array, at: Vector3, turn: float, words: Array, ways: Waysides) -> void:
	var n := Node3D.new()
	root.add_child(n)
	n.global_position = at
	n.rotation.y = turn
	Contest._part(n, Contest._box(Vector3(0.13, 2.8, 0.13)), "beam", Vector3(0, 1.2, 0), Vector3.ZERO, 0.6)
	for k in 2:
		var side: float = words[4] * (1.0 if k == 0 else -1.0)
		var y := 2.22 - k * 0.36
		Contest._part(n, Contest._box(Vector3(1.34, 0.27, 0.045)), "plank_old", Vector3(side * 0.42, y, 0.09), Vector3(0, 0, 0.02 * side), 0.5)
		# The end that points
		var tip := PrismMesh.new()
		tip.size = Vector3(0.27, 0.20, 0.045)
		Contest._part(n, tip, "plank_old", Vector3(side * 1.19, y + 0.015, 0.09), Vector3(0, 0, -side * PI / 2.0 + 0.02 * side), 0.5)
		var l := Label3D.new()
		l.text = "%s   %s km" % [words[k * 2], String.num(words[k * 2 + 1], 1)]
		l.font = Look.font("caps")
		l.font_size = 64
		l.pixel_size = 0.0021
		l.modulate = Color(0.10, 0.07, 0.05)
		l.outline_size = 0
		l.shaded = true
		l.double_sided = false
		l.position = Vector3(side * 0.42, y, 0.116)
		l.rotation.z = 0.02 * side
		l.visibility_range_end = 45.0
		n.add_child(l)
	spots.append(ways.story.spot(at + Vector3(sin(turn), 0, cos(turn)) * 0.9, KINDS["sign"][2], func() -> void:
		for k in 2:
			Waysides.know("town:" + words[k * 2])
			ways.story.hud.gain("%s, %s km. On the map now" % [words[k * 2], String.num(words[k * 2 + 1], 1)], Look.BONE, "map")
		Sound.play("name", -12.0), 2.6, func() -> bool: return ways._on_road() and not ("town:" + words[0] in Game.state.known and "town:" + words[2] in Game.state.known)))


## An ash the storm has thrown. Four blows, and it is firewood and bolts.
static func _tree(root: Node3D, spots: Array, at: Vector3, turn: float, i: int, ways: Waysides, rng: RandomNumberGenerator) -> void:
	var a := Vector3(cos(turn), 0, -sin(turn))
	var pieces := func() -> void:
		for k in 5:
			var o := ways.at(at.x + a.x * (k - 2) * 0.62 + rng.randf_range(-0.1, 0.1), at.z + a.z * (k - 2) * 0.62 + rng.randf_range(-0.25, 0.25))
			var t := turn + rng.randf_range(-0.7, 0.7)
			Contest._part(root, Contest._drum(0.15, 0.56, 0.14, 14), "bark", o + Vector3.UP * 0.13, Vector3(PI / 2.0, t, 0), 0.4)
			Contest._part(root, Contest._drum(0.139, 0.566, 0.13, 14), "cutwood", o + Vector3.UP * 0.13, Vector3(PI / 2.0, t, 0))
	var key := "land%d" % i
	if ways.found(key):
		pieces.call()
		return
	var trunk := Node3D.new()
	root.add_child(trunk)
	ways.valley.place("dead_tree_trunk", at, turn, 1.4, -1, 0.7, true, trunk)
	var p := ways.player
	spots.append(ways.story.spot(at, KINDS["logs"][2], func() -> void:
		var way := ((p.global_position - at) * Vector3(1, 0, 1)).normalized()
		var lip := at + way * 0.2 + Vector3.UP * 0.4
		var whole: bool = await p.strokes(at, 0.15, 4, func(_k: int) -> void:
			Sound.play_at("chop", p, 0.0, randf_range(0.92, 1.06))
			Fx.chips(p, lip, Vector3.UP + way * 0.6)
			Fx.snow(p, lip, 8, 0.5)
			p.shake(0.10), "hew")
		if not whole or not is_instance_valid(root) or ways.found(key):
			return
		Game.state.finds.append(key)
		trunk.queue_free()
		pieces.call()
		Fx.snow(p, at + Vector3.UP * 0.3, 24, 0.9)
		_first(ways, "logs")
		Game.add_goods("bolt", 3)
		Game.add_xp(14)
		ways.wilds.save(), 2.6, func() -> bool: return ways._on_road() and not ways.found(key) and p.state != "cast"))


static func _rack(root: Node3D, spots: Array, at: Vector3, turn: float, done: bool, ways: Waysides, use: Callable, rng: RandomNumberGenerator) -> void:
	var n := Node3D.new()
	root.add_child(n)
	n.global_position = at
	n.rotation.y = turn
	for s: float in [-0.85, 0.85]:
		for z: float in [-0.32, 0.32]:
			Contest._part(n, Contest._box(Vector3(0.09, 2.0, 0.09)), "beam", Vector3(s, 0.85, z), Vector3.ZERO, 0.4)
	for z: float in [-1.0, 1.0]:
		Contest._part(n, Contest._box(Vector3(2.3, 0.05, 0.72)), "shake", Vector3(0, 1.98, z * 0.29), Vector3(z * 0.52, 0, 0), 1.0)
		# The slats lean outward, the hay lies between them
		for k in 9:
			Contest._part(n, Contest._box(Vector3(0.035, 0.85, 0.035)), "beam", Vector3(-0.72 + k * 0.18, 1.18, z * 0.24), Vector3(z * 0.36, 0, 0), 0.2)
	Contest._part(n, Contest._box(Vector3(1.8, 0.05, 0.30)), "beam", Vector3(0, 0.74, 0), Vector3.ZERO, 0.3)
	var hay := func() -> void:
		var stalk := Contest._box(Vector3(0.012, 0.5, 0.012))
		for k in 70:
			var straw := Contest._part(n, stalk, "rope", Vector3(rng.randf_range(-0.72, 0.72), rng.randf_range(0.95, 1.42), rng.randf_range(-0.2, 0.2)), Vector3(rng.randf_range(-0.9, 0.9), rng.randf() * TAU, rng.randf_range(-1.2, 1.2)))
			straw.visibility_range_end = 60.0
	if done:
		hay.call()
		return
	# Somebody left a heap beside it
	ways.valley.place("wicker_basket_01", ways.at(at.x + cos(turn) * 1.5, at.z - sin(turn) * 1.5), turn, 1.0, -1, 0.4, false, root)
	use.call(at + Vector3(sin(turn), 0, cos(turn)) * 0.9, "pickup", 1.8, func() -> void:
		hay.call()
		Sound.play_at("step_snow", ways.player, -2.0, 0.7)
		Game.add_xp(14)
		# They have been watching from the wood
		var out := Vector3(sin(turn + PI), 0, cos(turn + PI))
		var from := ways.at(at.x + out.x * 46.0, at.z + out.z * 46.0)
		if not Paths.seen(from, 60.0) or ways.story.hud.dark():
			ways.player.quarry.settle(["hind", "hind"], from), 2.6)
