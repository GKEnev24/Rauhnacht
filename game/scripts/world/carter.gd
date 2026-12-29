class_name Carter
extends Node3D
## A wagon at the edge of every village, and a driver who takes him to any other for coins, by the length of the road.
## Only the nearest one is there in flesh and blood.

const HOME := 1001
## which place of wide.json (or Kaltental, or his own house): [x, z, which way the horse looks, on which side of the wagon the road is]
const STOPS := {
	Town.KALTENTAL: [5.9, 361.7, -0.05, -1], HOME: [41.2, 567.5, 0.25, 1], 0: [-352.1, 2605.1, -0.44, -1], 1: [845.3, 5070.7, -2.67, 1], 2: [-2231.8, 4245.6, 2.06, -1], 3: [2651.6, 3261.4, -2.55, -1],
	4: [-695.8, 8173.9, 2.13, 1], 5: [2245.3, 8984.3, 0.41, 1], 6: [-2653.3, 11176.7, 2.03, -1], 7: [469.2, 13343.5, 2.08, -1], 8: [805.8, -2762.2, 2.0, 1], 9: [-1936.6, -4137.9, -0.83, 1],
	10: [2655.0, -4680.0, -0.96, -1], 11: [-653.0, -7219.3, 0.92, 1], 12: [1921.8, -8976.7, -2.98, 1], 14: [311.6, -13140.8, 0.2, -1], 15: [3364.1, 356.5, 0.6, -1], 16: [-3346.9, -150.5, 1.33, -1],
	17: [-9596.0, 1153.6, -3.06, -1], 18: [-6720.3, -1202.6, -1.73, 1], 19: [-12842.6, -820.9, -1.13, 1], 20: [-6634.4, 3601.9, -1.49, -1], 21: [-12517.6, 3894.6, 1.93, -1], 22: [-9242.1, 5637.1, 0.53, 1],
	23: [-6521.5, 7617.5, -1.87, -1], 24: [-12418.4, 7934.0, -0.05, -1], 25: [-9540.9, 10355.2, 0.79, 1], 26: [-6451.2, 12673.4, -1.16, -1], 28: [-7354.2, -5347.5, -2.05, -1], 29: [-11670.8, -4556.8, -1.03, 1],
	30: [-8921.2, -8204.2, 1.89, -1], 31: [-12939.9, -8852.7, 0.19, 1], 32: [-7057.9, -11835.4, -1.84, -1], 33: [-11279.8, -12643.3, -2.93, 1], 34: [9857.7, -598.4, 0.79, -1], 35: [6823.3, 1923.0, -1.13, 1],
	36: [12938.8, 1702.1, 1.55, -1], 37: [6818.0, -2634.8, 0.52, -1], 38: [12630.9, -3567.8, 0.50, -1], 39: [8950.4, -5947.0, 2.31, -1], 40: [12458.4, -8227.2, 1.85, -1], 41: [6841.9, -8731.0, 1.04, -1],
	43: [13124.9, -12843.8, -1.94, -1], 44: [9774.4, 4332.8, 1.13, -1], 45: [12955.9, 5351.8, 0.98, -1], 46: [6820.0, 6740.4, 0.46, -1], 47: [11339.4, 8130.4, 2.59, -1], 48: [7357.7, 10533.4, 1.09, -1],
	49: [12627.7, 11363.3, 1.12, 1], 50: [8549.6, 13537.5, 2.08, -1],
}
## Coins for a kilometre, and the least he gets up for.
const RATE := 3.0
const LEAST := 5
const SEEN := 150.0
const LINES := {
	"where": ["man_1", "Where to? It is three coins for a kilometre, and the blanket is free."],
	"not": ["man_1", "Not now, friend. You look like somebody who has something to finish first."],
	"there": ["man_1", "Here we are. Mind the step, there is none."],
}

var wilds: Wilds
var _at := -1
var _root: Node3D
var _man: Actor
var _mare: Steed
var _spot := {}
var _t := 0.0


static func title(i: int, wilds_: Wilds) -> String:
	return "Kaltental" if i == Town.KALTENTAL else ("Your house" if i == HOME else String(wilds_.folk.places()[i][0]))


func where(i: int) -> Vector3:
	return wilds.valley.terrain.ground(Vector3(STOPS[i][0], 0, STOPS[i][1]))


## Metres by road from where he stands.
func far(i: int) -> float:
	return Track.length(Track.way(wilds.story, wilds.player.global_position, where(i)))


static func price(metres: float) -> int:
	return maxi(LEAST, ceili(metres / 1000.0 * RATE))


func _physics_process(dt: float) -> void:
	if _root and _mare:
		_mare.go(dt)


func _process(dt: float) -> void:
	_t -= dt
	if _t > 0.0 or wilds.story.player == null:
		return
	_t = 0.5
	var p := wilds.player.global_position
	var near := -1
	if Game.state.mission >= 1 and wilds.story.inside == "" and not wilds.story.chasing:
		for i: int in STOPS:
			if i != HOME and Vector2(p.x - STOPS[i][0], p.z - STOPS[i][1]).length() < SEEN + (30.0 if i == _at else 0.0):
				near = i
	if near == _at:
		return
	if _root:
		wilds.story.spots.erase(_spot)
		_root.queue_free()
		_root = null
		if is_instance_valid(_man):
			_man.queue_free()
	_at = near
	if near >= 0:
		_draw_up(near)


## The wagon by the road, the mare before it, a lantern, and the driver on the side where people come past.
func _draw_up(i: int) -> void:
	var q: Array = STOPS[i]
	var ground := wilds.valley.terrain
	var ahead := Vector3(sin(q[2]), 0, cos(q[2]))
	var side := ahead.cross(Vector3.UP) * float(q[3])
	var at := where(i)
	_root = Node3D.new()
	add_child(_root)
	wilds.valley.build(["wagon_whole", at.x, at.y, at.z, q[2] + PI], _root)
	var horse := Node3D.new()
	_root.add_child(horse)
	horse.global_position = ground.ground(at + ahead * 3.3)
	horse.rotation.y = q[2]
	_mare = Steed.make(ground.height)
	horse.add_child(_mare)
	var body := StaticBody3D.new()
	var hull := CollisionShape3D.new()
	hull.shape = BoxShape3D.new()
	hull.shape.size = Vector3(0.6, 1.8, 2.2)
	hull.position.y = 0.9
	body.add_child(hull)
	horse.add_child(body)
	var stand := ground.ground(at + ahead * 1.7 + side * 1.7)
	var lamp := ground.ground(stand - ahead * 1.1)
	wilds.valley.place("wooden_lantern_01", lamp + Vector3.UP * 0.02, 0.4, 1.0, -1, 0.3, false, _root)
	Fire.make(_root, lamp + Vector3.UP * 0.18, 0.10, 1.6, 9.0)
	_man = Actor.make(wilds.story.main, "carter", stand, atan2(side.x, side.z), "arms_folded", "farmer_b")
	_man.watch = wilds.player
	_spot = wilds.story.spot(_man, "Speak with the driver", _talk, 2.6, func() -> bool: return is_instance_valid(_man) and not wilds.story.busy and not wilds.player.small and wilds.story.offer.is_empty())


## The driver is a man of few words, but he has some.
func _talk() -> void:
	var story := wilds.story
	var may: bool = wilds.may_leave()
	if not story.meet(_man, "man_1", "Sepp the driver"):
		return
	var line: Array = LINES["where" if may else "not"]
	await story.say(line[0], line[1])
	var said := await story.converse("carter", [["ride", "Where can you take me?", "wheel"]] if may else [])
	story.part()
	if said == "ride":
		story.main.menu.wagon()


## Paid for, and driven there. The hours on the road pass where the story leaves them to him.
func ride(i: int) -> void:
	var metres := far(i)
	if Game.state.coins < price(metres) or not wilds.may_leave():
		return
	Game.state.coins -= price(metres)
	Sound.play("coins", -4.0)
	Sound.play("snort", -6.0)
	var q: Array = STOPS[i]
	var ahead := Vector3(sin(q[2]), 0, cos(q[2]))
	var side := ahead.cross(Vector3.UP) * float(q[3])
	await wilds.travel({"at": where(i) + side * 3.6 - ahead * 1.5, "face": q[2] + PI if i != HOME else 0.0, "name": title(i, wilds), "by": "wagon", "fare": price(metres), "there": func() -> void:
		wilds.story.moment("place", where(i) + ahead * 25.0, [title(i, wilds), "%s km by wagon" % String.num(metres / 1000.0, 1), 3.0, Look.BRASS, "wheel"])
		wilds.story.bark(LINES.there[0], LINES.there[1], "Sepp the driver")})
