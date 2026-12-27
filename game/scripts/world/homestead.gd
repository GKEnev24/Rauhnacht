class_name Homestead
extends Node3D
## What Matthias's house is good for: he sleeps and cooks there, and what he has built into it works for him while he is away.
## Game.state.home: {what he has built: 1, "days": how much has gathered, "rested": until when, in seconds played}

const PLACE := Vector3(1.75, 0.0, -1.1)
## id: [name, coins, icon, what it is, what it does, [what it gives in a day, how many]]
const WORKS := {
	"bed": ["A Bed of His Own", 80, "hour", "Next to Liesl's, and longer. Fifteen years by the stove are enough for any back.", "Whoever sleeps at home is rested, and learns a quarter more for the next half an hour", []],
	"larder": ["A Full Larder", 110, "ham", "Two barrels, a rope of onions, and a farmer in Kaltental who owes him something.", "Two loaves with cheese and half a ham every day", [["bread", 2], ["ham", 0.5]]],
	"bench": ["A Workbench", 130, "whetstone", "Under the eaves, where the light is good. Everything on it is where his hand expects it.", "Two crossbow bolts every day, and an edge on the axe whenever he likes", [["bolt", 2]]],
	"herbs": ["An Herb Shelf", 90, "tea", "Hanne has written on every jar what is in it, and what happens to people who take too much.", "One thyme tea every day, and full flasks whenever he likes", [["tea", 1]]],
	"yard": ["A Wood Yard", 160, "log", "He fells it, and a neighbour's lad drives it down to the village. Half of the valley is freezing.", "Three coins every day", [["coins", 3]]],
}
## So many days gather and no more. A day is this long to somebody who never sleeps. A night in a bed is one, too, but not when he
## lies down again straight after getting up.
const MOST := 5.0
const DAY := 1200.0
const WAKE := 600.0

var wilds: Wilds
var _built := ""
var _root: Node3D
var _t := 0.0


static func has(id: String) -> bool:
	return Game.state.home.has(id)


static func rested() -> bool:
	return Game.state.time < float(Game.state.home.get("rested", 0.0))


static func at_home(p: Vector3) -> bool:
	return absf(p.x - Valley.HOME.x) < 5.0 and absf(p.z - Valley.HOME.z) < 4.0 and absf(p.y - Valley.HOME.y) < 3.0


## A part of a day has gone by.
static func pass_days(n: float) -> void:
	if WORKS.keys().any(func(id: String) -> bool: return has(id) and not WORKS[id][5].is_empty()):
		Game.state.home["days"] = minf(float(Game.state.home.get("days", 0.0)) + n, MOST)


## What lies ready: {goods or "coins": how many}.
static func ready_() -> Dictionary:
	var out := {}
	for id: String in WORKS:
		if has(id):
			for q: Array in WORKS[id][5]:
				var n := int(floorf(float(Game.state.home.get("days", 0.0)) + 0.001) * q[1])
				if n > 0:
					out[q[0]] = n
	return out


static func take() -> void:
	var all := ready_()
	for id: String in all:
		if id == "coins":
			Game.add_coins(all[id])
		else:
			Game.add_goods(id, all[id])
	Game.state.home["days"] = fposmod(float(Game.state.home.get("days", 0.0)), 1.0)


static func build(id: String) -> bool:
	if has(id) or Game.state.coins < WORKS[id][1]:
		return false
	Game.state.coins -= WORKS[id][1]
	Game.state.home[id] = 1.0
	return true


static func slept() -> void:
	if Game.state.time >= float(Game.state.home.get("slept", -WAKE)) + WAKE:
		pass_days(1.0)
		Game.state.home["slept"] = Game.state.time
	if has("bed"):
		Game.state.home["rested"] = Game.state.time + 1800.0


func _process(dt: float) -> void:
	_t -= dt
	if _t > 0.0 or wilds.story.player == null:
		return
	_t = 1.0
	if Game.state.mission >= 1:
		pass_days(1.0 / DAY)
	var near := wilds.player.global_position.distance_to(Valley.HOME) < 130.0
	var now := " ".join(PackedStringArray(WORKS.keys().filter(has))) if near else ""
	if now == _built:
		return
	_built = now
	if _root:
		_root.queue_free()
		_root = null
	if now != "":
		_root = Node3D.new()
		add_child(_root)
		for id: String in now.split(" "):
			call("_" + id)
		wilds.valley._tops.clear()


func _put(thing: String, x: float, z: float, turn := 0.0, size := 1.0, body := true) -> Node3D:
	return wilds.valley.place(thing, Valley.HOME + Vector3(x, 0, z), turn, size, -1, 0.0, body, _root)


func _on(thing: String, x: float, z: float, size := 1.0, high := 2.6) -> void:
	wilds.valley._put_on(thing, Valley.HOME + Vector3(x, 0, z), size, high, _root)


func _bed() -> void:
	wilds.valley.bed(_root, Valley.HOME + Vector3(-3.78, 0, 2.2), PI)


func _larder() -> void:
	_put("wooden_barrels_01", 3.0, -2.75, 0.3, 0.85)
	_put("wicker_basket_02", 2.45, -2.95, 0.5, 0.9)


func _bench() -> void:
	var at := wilds.valley.terrain.ground(Valley.HOME + Vector3(-5.75, 0, 0.4))
	var t := wilds.valley.place("WoodenTable_01", at, PI / 2.0, 0.9, -1, 0.1, true, _root)
	t.scale.y *= 1.6
	for q: Array in [["cross_pein_hammer", 0.0, -0.45], ["handsaw_wood", 0.05, 0.05], ["wooden_hammer_01", -0.1, 0.45]]:
		wilds.valley._put_on(q[0], at + Vector3(q[1], 0, q[2]), 1.0, 2.6, _root, true)


func _herbs() -> void:
	_put("wooden_bookshelf_worn", -4.05, -1.05, PI / 2.0, 0.7)
	for q: Array in [["jug_01", -1.3, 1.0], ["wooden_bowl_02", -1.0, 1.0], ["brass_pot_02", -0.8, 1.0], ["wooden_bowl_02", -1.25, 0.55], ["jug_01", -0.85, 0.55]]:
		_on(q[0], -4.02, q[1], 0.7, q[2])


func _yard() -> void:
	for z: float in [-0.9, 1.7]:
		var at := wilds.valley.terrain.ground(Valley.HOME + Vector3(6.1, 0, z))
		wilds.valley.build(["woodpile", at.x, at.y, at.z, PI / 2.0], _root)
