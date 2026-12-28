class_name Stable
extends Node3D
## Horses for sale: a rail beside the road at six places, four of the animals tied to it, and the man who sells them. What he has bought
## is remembered in Game.state.stable, and the one that comes when he whistles in Game.state.steed.

## pace: the gallop, wind: how long it lasts, leap: how hard she takes off, each against the smith's bay. look: the uniforms of mare.gdshaderinc.
const HORSES := {
	"trude": {"name": "Old Trude", "kind": "Dun", "price": 70, "pace": 0.86, "wind": 0.75, "leap": 0.92, "text": "Twenty-two years old, and nothing surprises her any more. She gets there. She has never said when.",
		"look": {"coat": Color(0.50, 0.41, 0.30), "dark": Color(0.30, 0.25, 0.21), "low": 0.55, "blaze": 0.0}},
	"vroni": {"name": "Vroni", "kind": "Bay", "price": 150, "pace": 1.0, "wind": 1.0, "leap": 1.0, "text": "She stood in Korbinian's yard until he needed the money for coal. A good, honest animal, and she knows every road in the valley.", "look": {}},
	"bless": {"name": "Bless", "kind": "Chestnut pinto", "price": 210, "pace": 1.0, "wind": 1.3, "leap": 1.0, "text": "A miller's horse, brown and white like a cow, as the miller used to say. She can go all day, and she would rather.",
		"look": {"coat": Color(0.50, 0.30, 0.19), "dark": Color(0.36, 0.20, 0.13), "low": 0.2, "blaze": 1.5, "pinto": 0.52, "seed": 3.0, "socks": 0.52}},
	"distel": {"name": "Distel", "kind": "Dun pinto", "price": 260, "pace": 1.03, "wind": 1.05, "leap": 1.10, "text": "Her name means thistle. She was sold three times because no fence would hold her. This is the fourth fence.",
		"look": {"coat": Color(0.68, 0.56, 0.38), "dark": Color(0.17, 0.14, 0.12), "low": 0.9, "blaze": 0.8, "pinto": 0.42, "seed": 11.0, "socks": 0.44}},
	"kirsch": {"name": "Kirsch", "kind": "Bay pinto", "price": 320, "pace": 1.06, "wind": 1.15, "leap": 1.0, "text": "An officer won her at cards, and lost her the same way. She does not take it personally.",
		"look": {"coat": Color(0.52, 0.33, 0.22), "pinto": 0.47, "seed": 23.0, "socks": 0.50}},
	"wolke": {"name": "Wolke", "kind": "Grey pinto", "price": 390, "pace": 1.05, "wind": 1.5, "leap": 1.0, "text": "A cloud on four legs. The snow does not tire her, and in a blizzard you should hold on to the reins, for you will not find her again.",
		"look": {"coat": Color(0.52, 0.53, 0.55), "dark": Color(0.24, 0.24, 0.26), "low": 0.7, "blaze": 1.2, "pinto": 0.44, "seed": 37.0, "socks": 0.40, "dapple": 1.0}},
	"elster": {"name": "Elster", "kind": "Black pinto", "price": 480, "pace": 1.10, "wind": 1.2, "leap": 1.08, "text": "Black and white like the bird that steals spoons. She steals gloves.",
		"look": {"coat": Color(0.13, 0.115, 0.11), "dark": Color(0.09, 0.08, 0.08), "blaze": 1.4, "pinto": 0.50, "seed": 52.0, "socks": 0.55}},
	"rabe": {"name": "Rabe", "kind": "Black", "price": 650, "pace": 1.15, "wind": 1.3, "leap": 1.08, "text": "She came out of the forest on the first of the twelve nights, saddled, with nobody on her. The dealer has asked everywhere. He has stopped asking.",
		"look": {"coat": Color(0.095, 0.085, 0.085), "dark": Color(0.07, 0.065, 0.065), "blaze": 0.0, "sock": 0.0}},
}
## Which place of wide.json (or Kaltental): the middle of the rail, and which way the horses look, which is towards the road.
const YARDS := {Town.KALTENTAL: [27.4, 244.3, 1.02], 0: [-220.0, 2407.7, 0.98], 1: [1041.8, 5118.4, -2.72], 5: [2239.5, 8818.3, 1.17], 8: [597.5, -2784.7, 2.41], 15: [3363.3, 376.2, 2.13],
	17: [-9580.1, 1238.7, -0.60], 34: [9917.5, -579.0, -0.79], 23: [-6475.4, 7663.4, 2.82], 40: [12381.1, -8230.0, 0.27]}
const SEEN := 150.0
const TIED := 4
const LINES := {
	"first": ["man_2", "Look at them first. Then look at me. They are honest, and I am expensive."],
	"again": ["man_2", "Back again? Did she throw you, or do you want another one?"],
	"not": ["man_2", "Finish what you are at first. A horse can smell a man in a hurry."],
	"sold": ["man_2", "She is yours. She eats before you do, and she drinks before you do. That is all I ask."],
}

var wilds: Wilds
var _at := -1
var _root: Node3D
var _man: Actor
var _tied: Array[Steed] = []
var _spot := {}
var _t := 0.0


## Whether a horse of his own comes when he whistles.
static func owned() -> bool:
	return HORSES.has(Game.state.steed)


## The one he rides; borrowed animals are like the smith's bay.
static func ridden() -> Dictionary:
	return HORSES[Game.state.steed if owned() else "vroni"]


static func price(id: String) -> int:
	return maxi(roundi(HORSES[id].price * (0.9 if Game.has("m1") else 1.0)), 1)


static func buy(id: String) -> bool:
	if id in Game.state.stable or Game.state.coins < price(id):
		return false
	Game.state.coins -= price(id)
	Game.state.stable.append(id)
	Game.state.steed = id
	return true


func where(i: int) -> Vector3:
	return wilds.valley.terrain.ground(Vector3(YARDS[i][0], 0, YARDS[i][1]))


## The horse he has bought or chosen is led out: she stands at the end of the rail. At home she comes when he whistles.
func bring_out() -> void:
	var mare: Mare = wilds.story.main.mare
	mare.dress()
	mare.visible = _at >= 0
	if _at >= 0:
		_tie()
		var ahead := _ahead()
		mare.global_position = wilds.valley.terrain.ground(where(_at) + ahead.cross(Vector3.UP) * 7.6 + ahead * 0.6)
		mare.rotation.y = YARDS[_at][2]
		mare.body.stand()


func _ahead() -> Vector3:
	return Vector3(sin(YARDS[_at][2]), 0, cos(YARDS[_at][2]))


func _process(dt: float) -> void:
	_t -= dt
	if _t > 0.0 or wilds.story.player == null:
		return
	_t = 0.5
	var p := wilds.player.global_position
	var near := -1
	if Game.state.mission >= 1 and wilds.story.inside == "" and not wilds.story.chasing:
		for i: int in YARDS:
			if Vector2(p.x - YARDS[i][0], p.z - YARDS[i][1]).length() < SEEN + (30.0 if i == _at else 0.0):
				near = i
	if near == _at:
		return
	if _root:
		wilds.story.spots.erase(_spot)
		_root.queue_free()
		_root = null
		_tied.clear()
		if is_instance_valid(_man):
			_man.queue_free()
	_at = near
	if near >= 0:
		_open()


## The rail, hay and water, a lantern, and the dealer in front of it.
func _open() -> void:
	var land := wilds.valley.terrain
	var at := where(_at)
	var ahead := _ahead()
	var along := ahead.cross(Vector3.UP)
	var turn: float = YARDS[_at][2]
	_root = Node3D.new()
	add_child(_root)
	for k: float in [-4.3, 0.0, 4.3]:
		var p := land.ground(at + along * k)
		wilds.valley.build(["fence", p.x, p.y, p.z, turn], _root)
	for q: Array in [["wooden_bucket_01", -3.0, 0.7], ["wooden_bucket_01", 1.6, 0.7], ["wooden_crate_02", -6.6, 1.2]]:
		wilds.valley.place(q[0], land.ground(at + along * q[1] + ahead * q[2]), turn + q[1], 1.0, -1, 0.3, true, _root)
	var stand := land.ground(at + along * 5.0 + ahead * 1.6)
	var lamp := land.ground(at + along * 3.9 + ahead * 1.2)
	wilds.valley.place("wooden_lantern_01", lamp + Vector3.UP * 0.02, 0.4, 1.0, -1, 0.3, false, _root)
	Fire.make(_root, lamp + Vector3.UP * 0.18, 0.10, 1.6, 9.0)
	_tie()
	_man = Actor.make(wilds.story.main, "dealer", stand, turn, "arms_folded", "burgher")
	_man.watch = wilds.player
	_spot = wilds.story.spot(_man, "Look at the horses", _talk, 2.8, func() -> bool: return is_instance_valid(_man) and not wilds.story.busy and not wilds.player.small and wilds.story.offer.is_empty())


## Those he does not own yet stand at the rail, other ones in every place.
func _tie() -> void:
	for s in _tied:
		s.get_parent().queue_free()
	_tied.clear()
	var land := wilds.valley.terrain
	var left := HORSES.keys().filter(func(id: String) -> bool: return not id in Game.state.stable)
	var from := YARDS.keys().find(_at) * 3
	for k in mini(TIED, left.size()):
		var spot := Node3D.new()
		_root.add_child(spot)
		spot.global_position = land.ground(where(_at) + _ahead().cross(Vector3.UP) * (k * 2.7 - 4.6) - _ahead() * 1.95)
		spot.rotation.y = float(YARDS[_at][2]) + sin(k * 2.4) * 0.10
		var s := Steed.make(land.height, false, HORSES[left[(from + k) % left.size()]].look)
		s.alone = true
		spot.add_child(s)
		var body := StaticBody3D.new()
		var hull := CollisionShape3D.new()
		hull.shape = BoxShape3D.new()
		hull.shape.size = Vector3(0.6, 1.8, 2.2)
		hull.position.y = 0.9
		body.add_child(hull)
		spot.add_child(body)
		_tied.append(s)


func _talk() -> void:
	var story := wilds.story
	var may: bool = wilds.may_leave()
	if not story.meet(_man, "man_2", "The horse dealer"):
		return
	var line: Array = LINES["not" if not may else ("again" if owned() else "first")]
	await story.say(line[0], line[1])
	var said := await story.converse("dealer", [["buy", "Show me your horses", "horseshoe"]] if may else [])
	story.part()
	if said == "buy":
		story.main.menu.horses(true)
