class_name Sheets
extends Object
## Eight drawn sheets. The clerk of a regiment buried its pay in eight places and drew each of them for his brother. The sheets lie in
## chests and wagons all over the country; no map and no compass shows the places, only the drawing does. pictures: tools/make_sheets.py.

## [stead, turn from its front in radians, metres from its middle, name, what is written under the drawing]
const ALL := [
	[0, 0.75, 7.0, "Below Kaltental", "Lorenz, this is the first. Out of the valley by the south road, not a quarter of an hour. I have drawn it as I see it, and where the cross is, dig. Tell nobody. Burn this."],
	[16, -0.7, 11.0, "Before Wolfsgrund", "The second. They were counting the wagons in the evening, so I went out at night with the shovel. The tower was empty then. Look at it first from far away."],
	[25, 0.9, 10.5, "On the road to Salzbrück", "The third. The farm was still standing in the morning. It was our own people who did it, for the hens. I buried the hundred thalers as if I were burying something else."],
	[82, 0.8, 9.0, "Past Obergmünd", "The fourth. The captain has asked me twice about the books. I said that figures take time. I have your coat on, Lorenz. It is too short in the arms."],
	[34, -0.8, 7.0, "Towards Sankt Kolman", "The fifth. There is a saint in this one who has lost her head, so she will not tell. I prayed all the same. I did not say for what."],
	[92, 0.75, 11.5, "Below Karfels", "The sixth. They have hanged the other clerk. He had not done anything. Dig on the side that the evening sun falls on."],
	[153, -0.85, 10.5, "The mine road", "The seventh. You do not answer. I send the sheets to the mill, as we agreed, one with every wagon that goes. Are the wagons not coming through?"],
	[136, 0.8, 7.0, "The last church", "The eighth, and there is no more money after this one. I will wait here. I have wood for four days. If you come, call from far off, so that I do not take you for one of them."],
]
## How many chests must have been opened for the first sheet, the second and so on. One chest never holds two.
const AFTER := [1, 3, 5, 8, 11, 15, 19, 24]


static func have(i: int) -> bool:
	return Waysides.found("sheet%d" % i)


static func dug(i: int) -> bool:
	return Waysides.found("dug%d" % i)


static func done() -> int:
	return range(ALL.size()).filter(dug).size()


## Where the cross is.
static func where(i: int) -> Vector2:
	var s: Array = Waysides.steads()[ALL[i][0]]
	var a: float = s[7] + ALL[i][1]
	return Vector2(s[1] + sin(a) * ALL[i][2], s[3] + cos(a) * ALL[i][2])


## Where he sat when he drew: [from, to], metres above the ground there.
static func view(i: int) -> Array:
	var s: Array = Waysides.steads()[ALL[i][0]]
	var a: float = s[7] + ALL[i][1] * 0.35
	var tall: bool = s[5] == "tower"
	var far: float = s[4] + (27.0 if tall else 10.0)
	var q := where(i)
	return [Vector3(s[1] + sin(a) * far, 2.6, s[3] + cos(a) * far), Vector3(lerpf(s[1], q.x, 0.35), 5.5 if tall else 1.6, lerpf(s[3], q.y, 0.35))]


## Another chest is open: was there a sheet in it?
static func search(ways: Waysides) -> void:
	Game.state.records["opened"] = int(Game.state.records.get("opened", 0)) + 1
	var k := range(ALL.size()).filter(have).size()
	if k >= ALL.size() or Game.state.records["opened"] < AFTER[k]:
		return
	Game.state.finds.append("sheet%d" % k)
	var hud := ways.story.hud
	await ways.get_tree().create_timer(2.2, false).timeout
	hud.gain("A drawn sheet lay at the bottom. It is in the quests", Look.BONE, "sheet")
	if k == 0:
		ways.story.bark("matthias", "Somebody could draw. And somebody had something to hide.")


static func step(ways: Waysides, p: Vector3) -> void:
	for i in ALL.size():
		if have(i):
			var q := where(i)
			ways._thing("dig%d" % i, q.x, q.y, 120.0, p, _spot.bind(ways, i))


## Three stones that no weather has put there.
static func _spot(root: Node3D, spots: Array, ways: Waysides, i: int) -> void:
	var q := where(i)
	var mid := ways.at(q.x, q.y)
	for n in 3:
		var a := i + n * TAU / 3.0
		var stone := ways.valley.place("boulder_01", ways.at(q.x + sin(a) * 0.62, q.y + cos(a) * 0.62) - Vector3.UP * 0.05, a * 2.0, 0.26 + 0.05 * n, -1, 0.75, false, root)
		stone.name = "stone%d" % n
	if dug(i):
		return
	spots.append(ways.story.spot(mid, "Dig between the stones", _dig.bind(root, mid, ways, i), 1.6, func() -> bool: return not dug(i) and ways._on_road()))


static func _dig(root: Node3D, mid: Vector3, ways: Waysides, i: int) -> void:
	var p := ways.player
	var story := ways.story
	Game.state.finds.append("dug%d" % i)
	p.facing = atan2(mid.x - p.global_position.x, mid.z - p.global_position.z)
	p.control = false
	p.enter("cast")
	p.person.play("kneel_work", 0.2, 1.7)
	for n in 4:
		Sound.play_at("step_snow_%d" % (n % 4), p, 2.0, 0.7)
		Fx.snow(root, mid, 10, 0.6)
		await ways.get_tree().create_timer(0.55, false).timeout
	var chest := ways.valley.place("treasure_chest", mid - Vector3.UP * 0.55, p.facing + PI, 0.7, -1, 0.35, false, root)
	var t := root.create_tween()
	t.tween_property(chest, "position:y", mid.y - 0.08, 0.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await t.finished
	p.control = true
	ways._open(chest, 2 + i / 2, 11 + 4 * i, false)
	Game.add_xp(40)
	var last := done() == ALL.size()
	if last:
		Game.state.points += 1
	story.moment("thing", mid, ["The regiment's pay", "%d of %d" % [done(), ALL.size()], 7.0, Look.BRASS, "coins", "At the very bottom lies a shovel with a broken handle, and a coat, short in the arms, folded as one folds a coat for somebody else." if last else ""])
	if last:
		story.hud.gain("All eight dug up. A skill point", Look.BRASS, "points")
		story.bark("matthias", "He never came back for it. And the brother never read a line.")
	ways.wilds.save()
