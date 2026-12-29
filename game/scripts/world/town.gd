class_name Town
extends Node3D
## Who lives in the places outside Kaltental. Everyone has a name, a house with a bed in it, something to do by day and a fire to sit
## at in the evening; when it gets late they walk home, and whoever opens that door finds them asleep. Only the place that is near is
## peopled, and only those stand there who are close enough to be seen: all others are where their day says they are, on paper.
## Folk (the fourteen with tasks of their own) lives in the same houses by the same hours.

## Houses with somebody in them: how far the door is from the middle, and how wide the front.
const HOUSES := {"house_a": [3.25, 8.0], "house_b": [3.0, 6.5], "house_c": [3.5, 9.5], "house_d": [3.75, 7.0], "inn": [4.5, 13.0], "manor": [5.0, 15.0], "farm": [3.5, 9.0], "tent": [1.6, 3.0]}
## Kaltental is not among the places of wide.json: this number stands for it.
const KALTENTAL := 1000
const MANY := {"city": 46, "village": 13, "hamlet": 7, "mine": 8, "abbey": 5, "burnt": 3, "farm": 2, "fort": 14}
## The voice somebody has, the bodies that go with it, and whether that is a man.
const KINDS := [["burgher", ["burgher", "farmer_a"], true], ["youth", ["youth", "farmer_b"], true], ["maid", ["maid", "woman_1"], false], ["granny", ["granny", "wife_b"], false], ["man_1", ["farmer_a", "farmer_b"], true], ["man_2", ["man_2"], true], ["woman_1", ["wife_a", "wife_b"], false]]
const MEN := ["Alois", "Balthasar", "Christoph", "Dionys", "Emmeram", "Florian", "Gregor", "Heinrich", "Ildefons", "Jobst", "Kaspar", "Leonhard", "Melchior", "Nepomuk", "Oswald", "Pius", "Quirin", "Rupert", "Sebald", "Thaddäus", "Ulrich", "Valentin", "Wendelin", "Xaver", "Zacharias"]
const WOMEN := ["Afra", "Brigitta", "Creszentia", "Dorothea", "Eva", "Felizitas", "Gertraud", "Hedwig", "Irmgard", "Josefa", "Kunigunde", "Ludmilla", "Magdalena", "Notburga", "Odilia", "Philomena", "Regina", "Scholastika", "Theres", "Ursula", "Vroni", "Waltraud", "Zita"]
## The stalls of a city, in the order they stand round the square: what is sold, by whom, and what lies on the counter.
const STALLS := [
	["st_bread", "granny", [["wicker_basket_01", -0.8], ["food_apple_01", -0.2], ["food_apple_01", -0.08], ["wooden_cutting_board", 0.35], ["wooden_bowl_01", 0.85]]], ["st_arms", "man_1", [["ornate_medieval_mace", -0.5], ["wooden_handle_saber", 0.1], ["ornate_war_hammer", 0.7]]],
	["st_hunt", "man_2", [["wicker_basket_02", -0.8], ["wooden_axe", 0.0], ["wooden_bucket_02", 0.8]]], ["", "maid", [["jug_01", -0.7], ["brass_pot_02", 0.0], ["wooden_bowl_02", 0.5], ["wooden_bowl_02", 0.8]]],
	["st_herbs", "woman_1", [["wooden_bowl_02", -0.9], ["jug_01", -0.4], ["yellow_onion", 0.1], ["yellow_onion", 0.25], ["wicker_basket_02", 0.8]]], ["st_ale", "youth", [["jug_01", -0.8], ["brass_goblets", -0.2], ["jug_01", 0.4], ["wooden_bowl_01", 0.85]]],
	["", "burgher", [["brass_candleholders", -0.6], ["wooden_candlestick", 0.0], ["brass_pot_01", 0.6]]],
]
## What is said in the street: by day, in the evening, about an axe in the hand, in answer to a good word, of news, and out of a warm bed.
const TALK := {
	"burgher": {"day": [["burgher", "Good day, good day. Mind the ice by the well, it has already had two of my customers."], ["burgher", "A new face! And a tired one. Welcome, whoever you are."], ["burgher", "Fine weather for business, if anybody had any money."]],
		"eve": [["burgher", "It is getting late, friend. The watch locks up at nine, and I am in bed by ten."]], "axe": [["burgher", "Would you put that axe away? You are frightening the bread."]], "back": [["burgher", "And to you! You see? Manners. The war has not eaten everything."]],
		"news": [["burgher", "They say the Swedes are paid off and going home. They have been going home for two years now."], ["burgher", "Carts are vanishing from the roads. Not robbed. Vanished. The horses come back without a scratch."]], "bed": [["burgher", "Who is there? If it is about the bill, it is in the post!"]]},
	"youth": {"day": [["youth", "Good day! Is it true that you walked here? In this?"], ["youth", "Morning! Sorry, I cannot stop, he counts the minutes."], ["youth", "Are you a soldier? You stand like one."]],
		"eve": [["youth", "Still out? My mother says only drunks and ghosts are out at this hour. Which one are you?"]], "axe": [["youth", "That is the biggest axe I have ever seen. Can you put it away? They are all looking."]], "back": [["youth", "Thank you! Nobody ever says that to me. They mostly say, watch out."]],
		"news": [["youth", "There were lights on the moor last night. A whole row of them, and no sound at all."], ["youth", "Somebody has moved into the old watchtower. Somebody with horns, my cousin says. My cousin lies a lot."]], "bed": [["youth", "Five more minutes. The cow can wait. Hey, you are not my mother!"]]},
	"maid": {"day": [["maid", "Good day to you. You have snow in your beard. It suits you."], ["maid", "Careful, this is hot! And good morning."], ["maid", "Are you here for the market? You are late for the good things and early for the bad ones."]],
		"eve": [["maid", "Good evening. I am on my way home, so walk with me as far as the corner, if you like."]], "axe": [["maid", "There are children here. Put that thing on your back, please."]], "back": [["maid", "Well, that is the nicest thing I have heard since Sunday."]],
		"news": [["maid", "My sister saw a man in a red coat, walking on the lake. She says he had no footprints."], ["maid", "The farm by the road has gone quiet. They always waved to me. Now there is a mask on the gate."]], "bed": [["maid", "Get out! Get out, or I will scream so that they hear it in Augsburg!"]]},
	"granny": {"day": [["granny", "God greet you, my boy. You are too thin."], ["granny", "Good day. Slowly, slowly. The street is not going anywhere."], ["granny", "Ah, a stranger. I like strangers. They have not heard my stories yet."]],
		"eve": [["granny", "Home with you. The Twelve Nights have begun, and the street belongs to somebody else after dark."]], "axe": [["granny", "I have seen three armies walk up this street with things like that in their hands. Put it away, child."]], "back": [["granny", "God bless you. You had a mother who took trouble over you."]],
		"news": [["granny", "The old fires by the road are lit again. That is good. A fire means that somebody trusts somebody."], ["granny", "I hear bells in my left ear. The right one is deaf, so it must be true."]], "bed": [["granny", "Is it you, Franz? No. Franz has been dead for thirty years. Then close the door, it is cold."]]},
	"man_1": {"day": [["man_1", "Good day. Come far?"], ["man_1", "Day. If you are looking for work, there is none. If you are looking for snow, help yourself."]], "eve": [["man_1", "Evening. I am done for today. My back was done at noon."]], "axe": [["man_1", "Easy with that axe, friend. Nobody here owes you anything."]], "back": [["man_1", "Same to you. Keep warm."]],
		"news": [["man_1", "They have thrown carts across the road again. Not soldiers. Soldiers would have asked for money."], ["man_1", "There is silver in the old diggings yet. Nobody goes, because of what else is in there."]], "bed": [["man_1", "What is it? Is it burning? No? Then go away."]]},
	"man_2": {"day": [["man_2", "Good day, is it? I will be the judge of that."], ["man_2", "Another one. They come up this road, and I never see them go back."]], "eve": [["man_2", "Getting dark. I have never liked it, and I am seventy-one."]], "axe": [["man_2", "Put it away. If you wanted to hit me, you should have come forty years ago."]], "back": [["man_2", "Hm. Well. Good day, then."]],
		"news": [["man_2", "A wolf has been following the road. An old one. It waits until you look away."], ["man_2", "They buried the plague dead beside the road, so that they would not get lost. Go and read the crosses. Somebody should."]], "bed": [["man_2", "I was not asleep. I have not slept since the Battle of the White Mountain."]]},
	"woman_1": {"day": [["woman_1", "Good day. Do you have children? Then keep them in at night."], ["woman_1", "God greet you. You look as if you could use a hot soup."]], "eve": [["woman_1", "I have to get home before the lamps go out. Good night to you."]], "axe": [["woman_1", "Please, not with that in your hand. Not here."]], "back": [["woman_1", "Thank you. Go with God, and go by the road."]],
		"news": [["woman_1", "A wagon never arrived. My brother was driving it. It must be lying somewhere out there."], ["woman_1", "There is a chapel by the road where the candle never goes out. I pray there, and I do not ask who lights it."]], "bed": [["woman_1", "Quiet! You will wake the little one. What do you want, in the middle of the night?"]]},
}
## What Matthias answers.
const REPLY := {"good": ["matthias", "Good day to you."], "eve": ["matthias", "Good evening. Get home safely."], "news": ["matthias", "What is the news here?"], "trade": ["matthias", "Show me what you have."], "what": ["matthias", "Tell me what is wrong."], "yes": ["matthias", "I will see to it."], "no": ["matthias", "Not today. I am sorry."]}
## How many of them stand in the street at once, and how far off, for each quality of the picture.
const CROWD: Array[int] = [10, 14, 19, 24]
const SIGHT: Array[float] = [46.0, 54.0, 62.0, 70.0]

var story: Director
var wilds: Wilds
var folk: Folk
var all: Array = []
var _place := -1
var _streets := AStar2D.new()
## The buildings of the place, as rows of wide.json: [kind, x, z, turned by].
var _rows: Array = []
var _haunts: Array = []
## Kaltental's own people who have a good word for him; the story moves them, not this.
var _kin: Array = []
var _fires: Array = []
## What nobody can walk through or stand in: the houses, the ring of ropes, the notice board, the tables of those who work by the fire.
var _walls: Array = []
const THINGS := {"ring": [Bout.R + 0.8, 2.0 * Bout.R + 1.6], "board": [0.2, 2.0], "table": [0.55, 1.8], "steps": [0.7, 2.0],
	"church": [11.7, 10.2], "smithy": [3.7, 8.9], "fence": [0.1, 4.2], "stone_wall": [0.3, 4.1], "woodpile": [0.5, 2.7], "well": [1.2, 2.8], "stall_0": [1.1, 3.2], "stall_1": [1.1, 3.2], "stall_2": [1.1, 3.2],
	"wine_barrel_01": [0.38, 0.76], "wooden_barrels_01": [0.4, 0.8], "wooden_crate_01": [0.42, 0.84], "wooden_crate_02": [0.58, 1.16]}
var _t := 0.0
## Seconds since he came to this place: at first everyone is simply where they belong.
var _new := 0.0
var _quiet := 0.0
var _met := {}
var _declined := {}
## When a village next says who needs help.
var _told := {}
var _notices := {}
var _wares: Array[Node3D] = []


static func hour() -> float:
	return fposmod(maxf(Game.state.hour, 0.0), 24.0)


func _ready() -> void:
	set_physics_process(true)


func _process(dt: float) -> void:
	_sing(dt)
	_t -= dt
	_new += dt
	# Nobody asks a man for help who is playing or being hit
	_quiet = maxf(_quiet - dt, 6.0 if wilds.ways.contest else -1.0)
	if _t > 0.0 or story == null or story.player == null or Game.state.mission < 1 or story.inside != "" or story.hud.in_cinema():
		return
	_t = 0.25
	var p := story.player.global_position
	var near := -1
	for i in folk.places().size():
		var q: Array = folk.places()[i]
		if MANY.has(q[5]) and Vector2(q[1] - p.x, q[3] - p.z).length() < q[4] + 110.0:
			near = i
	if maxf(absf(p.x), absf(p.z - 305.0)) < 130.0:
		near = KALTENTAL
	if near != _place:
		_leave()
		if near >= 0:
			_muster(near)
	if _place < 0:
		return
	_live(p)
	_indoors()
	_meet(p)


# ---- Who lives here ----

func _leave() -> void:
	for r: Dictionary in all + _lodged:
		_away(r)
	all = []
	_lodged = []
	_guest = -1
	for r: Dictionary in _kin:
		story.spots.erase(r.spot)
		folk.gone(r.key)
	_kin = []
	for w in _wares:
		w.queue_free()
	_wares.clear()
	story.spots.erase(_notices)
	_place = -1


## The village of the story: its doors open like any others, and four of its people have a word for him.
func _at_home() -> void:
	_rows = wilds.valley.land.buildings.map(func(b: Array) -> Array: return [b[0] if b[0] != "farm" else "", b[1], b[3], b[4]])
	for who: String in ["man_1", "man_2", "woman_1"]:
		_kin.append({"key": who, "name": Director.NAMES[who], "voice": who, "model": who, "n": who.hash() % 997, "shop": "", "a": null, "want": "", "spot": {}, "was": null})


## Whoever of Kaltental has gone to bed behind this door.
func _lodgers(k: int) -> Array:
	var s := story as Story
	var out := []
	for who: String in Story.LODGING:
		if Story.LODGING[who] == k and s._abed.get(who, false) and s.here(who):
			out.append({"key": who, "name": Director.NAMES[who], "voice": who, "model": who, "n": who.hash() % 997, "shop": "", "a": null, "house": k, "bed": out.size(), "abed": true, "want": "", "way": [], "end": [], "spot": {}, "pace": 1.4, "lane": Vector2.ZERO})
	return out


## Works out everyone who belongs to a place. The same every time, so that nobody moves house while the player is away.
func _muster(i: int) -> void:
	_place = i
	_new = 0.0
	if i == KALTENTAL:
		_at_home()
		_tell_who(i)
		return
	_tell_who(i)
	var q: Array = folk.places()[i]
	_rows = q[6]
	var rng := RandomNumberGenerator.new()
	rng.seed = 700 + i
	_walls = _rows.filter(func(h: Array) -> bool: return HOUSES.has(h[0]) or THINGS.has(h[0]))
	for h: Array in _rows:
		if HOUSES.has(h[0]) and h[0] != "tent":
			var at := Vector3(Valley.door_x(HOUSES[h[0]][1]), 0, HOUSES[h[0]][0] + 0.95).rotated(Vector3.UP, h[3])
			_walls.append(["steps", h[1] + at.x, h[2] + at.z, h[3]])
	for b: Array in Waysides.BOUTS:
		if Vector2(b[0] - q[1], b[1] - q[3]).length() < q[4]:
			_walls.append(["ring", b[0], b[1], 0.0])
	var stand := folk._hearth(i)
	var things := {}
	if i in Jobs.PLACES:
		things["board"] = [Jobs.where(folk, i)]
	things["table"] = Folk.WORK.keys().filter(func(who: String) -> bool: return Folk.PEOPLE[who][0] == i).map(folk.table)
	for kind: String in things:
		for at: Vector3 in things[kind]:
			_walls.append([kind, at.x, at.z, atan2(stand.x - at.x, stand.z - at.z)])
	_lay_streets(q[8])
	var homes := []
	for k in q[6].size():
		# Not behind a door that opens on the back of a stall
		if HOUSES.has(q[6][k][0]) and (q[6][k][0] == "tent" or _clear(door_of(q[6][k]))):
			homes.append(k)
	var mid := Vector2(q[1], q[3])
	homes.sort_custom(func(a: int, b: int) -> bool: return Vector2(q[6][a][1], q[6][a][2]).distance_to(mid) < Vector2(q[6][b][1], q[6][b][2]).distance_to(mid))
	homes.resize(mini(homes.size(), 34))
	_find_haunts(q)
	var beds := {}
	var lodge := func(r: Dictionary) -> void:
		for go in 60:
			var k: int = homes[rng.randi() % homes.size()] if not homes.is_empty() else -1
			if k >= 0 and (beds.get(k, 0) < 2 or go > 40 and beds.get(k, 0) < 4 and q[6][k][0] != "tent") and not (q[6][k][0] == "inn" and beds.get(k, 0) >= 2):
				r.house = k
				r.bed = beds.get(k, 0)
				beds[k] = r.bed + 1
				r.door = door_of(q[6][k])
				return
		r.house = -1
		r.door = _haunts[0][0] if not _haunts.is_empty() else folk._hearth(i)
	# Those with a task or a trade of their own first
	for who: String in Folk.PEOPLE:
		if Folk.PEOPLE[who][0] == i:
			var row: Array = Folk.PEOPLE[who]
			var r := _body(who, Director.NAMES[who], Folk.voice(who), row[5] if row.size() > 5 else who, rng)
			r.post = _by_fire(Folk.PEOPLE[who])
			r.off = 0.0
			lodge.call(r)
	for k in Folk.CROWD.size():
		var c: Array = Folk.CROWD[k]
		if c[1] == i:
			var v: String = {"farmer_a": "man_1", "farmer_b": "burgher", "wife_a": "maid", "wife_b": "woman_1"}[c[0]]
			var r := _body("crowd%d" % k, _name(v, rng), v, c[0], rng)
			r.post = _by_fire(c.slice(1))
			lodge.call(r)
	var stalls: Array = q[6].filter(func(b: Array) -> bool: return String(b[0]).begins_with("stall"))
	for k in mini(stalls.size(), STALLS.size()):
		var b: Array = stalls[k]
		var r := _body("stall%d" % k, "", STALLS[k][1], "", rng)
		r.name = _name(r.voice, rng)
		r.shop = STALLS[k][0]
		var f := Vector3(sin(b[3]), 0, cos(b[3]))
		r.post = [_g(b[1] - f.x * 0.15, b[2] - f.z * 0.15), b[3], ["idle", "arms_folded"][k % 2]]
		r.off = rng.randf_range(-0.2, 0.2)
		_goods(b, STALLS[k][2])
		lodge.call(r)
	_choir = {}
	if i in Jobs.PLACES:
		_place_choir(i)
	for w: Array in _fires + all.map(func(r: Dictionary) -> Array: return r.post):
		if not w.is_empty() and w[2] == "sit":
			_wares.append(seat(self, w[0] + SEAT.rotated(Vector3.UP, w[1]), w[1]))
	if i in Jobs.PLACES:
		_wares.append(Jobs.stand(folk, i))
		_notices = story.spot(Jobs.where(folk, i), "Read the notices", func() -> void: story.main.menu.board(i), 2.4, func() -> bool: return not story.busy and not story.player.small and not story.player.unarmed and story.offer.is_empty() and story.alive_foes().is_empty())
	var tents: int = q[6].filter(func(b: Array) -> bool: return b[0] == "tent").size()
	_pitch()
	var fort: bool = q[5] == "fort"
	while all.size() < (MANY[q[5]] if not fort else maxi(tents * 2, MANY.fort)):
		var kind: Array = KINDS[rng.randi() % KINDS.size()]
		# A garrison is made of soldiers, and of two or three who cook and mend for them
		var arms: bool = fort and kind[2]
		var r := _body("one%d" % all.size(), "", kind[0], "soldier" if arms else kind[1][rng.randi() % kind[1].size()], rng)
		r.name = _name(kind[0], rng)
		# Most are about all day; some stay in, and two keep the night watch and sleep by day
		r.job = "home" if rng.randf() < 0.14 and not fort else ("watch" if q[5] == "city" and all.size() % 21 == 0 or arms and all.size() % 3 == 0 else "about")
		if r.job == "watch":
			r.off = 12.0
		lodge.call(r)
	if not _choir.is_empty():
		# Two women and two men who have nothing else to do
		for k in 4:
			var man := k > 1
			var free := all.filter(func(r: Dictionary) -> bool: return r.job == "about" and r.post.is_empty() and not r.has("sings") and KINDS.any(func(q: Array) -> bool: return q[0] == r.voice and q[2] == man))
			var r: Dictionary = free[0] if not free.is_empty() else {}
			if r.is_empty():
				var kind: Array = KINDS[[2, 6, 0, 4][k]]
				r = _body("sing%d" % k, _name(kind[0], rng), kind[0], kind[1][k % kind[1].size()], rng)
				r.job = "about"
				lodge.call(r)
			r.off = 0.05 * k
			r.sings = _choir.at[k]


## Whoever comes into a village hears who is looking for help there. The compass and the map show where they stand.
func _tell_who(i: int) -> void:
	var who: Array = Folk.TASKS.map(func(q: Dictionary) -> String: return q.who).filter(func(w: String) -> bool: return Folk.PEOPLE[w][0] == i and not folk.asks(w).is_empty())
	for w: String in who:
		Waysides.know("lead_" + w)
	var names := who.map(func(w: String) -> String: return Director.NAMES[w])
	if names.is_empty() or Time.get_ticks_msec() < _told.get(i, 0):
		return
	_told[i] = Time.get_ticks_msec() + 600000
	var last: String = names.pop_back()
	story.hud.gain("%s here" % (last + " needs help" if names.is_empty() else ", ".join(names) + " and " + last + " need help"), Look.BONE, "subtitles")


## Kaltental's own can be spoken to while there is something to speak of.
func _reach(r: Dictionary) -> void:
	var a: Actor = r.a
	if a == null and r.was == null or a != null and is_same(folk._here.get(r.key), a):
		return
	story.spots.erase(r.spot)
	r.was = a
	r.spot = {}
	if a == null:
		folk.gone(r.key)
		return
	folk.arrived(r.key, a)
	r.spot = story.spot(a, "Speak with %s" % r.name, func() -> void: _talk(r), 2.3, func() -> bool: return is_instance_valid(a) and a.visible and folk.wants(r.key) and not story.busy and not story.player.small and story.offer.is_empty())


func _body(key: String, called: String, voice: String, model: String, rng: RandomNumberGenerator) -> Dictionary:
	if model == "":
		for k: Array in KINDS:
			if k[0] == voice:
				model = k[1][0]
	var r := {"key": key, "name": called, "voice": voice, "model": model, "post": [], "job": "post", "shop": key if Rules.SHOPS.has(key) else "", "off": rng.randf_range(-0.7, 0.7), "n": rng.randi() % 997, "house": -1, "bed": 0, "door": Vector3.ZERO,
		"lane": Vector2(rng.randf_range(-1.3, 1.3), rng.randf_range(-1.3, 1.3)), "pace": rng.randf_range(1.2, 1.6), "a": null, "want": "", "way": [], "spot": {}}
	all.append(r)
	return r


static func _name(voice: String, rng: RandomNumberGenerator) -> String:
	for k: Array in KINDS:
		if k[0] == voice:
			var list := MEN if k[2] else WOMEN
			return list[rng.randi() % list.size()]
	return "Somebody"


func _g(x: float, z: float) -> Vector3:
	return wilds.valley.terrain.ground(Vector3(x, 0, z))


func _by_fire(row: Array) -> Array:
	var p := folk._round_fire(row[0], row[1], row[2])
	for k in 12:
		if (row.size() > 4 or not Folk.PEOPLE.values().has(row)) and not _clear(p):
			p = folk._round_fire(row[0], row[1], row[2] + 0.3 * (k + 1))
	var c := folk._hearth(row[0])
	return [p, atan2(c.x - p.x, c.z - p.z), row[3]]


## In front of the door of a house, looking away from it.
static func door_of(b: Array) -> Vector3:
	var to := Vector3(Valley.door_x(HOUSES[b[0]][1]) if b[0] != "tent" else 0.0, 0, HOUSES[b[0]][0] + (2.15 if b[0] != "tent" else 1.75)).rotated(Vector3.UP, b[3])
	return Paths.it.player.terrain.ground(Vector3(b[1] + to.x, 0, b[2] + to.z))


func _lay_streets(lines: Array) -> void:
	_streets.clear()
	var n := 0
	for l: Array in lines:
		for k in l.size():
			_streets.add_point(n, Vector2(l[k][0], l[k][1]))
			if k > 0:
				_streets.connect_points(n - 1, n)
			n += 1
	for a in n:
		for b in range(a + 1, n):
			if _streets.get_point_position(a).distance_squared_to(_streets.get_point_position(b)) < 64.0:
				_streets.connect_points(a, b)


## Where people stand about: by the fire and the well, before the stalls and doors, at barrels and woodpiles, on their knees at the church.
func _find_haunts(q: Array) -> void:
	_haunts = []
	_fires = []
	for b: Array in q[6]:
		var f := Vector3(sin(b[3]), 0, cos(b[3])) if b[0] != "fire" and b[0] != "torch" else Vector3.ZERO
		var s := Vector3(f.z, 0, -f.x)
		var c := Vector3(b[1], 0, b[2])
		var add := func(at: Vector3, face: float, pose: String, fire := false) -> void:
			(_fires if fire else _haunts).append([_g(at.x, at.z), face, pose])
		match b[0]:
			"fire":
				for k in 7:
					var a := k * TAU / 7.0 + 0.35
					add.call(c + Vector3(sin(a), 0, cos(a)) * (4.6 + 0.5 * (k % 2)), a + PI, ["idle", "talk", "arms_folded", "sit"][k % 4], true)
			"well":
				for k in 3:
					add.call(c + Vector3(sin(k * 2.1), 0, cos(k * 2.1)) * 1.75, k * 2.1 + PI, ["idle", "talk", "lean"][k])
			"stall_0", "stall_1", "stall_2":
				add.call(c + f * 2.3 + s * 0.4, b[3] + PI, "idle")
			"inn":
				for k in 4:
					add.call(c + f * 7.0 + s * (k * 1.5 - 5.2), b[3] + (PI / 2 if k % 2 else -PI / 2), ["talk", "idle"][k % 2], true)
			"church":
				add.call(c + f * 12.6, b[3] + PI, "pray")
			"woodpile", "wooden_crate_01", "wooden_crate_02", "wine_barrel_01":
				if _haunts.size() < 60:
					add.call(c + f * 1.25, b[3] + PI, "kneel_work")
			"house_a", "house_b", "house_c", "house_d":
				if _haunts.size() < 60:
					add.call(c + f * (HOUSES[b[0]][0] + 1.3) + s * 2.75, b[3], ["arms_folded", "idle", "talk"][_haunts.size() % 3])
	for k in range(4, _streets.get_point_count(), 9):
		var p := _streets.get_point_position(k)
		_haunts.append([_g(p.x + 1.7, p.y + 0.9), k * 1.7, "idle"])
	# In a small place the fire is where one goes by day as well
	if _haunts.size() < 14:
		_haunts.append_array(_fires)
	# Nobody has an errand inside the ring or a table, or on somebody else's doorstep
	var free := func(w: Array) -> bool:
		return _clear(w[0]) and _rows.all(func(h: Array) -> bool: return not HOUSES.has(h[0]) or door_of(h).distance_to(w[0]) > 1.2)
	_haunts = _haunts.filter(free)
	_fires = _fires.filter(free)


## Room for a body.
func _clear(p: Vector3) -> bool:
	var at := Vector2(p.x, p.z)
	# A little less than the half metre between a door and its step: far out numbers are only good to a millimetre
	return _walls.all(func(h: Array) -> bool: return not through(h, at, at + Vector2(0.01, 0.0), 0.45))


## A stool that stands here. Whoever sits down by it draws it under them, see Actor.
static func seat(parent: Node, at: Vector3, face: float) -> Node3D:
	var n := Mats.prop("wooden_stool_01", 0.15)
	n.add_to_group("seats")
	parent.add_child(n)
	n.global_position = at
	n.rotation.y = face + 0.3
	n.scale = Vector3.ONE * STOOL
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		m.visibility_range_end = 120.0
	return n


## Where the seat is, seen from the feet of a grown man in the pose "sit", and how large a stool he needs.
const SEAT := Vector3(0, 0, -0.24)
const STOOL := 1.12


## What lies on the counter of a stall.
func _goods(b: Array, things: Array) -> void:
	var root := Node3D.new()
	add_child(root)
	_wares.append(root)
	var at := _g(b[1], b[2])
	for t: Array in things:
		var off := Vector3(t[1], 0.97, 0.62).rotated(Vector3.UP, b[3])
		var n := Mats.prop(t[0], 0.05)
		root.add_child(n)
		n.global_position = at + off
		n.rotation.y = b[3] + t[1] * 2.0
		if t[0] in ["ornate_medieval_mace", "ornate_war_hammer", "wooden_handle_saber", "wooden_axe"]:
			n.rotation = Vector3(PI / 2, b[3], 0)
			n.scale = Vector3.ONE * 0.8
		var low := 0.0
		for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			low = minf(low, (m.global_transform * m.mesh.get_aabb()).position.y - at.y - 0.97)
			m.visibility_range_end = 45.0
		n.position.y -= low


# ---- The singers ----

## What one of them says to whoever has listened.
const SUNG := [
	["granny", "My mother sang the low part. Now I do, and I sing it for both of us."], ["maid", "You stood still for the whole verse. Nobody does that any more. God keep you on the road."],
	["youth", "Was I flat? They say that I was flat. It is the cold, I swear."], ["burgher", "We were eleven last winter. We leave the gaps in the song where they stood."],
	["man_1", "As long as we sing, nobody knocks. That is what we have noticed."], ["man_2", "We only know two verses. The one who knew the third went up the mountain."],
	["woman_1", "Stay for one more, if you can. It is easier when somebody is listening."],
]

var _choir := {}


## Where four people can stand in a half circle by the fire, away from the notices, with nobody else in the way.
func _place_choir(i: int) -> void:
	var c := folk._hearth(i)
	var mid := Jobs.clear(folk, i, [5.4, 6.4], Jobs.where(folk, i))
	var face := atan2(c.x - mid.x, c.z - mid.z)
	var at := []
	for k in 4:
		var a := face + (k - 1.5) * 0.42
		var p := Vector3(mid.x, 0, mid.z) + Vector3(cos(face), 0, -sin(face)) * (k - 1.5) * 0.95 + Vector3(sin(face), 0, cos(face)) * (0.32 if k in [0, 3] else 0.0)
		at.append([_g(p.x, p.z), face - (k - 1.5) * 0.24, "idle"])
	_choir = {"at": at, "mid": mid, "heard": 0.0, "level": 0.0}
	_fires = _fires.filter(func(w: Array) -> bool: return at.all(func(q: Array) -> bool: return q[0].distance_to(w[0]) > 1.7))
	var s := Sound.emitter("carol", -60.0, 60.0)
	s.unit_size = 7.0
	add_child(s)
	s.global_position = mid + Vector3.UP * 1.5
	_wares.append(s)
	_choir.sound = s


## They sing while at least three of them stand there and nobody is fighting.
func _sing(dt: float) -> void:
	if _choir.is_empty() or not is_instance_valid(_choir.sound):
		return
	var there := all.filter(func(r: Dictionary) -> bool: return r.has("sings") and r.a != null and is_instance_valid(r.a) and r.want == "sing" and r.way.is_empty() and r.a.flat_to_point(r.sings[0]) < 0.6)
	var on: bool = there.size() >= 3 and story.inside == "" and story.alive_foes().is_empty()
	_choir.level = move_toward(_choir.level, 1.0 if on else 0.0, dt * 0.5)
	var s: AudioStreamPlayer3D = _choir.sound
	s.volume_db = linear_to_db(maxf(_choir.level * 0.8, 0.0001))
	if not s.playing and _choir.level > 0.0:
		s.play()
	elif s.playing and _choir.level <= 0.0:
		s.stop()
	if _choir.level <= 0.0:
		return
	var t := s.get_playback_position()
	for k in there.size():
		var open := maxf(sin(t * 4.8 + k * 0.5), 0.0) * 0.5 + maxf(sin(t * 2.1 + k), 0.0) * 0.4
		there[k].a.person.say({"viseme_O": open * 0.75 * _choir.level, "viseme_U": (1.0 - open) * 0.45 * _choir.level})
	var key := "carol%d" % _place
	if story.player.global_position.distance_to(_choir.mid) < 9.0 and on and not Waysides.found(key):
		_choir.heard += dt
		if _choir.heard > 12.0:
			Game.state.finds.append(key)
			var n := Waysides.count("carol")
			Game.add_xp(40)
			story.player.hp = minf(story.player.hp + story.player.max_hp * 0.5, story.player.max_hp)
			story.moment("place", _choir.mid, ["Es ist ein Ros entsprungen", "%d of %d places still sing" % [n, Jobs.PLACES.size()], 4.5, Look.BRASS, "music", "A rose has sprung from a tender root, in the middle of the cold winter, when half the night was gone."])
			for line: Array in SUNG:
				var r: Array = there.filter(func(q: Dictionary) -> bool: return q.voice == line[0])
				if not r.is_empty() and not Game.flag("sung_" + line[0]):
					Game.set_flag("sung_" + line[0])
					story.bark(line[0], line[1], r[0].name)
					break
			if n == Jobs.PLACES.size():
				Game.state.points += 1
				story.hud.gain("A skill point", Look.BRASS, "points")
			wilds.save()


# ---- Their day ----

## Where somebody should be now: [a name for it, place, facing, pose]; no place means under their own roof, in bed or not.
func plan(r: Dictionary) -> Array:
	var h := fposmod(hour() + r.off, 24.0)
	# In the night of the late fair nobody goes home before midnight
	if h >= 18.0 and Nights.kept() % Nights.ALL.size() == 7:
		h = maxf(h - 3.0, 18.0)
	r.stands = Vector3.INF
	if h < 6.3 or h >= 21.0:
		return ["bed"]
	if r.has("sings") and h >= 17.4 and h < 20.6:
		r.stands = r.sings[0]
		return ["sing"] + r.sings
	if r.job == "home":
		return ["in"]
	if not r.post.is_empty() and (h < 18.0 or Folk.PEOPLE.has(r.key) or r.shop != ""):
		r.stands = r.post[0]
		return ["post"] + r.post
	if h >= 17.8 and not _fires.is_empty() or h >= 12.0 and h < 12.8 and r.n % 2 == 0 and not _fires.is_empty():
		return _take(r, "fire", int(h >= 19.4), _fires, r.n if h < 19.4 else r.n / 7)
	if _haunts.is_empty():
		return ["in"]
	# From one errand to the next, all day long
	var leg := int(h * 1.35 + r.n * 0.01)
	return _take(r, "at", leg, _haunts, hash(Vector2i(r.n, leg)))


## One errand, one place: the one that was meant or the next that is free, for nobody stands where somebody stands already.
func _take(r: Dictionary, kind: String, leg: int, list: Array, k: int) -> Array:
	var errand := [kind, leg]
	if r.get("errand") != errand:
		r.errand = errand
		r.place = -1
		for go in list.size():
			var at: Vector3 = list[(k + go) % list.size()][0]
			if all.all(func(o: Dictionary) -> bool: return is_same(o, r) or at.distance_to(o.get("stands", Vector3.INF)) > 0.95):
				r.place = (k + go) % list.size()
				break
	if r.place < 0:
		return ["in"]
	r.stands = list[r.place][0]
	return ["%s%d" % [kind, r.place]] + list[r.place]


func asleep(r: Dictionary) -> bool:
	return plan(r)[0] == "bed" and r.a == null


func by_name(key: String) -> Dictionary:
	for r: Dictionary in all:
		if r.key == key:
			return r
	return {}


## Where to look for somebody, and their door if they have gone to bed.
func whereabouts(key: String) -> Vector3:
	if folk.body(key):
		return folk.body(key).global_position
	if Folk.PEOPLE.get(key, [0])[0] == KALTENTAL:
		return story.cast[key].global_position if story.here(key) else Vector3.INF
	var r := by_name(key)
	if r.is_empty():
		return Vector3.INF
	return r.a.global_position if r.a else (r.door if plan(r)[0] in ["bed", "in"] else plan(r)[1])


func _live(p: Vector3) -> void:
	var sight: float = SIGHT[Game.settings.quality]
	var out: Array = []
	for r: Dictionary in all:
		var w := plan(r)
		var housed: bool = w[0] in ["bed", "in"]
		if r.a:
			if not is_instance_valid(r.a):
				r.a = null
				continue
			var d := p.distance_to(r.a.global_position)
			if d > sight + 24.0:
				_away(r)
				continue
			if story.offer.get("a") == r.a or r.has("hails"):
				continue
			if r.has("room"):
				_dwell(r, w[0])
				continue
			if r.has("cover"):
				if w[0] == "bed":
					continue
				_get_up(r)
			if r.way.is_empty() and r.a.rest != "sit":
				r.a._drop(1.0)
			if r.want != w[0]:
				r.want = w[0]
				r.way = _route(r.a.global_position, r.door if housed else w[1], r.lane)
				r.end = [] if housed else [w[2], w[3]]
				_step(r)
			elif housed and r.way.is_empty() and r.a.flat_to_point(r.door) < 1.6:
				if _camps(r):
					_lie_down(r)
					continue
				var o := _house(r)
				if not o.is_empty():
					_come_in(r, o)
					continue
				# Home: the door opens and shuts
				Sound.play_at("door", r.a, -12.0, 1.0, 18.0)
				_away(r)
		elif w[0] == "bed" and _camps(r):
			var d := p.distance_to(r.door)
			if d < sight and (_new < 1.5 or d > 25.0 or not Paths.seen(r.door, 60.0)) and _known(r):
				_embody(r, r.door, 0.0, "idle")
				r.want = "bed"
				_lie_down(r)
		elif not housed:
			var d := p.distance_to(w[1])
			if d < sight:
				# Whoever sells or asks for something is there before the passers-by
				out.append([d - (100.0 if r.job == "post" else 0.0), r, w])
	var room: int = CROWD[Game.settings.quality] - all.filter(func(r: Dictionary) -> bool: return r.a != null).size()
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for o: Array in out.slice(0, maxi(room, 0)):
		_appear(o[1], o[2])
		# One body is a few thousandths of a second: a whole street of them is not put into one picture that somebody sees
		if o[1].a and _new > 1.5 and not story.hud.dark():
			break


## Whether the body has been read from the disk; if not, that begins now.
static func _known(r: Dictionary) -> bool:
	Person.expect([r.model])
	return ResourceLoader.load_threaded_get_status(Person.PEOPLE % r.model) != ResourceLoader.THREAD_LOAD_IN_PROGRESS


## Soldiers sleep in tents, which are open: whoever walks past sees them.
func _camps(r: Dictionary) -> bool:
	return r.house >= 0 and _rows[r.house][0] == "tent"


## Where the straw bed of somebody lies in their tent, as if it stood on a frame of the usual height.
func _pallet(k: int, bed: int) -> Vector3:
	var b: Array = _rows[k]
	return _g(b[1], b[2]) + Vector3(-0.56 if bed == 0 else 0.56, -0.38, 0.0).rotated(Vector3.UP, b[3])


## Two beds of straw in every tent.
func _pitch() -> void:
	for k in _rows.size():
		if _rows[k][0] == "tent":
			for i in 2:
				var m := Mats.building("bedding", 0.0)
				add_child(m)
				m.global_position = _pallet(k, i) + Vector3.UP * 0.42
				m.rotation.y = _rows[k][3]
				_wares.append(m)


func _lie_down(r: Dictionary) -> void:
	var at := _pallet(r.house, r.bed)
	var turn: float = _rows[r.house][3]
	lay(r.a, at, turn)
	r.cover = Mats.building("cover", 0.0)
	add_child(r.cover)
	r.cover.global_position = at + Vector3.UP * 0.58
	r.cover.rotation.y = turn


func _get_up(r: Dictionary) -> void:
	r.cover.queue_free()
	r.erase("cover")
	if r.has("room"):
		var o: Dictionary = Rooms.it.open[r.room]
		stand(r.a, o.node.global_transform * Rooms.beside(o.kind, mini(r.bed, 3)), o.node.global_rotation.y + Rooms.bed(o.kind, mini(r.bed, 3))[1] + PI)
		r.woken = true
		_say_hail(r)
		return
	stand(r.a, r.door, _rows[r.house][3])
	r.want = ""


func _appear(r: Dictionary, w: Array) -> void:
	if not _known(r):
		return
	var at: Vector3 = w[1]
	var walks := false
	if _new > 1.5 and not story.hud.dark() and Paths.seen(at, 60.0):
		# In plain sight nobody comes out of the air, but out of their door, or up the street from where it lies
		var p := story.player.global_position
		var way := [r.door] + _route(r.door, at, r.lane)
		var from := way.filter(func(o: Vector3) -> bool: return o.distance_to(p) < SIGHT[Game.settings.quality] + 10.0 and (o == r.door and r.house >= 0 or o.distance_to(p) > 40.0 or not Paths.seen(o, 60.0)))
		if from.is_empty():
			return
		at = from[0]
		walks = true
	elif r.job == "about" and r.n % 3 > 0:
		# On the way there already
		var from: Array = _haunts[(r.n * 7) % _haunts.size()]
		var way := _route(from[0], at, r.lane)
		for k in range(way.size() / 2, way.size()):
			if way[k].distance_to(story.player.global_position) > 12.0 and not Paths.seen(way[k], 60.0):
				at = way[k]
				walks = true
				break
	_embody(r, at, w[2], "idle" if walks else w[3])
	# Out of a door one comes on top of the steps, however many there are
	if at == r.door:
		r.a._drop(1.0, 2.4)
	r.want = w[0]
	r.way = _route(at, w[1], r.lane) if walks else []
	r.end = [w[2], w[3]]
	if walks:
		_step(r)


func _embody(r: Dictionary, at: Vector3, face: float, pose: String) -> void:
	var a := Actor.make(story.main, r.key, at, face, pose, r.model)
	r.a = a
	if Folk.PEOPLE.has(r.key):
		folk.arrived(r.key, a)
	var words: String = "Speak with %s" % r.name if r.shop == "" else "Talk and trade with %s" % r.name
	r.spot = story.spot(a, words, func() -> void: _talk(r), 2.3, func() -> bool: return is_instance_valid(a) and not story.busy and not story.player.small and story.offer.is_empty())


func _away(r: Dictionary) -> void:
	r.way = []
	for k: String in ["room", "woken", "sat", "spot_in"]:
		r.erase(k)
	if r.a == null:
		return
	story.spots.erase(r.spot)
	if Folk.PEOPLE.has(r.key):
		folk.gone(r.key)
	if r.has("cover"):
		r.cover.queue_free()
		r.erase("cover")
	if is_instance_valid(r.a):
		r.a.queue_free()
	r.a = null
	r.want = ""
	r.way = []
	r.erase("hails")


## Along the streets, each on their own side of them.
func _route(from: Vector3, to: Vector3, lane: Vector2) -> Array:
	var out := []
	if _streets.get_point_count() > 0 and from.distance_to(to) > 9.0:
		var a := Vector2(from.x, from.z)
		var b := Vector2(to.x, to.z)
		for q: Vector2 in _streets.get_point_path(_streets.get_closest_point(a), _streets.get_closest_point(b)):
			var o := _g(q.x + lane.x, q.y + lane.y)
			if q.distance_to(a) > 2.5 and q.distance_to(b) > 2.5 and _clear(o):
				out.append(o)
	out.append(to)
	# From the street to a door or a woodpile the straight way may lie through somebody's parlour
	var way := []
	var at := from
	for q: Vector3 in out:
		for c: Vector2 in _round(Vector2(at.x, at.z), Vector2(q.x, q.z)):
			way.append(_g(c.x, c.y))
		way.append(q)
		at = q
	return way


## The corners by which one gets from here to there round the houses that stand between.
func _round(a: Vector2, b: Vector2, deep := 0) -> Array:
	if deep > 4:
		return []
	var mid := (a + b) / 2.0
	var far := a.distance_to(b) / 2.0 + 22.0
	var walls := _walls.filter(func(h: Array) -> bool: return absf(h[1] - mid.x) < far and absf(h[2] - mid.y) < far)
	for h: Array in walls:
		if not through(h, a, b):
			continue
		var best := []
		var long := INF
		# With some room to the wall, or close by it where something else stands near
		for off: float in [0.9, 0.42]:
			if not best.is_empty():
				break
			var c := _corners(h, off)
			var open := c.map(func(q: Vector2) -> bool: return walls.all(func(o: Array) -> bool: return not through(o, q, q + Vector2(0.01, 0.0))))
			for i in 12:
				var way := [c[i % 4]] if i < 4 else [c[i % 4], c[(i + (1 if i < 8 else 3)) % 4]]
				var at := a
				var l := 0.0
				var free: bool = open[i % 4] and (i < 4 or open[(i + (1 if i < 8 else 3)) % 4])
				for q: Vector2 in way + [b]:
					free = free and not through(h, at, q)
					l += at.distance_to(q)
					at = q
				if free and l < long:
					long = l
					best = way
		if best.is_empty():
			return []
		var out := _round(a, best[0], deep + 1)
		for i in best.size():
			out.append(best[i])
			out.append_array(_round(best[i], best[i + 1] if i + 1 < best.size() else b, deep + 1))
		return out
	return []


## The four corners of a house, so far out from its walls.
static func _corners(h: Array, out: float) -> Array:
	var f := Vector2(sin(h[3]), cos(h[3]))
	var s := Vector2(f.y, -f.x)
	var size: Array = HOUSES[h[0]] if HOUSES.has(h[0]) else THINGS[h[0]]
	var d: float = size[0] + out
	var w: float = size[1] / 2.0 + out
	var c := Vector2(h[1], h[2])
	return [c + f * d + s * w, c + f * d - s * w, c - f * d - s * w, c - f * d + s * w]


## Whether the straight way leads through the walls of a house.
static func through(h: Array, a: Vector2, b: Vector2, out := 0.3) -> bool:
	var f := Vector2(sin(h[3]), cos(h[3]))
	var s := Vector2(f.y, -f.x)
	var c := Vector2(h[1], h[2])
	var size: Array = HOUSES[h[0]] if HOUSES.has(h[0]) else THINGS[h[0]]
	var half := Vector2(size[1] / 2.0 + out, size[0] + out)
	var p := Vector2((a - c).dot(s), (a - c).dot(f))
	var q := Vector2((b - c).dot(s), (b - c).dot(f))
	# Cut the way down to what lies between each pair of walls; what is left is inside
	var from := 0.0
	var to := 1.0
	for k in 2:
		var by := q[k] - p[k]
		if absf(by) < 0.0001:
			if absf(p[k]) >= half[k]:
				return false
			continue
		var x := (-half[k] - p[k]) / by
		var y := (half[k] - p[k]) / by
		from = maxf(from, minf(x, y))
		to = minf(to, maxf(x, y))
	return from < to


func _step(r: Dictionary) -> void:
	if r.way.is_empty():
		return
	# Homeward they do not dawdle
	var pace: float = r.pace * (1.0 if not r.end.is_empty() else 1.3)
	if r.way.size() == 1 and not r.end.is_empty():
		r.a.settle_at(r.way[0], r.end[0], r.end[1], pace)
	else:
		r.a.walk(r.way[0], pace)
		r.a.rest = "idle"


func _physics_process(_dt: float) -> void:
	if story == null or story.hud.in_cinema() or story.inside != "":
		return
	for r: Dictionary in all + _lodged:
		if r.a == null or not is_instance_valid(r.a) or r.way.is_empty() or story.offer.get("a") == r.a:
			continue
		var a: Actor = r.a
		if r.has("room"):
			# Between bedposts and banisters no corner is cut
			if a.flat_to_point(r.way[0]) < 0.25 or a._goal == Vector3.INF:
				r.way.pop_front()
				_step(r)
			continue
		# On to the next corner before this one is quite reached, so that nobody halts at every step
		if a.flat_to_point(r.way[0]) < (1.1 if r.way.size() > 1 else 0.2) or a._goal == Vector3.INF:
			if a._goal == Vector3.INF and a.flat_to_point(r.way[0]) > 1.2 and not r.get("held", false):
				# Something stood in the way: round it by the next point, or give this errand up
				r.held = true
				_step(r)
				continue
			r.held = false
			r.way.pop_front()
			_step(r)


# ---- Words in the street ----

## Whoever he comes close to says good day; whoever has a worry comes to him with it.
func _meet(p: Vector3) -> void:
	var pl := story.player
	if not story.offer.is_empty() or pl.small or story.busy or pl.state != "move" or pl.fighting():
		return
	for r: Dictionary in _kin:
		r.a = story.cast.get(r.key) as Actor if story.here(r.key) else null
		_reach(r)
	for r: Dictionary in all + _kin:
		if r.a == null or not r.a.visible or r.has("cover"):
			continue
		# Nobody greets through a wall
		if (r.house if r.has("room") else -1) != _guest or r.has("room") and absf(p.y - r.a.global_position.y) > 1.5:
			continue
		var d: float = p.distance_to(r.a.global_position)
		var task := folk.asks(r.key)
		if not task.is_empty() and Time.get_ticks_msec() > _declined.get(r.key, 0) and _quiet <= 0.0:
			if d < 13.0 and d > 2.6 and not r.has("hails") and not r.has("room") and (Folk.STAY.has(r.key) == false):
				r.hails = true
				r.a.watch = pl
			if r.has("hails") and d > 2.4:
				if d > 20.0:
					r.erase("hails")
					r.a.watch = null
					r.want = ""
				else:
					r.a.walk(p + (r.a.global_position - p).normalized() * 1.9, 2.0 if d > 6.0 else 1.5)
			elif d < (5.5 if Folk.STAY.has(r.key) or r.has("room") else 3.4):
				_quiet = 12.0
				r.erase("hails")
				if not r.has("room"):
					r.want = ""
				_hail(r, task)
				return
		elif d < 3.3 and _quiet <= 0.0 and Time.get_ticks_msec() > _met.get(r.key, 0):
			_met[r.key] = Time.get_ticks_msec() + 200000
			_quiet = 14.0
			_greet(r)
			return


func _line(r: Dictionary, kind: String) -> Array:
	# The fourteen speak with voices of their own, and what they have to say is written with their tasks
	var v: String = r.voice if TALK.has(r.voice) else ""
	if v == "":
		return []
	var list: Array = TALK[v][kind]
	return list[(r.n + int(hour() * 3.0)) % list.size()]


func _say(r: Dictionary, line: Array) -> void:
	if not line.is_empty() and r.a:
		story.bark(line[0], line[1], r.name)
		r.a.act("talk")


func _greet(r: Dictionary) -> void:
	var armed: bool = not story.player.stowed and r.n % 3 != 1
	var line := _line(r, "axe" if armed else ("eve" if hour() >= 17.5 or hour() < 5.0 else "day"))
	if line.is_empty():
		return
	_say(r, line)
	if armed and not Game.flag("told_stow"):
		Game.set_flag("told_stow")
		story.hud.tip("stow", "Put the axe on your back, or take it in hand again", 8.0)
	if story.player.pace() < 3.2:
		_answer(r)


func _hail(r: Dictionary, task: Dictionary) -> void:
	r.a.look(story.player.global_position)
	_say(r, task.hail)
	r.hails = true
	r.a.halt()
	r.a.watch = story.player
	var k: int = await story.ask(r.a, ["What is it?", "Not now."])
	if k == 0:
		story.bark(REPLY.what[0], REPLY.what[1])
		await get_tree().create_timer(1.5, false).timeout
		if r.a and not story.busy and not story.hud.in_cinema():
			await folk._talk(r.key)
	else:
		_declined[r.key] = Time.get_ticks_msec() + (150000 if k == 1 else 60000)
		if k == 1:
			story.bark(REPLY.no[0], REPLY.no[1])
	_let_go(r)


## Back to what they were doing.
func _let_go(r: Dictionary) -> void:
	r.erase("hails")
	if r.has("room"):
		# In a house they go on from the corner they had come to
		if not r.way.is_empty() and is_instance_valid(r.a):
			_step(r)
	else:
		r.want = ""
	if r.a and is_instance_valid(r.a):
		r.a.watch = null
		if r in _kin:
			r.a.resume()


## A word or two, answered with a key while the right mouse button is held.
func _answer(r: Dictionary) -> void:
	var late := hour() >= 17.5
	var can := ["Wish them %s" % ("a good evening" if late else "a good day"), "Ask for news"]
	if r.shop != "":
		can.append("See what is for sale")
	r.a.halt()
	r.a.watch = story.player
	var k: int = await story.ask(r.a, can)
	_let_go(r)
	if k < 0 or r.a == null:
		return
	r.a.look(story.player.global_position)
	var mine: Array = REPLY[["eve" if late else "good", "news", "trade"][k]]
	story.bark(mine[0], mine[1])
	match k:
		0:
			_say(r, _line(r, "back"))
		1:
			_say(r, _line(r, "news"))
			_heard(r)
		2:
			await get_tree().create_timer(1.2, false).timeout
			story._trade(r.shop)


## He turns to somebody himself.
func _talk(r: Dictionary) -> void:
	r.erase("hails")
	if r.has("cover"):
		var line := _line(r, "bed")
		if not line.is_empty():
			story.bark(line[0], line[1], r.name)
			return
		# Those with a task sit up for him
		_get_up(r)
	if Folk.PEOPLE.has(r.key):
		folk._talk(r.key)
		return
	_met[r.key] = Time.get_ticks_msec() + 200000
	_quiet = 14.0
	var late := hour() >= 17.5
	var rows := [["news", "What is the news here?", "map"]]
	if r.shop != "":
		rows.push_front(["trade", "Show me what you have", "trade"])
	if not story.meet(r.a, r.voice, r.name):
		return
	var line := _line(r, "eve" if late else "day")
	if not line.is_empty():
		await story.say(line[0], line[1])
	var said := await story.converse(r.voice, rows, "Good evening to you" if late else "Good day to you", r.n)
	var last := []
	match said:
		"news":
			last = [REPLY.news, _line(r, "news")]
		"":
			last = [REPLY["eve" if late else "good"], _line(r, "back")]
	for l: Array in last:
		if not l.is_empty():
			await story.say(l[0], l[1])
	story.part()
	_let_go(r)
	if said == "trade":
		story._trade(r.shop)
	elif said == "news":
		_heard(r)


## What there is to know where he asks for news: somebody who needs help, or a place worth a visit.
func _heard(r: Dictionary) -> void:
	var who := folk.tell_of()
	if who != "":
		story.hud.gain("%s in %s is looking for help. It is in the book" % [Director.NAMES[who], folk.village(who)[0]], Look.BONE, "quests")
	elif wilds.ways.hear(["wagon", "camp", "trail"][r.n % 3]) != "" or wilds.ways.point_out():
		story.hud.gain("Marked on the map", Look.BONE, "map")


# ---- Under their roof ----

## Peoples the houses that are furnished, and says good night to whoever comes into a room where somebody sleeps.
func _indoors() -> void:
	var here := {}
	for o: Dictionary in Rooms.it.open.values():
		var k := _row_of(o)
		if k < 0 or not o.ready:
			continue
		here[k] = o
		if _rows[k][0] == "inn" and not o.has("rent"):
			var b := Rooms.bed("inn", 3)
			o.rent = story.spot(o.node.global_transform * (b[0] + Vector3(0, 0.4, -0.9)), "Take a bed. Four coins", _rest.bind(4), 1.5, func() -> bool: return story.offer.is_empty() and not story.busy)
			_rents.append(o)
		if _place == KALTENTAL:
			for r: Dictionary in _lodgers(k):
				if _lodged.all(func(l: Dictionary) -> bool: return l.key != r.key):
					_lodged.append(r)
		for r: Dictionary in all + _lodged:
			if r.house == k and r.a == null and _bound(r) in ["bed", "in"] and _known(r):
				_settle(r, o)
	for o: Dictionary in _rents.duplicate():
		if not is_instance_valid(o.root) or not Rooms.it.open.values().has(o):
			story.spots.erase(o.rent)
			_rents.erase(o)
	for r: Dictionary in _lodged.duplicate():
		if r.has("room"):
			_dwell(r, _bound(r))
		if r.a == null:
			_lodged.erase(r)
	var at := _row_of({"node": Rooms.it.within}) if Rooms.it.within else -1
	if at != _guest:
		_guest = at
		# Whom he has woken goes back to bed when he has gone
		for r: Dictionary in all + _lodged:
			if r.house != at:
				r.erase("woken")
		for r: Dictionary in all + _lodged:
			if at >= 0 and r.house == at and r.has("room") and r.has("cover"):
				var line := _line(r, "bed")
				if not line.is_empty():
					story.bark(line[0], line[1], r.name)
				break


## Kaltental's own who lie in their beds: the story moves them, these are their likenesses.
var _lodged: Array = []
var _rents: Array = []
## The house he is in, as its place among the rows.
var _guest := -1


func _row_of(o: Dictionary) -> int:
	if not is_instance_valid(o.node):
		return -1
	var p: Vector3 = o.node.global_position
	for k in _rows.size():
		if absf(_rows[k][1] - p.x) < 0.2 and absf(_rows[k][2] - p.z) < 0.2 and HOUSES.has(_rows[k][0]) and _rows[k][0] != "tent":
			return k
	return -1


## Where somebody should be: their plan, or for Kaltental's own whether the story has sent them to bed.
func _bound(r: Dictionary) -> String:
	if r.has("abed"):
		return "bed" if (story as Story)._abed.get(r.key, false) else "out"
	return plan(r)[0]


## The furnished house somebody lives in, or {}.
func _house(r: Dictionary) -> Dictionary:
	return Rooms.it.found(_rows[r.house][1], _rows[r.house][2]) if r.house >= 0 else {}


## Somebody is at home when the house is furnished. Who comes only later comes in by the door.
func _settle(r: Dictionary, o: Dictionary) -> void:
	var w := _bound(r)
	var h: MeshInstance3D = o.node
	var late: bool = o.age > 2.0 and (Rooms.it.within == h or story.player.global_position.distance_to(h.global_position) < 11.0)
	var from: Vector3 = Rooms.way(o.kind, Vector3.ZERO)[0]
	if late and Paths.seen(h.global_transform * from, 30.0):
		return
	r.a = Actor.make(story.main, r.key, h.global_transform * from, h.global_rotation.y + PI, "idle", r.model)
	if Folk.PEOPLE.has(r.key):
		folk.arrived(r.key, r.a)
	_come_in(r, o)
	if not late:
		var end: Vector3 = r.way.back()
		r.way = []
		r.a.put(end, h.global_rotation.y + PI, "idle")
		_dwell(r, w)


## Through the door and to where they belong at this hour.
func _come_in(r: Dictionary, o: Dictionary) -> void:
	r.room = o.node.get_instance_id()
	r.a.straight = true
	_say_hail(r)
	_go_in(r, o, _bound(r))


func _go_in(r: Dictionary, o: Dictionary, w: String) -> void:
	var h: MeshInstance3D = o.node
	var from: Vector3 = h.global_transform.affine_inverse() * r.a.global_position
	r.want = w
	var to := Rooms.beside(o.kind, mini(r.bed, 3))
	if w != "bed":
		var taken := (all + _lodged).filter(func(q: Dictionary) -> bool: return not is_same(q, r) and q.get("room", 0) == r.room and q.want == "in").map(func(q: Dictionary) -> int: return q.get("spot_in", -1))
		r.spot_in = range(4).filter(func(i: int) -> bool: return not i in taken).front() if taken.size() < 4 else 3
		to = Rooms.spots(o.kind)[r.spot_in][0]
	r.way = _within(o.kind, from, to).map(func(q: Vector3) -> Vector3: return h.global_transform * q)
	r.end = []
	_step(r)


## From one place in a house to another: back towards the door as far as the two ways differ, and on from there.
static func _within(kind: String, from: Vector3, to: Vector3) -> Array:
	var on := Rooms.way(kind, to)
	if from.z > Rooms.half(kind).y:
		return on
	var back := Rooms.way(kind, from)
	var m := 0
	while m < back.size() - 1 and m < on.size() - 1 and back[m].is_equal_approx(on[m]):
		m += 1
	var out := back.slice(m, -1)
	out.reverse()
	return out + on.slice(m if m == on.size() - 1 and out.is_empty() else m - 1)


## Whoever is within: goes to bed, gets up, goes out.
func _dwell(r: Dictionary, w: String) -> void:
	var o: Dictionary = Rooms.it.open.get(r.room, {})
	if o.is_empty() or not is_instance_valid(o.node) or not is_instance_valid(r.a):
		_away(r)
		return
	if story.offer.get("a") == r.a or story.busy:
		return
	var h: MeshInstance3D = o.node
	if r.want == w and r.way.is_empty():
		if w == "bed" and not r.has("cover") and not r.has("woken"):
			var b := Rooms.bed(o.kind, mini(r.bed, 3))
			var turn: float = h.global_rotation.y + b[1]
			lay(r.a, h.global_transform * (b[0] as Vector3), turn)
			r.cover = Mats.building("cover", 0.0)
			add_child(r.cover)
			r.cover.global_position = h.global_transform * ((b[0] as Vector3) + Vector3.UP * 0.58)
			r.cover.rotation.y = turn
			_say_hail(r)
		elif w == "in" and r.a.rest == "idle" and r.a._goal == Vector3.INF and not r.has("sat"):
			var q: Array = Rooms.spots(o.kind)[r.spot_in]
			r.sat = true
			r.a.put(h.global_transform * (q[0] as Vector3), h.global_rotation.y + q[1], q[2])
		elif w == "out":
			_away(r)
		return
	if r.want == w:
		return
	if r.has("cover"):
		_get_up(r)
	r.erase("sat")
	r.erase("woken")
	if w in ["bed", "in"]:
		_go_in(r, o, w)
	elif r.want != "out":
		r.want = "out"
		var out := Rooms.way(o.kind, h.global_transform.affine_inverse() * r.a.global_position)
		out.reverse()
		r.way = out.slice(1).map(func(q: Vector3) -> Vector3: return h.global_transform * q)
		r.end = []
		_step(r)
	elif r.way.is_empty():
		# On the steps before the door: from here on they go by the streets
		r.erase("room")
		r.a.straight = false
		r.want = ""
		if r.has("abed"):
			_away(r)
		else:
			_say_hail(r)


## What the key offers when he stands before them.
func _say_hail(r: Dictionary) -> void:
	story.spots.erase(r.spot)
	r.spot = {}
	var a: Actor = r.a
	var asleep_: bool = r.has("cover")
	if asleep_ and not Folk.PEOPLE.has(r.key):
		return
	var words: String = "Wake %s" % r.name if asleep_ else ("Speak with %s" % r.name if r.shop == "" else "Talk and trade with %s" % r.name)
	r.spot = story.spot(a, words, func() -> void: _talk(r), 2.3, func() -> bool: return is_instance_valid(a) and not story.busy and not story.player.small and story.offer.is_empty())


## What hangs over the chair at night.
const DAYWEAR := ["skirt", "boots", "apron", "fringe", "mantle", "shawl", "scarf", "hat", "veil", "beanie", "robe", "glove", "cap", "hood", "trousers", "pants"]


static func dress(a: Actor, on: bool) -> void:
	for m: MeshInstance3D in a.person.find_children("*", "MeshInstance3D", true, false):
		var called := (String(m.name) + " " + (m.mesh.resource_name if m.mesh else "")).to_lower()
		if DAYWEAR.any(func(w: String) -> bool: return called.contains(w)):
			m.visible = on
	a.person.mood = {} if on else {"eyeBlinkLeft": 1.0, "eyeBlinkRight": 1.0}
	# Hands stay under the blanket
	for b: String in ["hand_l", "hand_r"]:
		a.person.skeleton.set_bone_pose_scale(a.person.skeleton.find_bone(b), Vector3.ONE * (1.0 if on else 0.02))


## Up and dressed.
static func stand(a: Actor, at: Vector3, face: float) -> void:
	a.set_physics_process(true)
	dress(a, true)
	a.put(at, face, "idle")
	a.person.player.play()


## On the back, head on the pillow, breathing. The head end of a bed that is not turned lies towards -z.
static func lay(a: Actor, bed: Vector3, yaw := 0.0) -> void:
	a.set_physics_process(false)
	a.rest = "knockdown"
	a.person.play("knockdown", 0.0)
	a.person.player.seek(a.person.length("knockdown") - 0.02, true)
	a.person.player.pause()
	a.rotation.y = 0.0
	a.global_position = Vector3(bed.x, bed.y + 0.60, bed.z)
	a.person.force_update_transform()
	# Wherever the fall has carried the body, the hips come to lie in the middle of the bed
	var hips := a.person.bone_position("pelvis")
	var head := a.person.bone_position("head")
	var turn := atan2(head.x - hips.x, head.z - hips.z)
	a.rotation.y = yaw + PI - turn
	a.person.force_update_transform()
	hips = a.person.bone_position("pelvis")
	a.global_position += Vector3(bed.x - hips.x, bed.y + 0.64 - hips.y, bed.z + 0.02 - hips.z)
	dress(a, false)


## A night's sleep, or a rest until the evening.
func _rest(price: int) -> void:
	var k: int = await story.ask(null, ["Sleep until morning", "Rest until evening"])
	if k < 0:
		return
	if Game.state.coins < price:
		story.hud.gain("Not enough coins", Look.DIM, "coins")
		return
	Game.state.coins -= price
	await sleep_until(7.0 if k == 0 else 17.0)


## His own house has one bed, and it is Liesl's. He lies down where he always has.
func lie_down() -> void:
	# Some chapters have a night of their own, and no sleep ends it
	var free: bool = Saga.MISSIONS[mini(Game.state.mission, Saga.MISSIONS.size() - 1)][3] is float
	var k: int = await story.ask(null, ["Sleep until morning", "Rest until evening"] if free else ["Rest for a while"])
	if k < 0:
		return
	if not Game.flag("own_stove"):
		Game.set_flag("own_stove")
		story.bark("matthias", "The bed has got smaller, or I have got older.")
	if free:
		await sleep_until(7.0 if k == 0 else 17.0)
		if k == 0:
			Homestead.slept()
			if Homestead.has("bed"):
				story.hud.gain("Rested: a quarter more experience for a while", Look.BRASS, "hour")
			wilds.save()
	else:
		story.player.control = false
		await story.fade_out(1.0)
		story.player.rest()
		await get_tree().create_timer(0.8).timeout
		story.player.control = true
		await story.fade_in(1.2)
		wilds.save()


## The clock has been moved: everyone is at once where they belong now.
func settle() -> void:
	_new = 0.0


func sleep_until(h: float) -> void:
	story.player.control = false
	await story.fade_out(1.0)
	Game.state.hour += fposmod(h - Game.state.hour, 24.0)
	story.player.rest()
	await get_tree().create_timer(0.8).timeout
	story.player.control = true
	story.hud.banner("Morning" if h < 12.0 else "Evening", "Rested", 3.0, Look.BRASS, "hour")
	await story.fade_in(1.2)
	wilds.save()
