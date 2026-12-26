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
	if player.global_position.y < -100.0 or story.hud.in_cinema():
		return
	_next -= dt
	_wolves -= dt
	if _next <= 0.0:
		_next = randf_range(35.0, 70.0) if story.alive_foes().is_empty() and _come() else 7.0


func _gone(b: Beast) -> void:
	beasts.erase(b)
	story.spots = story.spots.filter(func(s: Dictionary) -> bool: return not s.at is Beast or s.at != b)
	b.queue_free()


## A herd steps out of the wood where nobody was looking.
func _come() -> bool:
	if beasts.size() > 5:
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


func _skin(b: Beast) -> void:
	if not b in beasts:
		return
	player.enter("cast")
	player.person.play("kneel_work", 0.2, 1.3)
	Sound.play_at("snip", player, -8.0, 0.7)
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
	if b.data.has("legend"):
		story.main.wilds.ways.felled(b.kind)
	_gone(b)
