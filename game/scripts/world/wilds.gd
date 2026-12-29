class_name Wilds
extends Node3D
## The open valley between missions: bell shrines, camps, hunts, lost names, silver, chests, patrols and weather.

const CAMPS := [["runner", "runner", "reaver"], ["runner", "runner", "runner", "reaver", "marksman"], ["reaver", "reaver", "shield", "ringer"], ["runner", "runner", "reaver", "ringer"], ["shield", "reaver", "marksman"], ["reaver", "shield", "marksman", "marksman"], ["runner", "runner", "reaver", "shield"], ["brute", "reaver", "ringer", "marksman"]]
const HUNTS := [["hunt_1", -128.0, 512.0], ["hunt_2", 158.0, -98.0], ["hunt_3", 571.0, -170.0], ["hunt_4", -548.0, -78.0]]

var story: Director
var player: Player
var valley: Valley
var folk := Folk.new()
var town := Town.new()
var ways := Waysides.new()
var carter := Carter.new()
var stable := Stable.new()
var smuggler := Smuggler.new()
var homestead := Homestead.new()
var falls := Falls.new()
var _live := {}
var _t := 0.0
var _patrol := 60.0
## The camp last announced.
var _camp := -1
## Until the next neighbour is met who needs help on the road.
var _cry := 100.0
var _called := false
var _storm := 260.0
var _storming := false
var _tokens := {}
## Silver seams not yet broken out.
var _veins := {}
static var _studs := []
var _cords: Array[MeshInstance3D] = []


func _ready() -> void:
	folk.story = story
	folk.wilds = self
	add_child(folk)
	town.story = story
	town.wilds = self
	town.folk = folk
	folk.town = town
	add_child(town)
	ways.story = story
	ways.player = player
	ways.valley = valley
	ways.wilds = self
	add_child(ways)
	carter.wilds = self
	add_child(carter)
	stable.wilds = self
	add_child(stable)
	smuggler.wilds = self
	add_child(smuggler)
	homestead.wilds = self
	add_child(homestead)
	falls.wilds = self
	add_child(falls)
	story.spot(Valley.HOME + Homestead.PLACE, "See to the house", func() -> void: story.main.menu.home(), 1.3, func() -> bool: return not (player.hauls or player.bears or player.small or player.unarmed) and Game.state.mission >= 1 and not story.busy and story.offer.is_empty() and story.alive_foes().is_empty())
	for i in Lore.NAMES.size():
		if not i in Game.state.names:
			_token(i)
	for i in valley.land.camps.size():
		var c: Array = valley.land.camps[i]
		var at := Vector3(c[1] + 4.0, 0, c[3] + 3.0)
		# Beside the fire, but not where the road runs through the camp
		for q: Vector2 in [Vector2(4, 3), Vector2(-4, 3), Vector2(4, -3), Vector2(-4, -3), Vector2(0, 5), Vector2(0, -5)]:
			at = valley.terrain.ground(Vector3(c[1] + q.x, 0, c[3] + q.y))
			if valley.terrain.ways(at.x, at.z).r < 0.05:
				break
		var chest := valley.place("treasure_chest", at, i * 1.3, 1.0, -1, 0.3)
		if i in Game.state.chests:
			Waysides.lift(chest, true)
		if not i in Game.state.chests:
			story.spot(at, "Open the chest", func() -> void: _chest(i, chest), 2.2, func() -> bool: return not i in Game.state.chests)
	for i in valley.land.shrines.size():
		var s: Array = valley.land.shrines[i]
		var at := Vector3(s[1], s[2], s[3])
		story.spot(at, "Rest at the bell", func() -> void: rest(i), 3.6, func() -> bool: return Game.state.mission >= 1 and not Game.flag("no_rest"))
		_cords.append(Contest._part(self, Contest._drum(0.011, 1.0, -1.0, 8), "rope", Vector3.ZERO))
		_cords[i].visibility_range_end = 60.0
		_cord(i, at + CORD)
		if i in Game.state.shrines:
			_light(i)
	story.spot(Valley.HOME + Vector3(1.6, 0, 1.0), "Lie down by the stove", town.lie_down, 1.7, func() -> bool: return not (player.hauls or player.bears) and Game.state.mission >= 1 and not Game.flag("no_rest") and not story.busy and story.offer.is_empty() and story.alive_foes().is_empty())
	_seams()
	_holes()
	for i in Lore.CROSSES.size():
		_cross(i)


static func crosses_read() -> int:
	return range(Lore.CROSSES.size()).filter(func(i: int) -> bool: return Game.flag("cross%d" % i)).size()


## A post with a painted board under a small roof. Whoever passes leaves a flask for the dead, and the dead do not mind.
func _cross(i: int) -> void:
	var c: Array = Lore.CROSSES[i]
	var at := valley.terrain.ground(Vector3(c[2], 0, c[3]))
	var o := StaticBody3D.new()
	add_child(o)
	o.global_position = at
	o.rotation = Vector3(0.03 * sin(i * 2.1), c[4], 0.045 * sin(i * 3.7))
	var shape := CollisionShape3D.new()
	var round := CylinderShape3D.new()
	round.radius = 0.16
	round.height = 2.4
	shape.shape = round
	shape.position.y = 1.2
	o.add_child(shape)
	for b: Array in [["beam", Vector3(0.13, 2.7, 0.12), Vector3(0, 1.1, 0), 0.0], ["beam", Vector3(0.86, 0.11, 0.09), Vector3(0, 1.92, 0.02), 0.0],
			["plank_old", Vector3(0.44, 0.56, 0.03), Vector3(0, 1.36, 0.085), 0.0], ["beam", Vector3(0.50, 0.05, 0.13), Vector3(0, 1.06, 0.12), 0.0],
			["plank_old", Vector3(0.74, 0.035, 0.44), Vector3(-0.29, 2.36, 0.05), 0.72], ["plank_old", Vector3(0.74, 0.035, 0.44), Vector3(0.29, 2.36, 0.05), -0.72],
			["snow", Vector3(0.70, 0.07, 0.42), Vector3(-0.32, 2.41, 0.05), 0.72], ["snow", Vector3(0.70, 0.07, 0.42), Vector3(0.32, 2.41, 0.05), -0.72],
			["snow", Vector3(0.15, 0.10, 0.42), Vector3(0, 2.625, 0.05), 0.0]]:
		var m := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = b[1]
		m.mesh = box
		m.material_override = Mats.surface(b[0], 0.35)
		m.position = b[2]
		m.rotation.z = b[3]
		m.visibility_range_end = 220.0
		o.add_child(m)
	Fire.make(o, Vector3(0.14, 1.13, 0.13), 0.06, 0.7, 4.0)
	story.spot(at, "Read the cross", func() -> void: _read(i), 2.4, func() -> bool: return Game.state.mission >= 1 and not Game.flag("cross%d" % i))


func _read(i: int) -> void:
	var c: Array = Lore.CROSSES[i]
	Game.set_flag("cross%d" % i)
	Sound.play("name", -8.0, 0.8)
	story.moment("thing", valley.terrain.ground(Vector3(c[2], 0, c[3])) + Vector3.UP * 1.0, [c[0], "A wayside cross", 6.5, Look.BONE, "cross", c[1]])
	Game.add_xp(25)
	if player.flasks < player.full_flasks():
		player.flasks += 1
		story.hud.gain("Someone left a flask here", Look.BONE, "flask")
	if crosses_read() == Lore.CROSSES.size():
		Game.state.points += 1
		story.hud.gain("Every cross read. A skill point", Look.BRASS, "points")
	save()


func _seams() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1648
	var road := []
	for p: Array in valley.land.paths.slice(0, 12): # the roads of the valley itself
		for q: Array in p:
			road.append(Vector2(q[0], q[1]))
	var n := 100
	for k in 26:
		var r: Vector2 = road[rng.randi() % road.size()]
		var a := rng.randf() * TAU
		var at := valley.terrain.ground(Vector3(r.x + cos(a) * 13.0, 0, r.y + sin(a) * 13.0))
		if Vector2(at.x, at.z - 300).length() < 95 or Vector2(at.x - 330, at.z - 20).length() < 185:
			continue
		var id := n + k
		if id in Game.state.chests:
			continue
		_veins[id] = at
		seam(at, id, self, rng)


## A rock with silver in it. Returns the spot where it can be broken out.
func seam(at: Vector3, id: int, root: Node3D, rng: RandomNumberGenerator) -> Dictionary:
	var holder := Node3D.new()
	root.add_child(holder)
	holder.global_position = at
	var rock := Mats.prop("boulder_01", 0.7)
	rock.scale = Vector3.ONE * 0.55
	rock.position.y = -0.13
	holder.add_child(rock)
	# Out of the stone itself, wherever its surface looks up
	if _studs.is_empty():
		var body: MeshInstance3D = rock.find_children("*", "MeshInstance3D", true, false)[0]
		var into := rock.global_transform.affine_inverse() * body.global_transform
		var arrays := body.mesh.surface_get_arrays(0)
		for v in range(0, arrays[Mesh.ARRAY_VERTEX].size(), 61):
			var o: Vector3 = into * arrays[Mesh.ARRAY_VERTEX][v]
			var up: Vector3 = (into.basis * arrays[Mesh.ARRAY_NORMAL][v]).normalized()
			if o.y > 0.35 and up.y > 0.15:
				_studs.append([o, up])
	var spikes: Array[Node3D] = []
	for i in 10:
		var stud: Array = _studs[rng.randi() % _studs.size()]
		var m := MeshInstance3D.new()
		spikes.append(m)
		var c := CylinderMesh.new()
		c.top_radius = 0.004
		c.bottom_radius = rng.randf_range(0.028, 0.055)
		c.height = rng.randf_range(0.14, 0.30)
		c.radial_segments = 5
		c.rings = 1
		m.mesh = c
		m.material_override = Mats.surface("edge")
		holder.add_child(m)
		var way: Vector3 = (stud[1] + Vector3(rng.randf_range(-0.3, 0.3), 0.3, rng.randf_range(-0.3, 0.3))).normalized()
		m.position = rock.position + stud[0] * 0.55 + way * c.height * 0.22
		m.quaternion = Quaternion(Vector3.UP, way)
	var l := OmniLight3D.new()
	l.light_color = Look.FROST
	l.light_energy = 0.7
	l.omni_range = 3.5
	l.position.y = 1.0
	l.distance_fade_enabled = true
	l.distance_fade_begin = 50.0
	holder.add_child(l)
	return story.spot(at, "Break out the silver", func() -> void:
		var face := (player.global_position - at) * Vector3(1, 0, 1)
		var lip := at + face.normalized() * 0.32 + Vector3.UP * 0.48
		var out: bool = await player.strokes(at, 0.32, 3, func(k: int) -> void:
			if not is_instance_valid(holder):
				return
			Sound.play_at("hit_stone", player, 0.0, 1.0 + 0.06 * k)
			Fx.sparks(player, lip)
			Fx.chips(player, lip, Vector3.UP + face.normalized() * 0.6, true)
			player.shake(0.12)
			for q in 3:
				spikes.pop_back().queue_free()
			var tw := rock.create_tween()
			tw.tween_property(rock, "rotation:z", 0.03 * (k + 1) * (1 if k % 2 else -1), 0.05), "hew")
		if not out or not is_instance_valid(holder) or id in Game.state.chests:
			return
		Game.state.chests.append(id)
		_veins.erase(id)
		Sound.play_at("rock", player, 0.0, 1.2)
		Fx.snow(player, at + Vector3.UP * 0.3, 26, 0.9)
		Game.add_ore(3 if Game.has("s2") else 2)
		# What is left of it lies about
		for q in 6:
			var a := q * TAU / 6.0 + 0.4
			var bit := Mats.prop("boulder_01", 0.2)
			root.add_child(bit)
			var size := 0.11 + 0.05 * (q % 3)
			bit.global_position = valley.terrain.ground(at + Vector3(sin(a), 0, cos(a)) * (0.18 + 0.13 * (q % 3))) - Vector3.UP * 0.02
			bit.rotation = Vector3(0.3 * (q % 2), a * 2.3, 0.25 * (q % 3))
			bit.scale = Vector3.ONE * size
		holder.queue_free(), 2.4, func() -> bool: return not id in Game.state.chests and not player.unarmed and player.state != "cast")


# ---- Fishing ----

## Holes in the ice, a stone's throw from the shore; each feeds a man for a while.
const HOLES := [0.35, 1.5, 2.55, 3.7, 4.75, 5.7]
const ENOUGH := 6
var _holes_at: Array[Vector3] = []
var _caught := {}
var _angling := false


func _holes() -> void:
	for i in HOLES.size():
		var d := Vector3(cos(HOLES[i]), 0, sin(HOLES[i]))
		var mid := Vector3(330, 0, 20)
		var r := 30.0
		while r < 188.0 and valley.terrain.height(mid.x + d.x * r, mid.z + d.z * r) < -0.4:
			r += 2.0
		var at := mid + d * (r - 11.0)
		at.y = 0.03
		_holes_at.append(at)
		hole(at, d, self, 0)


## An open hole with a pail beside it, on the lake of that number. Returns the spot where one can fish.
func hole(at: Vector3, shore: Vector3, root: Node3D, water: int) -> Dictionary:
	var m := MeshInstance3D.new()
	var p := PlaneMesh.new()
	p.size = Vector2(1.24, 1.24)
	m.mesh = p
	m.material_override = Mats.shader("hole")
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.visibility_range_end = 90.0
	root.add_child(m)
	m.global_position = at + Vector3.UP * 0.012
	var pail := Mats.prop("wooden_bucket_01", 0.3)
	root.add_child(pail)
	pail.global_position = at - shore.rotated(Vector3.UP, 1.0) * 1.15
	return story.spot(at, "Fish through the ice", func() -> void: _fish(at, water), 2.0, func() -> bool: return not _angling and Game.state.mission >= 1 and not player.unarmed)


func _fish(at: Vector3, water := 0) -> void:
	if not Game.owns("hook"):
		story.hud.gain("You need a hook and line. The peddler in the square sells them.", Look.DIM, "hook")
		return
	_angling = true
	player.control = false
	var d := ((player.global_position - at) * Vector3(1, 0, 1)).normalized()
	if not await player.walk_to([at + d * 0.95], at):
		_angling = false
		player.control = true
		return
	player.enter("cast")
	player.facing = atan2(-d.x, -d.z)
	player.yaw = atan2(d.x, d.z) + 0.5
	player._task = 9.0
	player.lay_by()
	player.person.loop("crouch", 0.3)
	player.began.emit("fish")
	await story.moments.watched()
	var layer := CanvasLayer.new()
	layer.layer = 4
	add_child(layer)
	var on := true
	while on:
		if _caught.get(at, 0) >= ENOUGH:
			story.hud.gain("Nothing stirs down there any more. Try another hole, or rest first.", Look.DIM, "hook")
			break
		var a := Angling.new()
		a.player = player
		a.hole = at
		a.water = water
		layer.add_child(Look.fill(a))
		var got: Array = [""]
		a.done.connect(func(f: String) -> void: got[0] = f)
		var over := [false]
		a.done.connect(func(_f: String) -> void: over[0] = true)
		while not over[0]:
			# He stays on his knees, until something with teeth comes over the ice
			player.t = 0.0
			player.person.loop("crouch", 0.3)
			if player.state != "cast" or player.fighting():
				over[0] = true
				on = false
			await Game.tick()
		on = on and not a.given_up
		a.queue_free()
		if got[0] != "":
			var n := 2 if Game.has("f3") and randf() < 0.5 else 1
			_caught[at] = _caught.get(at, 0) + 1
			_weigh(got[0], water)
			Game.add_goods(got[0], n)
			Game.add_xp({"pike": 20, "zander": 18, "huchen": 90, "waller": 120}.get(got[0], 8))
			if got[0] == "waller":
				story.moment("deed", null, ["The Old Waller", "Nobody will believe this", 5.0, Look.FROST, "waller", Rules.GOODS["waller"].text])
	layer.queue_free()
	_angling = false
	player.control = true
	if player.state == "cast":
		player.enter("move")
	save()


## Every fish goes on the hook of the scales. The heaviest of its kind is remembered, and somebody who knows them all is a master.
func _weigh(f: String, water: int) -> void:
	var kg := Angling.weigh(f)
	var new := Waysides.best("fish_" + f) == 0.0
	var top := Waysides.record("fish_" + f, kg)
	Waysides.know("water%d" % water)
	if new and f != "waller":
		story.moment("deed", null, [Rules.GOODS[f].name, "The first one", 2.6, Look.BRASS, f])
	story.hud.gain(("%s, %.2f kg. Your first" if new else ("%s, %.2f kg. Your heaviest" if top else "%s, %.2f kg")) % [Rules.GOODS[f].name, kg], Look.BRASS if top else Look.DIM, f)
	if new and Angling.FISH.keys().all(func(k: String) -> bool: return Waysides.best("fish_" + k) > 0.0):
		Game.state.points += 1
		story.hud.gain("Every fish of the country caught. A skill point", Look.BRASS, "points")


## A fire to roast something over: every bell that has been rung has one.
func by_fire() -> bool:
	return Homestead.at_home(player.global_position) or Game.state.shrines.any(func(i: int) -> bool:
		var s: Array = valley.land.shrines[i]
		return player.global_position.distance_to(Vector3(s[1], s[2], s[3])) < 9.0)


func _token(i: int) -> void:
	var n: Array = Lore.NAMES[i]
	var at := valley.terrain.ground(Vector3(n[2], 0, n[3]))
	at.y = maxf(at.y, 0.02)
	var o := Node3D.new()
	add_child(o)
	o.global_position = at
	var c := MeshInstance3D.new()
	var m := CylinderMesh.new()
	m.top_radius = 0.035
	m.bottom_radius = 0.04
	m.height = 0.16
	c.mesh = m
	c.material_override = Mats.surface("wax")
	c.position.y = 0.08
	o.add_child(c)
	Fire.make(o, Vector3.UP * 0.16, 0.09, 0.9, 4.5, false, false, Color("9cc8ff"))
	_tokens[i] = o
	story.spot(at, "Take what was left behind", func() -> void:
		Game.state.names.append(i)
		player.enter("cast")
		player.person.play("pickup", 0.15, 1.2)
		Sound.play("name", -4.0)
		story.moment("thing", at, [n[0], "A lost name", 5.0, Look.FROST, "n%d" % i, n[1]])
		Game.add_xp(40)
		_tokens[i].queue_free()
		save(), 2.0, func() -> bool: return not i in Game.state.names)


func _chest(i: int, chest: Node3D) -> void:
	if not i in Game.state.camps:
		story.hud.gain("The camp still has teeth.", Look.DIM, "camp")
		return
	Game.state.chests.append(i)
	await player.reach("open", 1.5, chest.global_position, 1.0)
	Waysides.lift(chest)
	Sound.play_at("chest", player, 0.0)
	Fx.glow(player, chest.global_position + Vector3.UP, Look.BRASS, 3.0, 1.2)
	story.moment("thing", chest)
	Game.add_ore(6 if Game.has("s5") else 3)
	Game.add_coins(8 if Game.has("s5") else 4)
	Game.add_xp(30)
	save()


func save() -> void:
	if story.inside == "" and not story.chasing:
		story.remember()


func _light(i: int) -> void:
	var s: Array = valley.land.shrines[i]
	Fog.reveal(s[1], s[3], Fog.BELL if maxf(absf(s[1]), absf(s[3])) > Terrain.HALF else 420.0)
	Roast.offer(story, Vector3(s[1], s[2] + 0.45, s[3]) + Vector3(0.9, 0, 0.9), ways._on_road)
	Fire.make(self, Vector3(s[1], s[2] + 0.45, s[3]) + Vector3(0.9, 0, 0.9), 0.3, 2.4, 11.0)


## The end of the bell-rope, when nobody has it in his hand.
const CORD := Vector3(0, 0.75, 0)


func _cord(i: int, end: Vector3) -> void:
	var s: Array = valley.land.shrines[i]
	var top := Vector3(s[1], s[2] + 1.98, s[3])
	var d := end - top
	_cords[i].global_transform = Transform3D(Basis(Quaternion(Vector3.UP, d.normalized())).scaled_local(Vector3(1, d.length(), 1)), (end + top) * 0.5)


## He takes the rope, pulls it to him, and lets it swing back.
func _ring(i: int) -> void:
	var s: Array = valley.land.shrines[i]
	var hangs := Vector3(s[1], s[2], s[3]) + CORD
	var sk := player.person.skeleton
	var t := 0.0
	var rung := false
	while t < 2.6 and is_instance_valid(player):
		await get_tree().process_frame
		if get_tree().paused:
			continue
		t += get_process_delta_time()
		var held := smoothstep(0.05, 0.40, t) * (1.0 - smoothstep(1.6, 1.85, t))
		var hand := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("hand_l")).origin
		var sway := Vector3(sin(t * 7.0), 0, cos(t * 5.0)) * 0.16 * exp(-maxf(t - 1.7, 0.0) * 4.0) * (1.0 - held)
		_cord(i, (hangs + sway).lerp(hand + (hand - hangs).normalized() * 0.05, held))
		if not rung and t > 0.55:
			rung = true
			Sound.play_at("toll", player, 3.0, 1.0, 120.0)
	_cord(i, hangs)


## The bell: rest, save, travel, spend. Ordinary enemies return.
func rest(i: int) -> void:
	var s: Array = valley.land.shrines[i]
	if not i in Game.state.shrines:
		Game.state.shrines.append(i)
		_light(i)
		story.moment("thing", Vector3(s[1], s[2] + 1.6, s[3]), [s[0], "Bell rung", 3.0, Look.BRASS, "bell"])
		Game.add_xp(25)
	_caught.clear()
	player.act("bell", 1.9, Vector3(s[1], s[2], s[3]))
	_ring(i)
	player.rest()
	for f: Node in get_tree().get_nodes_in_group("fighters"):
		if f is Foe and f.has_meta("wild") and not f.awake:
			f.queue_free()
	for k: String in _live.keys():
		if k.begins_with("camp"):
			_live.erase(k)
	save()
	story.hud.tip("map", "Travel from bell to bell on the map", 6.0)


func arrive(i: int) -> void:
	var s: Array = valley.land.shrines[i]
	await travel({"at": Vector3(s[1] + 2.6, 0, s[3] + 2.6), "face": atan2(-1, -1), "name": s[0], "by": "foot", "there": func() -> void:
		Sound.play("toll", -6.0)
		story.moment("place", Vector3(s[1], s[2], s[3]), [s[0], "", 2.6, Look.BONE, "bell"], "came%d" % i)})


## Somewhere else by a way that he sees on the map: {"at", "face", "name", "by" ("foot" or "wagon"), "fare", "there" (done on arriving)}.
## Whatever stops him sets him down where it happened, and he can go on from there.
func travel(trip: Dictionary) -> void:
	onward = {}
	player.control = false
	await story.fade_out(0.4)
	var end := {"at": Vector3.INF}
	if not story.fast and not story.rush:
		end = await story.main.menu.journey(Track.way(story, player.global_position, trip.at), trip.by, trip.name, trip.get("fare", 0))
	if end.at == Vector3.INF:
		(trip.get("there", func() -> void: pass) as Callable).call()
		await set_down(trip.at, trip.face)
		player.control = true
		return
	await set_down(end.at, end.face)
	player.control = true
	onward = trip
	_stopped = end.at
	_rested = 0.0
	Sound.play("scream", -8.0)
	_set_upon("patrol", end.foes)


## A journey that something has cut short, and where; and how long it has been quiet since.
var onward := {}
var _stopped := Vector3.INF
var _rested := 0.0


## When the road is quiet again he is asked once whether he wants to go on. After that the map still offers it, as long as he is near.
func _further(step: float, p: Vector3) -> void:
	if onward.is_empty():
		return
	if Vector2(p.x - _stopped.x, p.z - _stopped.z).length() > 600.0:
		onward = {}
		return
	if player.fighting() or _live.has("patrol") and not _all_dead(_live.patrol):
		_rested = 0.0
		return
	var was := _rested
	_rested += step
	if was < 2.5 and _rested >= 2.5 and may_leave():
		story.hud.gain("The road is quiet again. On to %s?" % onward.name, Look.BRASS, "road")
		var k: int = await story.ask(null, ["Go on to %s" % onward.name, "Stay here"], 20.0)
		if k == 0:
			go_on()


func go_on() -> void:
	if may_leave() and not onward.is_empty():
		travel(onward)


## Somebody was waiting out of sight beside the road, and comes running.
func _set_upon(key: String, kinds: Array) -> void:
	if _live.has(key):
		_leave(key)
	for f: Foe in _spawn(key, kinds, valley.terrain.ground(player.global_position - player.forward() * 9.0), 1.7):
		f.come_in()


## Whether the hours belong to him, and not to a chapter that is played at a time of its own.
func time_is_his() -> bool:
	return Game.state.hour >= 0.0


func may_wait() -> bool:
	return Game.state.mission >= 1 and time_is_his() and player.alive() and player.control and may_leave() and player.mount == null and not player.small \
		and ways.contest == null and get_tree().get_nodes_in_group("fighters").all(func(f: Node) -> bool: return not (f is Foe and f.team != 0 and f.awake and f.alive()))


## He folds his arms and lets the hours go by; the sky goes with them. Among people he sees only the end of it, or they would all run.
## Whoever waits on the open road by night may be found there.
func pass_time(hours: float, clock: Clock) -> void:
	if not may_wait():
		clock.leave()
		return
	var p := player.global_position
	var among: bool = Vector2(p.x, p.z - 300.0).length() < 220.0 or valley.wide.plan.places.any(func(q: Array) -> bool: return Vector2(p.x - q[1], p.z - q[3]).length() < q[4] + 120.0)
	var from: float = Game.state.hour
	var to := from + hours
	var found := INF
	if not among and Game.state.mission >= 2 and not Rooms.sheltered() and Vector2(p.x - Valley.HOME.x, p.z - Valley.HOME.z).length() > 150.0:
		for h in range(ceili(from), ceili(to)):
			if (h % 24 >= 19 or h % 24 < 6) and randf() < 0.07:
				found = float(h)
				break
	player.control = false
	player.enter("scene")
	player.person.loop("arms_folded", 0.4)
	if among:
		await story.fade_out(0.6)
	# The clock starts slowly, runs, and comes to rest
	var secs := clampf(1.8 + hours * 0.28, 2.0, 7.0) * (0.55 if among else 1.0)
	var gone := 0.0
	while Game.state.hour < minf(to, found) and is_instance_valid(player) and player.alive() and not player.fighting():
		await get_tree().process_frame
		if get_tree().paused:
			continue
		gone = minf(gone + get_process_delta_time() / secs, 1.0)
		Game.state.hour = lerpf(from, to, smoothstep(0.0, 1.0, gone)) if gone < 1.0 else to
		story.sky_now(0.9)
	clock.leave()
	if not is_instance_valid(player) or not player.alive():
		return
	town.settle()
	player.enter("move")
	player.control = true
	if among:
		await story.fade_in(0.8)
	if found <= Game.state.hour:
		story.hud.banner("You are not alone", "", 2.0, Look.BLOOD)
		_set_upon("patrol", ["runner", "runner"] if randf() < 0.6 else ["reaver", "runner"])
		return
	var h := Town.hour()
	story.hud.banner("%d:%02d" % [int(h), int(h * 6.0) % 6 * 10], Clock.length(hours) + " later", 2.6, Look.BRASS, "glass")
	save()


## Whether the story lets him go where he likes just now.
func may_leave() -> bool:
	return story.inside == "" and not (story.busy or story.chasing or story.quiet or Game.flag("no_rest") or player.fighting() or player.hauls or player.bears)


## Somewhere else, while the picture is black.
func set_down(at: Vector3, face: float) -> void:
	story.stage(valley.terrain.ground(at), face)
	await get_tree().physics_frame
	save()
	await story.fade_in(0.7)


func _spawn(key: String, kinds: Array, c: Vector3, r := 6.0) -> Array:
	var out := []
	for i in kinds.size():
		var a := i * TAU / kinds.size() + 0.4
		var f := Foe.spawn(story.main, kinds[i], valley.terrain.ground(c + Vector3(cos(a) * r, 0, sin(a) * r)) + Vector3.UP * 0.1, a)
		if r > 0.0:
			# One keeps watch, the others look into the fire
			f.facing = atan2(cos(a), sin(a)) + (0.0 if i == 0 else PI)
		f.terrain = valley.terrain
		f.set_meta("wild", true)
		out.append(f)
	_live[key] = out
	return out


func _physics_process(dt: float) -> void:
	_t += dt
	if _t < 0.5:
		return
	var step := _t
	_t = 0.0
	if player == null or story.inside != "" or story.chasing or story.quiet or story.hud.in_cinema() or Game.state.mission < 1:
		story.hud.marks = []
		return
	Game.state.time += step
	var p := player.global_position
	_marks(p)
	_further(step, p)
	for i in valley.land.camps.size():
		var c: Array = valley.land.camps[i]
		var at := Vector3(c[1], c[2], c[3])
		var key := "camp%d" % i
		var d := p.distance_to(at)
		if d < 165.0 and not _live.has(key) and not i in Game.state.camps:
			Person.expect(CAMPS[i].map(func(k: String) -> String: return Rules.foe(k).who))
		if d < 130.0 and not _live.has(key) and not i in Game.state.camps and (story.hud.dark() or not Paths.seen(at)):
			_spawn(key, CAMPS[i], at)
		elif d > 175.0 and _live.has(key) and not i in Game.state.camps:
			_leave(key)
		elif _live.has(key) and not i in Game.state.camps and _all_dead(_live[key]):
			Game.state.camps.append(i)
			story.moment("deed", null, [c[0], "Camp cleared", 3.0, Look.BRASS, "camp"])
			Sound.play("victory", -4.0)
			Game.add_xp(60)
			Game.add_ore(2)
			Game.add_coins(4)
			save()
		elif _live.has(key) and d < 70.0 and _camp != i and not i in Game.state.camps:
			_camp = i
			story.moment("place", at, [c[0], "Percht camp", 2.4, Color("d06a48")])
	if Game.flag("board"):
		for i in HUNTS.size():
			var h: Array = HUNTS[i]
			var at := valley.terrain.ground(Vector3(h[1], 0, h[2]))
			var key := "hunt%d" % i
			if i in Game.state.hunts:
				continue
			if not _live.has(key) and p.distance_to(at) < 120.0 and (story.hud.dark() or not Paths.seen(at)):
				_spawn(key, [h[0]], at, 0.0)
			elif _live.has(key) and _all_dead(_live[key]):
				Game.state.hunts.append(i)
				story.moment("deed", null, [Rules.foe(h[0]).name, "Hunt finished", 3.4, Look.BRASS, "board"])
				Sound.play("victory", -2.0)
				Game.state.points += 1
				Game.add_ore(5)
				Game.add_coins(9)
				save()
	_roam(step, p)


func _leave(key: String) -> void:
	for f: Variant in _live[key]:
		if is_instance_valid(f):
			f.queue_free()
	_live.erase(key)


func _all_dead(list: Array) -> bool:
	return list.all(func(f: Variant) -> bool: return not is_instance_valid(f) or not f.alive() and f.state != "held")


func _marks(p: Vector3) -> void:
	var m := []
	var sight := 2.0 if Game.has("y3") else 1.0
	if Game.has("s3") or Nights.on(5):
		for id: int in _veins:
			m.append(["seam", _veins[id], 400.0 if Nights.on(5) else 90.0])
	if Game.has("s3"):
		for i in valley.land.camps.size():
			if not i in Game.state.chests:
				var c: Array = valley.land.camps[i]
				m.append(["chest", Vector3(c[1] + 4.0, c[2], c[3] + 3.0), 120.0])
	if Game.owns("hook"):
		for at in _holes_at:
			m.append(["hole", at, 120.0])
	if Game.has("h2"):
		for b in player.quarry.beasts:
			m.append(["beast", b.global_position, 90.0])
	for i in valley.land.shrines.size():
		var s: Array = valley.land.shrines[i]
		m.append(["shrine", Vector3(s[1], s[2], s[3]), 6000.0 if i in Game.state.shrines else 170.0])
	for i in valley.land.camps.size():
		if not i in Game.state.camps:
			var c: Array = valley.land.camps[i]
			m.append(["camp", Vector3(c[1], c[2], c[3]), 150.0])
	for i in Lore.NAMES.size():
		if not i in Game.state.names:
			m.append(["name", Vector3(Lore.NAMES[i][2], p.y, Lore.NAMES[i][3]), 70.0 * sight * (3.0 if Nights.on(6) else 1.0)])
	if _live.has("trouble") and _called:
		m.append(["trouble", story.cast["trouble"].global_position, 90.0])
	for i in Lore.CROSSES.size():
		if not Game.flag("cross%d" % i):
			m.append(["cross", Vector3(Lore.CROSSES[i][2], p.y, Lore.CROSSES[i][3]), 110.0 * sight])
	if Game.flag("board"):
		for i in HUNTS.size():
			if not i in Game.state.hunts:
				m.append(["hunt", Vector3(HUNTS[i][1], p.y, HUNTS[i][2]), 1e9])
	if not Waysides.found("fir"):
		m.append(["fir", Vector3(Yule.FIR.x, p.y, Yule.FIR.y), 160.0])
	m.append(["home", Valley.HOME, 1500.0])
	for i: int in Carter.STOPS:
		if i != Carter.HOME:
			m.append(["stop", Vector3(Carter.STOPS[i][0], p.y, Carter.STOPS[i][1]), 260.0])
	for i: int in Smuggler.NOOKS:
		if Smuggler.found(i) and Smuggler.out():
			m.append(["nook", Vector3(Smuggler.NOOKS[i][0], p.y, Smuggler.NOOKS[i][1]), 260.0])
	for i: int in Stable.YARDS:
		m.append(["yard", Vector3(Stable.YARDS[i][0], p.y, Stable.YARDS[i][1]), 260.0])
	m.append_array(folk.marks())
	m.append_array(ways.marks())
	story.hud.marks = m
	if maxf(absf(p.x), absf(p.z)) > 600.0 and ways.contest == null and not Game.flag("whistled" if Stable.owned() else "on_foot"):
		if Stable.owned():
			Game.set_flag("whistled")
			story.hud.tip("interact", "Hold to whistle for your horse", 9.0)
		else:
			Game.set_flag("on_foot")
			story.hud.tip("map", "A horse dealer stands at the edge of Kaltental, and in every larger place", 9.0)


const TROUBLE := [["man_1", ["runner", "runner"]], ["woman_1", ["runner", "reaver"]], ["man_2", ["reaver", "runner", "runner"]]]


## A neighbour on the road, cornered by masked ones who have eyes for nobody else. Three times in a playthrough.
func _trouble(step: float, p: Vector3) -> void:
	var n := range(TROUBLE.size()).filter(func(i: int) -> bool: return Game.flag("helped%d" % i)).size()
	if _live.has("trouble"):
		var a: Actor = story.cast.get("trouble")
		var d: float = a.global_position.distance_to(player.global_position)
		if not _called and d < 38.0:
			_called = true
			match n:
				0: story.bark("man_1", "Help! Somebody! Over here!")
				1: story.bark("woman_1", "Get away from me! Help! Help me!")
				2: story.bark("man_2", "Leave an old man be, you devils!")
		if _all_dead(_live["trouble"]):
			_live.erase("trouble")
			_cry = randf_range(260.0, 400.0)
			Game.set_flag("helped%d" % n)
			a.rest = "idle"
			a.person.loop("idle", 0.6)
			a.watch = player
			match n:
				0: story.bark("man_1", "I only went for firewood. Take this. It was meant for the church, and the church can wait.")
				1: story.bark("woman_1", "They asked me my name. They kept asking me my name. Here, take it, I do not want to carry it any more.")
				2: story.bark("man_2", "Seventy winters I have walked this road. Take it, lad. You will need it more than I.")
			Sound.play("victory", -8.0)
			Game.add_xp(50)
			Game.add_ore(3)
			save()
			await get_tree().create_timer(9.0, false).timeout
			if is_instance_valid(a) and story.cast.get("trouble") == a:
				story.dismiss("trouble")
		elif d > 120.0:
			_leave("trouble")
			story.dismiss("trouble", true)
			_cry = 60.0
		return
	_cry -= step
	if _cry > 0.0 or n >= TROUBLE.size() or story.here("trouble"):
		return
	_cry = 5.0
	var go := Vector3(player.velocity.x, 0, player.velocity.z)
	if go.length() < 3.0 or valley.land.camps.any(func(c: Array) -> bool: return p.distance_to(Vector3(c[1], c[2], c[3])) < 140.0):
		return
	var at := Paths.hidden(p + go.normalized() * 46.0, 0.0, 16.0)
	if at == Vector3.INF or at.y < 0.5:
		return
	_called = false
	story.actor("trouble", at, atan2(p.x - at.x, p.z - at.z), "crouch", TROUBLE[n][0])
	for f: Foe in _spawn("trouble", TROUBLE[n][1], at, 2.3):
		var to := at - f.global_position
		f.facing = atan2(to.x, to.z)


func _roam(step: float, p: Vector3) -> void:
	var town := Vector2(p.x, p.z - 300).length() < 110 or Rooms.sheltered()
	if Game.state.mission >= 2 and not story.busy and (_live.has("trouble") or not town and ways.contest == null and not player.fighting()):
		_trouble(step, p)
	if Game.state.mission >= 2 and not town and not story.busy and ways.contest == null and not player.fighting():
		_patrol -= step * (0.0 if Nights.on(3) else (2.0 if Nights.on(4) else 1.0))
		if _patrol <= 0.0:
			_patrol = randf_range(80.0, 150.0)
			if _live.has("patrol"):
				_leave("patrol")
			if player.global_position.y > 0.5:
				_set_upon("patrol", [["runner", "runner"], ["reaver", "runner"], ["shield", "runner"], ["reaver", "reaver"], ["runner", "runner", "runner"]].pick_random())
	_storm -= step
	if _storm <= 0.0 and not story.busy:
		_storming = not _storming
		_storm = randf_range(60.0, 90.0) * (0.5 if Game.has("y5") else 1.0) if _storming else randf_range(240.0, 420.0)
		story.air.set_mood("blizzard" if _storming else story.weather(), 14.0)
		if _storming:
			story.hud.banner("The White Wind", "", 2.4, Look.FROST)
