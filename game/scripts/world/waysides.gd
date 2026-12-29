class_name Waysides
extends Node3D
## What lies between the villages outside the valley: camps of the masked, lost wagons, silver, holes in the ice of eleven lakes, tracks that lead
## to an animal people tell stories about, others who are on the road, and the places where one plays for coins. Everything exists only near the player.
## Game.state.finds remembers what is done, Game.state.known what has been seen or heard of, Game.state.records the best of everything.

## name, x, z, who is there, turned by. One of a camp's own name has a chief, and a chief is worth a skill point.
const CAMPS := [
	["The Ash Pit", 77, 4210, ["runner", "runner", "reaver", "marksman"], 0.4], ["Crooked Gallows", -1284, 3660, ["chief_1", "runner", "runner"], 2.2], ["The Salt Thieves", 2668, 2851, ["shield", "reaver", "marksman", "runner"], 4.0],
	["Tinker's Hollow", 2666, 291, ["runner", "runner", "ringer", "reaver"], 1.1], ["Under the Alders", -2812, 2190, ["reaver", "shield", "marksman"], 5.2], ["The Long Watch", -1338, 12123, ["chief_2", "marksman", "runner"], 3.0],
	["Frostgate", -2066, -3370, ["reaver", "reaver", "ringer"], 0.9], ["The Pit Head", -1552, -4219, ["brute", "runner", "runner"], 2.7], ["Karfels Cross", 2524, -3321, ["shield", "shield", "marksman", "ringer"], 1.9],
	["The Hungry Wood", 2211, -7512, ["chief_3", "reaver", "runner"], 4.6], ["Corpse Road", -2510, -9528, ["reaver", "shield", "ringer", "marksman"], 0.2], ["The Last Fire", 772, -12423, ["chief_4", "brute", "marksman"], 3.7],
	["The Broken Shrine", 8870, 3654, ["reaver", "runner", "marksman"], 0.4], ["Widow's Ford", -12189, -6964, ["shield", "runner", "runner"], 2.2], ["The Tollmen", -10542, 9405, ["shield", "shield", "reaver"], 4.0],
	["Black Larches", 5147, -3265, ["ringer", "reaver", "runner", "runner"], 1.1], ["The Empty Sledge", 11491, 7835, ["runner", "runner", "marksman"], 5.2], ["Hangman's Rest", -7235, -1334, ["reaver", "reaver", "marksman"], 3.0],
	["The Bell Thieves", -7778, 3058, ["ringer", "ringer", "shield"], 0.9], ["Cold Kitchen", -9126, -7500, ["brute", "runner"], 2.7], ["The Lime Kiln", 7589, -4679, ["reaver", "marksman", "marksman"], 1.9],
	["Under the Overhang", -5874, 3757, ["brute", "shield", "runner"], 4.6], ["The Straw Men", -12687, 4488, ["runner", "runner", "runner", "ringer"], 0.2], ["Three Crosses", 11963, 11544, ["shield", "reaver", "ringer"], 3.7],
	["The Wet Camp", 4937, 1250, ["reaver", "runner", "shield"], 5.0], ["The Last Milestone", -10549, 2791, ["brute", "reaver", "marksman"], 1.5],
]
## A wagon that never arrived, and what somebody was carrying: x, z, turned by, from whom, what is written.
const WAGONS := [
	[-394, 3014, 0.7, "From a sergeant to his wife", "They have paid us off with a sack of copper and a horse that has three legs. I am coming home on the fourth. Keep the bench by the stove free."],
	[2722, -420, 2.1, "From a schoolmaster", "I have taught the children to count to one hundred. The village has forty-one people. I thought it better that they should be ready for more."],
	[250, -3032, 4.4, "From a girl to her godmother", "You asked what I wish for. I wish that he would stop bringing presents. Every shoe he fills is somebody's who does not need shoes any more."],
	[-3282, 941, 1.0, "From a toll-keeper", "Nobody has passed the gate for nine days, and every morning it stands open. I have written down the toll all the same."],
	[-2792, -2699, 5.6, "From a miner", "We broke through into an older mine. The lamps were still burning in it. We have closed it again and told the owner that the vein ran out."],
	[2236, 8431, 3.3, "From a bride", "Do not come to the wedding by the lake road. Come over the hill, even if it takes a day longer. I shall wait. I am good at it by now."],
	[-787, 8970, 0.2, "From a parish clerk", "The bishop's man came for the baptism book. He knew every name in it before he had opened it. I have given him a copy, and I have changed the names."],
	[1379, -8217, 2.8, "From a guide", "I took eleven over the pass, and I counted twelve all the way. At the inn there were eleven again. Do not hire me before spring."],
	[589, 12480, 1.6, "From a grandmother", "The gingerbread is for the little ones, the honey is for you, and the knife is for whoever comes to the door in a mitre."],
	[-134, 12847, 4.9, "Never sent", "My son, the war is over, they say. They rang the bells. I have aired your room. I air it every day. It is no trouble."],
	[12568, -4005, 0.4, "From a glassblower", "I have made the window for your chapel. It shows the saint with his sack. On the way here somebody has scratched out the eyes, from the inside of the crate."],
	[7444, 8300, 2.2, "From a drummer to his mother", "I still have the drum, but I use it to carry turnips. Nobody has asked me to play since the peace. Please do not throw away my small shoes."],
	[5121, -8755, 4.0, "From a customs clerk", "Item, one sack, brought over the border by a man without papers. It moved. I wrote down 'poultry', for I have four children."],
	[-5584, -5422, 1.1, "From a midwife", "It is a boy, and he is loud. I have told them to bake nothing sweet until he is baptised. They laughed. Please come and be stern with them."],
	[12888, -10396, 5.2, "From a salt carter", "The road through the narrow valley is open again. I do not know who opened it. There is not one shovel mark in the snow."],
	[-7166, 3583, 3.0, "From an apprentice", "Master, I have finished the lock, as you asked, and it cannot be opened from outside. You did not say why the nursery needs one."],
	[-12073, -2478, 0.9, "From two sisters", "We have divided the house. Anna has the side with the stove and I have the side with the window. On Christmas Eve we shall leave the door between them open."],
	[12247, 10577, 2.7, "To whoever finds this", "The horse went home by herself, so she knew something. I am going after her on foot. The cheese is good. Do take it."],
]
## Where silver shows in the rock.
const SEAMS := [
	[2304, -7204], [452, -12902], [1324, 10953], [-1616, 11739], [-1044, -3991], [-113, 2018], [1582, -3564], [621, -2377], [1176, 6678], [2159, 3822], [-2038, -8837], [-998, -6439], [2173, -7917], [340, 7111],
	[-2215, -9132], [431, -1928], [2111, 4280], [2394, -4378], [1069, 11493], [1534, 7207], [-2387, -3273], [519, 4603], [-638, 12544], [-1607, 3756], [-2900, 2538], [-418, 7895], [-1833, -105], [-2055, 4131],
	[2976, 177], [-270, 3424], [97, -7751], [-454, -3558], [-2143, -174], [2726, 2185], [2566, 2514], [3089, -133], [1293, -10248], [-3236, -1688], [-961, -5696], [-3380, 611],
	[-7277, 3867], [-8039, 11706], [-7853, -125], [6165, -8884], [-12449, -9746], [10882, 12257], [8972, -6010], [-9749, 1621], [5136, -3227], [6638, 1950], [8404, -6270], [-7564, -5568], [-7191, 7845], [7388, 7469],
	[12805, -4546], [-10112, -12307], [-12040, -1974], [-10304, 9805], [12681, -11650], [9892, -11050], [9299, 4566], [4737, -8803], [-6683, 12434], [5619, 7041], [-6793, -11773], [7677, 10897], [-12683, -8977], [-12613, -485],
	[-11526, 8915], [12394, 10552], [-7946, 7067], [-11192, -5158], [7493, 8174], [-7719, 3094], [-11100, 427], [-11570, 3021], [10979, -7702], [-10039, 829], [-7350, 8341], [8107, 1146], [12235, 11397], [-5078, -11221],
	[-10004, 5207], [12615, -7575],
]
## Holes in the ice: x, z, which water (see Angling.WATERS).
const HOLES := [
	[-1149.0, 6364.4, 1], [-1690.8, 6611.8, 1], [-1746.8, 6053.5, 1], [-1219.0, 5764.5, 1], [3521.2, 6648.1, 2], [3080.9, 6789.2, 2], [2974.7, 6364.1, 2], [3419.1, 6181.1, 2], [1760.3, -6357.8, 3], [1307.9, -6171.6, 3],
	[1260.6, -6618.1, 3], [1679.1, -6837.7, 3], [-1238.5, -8984.5, 4], [-1605.0, -8835.0, 4], [-1650.0, -9198.7, 4], [-1294.9, -9392.4, 4], [-3083.2, 2218.4, 5], [-3453.0, 2361.6, 5], [-3534.1, 1984.5, 5], [-3153.4, 1823.5, 5],
	[-11015.8, 2682.0, 6], [-11326.0, 2766.1, 6], [-11384.2, 2318.0, 6], [-11074.0, 2233.9, 6], [-7772.8, 9354.0, 7], [-8060.3, 9311.9, 7], [-8027.2, 8946.0, 7], [-7739.7, 8988.1, 7],
	[-9382.6, -2657.3, 8], [-9623.4, -2805.6, 8], [-9517.4, -3142.7, 8], [-9276.6, -2994.4, 8], [11516.7, 3621.6, 9], [11265.0, 3322.8, 9], [11483.3, 2978.4, 9], [11735.0, 3277.2, 9],
	[9035.2, 7967.4, 10], [8822.3, 7699.3, 10], [9164.8, 7532.6, 10], [9377.7, 7800.7, 10], [10612.4, -4685.9, 11], [10550.1, -5025.2, 11], [10787.6, -5114.1, 11], [10849.9, -4774.8, 11],
]
const LAKES := ["The lake of Kaltental", "The Moosheim water", "The Long Mere", "The Karfels tarn", "The Kar lake", "The Alder water",
	"The Silver Water", "Erlau Mere", "The Mist Lake", "Falkenau Water", "The Moor Eye", "Glass Tarn"]
## Tracks: which animal (see Beast.KINDS), where they lead, and what is to be seen at each turn of the way.
const TRAILS := [
	["widow", [[-933, 83], [-1003, 57], [-1076, 40], [-1149, 24], [-1221, 1]], ["A deer, alone, and heavier than a hind ought to be. She drags the left hind foot.", "Grey hair on the bark. She is old enough to know what a road is.", "The bed is still warm. She lay here with her head towards you."]],
	["embers", [[1696, 7389], [1771, 7382], [1846, 7378], [1921, 7371], [1996, 7366]], ["Small, light, one foot set before the other. A fox. The hair in the print is black.", "Feathers, and hardly any blood. A clean worker.", "He has doubled back in his own prints, to laugh at somebody. He is close."]],
	["hubertus", [[-786, -6799], [-720, -6835], [-655, -6873], [-590, -6910], [-526, -6949]], ["A stag. You could set a bowl of soup into each of these.", "He has rubbed his antlers here, higher than you can reach. The bark smells of incense.", "Every other animal has gone round this place. Bend low now."]],
	["grimm", [[-2848, 2205], [-2877, 2274], [-2911, 2341], [-2940, 2410], [-2980, 2473]], ["A wolf, as broad as a hand with the fingers spread. Two smaller ones step in his prints.", "A sheep collar, bitten through. The bell on it has been swallowed.", "They have stopped going round things. They know that you are here."]],
]
## Contests: x, z, facing.
const RINKS := [[280.0, 129.0, -2.0], [-3150.0, 2100.0, 0.0], [1700.0, -6500.0, 3.14], [-11164.0, 2396.0, 0.40], [11538.0, 3196.0, 0.40]]
const BUTTS := [[-365.9, 2502.7, 2.8], [574.8, -2710.9, -0.1], [-3442.0, -174.7, 1.2], [-12720.3, 3802.1, 1.11], [9806.5, 4198.8, 4.01], [12839.5, 11299.1, 0.79]]
## Rings for bare hands behind the inns: x, z, the side on which one climbs in. Who waits there is in Bout.MEN.
const BOUTS := [[3285.4, 318.3, 2.484], [-271.6, 2520.6, -2.224], [670.7, -2676.2, 1.51], [925.7, 5159.9, -0.263]]
## Rides: name, road, the post where they begin.
const RIDES := [["The Saint Leonard's Ride", 3, 12], ["The Salt Post", 5, 8], ["The Frozen Mile", 15, 30], ["The Watchman's Round", 12, 20],
	["The Bog Gallop", 25, 20], ["The Silversmiths' Race", 38, 20], ["The Ford Ride", 70, 20]]
## Others on the road: who, what they say, what they want, what they say to that.
## Downhill on a horn sledge: [name, road, first point, which way along the road, seconds a hundred metres for gold].
const RUNS := [["The Monk's Fall", 2, 66, -1, 7.8], ["The Woodcutters' Way", 0, 50, 1, 6.4], ["The Pilgrims' Slide", 21, 47, -1, 6.6], ["The Salt Drop", 7, 105, -1, 6.8],
	["The Miners' Way Down", 60, 235, -1, 6.8], ["The Karfels Chute", 31, 98, 1, 6.8], ["The Copper Run", 48, 188, -1, 7.0]]

const WANDERERS := [
	["man_2", "You would not have something to eat? I would not ask, if it were only for me.", "food", ["man_2", "God see you for it. There was a wagon beside the road back there, if you want to know. Nobody was with it."]],
	["woman_1", "Please, have you a flask of something? My brother is lying in the barn, and he does not stop shaking.", "flask", ["woman_1", "I will tell him a stranger gave it. He likes strangers. He used to."]],
	["man_1", "I have walked since Sunday, and I cannot feel my hands. Something strong, if you have it?", "drink", ["man_1", "That goes all the way down. Listen. There are masks round a fire, off the road. I saw the smoke. Go wide of it."]],
	["man_2", "Good evening. If that is what it is.", "", []],
	["woman_1", "Do not mind me. I only walk faster when I hear somebody behind me.", "", []],
	["man_1", "There are tracks up there that I have never seen the like of. And I was born here.", "", []],
	["man_2", "Forty years I have walked this road, and it has never once been downhill.", "", []],
	["woman_1", "Is it still Christmas where you come from? Here it does not stop.", "", []],
]

var story: Director
var player: Player
var valley: Valley
var wilds: Wilds
## What stands at the moment, by its key: {"root", "spots"}
var _up := {}
var _t := 0.0
var _prints := {}
var _read := {}
var _asleep := {}
var _next := 70.0
var _met := {}
var _who: Actor
var _row := []
var _way := []
var _way_i := 0
var _hailed := false
var _marks := []
var contest: Contest


## Where nothing may grow: x, z, metres.
static func clearings() -> Array:
	var out := []
	for c: Array in CAMPS:
		out.append([c[1], c[2], 15.0])
	for s: Array in steads():
		out.append([s[1], s[3], s[4] + 1.0])
	for s: Dictionary in Director.stages().values():
		if s.r > 0.0:
			out.append([s.to[0], s.to[1], s.r])
	for w: Array in WAGONS:
		out.append([w[0], w[1], 6.0])
	for s: Array in SEAMS:
		out.append([s[0], s[1], 2.5])
	for h: Array in Herbs.all():
		out.append([h[0], h[1], 2.0])
	for c: Array in Country.all():
		out.append([c[0], c[1], Country.ROOM.get(c[2], 2.0)])
	for q: Array in TRAILS:
		for p: Array in q[1]:
			out.append([p[0], p[1], 2.0])
	for b: Array in BUTTS:
		for i in 9:
			out.append([b[0] + sin(b[2]) * i * 6.0, b[1] + cos(b[2]) * i * 6.0, 7.0])
	return out


## Beside the roads: [name, x, height, z, how wide, kind, things, facing, [x, z] of what is to be done there], from tools/make_steads.py.
static var _steads := []
## All bells, as the valley has them.
static var bells := []


static func steads() -> Array:
	if _steads.is_empty():
		_steads = JSON.parse_string(FileAccess.get_file_as_string("res://assets/land/steads.json"))
	return _steads


static func found(key: String) -> bool:
	return key in Game.state.finds


static func count(kind: String) -> int:
	return Game.state.finds.filter(func(k: String) -> bool: return k.begins_with(kind)).size()


static func best(key: String) -> float:
	return float(Game.state.records.get(key, 0.0))


## Keeps the larger of two; true when it is a new one.
static func record(key: String, v: float) -> bool:
	if v <= best(key):
		return false
	Game.state.records[key] = snappedf(v, 0.01)
	return true


static func know(key: String) -> void:
	if not key in Game.state.known:
		Game.state.known.append(key)


## Everything on the map that he has seen or heard of: [x, z, icon, done, name], and for what stands beside the roads its kind and size.
static func signs(only_known := false) -> Array:
	var out := []
	for i in CAMPS.size():
		if "camp%d" % i in Game.state.known:
			out.append([CAMPS[i][1], CAMPS[i][2], "camp", found("camp%d" % i), CAMPS[i][0]])
	for i in WAGONS.size():
		if "wagon%d" % i in Game.state.known:
			out.append([WAGONS[i][0], WAGONS[i][1], "letter", found("wagon%d" % i), "Lost wagon"])
	for i in TRAILS.size():
		if "trail%d" % i in Game.state.known:
			out.append([TRAILS[i][1][0][0], TRAILS[i][1][0][1], "paw", found("trail%d" % i), "Tracks" if not found("trail%d" % i) else String(Beast.KINDS[TRAILS[i][0]].name)])
	for q: Array in [["rink", RINKS, "stock", "Ice-stock"], ["butts", BUTTS, "target", "Shooting match"], ["bout", BOUTS, "fist", "Fist fight"]]:
		for i in q[1].size():
			if "%s%d" % [q[0], i] in Game.state.known:
				out.append([q[1][i][0], q[1][i][1], q[2], false, q[3]])
	if Falls.KEY in Game.state.known:
		out.append([Falls.AT.x, Falls.AT.y, "spring", found(Falls.KEY), "The Veil"])
	for i in RIDES.size():
		if "ride%d" % i in Game.state.known:
			var at := _post(i)
			out.append([at.x, at.z, "horseshoe", false, RIDES[i][0]])
	for i in RUNS.size():
		if "run%d" % i in Game.state.known:
			var at := _start(i)
			out.append([at.x, at.z, "sledge", false, RUNS[i][0]])
	for i in steads().size():
		var s: Array = steads()[i]
		if "stead%d" % i in Game.state.known or not only_known and Fog.seen(s[1], s[3]):
			out.append([s[1], s[3], STEADS[s[5]][0], found("stead%d" % i), s[0], s[5], 9.5])
	if only_known:
		return out
	for i in Country.all().size():
		var c: Array = Country.all()[i]
		if Fog.seen(c[0], c[1]):
			out.append([c[0], c[1], Country.KINDS[c[2]][0], found("land%d" % i), Country.KINDS[c[2]][1], c[2], 7.0])
	return out


## The nearest place that is not on his map, for whoever pays for the beer: [x, z, name], or nothing if he has seen them all.
static func rumour(from: Vector2) -> Array:
	var best := []
	var near := INF
	var all: Array = CAMPS.map(func(q: Array) -> Array: return [q[1], q[2], q[0]]) + steads().map(func(q: Array) -> Array: return [q[1], q[3], q[0]]) + bells.map(func(q: Array) -> Array: return [q[1], q[3], q[0]])
	for q: Array in all:
		var d := from.distance_to(Vector2(q[0], q[1]))
		if d < near and not Fog.seen(q[0], q[1]):
			near = d
			best = q
	return best


static var _roads := []


static func road(i: int) -> Array:
	if _roads.is_empty():
		_roads = JSON.parse_string(FileAccess.get_file_as_string("res://assets/land/wide.json")).roads
	return _roads[i]


static func _post(i: int) -> Vector3:
	var a: Array = road(RIDES[i][1])[RIDES[i][2]]
	return Vector3(a[0], 0, a[1])


static func _start(i: int) -> Vector3:
	var a: Array = road(RUNS[i][1])[RUNS[i][2]]
	return Vector3(a[0], 0, a[1])


func at(x: float, z: float) -> Vector3:
	return valley.terrain.ground(Vector3(x, 0, z))


func _on_road() -> bool:
	return Game.state.mission >= 1 and not story.busy and contest == null and not player.unarmed


func _physics_process(dt: float) -> void:
	_t -= dt
	if player == null:
		return
	if _t > 0.0:
		return
	_t = 0.25
	_built = false
	if story.inside == "" and player.global_position.y > -50.0 and not story.hud.in_cinema():
		Fog.recall()
		Fog.walk(player.global_position)
	var out: bool = Game.state.mission >= 1 and story.inside == "" and not story.chasing and not story.quiet and player.global_position.y > -50.0
	if not out or story.hud.in_cinema():
		return
	var p := player.global_position
	_marks = []
	var sight := 1.6 if Game.has("y3") else 1.0
	for i in CAMPS.size():
		_camp(i, p)
	for i in WAGONS.size():
		var w: Array = WAGONS[i]
		_thing("wagon%d" % i, w[0], w[1], 190.0, p, _wagon.bind(i))
		_mark("wagon%d" % i, "wagon", w[0], w[1], 130.0 * sight, p)
	for i in steads().size():
		_stead(i, p, sight)
	for i in SEAMS.size():
		if not 1000 + i in Game.state.chests:
			_thing("seam%d" % i, SEAMS[i][0], SEAMS[i][1], 130.0, p, _seam.bind(i))
			if Game.has("s3") or Nights.on(5):
				_marks.append(["seam", Vector3(SEAMS[i][0], p.y, SEAMS[i][1]), 600.0 if Nights.on(5) else 90.0])
	for i in Herbs.all().size():
		var h: Array = Herbs.all()[i]
		var d := Vector2(h[0] - p.x, h[1] - p.z).length()
		if d < 170.0:
			_thing("herb%d" % i, h[0], h[1], 90.0, p, func(root: Node3D, spots: Array) -> void: Herbs.grow(root, spots, i, self))
			if d < 45.0 * sight and not found("herb%d" % i):
				_marks.append(["herb", Vector3(h[0], p.y, h[1]), 1e9])
	Country.step(self, p, sight)
	for i in HOLES.size():
		var h: Array = HOLES[i]
		_thing("hole%d" % i, h[0], h[1], 150.0, p, func(root: Node3D, spots: Array) -> void: spots.append(wilds.hole(Vector3(h[0], valley.terrain.ground(Vector3(h[0], 0, h[1])).y, h[1]), Vector3.RIGHT, root, h[2])))
		if Game.owns("hook"):
			_marks.append(["hole", Vector3(h[0], p.y, h[1]), 420.0])
	for i in TRAILS.size():
		_trail(i, p, sight)
	Sheets.step(self, p)
	if not Dog.ours():
		var g := Dog.grave()
		_mark(Dog.KEY, "trail", g.x, g.z, 240.0 * sight, p)
	for i in RINKS.size():
		_thing("rink%d" % i, RINKS[i][0], RINKS[i][1], 150.0, p, _rink.bind(i))
		_mark("rink%d" % i, "rink", RINKS[i][0], RINKS[i][1], 260.0, p)
	for i in BUTTS.size():
		_thing("butts%d" % i, BUTTS[i][0], BUTTS[i][1], 170.0, p, _butts.bind(i))
		_mark("butts%d" % i, "butts", BUTTS[i][0], BUTTS[i][1], 200.0, p)
	for i in BOUTS.size():
		_thing("bout%d" % i, BOUTS[i][0], BOUTS[i][1], 110.0, p, _bout.bind(i))
		_mark("bout%d" % i, "bout", BOUTS[i][0], BOUTS[i][1], 160.0, p)
	for i in RIDES.size():
		var q := _post(i)
		_thing("ride%d" % i, q.x, q.z, 170.0, p, _ride_post.bind(i))
		_mark("ride%d" % i, "ride", q.x, q.z, 200.0, p)
	for i in RUNS.size():
		var q := _start(i)
		_thing("run%d" % i, q.x, q.z, 170.0, p, _run_post.bind(i))
		_mark("run%d" % i, "run", q.x, q.z, 260.0, p)
	if contest and contest.has_method("mark"):
		_marks = [contest.mark()]
	_wander(0.25, p)


func marks() -> Array:
	return _marks


## Shows on the compass from so far, or from anywhere once somebody has told him of it.
func _mark(key: String, kind: String, x: float, z: float, far: float, p: Vector3) -> void:
	if found(key):
		return
	var d := Vector2(x - p.x, z - p.z).length()
	if d < far:
		know(key)
	if d < far or "heard" + key in Game.state.known and d < 2500.0:
		_marks.append([kind, Vector3(x, p.y, z), 1e9])


## Builds a place when he comes near, and takes it away behind him.
var _built := false


func _thing(key: String, x: float, z: float, far: float, p: Vector3, build: Callable) -> void:
	var d := Vector2(x - p.x, z - p.z).length()
	if d < far and not _up.has(key):
		# One at a time, unless he already stands before it
		if _built and d > 60.0:
			return
		_built = true
		var root := Node3D.new()
		add_child(root)
		var spots := []
		_up[key] = {"root": root, "spots": spots}
		var since := Time.get_ticks_msec()
		build.call(root, spots)
		Mats.waited(key, since)
	elif d > far + 40.0 and _up.has(key):
		_down(key)


func _down(key: String) -> void:
	for s: Dictionary in _up[key].spots:
		story.spots.erase(s)
		if s.at is Actor and is_instance_valid(s.at):
			s.at.queue_free()
	_up[key].root.queue_free()
	_up.erase(key)


# ---- Camps ----

func _camp(i: int, p: Vector3) -> void:
	var c: Array = CAMPS[i]
	var key := "camp%d" % i
	var live := "far%d" % i
	var here: Vector3 = at(c[1], c[2])
	var d := p.distance_to(here)
	_thing(key, c[1], c[2], 260.0, p, _pitch.bind(i))
	_mark(key, "camp", c[1], c[2], 170.0, p)
	if found(key):
		return
	if d < 170.0 and not wilds._live.has(live):
		Person.expect(c[3].map(func(k: String) -> String: return Rules.foe(k).who))
	if d < 130.0 and not wilds._live.has(live) and (story.hud.dark() or not Paths.seen(here)):
		wilds._spawn(live, c[3], here, 4.6)
	elif d > 185.0 and wilds._live.has(live):
		wilds._leave(live)
	elif wilds._live.has(live) and wilds._all_dead(wilds._live[live]):
		wilds._live.erase(live)
		Game.state.finds.append(key)
		story.moment("deed", null, [c[0], "Camp cleared", 3.0, Look.BRASS, "camp"])
		Sound.play("victory", -4.0)
		Game.add_xp(80)
		Game.add_ore(3)
		Game.add_coins(6)
		if c[3].any(func(k: String) -> bool: return k.begins_with("chief")):
			Game.state.points += 1
			story.hud.gain("Their chief is dead. A skill point", Look.BRASS, "points")
		wilds.save()
	elif wilds._live.has(live) and d < 65.0 and not _met.has(key):
		_met[key] = true
		story.moment("place", here, [c[0], "Percht camp", 2.4, Color("d06a48")])


func _pitch(root: Node3D, spots: Array, i: int) -> void:
	var c: Array = CAMPS[i]
	var mid: Vector3 = at(c[1], c[2])
	var turn: float = c[4]
	Fire.make(root, mid + Vector3.UP * 0.2, 1.0, 5.0, 22.0, true, true)
	valley.place("stone_fire_pit", mid, 0.0, 1.0, -1, 0.3, true, root)
	# Tents with their mouths to the fire, stakes on the side the road comes from
	for q: Array in [["tent", 8.6, 0.0], ["tent", 8.9, 1.15], ["tent", 9.2, -1.2], ["spikes", 11.5, 2.5], ["spikes", 11.5, 3.2], ["spikes", 11.8, 3.9], ["effigy", 7.5, 2.1], ["cage", 8.0, -2.2], ["woodpile", 6.8, 1.75]]:
		if q[0] == "cage" and i % 3 == 1 or q[0] == "effigy" and i % 2 == 1:
			continue
		var a: float = turn + q[2]
		var o: Vector3 = at(mid.x + sin(a) * q[1], mid.z + cos(a) * q[1])
		valley.build([q[0], o.x, o.y, o.z, a + PI], root)
	for q: Array in [["wine_barrel_01", 6.7, 0.55, 0.9], ["wooden_crate_01", 6.4, 0.68, 0.9], ["wooden_crate_02", 6.9, -0.62, 0.9]]:
		var a: float = turn + q[2]
		valley.place(q[0], at(mid.x + sin(a) * q[1], mid.z + cos(a) * q[1]), a, q[3], -1, 0.5, true, root)
	var a2 := turn - 0.5
	var spot: Vector3 = at(mid.x + sin(a2) * 5.6, mid.z + cos(a2) * 5.6)
	var chest := valley.place("treasure_chest", spot, a2 + PI, 1.0, -1, 0.3, true, root)
	var key := "chest%d" % i
	if found(key):
		lift(chest, true)
	spots.append(story.spot(spot, "Open the chest", func() -> void:
		if not found("camp%d" % i):
			story.hud.gain("The camp still has teeth.", Look.DIM, "camp")
			return
		Game.state.finds.append(key)
		_open(chest, 4, 7), 2.2, func() -> bool: return not found(key) and _on_road()))


## The lid goes back on its hinges; on one that was emptied before, it is back already.
static func lift(chest: Node3D, at_once := false) -> void:
	var lid := chest.find_child("treasure_chest_lid", true, false) as Node3D
	if at_once:
		lid.rotation.x = -1.75
		return
	var tw := lid.create_tween()
	tw.tween_interval(0.25)
	tw.tween_property(lid, "rotation:x", -1.75, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _open(chest: Node3D, ore: int, coins: int, sheet := true) -> void:
	var k := 2 if Game.has("s5") else 1
	await player.reach("open", 1.5, chest.global_position, 1.0)
	lift(chest)
	Sound.play_at("chest", player, 0.0)
	Fx.glow(player, chest.global_position + Vector3.UP, Look.BRASS, 3.0, 1.2)
	Game.add_ore(ore * k)
	Game.add_coins(roundi(coins * k * (1.5 if Nights.on(2) else 1.0)))
	Game.add_xp(30)
	if sheet:
		Sheets.search(self)
		story.moment("thing", chest)
	wilds.save()


# ---- Beside the roads ----

## Kinds of places: sign on the map, what can be done there, and who has taken it over.
const STEADS := {
	"farm": ["house", "Speak with the farmer"], "cottage": ["house", "Speak with them"], "chapel": ["cross", "Pray"], "fire": ["ember", "Warm yourself"], "wood": ["hammer", "Speak with the woodcutter"],
	"digging": ["ore", "Search the ore cart"], "graves": ["names", "Read the crosses"], "burnt": ["pyre", "Open the chest"], "barricade": ["camp", "Open the chest"], "tower": ["lock", "Open the chest"],
}
const GUARDS := {
	"burnt": [["runner", "reaver"], [], ["runner", "runner", "ringer"], []], "barricade": [["reaver", "shield", "runner"], ["marksman", "reaver", "runner"], ["shield", "ringer", "runner", "runner"]],
	"tower": [["marksman", "marksman"], ["marksman", "shield"], ["reaver", "marksman", "runner"]], "graves": [[], [], ["gravekeeper", "gravekeeper"]],
}
## Who lives there: body, and what they say when they are spoken to.
const HOSTS := [
	["farmer_a", ["man_1", "Come in out of the wind. No? Then take this with you, it is only going stale."]], ["wife_a", ["woman_1", "You have the look of somebody who has not eaten. Here. Do not argue."]],
	["farmer_b", ["man_2", "We keep the light in the window until Epiphany. My wife says it is for the lost ones. I say it is for thieves."]], ["wife_b", ["woman_1", "They went by last night, forty of them, and not one looked at the house. I had put out the milk."]],
	["man_1", ["man_1", "The bishop's day is past, and nobody has filled a shoe in this house. We are quite glad of it."]], ["farmer_a", ["man_1", "I have two cows, one stove, and nine people. Somebody always has to sleep beside the cow."]],
	["wife_a", ["woman_1", "My boy hears bells that nobody is ringing. Take this, and if you pass a church, light one for him."]], ["farmer_b", ["man_2", "If you are going far, keep to the road. What lies beside it is mostly holes and mostly hungry."]],
]
const CREW := [["farmer_b", ["man_2", "Fir burns quick and beech burns long, and wet wood only makes you cry. Have some bolts, I cut them out of ash."]], ["man_2", ["man_2", "We were four. Then three. We have stopped counting out loud."]], ["farmer_a", ["man_1", "Mind the axe. Not mine. Yours. Where did you get such a thing?"]]]
const CROSSES := ["Here lie the nine of the lower mill. They shared one coat.", "Ursula, aged four. She was not afraid of the dog.", "A stranger. He gave his bread away and would not say why.", "Hans and Hans, father and son, of the same fever, within the hour.",
	"She outlived three armies.", "Nobody knows. God does. We have dug it deep all the same.", "He asked to lie where he could hear the road."]


func _stead(i: int, p: Vector3, sight: float) -> void:
	var s: Array = steads()[i]
	var d := Vector2(s[1] - p.x, s[3] - p.z).length()
	if d > 260.0:
		return
	var key := "stead%d" % i
	if d < 170.0 * sight:
		know(key)
	_thing(key, s[1], s[3], 165.0, p, _settle.bind(i))
	var guards: Array = GUARDS[s[5]][i % GUARDS[s[5]].size()] if GUARDS.has(s[5]) else []
	var live := "watch%d" % i
	if not guards.is_empty() and not found(live):
		var here := at(s[1], s[3])
		if d < 160.0 and not wilds._live.has(live):
			Person.expect(guards.map(func(k: String) -> String: return Rules.foe(k).who))
		if d < 125.0 and not wilds._live.has(live) and (story.hud.dark() or not Paths.seen(here)):
			wilds._spawn(live, guards, here - Vector3(sin(s[7]), 0, cos(s[7])) * -4.5, 2.4)
		elif d > 180.0 and wilds._live.has(live):
			wilds._leave(live)
		elif wilds._live.has(live) and wilds._all_dead(wilds._live[live]):
			wilds._live.erase(live)
			Game.state.finds.append(live)
			Game.add_xp(40)
			wilds.save()
	if d < 130.0 and not found(key) and not s[5] in ["farm", "cottage", "wood", "fire"]:
		_marks.append([{"chapel": "cross", "digging": "seam", "graves": "name"}.get(s[5], "chest"), Vector3(s[8][0], p.y, s[8][1]), 1e9])


func _settle(root: Node3D, spots: Array, i: int) -> void:
	var s: Array = steads()[i]
	var kind: String = s[5]
	var use: Vector3 = at(s[8][0], s[8][1])
	var look: float = s[7]
	var key := "stead%d" % i
	var words: String = STEADS[kind][1]
	var once := func() -> bool: return not found(key) and _on_road()
	match kind:
		"farm", "cottage", "wood":
			var row: Array = CREW[i % CREW.size()] if kind == "wood" else HOSTS[i % HOSTS.size()]
			var a := Actor.make(story.main, key, use, look, "chop" if kind == "wood" else ["idle", "arms_folded", "lean"][i % 3], row[0])
			if kind == "wood":
				a.person.hold(Mats.weapon("axe_1"), "r", 0.0, a.person.skeleton.motion_scale)
			spots.append(story.spot(a, words, _host.bind(i, a, row), 2.6, func() -> bool: return is_instance_valid(a) and _on_road()))
		"fire":
			var a := Actor.make(story.main, key, at(s[8][0] + cos(look) * 2.1 - sin(look) * 1.2, s[8][1] - sin(look) * 2.1 - cos(look) * 1.2), look - 1.0, "sit", ["man_2", "farmer_b", "man_1", "wife_b"][i % 4])
			spots.append(story.spot(a, "Speak with them", _host.bind(i, a, HOSTS[(i * 3 + 2) % HOSTS.size()]), 2.2, func() -> bool: return is_instance_valid(a) and _on_road()))
			spots.append(story.spot(use, words, func() -> void:
				player.act("warm", 2.4, at(s[1], s[3]))
				player.hp = player.max_hp
				Sound.play("name", -6.0)
				story.hud.gain("Warm again", Color("e08a4a"), "ember"), 1.9, func() -> bool: return _on_road() and player.hp < player.max_hp - 1.0))
			spots.append(Roast.offer(story, at(s[1], s[3]), _on_road))
		"chapel":
			spots.append(story.spot(use, words, func() -> void:
				Game.state.finds.append(key)
				player.act("pray", 2.4, at(s[1], s[3]))
				Sound.play("choir", -6.0)
				player.hp = player.max_hp
				Game.add_xp(35)
				story.hud.gain(s[0], Look.BRASS, "cross")
				wilds.save(), 2.4, once))
		"digging":
			spots.append(story.spot(use, words, func() -> void:
				Game.state.finds.append(key)
				await player.reach("kneel_work", 2.4, use, 0.7, 1.2)
				Fx.snow(player, use + Vector3.UP * 0.1, 14, 0.6)
				Sound.play("chest", -2.0)
				Game.add_ore(3)
				wilds.save(), 2.4, once))
		"graves":
			spots.append(story.spot(use, words, func() -> void:
				Game.state.finds.append(key)
				Game.add_xp(25)
				story.moment("place", use, ["A plague field", "", 6.0, Look.BONE, "names", CROSSES[i % CROSSES.size()]])
				wilds.save(), 3.0, once))
		_:
			var chest := valley.place("treasure_chest", use, look, 0.95, -1, 0.4, true, root)
			if found(key):
				lift(chest, true)
			spots.append(story.spot(use, words, func() -> void:
				if wilds._live.has("watch%d" % i):
					story.hud.gain("Not while they are watching.", Look.DIM, "lock")
					return
				Game.state.finds.append(key)
				_open(chest, 2, 4), 2.3, once))


## They say their piece; the first time there is something to go with it, and word of what lies near.
func _host(i: int, a: Actor, row: Array) -> void:
	a.watch = player
	a.act("talk")
	story.bark(row[1][0], row[1][1], "A stranger")
	var key := "stead%d" % i
	if found(key):
		return
	Game.state.finds.append(key)
	var gift: String = "bolt" if steads()[i][5] == "wood" else ["bread", "ham", "ale", "soup"][i % 4]
	Game.add_goods(gift, 4 if gift == "bolt" else 1)
	story.moment("man", a)
	Game.add_xp(20)
	if hear(["wagon", "camp", "trail"][i % 3]) != "":
		story.hud.gain("Marked on the map", Look.BONE, "map")
	wilds.save()


# ---- Wagons and silver ----

func _wagon(root: Node3D, spots: Array, i: int) -> void:
	var w: Array = WAGONS[i]
	var mid: Vector3 = at(w[0], w[1])
	var turn: float = w[2]
	valley.build(["wagon", mid.x, mid.y, mid.z, turn], root)
	var side := Vector3(cos(turn), 0, -sin(turn))
	var box: Vector3 = at(mid.x + side.x * 2.6, mid.z + side.z * 2.6)
	var chest := valley.place("treasure_chest", box, turn + PI / 2.0 + 0.3, 0.9, -1, 0.5, true, root)
	if found("wagon%d" % i):
		lift(chest, true)
	var b: Vector3 = at(mid.x + side.x * 2.9 + sin(turn) * 1.9, mid.z + side.z * 2.9 + cos(turn) * 1.9)
	valley.place(["wooden_crate_01", "wooden_crate_02", "wine_barrel_01"][i % 3], b, turn + 0.8, 0.9, -1, 0.7, true, root)
	var l: Vector3 = at(mid.x - side.x * 1.8, mid.z - side.z * 1.8)
	valley.place("wooden_lantern_01", l + Vector3.UP * 0.02, turn, 1.0, -1, 0.3, false, root)
	if not found("wagon%d" % i):
		Fire.make(root, l + Vector3.UP * 0.18, 0.12, 1.6, 9.0)
	spots.append(story.spot(box, "Look through the baggage", func() -> void:
		Game.state.finds.append("wagon%d" % i)
		_open(chest, 2, 5)
		if i % 3 == 2:
			Game.add_goods("bolt", 4)
		elif i % 3 == 1:
			Game.add_goods("schnapps", 1)
		else:
			Game.add_goods("ham", 1)
		story.moment("thing", box, [w[3], "A letter that did not arrive", 8.0, Look.BONE, "letter", w[4]])
		if count("wagon") == WAGONS.size():
			Game.state.points += 1
			story.hud.gain("Every letter found. A skill point", Look.BRASS, "points"), 2.3, func() -> bool: return not found("wagon%d" % i) and _on_road()))


func _seam(root: Node3D, spots: Array, i: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1000 + i
	spots.append(wilds.seam(at(SEAMS[i][0], SEAMS[i][1]), 1000 + i, root, rng))


# ---- Tracks ----

func _trail(i: int, p: Vector3, sight: float) -> void:
	var q: Array = TRAILS[i]
	var key := "trail%d" % i
	var stage: int = _read.get(i, 0)
	if found(key):
		return
	var first: Array = q[1][0]
	_mark(key, "trail", first[0], first[1], (110.0 if stage == 0 else 0.0) * sight, p)
	var d := Vector2(first[0] - p.x, first[1] - p.z).length()
	if d > 700.0:
		_read.erase(i)
		return
	if d > 460.0:
		return
	if stage > 0:
		var to: Array = q[1][mini(stage, 4)]
		_marks.append(["trail", Vector3(to[0], p.y, to[1]), 1e9 if stage < 4 else 0.0])
	# Prints in the snow, as long as he is near enough for the ground to hold them
	var k := 0
	for s in 4:
		var a := Vector2(q[1][s][0], q[1][s][1])
		var b := Vector2(q[1][s + 1][0], q[1][s + 1][1])
		var dir := (b - a).normalized()
		var kind: Dictionary = Beast.KINDS[q[0]]
		var pace := 0.42 if kind.mesh in ["fox"] else 0.62
		var steps := int(a.distance_to(b) / pace)
		for n in steps:
			k += 1
			var o: Vector2 = a + dir * n * pace + dir.orthogonal() * (sin(k * 0.05) * 1.6 + (0.11 if n % 2 else -0.11) * kind.grow)
			var gap := maxf(absf(o.x - p.x), absf(o.y - p.z))
			var id := Vector2i(i, k)
			if gap < 26.0 and not _prints.has(id):
				_prints[id] = true
				valley.terrain.press(Vector3(o.x, 0, o.y), 0.07 + 0.03 * kind.grow, 1.0, Vector3(dir.x, 0, dir.y), 1.4)
			elif gap > 33.0 and _prints.has(id):
				_prints.erase(id)
	for s in 3:
		_thing("%s_%d" % [key, s], q[1][s][0], q[1][s][1], 90.0, p, _sign_of.bind(i, s))
	# The animal itself, where the tracks end
	var end: Vector3 = at(q[1][4][0], q[1][4][1])
	if p.distance_to(end) < 105.0 and stage >= 3 and Time.get_ticks_msec() > _asleep.get(i, 0) and not player.quarry.beasts.any(func(o: Beast) -> bool: return o.kind == q[0]) and not Paths.seen(end, 60.0):
		_asleep[i] = Time.get_ticks_msec() + 240000
		player.quarry.settle([q[0]] if q[0] != "grimm" else ["grimm", "wolf", "wolf"], end)
		story.hud.gain("It is close", Look.BONE, "paw")


func _sign_of(root: Node3D, spots: Array, i: int, s: int) -> void:
	var q: Array = TRAILS[i]
	var here: Vector3 = at(q[1][s][0], q[1][s][1])
	# Something to see it by: a broken stump, trodden snow
	var n := valley.place(["tree_stump_01", "dead_tree_trunk", "tree_stump_02"][s], at(here.x + 1.5, here.z + 0.6), i + s * 1.7, 1.0, -1, 0.7, true, root)
	n.name = "sign"
	spots.append(story.spot(here, "Look at the tracks", func() -> void:
		_read[i] = s + 1 if s < 2 else 4
		player.act("kneel_work", 1.6, here, 1.4)
		Sound.play("name", -10.0, 0.8)
		Game.add_xp(10)
		story.moment("thing", here, [["Old tracks", "The way goes on", "Close now"][s], "", 5.0, Look.BONE, "paw", q[2][s]]), 2.6, func() -> bool: return _read.get(i, 0) == s and _on_road() and not found("trail%d" % i)))


## One of the four has been brought down.
func felled(kind: String) -> void:
	for i in TRAILS.size():
		if TRAILS[i][0] == kind and not found("trail%d" % i):
			Game.state.finds.append("trail%d" % i)
			Game.state.points += 1
			story.moment("deed", null, [Beast.KINDS[kind].name, "Nobody will believe this", 5.0, Look.BRASS, "paw"])
			story.hud.gain("A skill point", Look.BRASS, "points")
			Sound.play("victory", -4.0)
			wilds.save()


# ---- Places to play ----

func _rink(root: Node3D, spots: Array, i: int) -> void:
	var r: Array = RINKS[i]
	var here := Vector3(r[0], at(r[0], r[1]).y, r[1])
	var dir := Vector3(sin(r[2]), 0, cos(r[2]))
	var side := dir.cross(Vector3.UP)
	Contest.lane(root, here, dir)
	valley.place("wine_barrel_01", here + side * 2.3 - dir * 0.6, 0.4, 0.8, -1, 0.4, true, root)
	valley.place("wooden_lantern_01", here + side * 1.7 - dir * 1.3, 0.8, 1.0, -1, 0.2, false, root)
	Fire.make(root, here + side * 1.7 - dir * 1.3 + Vector3.UP * 0.16, 0.12, 2.4, 11.0)
	var who: String = ["man_2", "farmer_b", "farmer_a", "man_1", "farmer_b"][i]
	var a := Actor.make(root, "rink", here + side * 1.6 + dir * 0.2, atan2(-side.x, -side.z), "arms_folded", who)
	a.set_meta("rival", ["Old Anton", "The fisherman", "The charcoal burner", "The silversmith", "The glassblower"][i])
	_up["rink%d" % i]["rival"] = a
	spots.append(story.spot(here, "Play at ice-stock for %d coins" % Contest.STAKE, func() -> void: _begin(Contest.Stock.new(), i), 2.6, func() -> bool: return _on_road() and not player.fighting()))


func _butts(root: Node3D, spots: Array, i: int) -> void:
	var b: Array = BUTTS[i]
	var here: Vector3 = at(b[0], b[1])
	var dir := Vector3(sin(b[2]), 0, cos(b[2]))
	for k in Contest.Match.FAR.size():
		var o := Contest.Match.stand(i, k)
		Contest.butt(root, at(o.x, o.y), atan2(b[0] - o.x, b[1] - o.y))
	var side := dir.cross(Vector3.UP)
	valley.place("painted_wooden_bench", at(here.x + side.x * 1.9, here.z + side.z * 1.9), b[2] + PI / 2.0, 1.0, -1, 0.5, true, root)
	valley.place("wooden_crate_01", at(here.x - side.x * 1.8, here.z - side.z * 1.8), 0.4, 0.8, -1, 0.5, true, root)
	spots.append(story.spot(here, "Shoot at the butts for %d coins" % Contest.STAKE, func() -> void: _begin(Contest.Match.new(), i), 2.4, func() -> bool: return _on_road() and not player.fighting()))


## A ring behind the inn, the one who waits in it, and those who have nothing better to do.
func _bout(root: Node3D, spots: Array, i: int) -> void:
	var b: Array = BOUTS[i]
	var here: Vector3 = at(b[0], b[1])
	Bout.ring(root, self, i)
	var a := Actor.make(root, "boxer", here, b[2], "arms_folded", Bout.MEN[i][1])
	a.set_meta("rival", Bout.MEN[i][0])
	_up["bout%d" % i]["rival"] = a
	var crowd := []
	var who: Array = ["woman_1", "man_2", "youth", "maid", "farmer_b", "wife_a"]
	for k in 5:
		# All round, but not where he climbs in
		var way: float = b[2] + 0.95 + k * 1.1
		var o := at(b[0] + sin(way) * (Bout.R + 1.75), b[1] + cos(way) * (Bout.R + 1.75))
		if valley.wide.plan.places.any(func(q: Array) -> bool: return q[6].any(func(h: Array) -> bool: return h[0] in ["fire", "well"] and Vector2(h[1] - o.x, h[2] - o.z).length() < 3.0)):
			continue
		var c := Actor.make(root, "onlooker", o, way + PI, ["arms_folded", "idle", "talk"][(k + i) % 3], who[(k + i) % who.size()])
		crowd.append(c)
	_up["bout%d" % i]["crowd"] = crowd
	for s: float in [-1.0, 1.0]:
		var o := at(b[0] + sin(b[2] + s * 0.62) * (Bout.R + 1.5), b[1] + cos(b[2] + s * 0.62) * (Bout.R + 1.5))
		valley.place("wooden_lantern_01", o, s, 1.0, -1, 0.2, false, root)
		Fire.make(root, o + Vector3.UP * 0.16, 0.12, 2.2, 10.0)
	var spot := at(b[0] + sin(b[2]) * (Bout.R + 1.7), b[1] + cos(b[2]) * (Bout.R + 1.7))
	spots.append(story.spot(spot, "Fight %s with bare hands for %d coins" % [Bout.MEN[i][0].get_slice(",", 0), Contest.STAKE], func() -> void: _begin(Bout.new(), i), 2.4, func() -> bool: return _on_road() and not player.fighting()))


## Nobody lends him a horse for this.
func _ride(i: int) -> void:
	if Stable.owned():
		_begin(Contest.Ride.new(), i)
	else:
		story.hud.tip("map", "You need a horse of your own. A dealer has some at the edge of Kaltental", 7.0)


func _ride_post(root: Node3D, spots: Array, i: int) -> void:
	var here := _post(i)
	var n: Array = road(RIDES[i][1])[RIDES[i][2] + 1]
	var dir := (Vector3(n[0], 0, n[1]) - here).normalized()
	var side := dir.cross(Vector3.UP)
	here = at(here.x + side.x * 2.7, here.z + side.z * 2.7)
	Contest.post(root, here, atan2(dir.x, dir.z))
	spots.append(story.spot(here, "Ride: %s" % RIDES[i][0], func() -> void: _ride(i), 3.4, func() -> bool: return _on_road() and Mare.may(player)))


## At the top of a run: a post with a lamp, and sledges that woodcutters have left there.
func _run_post(root: Node3D, spots: Array, i: int) -> void:
	var here := _start(i)
	var r: Array = RUNS[i]
	var n: Array = road(r[1])[r[2] + r[3]]
	var dir := (Vector3(n[0], 0, n[1]) - here).normalized()
	var side := dir.cross(Vector3.UP)
	here = at(here.x + side.x * 3.4, here.z + side.z * 3.4)
	Contest.post(root, here, atan2(dir.x, dir.z), false)
	for k in 2:
		var o := here + side * (1.3 + k * 0.95) - dir * (0.3 + k * 0.4)
		var s := Node3D.new()
		root.add_child(s)
		Sledge.build(s)
		var turn := atan2(dir.x, dir.z) + 0.10 - k * 0.22
		var f := Basis(Vector3.UP, turn)
		s.position = at(o.x, o.z)
		s.rotation = Vector3(-atan2(at(o.x + f.z.x, o.z + f.z.z).y - at(o.x - f.z.x, o.z - f.z.z).y, 2.0), turn, atan2(at(o.x + f.x.x * 0.4, o.z + f.x.z * 0.4).y - at(o.x - f.x.x * 0.4, o.z - f.x.z * 0.4).y, 0.8))
	spots.append(story.spot(here, "Sledge: %s" % r[0], func() -> void: _begin(Contest.Run.new(), i), 3.4, func() -> bool: return _on_road() and Mare.may(player)))


func _begin(c: Contest, i: int) -> void:
	c.player = player
	c.ways = self
	c.which = i
	if not c.fits():
		c.free()
		return
	contest = c
	if not story.offer.is_empty():
		story._worded.emit(-1)
	story.hud.tip("", "")
	var layer := CanvasLayer.new()
	layer.layer = 4
	add_child(layer)
	layer.add_child(Look.fill(c))
	await c.over
	contest = null
	layer.queue_free()
	wilds.save()


# ---- Others on the road ----

func _wander(step: float, p: Vector3) -> void:
	if _who and is_instance_valid(_who):
		_walk_on(p)
		return
	_who = null
	_next -= step
	if _next > 0.0 or maxf(absf(p.x), absf(p.z)) < Terrain.HALF or not _on_road() or not story.alive_foes().is_empty() or valley.wide.near_place(p.x, p.z):
		return
	_next = 6.0
	var go := Vector2(player.velocity.x, player.velocity.z)
	for l: Array in valley.wide.plan.roads:
		if Vector2(l[l.size() / 2][0] - p.x, l[l.size() / 2][1] - p.z).length() > 4200.0:
			continue
		var i := _nearest(l, p)
		if Vector2(l[i][0] - p.x, l[i][1] - p.z).length() > 26.0:
			continue
		var ahead := 1 if i + 1 < l.size() and go.dot(Vector2(l[i + 1][0] - l[i][0], l[i + 1][1] - l[i][1])) >= 0.0 else -1
		var j := i + ahead * 7
		if j < 1 or j > l.size() - 2 or valley.wide.near_place(l[j][0], l[j][1]):
			continue
		var o: Vector3 = at(l[j][0], l[j][1])
		if Paths.seen(o) or CAMPS.any(func(c: Array) -> bool: return Vector2(c[1] - o.x, c[2] - o.z).length() < 150.0):
			continue
		_way = l
		_way_i = j
		_ahead = -ahead
		var fresh := range(WANDERERS.size()).filter(func(k: int) -> bool: return not _met.has("w%d" % k))
		if fresh.is_empty():
			for k in WANDERERS.size():
				_met.erase("w%d" % k)
			fresh = range(WANDERERS.size())
		var k: int = fresh[randi() % fresh.size()]
		_met["w%d" % k] = true
		_row = WANDERERS[k]
		_hailed = false
		_who = Actor.make(story.main, "wanderer", o, atan2(p.x - o.x, p.z - o.z), "idle", _row[0])
		_next = randf_range(75.0, 140.0)
		return


var _ahead := 1


static func _nearest(l: Array, p: Vector3) -> int:
	var b := 0
	var least := INF
	for i in l.size():
		var d := Vector2(l[i][0] - p.x, l[i][1] - p.z).length_squared()
		if d < least:
			least = d
			b = i
	return b


func _walk_on(p: Vector3) -> void:
	var d := _who.global_position.distance_to(p)
	if d > 190.0:
		_gone()
		return
	if not story.alive_foes().is_empty() and d < 40.0:
		return
	if _who._goal == Vector3.INF and _who.watch == null:
		_way_i += _ahead
		if _way_i < 1 or _way_i > _way.size() - 2:
			_ahead = -_ahead
			return
		# On the right-hand side of the road, as people do
		var a := Vector2(_way[_way_i][0], _way[_way_i][1])
		var b := Vector2(_way[_way_i + _ahead][0], _way[_way_i + _ahead][1])
		var o := a + (b - a).normalized().orthogonal() * 1.1
		_who.walk(at(o.x, o.y), 1.35)
	if not _hailed and d < 7.5 and player.state != "ride":
		_hailed = true
		story.bark(_row[0], _row[1], "A traveller")
		if _row[2] != "":
			_who.halt()
			_who._held = []
			_who.watch = player
			var who := _who
			_plea = story.spot(_who, {"food": "Give something to eat", "flask": "Give a flask", "drink": "Give something to drink"}[_row[2]], _give, 2.6, func() -> bool: return is_instance_valid(who) and _on_road())
	elif _who.watch and d > 22.0:
		# He has gone on, and so do they
		_who.watch = null
		_forget()


var _plea := {}


func _forget() -> void:
	if not _plea.is_empty():
		story.spots = story.spots.filter(func(s: Dictionary) -> bool: return not s.at is Actor or s.at != _who)
		_plea = {}


func _gone() -> void:
	_forget()
	_who.queue_free()
	_who = null


func _give() -> void:
	var what: String = _row[2]
	if what == "flask":
		if player.flasks < 1:
			story.hud.gain("You have none yourself.", Look.DIM, "flask")
			return
		player.flasks -= 1
	else:
		var ids: Array = Game.state.goods.keys().filter(func(id: String) -> bool: return Rules.GOODS[id].kind == what and Game.count(id) > 0)
		if ids.is_empty():
			story.hud.gain("You have nothing of the kind with you.", Look.DIM, "bread" if what == "food" else "ale")
			return
		ids.sort_custom(func(a: String, b: String) -> bool: return Rules.GOODS[a].get("price", 9) < Rules.GOODS[b].get("price", 9))
		Game.state.goods[ids[0]] = Game.count(ids[0]) - 1
	Sound.play("name", -8.0)
	story.bark(_row[3][0], _row[3][1], "A traveller")
	_who.act("talk")
	_forget()
	Game.add_xp(45)
	# Whoever is on the road knows what lies beside it
	var told := hear("camp" if what == "drink" else ("trail" if what == "flask" else "wagon"))
	if told != "":
		story.hud.gain("Marked on the map", Look.BONE, "map")
	var who := _who
	await get_tree().create_timer(7.0, false).timeout
	if is_instance_valid(who):
		who.watch = null
	wilds.save()


## The nearest of a kind that he has not seen yet is told of.
func hear(kind: String) -> String:
	var list: Array = {"camp": CAMPS.map(func(c: Array) -> Array: return [c[1], c[2]]), "wagon": WAGONS, "trail": TRAILS.map(func(q: Array) -> Array: return q[1][0])}[kind]
	var p := player.global_position
	var near := ""
	var least := INF
	for i in list.size():
		var key := "%s%d" % [kind, i]
		var d := Vector2(list[i][0] - p.x, list[i][1] - p.z).length()
		if not found(key) and not key in Game.state.known and d < least:
			least = d
			near = key
	if near != "":
		know(near)
		know("heard" + near)
	return near


## The nearest place beside a road that is not on his map yet goes on it.
func point_out() -> bool:
	var p := player.global_position
	var near := -1
	var least := 4000.0
	for i in steads().size():
		var d := Vector2(steads()[i][1] - p.x, steads()[i][3] - p.z).length()
		if d < least and not found("stead%d" % i) and not "stead%d" % i in Game.state.known:
			least = d
			near = i
	if near >= 0:
		know("stead%d" % near)
	return near >= 0
