class_name Quarry
extends Node3D
## The game of the valley: small herds that keep away from people, a fox now and then, a hare. What is shot can be skinned.

var story: Director
var player: Player
var valley: Valley
var beasts: Array[Beast] = []
var _next := 12.0
## Until wolves may be about again.
var _wolves := 150.0


func _physics_process(dt: float) -> void:
	for b: Beast in beasts.duplicate():
		var far := b.global_position.distance_to(player.global_position)
		if far > (75.0 if b.kind == "hare" else 130.0):
			_gone(b)
	if player.global_position.y < -100.0 or Rooms.sheltered() or story.hud.in_cinema():
		return
	_next -= dt
	_wolves -= dt
	if _next <= 0.0:
		_next = randf_range(35.0, 70.0) if story.alive_foes().is_empty() and _come() else 7.0


func _gone(b: Beast) -> void:
	beasts.erase(b)
	_unoffer(b)
	b.queue_free()


func _unoffer(b: Beast) -> void:
	story.spots = story.spots.filter(func(s: Dictionary) -> bool: return not s.at is Beast or s.at != b)


## A herd steps out of the wood where nobody was looking.
func _come() -> bool:
	if beasts.filter(func(b: Beast) -> bool: return not b.skinned).size() > 5:
		return false
	var luck := randf()
	var kinds := ["hare"]
	if luck > 0.42:
		kinds = ["fox"]
	if luck > 0.56:
		kinds = ["hind", "hind", "hind"].slice(randi() % 2)
		if randf() < 0.4:
			kinds.append("stag")
	if _wolves < 0.0 and _wild_night() and not Nights.on(3):
		kinds = ["wolf", "wolf", "wolf"].slice(0 if Game.settings.difficulty > 0 else 1)
		_wolves = randf_range(260.0, 480.0)
	var small: bool = kinds[0] == "hare"
	var at := Paths.hidden(player.global_position, 13.0 if small else 30.0, 26.0 if small else 58.0)
	return at != Vector3.INF and at.y > 0.2 and Vector2(at.x, at.z - 306.0).length() > 85.0 and not settle(kinds, at).is_empty()


## Beyond the valley, between dusk and morning, in the woods and away from people.
func _wild_night() -> bool:
	var p := player.global_position
	return maxf(absf(p.x), absf(p.z)) > 1000.0 and Atmosphere.at_hour(maxf(Game.state.hour, 0.0)) in ["night", "snowfall", "frosty", "dusk", "morning", "mist"] and valley.terrain.wild(p.x, p.z).g > 0.2 and story.main.wilds.ways.contest == null \
			and not valley.wide.plan.places.any(func(q: Array) -> bool: return Vector2(q[1] - p.x, q[3] - p.z).length() < q[4] + 130.0)


func settle(kinds: Array, at: Vector3) -> Array:
	var herd := []
	var turn := randf() * TAU
	for i in kinds.size():
		var p := at
		for n in 9:
			p = at + Vector3(sin(i * 2.4 + n * 0.7), 0, cos(i * 2.4 + n * 0.7)) * (0.0 if i == 0 else 2.6 + i)
			if i == 0 or _room(p):
				break
		if i > 0 and not _room(p):
			continue
		var b := Beast.make(kinds[i])
		b.player = player
		b.valley = valley
		b.herd = herd
		b._dir = Vector3.FORWARD.rotated(Vector3.UP, turn + randf_range(-0.9, 0.9))
		add_child(b)
		b.global_position = valley.terrain.ground(p)
		b.global_basis = Basis.looking_at(b._dir, Vector3.UP)
		herd.append(b)
		beasts.append(b)
	return herd


## Nothing stands here. Paths knows only the ground close round the player, and herds come from farther off.
func _room(p: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.6
	q.shape = ball
	q.transform.origin = valley.terrain.ground(p) + Vector3.UP * 1.0
	q.collision_mask = 1
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


## Where somebody looking from a to b sets eyes on an animal, or b if there is none. The bow is not where the eye is.
func sighted(a: Vector3, b: Vector3) -> Vector3:
	for o in beasts:
		if o.met(a, b):
			b = Geometry3D.get_closest_point_to_segment(o.heart(), a, b)
	return b


## Something flies from a to b: is an animal in the way? It is hurt, and handed back.
func struck(a: Vector3, b: Vector3, dmg: float, room := 0.0) -> Beast:
	for o in beasts:
		if o.met(a, b, room):
			# What has not heard him coming does not flinch
			o.wound(dmg * (2.0 if o.state == "graze" else 1.0))
			if not o.alive():
				story.spot(o, o.data.words, func() -> void: _skin(o), 2.3, func() -> bool: return not player.unarmed)
			return o
	return null


## The one he looks at, for a throw.
func ahead(from: Vector3, look: Vector3, reach: float) -> Beast:
	var best: Beast = null
	var least := 0.22
	for o in beasts:
		var d := o.heart() - from
		var a := look.angle_to(d)
		if o.alive() and d.length() < reach and a < least:
			least = a
			best = o
	return best


## Cuts until the hide is off.
const CUTS := 4


func _skin(b: Beast) -> void:
	if not b in beasts or b.skinned or player.state != "move":
		return
	var whole := true
	if b.kind == "hare":
		# Taken as it is
		player.act("kneel_work", 1.3, b.trunk(), 1.6)
		await get_tree().create_timer(0.7, false).timeout
		whole = is_instance_valid(b) and player.state == "cast"
	elif b.kind == "hubertus":
		player.act("pray", 2.6, b.trunk())
		await get_tree().create_timer(2.0, false).timeout
		whole = is_instance_valid(b) and player.state == "cast"
	else:
		whole = await _flay(b)
	if not whole or not is_instance_valid(b) or not b in beasts or b.skinned:
		return
	for id: String in b.data.gives:
		var n: int = b.data.gives[id]
		if Rules.GOODS[id].kind == "meat" and Game.has("h6"):
			n *= 2
		if Rules.GOODS[id].kind == "pelt" and Game.has("h3"):
			n += 1
		Game.add_goods(id, n)
	if b.bolts > 0:
		Game.add_goods("bolt", b.bolts)
	Game.add_xp(b.data.xp)
	if not b.data.has("legend"):
		story.moment("deed", null, [String(b.data.words).get_slice(" the ", 1).capitalize(), "The first one", 2.6, Look.BRASS, "paw"], "first_" + b.kind)
	if b.data.has("legend"):
		story.main.wilds.ways.felled(b.kind)
	if b.kind == "hubertus":
		Fx.snow(self, b.trunk(), 60, 1.6)
	if b.kind in ["hare", "hubertus"]:
		_gone(b)
	else:
		# What he leaves lying is for the ravens
		b.skinned = true
		_unoffer(b)


## Cut by cut the hide comes off, from the haunch to the neck, and what was warm inside smokes in the cold.
## False when somebody had other plans for him; then he can go on where he stopped.
func _flay(b: Beast) -> bool:
	var p := player
	var trunk := b.trunk()
	var fore := (-b.global_basis.z * Vector3(1, 0, 1)).normalized()
	# From behind its back, clear of the legs
	var out := ((trunk - b.global_position) * Vector3(1, 0, 1)).slide(fore).normalized()
	var stand: Vector3 = trunk + out * (b.data.wide * 0.8 + 0.42)
	p.control = false
	p.enter("cast")
	if (p.global_position - trunk).dot(out) < b.data.wide:
		for way: Vector3 in [trunk - out * 0.5 - fore * (b.data.long + 0.75), stand - fore * (b.data.long * 0.5 + 0.2)]:
			if not await _walk(b, way):
				p.control = true
				return false
	p.facing = atan2(-out.x, -out.z)
	# The axe lies in the snow meanwhile
	p.arm("")
	if is_instance_valid(p._slung):
		p._slung.visible = false
	var axe := _laid(Fighter.blade(p.in_hand()), stand + out.cross(Vector3.UP) * 0.62, out)
	p.person.hold(_knife(), "r", 0.0, p.person.skeleton.motion_scale)
	p.person.loop("kneel_work", 0.35, 0.85)
	p.began.emit("skin")
	var whole := true
	var from := b.flayed
	var t := 0.0
	var next := 0.65
	while whole and t < 0.65 + CUTS * 0.75:
		await Game.tick()
		var dt := get_physics_process_delta_time()
		whole = is_instance_valid(b) and b in beasts and p.state == "cast" and not p.fighting()
		if not whole:
			break
		p.t = 0.0
		t += dt
		var at := p.global_position.lerp(stand, 1.0 - exp(-7.0 * dt))
		p.global_position = Vector3(at.x, p.global_position.y, at.z)
		if t >= next and t < 0.6 + CUTS * 0.75:
			next += 0.75
			Sound.play_at("flay", p, -9.0, randf_range(0.9, 1.12) * (1.15 if b.data.tall < 0.7 else 1.0))
			var where: Vector3 = trunk + fore * b.data.long * lerpf(-0.8, 0.8, b.flayed)
			Fx.sear(self, where + Vector3.UP * b.data.wide * 0.6, false)
			Fx.stain(get_tree().current_scene, valley.terrain.ground(where + out * randf_range(-0.1, 0.35)), 0.30 + 0.35 * b.data.tall)
		b.flay(maxf(from, clampf((t - 0.65) / (CUTS * 0.75 - 0.1), 0.0, 1.0)))
	for n in p.person.skeleton.find_children("Knife", "", true, false):
		n.get_parent().queue_free()
	axe.queue_free()
	p.control = true
	if p.state == "cast":
		p.enter("move")
	p.refresh()
	return whole


## On his own feet to a place close by. False when something came between.
func _walk(b: Beast, goal: Vector3) -> bool:
	var p := player
	var till := Time.get_ticks_msec() + 4000
	while Time.get_ticks_msec() < till:
		await Game.tick()
		if not is_instance_valid(b) or p.state != "cast" or p.fighting():
			return false
		var d := (goal - p.global_position) * Vector3(1, 0, 1)
		if d.length() < 0.12:
			break
		p.t = 0.0
		p.facing = lerp_angle(p.facing, atan2(d.x, d.z), 0.2)
		p.person.go("walk_f", 1.7)
		var to := p.global_position + d.normalized() * minf(1.7 * get_physics_process_delta_time(), d.length())
		p.global_position = Vector3(to.x, valley.terrain.ground(to).y, to.z)
	return true


## Flat on the ground, whatever shape it has: its thinnest side is up.
func _laid(what: Node3D, at: Vector3, along: Vector3) -> Node3D:
	add_child(what)
	var box := AABB()
	for m: MeshInstance3D in what.find_children("*", "MeshInstance3D", true, false) + ([what] if what is MeshInstance3D else []):
		var one: AABB = what.global_transform.affine_inverse() * m.global_transform * m.get_aabb()
		box = one if box.size == Vector3.ZERO else box.merge(one)
	var flat := box.size.x < box.size.z
	var up := (valley.terrain.ground(at + Vector3(0.4, 0, 0)) - valley.terrain.ground(at - Vector3(0.4, 0, 0))).cross(valley.terrain.ground(at + Vector3(0, 0, 0.4)) - valley.terrain.ground(at - Vector3(0, 0, 0.4))).normalized()
	up *= signf(up.y)
	var y := along.slide(up).normalized()
	var turn := Basis(up, y, up.cross(y)) if flat else Basis(y.cross(up), y, up)
	what.global_transform = Transform3D(turn, valley.terrain.ground(at) + up * ((box.size.x if flat else box.size.z) * 0.5 + 0.005) - turn * box.get_center())
	return what


static func _knife() -> Node3D:
	var n := Node3D.new()
	n.name = "Knife"
	Contest._part(n, Contest._drum(0.013, 0.105, 0.011, 10), "horn", Vector3.ZERO)
	var blade := PrismMesh.new()
	blade.left_to_right = 0.12
	blade.size = Vector3(0.026, 0.125, 0.0035)
	Contest._part(n, blade, "edge", Vector3(0, 0.114, 0))
	return n
