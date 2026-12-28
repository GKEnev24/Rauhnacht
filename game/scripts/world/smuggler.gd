class_name Smuggler
extends Node3D
## Leaf for the pipe is forbidden in the whole country. After dark a man stands outside the last houses of six places and sells it
## all the same. No sign shows him on the map until he has been found.

## Which place of wide.json (or Kaltental): where he stands, and which way he looks, which is towards the road.
const NOOKS := {Town.KALTENTAL: [-39.3, 259.3, -0.61], 0: [-359.7, 2583.5, 1.11], 1: [950.8, 5350.6, 2.02], 5: [2233.9, 8868.7, -2.03], 8: [642.8, -2584.7, 1.24], 15: [3248.4, 218.7, 2.11],
	17: [-9640.9, 1282.9, -2.54], 34: [9874.4, -794.0, 0.23]}
const FROM := 20.0
const TILL := 5.0
const SEEN := 90.0
const HAIL := 17.0
const LINES := {
	"hail": ["smuggler", "Psst. You, with the axe. Do you smoke?"],
	"first": ["smuggler", "Not so loud. The burgomaster has forbidden the leaf, and I have forbidden the burgomaster. What will it be?"],
	"again": ["smuggler", "You again. Good. Walk slowly when you go, and look as if you had lost a glove."],
	"not": ["smuggler", "Not now. Somebody is watching one of us."],
}

var wilds: Wilds
var _at := -1
var _man: Actor
var _spot := {}
var _t := 0.0
var _hailed := false


static func out() -> bool:
	return Game.state.mission >= 1 and Game.state.hour >= 0.0 and (Town.hour() >= FROM or Town.hour() < TILL)


static func found(i: int) -> bool:
	return "nook%d" % i in Game.state.known


func where(i: int) -> Vector3:
	return wilds.valley.terrain.ground(Vector3(NOOKS[i][0], 0, NOOKS[i][1]))


func _process(dt: float) -> void:
	_t -= dt
	if _t > 0.0 or wilds.story.player == null:
		return
	_t = 0.5
	var p := wilds.player.global_position
	var near := -1
	if out() and wilds.story.inside == "" and not wilds.story.chasing:
		for i: int in NOOKS:
			if Vector2(p.x - NOOKS[i][0], p.z - NOOKS[i][1]).length() < SEEN + (30.0 if i == _at else 0.0):
				near = i
	if near != _at and not wilds.story.busy:
		if _at >= 0:
			wilds.story.spots.erase(_spot)
			if is_instance_valid(_man):
				_man.queue_free()
		_at = near
		_hailed = false
		if near >= 0:
			_man = Actor.make(wilds.story.main, "smuggler", where(near), NOOKS[near][2], "arms_folded", "farmer_a")
			_man.watch = wilds.player
			_spot = wilds.story.spot(_man, "Speak with the man in the dark", _talk, 2.6, func() -> bool: return is_instance_valid(_man) and not wilds.story.busy and not wilds.player.small and wilds.story.offer.is_empty())
	if _at >= 0 and not _hailed and p.distance_to(_man.global_position) < HAIL and wilds.may_leave():
		_hailed = true
		wilds.story.bark(LINES.hail[0], LINES.hail[1], "A voice in the dark")


func _talk() -> void:
	var story := wilds.story
	var may: bool = wilds.may_leave()
	if not story.meet(_man, "smuggler", "The smuggler"):
		return
	var line: Array = LINES["not" if not may else ("again" if found(_at) else "first")]
	if may:
		Waysides.know("nook%d" % _at)
	await story.say(line[0], line[1])
	var said := await story.converse("smuggler", [["buy", "Show me what is under the cloak", "pipe"]] if may else [])
	story.part()
	if said == "buy":
		story.main.menu.shop("smuggler")
