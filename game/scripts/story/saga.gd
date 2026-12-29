class_name Saga
extends Story
## The order of play, and the eight missions that run between the others: the carver, the procession, the grave, Magdeburg,
## the other servant, the back stair, the crypt and the pilgrim road.

# title, numeral, function, weather
const MISSIONS := [
	["Christmas Eve", "Prologue", "_eve", "dusk"],
	["The Empty Bed", "I", "_empty_bed", 7.0],
	["The Bell Road", "II", "_bell_road", 9.0],
	["Silver", "III", "_silver", 12.5],
	["Do Not Run", "IV", "_hunted", "dread"],
	["The Man Who Carved Faces", "V", "_carver", 7.0],
	["The Procession", "VI", "_procession", "dread"],
	["The Drowned Church", "VII", "_drowned_church", "lake"],
	["Your Own Grave", "VIII", "_grave", 9.5],
	["The Ledger", "IX", "_ledger", 13.5],
	["The Beaked Ones", "X", "_beaks", "dread"],
	["Magdeburg", "XI", "_magdeburg", 16.6],
	["The Other Servant", "XII", "_other_servant", 8.6],
	["The Wild Hunt", "XIII", "_wild_hunt", 16.6],
	["The White Wall", "XIV", "_white_wall", "blizzard"],
	["The Horned Father", "XV", "_horned_father", "dread"],
	["What Liesl Saw", "XVI", "_liesl", "night"],
	["The Back Stair", "XVII", "_back_stair", "blizzard"],
	["Midwinter", "XVIII", "_midwinter", "dread"],
	["What Agnes Paid", "XIX", "_agnes", "dread"],
	["What Lies Under", "XX", "_crypt", "dread"],
	["The Pilgrim Road", "XXI", "_pilgrim_road", "dread"],
	["The Feast", "XXII", "_feast", "dread"],
	["The Saint", "XXIII", "_saint", "dread"],
]


func run() -> void:
	while Game.state.mission < MISSIONS.size():
		var m: int = Game.state.mission
		if Game.state.step == 0:
			if m > 0:
				hud.banner(MISSIONS[m][0], MISSIONS[m][1], 4.0)
				Sound.play("title_hit", -3.0)
				Game.add_xp(60)
			mark(0)
		await call(MISSIONS[m][2])
		busy = false
		Game.state.mission = m + 1
		var sky: Variant = MISSIONS[mini(m + 1, MISSIONS.size() - 1)][3]
		if sky is float:
			# On to that hour, today or tomorrow
			Game.state.hour = maxf(Game.state.hour, 0.0)
			Game.state.hour += fposmod(sky - Game.state.hour, 24.0)
		Game.state.step = 0


## Some chapters have a sky of their own after dark. The others begin at an hour of the day, and from there time passes.
func weather() -> String:
	var sky: Variant = MISSIONS[mini(Game.state.mission, MISSIONS.size() - 1)][3]
	var h := fposmod(Game.state.hour, 24.0) if Game.state.hour >= 0.0 else 0.0
	if sky is String and not abroad():
		# By day it is day in every chapter; only a storm asks nobody for the hour
		if h < 6.5 or h >= 16.5 or sky in ["blizzard", "dusk"]:
			return sky
		if sky == "dread":
			return "omen"
	if Game.state.hour < 0.0:
		Game.state.hour = sky if sky is float else 16.5
	return Atmosphere.at_hour(Game.state.hour)


## Foes that wait on the road until the player comes near.
func _trap(at_: Vector3, list: Array, r := 30.0) -> void:
	ambush(at_, r, func() -> void:
		for q: Array in list:
			foe(q[0], g(q[1], q[2])))


func _sweep() -> void:
	for o: Node in get_tree().get_nodes_in_group("fighters"):
		if o is Foe:
			o.queue_free()
	pack.clear()


## What a place that the story has emptied is worth.
func _spoils() -> void:
	Game.add_xp(60)
	Game.add_ore(2)


func _lie(who: String) -> void:
	var a := cast[who] as Actor
	a.rest = "knockdown"
	a.person.play("knockdown", 0.0)
	a.person.player.seek(a.person.length("knockdown") - 0.02, true)
	a.person.player.pause()


func _giant(who: String, at_: Vector3, face: float, anim := "boss_idle") -> Actor:
	# The boss's own stance bows the head: and lifts the hammer to the face: in a scene these two just stand
	var a := actor(who, at_, face, "idle" if who in ["ruprecht", "cellarer"] and anim == "boss_idle" else anim)
	a.person.scale = Vector3.ONE * (1.12 if who == "krampus" else 1.04)
	return a


# ---- V: The Man Who Carved Faces ----

func _carver() -> void:
	people()
	afar("kennels", 2, 2)
	var kennels := out(-420, 262)
	if at(0):
		busy = false
		_outside("dread")
		player.unarmed = false
		player.refresh()
		var h := actor("hanne", g(137, 68), -1.2, "lantern")
		await use(h, "Speak with Hanne", 3.0)
		cine()
		face_to("matthias", h.global_position)
		h.look(player.global_position)
		await say("hanne", "I followed your blood from the mine road. There is a good deal of it.")
		await say("matthias", "They are people, Hanne. I took off a mask and it was Marta Stahl.", "grief")
		await say("hanne", "Sit down.", "fear")
		await say("matthias", "I have killed eleven tonight. I was counting them like cordwood.", "grief")
		await say("hanne", "Then stop counting and give me that mask. Look here. Limewood, cut green. Boiled in linseed so it will not split.")
		await say("hanne", "There was one man in this valley who worked lime like that. Sepp Holzer. He carved the crib for our church. He carved my daughter's cradle.")
		await say("matthias", "Holzer is dead.")
		await say("hanne", "Holzer was buried with the lid down. Nobody asked why.")
		await say("hanne", "He kept his timber at the Kennels. That is in the south, beyond Unterau, on the way to Moosheim. If somebody is strapping faces on our neighbours, that is where they are fitted.", "anger")
		await say("matthias", "Go home. Tell nobody what they are. Not yet. They would open their doors to them.")
		uncine()
		h.walk(g(108, 92), 1.6)
		_drop_later("hanne")
		mark(1)
	if at(1):
		busy = false
		_outside("wander")
		lurk(0, ["reaver", "runner"])
		lurk(1, ["shield", "runner", "marksman"])
		lurk(3, ["reaver", "reaver", "ringer"], "matthias", "I will not aim for the head. I will not aim for the head.")
		await go("Ride south to the Kennels", kennels, 16.0)
		await clear()
		mark(2)
	if at(2):
		busy = true
		Sound.music("battle", 0.8)
		objective("Clear the Kennels", kennels)
		await fight(around(kennels, ["runner", "reaver", "runner"], 17, 0.0, 2.6))
		await fight(around(kennels, ["shield", "ringer", "reaver", "runner"], 17, PI, 2.6))
		_spoils()
		Sound.music("dread", 2.0)
		var j := actor("man_1", out(-412, 254), 2.4, "crouch")
		await use(j, "Help the man in the snow", 3.0)
		cine()
		face_to("matthias", j.global_position)
		j.look(player.global_position)
		await say("man_1", "Do not let him measure me. Please. I will say I never saw it.", "fear")
		await say("matthias", "Jakob. It is Matthias. Who measured you?")
		await say("man_1", "I came up for my brother's boy. There was a man with callipers. He was very gentle. He said I had a runner's face.", "fear")
		await say("man_1", "They put it on you in the dark, and somebody asks you your name. Over and over. Until you stop knowing.", "grief")
		await say("matthias", "Where is he?", "anger")
		await say("man_1", "Under the dog runs. There is a hatch. I can still hear him singing to the wood.")
		await say("matthias", "Get to the village. Stay on the road. If one of them comes at you, say its name.")
		await say("man_1", "What name?", "fear")
		await say("matthias", "Any name. One of them will be right.", "grief")
		uncine()
		j.walk(out(-380, 236), 3.2)
		_drop_later("man_1")
		await use(out(-428, 270), "Go down the hatch", 3.0)
		mark(3)
	if at(3):
		await fade_out(0.6)
		busy = true
		await into("burrow", 0, -3, PI)
		Sound.music("mine")
		remember()
		fade_in(1.0)
		bark("matthias", "Shavings. Linseed. It smells like a joiner's shop. It smells like Christmas.")
		foe("runner", in_room("burrow", -5, -26), false)
		foe("reaver", in_room("burrow", -7, -33), false)
		foe("runner", in_room("burrow", 0, -37), false)
		await go("Search the burrow", in_room("burrow", -5, -34), 6.0)
		await clear()
		mark(4)
	if at(4):
		busy = true
		if inside != "burrow":
			await into("burrow", -5, -30, PI)
		Sound.music("dread")
		await use(in_room("burrow", -10, -38), "Look inside a mask", 3.4)
		cine()
		shot(in_room("burrow", -6, -34) + Vector3.UP * 1.7, in_room("burrow", -12, -40) + Vector3.UP * 1.9, 46, 9.0, in_room("burrow", -8, -36) + Vector3.UP * 1.8)
		await say("matthias", "There is writing on the inside. Where the mouth goes.", "", false)
		await say("matthias", "Thomas Brandt. Father of Lukas. Runner. 1642.", "grief", false)
		await say("matthias", "Agathe Moser. Mother of Anna. Shield. She was brave.", "grief", false)
		await say("matthias", "He wrote down who they were. Every one. He knew exactly who they were.", "anger", false)
		uncine()
		bark("carver", "Is that the woodcutter? Come through, come through. Mind the glue.")
		Sound.music("battle", 0.6)
		await fight([["runner", in_room("burrow", 14, -34)], ["runner", in_room("burrow", -5, -26)], ["reaver", in_room("burrow", -4, -46)]])
		await fight([["shield", in_room("burrow", -4, -46)], ["ringer", in_room("burrow", 16, -34)], ["runner", in_room("burrow", -5, -26)], ["reaver", in_room("burrow", 14, -35)]])
		bark("carver", "Careful with those. The lime takes eleven years to season.")
		await go("Find the carver", in_room("burrow", 4, -62), 5.0)
		mark(5)
	if at(5):
		busy = true
		if inside != "burrow":
			await into("burrow", 4, -62, PI)
		var c := in_room("burrow", 4, -82)
		Sound.music("", 1.0)
		cine()
		var s := actor("carver", c + Vector3(0, 0, -6), 0.0, "prowl")
		stage(c + Vector3(0, 0, 8), PI)
		shot(c + Vector3(3.2, 1.0, 1.0), c + Vector3(0, 1.9, -6), 44, 7.0, c + Vector3(1.8, 1.3, -2.0))
		await say("carver", "Stand in the light. Yes. A stubborn jaw. I remember it.", "", false)
		await say("matthias", "You strapped a mask on Marta Stahl.", "anger")
		await say("carver", "Marta! My best work. She would not stop saying the smith's name, so I had to go to iron.")
		await say("matthias", "They went up to get their children.", "anger")
		await say("carver", "And they would have been killed for it, poor things. He wanted them dead. I said, master, waste nothing. Give them a face, and give them work.")
		await say("matthias", "Krampus is your master?")
		await say("carver", "The goat? The goat burns them when he finds them. He has no eye at all.")
		await say("carver", "Come. I cut one for you long ago. It has been waiting so patiently.")
		shot(c + Vector3(2.6, 0.7, -1.2), c + Vector3(0, 1.8, -6), 46, 3.0, c + Vector3(1.6, 0.8, -2.4))
		s.act("roar")
		Sound.play("roar", 3.0, 1.35)
		hud.banner("Sepp Holzer", "The Man Who Carved Faces", 2.6, Look.BLOOD)
		await wait(2.2)
		dismiss("carver")
		uncine()
		fence(c, 18.0, Color(0.45, 0.28, 0.12, 0.10))
		var f := boss("carver", c + Vector3(0, 0, -6))
		f.arena_r = 14.5
		f.phase_changed.connect(func(n: int) -> void:
			if n == 1:
				bark("carver", "Not the hands! Hit anything but the hands!")
			else:
				bark("carver", "Up, up, all of you! Hold him still while I measure!"))
		player.lock = f
		objective("Kill the carver")
		await beat(f)
		mark(6)
	if at(6):
		busy = true
		if inside != "burrow":
			await into("burrow", 4, -74, PI)
		var c := in_room("burrow", 4, -82)
		await wait(1.0)
		await fade_out(0.7)
		_sweep()
		cine()
		stage(c + Vector3(1.4, 0, 0.5), -2.2)
		var s := actor("carver", c, 0.4, "idle", "carver_man")
		_lie("carver")
		Sound.music("grief", 1.0)
		shot(c + Vector3(-2.0, 1.6, 1.4), c + Vector3(0.2, 0.5, -0.5), 42, 7.0, c + Vector3(-1.5, 1.4, 1.0))
		await fade_in(1.0)
		await say("matthias", "He was wearing one himself. It had grown into the skin.", "", false)
		await say("carver", "Oh. That is cold. I had forgotten air.", "", false)
		await say("matthias", "Who is your customer?", "anger")
		await say("carver", "He pays in years. I am a hundred and thirty, would you believe it? I only wanted to finish the crib.", "warm")
		await say("matthias", "His name.", "anger")
		await say("carver", "You will find it is the first name you ever prayed to.", "fear")
		await say("carver", "Yours is on the bench. Look at the date. He is never wrong about a father.")
		await wait(2.4)
		dismiss("carver")
		var m := Mats.mask("percht_reaver")
		main.add_child(m)
		m.global_position = c + Vector3(-1.4, 1.1, -0.8)
		m.rotation = Vector3(-0.5, 0.9, 0)
		Fx.glow(player, m.global_position + Vector3(0.8, 0.8, 0.8), Color(1, 0.7, 0.4), 3.0, 14.0, 5.0)
		shot(m.global_position + Vector3(1.0, 0.6, 1.0), m.global_position, 36, 9.0, m.global_position + Vector3(0.6, 0.45, 0.6))
		await say("matthias", "Matthias Rauch. Father of Liesl. Reaver.", "", false)
		await say("matthias", "Sixteen forty-one. She was not one year old. How could he know I would ever come?", "fear", false)
		m.queue_free()
		uncine()
		Game.add_ore(6)
		Game.state.points += 1
		hud.gain("A skill point", Look.BRASS, "points")
		await use(in_room("burrow", 0, -82), "Take the mask that was made for you", 5.0)
		Game.set_flag("mask")
		Sound.play("name", 0.0, 0.7)
		await fade_out(0.8)
		out_to(out(-414, 252), 2.4, "dread")


## Lets someone walk out of sight before they vanish.
## Goes on walking where it was sent, and is gone once out of sight.
func _drop_later(who: String) -> void:
	dismiss(who)


# ---- VI: The Procession ----

var mask: Array[Node] = []

func _procession() -> void:
	people()
	afar("march", 1, 2)
	var road: Array = stages().march.line
	var weir := out(0, 0)
	var head := g(road[0][0], road[0][1])
	# Along the road, and across it
	var on := (g(road[1][0], road[1][1]) - head).normalized()
	var side := Vector3(on.z, 0, -on.x)
	var by := func(along: float, across: float) -> Vector3:
		var q := head + on * along + side * across
		return g(q.x, q.z)
	if at(0):
		busy = false
		_outside("dread")
		fade_in(1.4)
		bark("matthias", "Bells on the western road. Dozens of them, and all in step.")
		lurk(0, ["runner", "runner"])
		lurk(2, ["shield", "reaver", "marksman"])
		await go("Follow the bells to the western road", by.call(-14.0, 5.0), 9.0)
		await clear()
		mark(1)
	if at(1):
		busy = true
		air.set_mood("dread", 3.0)
		Sound.music("", 1.5)
		cine()
		stage(by.call(-9.0, 6.0), atan2(on.x, on.z))
		var row := []
		for i in 5:
			row.append(actor("march_%d" % i, by.call(20.0 + i * 5.0, 0.0), atan2(on.x, on.z), "shamble", ["percht_ringer", "percht_reaver", "percht_runner", "percht_shield", "percht_brute"][i]))
			row[i].walk(by.call(56.0 + i * 5.0, 0.0), 1.4)
		shot(by.call(12.0, 4.4) + Vector3.UP * 2.1, by.call(36.0, 0.0) + Vector3.UP * 1.2, 46, 9.0, by.call(16.0, 4.0) + Vector3.UP * 1.7)
		await say("matthias", "Forty of them. All the ones I have not met yet.", "", false)
		await say("matthias", "They are going down to the lake, and I cannot fight forty.", "", false)
		await say("matthias", "He carved it for me. Let us see if it fits.", "fear", false)
		await fade_out(1.0)
		Sound.play("heart", 3.0)
		_sweep()
		mask = player.person.wear("percht_reaver")
		await say("matthias", "Dark. Linseed. My own breath coming back at me.", "", false)
		await fade_in(1.0)
		uncine()
		for i in 5:
			dismiss("march_%d" % i, true)
		Sound.music("dread")
		objective("Walk with them. Do not leave your place")
		hud.tip("move", "Keep to the marked place in the line. When the bell stops, stand still", 12.0)
		# A good minute of it; the rest of the way passes in the dark
		await march(road.slice(0, 3), ["percht_ringer", "percht_reaver", "percht_runner", "percht_shield", "percht_reaver", "percht_runner", "percht_brute", "percht_marksman"], [
			[0.12, func() -> void: bark("percht", "Left foot. Left foot. Somebody is in the way. Left foot.")],
			[0.22, func() -> void: bark("matthias", "One beside me is humming. It is a cradle song.")],
			[0.36, func() -> void: bark("matthias", "It is warm in here. It should not be this warm.")],
			[0.48, func() -> void: bark("matthias", "I came for my girl. She has brown hair. She has. She has brown hair.")],
			[0.62, func() -> void: bark("percht", "What is your name? What is your name? What is your name?")],
			[0.72, func() -> void: bark("matthias", "Matthias. I am a. I cut wood. There was a door, and someone stood in it.")],
			[0.86, func() -> void: bark("matthias", "Somebody is in the way. Left foot. Somebody is in the way.")],
		])
		mark(2)
	if at(2):
		busy = true
		_sweep()
		air.set_mood("dread", 0.0)
		Sound.music("", 1.0)
		await fade_out(0.5)
		cine()
		var kinds := ["percht_runner", "percht_reaver", "percht_shield", "percht_ringer", "percht_runner", "percht_brute", "percht_reaver"]
		for i in kinds.size():
			var q := weir + Vector3(-7.5 + i * 2.5, 0, 0)
			var place := g(q.x, q.z)
			if i == 4:
				stage(place, PI)
				if mask.is_empty():
					mask = player.person.wear("percht_reaver")
			else:
				actor("march_%d" % i, place, PI, "stance", kinds[i])
		var r := _giant("ruprecht", g(weir.x - 5, weir.z - 4), 1.4)
		r.person.hold(Mats.weapon("bell_staff"), "r", 0.0, r.person.skeleton.motion_scale)
		r.walk(g(weir.x + 2.2, weir.z - 3.0), 1.0)
		shot(g(weir.x + 9, weir.z - 6) + Vector3.UP * 1.7, g(weir.x - 4, weir.z - 1) + Vector3.UP * 1.7, 42, 12.0, g(weir.x + 7, weir.z - 5.4) + Vector3.UP * 1.6)
		await fade_in(1.0)
		await say("matthias", "Not horns. This one has no horns. It carries a sack.", "fear", false)
		await say("ruprecht", "Thirty-eight. Thirty-nine. Forty.", "", false)
		Sound.play("heart", 4.0)
		await wait(1.0)
		await say("ruprecht", "Forty-one.", "", false)
		r.look(player.global_position)
		shot(player.global_position + Vector3(1.0, 1.5, 0.9), _head("ruprecht"), 36, 6.0, player.global_position + Vector3(0.8, 1.55, 0.6))
		await say("ruprecht", "You are new. Who did you come here for?")
		var pick: int = await hud.choose("Who did you come here for?", [["Nobody", "The masked do not remember.", "nobody"], ["My daughter", "It is the only thing you have left.", "n7"]])
		var trouble := 1
		if pick == 0:
			await say("matthias", "Nobody.", "", false)
			await say("ruprecht", "Good. And how is it that you limp, nobody? Lime does not limp.")
		else:
			trouble = 2
			await say("matthias", "My daughter.", "grief", false)
			await say("ruprecht", "Ah. They all say it once. It is the last thing to go.")
		await say("ruprecht", "Take it off him. Carefully. The master wants that one whole.")
		uncine()
		dismiss("ruprecht")
		for i in kinds.size():
			dismiss("march_%d" % i)
		Fx.snow(player, player.center(), 60, 1.8)
		for n in mask:
			n.queue_free()
		mask = []
		Sound.play("break", 3.0)
		Sound.music("battle", 0.3)
		player.rest()
		hud.banner("Fight your way out", "", 1.8, Look.BLOOD)
		objective("Break the line")
		await fight(around(weir, ["runner", "reaver", "runner", "shield"], 9, 0.0, TAU))
		await fight(around(weir, ["ringer", "reaver", "reaver", "runner", "marksman"], 15, 0.0, TAU))
		if trouble == 2:
			bark("matthias", "More of them. I should have held my tongue.")
			await fight(around(weir, ["shield", "runner", "runner"], 15, PI, 3.0))
		await fight(around(weir, ["brute", "runner", "reaver", "runner"], 16, 0.0, TAU))
		_spoils()
		mark(3)
	if at(3):
		busy = true
		air.set_mood("dread", 0.0)
		Sound.music("grief", 1.0)
		await wait(0.8)
		cine()
		player.person.play("broken_say", 0.2)
		var p := player.global_position
		var f := player.forward()
		shot(p + f * 2.1 + Vector3.UP * 0.72, p + f * 0.2 + Vector3.UP * 0.86, 36, 9.0, p + f * 1.7 + Vector3.UP * 0.74)
		await say("matthias", "She has brown hair. She has a wooden horse. She folds her blanket.", "fear", false)
		await say("matthias", "Her name. What is her name?", "fear", false)
		await wait(1.6)
		await say("matthias", "Come on. Come on. You cut it into the doorpost. You cut it with this axe.", "grief", false)
		Sound.play("heart", 2.0)
		await wait(1.4)
		await say("matthias", "Liesl. Liesl. Liesl.", "grief", false)
		await say("matthias", "One hour in that thing. Marta wore hers a year.", "anger", false)
		uncine()
		Game.state.points += 1
		hud.gain("A skill point", Look.BRASS, "points")
		busy = false
		_outside("wander")
		_trap(g(96, -62), [["reaver", 104, -40], ["marksman", 108, -28], ["runner", 100, -36]], 26.0)
		await go("Go back to the lake of Kaltental", g(126, 60), 9.0)
		await clear()


# ---- VIII: Your Own Grave ----

func _grave() -> void:
	people()
	afar("crow", 2, 4)
	var field := out(262, 352)
	if at(0):
		busy = false
		_outside("lake")
		bark("matthias", "The winter of 1641. I lay down in the snow, and I got up again. Who saw me get up?")
		_trap(Vector3(420, 0.03, 90), [["runner", 436, 108], ["reaver", 440, 100], ["marksman", 448, 118]])
		var v := actor("veit", g(468, 198), -2.6, "lantern")
		objective("Cross to the lantern on the far shore", v.global_position)
		await use(v, "Speak with Old Veit", 3.2)
		await clear()
		cine()
		face_to("matthias", v.global_position)
		v.look(player.global_position)
		await say("veit", "I heard the drowned bell. I thought, that is him. That is the Rauch boy, waking them all up.")
		await say("matthias", "You dug for the whole valley in 1641, Veit. Do you remember me?")
		await say("veit", "Remember you? I should think I do.", "fear")
		await say("veit", "I buried you, son.", "fear")
		await wait(0.8)
		await say("matthias", "Say that again.", "fear")
		await say("veit", "The second week of Advent. They brought you down off the pass on a door. Stiff as the door. I said the words myself, the priest being elsewhere.")
		await say("veit", "Crow Field, on the road to Lindtal, by the thorn hedge. And on Christmas morning you walked into the square and asked for soup.", "fear")
		await say("matthias", "And you said nothing. Seven years.", "anger")
		await say("veit", "Who would I tell? Your wife was laughing. She had not laughed since the harvest.", "grief")
		await say("veit", "I never went back to look. I am looking now. Bring your axe. The ground will be hard.")
		uncine()
		mark(1)
	if at(1):
		busy = false
		_outside("wander")
		dismiss("veit")
		lurk(1, ["gravekeeper", "runner"], "matthias", "Spades. Those ones carry spades.")
		lurk(2, ["gravekeeper", "gravekeeper", "runner"])
		await go("Ride east to Crow Field", field, 15.0)
		await clear()
		mark(2)
	if at(2):
		busy = true
		air.set_mood(weather(), 3.0)
		Sound.music("dread")
		var hole := out(272, 358)
		var stone := Mats.building("grave")
		stone.position = hole
		main.add_child(stone)
		objective("Find the thorn hedge", hole)
		await fight(around(field, ["gravekeeper", "runner", "runner", "gravekeeper"], 16, 0.0, 3.0))
		var v := actor("veit", hole + Vector3(-1.8, 0, 0.6), 1.4, "lantern")
		await use(hole, "Read the name on the cross", 3.4)
		cine()
		stage(hole + Vector3(0.6, 0, 2.2), PI)
		v.look(hole)
		shot(hole + Vector3(2.4, 1.6, 2.6), hole + Vector3.UP * 0.5, 38, 7.0, hole + Vector3(1.7, 1.2, 1.9))
		await say("matthias", "Matthias Rauch. Woodcutter. 1602 to 1641.", "", false)
		await say("matthias", "The letters are filling with moss.", "fear", false)
		player.person.play("chop", 0.2)
		Sound.play("hit_stone", 0.0)
		await wait(2.4)
		await fade_out(0.8)
		Sound.play("hit_stone", 0.0, 0.8)
		await wait(1.2)
		Sound.play("break", 0.0, 0.7)
		await wait(0.8)
		player.person.play("broken", 0.0)
		await fade_in(1.0)
		await say("veit", "Well? Is it empty?", "fear")
		await say("matthias", "No. My coat is in it. Buttoned.", "fear")
		await say("matthias", "The lid is scratched on the inside. All the way down to the light.", "fear")
		await say("veit", "Mother of God.", "fear")
		await say("matthias", "And there is this. Under the collar. Half a page, burnt along the edge.")
		await say("veit", "Hold it to the lamp. That is abbey wax. There is a mitre pressed in it.")
		await say("matthias", "Received of M. Rauch, being dead. Whatever first. The rest is gone.", "grief")
		await say("veit", "Being dead. It says being dead, Matthias. What did you sell that a dead man still had?", "fear")
		Sound.play("toll", 0.0, 0.6)
		await wait(1.2)
		await say("veit", "Get behind the hedge. No. Get me behind the hedge.", "fear")
		uncine()
		v.walk(hole + Vector3(9, 0, 9), 2.4)
		_drop_later("veit")
		mark(3)
	if at(3):
		busy = true
		_sweep()
		air.set_mood(weather(), 0.0)
		Sound.music("", 0.5)
		cine()
		stage(field + Vector3(0, 0, 7), PI)
		var a := _giant("sexton", g(field.x - 3.2, field.z - 9), 0.2)
		a.person.hold(Mats.weapon("scythe"), "r", 0.0, a.person.skeleton.motion_scale)
		var b := actor("sexton_b", g(field.x + 3.2, field.z - 9), -0.2, "boss_idle", "sexton")
		b.person.hold(Mats.weapon("great_hammer"), "r", 0.0, b.person.skeleton.motion_scale)
		a.walk(g(field.x - 2.2, field.z - 5), 1.1)
		b.walk(g(field.x + 2.2, field.z - 5), 1.1)
		shot(field + Vector3(3.6, 1.0, -1.2), field + Vector3(-0.6, 1.8, -8), 50, 7.0, field + Vector3(2.4, 1.1, -1.6))
		await say("matthias", "Two of them. One to dig and one to fill.", "", false)
		Sound.play("roar", 3.0, 0.8)
		hud.banner("The Two Sextons", "Somebody Has Left His Grave", 2.8, Look.BLOOD)
		await wait(2.6)
		dismiss("sexton")
		dismiss("sexton_b")
		uncine()
		fence(field, 25.0)
		var one := boss("sexton_1", g(field.x - 4, field.z - 6))
		var two := foe("sexton_2", g(field.x + 4, field.z - 6))
		player.lock = one
		objective("Put the sextons back in the ground")
		while one.alive() or two.alive():
			# The bar shows the one being fought
			var next: Foe = player.lock if player.lock == one or player.lock == two else hud.boss
			hud.boss = next if is_instance_valid(next) and next.alive() else (one if one.alive() else two)
			await Game.tick()
		await beat(one)
		_spoils()
		mark(4)
	if at(4):
		busy = true
		Sound.music("grief", 1.0)
		await wait(1.0)
		var v := actor("veit", g(field.x + 4, field.z + 5), PI, "lean")
		await use(v, "Speak with Old Veit", 3.2)
		cine()
		face_to("matthias", v.global_position)
		v.look(player.global_position)
		await say("veit", "You bleed. I was watching for it. You bleed like anybody.", "warm")
		await say("matthias", "Did I come back, Veit? Or did something else get up in my coat?", "fear")
		await say("veit", "You came to my door that spring and split my whole winter's wood, and would not take a penny. Things do not do that.", "warm")
		await say("matthias", "Somebody bought me. I want to see the book it is written in.", "anger")
		await say("veit", "There is only one book in this valley that nobody is let read. Aldric Voss sleeps with it under his bolster.")
		uncine()
		Game.add_ore(5)
		Game.state.points += 1
		hud.gain("A skill point", Look.BRASS, "points")
		v.walk(g(field.x + 20, field.z - 10), 1.5)
		_drop_later("veit")
		lurk(1, ["runner", "reaver", "gravekeeper"])
		busy = false
		_outside("wander")
		await go("Take the road back to Kaltental", g(112, 306), 9.0)
		await clear()


# ---- X: The Beaked Ones ----

const DOORS := [["man_2", 14.1, 276.0, -0.7], ["woman_1", -20.2, 280.1, 1.1], ["veit", 10.8, 342.4, -1.7]]
const BARRELS := [[-16.0, 294.0], [22.0, 297.0], [26.0, 315.0], [-20.0, 336.0]]
const ROUNDS := [[[-9, 298], [9, 297], [9, 311], [-9, 312]], [[8, 280], [18, 281], [12, 290], [2, 288]], [[-14, 284], [-12, 292], [-24, 291], [-26, 286]], [[4, 338], [6, 348], [-2, 350], [-3, 336]],
	[[-10, 322], [6, 324], [5, 331], [-9, 332]], [[-22, 312], [-12, 316], [-14, 306], [-24, 305]], [[20, 306], [21, 325], [15, 326], [17, 305]], [[-4, 276], [4, 272], [6, 283], [-6, 284]]]

func _beaks() -> void:
	people()
	var square := g(4, 304)
	var bell := g(14, 316)
	if at(0):
		busy = true
		air.set_mood("dread", 4.0)
		Sound.music("", 1.5)
		var h := cast.hanne as Actor
		await use(h, "Speak with Hanne", 3.0)
		cine()
		face_to("matthias", h.global_position)
		h.look(player.global_position)
		await say("hanne", "Be quiet a moment. Not you. Everything.", "fear")
		Sound.play("snip", 0.0, 0.8)
		await wait(1.4)
		Sound.play("snip", -5.0, 0.95)
		await say("matthias", "Shears.")
		await say("hanne", "My mother used to tell me about them. When a house has eaten what it never paid for, the Beaked Ones come and take it back.")
		await say("matthias", "Take what back?")
		await say("hanne", "The bread, Matthias. Out of whoever ate it.", "fear")
		await say("hanne", "One child a winter, and bread for everyone. Voss kept the book shut. We have just read it aloud in the square.", "grief")
		await say("matthias", "How do I kill them?")
		await say("hanne", "They have no eyes. They hear a floorboard. They hear a child holding her breath. Walk softly, and get the others to the church. Nobody has ever been fed in there.")
		await say("hanne", "Anton. Greta. And Veit, God help us, who is as deaf as his spade.")
		uncine()
		await fade_out(0.8)
		mark(1)
	if at(1):
		busy = true
		await fade_out(0.1)
		_sweep()
		_shelter(true)
		air.set_mood("dread", 0.0)
		Sound.music("dread", 1.0)
		if player.global_position.distance_to(square) > 60.0 or player.flat_to_point(g(-14, 306)) > 4.0:
			stage(g(-20, 303.5), 1.5)
		for d: Array in DOORS:
			if not Game.flag("out_" + d[0]):
				dismiss(d[0], true)
		for r: Array in ROUNDS:
			var way := r.map(func(q: Array) -> Vector3: return g(q[0], q[1]))
			var f := foe("beak", way[0], false)
			f.patrol = PackedVector3Array(way)
		await fade_in(1.2)
		hud.tip("sneak", ("Push gently" if Game.gamepad else "Hold") + " to walk softly. They cannot see you, but they hear every step you run", 14.0)
		for b: Array in BARRELS:
			var there := g(b[0], b[1])
			var rung := [-100.0]
			var s := spot(there, "Knock on the wood, and get away", func() -> void:
				rung[0] = Time.get_ticks_msec() * 0.001
				Sound.play("block", 2.0, 0.6)
				for f: Foe in alive_foes():
					if f.flat_to_point(there) < 45.0:
						f.lure(there, 15.0), 2.4, func() -> bool: return at(1) and Time.get_ticks_msec() * 0.001 - rung[0] > 8.0)
			s.story = true
		var told := false
		while true:
			var left := DOORS.filter(func(d: Array) -> bool: return not Game.flag("out_" + d[0]))
			if left.is_empty():
				break
			left.sort_custom(func(a: Array, b: Array) -> bool: return player.flat_to_point(g(a[1], a[2])) < player.flat_to_point(g(b[1], b[2])))
			var opened := [-1]
			var here_ := []
			for i in left.size():
				var s := spot(g(left[i][1], left[i][2]), "Knock softly", func() -> void: opened[0] = i, 2.6)
				s.story = true
				here_.append(s)
			objective("Bring them out of their houses, softly" if left.size() == 3 else ("Two more houses" if left.size() == 2 else "One more house"), g(left[0][1], left[0][2]))
			while opened[0] < 0:
				await Game.tick()
				var most := 0.0
				for f: Foe in alive_foes():
					most = maxf(most, 1.0 if f.awake else f._alarm)
				hud.doubt = most if most > 0.04 else -1.0
				if most >= 1.0 and not told:
					told = true
					bark("matthias", "It heard me. If I stop, it will lose me again.")
			for s: Dictionary in here_:
				spots.erase(s)
			_let_out(left[opened[0]])
		hud.doubt = -1.0
		await go("Go to the church", g(-6, 272), 8.0)
		await wait(1.5)
		await fade_out(0.8)
		mark(2)
	if at(2):
		busy = true
		_sweep()
		_shelter(true)
		air.set_mood("dread", 0.0)
		Sound.music("", 0.5)
		await fade_out(0.1)
		cine()
		stage(g(-2, 291), 0.25)
		var m := actor("beak", g(8, 311), 3.4, "boss_idle", "beak_mother")
		m.person.scale = Vector3.ONE * 1.24
		m.person.hold(Mats.weapon("shears"), "r", 0.0, m.person.skeleton.motion_scale)
		m.walk(g(3.5, 301), 1.0)
		for i in 6:
			var a := -0.9 + i * 0.36
			actor("beak_%d" % i, g(4 + sin(a) * 9.0, 308 + cos(a) * 6.0), a + PI, "kneel_work", "beak")
		shot(g(-1.6, 293.0) + Vector3.UP * 0.7, g(6.4, 308) + Vector3.UP * 2.0, 38, 11.0, g(-0.4, 294.6) + Vector3.UP * 0.8)
		await fade_in(1.0)
		Sound.play("snip", 3.0, 0.6)
		await say("matthias", "They have stopped. All of them at once.", "fear", false)
		await say("beak", "Anton. Feet first. Two days, and his mother never sang again.", "", false)
		await say("beak", "Greta. Born in the hay, in such a hurry. And little Veit, who was not little.", "", false)
		m.look(player.global_position)
		shot(m.global_position + Vector3(-1.9, 1.5, -3.0), _head("beak"), 40, 8.0, m.global_position + Vector3(-1.5, 1.7, -2.4))
		await say("beak", "And Rauch. Blue as a plum. I had to slap you twice.")
		await say("matthias", "How does it know that?", "fear")
		await say("beak", "I brought every one of you in. Now I am sent to take back what was put into you.")
		hud.banner("The Long Beak", "Who Has Come for the Bread", 2.8, Look.BLOOD)
		Sound.play("snip", 5.0, 0.5)
		await wait(2.4)
		dismiss("beak")
		for i in 6:
			dismiss("beak_%d" % i)
		uncine()
		fence(square, 21.0, Color(0.55, 0.52, 0.42, 0.12))
		var f := boss("beak_mother", g(5, 305))
		f.spare = true
		f.phase_changed.connect(func(n: int) -> void:
			bark("beak", "Stand still, child. It is only a snip. It was only a snip the first time." if n == 1 else "Such a noise! You always were such a noise!"))
		player.lock = f
		objective("Fight the Long Beak")
		hud.tip("sneak", "Go quiet, and it loses you. Ring the bell, and it hears nothing at all", 12.0)
		var rung := [-100.0]
		var clock := [0.0]
		var ring := spot(bell, "Ring the bell", func() -> void:
			rung[0] = clock[0]
			Sound.play("toll", 4.0)
			player.shake(0.5)
			for o: Foe in alive_foes():
				o.deafen(), 3.6, func() -> bool: return clock[0] - rung[0] > 24.0)
		ring.story = true
		ring.battle = true
		var called := false
		while f.hp > 1.0:
			await Game.tick()
			clock[0] += get_physics_process_delta_time()
			if not called and clock[0] > 9.0 and rung[0] < 0.0:
				called = true
				bark("hanne", "The bell! Ring the bell, it cannot hear through the bell!")
		spots.erase(ring)
		await beat(f)
		mark(3)
	if at(3):
		busy = true
		air.set_mood("night", 0.0)
		Sound.music("grief", 1.0)
		await fade_out(0.4)
		_sweep()
		cine()
		_shelter(true)
		# On the stool by the fire, where old Anton always sits
		var c := g(-3.4, 302.6)
		var w := actor("walburga", c, 0.8, "sit")
		var h := cast.hanne as Actor
		h.rounds = []
		h.put(c + Vector3(-0.2, 0, 1.5), 2.9, "idle")
		h.look(c)
		stage(c + Vector3(1.9, 0, 0.7), -1.95)
		var beak := Mats.weapon("shears")
		main.add_child(beak)
		beak.global_position = g(c.x + 1.0, c.z - 0.5) + Vector3.UP * 0.05
		beak.rotation = Vector3(PI / 2, 0.8, 0)
		shot(c + Vector3(3.4, 1.5, -2.2), c + Vector3(0.1, 0.95, 0.5), 40, 9.0, c + Vector3(2.8, 1.35, -1.6))
		await fade_in(1.2)
		await say("hanne", "There is a string at the back. Hold her head. There.", "", false)
		await say("hanne", "Mother?", "fear")
		await say("walburga", "Hanne. You have let your hair go.", "warm")
		await say("hanne", "You went up to the abbey to ask for Elsbeth. You said two days.", "grief")
		await say("walburga", "He was so kind about it. A little work, he said, and then she could come home. Is it still Advent?")
		await say("hanne", "No, mother.", "grief")
		await say("matthias", "You know every one of us. Then you know who wrote my daughter in that book.")
		await say("walburga", "I held the lamp for it. Half frozen he was, and such a steady hand. I thought, there is a man who does not know what he is writing.", "grief")
		await say("matthias", "Who?", "anger")
		await say("walburga", "There is a door shut in this village, boy, and you are the one leaning on it. The blue jar, Hanne. Third shelf. Give him one spoon. Not two.")
		await say("hanne", "Mother. Stay awake. Look at me.", "fear")
		await say("walburga", "Sweep that floor, child. What will people think.", "warm")
		await wait(1.6)
		shot(c + Vector3(-3.4, 1.5, -2.4), c + Vector3(0.3, 0.9, 0.5), 42, 9.0, c + Vector3(-4.6, 2.2, -3.4))
		await say("hanne", "She delivered half this valley. They sent her back to cut it open.", "anger", false)
		await say("hanne", "Help me carry her. And then I will find you that jar.", "", false)
		await fade_out(1.4)
		beak.queue_free()
		dismiss("walburga", true)
		_shelter(false)
		people()
		var home: Array = _homes.hanne
		h.put(g(home[1], home[2]), home[3], home[4])
		uncine()
		Game.state.points += 1
		hud.gain("A skill point", Look.BRASS, "points")
		stage(g(-2, 306), 0.9)
		await fade_in(1.2)


## A door opens a hand's breadth, and somebody walks to the church in their socks.
func _let_out(d: Array) -> void:
	var who: String = d[0]
	Game.set_flag("out_" + who)
	var p := g(d[1], d[2])
	Sound.play("chest", -10.0, 0.8)
	var a := actor(who, p, d[3], "idle")
	a.rounds = []
	match who:
		"man_2":
			bark("man_2", "The floor is swept. Go away. The floor is swept.")
			bark("matthias", "It is Rauch. Take your boots off, and walk to the church.")
			bark("man_2", "I ate as little of it as I could. Do you think they count that?")
		"woman_1":
			bark("woman_1", "I can tell you what every loaf tasted of. Every single one.")
			bark("matthias", "Tell God. He is over there, and it is a quiet walk.")
		"veit":
			bark("veit", "What? Speak up, boy! I am as deaf as a post!")
			bark("matthias", "Oh, Veit.")
			var near := alive_foes()
			near.sort_custom(func(x: Foe, y: Foe) -> bool: return x.flat_to_point(p) < y.flat_to_point(p))
			for f: Foe in near.slice(0, 2):
				f._heard = p
				f.wake()
	a.settle_at(g(-9.0 + DOORS.find(d) * 1.5, 266.4), 0.0, "crouch", 1.7)


# ---- XI: Magdeburg ----

func _magdeburg() -> void:
	people()
	if at(0):
		busy = true
		air.set_mood(weather(), 3.0)
		Sound.music("grief")
		var h := cast.hanne as Actor
		await use(h, "Ask Hanne about the page", 3.0)
		cine()
		face_to("matthias", h.global_position)
		h.look(player.global_position)
		await say("matthias", "The blue jar. They say it loosens the tongue of the dying.")
		await say("hanne", "It does not loosen the tongue. It loosens whatever is holding the door shut. Why?")
		await say("matthias", "There is a winter missing from my head, and somebody has scraped out a name. I think they are the same hole.")
		await say("hanne", "It will not take you where you want. It takes you to the lock. The worst thing. The thing all the rest is stacked behind.", "fear")
		await say("matthias", "I know where that is.", "grief")
		await say("hanne", "Then lie down by the fire. If you start to go cold, I will hit you.", "warm")
		uncine()
		await fade_out(1.4)
		mark(1)
	if at(1):
		busy = true
		player.rest()
		await into("city", 0, 0, PI)
		# She is behind her door from the start, or she would come walking up to it
		actor("agnes", in_room("city", -7.2, -57), 1.5, "crouch")
		Sound.music("memory", 0.5)
		remember()
		cine()
		stage(in_room("city", 0, 0), PI)
		shot(in_room("city", 1.6, 5) + Vector3.UP * 2.0, in_room("city", 0, -30) + Vector3.UP * 3.0, 50, 9.0, in_room("city", 0.8, 3.5) + Vector3.UP * 1.8)
		await fade_in(1.6)
		hud.banner("Magdeburg", "The twentieth of May, 1631", 3.4, Look.BLOOD)
		await wait(2.6)
		await say("matthias", "Twenty thousand people woke up here that morning.", "", false)
		await say("matthias", "I carried the ladders. I have told that to Reiss, and to the bottle, and to nobody else.", "grief", false)
		uncine()
		Sound.music("battle", 1.0)
		foe("soldier", in_room("city", -3, -22), false)
		foe("soldier", in_room("city", 3, -25), false)
		await go("Walk up the street", in_room("city", 0, -34), 6.0)
		await clear()
		bark("trooper", "Three days, the general said. Three days, and everything is ours.")
		await fight([["soldier", in_room("city", -6, -50)], ["soldier", in_room("city", 5, -52)], ["musketeer", in_room("city", 0, -60)]])
		mark(2)
	if at(2):
		busy = true
		if inside != "city":
			await into("city", 0, -44, PI)
		Sound.music("dread", 1.0)
		var door := in_room("city", -7.2, -57)
		var a := actor("agnes", door, 1.5, "crouch")
		bark("agnes", "Here! In here! The beam is across the door!")
		await use(a, "Lift the beam", 3.6)
		Sound.play("break", 2.0, 0.8)
		player.shake(0.5)
		cine()
		a.rest = "idle"
		a.person.loop("idle", 0.4)
		face_to("matthias", a.global_position)
		a.look(player.global_position)
		await say("agnes", "You are one of them.", "fear")
		await say("matthias", "Yes.", "grief")
		await say("agnes", "Then why are you crying?")
		await say("matthias", "Agnes. This is how I met my wife. I never told anyone. I said it was at a fair.", "", false)
		await say("agnes", "They are putting people in the cathedral. They say it is safe there. Is it safe there?")
		await say("matthias", "Go to the river. Do not stop for anybody in a red coat.", "fear")
		await say("agnes", "What is your name?")
		await say("matthias", "You will be sorry you asked.", "warm")
		uncine()
		a.walk(in_room("city", 6, -40), 4.0)
		_drop_later("agnes")
		Sound.music("battle", 0.5)
		await fight([["soldier", in_room("city", 0, -74)], ["soldier", in_room("city", -5, -76)], ["soldier", in_room("city", 5, -78)]])
		bark("trooper", "Rauch! Where is your ladder, Rauch?")
		await fight([["musketeer", in_room("city", -5, -92)], ["musketeer", in_room("city", 6, -94)], ["soldier", in_room("city", 0, -84)], ["soldier", in_room("city", 3, -86)]])
		await go("Go up to the cathedral", in_room("city", 0, -118), 8.0)
		mark(3)
	if at(3):
		busy = true
		if inside != "city":
			await into("city", 0, -112, PI)
		Sound.music("", 1.5)
		var c := in_room("city", 0, -138)
		cine()
		stage(c + Vector3(0, 0, 9), PI)
		var y := actor("soldier", c + Vector3(0, 0, -9), PI, "push", "matthias")
		y.person.hold(Mats.weapon("axe_1"), "r", 0.18, 1.0)
		shot(c + Vector3(3.0, 1.2, -4.0), c + Vector3(0, 1.4, -9), 42, 8.0, c + Vector3(1.6, 1.4, -5.6))
		await say("matthias", "There were four hundred in the cathedral. Somebody had set the roof alight.", "", false)
		await say("matthias", "The captain said, hold the door, Rauch. So I held it.", "grief", false)
		await say("matthias", "I held it shut.", "grief", false)
		Sound.play("scream", -6.0, 0.8)
		await wait(1.4)
		y.look(player.global_position)
		y.rest = "idle"
		y.person.loop("idle", 0.4)
		await wait(0.9)
		await say("soldier", "It was an order. You were cold, and hungry, and it was an order. You have said it so often it has a tune.")
		await say("matthias", "I was twenty-nine. I knew what a door was.", "anger")
		await say("soldier", "And what will you do now? Kill me? I am the only part of you that ever came home.", "anger")
		hud.banner("The Man You Were", "Magdeburg, 1631", 2.6, Look.BLOOD)
		await wait(1.2)
		dismiss("soldier")
		uncine()
		player.rest()
		fence(c, 22.0, Color(0.6, 0.22, 0.06, 0.14))
		var f := boss("yourself", c + Vector3(0, 0, -8), "duel")
		f.arena_r = 17.0
		f.phase_changed.connect(func(n: int) -> void:
			if n == 1:
				bark("soldier", "You know all of these. I taught you every one.")
			else:
				bark("soldier", "She knew! Agnes knew, and she stayed, and you never once asked her why!"))
		player.lock = f
		objective("Defeat the man you were")
		await beat(f)
		mark(4)
	if at(4):
		busy = true
		if inside != "city":
			await into("city", 0, -130, PI)
		_sweep()
		var c := in_room("city", 0, -138)
		Sound.music("grief", 1.0)
		await wait(0.8)
		await use(c + Vector3(0, 0, -14), "Open the door", 5.0)
		cine()
		stage(c + Vector3(0, 0, -11), PI)
		Sound.play("break", 3.0, 0.6)
		Fx.glow(player, c + Vector3(0, 2.5, -15), Color(1, 0.8, 0.55), 16.0, 12.0, 20.0)
		await say("matthias", "Seventeen years too late. It was never even locked.", "grief", false)
		var s := actor("stranger", c + Vector3(3.0, 0, -7.6), -2.4, "idle", "benedikt")
		shot(c + Vector3(1.4, 1.5, -12.6), c + Vector3(3.0, 1.0, -7.6), 34, 9.0, c + Vector3(1.6, 1.4, -11.8), c + Vector3(3.0, 0.9, -7.6))
		face_to("matthias", s.global_position)
		await say("stranger", "What a dreadful morning. You will want to be forgiven for this, one day.", "", false)
		await say("matthias", "You were here? You were here too?", "fear", false)
		await say("stranger", "I am always near a fire, my son. That is where people are most generous.", "", false)
		await say("matthias", "There is a ring on his hand. A bishop's ring. I cannot see his face. Why can I not see his face?", "fear", false)
		await say("stranger", "Because you gave me that as well. Wake up now. She is hitting you.", "", false)
		await fade_out(0.5)
		dismiss("stranger")
		mark(5)
	if at(5):
		busy = true
		player.rest()
		out_to(g(2.4, 304.6), 0.6, "night")
		people()
		_shelter(false)
		var h := actor("hanne", g(3.4, 306.2), PI + 0.5, "kneel_work")
		cine()
		player.person.play("broken", 0.0)
		Sound.music("grief", 0.5)
		await fade_in(1.0)
		h.rest = "idle"
		h.person.loop("idle", 0.6)
		await wait(0.9)
		await say("hanne", "Back. Come back. There. You were shouting for Agnes.", "fear")
		await say("matthias", "She knew, Hanne. My wife knew what I was at Magdeburg.", "grief")
		await say("hanne", "Of course she knew. She told me when she was dying. She said, he opened one door that day, and it was mine.", "warm")
		await wait(0.8)
		await say("matthias", "There was a man. Then, and in the snow ten years after. The same man, no older. He had a bishop's ring.")
		await say("hanne", "There has been no bishop in this valley for...", "fear")
		Sound.play("scream", 2.0)
		var o := actor("ottilie", g(12, 300), -1.0, "idle")
		o.walk(g(4.8, 304.2), 4.0)
		await wait(1.4)
		await say("ottilie", "Anni! She was in the kitchen, she was right there, and the back door is off its hinges!", "fear")
		await say("matthias", "Krampus.", "anger")
		await say("ottilie", "No! No, I saw it! It had no horns. It was all in black, and it had a sack, and the sack was moving!", "fear")
		uncine()
		Game.state.points += 1
		hud.gain("A skill point", Look.BRASS, "points")


# ---- XII: The Other Servant ----

func _other_servant() -> void:
	people()
	afar("salt", 2, 2)
	var barn := out(556, -66)
	if at(0):
		busy = false
		_outside("dread")
		air.set_mood(weather(), 2.0)
		bark("matthias", "One set of tracks, going south. Deep ones. It is carrying something.")
		_trap(g(4, 384), [["runner", -4, 402], ["runner", 6, 404], ["reaver", 0, 408]])
		var thorn := on_way(0)
		ambush(thorn, 60, func() -> void:
			bark("matthias", "Red wool, on a thorn. She pulled a thread out of her sleeve. Clever girl. Clever girl.")
			for q: Array in around(thorn, ["shield", "marksman", "reaver"], 6.0):
				foe(q[0], q[1]))
		await go("Follow the tracks south", on_way(0), 14.0)
		await clear()
		mark(1)
	if at(1):
		busy = false
		_outside("climb")
		lurk(1, ["brute", "runner", "runner"])
		lurk(2, ["reaver", "reaver", "ringer"], "matthias", "More thread. She is still pulling.")
		await go("Follow the thread to the Salt Barn of Salzbrück", barn, 15.0)
		await clear()
		mark(2)
	if at(2):
		busy = true
		Sound.music("battle", 0.6)
		objective("Take the Salt Barn", barn)
		await fight(around(barn, ["shield", "marksman", "reaver", "runner"], 16, 0.0, 3.0))
		await fight(around(barn, ["brute", "marksman", "runner", "runner"], 16, PI, 3.0))
		_spoils()
		await wait(0.6)
		Sound.music("dread", 1.5)
		await use(out(562, -74), "Climb down the salt shaft", 3.4)
		await fade_out(0.6)
		await into("salt", 0, -3, PI)
		remember()
		mark(3)
	if at(3):
		busy = true
		if inside != "salt":
			await into("salt", 0, -3, PI)
		fade_in(0.8)
		Sound.music("mine")
		bark("child_2", "Ninety-eight. Ninety-nine. A hundred. Mama is coming. One. Two.")
		foe("runner", in_room("salt", 6, -28), false)
		foe("reaver", in_room("salt", 9, -34), false)
		await go("Follow Anni's voice", in_room("salt", 12, -40), 6.0)
		await clear()
		Sound.music("battle", 0.6)
		await fight([["shield", in_room("salt", 22, -44)], ["reaver", in_room("salt", 12, -50)], ["runner", in_room("salt", 8, -30)]])
		await fight([["ringer", in_room("salt", 22, -44)], ["runner", in_room("salt", 12, -50)], ["runner", in_room("salt", 8, -30)], ["reaver", in_room("salt", 20, -40)]])
		Sound.music("dread", 1.5)
		await use(in_room("salt", 34, -53), "Look into the cages", 3.6)
		cine()
		shot(in_room("salt", 32, -49) + Vector3.UP * 1.7, in_room("salt", 35, -57) + Vector3.UP * 0.8, 46, 8.0, in_room("salt", 33, -51) + Vector3.UP * 1.5)
		await say("matthias", "Empty. Straw, and a crust, and little marks on the bars. Days.", "", false)
		await say("matthias", "The cages at the hanged camp stood open. I thought he had eaten what was in them.", "fear", false)
		await say("matthias", "Somebody let them out.", "", false)
		uncine()
		await go("Go deeper", in_room("salt", -6, -74), 5.0)
		mark(4)
	if at(4):
		busy = true
		if inside != "salt":
			await into("salt", -6, -74, PI)
		var c := in_room("salt", -10, -92)
		Sound.music("", 1.0)
		cine()
		stage(c + Vector3(1, 0, 9), PI)
		var a := actor("child_2", c + Vector3(-3.0, 0, -9), 0.4, "crouch")
		var r := _giant("ruprecht", c + Vector3(0, 0, -7), 0.0)
		r.person.hold(Mats.weapon("bell_staff"), "r", 0.0, r.person.skeleton.motion_scale)
		shot(c + Vector3(3.0, 0.7, -1.0), c + Vector3(0, 2.0, -7), 44, 7.0, c + Vector3(1.9, 1.0, -3.0))
		await say("ruprecht", "Forty-one. You did not come when you were counted.", "", false)
		await say("matthias", "Let the girl go.", "anger")
		await say("ruprecht", "She is in the book. I do not write the book. I only fill the sack.")
		await say("matthias", "You serve Krampus.", "anger")
		await say("ruprecht", "I hunt Krampus. He robs us. Every winter I come to the window, and the bed is cold, and there is a birch rod on the pillow.")
		await say("ruprecht", "The master says you will kill him for us. The master says you are very good at doors.")
		a.watch = player
		hud.banner("Knecht Ruprecht", "The Other Servant", 2.8, Look.BLOOD)
		Sound.play("roar", 4.0, 0.75)
		await wait(2.2)
		dismiss("ruprecht")
		uncine()
		fence(c, 19.0, Color(0.6, 0.45, 0.42, 0.10))
		var f := boss("ruprecht_1", c + Vector3(0, 0, -6), "krampus")
		f.arena_r = 15.0
		f.spare = true
		f.phase_changed.connect(func(_n: int) -> void: bark("ruprecht", "Nobody has made me lift both hands since I was a boy."))
		player.lock = f
		objective("Fight Knecht Ruprecht")
		while f.hp > 1.0:
			await Game.tick()
		hud.boss = null
		unfence()
		mark(5)
	if at(5):
		busy = true
		if inside != "salt":
			await into("salt", -8, -84, PI)
		_sweep()
		var c := in_room("salt", -10, -92)
		Sound.music("", 0.6)
		cine()
		stage(c + Vector3(1.0, 0, 4), PI)
		var a := actor("child_2", c + Vector3(-1.2, 0, -5.4), 0.4, "idle")
		var r := _giant("ruprecht", c + Vector3(-0.4, 0, -6.4), 0.0)
		shot(c + Vector3(2.0, 1.3, 1.4), c + Vector3(-0.6, 1.4, -6), 40, 5.0)
		await say("ruprecht", "Enough. Put it down, or I put her in the sack in two pieces.", "", false)
		await say("child_2", "He smells like the cellar.", "fear")
		await say("matthias", "All right. All right. Look. It is on the floor.", "fear")
		await wait(0.6)
		Sound.play("chain", 6.0, 0.7)
		await wait(0.7)
		var k := _giant("krampus", c + Vector3(-9, 0, -11), 0.9)
		k.act("hook")
		Sound.play("roar", 5.0, 0.65)
		player.shake(0.8)
		shot(c + Vector3(1.4, 0.8, -2.0), c + Vector3(-6, 1.9, -9), 48, 4.0)
		await wait(0.9)
		r.person.play("knockdown", 0.1)
		r.rest = "death_1"
		Fx.sparks(player, r.global_position + Vector3.UP * 1.4)
		k.walk(c + Vector3(-2.6, 0, -7.0), 5.0)
		await say("krampus", "Not this one.", "", false)
		await say("ruprecht", "Thief! Thief! I will find where you keep them!", "", false)
		Fx.snow(player, r.global_position + Vector3.UP, 90, 2.4)
		Sound.play("vanish", 3.0)
		dismiss("ruprecht")
		k.look(player.global_position)
		await wait(1.0)
		await say("matthias", "You had her. You could have taken her.", "fear")
		await say("krampus", "I have no more beds.", "grief")
		await say("matthias", "Where is my daughter?", "anger")
		await say("krampus", "Asleep. For as long as you leave the last bell alone.")
		k.walk(c + Vector3(-10, 0, -13), 2.0)
		await wait(2.0)
		face_to("matthias", a.global_position)
		a.walk(player.global_position + Vector3(-0.6, 0, -0.9), 2.2)
		await wait(1.2)
		await say("child_2", "There are two of them. The one with the horns tells you to hush. The other one counts you.")
		await say("matthias", "Hold on to my belt, Anni. Do not let go of my belt.", "warm")
		await fade_out(1.2)
		dismiss("krampus")
		dismiss("child_2")
		mark(6)
	if at(6):
		busy = true
		out_to(g(18.4, 296.4), -2.0, "night")
		_shelter(false)
		player.rest()
		var o := actor("ottilie", g(21.2, 294.4), -0.9, "idle")
		var a := actor("child_2", g(20.0, 295.0), 1.4, "idle")
		var b := actor("benedikt", g(17.0, 293.0), 0.6, "idle")
		cine()
		Sound.music("hope", 1.0)
		await fade_in(1.2)
		await say("ottilie", "You put your hands in the dough and you do not move until Easter, do you hear me? Do you hear me?", "grief")
		await say("child_2", "He had a lot of shoes, Mama.")
		await say("benedikt", "God be thanked. And the creature in black? Is it dead?", "warm")
		await say("matthias", "Krampus drove it off. He saved her, Father. I watched him do it.")
		await say("benedikt", "Two dogs will always fight over a bone.")
		await say("matthias", "He told me to leave the last bell alone.")
		await say("benedikt", "And yet he has your Liesl. He has her tonight, in the ice, and he has told you himself that he will not give her back.", "grief")
		face_to("matthias", b.global_position)
		await say("benedikt", "I am an old man. I can only tell you where the bell is. It is you who must decide whose word to take.", "warm")
		await wait(1.0)
		await say("matthias", "I am going to get my daughter.", "anger")
		uncine()
		o.look(a.global_position)
		dismiss("benedikt")
		Game.add_ore(8)
		Game.state.points += 1
		hud.gain("A skill point", Look.BRASS, "points")


# ---- XIII: The Wild Hunt ----

## Stones on the moor to stand behind, on the way from its edge to the Huntsman's fire.
const STONES := [[431, 327], [444, 332], [447, 349], [463, 351], [469, 368], [485, 373]]
const FIRE := Vector3(500, 0, 402)

func _wild_hunt() -> void:
	people()
	afar("moor", 2, 5)
	var c := out(FIRE.x, FIRE.z)
	if at(0):
		busy = true
		_outside("dread")
		Sound.play("horn", -12.0, 0.9)
		var v := actor("veit", g(8.4, 292.0), 0.8, "lantern")
		await use(v, "Speak with Old Veit", 3.2)
		cine()
		face_to("matthias", v.global_position)
		v.look(player.global_position)
		await say("veit", "You will not get to the fortress tonight. Nobody will. Put your ear to the wind.", "fear")
		Sound.play("wolf", -8.0, 0.8)
		await say("matthias", "Dogs.")
		await say("veit", "It is the longest night of the year, and the Hunt is out on the moor. My grandmother turned the mirrors to the wall for it.")
		await say("matthias", "Let them hunt. I am going up the mountain.", "anger")
		await say("veit", "They ride down whoever is on the road and ought to be in the ground. That used to be nobody. And then I opened your coffin.", "fear")
		await say("matthias", "What do they want with me?")
		await say("veit", "What is owed. Go to them before they come to you. North, past Eisenau, up on the open moor before Windisch. They will not cut down a man who walks up and asks.")
		await say("veit", "When the horn blows, put a stone between you and them. And do not look at their faces. You might know one.", "grief")
		uncine()
		mark(1)
	if at(1):
		busy = false
		_outside("wander")
		lurk(0, ["gravekeeper", "gravekeeper", "runner"])
		lurk(2, ["shield", "marksman", "runner"])
		await go("Ride north to the high moor", out(414, 312), 9.0)
		await clear()
		mark(2)
	if at(2):
		busy = true
		air.set_mood("night", 3.0)
		Sound.music("dread", 1.0)
		_stones()
		var hunt := Hunt.make(self, ["sexton", "soldier", "percht_ringer", "sexton", "soldier"])
		bark("matthias", "No tracks. A hundred horses went by here, and not one of them left a track.")
		objective("Cross the moor to the fire", c)
		hud.goal = c
		var next := 7.0
		var passes := 0
		while player.flat_to_point(c) > 15.0:
			await Game.tick()
			hud.goal = c
			next -= get_physics_process_delta_time()
			if next > 0.0 or not player.alive() or not alive_foes().is_empty() or player.flat_to_point(c) > 125.0:
				continue
			await _horn(hunt)
			next = randf_range(5.0, 7.5)
			passes += 1
			if passes == 1:
				bark("matthias", "I know that coat. He went up my ladder, at Magdeburg.")
			elif passes == 2:
				foe("runner", g(player.global_position.x + 16, player.global_position.z + 12))
				foe("runner", g(player.global_position.x + 18, player.global_position.z + 6))
			elif passes == 3:
				bark("matthias", "Do not look. Do not look. That one is waving.")
		hud.goal = Vector3.INF
		await clear()
		hunt.leave()
		mark(3)
	if at(3):
		busy = true
		air.set_mood("night", 0.0)
		Sound.music("", 1.0)
		_stones()
		_hearth(c)
		cine()
		await fade_out(0.4)
		var hunt := Hunt.make(self, ["sexton", "soldier", "percht_ringer", "sexton", "soldier"])
		hunt.watch(c, 13.0, 2.0, 2.4)
		stage(g(c.x - 2.6, c.z - 5.6), 0.35)
		var h := _huntsman(g(c.x + 0.4, c.z + 2.4), PI + 0.3)
		h.look(player.global_position)
		shot(c + Vector3(-7.5, 1.4, -9.5), c + Vector3(1.0, 1.7, 3.0), 44, 9.0, c + Vector3(-5.2, 1.5, -7.6))
		await fade_in(0.9)
		await say("huntsman", "Rauch, Matthias. Buried in the second week of Advent, 1641. You are seven years late.", "", false)
		await say("matthias", "I was not finished.")
		await say("huntsman", "Nobody is. That is what the horses are for.")
		await say("matthias", "I have a daughter on that mountain. Let me fetch her, and I will ride with you until the sun goes out.", "grief")
		await say("huntsman", "You misunderstand. I cannot take you. A man is dead, or he is not, and you were bought. It offends me.", "anger")
		await say("matthias", "By a bishop. I know.")
		await say("huntsman", "I do not keep his prices. I keep the list. Whoever stands up to me and is not knocked down is alive, and I strike him off. It is an old law, and there is only the one.")
		await say("matthias", "And if I am knocked down?")
		await say("huntsman", "There is a grey mare without a rider. She is very patient.")
		hud.banner("The Huntsman", "Who Keeps the List", 2.8, Look.FROST)
		Sound.play("horn", 0.0)
		await wait(2.2)
		dismiss("huntsman", true)
		uncine()
		hunt.leave()
		mark(4)
	if at(4):
		busy = true
		air.set_mood("night", 0.0)
		_stones()
		_hearth(c)
		var hunt := Hunt.make(self, ["sexton", "soldier", "percht_ringer", "sexton", "soldier"])
		hunt.watch(c, 29.0)
		fence(c, 25.0, Color(0.42, 0.56, 0.80, 0.10))
		var f := boss("huntsman", g(c.x + 1, c.z + 7), "duel")
		f.spare = true
		f.phase_changed.connect(func(n: int) -> void:
			bark("huntsman", "You bleed. Good. The dead do not bleed. Show me more of it." if n == 1 else "Again! Nobody has made me sweat since the old king!"))
		player.lock = f
		objective("Stay on your feet")
		var next := 13.0
		while f.hp > 1.0:
			await Game.tick()
			next -= get_physics_process_delta_time()
			if next <= 0.0 and player.alive() and not hud.in_cinema():
				await _charge(hunt, f)
				next = 17.0 - 4.0 * f.phase
		hud.boss = null
		unfence()
		for o: Foe in alive_foes():
			if o != f:
				o._die(null)
		Sound.music("", 1.0)
		await wait(0.8)
		mark(5)
	if at(5):
		busy = true
		cine()
		await fade_out(0.5)
		_sweep()
		_stones()
		_hearth(c)
		for n: Node in main.get_children():
			if n is Hunt:
				n.queue_free()
		var hunt := Hunt.make(self, ["sexton", "soldier", "percht_ringer", "sexton", "soldier"])
		hunt.watch(c, 13.0, 2.0, 2.4)
		stage(g(c.x - 2.6, c.z - 4.6), 0.35)
		var h := _huntsman(g(c.x - 1.0, c.z - 1.6), PI + 0.4)
		h.look(player.global_position)
		Sound.music("memory", 1.0)
		await fade_in(1.0)
		await say("huntsman", "Enough. Put it down, living man.", "warm")
		await say("huntsman", "That is one name off the list. I have not done that in a hundred years.")
		await say("matthias", "Then I am alive.", "fear")
		await say("huntsman", "For tonight. It is all that anybody gets.")
		await say("huntsman", "There is a thing you should know. Your line was crossed out in his ink. But there is a second hand in the margin. Small, and very neat. Somebody else has been paying.")
		await say("matthias", "Paying for what?", "fear")
		await say("huntsman", "For the girl. One winter. And one winter. And one winter. Seven of them, and then it stops.")
		await say("matthias", "Who?", "anger")
		await say("huntsman", "I hunt the dead, woodcutter. I do not carry their secrets. Ask whoever was in your house.")
		await wait(0.6)
		h.act("talk")
		await say("huntsman", "Take this. When a door has shut behind you, and there are people sitting who ought to be lying down, blow it once. We are owed a great many, out of that abbey.")
		await fade_out(0.8)
		dismiss("huntsman", true)
		hunt.leave()
		uncine()
		await fade_in(1.0)
		Sound.play("horn", -6.0, 0.85)
		Game.set_flag("horn")
		hud.gain("The Huntsman's horn", Look.BRASS, "hunthorn")
		Game.add_ore(6)
		Game.state.points += 1
		hud.gain("A skill point", Look.BRASS, "points")
		player.rest()
		bark("matthias", "Seven winters. Who in my house had seven winters to give?")


## Upright stones, each with a light that somebody has left on its lee side.
func _stones() -> void:
	if main.has_node("stones"):
		return
	var all := Node3D.new()
	all.name = "stones"
	main.add_child(all)
	for i in STONES.size():
		var p := out(STONES[i][0], STONES[i][1])
		var s := Mats.prop("boulder_01", 0.0)
		all.add_child(s)
		var m: MeshInstance3D = s.find_children("*", "MeshInstance3D", true, false)[0]
		var box := m.mesh.get_aabb()
		var tall := 2.7 + 0.25 * sin(i * 2.4)
		s.scale = Vector3(1.7 / box.size.x, tall / box.size.y, 1.15 / box.size.z)
		s.rotation = Vector3(0.05 * sin(i * 3.1), 0.55 + 0.3 * sin(i * 1.7), 0.07 * cos(i * 2.3))
		s.global_position = p + Vector3.DOWN * (box.position.y * s.scale.y + 0.45)
		m.material_override = Mats.surface("rock", 0.45)
		Mats.solid(m)
		Fire.make(all, g(p.x + 0.75, p.z + 0.95) + Vector3.UP * 0.05, 0.13, 1.3, 6.0)


func _hearth(c: Vector3) -> void:
	if not main.has_node("hearth"):
		var f := Fire.make(main, c, 0.7, 0.45, 15.0, true, true, Color("7ea6ff"))
		f.name = "hearth"


func _huntsman(p: Vector3, face: float) -> Actor:
	var h := actor("huntsman", p, face, "stance")
	h.person.hold(Mats.weapon("boar_spear"), "r", 0.0, h.person.skeleton.motion_scale)
	return h


## The horn, time to find a stone, and then they come over the moor.
func _horn(hunt: Hunt) -> void:
	var dir := Vector3(0.62, 0, 0.78)
	var near := Vector3.INF
	for s: Array in STONES:
		var q := out(s[0], s[1])
		if near == Vector3.INF or player.flat_to_point(q) < player.flat_to_point(near):
			near = q
	var lee := near + dir * 1.9
	Sound.play("horn", 4.0)
	air.set_mood("blizzard", 3.5)
	hud.banner("The horn", "Get behind a stone", 2.4, Look.FROST)
	var t := 0.0
	while t < 3.0:
		await Game.tick()
		t += get_physics_process_delta_time()
		hud.goal = g(lee.x, lee.z)
	var sheltered := func() -> bool:
		for s: Array in STONES:
			var off := player.global_position - Vector3(s[0] + _off.x, player.global_position.y, s[1] + _off.y)
			if off.length() < 3.4 and off.dot(dir) > 0.0:
				return true
		return false
	await hunt.ride(player.global_position, dir, range(hunt.riders.size()), 3.4, sheltered, 46.0)
	air.set_mood("night", 5.0)


## Three of the onlookers ride through the ring, where the player stands when the ground begins to burn.
func _charge(hunt: Hunt, f: Foe) -> void:
	var p := player.global_position
	var a := randf() * TAU
	var dir := Vector3(sin(a), 0, cos(a))
	Sound.play("horn", 1.0, 1.1)
	bark("huntsman", "Ride!")
	for k in range(-3, 4):
		var q := p + dir * k * 4.2
		Fx.warn(player, g(q.x, q.z), 2.0, 2.1, Color(0.35, 0.6, 1.0))
	await get_tree().create_timer(0.3, false).timeout
	await hunt.ride(p, dir, [0, 1, 2], 1.5, func() -> bool: return not player.alive() or f.hp <= 1.0, 34.0, 30.0)


# ---- XVI: What Liesl Saw ----

func _liesl() -> void:
	Game.set_flag("no_rest")
	busy = true
	var from := g(-7, 456)
	var to := g(-6, 396)
	if at(0):
		await fade_out(0.1)
		_sweep()
		for who: String in cast.keys():
			dismiss(who, true)
		player.become("liesl")
		player.rest()
		out_to(g(33, 562), PI + 0.35, "night")
		Sound.music("grief", 1.0)
		var man := actor("matthias", g(39, 580), PI, "knockdown")
		_lie("matthias")
		var k := _giant("krampus", g(30.6, 561), 1.4)
		cine()
		shot(g(41.4, 583.4) + Vector3.UP * 0.5, g(34, 566) + Vector3.UP * 0.9, 44, 9.0, g(40.6, 583.0) + Vector3.UP * 0.7)
		await fade_in(1.8)
		await say("liesl", "Papa only knows this part from the outside. So I am going to tell it.", "", false)
		await say("liesl", "Is he dead?", "fear")
		await say("krampus", "No. I hit him as softly as I know how. He will have a headache, and he will have an axe.")
		await say("liesl", "Then he will come and get me.")
		await say("krampus", "They all come.", "grief")
		uncine()
		await _beside(k, [g(28, 539), g(20, 517), g(12, 497), g(2, 474), g(-6, 458)], [
			["liesl", "Are you going to eat me?"], ["krampus", "No."], ["liesl", "Do you eat anybody?"], ["krampus", "Turnips. I am not a good cook."],
			["liesl", "What is the chain for?"], ["krampus", "So that I do not forget whose I am. Do not hold it. It bites."],
			["krampus", "There is a book, and your name is in it. An old man comes at Christmas for whoever is in the book. I come first. That is all I do."],
			["liesl", "You could just tell people."], ["krampus", "I told forty fathers. They hear a door break, and they see horns."]])
		dismiss("matthias", true)
		mark(1)
	if at(1):
		player.become("liesl")
		await fade_out(0.4)
		_sweep()
		out_to(from, PI, "night")
		Sound.music("dread", 1.0)
		var k := _giant("krampus", from + Vector3(-1.5, 0, 0.4), PI)
		var r := _giant("ruprecht", g(-15.5, 429), 1.6)
		# He has stuck a torch in the snow, so that he sees whoever comes, and whoever comes sees him
		var light := Node3D.new()
		main.add_child(light)
		Valley.torch(light, g(-14.4, 431.2), 1.9, 0.3, 3.2, 14.0, true)
		r.person.hold(Mats.weapon("bell_staff"), "r", 0.0, r.person.skeleton.motion_scale)
		# A little moon between the trees, or the horned one is only a pair of eyes
		var moon := SpotLight3D.new()
		moon.light_color = Color(0.62, 0.74, 1.0)
		moon.light_energy = 7.0
		moon.spot_range = 5.0
		moon.spot_angle = 24.0
		moon.light_specular = 0.3
		light.add_child(moon)
		moon.look_at_from_position(from + Vector3(0.4, 2.7, -1.2), k.global_position + Vector3.UP * 1.95)
		cine()
		shot(from + Vector3(1.6, 1.2, 2.2), g(-14.5, 431) + Vector3.UP * 1.5, 38, 8.0, from + Vector3(1.2, 1.1, 1.4))
		await fade_in(0.8)
		await say("krampus", "Down. That is the other one.", "", false)
		await say("liesl", "What is in his sack?", "fear")
		await say("krampus", "Nobody, yet. He counts, and while he counts, he does not look. Go when he is counting. When he stops, be a tree.")
		await say("liesl", "Where will you be?", "fear")
		await say("krampus", "On the other side of the hill, making a great deal of noise.")
		uncine()
		k.walk(g(-40, 470), 3.4)
		_drop_later("krampus")
		await _statues(from, to, r)
		light.queue_free()
		dismiss("ruprecht")
		mark(2)
	if at(2):
		player.become("liesl")
		await fade_out(0.5)
		_sweep()
		out_to(g(-15.5, 399.4), 0.9, "forest")
		Sound.music("grief", 1.0)
		var k := _giant("krampus", g(-17.2, 398), 0.9)
		var man := actor("matthias", g(-9.6, 420), PI, "idle")
		man.person.hold(Mats.weapon("axe_1"), "r", 0.2, man.person.skeleton.motion_scale)
		man.walk(g(-6, 399), 1.5)
		cine()
		shot(g(-12.6, 397.5) + Vector3.UP * 1.5, g(-9, 414) + Vector3.UP * 1.1, 34, 10.0, g(-12.4, 397.9) + Vector3.UP * 1.45)
		await fade_in(1.0)
		await say("liesl", "That is Papa! Papa is up!", "warm", false)
		await say("krampus", "Quietly. If he hears you, the other one hears him.", "", false)
		await say("liesl", "He forgot his scarf.", "grief")
		await say("krampus", "Then we shall have to be quick, and let him be angry. An angry man keeps warm.")
		await fade_out(1.2)
		dismiss("matthias", true)
		dismiss("krampus", true)
		await into("lair", 0, -96, PI)
		Sound.music("hope", 1.0)
		actor("child_3", in_room("lair", 1.9, -103.0), -2.4, "sit")
		actor("child_1", in_room("lair", -1.6, -104.2), 1.0, "sit")
		k = _giant("krampus", in_room("lair", 0.6, -107.4), 0.0)
		uncine()
		await fade_in(1.6)
		bark("liesl", "There were eight beds, and seven of them were somebody's.")
		await use(cast.child_3, "Sit down by the fire", 2.6)
		cine()
		face_to("liesl", cast.child_3.global_position)
		await say("child_3", "I am Leni. That is Emil. The soup is horrible, and you have to say that it is nice.")
		await say("child_1", "Mine has a whole carrot in it.", "warm")
		await say("liesl", "It is very nice, thank you.")
		await say("krampus", "It is not. But thank you.", "warm")
		await say("child_3", "He tried to do my hair once. He was so frightened of breaking me that he cried.", "warm")
		uncine()
		await use(in_room("lair", -4.6, -107.4), "Look at the horses on the wall", 2.6)
		cine()
		shot(in_room("lair", -2.2, -104.6) + Vector3.UP * 1.3, in_room("lair", -5.6, -111) + Vector3.UP * 1.7, 48, 12.0, in_room("lair", -3.4, -106) + Vector3.UP * 1.4)
		await say("liesl", "Who made all these?", "", false)
		await say("krampus", "I did. My boy likes horses.", "", false)
		await say("liesl", "Where is he?")
		await say("krampus", "I am still looking.", "grief")
		await say("liesl", "How long have you been looking?")
		await say("krampus", "What year is it?")
		uncine()
		await use(in_room("lair", -5.6, -107.9), "Fold the blanket", 2.8)
		cine()
		player.person.play("pickup", 0.2)
		await say("liesl", "Papa says that a folded blanket means you are coming back.", "", false)
		await say("liesl", "So I folded it very well.", "grief", false)
		await fade_out(1.4)
		uncine()
		mark(3)
	if at(3):
		player.become("liesl")
		await fade_out(0.1)
		if inside != "lair":
			await into("lair", 0.4, -102.4, 0.0)
		else:
			stage(in_room("lair", 0.4, -102.4), 0.0)
		Sound.music("grief", 1.0)
		actor("child_3", in_room("lair", 2.6, -104.6), -0.6, "sit")
		actor("child_1", in_room("lair", -1.9, -105.0), 0.5, "crouch")
		var k := _giant("krampus", in_room("lair", 0.2, -92), PI)
		k.walk(in_room("lair", 0.2, -99.6), 1.3)
		cine()
		shot(in_room("lair", 2.6, -105.4) + Vector3.UP * 1.3, in_room("lair", 0.2, -98) + Vector3.UP * 1.5, 44, 9.0, in_room("lair", 2.2, -104.8) + Vector3.UP * 1.25)
		await fade_in(1.4)
		await say("krampus", "Child. He has rung the last bell, and the mountain has come down on him.", "grief", false)
		await say("liesl", "Then dig him out!", "fear")
		await say("krampus", "He is on his way here to kill me.")
		await say("liesl", "I know. Dig him out anyway.")
		await wait(1.4)
		await say("krampus", "Yes.", "grief")
		await say("liesl", "And give him my horse. He made it. Then he will know that you are nice.")
		await say("krampus", "He will think that I took it out of your hand.")
		await say("liesl", "Then he is being silly. Give it to him anyway.")
		await fade_out(1.2)
		Sound.play("rock", -6.0, 0.6)
		await wait(1.6)
		k.put(in_room("lair", 0.2, -99.8), PI, "boss_idle")
		shot(in_room("lair", -1.6, -103.6) + Vector3.UP * 1.0, _head("krampus"), 42, 9.0, in_room("lair", -1.3, -103.2) + Vector3.UP * 1.0)
		await fade_in(1.0)
		await say("krampus", "He is at the door. Behind the beds, all of you, and whatever you hear, stay there.", "", false)
		await say("liesl", "You promised you would tell him.", "fear")
		await say("krampus", "I will say it as well as I can. I have not had much practice at being listened to.")
		k.walk(in_room("lair", 0, -74), 1.5)
		shot(player.global_position + Vector3(0.7, 1.15, -1.5), in_room("lair", 0, -90) + Vector3.UP * 1.7, 40, 8.0, player.global_position + Vector3(0.6, 1.15, -1.1))
		await wait(2.6)
		await say("liesl", "I counted to a hundred. Then it was very loud.", "", false)
		await fade_out(1.0)
		Sound.play("roar", -4.0, 0.7)
		await wait(1.6)
		Sound.play("break", -2.0, 0.7)
		await say("liesl", "And then I stopped counting, and I ran.", "grief", false)
		await wait(0.8)
		for who: String in ["krampus", "child_1", "child_3"]:
			dismiss(who, true)
		player.become("matthias")
		uncine()


## Goes a way together with somebody who waits for slow legs. What there is to say is shared out along it.
func _beside(a: Actor, way: Array, lines: Array) -> void:
	objective("Walk with him")
	var said := 0
	for i in way.size():
		a.walk(way[i], 2.0)
		for n in range(said, roundi(lines.size() * (i + 1.0) / way.size())):
			bark(lines[n][0], lines[n][1])
			said = n + 1
		while a.flat_to_point(way[i]) > 1.0:
			await Game.tick()
			hud.goal = a.global_position
			var far := player.flat_to(a)
			if far > 11.0 and a._goal != Vector3.INF:
				a.walk(a.global_position, 2.0)
				a.look(player.global_position)
			elif far < 7.0 and a._goal == Vector3.INF:
				a.walk(way[i], 2.0)
	while _barking and not fast:
		await Game.tick()
	hud.goal = Vector3.INF


## Past somebody who counts with his eyes shut. Whoever still moves when he looks up has to begin again.
func _statues(from: Vector3, to: Vector3, him: Actor) -> void:
	objective("Move while he counts. Be still when he looks", to)
	quiet = true
	hud.doubt = 0.0
	var away := him.facing + PI
	var n := 0
	while player.flat_to_point(to) > 5.0:
		still = false
		him.facing = away
		him.person.loop("boss_idle", 0.3)
		match n % 4:
			0: bark("ruprecht", "One. Two. Three. Four.")
			1: bark("ruprecht", "Five. Six. Seven. Eight.")
			2: bark("ruprecht", "Nine. Ten. That is not all of them.")
			3: bark("ruprecht", "I will begin again. One. Two.")
		n += 1
		var t := randf_range(3.4, 4.8)
		while t > 0.0 and player.flat_to_point(to) > 5.0:
			await Game.tick()
			t -= get_physics_process_delta_time()
			hud.goal = to
			hud.doubt = maxf(hud.doubt - get_physics_process_delta_time() * 0.05, 0.0)
		if player.flat_to_point(to) <= 5.0:
			break
		still = true
		Sound.play("tell", 2.0, 0.7)
		hud.banner("Be still", "", 1.0, Look.BLOOD)
		him.look(player.global_position)
		t = randf_range(2.2, 3.2)
		var grace := 0.55
		while t > 0.0 and hud.doubt < 1.0:
			await Game.tick()
			var dt := get_physics_process_delta_time()
			t -= dt
			grace -= dt
			him.look(player.global_position)
			if grace < 0.0 and Vector2(player.velocity.x, player.velocity.z).length() > 0.5:
				hud.doubt += dt * 1.5
		if hud.doubt >= 1.0:
			player.shake(0.8)
			Sound.play("roar", 0.0, 0.8)
			bark("ruprecht", "There is one. Into the sack.")
			await fade_out(0.5)
			await wait(1.2)
			hud.doubt = 0.0
			stage(from, PI)
			await fade_in(0.8)
	still = false
	quiet = false
	hud.doubt = -1.0


# ---- XVII: The Back Stair ----

func _back_stair() -> void:
	Game.set_flag("no_rest")
	var bell := g(214, -384)
	if at(0):
		busy = true
		player.rest()
		if inside != "lair":
			await into("lair", 0, -56, PI)
		else:
			stage(in_room("lair", 0, -58), PI)
		Sound.music("grief", 0.5)
		fade_in(1.4)
		bark("matthias", "He is dead. He held that door for two hundred years, and I was the one who opened it.")
		await go("Find the children's way out", in_room("lair", 0, -98), 5.0)
		await use(in_room("lair", 0, -105), "Look at the beds", 4.0)
		cine()
		shot(in_room("lair", -1.2, -98.6) + Vector3.UP * 1.9, in_room("lair", -7.2, -106) + Vector3.UP * 0.7, 52, 16.0, in_room("lair", -3.0, -101.5) + Vector3.UP * 1.5, in_room("lair", -6.6, -109) + Vector3.UP * 1.1)
		await say("matthias", "Eight beds. Seven, and one with the blanket folded.", "grief", false)
		await say("matthias", "He has carved a row of horses along the wall. They get better as they go. Two hundred years of horses.", "grief", false)
		Sound.play("bells_far", 0.0)
		await say("ruprecht", "One. Two. Three. Come out. It is only me.", "", false)
		await say("matthias", "He is already on the stair. He is counting them.", "fear", false)
		uncine()
		Sound.music("battle", 0.4)
		player.shake(0.7)
		Sound.play("rock", 3.0, 0.7)
		await fight([["runner", in_room("lair", 0, -92)], ["runner", in_room("lair", 1, -88)], ["reaver", in_room("lair", 0, -86)]])
		await use(in_room("lair", 0, -109), "Climb the back stair", 3.6)
		await fade_out(0.6)
		mark(1)
	if at(1):
		busy = true
		if inside != "" or player.global_position.distance_to(g(30, -548)) > 40.0:
			out_to(g(34, -546), 2.2, "blizzard")
		air.set_mood("blizzard", 0.0)
		Sound.music("climb", 1.0)
		fade_in(1.0)
		bark("matthias", "Small feet. Running. Seven of them, and holding hands.")
		_trap(g(70, -510), [["runner", 84, -500], ["runner", 90, -506], ["marksman", 100, -494]], 24.0)
		_trap(g(140, -456), [["shield", 154, -446], ["reaver", 158, -438], ["reaver", 150, -436], ["ringer", 166, -430]], 26.0)
		await go("Follow the children down the mountain", bell, 13.0)
		await clear()
		mark(2)
	if at(2):
		busy = true
		air.set_mood("blizzard", 0.0)
		player.rest()
		Sound.music("siege", 0.6)
		var kids := [["child_3", 1.6, 1.8], ["child_1", -1.6, 1.9], ["kid_1", 0.2, 2.6], ["kid_2", -2.6, 0.2], ["kid_3", 2.6, 0.0], ["kid_4", -1.2, -2.2], ["kid_5", 1.4, -2.1]]
		for i in kids.size():
			var q := g(bell.x + kids[i][1], bell.z + kids[i][2])
			actor(kids[i][0], q, atan2(-kids[i][1], -kids[i][2]), "crouch", ["child_3", "child_1", "child_1", "child_3", "child_2", "child_1", "child_3"][i])
		cine()
		stage(g(bell.x + 0.4, bell.z + 5.0), PI)
		var l := cast.child_3 as Actor
		l.rest = "idle"
		l.look(player.global_position)
		l.person.loop("idle", 0.4)
		await wait(0.7)
		await say("child_3", "Stay back! I have a stone! I have two stones!", "anger")
		await say("matthias", "I am Liesl's father.")
		await say("child_3", "Liesl's father killed the horned man.", "anger")
		await say("matthias", "Yes.", "grief")
		await say("child_1", "Leni, he came back for us, though.")
		await say("child_3", "The black one is in the trees. He has been counting for an hour. He likes it when we hear.", "fear")
		await say("matthias", "Then let him hear this. Get close to the bell. Whatever happens, keep it ringing.", "anger")
		uncine()
		objective("Keep them away from the children")
		fence(bell, 24.0)
		Sound.play("toll", 0.0, 1.2)
		await fight(around(bell, ["runner", "runner", "reaver", "runner"], 18, 0.0, TAU))
		bark("child_1", "There is one behind the wall! Behind the wall!")
		await fight(around(bell, ["shield", "reaver", "marksman", "runner"], 18, 1.5, TAU))
		Sound.play("toll", 0.0, 1.2)
		bark("child_3", "My arms hurt. I am not stopping. My arms hurt.")
		await fight(around(bell, ["brute", "runner", "runner", "ringer"], 18, 3.0, TAU))
		bark("ruprecht", "Seven. All seven. Thank you, forty-one. You have gathered them for me.")
		await fight(around(bell, ["brute", "reaver", "shield", "runner"], 18, 4.5, TAU))
		unfence()
		mark(3)
	if at(3):
		busy = true
		_sweep()
		unfence()
		air.set_mood("blizzard", 0.0)
		player.rest()
		Sound.music("", 0.4)
		cine()
		for who: String in ["child_1", "kid_1", "kid_2", "kid_3", "kid_4", "kid_5"]:
			dismiss(who)
		var l := actor("child_3", g(210, -372), 0.6, "idle")
		stage(g(211.6, -374.6), PI)
		var r := _giant("ruprecht", g(216, -392), 0.0)
		r.walk(g(214, -384), 1.0)
		shot(g(208.6, -370.4) + Vector3.UP * 1.2, g(214, -388) + Vector3.UP * 1.8, 42, 6.0, g(209, -371) + Vector3.UP * 1.3)
		await say("ruprecht", "Send the little ones ahead, if you like. I know where they live.", "", false)
		await say("child_3", "The others are on the lake road. I know the short way. Can you run?")
		await say("matthias", "Not well.", "warm")
		await say("child_3", "You had better learn.", "fear")
		uncine()
		dismiss("ruprecht", true)
		hud.banner("Run", "", 1.6, Look.BLOOD)
		Sound.play("roar", 5.0, 0.8)
		Sound.music("chase", 0.2)
		objective("Follow Leni. Do not lose her")
		stage(g(208, -372), atan2(-88, 72))
		l.global_position = g(202, -366)
		await chase([[212, -376], [170, -340], [120, -300], [98, -240], [66, -156]], "ruprecht", 17.0, "child_3")
		await fade_out(0.5)
		mark(4)
	if at(4):
		busy = true
		_sweep()
		air.set_mood("lake", 0.0)
		player.rest()
		Sound.music("", 0.4)
		var c := Vector3(208, 0.03, 40)
		cine()
		stage(c + Vector3(0, 0, 7), PI)
		var l := actor("child_3", c + Vector3(1.4, 0, 8.6), PI, "idle")
		var r := _giant("ruprecht", c + Vector3(0, 0, -10), 0.0)
		r.person.hold(Mats.weapon("bell_staff"), "r", 0.0, r.person.skeleton.motion_scale)
		r.walk(c + Vector3(0, 0, -5), 1.2)
		fade_in(0.8)
		await say("child_3", "It is only ice from here. There is nowhere to hide.", "fear")
		await say("matthias", "Good.", "anger")
		await say("matthias", "Go and stand behind the reeds, Leni, and put your hands over your ears.")
		l.walk(c + Vector3(-24, 0, 16), 3.4)
		await say("ruprecht", "I have never lost a child. Not one, in two hundred years. He has been so good to me. I will not begin tonight.")
		hud.banner("Knecht Ruprecht", "Who Fills the Sack", 2.8, Look.BLOOD)
		Sound.play("roar", 5.0, 0.7)
		await wait(2.0)
		dismiss("ruprecht")
		uncine()
		fence(c, 26.0)
		var f := boss("ruprecht", c + Vector3(0, 0, -7), "krampus")
		f.spare = true
		f.phase_changed.connect(func(n: int) -> void:
			if n == 1:
				bark("ruprecht", "He gave me bread! He gave me a name! What did you ever give yours?")
			else:
				bark("ruprecht", "Why do I know that chain? You smell of his chain!"))
		player.lock = f
		objective("Kill Knecht Ruprecht")
		while f.hp > 1.0:
			await Game.tick()
		hud.boss = null
		unfence()
		Sound.music("", 1.0)
		await wait(1.0)
		mark(5)
	if at(5):
		busy = true
		air.set_mood("lake", 0.0)
		var c := Vector3(208, 0.03, 40)
		await fade_out(0.6)
		_sweep()
		cine()
		stage(c + Vector3(1.5, 0, 0.5), -2.2)
		var j := actor("jost", c, 0.4, "idle")
		j.person.scale = Vector3.ONE * 1.04
		_lie("jost")
		Sound.music("grief", 1.0)
		shot(c + Vector3(-2.2, 1.6, 1.5), c + Vector3(0.2, 0.5, -0.6), 42, 8.0, c + Vector3(-1.6, 1.4, 1.0))
		await fade_in(1.2)
		await say("matthias", "Iron. There was a man in there. He has gone grey underneath it.", "", false)
		await say("jost", "It is very bright. Is it always this bright?", "", false)
		await say("matthias", "How long have you worn that?")
		await say("jost", "The master put it on me when I was small, so that I should not be sad. I grew. He had it let out.")
		await say("jost", "What is that? In your belt?")
		await say("matthias", "A wooden horse. It was my daughter's.")
		await say("jost", "I had a horse like that. No. I had a real one. She was grey. My father let me hold the reins.", "warm")
		await wait(1.0)
		await say("matthias", "What was your father?", "fear")
		await say("jost", "A carter. He came up the mountain after me. The master said he had been eaten.")
		await say("matthias", "What is your name? Not the one he gave you.", "fear")
		await say("jost", "It has been such a long time since anybody asked.", "grief")
		await say("jost", "Jost.", "grief")
		await wait(1.6)
		await say("matthias", "They fought every winter. Two hundred years. Through those masks. Neither of them knew.", "grief", false)
		await say("jost", "Did he look for me?")
		await say("matthias", "He never stopped. He learned the way to every window in this valley, looking for you. He liked it that you liked the horses.", "grief")
		await say("jost", "Oh. That is good. That is good.", "warm")
		shot(c + Vector3(-0.4, 2.6, -0.2), c + Vector3(-0.4, 0.2, -1.0), 44, 7.0, c + Vector3(-0.4, 5.0, -0.2))
		await wait(3.0)
		await say("matthias", "I am going to kill a saint.", "anger", false)
		await fade_out(1.4)
		dismiss("jost")
		uncine()
		Game.add_ore(8)
		Game.state.points += 2


# ---- XIX: What Agnes Paid ----

func _agnes() -> void:
	people()
	var home := Valley.HOME
	var yard := g(38, 572)
	if at(0):
		busy = true
		_outside("grief")
		_burn()
		var h := actor("hanne", g(2.0, 316.0), PI, "idle")
		await use(h, "Speak with Hanne", 3.2)
		cine()
		face_to("matthias", h.global_position)
		h.look(player.global_position)
		await say("hanne", "Before you go up there. I swore to her I would wait until you asked. And you are never going to ask, are you?")
		await say("matthias", "Ask what?")
		await say("hanne", "What Agnes died of.")
		await say("matthias", "The fever. This autumn. I held the cup.", "grief")
		await say("hanne", "She was thirty-six, Matthias. I washed her. I have laid out women of eighty with better bones.", "grief")
		await say("matthias", "I saw it. I thought it was grief. I thought it was me.", "grief")
		await say("hanne", "There is a loose stone by the stove in your house. She said, when he asks, tell him to light the candles.")
		await say("matthias", "Seven of them.", "fear")
		await say("hanne", "Who told you that?", "fear")
		await say("matthias", "A man with a list.")
		uncine()
		mark(1)
	if at(1):
		busy = false
		_outside("wander")
		_burn()
		_trap(g(-8, 430), [["runner", -14, 452], ["reaver", -6, 456], ["runner", 0, 454]])
		_trap(g(20, 515), [["gravekeeper", 26, 536], ["marksman", 32, 542], ["gravekeeper", 20, 538]])
		ambush(yard, 40, func() -> void: bark("matthias", "There is a light in my window. I did not leave a light."))
		await go("Go home", Vector3(home.x, home.y, home.z - 1.0), 2.6)
		await clear()
		mark(2)
	if at(2):
		busy = true
		air.set_mood("night", 2.0)
		Sound.music("memory", 1.5)
		await use(home + Vector3(0.7, 0, 1.0), "Lift the loose stone", 2.4)
		cine()
		stage(home + Vector3(1.3, 0, -0.2), PI / 2)
		await say("matthias", "Seven candle ends, tied up in her ribbon. A winter scratched into every one.", "grief")
		await say("matthias", "Sixteen forty-seven, on the last. That is her hand. She always crossed her sevens.", "grief")
		uncine()
		await _winter(0, "Light the candle of 1641", "agnes", [
			["stranger", "Good evening, my daughter. I believe you have something of mine. It greeted him at the door."],
			["agnes", "She is eleven weeks old."],
			["stranger", "They were all eleven weeks old, once."],
			["agnes", "Then take it from me. Whatever she was going to be worth to you, take it from me."],
			["stranger", "One winter, for one winter. It costs seven of yours to make one of hers. We shall see how long you can afford her."]])
		await _winter(3, "Light the candle of 1644", "agnes", [
			["agnes", "You are early."],
			["stranger", "You look tired, my child. Does he not ask?"],
			["agnes", "He asked me why my hair was turning. I told him it runs in the family."],
			["stranger", "You might tell him the truth. He would come to me with an axe, and I should be rid of you both."],
			["agnes", "That is why I do not tell him."]])
		await _winter(6, "Light the candle of 1647", "agnes_late", [
			["agnes", "This is the last one I have. I have counted. I shall be gone before the next snow."],
			["stranger", "And then?"],
			["agnes", "And then it is his turn. He opens doors. You would not know about that. You only ever knock."]])
		cine()
		await say("matthias", "There is writing on the ribbon.", "", false)
		await say("agnes", "Matthias. If you have lit all seven then you are angry, and you will want to be angry with yourself. Do not waste the evening.", "", false)
		await say("agnes", "She likes her apple cut in quarters. The shutter sticks. And he is afraid of names. I said hers to him once, all of it, and he stepped back from the door.", "", false)
		await say("agnes", "You never asked me why I stayed. I was waiting for you to ask, so that I could tell you it was not pity.", "", false)
		await wait(1.2)
		await say("matthias", "Agnes.", "grief")
		Sound.play("toll", 0.0, 0.7)
		await wait(1.4)
		await say("matthias", "This is the eighth winter. Nobody has paid for the eighth.", "fear")
		uncine()
		mark(3)
	if at(3):
		busy = true
		air.set_mood("dread", 2.0)
		Sound.music("siege", 0.6)
		_winters()
		await go("Go out and meet them", yard, 9.0)
		bark("matthias", "Not this house. Not tonight.")
		await fight(around(yard, ["runner", "runner", "reaver", "gravekeeper"], 16, PI, 3.0))
		await fight(around(yard, ["shield", "marksman", "gravekeeper", "runner", "runner"], 17, PI, 3.0))
		mark(4)
	if at(4):
		busy = true
		_sweep()
		_winters()
		air.set_mood("dread", 0.0)
		Sound.music("", 0.5)
		cine()
		await fade_out(0.4)
		stage(yard + Vector3(0, 0, 4), PI)
		var b := _giant("voss_masked", g(yard.x, yard.z - 7), 0.0)
		b.person.hold(Mats.weapon("crozier"), "r", 0.0, b.person.skeleton.motion_scale)
		cast["voss"] = b
		b.walk(g(yard.x, yard.z - 3.6), 1.1)
		shot(yard + Vector3(3.4, 0.9, 2.2), yard + Vector3(0, 1.8, -5), 46, 8.0, yard + Vector3(2.2, 1.1, 0.8))
		await fade_in(0.8)
		await say("voss", "Rauch, Liesl. Seven winters paid. One outstanding.", "", false)
		await say("matthias", "Voss. I watched Reiss shoot you.", "fear")
		await say("voss", "The dead are so much more careful with figures. He gave me a face, and my desk back.")
		await say("matthias", "You knew. You wrote it down, every year. You sat behind her in church and watched her go grey.", "anger")
		await say("voss", "Such neat handwriting. I always admired it.")
		hud.banner("Aldric Voss", "Who Kept the Book", 2.8, Look.BLOOD)
		Sound.play("roar", 3.0, 1.1)
		await wait(2.2)
		cast.erase("voss")
		b.queue_free()
		uncine()
		mark(5)
	if at(5):
		busy = true
		_sweep()
		_winters()
		air.set_mood("dread", 0.0)
		fence(yard, 22.0, Color(0.5, 0.35, 0.30, 0.12))
		var f := boss("voss_masked", g(yard.x, yard.z - 6), "krampus")
		f.arena_r = 20.0
		f.phase_changed.connect(func(n: int) -> void:
			bark("voss", "Do you know what a hungry village sounds like? It does not sound like anything!" if n == 1 else "Somebody had to add it up! Somebody had to!"))
		player.lock = f
		objective("Close the account")
		await beat(f)
		mark(6)
	if at(6):
		busy = true
		cine()
		await fade_out(0.6)
		_sweep()
		_winters()
		air.set_mood("night", 0.0)
		stage(g(yard.x + 1.0, yard.z), PI)
		dismiss("voss", true)
		var v := actor("voss", g(yard.x + 0.2, yard.z - 1.6), 0.2, "idle")
		_lie("voss")
		Sound.music("grief", 1.0)
		await fade_in(1.0)
		await say("voss", "Is it still winter?", "fear")
		await say("matthias", "Yes.")
		await say("voss", "She asked me to write the child last. Every year, last on the page, so that he would be tired by then. I did do that. Put down that I did that.", "grief")
		await say("matthias", "I will remember it.")
		await wait(1.4)
		await fade_out(0.9)
		dismiss("voss", true)
		stage(home + Vector3(1.6, 0, -0.6), PI / 2)
		player.rest()
		await fade_in(1.2)
		await say("matthias", "I opened one door in my life, and you were behind it. And then you stood in ours, for seven years, and never said.", "grief")
		await say("matthias", "I am going to get her, Agnes. I will cut the apple.", "warm")
		await fade_out(1.0)
		uncine()
		Game.set_flag("candles")
		hud.gain("Seven candle ends", Look.BRASS, "candles")
		Game.add_ore(6)
		Game.state.points += 1
		hud.gain("A skill point", Look.BRASS, "points")
		stage(g(-2.0, 276.0), PI)


## The seven candles on the table, lit up to a certain winter.
func _winters(upto := 7) -> void:
	if not main.has_node("winters"):
		var n := Node3D.new()
		n.name = "winters"
		main.add_child(n)
	var all := main.get_node("winters")
	while all.get_child_count() < upto:
		var i := all.get_child_count()
		var at_ := Valley.HOME + Vector3(2.86 + 0.07 * (i % 2), 0, -0.98 + i * 0.27)
		var hit := main.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at_ + Vector3.UP * 1.6, at_, 1))
		var top: float = hit.position.y if not hit.is_empty() else at_.y + 0.78
		var c := MeshInstance3D.new()
		var m := CylinderMesh.new()
		m.top_radius = 0.016
		m.bottom_radius = 0.019
		m.height = 0.13 - 0.012 * ((i * 5) % 7)
		c.mesh = m
		c.material_override = Mats.surface("wax", 0.0)
		all.add_child(c)
		c.global_position = Vector3(at_.x, top + m.height * 0.5, at_.z)
		var f := Fire.make(c, Vector3.ZERO, 0.045, 0.45, 4.0)
		f.position = Vector3(0, m.height * 0.5, 0)


## One of her winters, seen by its candle: she stands at the table, and he at the door.
func _winter(i: int, words: String, body: String, lines: Array) -> void:
	_winters(i)
	var home := Valley.HOME
	await use(home + Vector3(2.0, 0, -0.3), words, 2.2)
	cine()
	await fade_out(0.5)
	_winters(i + 1)
	Sound.play("ignite", -12.0, 1.6)
	stage(home + Vector3(-2.4, 0, 0.9), 0.7)
	player.person.visible = false
	dismiss("agnes", true)
	var a := actor("agnes", home + Vector3(1.5, 0, -0.3), PI + 0.5, "idle", body)
	var s := actor("stranger", home + Vector3(0.0, 0, -2.6), 0.6, "idle", "benedikt")
	a.watch = s
	s.watch = a
	shot(home + Vector3(3.7, 1.75, 1.3), home + Vector3(0.6, 1.2, -1.9), 50, 9.0, home + Vector3(3.2, 1.65, 0.9))
	hud.banner(["1641", "", "", "1644", "", "", "1647"][i], "", 2.2, Look.BRASS)
	await fade_in(0.8)
	await wait(1.0)
	for l: Array in lines:
		await say(l[0], l[1])
	await wait(0.5)
	await fade_out(0.6)
	dismiss("agnes", true)
	dismiss("stranger", true)
	player.person.visible = true
	stage(home + Vector3(1.2, 0, -0.5), PI / 2)
	uncine()
	await fade_in(0.6)


# ---- XX: What Lies Under ----

func _crypt() -> void:
	people()
	if at(0):
		busy = true
		_outside("dread")
		_burn()
		var door := g(-4.6, 262)
		var v := actor("veit", door + Vector3(0.6, 0, 1.6), 0.1, "lantern")
		await use(v, "Speak with Old Veit", 3.2)
		cine()
		face_to("matthias", v.global_position)
		v.look(player.global_position)
		await say("veit", "You cannot kill him. I have been thinking about it. Reiss shot him once, drunk, for a wager. He laughed, and gave him the ball back.")
		await say("matthias", "Everything dies.")
		await say("veit", "Everything that is all in one place dies. Seventy years I have swept this church, and there is a stair behind the altar I was told not to sweep.", "fear")
		await say("veit", "My grandfather said the first church is down there. And whatever he was before he was a saint.")
		await say("matthias", "How long until midnight?")
		await say("veit", "Long enough, if you do not stop to read. You will want to stop. Do not.", "grief")
		uncine()
		await use(door, "Go down behind the altar", 4.0)
		await fade_out(0.7)
		await into("crypt", 0, 2, PI)
		remember()
		mark(1)
	if at(1):
		busy = true
		if inside != "crypt":
			await into("crypt", 0, 2, PI)
		Sound.music("mine", 1.0)
		fade_in(1.0)
		bark("matthias", "Skulls. Small ones. Shelf after shelf after shelf.")
		foe("gravekeeper", in_room("crypt", 0, -19), false)
		foe("gravekeeper", in_room("crypt", 0.8, -28), false)
		await go("Go down the gallery", in_room("crypt", 0, -31), 4.0)
		await clear()
		cine()
		shot(in_room("crypt", 1.2, -30) + Vector3.UP * 1.6, in_room("crypt", -2.4, -26) + Vector3.UP * 1.0, 44, 9.0, in_room("crypt", 0.8, -27) + Vector3.UP * 1.5, in_room("crypt", -2.4, -22) + Vector3.UP * 1.0)
		await say("matthias", "There is a name under each one. Somebody has kept them dusted.", "grief", false)
		await say("matthias", "Twelve hundred and sixty. Twelve hundred and sixty-one. He goes back before the valley had a name.", "fear", false)
		await say("brine", "You are not supposed to stop.", "", false)
		uncine()
		mark(2)
	if at(2):
		busy = true
		if inside != "crypt":
			await into("crypt", 0, -30, PI)
		Sound.music("dread")
		var b := actor("brine", in_room("crypt", 0, -47), 0.0, "idle")
		await use(b, "Speak to the boy", 3.6)
		cine()
		face_to("matthias", b.global_position)
		b.look(player.global_position)
		await say("matthias", "You are soaking wet, boy. How did you get down here?")
		await say("brine", "We were always down here. It is salt. It stings, and then it does not.")
		await say("matthias", "We?", "fear")
		await say("brine", "There were three of us. We asked at a door if we could sleep there. It was a butcher's door.")
		await say("matthias", "I know this story. Every child knows it. The bishop came, and he raised you up out of the barrel.")
		await say("brine", "That is how he tells it.", "grief")
		await say("brine", "The way down is shut with two seals. One for the bishop, and one for the butcher. Break them both, and I will show you how it really goes.")
		uncine()
		dismiss("brine")
		objective("Break the two seals")
		await use(in_room("crypt", 18.8, -44.7), "Break the bishop's seal", 3.2)
		Sound.play("break", 3.0, 0.7)
		Sound.play("holy", 0.0, 0.7)
		Sound.music("battle", 0.5)
		await fight([["gravekeeper", in_room("crypt", 12, -44)], ["gravekeeper", in_room("crypt", 13, -47)], ["runner", in_room("crypt", 13, -42)]])
		Sound.music("dread", 1.0)
		await use(in_room("crypt", -18.8, -44.7), "Break the butcher's seal", 3.2)
		Sound.play("break", 3.0, 0.6)
		Sound.play("roar", 2.0, 0.5)
		player.shake(0.6)
		Sound.music("battle", 0.5)
		await fight([["gravekeeper", in_room("crypt", -12, -44)], ["ringer", in_room("crypt", -13, -47)], ["reaver", in_room("crypt", -13, -42)]])
		await fight([["gravekeeper", in_room("crypt", 0, -52)], ["gravekeeper", in_room("crypt", -3, -53)], ["brute", in_room("crypt", 3, -52)]])
		mark(3)
	if at(3):
		busy = true
		if inside != "crypt":
			await into("crypt", 0, -48, PI)
		Sound.music("", 1.5)
		await go("Go down to the first church", in_room("crypt", 0, -84, -2.0), 5.0)
		var c := in_room("crypt", 0, -97, -2.0)
		cine()
		stage(c + Vector3(0, 0, 8), PI)
		var b := actor("brine", c + Vector3(-1.4, 0, -9.0), 0.2, "idle")
		var b2 := actor("brine_2", c + Vector3(0.0, 0, -9.6), 0.0, "idle", "brine")
		var b3 := actor("brine_3", c + Vector3(1.4, 0, -9.0), -0.2, "idle", "brine")
		shot(c + Vector3(4.0, 2.2, 1.0), c + Vector3(0, 0.6, -12), 46, 9.0, c + Vector3(2.0, 1.8, -3.0))
		await say("brine", "This is the barrel. That is our lid.", "", false)
		await say("brine", "He did come. He was a real bishop, and he was kind, and he prayed over us for three days.", "", false)
		await say("brine", "And we did not get up.", "grief", false)
		await wait(1.2)
		await say("matthias", "He did not raise you.", "fear")
		await say("brine", "Everybody was outside, waiting. They had walked such a long way. So he went to the door, and he told them we had.")
		await say("brine", "They were so happy. They gave him everything. And in the night something under the floor said, I can make it true, if you will feed me.", "fear")
		await say("matthias", "Seven hundred years. For a lie.", "anger")
		await say("brine", "He let the butcher live. Somebody had to know how to keep the barrel.", "fear")
		dismiss("brine")
		dismiss("brine_2")
		dismiss("brine_3")
		var u := _giant("butcher", c + Vector3(0, 0, -10), 0.0)
		u.person.scale = Vector3.ONE * 1.12
		u.person.hold(Mats.weapon("cleaver"), "r", 0.1, u.person.skeleton.motion_scale * 1.2)
		Sound.play("roar", 5.0, 0.5)
		player.shake(0.8)
		shot(c + Vector3(1.8, 0.4, -4.0), c + Vector3(0, 2.0, -10), 46, 4.0, c + Vector3(1.2, 0.6, -5.4))
		u.act("roar")
		hud.banner("The Butcher", "Keeper of the First Barrel", 3.0, Look.BLOOD)
		await wait(3.0)
		dismiss("butcher")
		uncine()
		player.rest()
		fence(c, 15.5, Color(0.3, 0.5, 0.3, 0.08))
		var f := boss("butcher", c + Vector3(0, 0, -7), "boss")
		f.arena_r = 14.5
		player.lock = f
		objective("Kill the Butcher")
		await beat(f)
		mark(4)
	if at(4):
		busy = true
		if inside != "crypt":
			await into("crypt", 0, -88, PI, -2.0)
		_sweep()
		var c := in_room("crypt", 0, -97, -2.0)
		Sound.music("grief", 1.0)
		await wait(1.0)
		await use(in_room("crypt", 0, -107.6, -2.0), "Open the barrel", 4.0)
		cine()
		stage(c + Vector3(0.4, 0, -10.0), PI)
		var b := actor("brine", c + Vector3(-1.6, 0, -9.0), 1.6, "idle")
		face_to("matthias", b.global_position)
		await say("matthias", "Three of them. Still folded up together. And a ring. A bishop's ring, on a string.", "grief")
		await say("brine", "He put it in with us. He said he was not fit to wear it. That was the last true thing he ever said.")
		await say("brine", "All the rest of him is up there. This is the part that is sorry. He cannot die while it is down here being sorry for him.")
		await say("matthias", "Then I will take it to him.", "anger")
		await say("brine", "Will you put the lamp in the barrel, when you go? We do not mind. We have been ready for ages.", "warm")
		await wait(1.0)
		await say("matthias", "What are your names?", "grief")
		await say("brine", "Nobody ever put them in the story.", "grief")
		uncine()
		await use(in_room("crypt", 0, -107.6, -2.0), "Burn the barrel", 4.0)
		dismiss("brine")
		Fire.make(main, c + Vector3(0, 1.6, -15), 2.6, 9.0, 26.0, true, true, Color("ffd9a0"))
		Sound.play("ignite", 5.0)
		Sound.play("holy", 3.0, 1.2)
		Game.set_flag("ring")
		Game.add_ore(8)
		Game.state.points += 1
		hud.gain("The bishop's ring. The Saint can bleed", Look.BRASS, "bishop")
		await wait(2.4)
		await fade_out(1.2)
		out_to(g(-3, 274), 0.2, "dread")


# ---- XXI: The Pilgrim Road ----

func _pilgrim_road() -> void:
	people()
	var steps := g(-338, 404)
	var gate := g(-426, 446)
	if at(0):
		busy = true
		_outside("dread")
		_burn()
		fade_in(1.2)
		var k := actor("korbinian", g(0.6, 318), PI, "arms_folded")
		var h := actor("hanne", g(-1.4, 317.4), PI - 0.3, "idle")
		var j := actor("man_1", g(2.6, 317.6), PI + 0.3, "idle")
		await use(k, "Gather them for the abbey", 3.4)
		cine()
		stage(g(0.4, 314.6), 0.0)
		for a: Actor in [k, h, j]:
			a.look(player.global_position)
		Sound.music("hope", 1.0)
		await say("korbinian", "Do not say you are going alone. I have already packed.")
		await say("matthias", "He was a man once. A bishop who could not save three children, and could not say so.")
		await say("hanne", "I do not care what he was. He held my hand at the grave.", "anger")
		await say("man_1", "There are nine of us with our own faces back. We know that road. We have walked it asleep.")
		await say("korbinian", "And I have a thing to return to him. It is a mask. I mean to put it back where it came from, sideways.", "anger")
		await say("matthias", "Stay close to me, Korbinian.")
		await say("korbinian", "Listen to him. I was swinging a hammer when you were swinging from an apple tree.", "warm")
		uncine()
		Game.set_flag("no_rest")
		mark(1)
	if at(1):
		busy = true
		air.set_mood("dread", 0.0)
		Sound.music("siege", 1.0)
		_burn()
		_with_friends()
		_trap(g(-30, 386), [["runner", -48, 392], ["runner", -46, 402], ["reaver", -54, 396]])
		ambush(g(-128, 424), 30, func() -> void:
			bark("korbinian", "Left side! Mind the one with the bell, it is Franz, he owes me for a plough!")
			for q: Array in [["shield", g(-146, 428)], ["ringer", g(-160, 430)], ["reaver", g(-148, 436)], ["runner", g(-150, 420)]]:
				foe(q[0], q[1]))
		ambush(g(-226, 432), 30, func() -> void:
			bark("matthias", "Gravekeepers. He is emptying the abbey.")
			for q: Array in [["gravekeeper", g(-244, 426)], ["gravekeeper", g(-244, 438)], ["marksman", g(-256, 432)], ["marksman", g(-254, 422)]]:
				foe(q[0], q[1]))
		await go("Lead them up the pilgrim road", steps, 15.0)
		await clear()
		mark(2)
	if at(2):
		busy = true
		air.set_mood("dread", 0.0)
		player.rest()
		_with_friends()
		Sound.music("siege", 0.4)
		objective("Take the abbey steps", steps)
		await fight(around(steps, ["runner", "reaver", "runner", "shield", "runner"], 17, -PI / 2, 2.6))
		bark("korbinian", "That is for the lamps! That is for every lamp she ever lit!")
		await fight(around(steps, ["gravekeeper", "gravekeeper", "ringer", "marksman", "reaver"], 17, -PI / 2, 2.8))
		await fight(around(steps, ["brute", "brute", "gravekeeper", "runner", "runner"], 17, -PI / 2, 3.0))
		mark(3)
	if at(3):
		busy = true
		Sound.music("", 1.0)
		await fade_out(0.6)
		_sweep()
		air.set_mood("dread", 0.0)
		cine()
		dismiss("korbinian")
		var k := actor("korbinian", g(-344, 410), -1.2, "idle")
		stage(g(-341.6, 408.4), -1.2)
		await fade_in(0.8)
		Sound.play("choir", 2.0)
		await say("korbinian", "Did you hear that?")
		await say("matthias", "I heard bells.")
		await say("marta", "Korbi. I found the lamps. They were here the whole time.", "", false)
		await say("korbinian", "Marta?", "fear")
		await say("matthias", "It is not her. Korbinian. Look at me. You closed her eyes yourself.", "fear")
		await say("marta", "Come and hold this one for me. I cannot reach.", "", false)
		k.walk(g(-372, 424), 1.6)
		await say("korbinian", "I know it is not her. I know that. I only want to see.", "grief")
		await say("saint", "Let him come, Matthias. I have something that will fit him.", "", false)
		Sound.play("holy", 5.0, 0.8)
		Fx.glow(player, k.global_position + Vector3.UP * 2, Color(1, 0.85, 0.5), 18.0, 1.4, 24.0)
		await wait(0.7)
		dismiss("korbinian")
		await say("matthias", "Korbinian!", "fear")
		uncine()
		await go("Go after him", gate, 13.0)
		mark(4)
	if at(4):
		busy = true
		_sweep()
		player.rest()
		air.set_mood("dread", 0.0)
		Sound.music("", 0.5)
		cine()
		stage(g(gate.x + 8, gate.z - 2), -PI / 2)
		var k := actor("korbinian", g(gate.x - 7, gate.z + 1), PI / 2, "boss_idle", "korbinian_masked")
		k.person.hold(Mats.weapon("great_hammer"), "r", 0.0, k.person.skeleton.motion_scale)
		shot(g(gate.x - 2.0, gate.z - 2.6) + Vector3.UP * 0.9, k.global_position + Vector3.UP * 1.7, 42, 7.0, g(gate.x - 3.6, gate.z - 1.6) + Vector3.UP * 1.1)
		await say("korbinian", "Mind the lamps. Mind the lamps. Somebody is in the way.", "", false)
		await say("matthias", "No. No, not you. Not you.", "grief")
		await say("saint", "You broke her out of hers with an axe. I should like to see whether you have learned anything.", "warm", false)
		hud.banner("Korbinian Stahl", "Your Friend", 3.0, Look.BLOOD)
		await wait(2.4)
		dismiss("korbinian")
		uncine()
		fence(gate, 25.0, Color(0.6, 0.45, 0.2, 0.12))
		var f := boss("korbinian_masked", g(gate.x - 7, gate.z + 1), "duel")
		f.spare = true
		f.phase_changed.connect(func(n: int) -> void:
			if n == 1:
				bark("matthias", "Korbinian! You made this axe! You know this axe!")
			else:
				bark("korbinian", "I have been home. It is very tidy. It is very tidy."))
		player.lock = f
		objective("Break the mask, not the man")
		while f.hp > 1.0:
			await Game.tick()
		hud.boss = null
		unfence()
		Sound.music("", 1.0)
		await wait(0.8)
		mark(5)
	if at(5):
		busy = true
		await fade_out(0.5)
		_sweep()
		air.set_mood("dread", 0.0)
		cine()
		stage(g(gate.x + 1.2, gate.z), -PI / 2)
		var k := actor("korbinian", g(gate.x - 0.6, gate.z + 0.2), PI / 2, "idle", "korbinian")
		_lie("korbinian")
		Sound.music("grief", 1.0)
		await fade_in(1.0)
		await say("matthias", "The strap. Get the strap. It is iron, he has riveted it.", "fear")
		await say("matthias", "Her ring is in this steel. Hold still. Marta, if you can hear any of this, hold him still.", "grief")
		Sound.play("break", 5.0, 1.2)
		Fx.sparks(player, k.global_position + Vector3.UP * 1.2)
		await wait(1.6)
		await say("korbinian", "Matthias?", "fear")
		await say("matthias", "What is your wife's name?", "fear")
		await say("korbinian", "What sort of a question is that? Marta. Marta Stahl. She hits harder than you do.", "grief")
		await wait(0.8)
		k.rest = "crouch"
		k.person.loop("crouch", 0.7)
		await say("korbinian", "You had the opening. Twice. I saw you not take it.")
		await say("matthias", "I have learned something.", "warm")
		await say("korbinian", "My leg is done. I can hold a gate sitting down. Nothing goes in after you, and nothing but you two comes out.")
		await say("matthias", "If I do not come out...")
		await say("korbinian", "Then I shall come in and be very rude about it. Go on. It is nearly midnight.", "warm")
		uncine()
		Game.add_ore(10)
		Game.state.points += 2
		hud.gain("Two skill points", Look.BRASS, "points")
		Game.state.flags.erase("no_rest")
		player.rest()


func _with_friends() -> void:
	_stand("korbinian", "smith")
	_stand("man_1", "guard")

# ---- XXII: The Feast ----

## The three great candle stands of the hall: x, z.
const LIGHTS := [[-2.6, -31.0], [2.6, -44.0], [-2.6, -57.0]]
## Who sits at the tables: body, side of the hall, side of the table, z.
const GUESTS := [["reiss", 1, -1, -45.0], ["carver_man", 1, -1, -48.2], ["soldier", 1, 1, -44.4], ["man_2", 1, -1, -36.0], ["woman_1", 1, 1, -37.6], ["soldier", -1, 1, -34.2], ["man_2", -1, -1, -40.4], ["woman_1", -1, 1, -42.0], ["soldier", -1, 1, -50.6], ["sexton", -1, -1, -52.4]]

func _feast() -> void:
	people()
	var c: Vector3 = ROOMS.hall + Vector3(0, 0, -70)   # the floor, also before the hall is built
	if at(0):
		Game.state.flags.erase("no_rest")
		busy = false
		_outside("dread")
		bark("matthias", "Midnight. One more door.")
		await go("Go to the abbey before midnight", g(-438, 462), 7.0)
		busy = true
		await fade_out(0.7)
		mark(1)
	if at(1):
		busy = true
		await into("hall", 0, 0, PI)
		_table()
		remember()
		Sound.music("dread", 1.0)
		await fade_in(1.2)
		bark("matthias", "Roast goose. Cloves. Oranges. I have not smelled an orange since Magdeburg.")
		var a := actor("anselm", in_room("hall", 1.2, -18.0), 0.2, "idle")
		await use(a, "Speak with the monk", 3.4)
		cine()
		face_to("matthias", a.global_position)
		a.look(player.global_position)
		await say("anselm", "Do not sit down. Whatever anybody says to you in there, do not sit down.", "fear")
		await say("matthias", "Who are you?")
		await say("anselm", "Anselm. I kept the library. I stole his book, in 1587, and I got as far as the snow.")
		await say("matthias", "There is a cross for you, by the road.")
		await say("anselm", "Is there? That is kind of somebody.", "warm")
		shot(in_room("hall", 0.2, -22.5) + Vector3.UP * 1.9, in_room("hall", 0, -60) + Vector3.UP * 1.6, 52, 10.0, in_room("hall", 0, -28.0) + Vector3.UP * 2.3)
		await say("anselm", "Everyone who ever put a name in it sits down here when they die. The cup is never empty, and nobody may leave the table before the host does.", "", false)
		await say("matthias", "One of the places is empty.", "fear", false)
		await say("anselm", "Between the captain and the woodcarver. Yes. It has your name cut into the bench. It has been ready for seven years.", "grief", false)
		uncine()
		mark(2)
	if at(2):
		busy = true
		if inside != "hall":
			await into("hall", 0, -17, PI)
		_table()
		fade_in(0.8)
		var r: Actor = cast["guest_0"]
		await use(in_room("hall", 3.6, -45.0), "Speak with Captain Reiss", 2.8)
		cine()
		face_to("matthias", r.global_position)
		cast["reiss"] = r
		await say("reiss", "Rauch! Sit, sit. The wine is dreadful, and there is no end of it.", "warm")
		await say("matthias", "You told me he paid you in years.")
		await say("reiss", "He did. I never asked what I would be doing in them. Eat something. It tastes of the last thing you were ashamed of.")
		await say("matthias", "How do I get past?", "anger")
		await say("reiss", "Nobody gets past. The cellarer comes round, and one sits. Although it is very bad manners to be served in the dark. I dare say he would come out himself, if somebody saw to the candles.", "warm")
		await say("matthias", "Why would you help me?")
		await say("reiss", "I am sixty-eight, and I have been at dinner for two hours, and it is already the longest night of my life.", "grief")
		uncine()
		mark(3)
	if at(3):
		busy = true
		if inside != "hall":
			await into("hall", 0, -24, PI)
		_table()
		fade_in(0.8)
		var waves := [[["gravekeeper", -3, -52], ["gravekeeper", 3, -52], ["runner", 0, -56]], [["gravekeeper", -2, -62], ["ringer", 2, -66], ["reaver", 3, -60]], [["brute", 0, -72], ["gravekeeper", -4, -68], ["gravekeeper", 4, -68], ["runner", 0, -66]]]
		for i in LIGHTS.size():
			await use(in_room("hall", LIGHTS[i][0], LIGHTS[i][1]), "Put out the candles", 2.8)
			_snuff(i)
			if i == 0:
				bark("reiss", "Bravo. Do not stop now. They have noticed.")
			Sound.music("battle", 0.5)
			await fight(waves[i].map(func(q: Array) -> Array: return [q[0], in_room("hall", q[1], q[2])]))
			Sound.music("dread", 1.0)
		mark(4)
	if at(4):
		busy = true
		if inside != "hall":
			await into("hall", 0, -60, PI)
		_sweep()
		_table(true)
		Sound.music("", 0.5)
		cine()
		await fade_out(0.4)
		stage(c + Vector3(0, 0, 7), PI)
		var u := _giant("cellarer", c + Vector3(0, 0, -11), 0.0)
		u.person.hold(Mats.weapon("great_hammer"), "r", 0.0, u.person.skeleton.motion_scale)
		u.walk(c + Vector3(0, 0, -4.5), 1.3)
		shot(c + Vector3(3.4, 0.9, 1.5), c + Vector3(0, 1.8, -8), 46, 8.0, c + Vector3(2.2, 1.1, -0.2))
		await fade_in(0.8)
		await say("cellarer", "Who has put out my lights? There is a course still to come!", "", false)
		await say("matthias", "I am not staying.")
		await say("cellarer", "They all say so with the soup. Sit down, Brother Rauch. Your place is getting cold.", "warm")
		hud.banner("The Cellarer", "Who Lays the Table", 2.8, Look.BLOOD)
		Sound.play("roar", 3.0, 0.7)
		await wait(2.2)
		dismiss("cellarer", true)
		uncine()
		mark(5)
	if at(5):
		busy = true
		if inside != "hall":
			await into("hall", 0, -63, PI)
		_sweep()
		_table(true)
		player.rest()
		fence(c, 13.6, Color(0.55, 0.42, 0.25, 0.05))
		var f := boss("cellarer", c + Vector3(0, 0, -7), "boss")
		f.arena = c
		f.arena_r = 12.0
		f.spare = true
		f.phase_changed.connect(func(n: int) -> void:
			bark("cellarer", "More! There is always more! Hold out your plate!" if n == 1 else "Nobody has ever sent anything back!"))
		player.lock = f
		objective("Get past the Cellarer")
		while f.hp > 1.0:
			await Game.tick()
		hud.boss = null
		unfence()
		Sound.music("", 1.0)
		await wait(0.8)
		mark(6)
	if at(6):
		busy = true
		if inside != "hall":
			await into("hall", 0, -66, PI)
		cine()
		await fade_out(0.4)
		_sweep()
		_table(true)
		stage(c + Vector3(0.6, 0, 3.4), PI)
		var u := _giant("cellarer", c + Vector3(0, 0, -1.4), 0.0)
		await fade_in(0.8)
		await say("cellarer", "There. Have you finished? You cannot kill a man at his own table. I have been dead since the year of the comet.", "warm")
		await say("matthias", "Dead. And sitting down to dinner.")
		await say("cellarer", "And so are you all. And so are you all. Fetch Brother Rauch his cup!", "warm")
		uncine()
		await use(c + Vector3(0.6, 0, 3.4), "Blow the Huntsman's horn", 16.0)
		player.person.play("bell", 0.2)
		Sound.play("horn", 5.0)
		await wait(2.6)
		cine()
		Sound.play("break", 5.0, 0.5)
		player.shake(0.9)
		stage(c + Vector3(8.5, 0, 5.0), -PI / 2)
		u.look(in_room("hall", 0, -30))
		var hunt := Hunt.make(self, ["sexton", "soldier", "percht_ringer", "sexton", "soldier"])
		hunt.ground = func(x: float, z: float) -> Vector3: return Vector3(x, c.y, z)
		shot(c + Vector3(4.6, 1.3, 0.5), in_room("hall", 0, -34) + Vector3.UP * 2.0, 52, 9.0, c + Vector3(4.2, 1.6, 1.5))
		_rise()
		await hunt.ride(c, Vector3(0, 0, -1), range(3), 1.5, func() -> bool: return true, 0.0, 42.0)
		hunt.watch(c + Vector3(0, 0, 3.0), 9.0, -1.0, 2.0)
		var h := actor("huntsman", c + Vector3(-2.2, 0, 2.2), PI - 0.6, "idle")
		h.look(u.global_position)
		stage(c + Vector3(1.4, 0, 3.4), PI)
		await say("huntsman", "Everyone who is sitting, stand up.")
		await say("cellarer", "You have no business here! This is a holy house!", "fear")
		await say("huntsman", "Four hundred years. I have a mare without a rider. She does not like you already.")
		Fx.snow(player, u.global_position + Vector3.UP, 120, 2.6)
		Sound.play("vanish", 4.0)
		dismiss("cellarer", true)
		await wait(1.2)
		var r := actor("reiss", c + Vector3(1.6, 0, -0.6), 0.5, "idle")
		await say("reiss", "A horse. At last. I did say you were an honest man, Rauch.", "warm")
		dismiss("reiss", true)
		Fx.snow(player, r.global_position + Vector3.UP, 60, 2.0)
		var a := actor("anselm", c + Vector3(0.2, 0, -0.4), 0.4, "idle")
		await say("anselm", "And I?", "fear")
		await say("huntsman", "You were never in the book, monk. You only carried it. Lie down. You are allowed to be tired.", "warm")
		await say("anselm", "Oh. Thank you.", "warm")
		dismiss("anselm", true)
		Fx.glow(player, a.global_position + Vector3.UP * 1.4, Color(1, 0.85, 0.6), 4.0, 1.6, 8.0)
		await wait(1.0)
		face_to("matthias", h.global_position)
		h.look(player.global_position)
		await say("huntsman", "The next door is his. We do not go through it. He is not dead, you see. That is your part.")
		await say("matthias", "I know what a door is.", "anger")
		await fade_out(0.8)
		dismiss("huntsman", true)
		hunt.leave()
		stage(c + Vector3(0, 0, -3), PI)
		uncine()
		player.rest()
		await fade_in(0.9)
		Game.add_ore(10)
		Game.state.points += 2
		hud.gain("Two skill points", Look.BRASS, "points")


## The guests at their places and the three great candle stands. gone: the lights are out already.
func _table(gone := false) -> void:
	for i in GUESTS.size():
		var q: Array = GUESTS[i]
		var who := "guest_%d" % i
		if here(who):
			continue
		var a := Actor.make(main, who, ROOMS.hall + Vector3(0, 0, q[3]), -q[2] * PI / 2.0, "idle", q[0])
		# On the bench that belongs to the hall: it is a hand higher than a stool, and it stands 1.05 from the middle of the table
		var k := a.person.skeleton.motion_scale * a.person.scale.y
		a.global_position += Vector3(q[1] * 6.2 + q[2] * (1.05 + Town.SEAT.z * k), 0.432 - 0.43 * k, 0)
		a.rest = "sit"
		a.person.loop("sit", 0.0)
		a.set_physics_process(false)
		cast[who] = a
	if main.has_node("lights"):
		if gone:
			for i in 3:
				_snuff(i)
		return
	var all := Node3D.new()
	all.name = "lights"
	main.add_child(all)
	for q: Array in LIGHTS:
		var n := Node3D.new()
		all.add_child(n)
		var p := in_room("hall", q[0], q[1])
		valley.place("brass_candleholders", p, 0.0, 2.4, 0, 0.0, true, n)
		if not gone:
			Fire.make(n, p + Vector3.UP * 2.0, 0.05, 5.0, 16.0, true)
	if gone:
		for i in 3:
			_snuff(i)


func _snuff(i: int) -> void:
	var stand := main.get_node("lights").get_child(i)
	for f: Node in stand.get_children():
		if f is Fire:
			f.queue_free()
			Fx.snow(player, (f as Fire).global_position, 8, 0.4)
			Sound.play("vanish", -6.0, 1.3)
	for m: MeshInstance3D in stand.find_children("*", "MeshInstance3D", true, false):
		for k in m.mesh.get_surface_count():
			var made := m.mesh.surface_get_material(k)
			if made and "flame" in made.resource_name:
				var out := StandardMaterial3D.new()
				out.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				out.albedo_color = Color(0, 0, 0, 0)
				m.set_surface_override_material(k, out)


## One after another they get up from the table and are gone.
func _rise() -> void:
	for i in GUESTS.size():
		var who := "guest_%d" % i
		if here(who):
			var a: Actor = cast[who]
			get_tree().create_timer(1.6 + i * 0.22, false).timeout.connect(func() -> void:
				if is_instance_valid(a):
					Fx.snow(player, a.global_position + Vector3.UP, 40, 1.8)
					cast.erase(who)
					a.queue_free())
