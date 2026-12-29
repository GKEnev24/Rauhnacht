class_name Story
extends Director
## The people of Kaltental and the first eleven missions written. Every step begins by setting its own scene, so a saved game can resume at any of them.
## The order of play, and the other eight, are in saga.gd.

## The weather a mission is played in; saga.gd knows the order.
func _outside(song := "wander") -> void:
	if inside == "":
		air.set_mood(weather(), 8.0)
	Sound.music(song)


# ---- The people of Kaltental ----

func people() -> void:
	var list := [["ottilie", 22.4, 293.2, -1.28, "idle", "Talk and trade with Ottilie"], ["hanne", 3.4, 309.0, -2.3, "arms_folded", "Talk and trade with Hanne"], ["veit", -9.0, 266.5, 0.3, "lean", "Talk to Old Veit"], ["korbinian", 25.0, 321.6, -1.6, "arms_folded", "Talk and trade with Korbinian"]]
	if Game.state.mission >= 1:
		list.append(["peddler", 9.6, 296.4, PI, "idle", "Talk and trade with Ignaz"])
		_stall()
	if Game.state.mission < 10:
		list.append(["voss", -26.6, 303.6, 1.6, "idle", "Talk to Voss"])
	list.append_array([["man_1", -3.6, 309.6, 2.3, "idle"], ["man_2", -3.4, 302.6, 0.8, "sit"], ["woman_1", 3.6, 302.8, -0.8, "idle"], ["child_2", 4.6, 303.6, -0.9, "idle"]])
	for p: Array in list:
		if here(p[0]):
			continue
		_homes[p[0]] = p
		var a := actor(p[0], g(p[1], p[2]), p[3], p[4])
		if p.size() > 5:
			spot(a, p[5], func() -> void: _talk_to(p[0]), 2.3, func() -> bool: return is_instance_valid(a) and a.visible and not busy)
		a.rounds = _errands(p[0])
		if p[4] == "sit" and _stool == null:
			_stool = Town.seat(main, g(p[1], p[2]) + Town.SEAT.rotated(Vector3.UP, p[3]), p[3])


var _counter: Node3D
## Old Anton's, by the fire in the square. Walburga sits on it once.
var _stool: Node3D


## The peddler has put his table up in the square, with what he sells on it.
func _stall() -> void:
	if is_instance_valid(_counter):
		return
	_counter = Node3D.new()
	valley.add_child(_counter)
	_counter.position = g(9.6, 295.2)
	var t := valley.place("WoodenTable_01", _counter.position, 0.0, 0.9, -1, 0.25, true, valley)
	t.reparent(_counter)
	var top := 0.0
	for m: MeshInstance3D in t.find_children("*", "MeshInstance3D", true, false):
		top = maxf(top, (m.global_transform * m.mesh.get_aabb()).end.y - _counter.position.y)
	for q: Array in [["brass_goblets", -0.55, 0.05, 0.4, 0.8], ["jug_01", 0.62, 0.12, 1.0, 0.9], ["brass_pot_01", 0.28, 0.14, 0.2, 0.8], ["wooden_bowl_01", -0.10, -0.12, 0.0, 1.0]]:
		var thing := Mats.prop(q[0], 0.15)
		thing.position = Vector3(q[1], top, q[2])
		thing.rotation.y = q[3]
		thing.scale = Vector3.ONE * q[4]
		_counter.add_child(thing)
	for q: Array in [["wine_barrel_01", 11.5, 296.0, 0.4], ["wooden_bucket_01", 11.0, 295.0, 0.9], ["wine_barrel_01", 7.6, 296.4, 1.2]]:
		valley.place(q[0], g(q[1], q[2]), q[3], 1.0, -1, 0.3, true, valley)


## What the village does with its evening while nothing is after it.
func _errands(who: String) -> Array:
	match who:
		"man_1": return [[g(-3.6, 309.6), 2.3, "idle", 22.0, 1.4], [g(-14.4, 330.4), -1.4, "kneel_work", 14.0, 1.4], [g(20.4, 316.0), 1.5, "idle", 12.0, 1.4], [g(0.6, 310.4), PI, "arms_folded", 20.0, 1.3]]
		"woman_1": return [[g(3.6, 302.8), -0.8, "idle", 18.0, 1.3], [g(20.6, 295.0), 2.6, "talk", 14.0, 1.35], [g(-5.0, 268.0), PI, "pray", 16.0, 1.2]]
		"child_2": return [[g(4.6, 303.6), -0.9, "idle", 9.0, 1.4], [g(9.0, 313.0), 2.2, "crouch", 8.0, 3.2], [g(-8.0, 316.0), 0.6, "idle", 5.0, 3.6], [g(-9.0, 300.0), 1.2, "idle", 6.0, 3.4]]
	return []


## Where everyone in the village belongs.
var _homes := {}


## Where they sleep: in front of their own doors, two or three to a house. Ottilie and the peddler have the inn.
const LODGING := {"ottilie": 1, "peddler": 1, "hanne": 7, "veit": 8, "korbinian": 6, "voss": 2, "man_1": 4, "man_2": 5, "woman_1": 4, "child_2": 4}
## Who has gone to bed: {who: whether the door has shut behind them}.
var _abed := {}
var _look_in := 0.0


## On a quiet night they walk home at ten and come out again at six. The story wakes them whenever it needs them.
func _bedtime(dt: float) -> void:
	_look_in -= dt
	if _look_in > 0.0 or player == null:
		return
	_look_in = 0.5
	var h := fposmod(maxf(Game.state.hour, 0.0), 24.0)
	var late: bool = Game.state.mission >= 1 and (h >= 22.0 or h < 6.0) and not busy and not hud.in_cinema() and alive_foes().is_empty()
	if not late:
		if not _abed.is_empty():
			rouse()
		return
	var i := 0
	for who: String in _homes:
		i += 1
		if not here(who) or not cast[who] is Actor:
			continue
		var a: Actor = cast[who]
		var b: Array = valley.land.buildings[LODGING[who]]
		var at := Town.door_of([b[0], b[1], b[3], b[4]])
		var door := g(at.x, at.z)
		if not _abed.has(who):
			# One after another, and nobody who is just being spoken to
			if player.flat_to(a) < 3.0 or randf() < 0.5 and Paths.seen(a.global_position):
				continue
			_abed[who] = false
			a.rounds = []
			if Paths.seen(a.global_position) and Paths.reaches(a.global_position, door):
				a.settle_at(door, b[4] + PI, "idle", 1.4)
			else:
				a.put(door, b[4] + PI, "idle")
		elif not _abed[who] and (a._goal == Vector3.INF or a.flat_to_point(door) < 0.8 or player.flat_to(a) > 70.0):
			_abed[who] = true
			a.visible = false
			Sound.play_at("door", a, -12.0, 1.0, 18.0)


func rouse() -> void:
	for who: String in _abed:
		if not here(who) or not cast[who] is Actor or not _homes.has(who):
			continue
		var a: Actor = cast[who]
		var h: Array = _homes[who]
		a.visible = true
		a.rounds = _errands(who)
		if hud.in_cinema() or hud.dark() or busy or not Paths.seen(a.global_position) and not Paths.seen(g(h[1], h[2])):
			a.put(g(h[1], h[2]), h[3], h[4])
		else:
			a.settle_at(g(h[1], h[2]), h[3], h[4], 1.5)
	_abed.clear()


## Everyone who cannot fight runs for the church and huddles by its wall until it is over; afterwards they walk back.
func _shelter(on: bool) -> void:
	rouse()
	var i := 0
	for who: String in _homes:
		if not here(who) or not cast[who] is Actor:
			continue
		var a: Actor = cast[who]
		var h: Array = _homes[who]
		var to := g(-9.0 + (i % 5) * 1.5, 269.5 - (i / 5) * 1.6) if on else g(h[1], h[2])
		i += 1
		a.rest = "crouch" if on else h[4]
		a.rounds = [] if on else _errands(who)
		if hud.dark() or hud.in_cinema() or not on and not Paths.seen(a.global_position) and not Paths.seen(to):
			a.put(to, 0.0 if on else h[3], a.rest)
		else:
			a.settle_at(to, 0.0 if on else h[3], a.rest, randf_range(4.6, 5.6) if on else 1.7)


## A villager takes up a weapon and fights beside the player.
func _stand(who: String, kind: String) -> Foe:
	rouse()
	if here(who) and cast[who] is Foe:
		return cast[who]
	var from: Vector3 = cast[who].global_position if here(who) else g(player.global_position.x + 2.5, player.global_position.z + 1.5)
	if player.flat_to_point(from) > 60.0:
		from = g(player.global_position.x + 2.5, player.global_position.z + 1.5)
	dismiss(who, true)
	var f := companion(kind, from)
	cast[who] = f
	return f


## The fight is over: whoever took up a weapon is a neighbour again, where they stand.
func _stand_down() -> void:
	for who: String in ["korbinian", "man_1"]:
		if here(who) and cast[who] is Foe:
			var from: Vector3 = cast[who].global_position
			dismiss(who, true)
			people()
			var h: Array = _homes[who]
			cast[who].global_position = g(from.x, from.z)
			if not hud.in_cinema() and not hud.dark():
				(cast[who] as Actor).settle_at(g(h[1], h[2]), h[3], h[4], 1.6)


## The chapters from which a trader has something new to say.
const TALK := {"korbinian": [4, 10], "hanne": [3, 8], "ottilie": [2, 10], "peddler": [7, 15]}


## They say what they have to say once; after that they get straight to business.
func _talk_to(who: String) -> void:
	var trade: bool = Rules.SHOPS.has(who) and Game.state.mission >= 1 and not player.small
	var part_: int = TALK.get(who, []).filter(func(first: int) -> bool: return Game.state.mission >= first).size()
	var heard := "heard_%s_%d" % [who, part_]
	var news: bool = not trade or not Game.flag(heard) or who == "ottilie" and part_ > 0 and not Game.flag("board")
	if not meet(cast[who], who, NAMES[who]):
		return
	Game.set_flag(heard)
	if news:
		await _tell_him(who)
	var said := await converse(who, [["trade", "Show me what you have", "trade"]] if trade else [])
	part()
	if said == "trade":
		_trade(who)


func _tell_him(who: String) -> void:
	var m: int = Game.state.mission
	match who:
		"korbinian":
			if m <= 3:
				await say("korbinian", "Give it here. A dull axe is just a heavy apology.")
			elif m <= 9:
				await say("korbinian", "I keep the forge hot. If I stop, I hear her hammering beside me.", "grief")
			else:
				await say("korbinian", "Bring me every scrap of silver this mountain owes us.", "anger")
		"hanne":
			if m <= 2:
				await say("hanne", "Drink it in small sips. It is mostly spirits, and the rest is worse.")
			elif m <= 7:
				await say("hanne", "You are favouring the left leg. Do not tell me it is nothing. I have buried nothing.")
			else:
				await say("hanne", "My Elsbeth would be eight this winter. I count it every morning. I cannot stop counting.", "grief")
			if Game.state.flasks < 5 and not Game.flag("told_silver"):
				Game.set_flag("told_silver")
				await say("hanne", "Silver keeps the draught from freezing. Leave me some, and you carry one more.")
		"peddler":
			if m <= 6:
				await say("peddler", "Everything has a price tonight, friend. Mine are the only ones written down.")
			elif m <= 14:
				await say("peddler", "Thirty winters I have carried this pack over the pass. Tonight is the first time something carried me back.", "fear")
			else:
				await say("peddler", "You are the best customer I have, Rauch. Do me a kindness, and stay that way.", "warm")
		"ottilie":
			if m < 2:
				await say("ottilie", "Everyone is drinking and nobody is singing. That is how you know.")
			elif not Game.flag("board"):
				await say("ottilie", "Four of them have names now. The ones that have been out there longest.")
				await say("ottilie", "I chalked them on the board. Somebody ought to rub them off.")
				Game.set_flag("board")
				hud.banner("Hunts", "Marked on your compass", 3.0)
			elif m <= 9:
				await say("ottilie", "I leave a lamp in the window for each one that is gone. I am running out of windows.", "grief")
			else:
				await say("ottilie", "Come back and be rude about my soup. That is an order.")
		"veit":
			if m <= 3:
				await say("veit", "Eight bells in this valley. My grandfather said they were not hung to call folk in. They were hung to keep something from walking out.")
			elif m <= 9:
				await say("veit", "I dig small graves with nothing to put in them. If you find what they left behind, bring me the names.")
			else:
				await say("veit", "Seventy winters, and the same priest at every burial. You would think I would have noticed his hands never aged.", "fear")
		"voss":
			await say("voss", "I am doing everything that can be done, Rauch. Everything that has always been done.", "fear")


func _trade(who: String) -> void:
	main.menu.shop(who)
	await main.menu.closed
	main.wilds.save()


## Korbinian works what silver there is into the axe.
func _reforge() -> void:
	if Game.forge():
		player.refresh()
		player.enter("cast")
		player.person.play("chop", 0.1, 1.2)
		Sound.play("forge", 0.0)
		Fx.sparks(player, player.center() + player.forward() * 0.6)
		moment("deed", null, [Rules.AXES[Game.state.axe - 1].name, "The axe is reforged", 4.0, Look.BRASS, "axe_%d" % Game.state.axe, Rules.AXES[Game.state.axe - 1].text])
	elif Game.state.axe < 5:
		hud.gain("The next edge needs %d silver ore" % Rules.forging(), Look.DIM, "ore")


# ---- Prologue: Christmas Eve ----

## The same log since it got dark. Until he is told to do something else.
func _split_wood() -> void:
	var p := player.person
	p.loop("hew", 0.0)
	var was := 1.0
	while p.current == "hew":
		await Game.tick()
		var now: float = p.player.current_animation_position
		if was < Player.LANDS and now >= Player.LANDS and now < 0.5 and p.current == "hew":
			var lip := g(Valley.BLOCK.x, Valley.BLOCK.y) + Vector3.UP * 0.42
			Sound.play_at("chop", player, 0.0, randf_range(0.92, 1.06))
			Fx.chips(player, lip, Vector3.UP)
			Fx.snow(player, lip, 6, 0.4)
		was = now


func _eve() -> void:
	Game.set_flag("no_rest")
	var yard := g(40, 584)
	if at(0):
		busy = true
		air.set_mood("dusk", 0.0)
		Sound.music("hearth", 1.0)
		stage(g(41.6, 586.5), 0.9)
		cine()
		_split_wood()
		var l := actor("liesl", g(37.4, 591.5), 2.4, "idle")
		shot(g(120, 430) + Vector3.UP * 46, g(40, 590) + Vector3.UP * 4, 42, 15.0, g(64, 550) + Vector3.UP * 29, g(40, 590) + Vector3.UP * 3)
		fade_in(2.5)
		await say("matthias", "The war took thirty years. It gave me back an axe, a bad leg, and holes where the winters should be.", "", false)
		await say("matthias", "I asked it for one thing. That when I came home, she would still know me.", "", false)
		shot(g(45.5, 582.0) + Vector3.UP * 1.3, g(40.5, 588) + Vector3.UP * 1.0, 38, 7.0, g(44.6, 582.6) + Vector3.UP * 1.35)
		await wait(1.6)
		l.walk(g(40.2, 588.4), 1.0)
		await say("liesl", "Papa. You have been hitting the same log since it got dark.", "", false)
		player.person.loop("idle", 0.4)
		face_to("matthias", l.global_position)
		await say("matthias", "It keeps getting up again.", "warm")
		await say("liesl", "Frau Hanne says if you are bad, Krampus puts you in his basket and eats you at the top of the mountain.")
		await say("matthias", "Frau Hanne should be careful. She steals cooking apples.", "warm")
		await say("liesl", "Were you bad? In the war?")
		await say("matthias", "Go in and bar the shutters, Liesl. I will bring the wood.", "grief")
		await say("liesl", "You always say wood when it is something else.")
		l.walk(g(40, 597), 1.2)
		shot(g(43.8, 583.4) + Vector3.UP * 1.6, g(40.4, 592) + Vector3.UP * 1.0, 40, 4.0)
		await wait(2.4)
		Sound.play("toll", -9.0, 0.7)
		face_to("matthias", g(20, 520))
		shot(player.global_position + Vector3(-1.1, 1.6, -1.6), _head("matthias"), 32, 4.0, player.global_position + Vector3(-0.8, 1.62, -1.2))
		await wait(1.8)
		await say("matthias", "Bells. There is no one up there to ring them.", "fear", false)
		uncine()
		mark(1)
	if at(1):
		busy = true
		air.set_mood("night", 10.0)
		Sound.music("dread")
		actor("liesl", Vector3(40, Valley.HOME.y, 598.5), PI, "crouch")
		player.immortal = true
		objective("Something is coming up the road", g(24, 560))
		hud.tip("move", "Walk. Move the mouse to look, and hold or tap %s to run" % Look.said("sprint"), 8.0)
		await go("Something is coming up the road", g(34, 566), 9.0)
		var a := foe("runner", g(24, 545))
		hud.tip("light", "Strike. Four quick blows make a chain", 9.0)
		player.lock = a
		await clear()
		bark("matthias", "A man. A man in a goat's skin.")
		await wait(1.6)
		hud.tip("dodge", "Dodge through a blow, then strike at once. Press %s to lock on" % Look.said("lock"), 9.0)
		await fight([["runner", g(26, 548)], ["runner", g(46, 556)]])
		hud.tip("parry", "Parry just before a blow lands, then strike back at once", 10.0)
		await wait(1.0)
		await fight([["reaver", g(28, 552)]])
		hud.tip("heavy", "Hold for a charged blow. A broken enemy can be executed with %s" % Look.said("light"), 9.0)
		await fight([["reaver", g(52, 560)], ["runner", g(22, 562)]])
		mark(2)
	if at(2):
		busy = true
		player.immortal = true
		player.rest()
		air.set_mood("dread", 4.0)
		Sound.music("", 0.6)
		await wait(1.0)
		cine()
		stage(g(38, 578), PI)
		Sound.play("roar", 0.0, 0.7)
		shot(g(39.3, 579.6) + Vector3.UP * 1.75, g(34, 560) + Vector3.UP * 2.4, 40, 6.0, g(38.9, 579.0) + Vector3.UP * 1.72)
		var k := actor("krampus", g(27, 550), 0.6, "boss_idle")
		k.person.scale = Vector3.ONE * 1.12
		k.walk(g(33.5, 566), 1.7)
		await wait(4.0)
		shot(k.global_position + Vector3(1.6, 0.6, 2.6), _head("krampus"), 38, 3.0, k.global_position + Vector3(1.4, 0.9, 2.2))
		await wait(1.8)
		await say("krampus", "Step aside, father. I have come for the child.", "", false)
		await say("matthias", "Then you have come a long way to die.", "anger")
		var where := k.global_position
		dismiss("krampus")
		uncine()
		fence(g(38, 572), 24.0, Color(0.55, 0.2, 0.15, 0.2))
		var f := boss("krampus", where)
		objective("Stand between him and the door")
		var t := 0.0
		while t < 42.0 and player.hp > 2.0:
			await Game.tick()
			t += get_physics_process_delta_time() * (20.0 if fast else 1.0)
		hud.boss = null
		unfence()
		Sound.music("", 0.5)
		where = f.global_position
		pack.erase(f)
		f.queue_free()
		cine()
		stage(g(39, 580), PI)
		player.enter("scene")
		player.person.play("knockdown", 0.05)
		hud._hurt = 1.0
		Sound.play("slam", 0.0)
		k = actor("krampus", g(38.6, 583.6), 0.0, "boss_idle")
		k.person.scale = Vector3.ONE * 1.12
		shot(g(40.6, 578.4) + Vector3.UP * 0.35, g(39.0, 588) + Vector3.UP * 1.3, 48, 9.0, g(40.5, 578.8) + Vector3.UP * 0.4)
		await wait(1.6)
		var l := actor("liesl", g(39.8, 594.5), PI, "idle")
		l.walk(g(39.4, 585.2), 1.2)
		await say("matthias", "Liesl. Run.", "fear", false)
		await wait(2.4)
		shot(g(41.6, 585.6) + Vector3.UP * 0.9, g(38.9, 584.6) + Vector3.UP * 1.1, 40, 5.0)
		await say("liesl", "Do not hurt him any more. I am ready.", "grief", false)
		await wait(0.7)
		k.walk(g(27, 552), 1.6)
		l.walk(g(28.0, 553.2), 1.6)
		shot(g(40.2, 580.6) + Vector3.UP * 0.3, g(33, 568) + Vector3.UP * 1.2, 42, 7.0, g(40.2, 580.6) + Vector3.UP * 0.35)
		await say("matthias", "She took his hand. I saw it. I told myself I had not.", "", false)
		await wait(1.0)
		await fade_out(1.6)
		dismiss("krampus")
		dismiss("liesl")
		player.immortal = false
		hud.objective("")
		await hud_title()


## The name of the game, after the prologue.
func hud_title() -> void:
	Sound.play("title_hit", 2.0)
	var l := Look.label("Rauhnacht", 190, Look.BONE, "black")
	hud.add_child(Look.fill(l))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.modulate.a = 0.0
	var t := l.create_tween()
	t.tween_property(l, "modulate:a", 1.0, 1.4)
	t.tween_interval(2.2)
	t.tween_property(l, "modulate:a", 0.0, 1.2)
	await wait(5.0)
	l.queue_free()


# ---- I: The Empty Bed ----

func _empty_bed() -> void:
	Game.set_flag("no_rest")
	if at(0):
		busy = true
		player.immortal = false
		player.rest()
		air.set_mood(weather(), 0.0)
		Sound.music("grief", 1.0)
		stage(g(40, 588), 0.0)
		player.person.play("broken", 0.0)
		uncine()
		await fade_in(2.0)
		var bed := Valley.HOME + Vector3(-2.6, 0.05, 2.2)
		var rod := Mats.weapon("birch_rod")
		main.add_child(rod)
		rod.global_position = bed + Vector3(0.2, 0.75, 0)
		rod.rotation = Vector3(PI / 2, 0.4, 0)
		objective("Look for Liesl in the house", Vector3(40, 15.5, 598))
		await go("Look for Liesl in the house", Vector3(40, 15.5, 600), 2.6)
		await use(Vector3(38.6, 15.5, 600.6), "Look at the bed", 2.6)
		cine()
		shot(bed + Vector3(2.2, 1.7, -1.4), bed + Vector3(0, 0.6, 0), 40, 7.0, bed + Vector3(1.7, 1.4, -1.0))
		await say("matthias", "The blanket is folded. She folded her blanket.", "", false)
		await say("matthias", "A birch rod on the pillow. That is what he leaves the wicked ones.", "grief", false)
		await say("matthias", "She is eight years old.", "anger", false)
		uncine()
		mark(1)
	if at(1):
		busy = false
		_outside("wander")
		people()
		_shelter(false)
		actor("benedikt", g(-1.0, 300.6), 0.3, "pray")
		ambush(g(17, 508), 34, func() -> void:
			bark("matthias", "More of them. Walking down to the village.")
			for q: Array in [["runner", g(14, 490)], ["runner", g(22, 486)]]:
				foe(q[0], q[1]))
		ambush(g(-11, 432), 32, func() -> void:
			for q: Array in [["reaver", g(-13, 412)], ["runner", g(-4, 408)]]:
				foe(q[0], q[1]))
		await go("Follow the road down to Kaltental", g(0, 322), 8.0)
		await clear()
		mark(2)
	if at(2):
		busy = true
		people()
		var b := actor("benedikt", g(-1.6, 303.0), 0.2, "idle")
		cine()
		stage(g(0.4, 312.6), PI)
		cast.voss.global_position = g(-3.6, 306.4)
		cast.voss.look(player.global_position)
		cast.korbinian.global_position = g(3.2, 312.4)
		cast.korbinian.look(player.global_position)
		cast.hanne.look(player.global_position)
		Sound.music("hearth")
		shot(g(9, 322) + Vector3.UP * 3.0, g(0, 306) + Vector3.UP * 1.0, 45, 6.0, g(6.5, 319) + Vector3.UP * 2.3)
		await wait(2.2)
		await say("hanne", "Matthias. Your head is open. Sit before you fall in the fire.")
		await say("matthias", "Liesl is gone. It came to the door. It had horns.")
		await say("man_1", "Krampus. He came for the Stahl girl, and he came for my brother's boy.", "fear")
		await say("voss", "Every Christmas since the famine, one child. We mourn, and we go on. That is what a village is.")
		await say("matthias", "You go on.", "anger")
		await say("korbinian", "My Marta went up after our girl last winter. She did not come down.", "grief")
		await say("voss", "And neither will you. I forbid anyone to leave the light of this square.", "fear")
		b.look(player.global_position)
		await say("benedikt", "Let the man alone, Aldric. Grief has never asked a burgomaster's leave.", "warm")
		await say("benedikt", "My son. There is a way, and I am too old to walk it.")
		await say("benedikt", "Three great bells were hung to bind the beast's strength. In the clearing. In the drowned church. In the white fortress.")
		await say("benedikt", "Hanne's people stopped ringing them when the war came. Ring them again, all three, and he can be killed like any goat.")
		await say("matthias", "And Liesl?")
		await say("benedikt", "He keeps them until Twelfth Night. She is alive. I would stake my soul on it.", "warm")
		uncine()
		mark(3)
	if at(3):
		busy = true
		people()
		_stand("korbinian", "smith")
		_stand("man_1", "guard")
		_shelter(true)
		dismiss("benedikt")
		Sound.play("scream", 0.0)
		Sound.music("battle", 0.6)
		bark("woman_1", "They are in the lanes! They are inside the walls!")
		objective("Defend Kaltental")
		var c := g(0, 306)
		await fight(around(c, ["runner", "runner", "runner"], 24, 0.0, 2.2))
		hud.tip("heal", "Drink a flask to heal. A bell shrine refills them", 8.0)
		await fight(around(c, ["reaver", "runner", "reaver"], 24, PI, 2.4))
		bark("korbinian", "That one has a shield! Charge your blow and split it!")
		await fight(around(c, ["shield", "runner", "runner", "reaver"], 24, -PI / 2, 2.4))
		Sound.music("wander", 3.0)
		mark(4)
	if at(4):
		busy = true
		people()
		_stand_down()
		_shelter(false)
		await wait(2.0)
		await fade_out(0.5)
		cine()
		var smith := cast.korbinian as Actor
		smith.put(g(25.0, 321.6), smith.facing, "arms_folded")
		smith.look(g(20.6, 320.6))
		stage(g(20.6, 320.6), 1.4)
		await fade_in(0.5)
		await say("korbinian", "Thirty years I have made ploughs. Give me that axe for one minute.")
		await say("korbinian", "There is silver in our mountain, and they do not like silver. Bring me ore, and I will teach this thing to bite.")
		uncine()
		Game.add_ore(5)
		await use(cast.korbinian, "Have the axe reforged", 2.6)
		_reforge()
		await wait(1.6)
		hud.tip("inventory", "Your axe, your flasks and all you carry are in the inventory", 7.0)
		Game.state.flags.erase("no_rest")
		mark(5)
	if at(5):
		busy = false
		people()
		Game.state.flags.erase("no_rest")
		var s: Array = valley.land.shrines[1]
		if not 1 in Game.state.shrines:
			objective("Rest at the Kaltental bell", Vector3(s[1], s[2], s[3]))
			hud.tip("interact", "A bell restores you, saves the game and lets you travel", 9.0)
			while not 1 in Game.state.shrines:
				await get_tree().create_timer(0.3, false).timeout
			await wait(1.6)
		hud.tip("skills", "Spend skill points. The valley is open: camps, hunts, silver, lost names", 10.0)


# ---- II: The Bell Road ----

func _bell_road() -> void:
	people()
	var hanged := g(-258, 150)
	var bell := g(-430, 60)
	if at(0):
		busy = false
		_outside()
		ambush(g(-108, 231), 30, func() -> void:
			bark("matthias", "Small feet in the snow. Walking beside big ones. Not dragged.")
			for q: Array in [["runner", g(-122, 218)], ["reaver", g(-126, 226)]]:
				foe(q[0], q[1]))
		ambush(g(-196, 186), 28, func() -> void:
			foe("marksman", g(-222, 170))
			foe("runner", g(-212, 182))
			bark("matthias", "One of them has a gun. Get behind something."))
		await go("Take the Bell Road into the forest", hanged, 22.0)
		mark(1)
	if at(1):
		busy = true
		air.set_mood(weather(), 4.0)
		Sound.music("dread")
		bark("matthias", "Cages. Every one of them child sized. Every one of them open.")
		objective("Search the hanged camp", hanged)
		await fight([["runner", g(-268, 146)], ["runner", g(-266, 158)], ["reaver", g(-272, 150)]])
		await fight([["ringer", g(-278, 150)], ["reaver", g(-272, 160)], ["runner", g(-270, 140)]])
		await wait(1.0)
		var d := actor("percht", g(-262, 152), 0.0, "broken", "percht_reaver")
		d.person.play("broken", 0.0)
		await use(d, "Stand over the last one", 3.2)
		cine()
		await say("percht", "My girl. She has a blue ribbon. Have you seen my girl?", "", false)
		face_to("matthias", d.global_position)
		await say("matthias", "What did you say?")
		d.person.play("death_1", 0.2)
		await wait(1.6)
		await say("matthias", "They steal voices, too.", "fear")
		uncine()
		mark(2)
	if at(2):
		busy = false
		ambush(g(-337, 118), 28, func() -> void:
			for q: Array in [["shield", g(-352, 110)], ["runner", g(-346, 122)], ["runner", g(-354, 104)]]:
				foe(q[0], q[1]))
		_bell_at(bell)
		await go("Find the first great bell", bell, 20.0)
		await clear()
		busy = true
		mark(3)
	if at(3):
		busy = true
		_bell_at(bell)
		air.set_mood(weather(), 2.0)
		Sound.music("", 2.0)
		await use(bell, "Ring the bell in the clearing", 4.0)
		cine()
		Sound.play("toll", 4.0, 0.75)
		shot(bell + Vector3(4.5, 1.2, 5.5), bell + Vector3.UP * 2.6, 45, 4.0, bell + Vector3(6, 1.0, 7), bell + Vector3.UP * 3.0)
		await wait(3.0)
		Sound.play("goat", 2.0)
		shot(bell + Vector3(2.2, 1.7, -3.6), g(-430, 112) + Vector3.UP * 4.0, 50, 3.0)
		await say("matthias", "Something answered.", "fear", false)
		var there := g(-430, 98)
		var h := actor("habergeiss", there, PI, "lurk")
		h.act("roar")
		Sound.play("roar", 3.0, 1.25)
		shot(there + Vector3(1.8, 0.5, -4.2), there + Vector3.UP * 1.9, 46, 2.6, there + Vector3(1.0, 0.8, -3.0))
		hud.banner("The Habergeiss", "Goat of the Long Night", 2.6, Look.BLOOD)
		await wait(2.7)
		dismiss("habergeiss")
		uncine()
		stage(g(-430, 79), 0.0)
		fence(g(-430, 86), 24.0)
		var f := boss("habergeiss", there)
		player.lock = f
		objective("Kill the Habergeiss")
		await beat(f)
		await wait(1.4)
		cine()
		face_to("matthias", f.global_position)
		await say("matthias", "This chain was round its neck. Who chains a thing like that?", "", true)
		uncine()
		Game.learn("chain")
		hud.tip("ability_1", "Krampus Chain: drag an enemy to your feet. Fighting well fills the blue bar", 10.0)
		mark(4)
	if at(4):
		busy = true
		air.set_mood(weather(), 2.0)
		_bell_at(bell)
		await wait(2.0)
		var b := actor("benedikt", g(-420, 70), -2.4, "idle")
		await use(b, "Speak with Father Benedikt", 3.0)
		cine()
		face_to("matthias", b.global_position)
		b.look(player.global_position)
		await say("benedikt", "I heard it from the village. Two hundred years that bell has been silent.", "warm")
		await say("matthias", "You walked here alone? Through that?")
		await say("benedikt", "They do not trouble an old priest. There is so little left on me to eat.", "warm")
		await say("matthias", "One of them spoke, Father. It asked for its daughter.")
		await say("benedikt", "The Devil is a ventriloquist, my son. Do not answer him.")
		await say("benedikt", "You will need silver before you face the drowned one. There is an old digging in the north, beside the road to Obergmünd. It is a long way on foot, so see the horse dealer, or take the wagon. The smith is waiting at its mouth.")
		uncine()
		mark(5)


func _bell_at(p: Vector3) -> void:
	if get_tree().get_first_node_in_group("great_bell"):
		return
	var m := Mats.building("shrine")
	m.position = p
	m.scale = Vector3.ONE * 1.35
	m.add_to_group("great_bell")
	main.add_child(m)
	Mats.solid(m)
	Fire.make(main, p + Vector3(2.8, 0, 2.8), 0.6, 4.0, 18.0, true, true)
	Fire.make(main, p + Vector3(-2.8, 0, 2.8), 0.6, 4.0, 18.0, false, true)


# ---- III: Silver ----

func _smith(at_: Vector3) -> Foe:
	dismiss("korbinian", true)
	var f := Foe.spawn(main, "smith", at_ + Vector3.UP * 0.1, player.facing, 0)
	f.terrain = valley.terrain
	f.spare = true
	cast["korbinian"] = f
	return f


func _silver() -> void:
	people()
	afar("mine")
	var mouth := out(-470, -226)
	if at(0):
		busy = false
		_outside()
		var k := actor("korbinian", out(-466, -228), 0.4, "arms_folded")
		lurk(0, ["runner", "reaver"])
		lurk(2, ["reaver", "runner", "ringer"])
		await go("Meet the smith at the old silver mine in the north", mouth, 9.0)
		await clear()
		cine()
		stage(out(-468.6, -224.4), PI)
		k.look(player.global_position)
		await say("korbinian", "I dug here as a boy. Marta kept the lamps. She said the dark was only shy.", "warm")
		await say("matthias", "You should go home, Korbinian.")
		await say("korbinian", "I have been home. It is very tidy.", "grief")
		await say("korbinian", "We fill one cart with ore. If anything comes out of the walls, you cut it and I flatten it. Agreed?")
		uncine()
		mark(1)
	if at(1):
		await fade_out(0.6)
		busy = true
		await into("mine", 0, -4, PI)
		Sound.music("mine")
		_smith(in_room("mine", 0.4, -2.6))
		remember()
		fade_in(0.8)
		bark("korbinian", "Mind the lamps. If the lamps go out, stand still and pray.")
		foe("runner", in_room("mine", 4, -24), false)
		foe("runner", in_room("mine", 5, -30), false)
		await go("Go down to the silver", in_room("mine", 5, -34), 7.0)
		await clear()
		mark(2)
	if at(2):
		busy = true
		if inside != "mine":
			await into("mine", 5, -33, PI)
		Sound.music("mine")
		if not here("korbinian") or not cast.korbinian is Foe:
			_smith(in_room("mine", 5, -31))
		var hall := in_room("mine", 5, -46)
		await go("Reach the silver hall", hall, 8.0)
		bark("korbinian", "There it is. Look at it shine. Fill the cart, I will watch the holes.")
		await use(in_room("mine", 9, -48), "Load the ore", 3.4)
		player.enter("cast")
		player.person.play("chop", 0.1, 1.1)
		await wait(1.0)
		Game.add_ore(8)
		Sound.play("bells_far", 0.0)
		bark("korbinian", "Bells. Bells, underground.")
		await wait(2.0)
		Sound.music("battle", 0.5)
		objective("Hold the silver hall")
		var holes := [in_room("mine", 27, -46), in_room("mine", -19, -42), in_room("mine", 5, -34)]
		await fight([["runner", holes[0]], ["runner", holes[1]], ["reaver", holes[0]]])
		bark("korbinian", "Is that all? My wife hits harder than that!")
		await fight([["reaver", holes[1]], ["shield", holes[0]], ["runner", holes[2]], ["runner", holes[1]]])
		bark("matthias", "The one with the staff. It is calling the dead back up!")
		await fight([["ringer", holes[0]], ["reaver", holes[1]], ["runner", holes[1]], ["runner", holes[0]]])
		await fight([["brute", holes[1]], ["runner", holes[0]], ["runner", holes[2]]])
		await wait(0.8)
		player.shake(1.0)
		Sound.play("rock", 3.0, 0.6)
		bark("korbinian", "The roof! Get down the shaft, go, I will find another way round!")
		mark(3)
	if at(3):
		busy = true
		if inside != "mine":
			await into("mine", -2, -58, PI)
		dismiss("korbinian")
		Sound.music("dread")
		await go("Go deeper", in_room("mine", -13, -92, -1.0), 7.0)
		mark(4)
	if at(4):
		busy = true
		if inside != "mine":
			await into("mine", -13, -92, PI, -1.0)
		Sound.music("", 1.0)
		var c := in_room("mine", -14, -108, -1.0)
		cine()
		var o := actor("overman", c + Vector3(0, 0, -7), 0.0, "boss_idle")
		o.person.hold(Mats.weapon("great_hammer"), "r", 0.0, o.person.skeleton.motion_scale)
		shot(player.global_position + Vector3(0.7, 1.7, 1.2), c + Vector3(0, 1.8, -7), 44, 4.0, player.global_position + Vector3(0.5, 1.6, 0.2))
		await say("matthias", "Somebody has been working down here. All these years, in the dark.", "", false)
		o.act("roar")
		Sound.play("roar", 3.0, 0.9)
		shot(c + Vector3(1.6, 0.5, -3.0), c + Vector3(0, 1.9, -7), 44, 3.0, c + Vector3(1.2, 0.7, -4.0))
		hud.banner("The Overman", "Who Keeps the Deep Shift", 2.6, Look.BLOOD)
		await wait(2.8)
		dismiss("overman")
		uncine()
		stage(c + Vector3(0, 0, 9), PI)
		fence(c, 17.5, Color(0.3, 0.2, 0.12, 0.12))
		var f := boss("overman", c + Vector3(0, 0, -7))
		f.arena_r = 15.5
		player.lock = f
		objective("Kill the Overman")
		await beat(f)
		mark(5)
	if at(5):
		busy = true
		var c := in_room("mine", -14, -108, -1.0) if inside == "mine" else Vector3.ZERO
		if inside != "mine":
			await into("mine", -13, -92, PI, -1.0)
			c = in_room("mine", -14, -108, -1.0)
		await wait(1.2)
		await fade_out(0.8)
		for o: Node in get_tree().get_nodes_in_group("fighters"):
			if o is Foe:
				o.queue_free()
		cine()
		stage(c + Vector3(1.5, 0, 0.6), -2.0)
		var m := actor("marta", c, 0.0, "broken")
		m.person.play("broken", 0.0)
		var k := actor("korbinian", c + Vector3(3, 0, 9), PI, "idle")
		Sound.music("grief", 1.0)
		var mask := Mats.prop("kite_shield") if false else Node3D.new()
		main.add_child(mask)
		shot(c + Vector3(-0.95, 0.62, 2.0), c + Vector3(0.05, 0.72, 0.2), 36, 9.0, c + Vector3(-0.75, 0.58, 1.65))
		await fade_in(1.2)
		await say("matthias", "The mask comes away in my hands. There is a strap. There is a face.", "", false)
		await say("marta", "Is it morning? I lost the lamps. I was only going to be a minute.", "", false)
		k.walk(c + Vector3(1.6, 0, 1.9), 2.6)
		await wait(1.6)
		await say("korbinian", "Marta?", "fear")
		await say("marta", "Korbi. You have let your beard go.", "warm")
		await say("korbinian", "I looked for you. I looked every day.", "grief")
		await say("marta", "You put on the mask to go and get your child. And then you cannot remember what you came for. Only that someone is in the way.", "grief")
		await say("marta", "He is not eating them, Korbi. He is hiding th...", "fear")
		m.person.play("death_1", 0.3)
		await wait(2.4)
		await say("korbinian", "No. No, no. Come on, now. Come on.", "grief")
		await say("matthias", "The runners in my yard. The ones in the lanes. How many have I...", "fear")
		await say("korbinian", "Get out. Go and get your girl. And when you find who strapped that thing on her, you leave him breathing until I get there.", "anger")
		await fade_out(1.2)
		uncine()
		dismiss("marta")
		dismiss("korbinian")
		Game.learn("ember")


# ---- IV: Do Not Run ----

func _hunted() -> void:
	Game.set_flag("no_rest")
	if at(0):
		busy = true
		player.rest()
		out_to(g(-466, -222), 0.6, "dread")
		Sound.music("", 0.5)
		mark(1)
	if at(1):
		busy = true
		air.set_mood("dread", 0.0)
		player.unarmed = false
		stage(g(-466, -222), 0.6)
		cine()
		shot(g(-462, -214) + Vector3.UP * 1.2, g(-466, -222) + Vector3.UP * 1.4, 40, 6.0, g(-463, -216) + Vector3.UP * 1.3)
		fade_in(1.6)
		await say("matthias", "The old gallery. It runs the whole way under the mountain, and comes out above Kaltental.", "", false)
		await say("matthias", "Every mask I split tonight had a strap at the back. I never looked.", "grief", false)
		Sound.play("chain", 2.0, 0.8)
		await wait(0.8)
		var k := actor("krampus", g(-474, -236), 0.4, "boss_idle")
		k.person.scale = Vector3.ONE * 1.12
		shot(g(-464.6, -219.6) + Vector3.UP * 1.8, k.global_position + Vector3.UP * 2.2, 42, 4.0)
		await say("krampus", "You took the bell from the goat. Fool. You do not know what it was holding.", "", false)
		face_to("matthias", k.global_position)
		k.act("hook")
		Sound.play("chain", 4.0)
		await wait(0.4)
		player.unarmed = true
		player.refresh()
		Fx.sparks(player, player.center())
		await say("matthias", "The axe!", "fear")
		await say("krampus", "I will give you one breath, father. Use it.", "", false)
		uncine()
		hud.banner("Run", "", 1.6, Look.BLOOD)
		Sound.play("roar", 5.0, 0.7)
		Sound.music("chase", 0.2)
		objective("Run. Do not fight him")
		stage(g(-428, -206), atan2(45, 35))
		dismiss("krampus", true)
		await chase([[-424, -204], [-379, -171], [-345, -135], [-331, -92], [-284, -146], [-237, -206]], "krampus", 18.0)
		await fade_out(0.5)
		mark(2)
	if at(2):
		busy = true
		player.unarmed = true
		player.refresh()
		air.set_mood("blizzard", 3.0)
		Sound.music("chase", 0.4)
		stage(g(72, -114), 0.38)
		fade_in(0.6)
		hud.banner("Down to the lake", "", 1.4, Look.BLOOD)
		await chase([[71, -118], [90, -70], [104, -30], [126, 66], [140, 58]], "krampus", 18.0)
		mark(3)
	if at(3):
		busy = true
		player.unarmed = true
		player.refresh()
		air.set_mood("lake", 3.0)
		Sound.music("", 0.6)
		cine()
		var p := g(158, 48)
		stage(p, -1.9)
		player.person.play("broken", 0.0)
		var k := actor("krampus", g(150, 45), 1.2, "boss_idle")
		k.person.scale = Vector3.ONE * 1.12
		k.walk(p + Vector3(-2.6, 0, -1.0), 1.4)
		shot(p + Vector3(1.9, 0.6, 1.4), p + Vector3(-3.0, 1.7, -1), 46, 8.0, p + Vector3(1.5, 0.5, 1.0))
		await wait(3.2)
		await say("matthias", "Finish it. But let her go.", "grief")
		await say("krampus", "He even prays like a man who has forgotten.")
		await say("krampus", "I could have had you at the first tree. I was not chasing you, Rauch. I was driving you. Away from him.")
		await say("matthias", "Away from whom?")
		await say("krampus", "Go home. Bury the axe. Two bells still hold, and she will live.")
		k.act("throw")
		await wait(0.6)
		player.unarmed = false
		player.refresh()
		Sound.play("hit_stone", 2.0)
		k.walk(g(120, 20), 2.2)
		shot(p + Vector3(-1.6, 1.4, 2.0), p + Vector3(-6, 1.0, -4), 42, 4.0)
		await wait(2.6)
		await say("matthias", "He gave it back. He had me on my knees, and he gave it back.", "", false)
		uncine()
		dismiss("krampus")
		player.rest()
		Game.state.flags.erase("no_rest")
		Game.state.ore += 0


# ---- V: The Drowned Church ----

func _drowned_church() -> void:
	Game.state.flags.erase("no_rest")
	people()
	var tower := Vector3(350, 0.03, 10)
	var ring := Vector3(322, 0.03, 24)
	if at(0):
		busy = false
		_outside("lake")
		player.unarmed = false
		player.refresh()
		var b := actor("benedikt", g(131, 70), -0.6, "lantern")
		objective("Speak with Father Benedikt at the lake", b.global_position)
		await use(b, "Speak with Father Benedikt", 3.0)
		cine()
		face_to("matthias", b.global_position)
		b.look(player.global_position)
		await say("benedikt", "Look at you. Sit. No? No. You are not the sitting kind.", "warm")
		await say("matthias", "They are people, Father. Under the masks. They are the parents.", "anger")
		await say("benedikt", "Yes.", "grief")
		await say("matthias", "You knew.", "anger")
		await say("benedikt", "I hoped you would never have to. Would you have swung, if I had told you? And would you be alive to hate me for it?", "grief")
		await say("matthias", "Krampus let me live. He told me to leave the bells alone.")
		await say("benedikt", "Of course he did. What would you say, in his place, to the man with the rope?")
		await say("benedikt", "Out on the ice, the steeple of the drowned church. Frau Perchta sits beneath it, counting. Be polite. It will not help, but be polite.")
		uncine()
		mark(1)
	if at(1):
		busy = false
		_outside("lake")
		ambush(g(200, 40), 26, func() -> void:
			bark("matthias", "The ice is singing. Keep moving.")
			for q: Array in [["runner", g(226, 34)], ["runner", g(224, 48)], ["marksman", g(246, 40)]]:
				foe(q[0], q[1]))
		ambush(g(266, 30), 24, func() -> void:
			for q: Array in [["shield", g(290, 24)], ["reaver", g(292, 36)], ["marksman", g(306, 30)]]:
				foe(q[0], q[1]))
		await go("Cross the ice to the drowned church", ring, 13.0)
		await clear()
		mark(2)
	if at(2):
		busy = true
		air.set_mood("lake", 2.0)
		Sound.music("", 1.5)
		var there := ring + Vector3(11, 0, -5)
		cine()
		stage(ring + Vector3(-7, 0, 3), 1.9)
		var p := actor("perchta", there, -1.9, "boss_idle")
		p.person.hold(Mats.weapon("scythe"), "r", 0.0, p.person.skeleton.motion_scale)
		shot(there + Vector3(-5.5, 0.8, 5), there + Vector3.UP * 1.9, 44, 6.0, there + Vector3(-3.6, 1.0, 3.4))
		await wait(1.6)
		await say("perchta", "One hundred and four. One hundred and five. You are standing on somebody, hunter.")
		await say("matthias", "I have come to ring your bell, gracious lady.")
		await say("perchta", "Manners! He taught you to say that. He taught the others, too.", "warm")
		await say("perchta", "Did he tell you what the bells keep in? No. He would have smiled, and touched your shoulder, and changed the subject.")
		await say("matthias", "I want my daughter.", "anger")
		await say("perchta", "You should have thought of her before you gave her away.", "anger")
		hud.banner("Frau Perchta", "The Bright Face", 2.4, Look.FROST)
		await wait(1.0)
		dismiss("perchta")
		uncine()
		fence(ring, 24.0)
		var f := boss("perchta", there)
		f.spare = true
		f.died.connect(func(_f: Fighter) -> void: pass)
		player.lock = f
		objective("Defeat Frau Perchta")
		while f.hp > 1.0:
			await Game.tick()
		mark(3)
		hud.boss = null
		await wait(1.0)
	if at(3):
		busy = true
		air.set_mood("blizzard", 2.0)
		for o: Node in get_tree().get_nodes_in_group("fighters"):
			if o is Foe:
				o.queue_free()
		pack.clear()
		var there := ring + Vector3(6, 0, -3)
		cine()
		stage(ring + Vector3(-5, 0, 2), 1.9)
		var p := actor("perchta_crone", there, -1.9, "lurk")
		p.person.hold(Mats.weapon("scythe"), "r", 0.0, p.person.skeleton.motion_scale)
		Sound.play("roar", 4.0, 1.5)
		Fx.spikes(player, there, 4.0, 26)
		shot(there + Vector3(-2.8, 0.4, 2.0), there + Vector3.UP * 1.6, 44, 4.0, there + Vector3(-2.0, 0.6, 1.4))
		cast["perchta"] = p
		await say("perchta", "That was the face I wear for guests.", "anger", false)
		p.act("roar")
		hud.banner("Frau Perchta", "The Belly-Slitter", 2.2, Look.BLOOD)
		await wait(2.2)
		cast.erase("perchta")
		dismiss("perchta_crone")
		player.rest()
		uncine()
		fence(ring, 24.0)
		var f := boss("perchta_crone", there)
		player.lock = f
		objective("Finish it. Stay off the broken ice")
		await beat(f)
		mark(4)
	if at(4):
		busy = true
		air.set_mood("lake", 4.0)
		Sound.music("lake")
		await wait(1.0)
		await use(tower + Vector3(-3.6, 0, 3.0), "Ring the drowned bell", 4.4)
		cine()
		Sound.play("toll", 5.0, 0.62)
		shot(tower + Vector3(-9, 1.0, 9), tower + Vector3.UP * 5.5, 46, 6.0, tower + Vector3(-11, 0.8, 11), tower + Vector3.UP * 6.5)
		await wait(3.4)
		await _memory()
		uncine()
		Game.learn("frost")
		hud.tip("ability_3", "Frostbreak: freeze everything around you", 9.0)
		mark(5)


## 1641: what the bell shakes loose.
func _memory() -> void:
	await fade_out(0.4)
	Sound.music("memory", 0.5)
	air.set_mood("blizzard", 0.0)
	var p := g(300, 60)
	stage(p, 0.4)
	player.person.play("death_1", 0.0, 1.0, 2.2)
	var s := actor("stranger", p + Vector3(0.8, 0, 2.2), PI + 0.3, "lean", "benedikt")
	shot(p + Vector3(1.5, 0.4, -1.8), p + Vector3(0.7, 1.35, 2.2), 42, 14.0, p + Vector3(1.2, 0.35, -1.2))
	hud.banner("The winter of 1641", "", 2.4, Look.FROST)
	await fade_in(0.8)
	await say("stranger", "You are nearly gone, soldier. What would you give, to be warm?", "", false)
	await say("matthias", "Anything.", "", false)
	await say("stranger", "I never ask for anything. Only for whatever first greets you at your own door.", "", false)
	await say("matthias", "The dog. Take the dog.", "", false)
	await say("stranger", "Then sign here, my son.", "", false)
	await fade_out(0.5)
	dismiss("stranger")
	air.set_mood("lake", 0.0)
	Sound.music("lake", 1.0)
	stage(Vector3(345, 0.03, 15), -0.8)
	await fade_in(0.6)
	await say("matthias", "We had no dog in 1641. We ate the dog.", "fear")


# ---- VI: The Ledger ----

func _ledger() -> void:
	people()
	var square := g(0, 306)
	if at(0):
		busy = false
		_outside("wander")
		ambush(g(49, 220), 30, func() -> void:
			bark("matthias", "Smoke. That is not a hearth. That is Kaltental."))
		await go("Go back to Kaltental", g(14, 274), 10.0)
		mark(1)
	if at(1):
		busy = true
		_stand("korbinian", "smith")
		_shelter(true)
		air.set_mood("dread", 3.0)
		_burn()
		Sound.music("battle", 0.5)
		bark("ottilie", "They have Anni! Voss's men have my Anni!")
		objective("Stop Voss's hunters", square)
		await fight([["guard", g(4, 284)], ["guard", g(-6, 286)]])
		await fight([["guard", g(-14, 300)], ["guard", g(12, 304)], ["guard", g(0, 316)]])
		bark("man_2", "They are your own neighbours, Matthias! They are paid to do it!")
		await fight([["guard", g(-20, 306)], ["guard", g(16, 312)], ["marksman", g(4, 326)], ["guard", g(-6, 322)]])
		_stand_down()
		mark(2)
	if at(2):
		busy = true
		_shelter(true)
		air.set_mood("dread", 0.0)
		_burn()
		Sound.music("dread")
		var v := actor("voss", g(-26.8, 303.6), 1.6, "idle")
		var a := actor("child_2", g(-27.6, 304.9), 1.6, "idle")
		await use(v, "Take the ledger from Voss", 3.2)
		cine()
		stage(g(-24.4, 303.4), -1.6)
		await say("voss", "Put the axe down. Please. You will frighten the child.", "fear")
		await say("matthias", "Where were you taking her?", "anger")
		await say("voss", "Where one has gone every winter since the famine! We were eating bark, Rauch. We were eating worse. And then a man came, and there was bread.", "fear")
		await say("voss", "One child a year. I only keep the book. I only write what I am told.", "grief")
		a.walk(g(-20, 298), 2.4)
		await say("matthias", "Krampus made this bargain with you?")
		await say("voss", "Krampus? God, no. Krampus is the thief. He steals them before they can be paid. That is why the harvests fail!")
		await say("matthias", "Then who holds the pen?", "anger")
		await say("voss", "You have been running his errands all night. The pr...", "fear")
		Sound.play("shot", 6.0)
		v.person.play("death_1", 0.05)
		v.person.current = "death_1"
		v.rest = "death_1"
		Fx.blood(player, v.global_position + Vector3.UP * 1.3, Vector3(-1, 0, 0), 1.6)
		await wait(1.4)
		mark(3)
	if at(3):
		busy = true
		_shelter(true)
		air.set_mood("dread", 0.0)
		_burn()
		cine()
		stage(g(-8, 304), 1.5)
		var r := actor("reiss", g(6, 306), -1.6, "idle")
		r.person.hold(Mats.weapon("pistol"), "l", 0.0, 1.0)
		shot(g(2.6, 303.6) + Vector3.UP * 1.2, g(6, 306) + Vector3.UP * 1.55, 40, 6.0, g(3.2, 304.0) + Vector3.UP * 1.35)
		await say("reiss", "He was going to talk until spring. I have done us both a kindness.", "warm")
		await say("matthias", "Reiss. I know you. Magdeburg.")
		await say("reiss", "You carried the ladders. I went up them. Twenty thousand people, and you wept over one goat.", "warm")
		await say("matthias", "Who pays you?", "anger")
		await say("reiss", "Someone who pays in years, Rauch. I am sixty-eight. Do I look it?")
		await say("reiss", "Now. No bells, no goats, no saints. Two old soldiers and a fire. When did you last have an honest fight?", "warm")
		hud.banner("Captain Dragan Reiss", "Breaker of Magdeburg", 2.4, Look.BLOOD)
		await wait(1.0)
		dismiss("reiss")
		uncine()
		fence(square, 20.0, Color(0.5, 0.22, 0.08, 0.16))
		var f := boss("reiss", g(6, 306), "duel")
		player.lock = f
		objective("Kill Captain Reiss")
		await beat(f)
		mark(4)
	if at(4):
		busy = true
		air.set_mood("dread", 0.0)
		_burn()
		await wait(1.0)
		_shelter(false)
		dismiss("voss")
		people()
		cine()
		stage(g(-18, 304), 1.4)
		var b := actor("benedikt", g(-15.6, 304.6), -1.4, "idle")
		var h := cast.hanne as Actor
		h.global_position = g(-16.4, 302.2)
		h.look(player.global_position)
		Sound.music("grief", 1.0)
		await say("hanne", "It is all here. Every winter. Lukas. Anna. Little Peter. My Elsbeth.", "grief")
		await say("hanne", "And here, 1641, the first page of all. Liesl Rauch. She was not a year old.", "fear")
		await say("matthias", "Who signed for her?", "anger")
		await say("hanne", "It has been scraped out. Somebody did not want you to see it.")
		await say("benedikt", "Poor Aldric. He was going to say the priest could not save him. And I could not.", "grief")
		await say("matthias", "Maybe.")
		await say("benedikt", "One bell, my son. In the white fortress, above the snow line. Ring it, and walk into his den, and this ends tonight.", "warm")
		uncine()
		dismiss("benedikt")
		h.global_position = g(3.4, 309.0)
		Game.add_ore(6)
		mark(5)


func _burn() -> void:
	if get_tree().get_first_node_in_group("burning"):
		return
	for q: Array in [[-24, 291, 3.2], [36, 306, 2.8], [14, 338, 3.4], [-20, 331, 2.6], [26, 276, 3.0]]:
		var f := Fire.make(main, g(q[0], q[1]) + Vector3.UP * 0.2, q[2], 7.0, 26.0, false, true)
		f.add_to_group("burning")


# ---- VII: The White Wall ----

func _white_wall() -> void:
	people()
	if at(0):
		busy = false
		_outside("wander")
		ambush(g(104, -30), 28, func() -> void:
			for q: Array in [["reaver", g(98, -56)], ["shield", g(92, -60)], ["runner", g(104, -58)]]:
				foe(q[0], q[1]))
		ambush(g(78, -210), 30, func() -> void:
			bark("matthias", "I know you are in there. I know you had names. Stay down. Please, stay down.")
			for q: Array in [["ringer", g(94, -246)], ["reaver", g(88, -240)], ["reaver", g(100, -240)], ["marksman", g(104, -258)]]:
				foe(q[0], q[1]))
		await go("Climb to the white fortress", g(194, -364), 16.0)
		mark(1)
	if at(1):
		busy = false
		air.set_mood("blizzard", 5.0)
		Sound.music("climb")
		ambush(g(275, -417), 30, func() -> void:
			for q: Array in [["brute", g(306, -426)], ["runner", g(300, -418)], ["runner", g(302, -434)]]:
				foe(q[0], q[1]))
		await go("Climb to the white fortress", g(366, -423), 14.0)
		await clear()
		mark(2)
	if at(2):
		busy = true
		air.set_mood("blizzard", 2.0)
		Sound.music("battle", 0.6)
		var c := g(372, -424)
		objective("Take the fortress", c)
		bark("matthias", "The last bell. Then him.")
		await fight(around(c, ["shield", "reaver", "marksman", "marksman"], 17, 1.4, 2.0))
		await fight(around(c, ["brute", "ringer", "reaver", "runner"], 17, 1.4, 2.2))
		await fight(around(c, ["brute", "shield", "runner", "runner", "reaver"], 17, 1.4, 2.6))
		mark(3)
	if at(3):
		busy = true
		air.set_mood("blizzard", 0.0)
		var bell := g(376, -424)
		_bell_at(bell)
		await use(bell, "Ring the last bell", 4.2)
		cine()
		Sound.play("toll", 6.0, 0.55)
		shot(bell + Vector3(-5, 1.0, 6), bell + Vector3.UP * 3.0, 46, 5.0, bell + Vector3(-7, 1.4, 8))
		await wait(2.6)
		Sound.play("avalanche", 3.0, 0.7)
		player.shake(0.8)
		face_to("matthias", g(440, -440))
		await say("matthias", "That was not the bell.", "fear")
		uncine()
		mark(4)
	if at(4):
		busy = true
		air.set_mood("blizzard", 0.0)
		stage(g(362, -423), -PI / 2)
		hud.banner("The mountain is coming down", "", 1.8, Look.FROST)
		Sound.music("chase", 0.2)
		objective("Outrun the avalanche")
		await chase([[370, -423], [320, -424], [275, -417], [235, -392], [212, -376], [185, -407], [158, -438], [131, -465], [97, -492], [63, -514]], "snow", 20.0)
		mark(5)
	if at(5):
		busy = true
		cine()
		Sound.music("", 0.4)
		Sound.play("avalanche", 5.0, 0.8)
		await hud.fade(1.0, 0.25)
		await wait(2.0)
		await say("matthias", "White, and then black. No up. No down. So this is what the others heard. Nothing.", "", false)
		Sound.play("heart", 2.0)
		await wait(1.6)
		Sound.play("chain", 0.0, 0.8)
		var p := g(30, -552)
		stage(p, PI)
		player.person.play("broken", 0.0)
		air.set_mood("dread", 0.0)
		var k := actor("krampus", g(27, -564), PI, "boss_idle")
		k.person.scale = Vector3.ONE * 1.12
		k.walk(g(23, -590), 1.5)
		shot(p + Vector3(1.4, 0.5, 2.0), p + Vector3(-1.5, 1.3, -12), 44, 8.0)
		hud.fade(0.0, 2.0)
		await wait(2.4)
		await say("matthias", "Something dug me out. There are claw marks in the ice beside my face.", "", false)
		shot(p + Vector3(0.9, 0.9, -1.2), p + Vector3(0, 0.6, 0.2), 38, 5.0)
		await say("matthias", "And this. A wooden horse. I carved it for her last winter.", "grief", false)
		uncine()
		dismiss("krampus")
		player.rest()
		Game.learn("hour")
		hud.tip("ability_4", "Black Hour: your heart stopped once. Now it can stop the world", 10.0)
		Game.add_ore(6)


# ---- VIII: The Horned Father ----

func _horned_father() -> void:
	people()
	if at(0):
		busy = false
		_outside("dread")
		await go("Enter the den of Krampus", g(20, -586), 7.0)
		mark(1)
	if at(1):
		busy = true
		await fade_out(0.6)
		await into("lair", 0, -5, PI)
		Sound.music("ice")
		remember()
		fade_in(1.0)
		bark("matthias", "Shoes. A row of little shoes. Drying by a fire.")
		foe("runner", in_room("lair", 4, -26), false)
		foe("reaver", in_room("lair", 5, -31), false)
		await go("Go down into the ice", in_room("lair", 0, -44), 6.0)
		await clear()
		mark(2)
	if at(2):
		busy = true
		if inside != "lair":
			await into("lair", 0, -44, PI)
		Sound.music("", 1.5)
		var c := in_room("lair", 0, -62)
		cine()
		var k := actor("krampus", c + Vector3(0, 0, -9), 0.0, "boss_idle")
		k.person.scale = Vector3.ONE * 1.12
		k.person.hold(Mats.weapon("chain_flail"), "r", 0.0, k.person.skeleton.motion_scale)
		stage(c + Vector3(0, 0, 8), PI)
		Fx.glow(player, c + Vector3(2.4, 2.6, -6.4), Color(1.0, 0.62, 0.38), 7.0, 45.0, 8.0)
		shot(c + Vector3(2.6, 0.6, -3.5), c + Vector3(0, 2.0, -9), 44, 7.0, c + Vector3(1.8, 0.9, -5.4))
		await say("krampus", "Three bells. You rang all three.", "", false)
		await say("matthias", "Where is she?", "anger")
		await say("krampus", "Safe, until you. I have held this door for two hundred winters, and you have taken off every lock.")
		await say("krampus", "He is already on the mountain. So I must kill you quickly, and then see to him. I am sorry, father.", "grief")
		shot(c + Vector3(1.2, 0.5, -5.2), c + Vector3(0, 2.1, -9), 40, 3.0, c + Vector3(0.8, 0.6, -6.0))
		k.act("roar")
		Sound.play("roar", 5.0, 0.65)
		hud.banner("Krampus", "The Horned Father", 2.8, Look.BLOOD)
		await wait(2.4)
		dismiss("krampus")
		uncine()
		fence(c, 20.0, Color(0.25, 0.4, 0.6, 0.12))
		var f := boss("krampus", c + Vector3(0, 0, -9), "krampus")
		f.arena_r = 18.0
		f.spare = true
		f.phase_changed.connect(func(n: int) -> void:
			if n == 1:
				bark("krampus", "You fight like a man who wants to lose.")
			else:
				bark("krampus", "Then look at me! Look at what a father becomes!"))
		player.lock = f
		objective("Kill Krampus")
		while f.hp > 1.0:
			await Game.tick()
		hud.boss = null
		unfence()
		Sound.music("", 0.8)
		await wait(1.0)
		mark(3)
	if at(3):
		busy = true
		if inside != "lair":
			await into("lair", 0, -56, PI)
		for o: Node in get_tree().get_nodes_in_group("fighters"):
			if o is Foe:
				o.queue_free()
		pack.clear()
		var c := in_room("lair", 0, -62)
		cine()
		stage(c + Vector3(0, 0, 1.6), PI)
		player.person.loop("stance")
		var k := actor("krampus", c + Vector3(0, 0, -1.4), 0.0, "broken")
		k.person.scale = Vector3.ONE * 1.12
		k.person.play("broken", 0.0)
		var l := actor("liesl", c + Vector3(-3, 0, -12), 0.0, "idle")
		Sound.music("grief", 1.0)
		shot(c + Vector3(2.6, 1.2, 1.2), c + Vector3(0, 1.0, -0.6), 42, 5.0)
		await say("matthias", "This is for every bed.", "anger")
		l.walk(c + Vector3(-0.5, 0, 0.1), 4.6)
		shot(c + Vector3(2.4, 1.2, 0.6), c + Vector3(-1.4, 0.9, -3.2), 46, 5.0)
		await say("liesl", "Papa, stop! Stop it! Stop!", "fear", false)
		await wait(1.6)
		l.look(player.global_position)
		player.person.loop("idle", 0.9)
		await say("liesl", "He is not eating us. He is hiding us!", "anger")
		var e := actor("child_1", c + Vector3(-4.4, 0, -4.0), 0.5, "idle")
		e.watch = player
		await say("child_1", "He makes soup. It is not very good soup.")
		await say("liesl", "My name was in a book. He showed me. He said the old man comes at Christmas for whoever is in the book, and he could get there first.")
		await say("matthias", "What old man?", "fear")
		await say("krampus", "The one who sent you.")
		Sound.play("toll", 0.0, 0.5)
		await wait(1.0)
		var b := actor("benedikt", c + Vector3(1.0, 0, 9.0), PI, "idle")
		b.walk(c + Vector3(1.6, 0, 4.4), 1.1)
		shot(c + Vector3(-1.4, 1.5, -0.6), c + Vector3(1.2, 1.4, 8), 36, 5.0)
		await say("benedikt", "Thank you, my son. You cannot imagine how long I have wanted to come in.", "warm", false)
		face_to("matthias", b.global_position)
		await say("matthias", "Father?", "fear")
		await say("benedikt", "They used to leave out shoes for me. I filled them. Seven hundred years ago I was a bishop, and I raised three children from a barrel of brine.", "warm")
		await say("benedikt", "Nobody asked what it cost. It costs children, Matthias. It has always cost children.")
		await say("krampus", "He put the chain on me when I came for my own son. As he put masks on the rest.", "grief")
		await say("matthias", "You wrote her name.", "anger")
		await say("benedikt", "I? No. I only hold the book. You were dying in the snow, and I was kind to you.")
		await say("benedikt", "Whatever first greets me at my own door. And there she was, in her mother's arms. That is your hand on the page.", "warm")
		await say("matthias", "No.", "grief")
		await say("liesl", "Papa? Is it true?", "fear")
		await say("benedikt", "It is Christmas. I have come to collect.")
		mark(4)
	if at(4):
		busy = true
		if inside != "lair":
			await into("lair", 0, -56, PI)
		var c := in_room("lair", 0, -62)
		cine()
		stage(c + Vector3(0, 0, 1.6), 0.4)
		dismiss("benedikt")
		var s := actor("saint", c + Vector3(1.6, 0, 4.6), PI, "idle")
		s.person.scale = Vector3.ONE * 1.08
		s.person.hold(Mats.weapon("crozier"), "r", 0.0, 1.0)
		var k := actor("krampus", c + Vector3(0, 0, -1.4), 0.0, "broken")
		k.person.scale = Vector3.ONE * 1.12
		k.person.play("broken", 0.0)
		var l := actor("liesl", c + Vector3(-0.7, 0, 0.3), 0.6, "idle")
		Sound.play("holy", 4.0)
		Fx.glow(player, c + Vector3(1.6, 2, 4.6), Color(1, 0.85, 0.5), 14.0, 1.6, 20.0)
		Sound.music("saint", 0.5)
		shot(c + Vector3(-0.2, 0.5, 1.4), c + Vector3(1.6, 1.8, 4.6), 44, 5.0, c + Vector3(0.1, 0.6, 1.9))
		hud.banner("Nikolaus", "The Saint of Kaltental", 3.0, Color("f0d48a"))
		await wait(3.0)
		await say("saint", "Do not cry, little one. It is only years. You had not used them.", "warm", false)
		player.enter("scene")
		player.person.play("knockdown", 0.05)
		Sound.play("slam", 2.0)
		player.shake(0.9)
		await wait(1.0)
		k.act("charge")
		k.walk(c + Vector3(1.2, 0, 3.2), 6.0)
		await say("krampus", "Run, children! Down the back stair! Run!", "anger", false)
		Sound.play("chain", 4.0)
		await wait(0.7)
		Fx.glow(player, k.global_position + Vector3.UP * 2, Color(1, 0.85, 0.5), 16.0, 0.8, 20.0)
		Sound.play("holy", 5.0, 0.8)
		k._goal = Vector3.INF
		k.person.play("death_3", 0.1)
		k._once = 0.0
		k.rest = "death_3"
		await wait(1.4)
		l.walk(s.global_position + Vector3(-0.9, 0, 0.5), 1.4)
		await say("saint", "Seven slipped past. No matter. Kaltental is full of them, and I have so many Christmases to make up.", "warm", false)
		await say("matthias", "Liesl!", "fear", false)
		await say("saint", "Midnight, at my abbey. You may come, and say goodbye. I am not cruel.", "warm", false)
		await fade_out(1.0)
		dismiss("saint")
		dismiss("liesl")
		dismiss("child_1")
		stage(c + Vector3(0.6, 0, 1.6), 0.2)
		k.global_position = c + Vector3(0.9, 0, 3.4)
		Sound.music("grief", 1.0)
		await fade_in(1.2)
		await say("krampus", "I was a carter. My boy was called Jost. He liked the horses.", "grief")
		await say("matthias", "I signed it. I signed her away.", "grief")
		await say("krampus", "So did I. Why do you think I know the way to every window?")
		await say("krampus", "The chain wants a neck. When he falls, it will choose one. Remember that. Before you choose.")
		await wait(1.0)
		await fade_out(1.4)
		dismiss("krampus")
		uncine()


# ---- IX: Midwinter ----

func _midwinter() -> void:
	Game.set_flag("no_rest")
	if at(0):
		busy = true
		player.rest()
		out_to(g(12, 262), 0.0, "dread")
		people()
		_burn()
		Sound.music("dread", 1.0)
		mark(1)
	if at(1):
		busy = true
		people()
		_burn()
		air.set_mood("dread", 0.0)
		cine()
		stage(g(1.5, 299.5), 0.0)
		cast.korbinian.global_position = g(2.8, 302.4)
		cast.hanne.global_position = g(-0.6, 303.0)
		cast.ottilie.global_position = g(-2.6, 301.2)
		for who: String in ["korbinian", "hanne", "ottilie"]:
			cast[who].look(player.global_position)
		shot(g(12, 288) + Vector3.UP * 4.0, g(0, 304) + Vector3.UP * 1.0, 46, 6.0, g(9, 291) + Vector3.UP * 3.0)
		fade_in(1.6)
		await wait(1.4)
		await say("ottilie", "Every bell in the valley is ringing. Nobody is ringing them.", "fear")
		await say("matthias", "It was Benedikt. It was always Benedikt. He is coming for all of them.")
		await say("hanne", "He christened Elsbeth. He held my hand at the empty grave.", "anger")
		await say("korbinian", "The masks are at the tree line. All of them. Forty, fifty.")
		await say("matthias", "They are our people, Korbinian.", "grief")
		await say("korbinian", "I know what they are. I know better than you. Break their legs if you can. But nobody gets to the children.", "anger")
		await say("matthias", "Bar the church. Hold the square until I say.")
		uncine()
		mark(2)
	if at(2):
		busy = true
		people()
		_burn()
		air.set_mood("dread", 0.0)
		Sound.music("siege", 0.4)
		_stand("korbinian", "smith")
		_stand("man_1", "guard")
		_shelter(true)
		var c := g(0, 306)
		objective("Hold the square")
		await fight(around(c, ["runner", "runner", "runner", "reaver", "runner"], 28, 0.0, 2.0))
		bark("ottilie", "The south lane! More of them in the south lane!")
		await fight(around(c, ["shield", "reaver", "ringer", "runner", "marksman"], 28, PI, 2.4))
		player.flasks = mini(player.flasks + 2, 5)
		hud.gain("Hanne throws you two flasks", Look.BRASS, "flask")
		mark(3)
		await fight(around(c, ["brute", "runner", "runner", "reaver", "reaver"], 28, -PI / 2, 2.4))
		bark("korbinian", "I can do this all night! I would rather not!")
		await fight(around(c, ["brute", "brute", "ringer", "runner", "runner"], 28, PI / 2, 2.4))
		_stand_down()
		mark(4)
	if at(3):
		busy = true
		people()
		_burn()
		_shelter(true)
		air.set_mood("dread", 0.0)
		Sound.music("siege", 0.4)
		objective("Hold the square")
		player.rest()
		var c := g(0, 306)
		_stand("korbinian", "smith")
		_stand("man_1", "guard")
		await fight(around(c, ["brute", "runner", "runner", "reaver", "reaver"], 28, -PI / 2, 2.4))
		await fight(around(c, ["brute", "brute", "ringer", "runner", "runner"], 28, PI / 2, 2.4))
		_stand_down()
		mark(4)
	if at(4):
		busy = true
		air.set_mood("dread", 0.0)
		_burn()
		people()
		_shelter(false)
		Sound.music("", 1.0)
		cine()
		stage(g(0, 312), 0.0)
		var ring := []
		for i in 7:
			var a := -1.1 + i * 0.36
			var p := actor("percht_%d" % i, g(sin(a) * 13, 312 + cos(a) * 13), a + PI, "stance", ["percht_reaver", "percht_runner", "percht_shield", "percht_ringer"][i % 4])
			ring.append(p)
		shot(g(-3.4, 308.6) + Vector3.UP * 1.9, g(1, 322) + Vector3.UP * 1.2, 50, 6.0, g(-2.6, 309.4) + Vector3.UP * 1.8)
		await say("matthias", "There are too many. I cannot lift my arm.", "", false)
		await wait(0.6)
		var e := actor("child_1", g(-9, 316), 1.2, "idle")
		e.walk(g(-1.0, 316.6), 3.6)
		await say("child_1", "Papa! Papa, it is me! It is Emil!", "", false)
		face_to("matthias", e.global_position)
		var f: Actor = ring[3]
		e.look(f.global_position)
		shot(g(2.4, 315.2) + Vector3.UP * 1.0, g(-0.8, 319.5) + Vector3.UP * 1.3, 42, 7.0)
		await wait(1.6)
		f.walk(g(-0.8, 318.8), 1.0)
		await wait(2.4)
		Sound.music("hope", 1.5)
		f.rest = "broken"
		f.act("kneel_work", 1.0)
		cast["percht"] = f
		await say("percht", "Emil. You have grown. When did you grow?", "", false)
		await say("hanne", "The masks. They are taking off the masks.", "grief")
		await say("korbinian", "Seven of them home, Matthias. You gave them the time, you and the goat.", "grief")
		await say("matthias", "Mine is not with them.", "grief")
		await say("korbinian", "No. Not yet.")
		await say("korbinian", "Take this. Marta's ring is in the steel. Go and get your girl, and break his seven hundred years.", "anger")
		uncine()
		cast.erase("percht")
		for p: Actor in ring:
			cast.erase(p.name)
		for i in 7:
			dismiss("percht_%d" % i)
		dismiss("child_1")
		Game.add_ore(10)
		Game.state.points += 2
		hud.gain("Two skill points", Look.BRASS, "points")
		Game.state.flags.erase("no_rest")


# ---- X: The Saint ----

func _saint() -> void:
	Game.state.flags.erase("no_rest")
	people()
	if at(0):
		busy = true
		if inside != "hall":
			await into("hall", 0, -73, PI)
			fade_in(0.8)
		Sound.music("dread")
		hud.tip("skills", "This is the last door. Spend what you have", 9.0)
		await use(in_room("hall", 0, -83.4), "Open the last door", 3.2)
		mark(1)
	if at(1):
		busy = true
		await fade_out(0.7)
		await into("nave", 0, 25, PI)
		Sound.music("", 1.0)
		var c := in_room("nave", 0, -4)
		var s := actor("saint", in_room("nave", 0, -17), 0.0, "idle")
		s.person.scale = Vector3.ONE * 1.08
		s.person.hold(Mats.weapon("crozier"), "r", 0.0, 1.0)
		var l := actor("liesl", in_room("nave", -1.6, -19), 0.2, "idle")
		remember()
		cine()
		stage(in_room("nave", 0, 9), PI)
		shot(c + Vector3(0, 6.5, 26), c + Vector3(0, 2.0, -14), 44, 9.0, c + Vector3(0, 3.0, 17))
		fade_in(1.6)
		await wait(1.6)
		await say("saint", "You came. They so rarely come.", "warm", false)
		await say("matthias", "Let her go, and take the years from me.", "anger", false)
		await say("saint", "You have perhaps fifteen left, and they taste of gunpowder. She has seventy.", "warm")
		await say("liesl", "Papa, he is cold. When he holds your hand it is like holding a well.", "fear")
		await say("saint", "I have fed this valley for seven centuries. A hundred children, Matthias, against ten thousand suppers. Do the sum.")
		await say("matthias", "I have met the sum. It wore a blue ribbon.", "anger")
		await say("saint", "Then you may be the last to say no to me. There is always one. I remember all of them fondly.", "warm")
		hud.banner("Nikolaus", "The Saint of Kaltental", 2.8, Color("f0d48a"))
		await wait(1.0)
		dismiss("saint")
		l.global_position = in_room("nave", -9.5, -21)
		l.rest = "crouch"
		l.person.loop("crouch")
		uncine()
		fence(c, 15.8, Color(0.6, 0.45, 0.2, 0.06))
		_fence_r = 11.0
		var f := boss("saint", c + Vector3(0, 0, -8), "final")
		f.arena = c
		f.arena_r = 14.5
		f.spare = true
		f.phase_changed.connect(func(n: int) -> void:
			if n == 1:
				bark("saint", "Kneel, child. It is so much quicker when they kneel.")
			else:
				bark("saint", "I will not end in a barn, at the hands of a woodcutter!"))
		player.lock = f
		objective("Break the Saint")
		while f.hp > 1.0:
			await Game.tick()
		hud.boss = null
		unfence()
		Sound.music("", 1.0)
		await wait(1.2)
		mark(2)
	if at(2):
		busy = true
		if inside != "nave":
			await into("nave", 0, 6, PI)
		for o: Node in get_tree().get_nodes_in_group("fighters"):
			if o is Foe:
				o.queue_free()
		pack.clear()
		var c := in_room("nave", 0, -6)
		cine()
		stage(c + Vector3(0, 0, 2.2), PI)
		var s := actor("saint", c, 0.0, "broken")
		s.person.scale = Vector3.ONE * 1.08
		s.person.play("broken", 0.0)
		var l := actor("liesl", c + Vector3(-1.7, 0, 1.2), 1.2, "idle")
		Sound.music("grief", 1.0)
		await say("saint", "Look at my hands. They were never this old.", "fear")
		await say("saint", "Strike me down, and every bargain falls due at once. Seven winters of bread. The mountain will want it back tonight.")
		await say("saint", "Or take up the chain my goat left lying. Someone must stand between the valley and the snow. Someone always has.")
		await say("liesl", "Papa? What happens to you, if you wear it?", "fear")
		await say("matthias", "I would still be at your window, Liesl. Every Christmas.", "grief")
		await say("liesl", "I do not want you at the window. I want you in the house.", "grief")
		var pick: int = await hud.choose("What will you do?", [["Wear the horns", "The bargains hold. The valley lives. You do not come home.", "father"], ["Burn the book", "No child is ever owed again. The snow comes for Kaltental tonight.", "pyre"]])
		Game.state.ending = "horns" if pick == 0 else "fire"
		if pick == 0:
			await _end_horns(c, s)
		else:
			await _end_fire(c, s)
		await fade_out(2.0)
		Game.state.ending = "horns" if pick == 0 else "fire"
		Game.state.step = 0
		Game.save()
		if Game.autoplay >= 0:
			print("ENDING ", Game.state.ending)
			Game.leave()
			await wait(100)
		main.finish()
		await get_tree().create_timer(1e9).timeout


func _names_said() -> void:
	if Game.state.names.size() >= 8:
		await say("liesl", "Lukas. Anna. Peter. Resi. Tobias. Marie. I say them every night, so that somebody does.", "", false)


func _end_horns(c: Vector3, s: Actor) -> void:
	await say("matthias", "Close your eyes, little one.", "grief")
	Sound.play("chain", 3.0, 0.7)
	s.person.play("death_1", 0.2)
	Fx.glow(player, c + Vector3.UP * 2, Color(1, 0.3, 0.1), 16.0, 1.5, 20.0)
	await fade_out(1.2)
	dismiss("saint")
	dismiss("liesl")
	inside = ""
	air.set_mood("night", 0.0)
	player.visible = false
	stage(g(60, 560), 0.0)
	var l := actor("liesl", g(40, 594.8), PI, "idle")
	var h := actor("horned", g(26, 560), 0.6, "boss_idle", "matthias_horned")
	Sound.music("hope", 2.0)
	hud.banner("One year later", "", 3.0)
	shot(g(47, 584) + Vector3.UP * 1.4, g(40, 595) + Vector3.UP * 1.0, 40, 9.0, g(45, 586) + Vector3.UP * 1.3)
	await fade_in(2.0)
	await wait(1.5)
	await say("liesl", "Korbinian mended the roof. Anni can whistle now. We had bread all winter.", "", false)
	await _names_said()
	await say("liesl", "I left the shutter open. I know you said to bar it.", "", false)
	shot(h.global_position + Vector3(1.6, 1.5, 2.6), h.global_position + Vector3.UP * 1.75, 38, 9.0, h.global_position + Vector3(1.1, 1.65, 1.9))
	await wait(2.4)
	await say("liesl", "Good night, Papa.", "warm", false)
	await wait(1.2)
	h.walk(g(6, 520), 1.2)
	shot(g(40.8, 592) + Vector3.UP * 1.3, g(20, 548) + Vector3.UP * 1.2, 34, 9.0)
	await say("matthias", "The wicked children, they say. He comes for the wicked children. Let them say it. It keeps the doors shut.", "", false)
	await wait(2.0)


func _end_fire(c: Vector3, s: Actor) -> void:
	await say("matthias", "No more bargains. Not one more night.", "anger")
	Fire.make(main, c + Vector3(0.9, 0, 0.9), 1.0, 7.0, 18.0, false, true)
	Sound.play("ignite", 4.0)
	await say("saint", "You are killing them all! For one child!", "fear")
	await say("matthias", "Yes. That is what one child is worth. You should have written that in your book.", "anger")
	s.person.play("death_1", 0.2)
	Fx.glow(player, c + Vector3.UP * 2, Color(1, 0.8, 0.4), 18.0, 2.0, 24.0)
	Sound.play("holy", 4.0, 0.6)
	Sound.play("avalanche", 2.0, 0.6)
	await wait(1.6)
	await fade_out(1.2)
	dismiss("saint")
	inside = ""
	air.set_mood("dawn", 0.0)
	Sound.music("hope", 2.0)
	stage(g(20, 512), PI * 0.98)
	player.person.loop("walk_f")
	var l := actor("liesl", g(18.9, 512), PI, "walk_f")
	var n := 0
	for who: String in ["korbinian", "hanne", "ottilie", "woman_1", "man_1", "child_2", "veit"]:
		n += 1
		actor(who, g(19 + (n % 3) * 1.6, 512 + n * 1.7), PI, "walk_f")
		cast[who].walk(g(12 + (n % 3) * 1.4, 470 + n * 1.7), 1.2)
	actor("matthias_", player.global_position, PI, "walk_f", "matthias")
	player.visible = false
	cast["matthias_"].walk(g(13, 468), 1.2)
	l.walk(g(12, 468), 1.2)
	hud.banner("Christmas morning", "", 3.0)
	shot(g(13.5, 494) + Vector3.UP * 1.3, g(19.5, 512) + Vector3.UP * 1.2, 36, 11.0, g(11, 486) + Vector3.UP * 1.5, g(17, 503) + Vector3.UP * 1.2)
	await fade_in(2.0)
	await say("liesl", "Is it gone? The whole village?", "", false)
	await say("matthias", "The houses are gone. The village is walking behind you.", "", false)
	await _names_said()
	await say("liesl", "Were you bad, Papa? In the war?", "", false)
	await say("matthias", "Yes. And after it, once. I will tell you all of it. It is a long road.", "", false)
	shot(g(26, 500) + Vector3.UP * 9, g(14, 480) + Vector3.UP * 1, 44, 12.0, g(40, 510) + Vector3.UP * 26, g(6, 440))
	await say("matthias", "You will not find Kaltental on any map after 1648. But if you meet a stranger from the mountains, ask their name. They will tell you more than one.", "", false)
	await wait(2.0)
