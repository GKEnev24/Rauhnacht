class_name Nights
extends Node
## The twelve nights that gave the game its name. Each stands for a month of the year to come, and in each an old rule holds from nine in
## the evening until six. A night is kept by whoever is still up and outdoors at midnight; the next one that comes is the next of the twelve.

## [name, month, what people say, what is so tonight]
const ALL := [
	["The Night of Voices", "January", "At midnight the beasts can speak. Nobody should listen, for they only talk about the dead.", "Stay near the dog or your horse at midnight."],
	["The Still Water", "February", "Nothing may be drawn from a well tonight, and whatever swims has forgotten what a hook is.", "The fish bite in half the time."],
	["The Open Hand", "March", "What is given away tonight comes back before the thaw. What is kept goes mouldy.", "Chests and the fallen hold half as many coins again."],
	["The Closed Gate", "April", "Every gate is shut and chalked with three letters, and what walks in the woods has to stay there.", "No wolves tonight, and no patrols on the roads."],
	["The Furious Host", "May", "They ride tonight. Lie down with your face to the ground and let it go over you. Or do not.", "Twice as many patrols, and they carry twice as many coins."],
	["The Silver Night", "June", "The ore grows in the rock like frost on a window, and tonight one can hear it.", "Silver shows on the compass from far away."],
	["The Night of the Little Ones", "July", "Leave a candle in the window. Those who were not baptised are looking for the way home.", "Lost names show on the compass from three times as far."],
	["The Late Fair", "August", "Nobody may lend anything tonight. So everybody sells.", "Market and people stay up three hours longer, and pay half as much again for what you bring."],
	["The Tame Wood", "September", "The hunter who shoots tonight will miss for a year. That is what the deer say, at any rate.", "Animals hear you only half as far."],
	["The Night of the Dice", "October", "Fortune has to sit down with everybody once a year, and this is the night on which she gets it over with.", "Whoever plays for coins has a full purse again."],
	["The Night of Reckoning", "November", "All that was done in the year is read aloud tonight, up there. It is a long list. Nobody comes out of it badly who was cold.", "Everything you do is worth half as much experience again."],
	["The Bright Night", "December", "The last one. The stars stand still for as long as it takes to say one name, and then it is a new year.", "Whoever has kept eleven nights should keep this one too."],
]
const FROM := 21.0
const TILL := 6.0

var story: Director
var _t := 0.0
var _told := -1
var _was := 12.0


static func kept() -> int:
	return int(Game.state.records.get("nights", 0))


static func _day() -> int:
	return int(maxf(Game.state.hour, 0.0) / 24.0)


## Which of the twelve it is, or -1 by day.
static func now() -> int:
	var h := Town.hour()
	if Game.state.mission < 1 or Game.state.hour < 0.0 or h < FROM and h >= TILL:
		return -1
	# After midnight it is still the night that was kept at midnight
	var same: bool = h < TILL and int(Game.state.records.get("night_day", -1)) == _day()
	return posmod(kept() - (1 if same else 0), ALL.size())


static func on(i: int) -> bool:
	return now() == i


func _process(dt: float) -> void:
	_t -= dt
	if _t > 0.0:
		return
	_t = 0.5
	var h := Town.hour()
	var was := _was
	_was = h
	if story.player == null or story.hud.in_cinema() or not story.player.alive() or story.player.global_position.y < -50.0 or not story._sky in Atmosphere.BY_HOUR:
		return
	var n := now()
	if n < 0:
		_told = -1
		return
	# Midnight, and he is still up
	if was > 23.0 and h < 1.0 and int(Game.state.records.get("night_day", -1)) != _day():
		Game.state.records["nights"] = kept() + 1
		Game.state.records["night_day"] = _day()
		_told = n
		_midnight(n)
		return
	if _told != n and not story.player.fighting() and story.offer.is_empty():
		_told = n
		if n == 9:
			Game.state.purses.clear()
		story.moment("sky", null, [ALL[n][0], ALL[n][1], 8.0, Look.FROST, "nights", ALL[n][2] + "\n" + ALL[n][3]])
		Sound.play("hour", -14.0)


func _midnight(n: int) -> void:
	Sound.play("toll", -10.0)
	var full := kept() == ALL.size()
	if kept() <= ALL.size():
		Game.add_xp(40)
		story.hud.gain("%s is kept. %d of %d" % [ALL[n][0], kept(), ALL.size()], Look.FROST, "nights")
	if full:
		Game.state.points += 2
		story.moment("sky", null, ["Twelve nights", "Two skill points", 8.0, Look.BRASS, "nights", "He has been awake for all of them. Whoever has done that, they say, knows what the year will bring. He would have liked to ask for something else."])
	story.main.wilds.save()
	if n == 0:
		_voices()


## In the first night the beasts speak.
func _voices() -> void:
	var p := story.player.global_position
	var dog: Dog = story.main.dog
	dog.come()
	await get_tree().create_timer(5.0, false).timeout
	if Dog.ours() and dog.visible and dog.global_position.distance_to(p) < 9.0:
		story.bark("hound", "She was cold. I lay on her until the morning. Then I was the only one of us who was warm.", "Packan")
	elif Stable.owned() and story.main.mare.visible and story.main.mare.global_position.distance_to(p) < 16.0:
		story.bark("hound", "He gives me the same oats as before the war. I have never told him that I can count.", Stable.ridden().name)
	else:
		return
	story.bark("matthias", "I have not had a drop today.")
