class_name Moments
extends Node
## Short films for what happens outside the chapters: a town seen for the first time, a chest, a lost name, a camp that is cleared, a
## bargain, a face nobody has met before. Each lasts a few seconds, one key ends it, and none begins in a fight, in a chapter's own
## scene or while a menu is open; then only the words are shown.
##
## What he does with his own hands is filmed too, from the finisher to the pipe. Such a film only looks on: the deed takes its time and
## goes its way whether somebody watches or not, and the key that ends the film gives back the picture and nothing else.

## How long it waits for him to have his hands free.
const PATIENCE := 5.0
## Seconds between two enemies who are shown for the first time.
const BETWEEN := 25.0

var story: Director
var _run := 0
var _on := false
var _cut := false
var _t := 0.0
var _last_sight := -BETWEEN
## A deed of his own is being filmed; which one of them, so that an older film knows that it is over.
var acting := false
var _deeds := 0
var _held_still := false


## how: "place", "thing", "man", "deed", "sky" or "view". at: a place or somebody. words: what hud.banner() is given.
## once: a flag, if it is to be shown only the first time.
func play(how: String, at: Variant, words := [], once := "") -> void:
	var hud := story.hud
	if once != "" and Game.flag(once):
		return
	if _on or story.busy:
		if not words.is_empty():
			hud.banner.callv(words)
		return
	_on = true
	_run += 1
	var run := _run
	var left := PATIENCE
	while not _may() or how in ["place", "view", "sky"] and _under_roof():
		await get_tree().process_frame
		if run != _run:
			return
		if not get_tree().paused:
			left -= get_process_delta_time()
		if left < 0.0 or not story.player.alive():
			_on = false
			if once != "":
				Game.set_flag(once)
			if not words.is_empty():
				hud.banner.callv(words)
			return
	if once != "":
		Game.set_flag(once)
	_begin()
	if not words.is_empty():
		hud.banner.callv(words)
	for s: Array in _shots(how, at):
		if s.size() == 1:
			_face()
			await _for(s[0], run)
		else:
			story.shot(s[0], s[1], s[2], s[3], s[4], s[5])
			await _for(s[3] * 0.92, run)
		if run != _run:
			return
		if _cut:
			break
	_end()


## A chapter's scene begins, or something else takes the picture: this one is over at once, and what comes next sets everything itself.
func stop() -> void:
	if acting:
		acting = false
		_deeds += 1
		_loosen()
	if _on:
		_run += 1
		_on = false
		Foe.film = false


## From in there a town, the land or the sky would be a wall seen from close by.
func _under_roof() -> bool:
	return story.inside != "" or Rooms.it != null and is_instance_valid(Rooms.it.within)


func _may() -> bool:
	var p := story.player
	return not get_tree().paused and p.alive() and p.control and p.state in ["move", "ride", "guard"] and not p.fighting() and not story.busy and not story.chasing and not story.quiet \
		and not story.hud.in_cinema() and not story.hud.dark() and story.offer.is_empty() and story.main.wilds.ways.contest == null


func _begin() -> void:
	var p := story.player
	_cut = false
	Foe.film = true
	p.control = false
	p.lock = null
	story._skippable = true
	story._prev = ""
	story.hud.prompt("", "")
	story.hud.cinema(true, true, true)
	story.air.film = 1.0
	Person.close = true


func _end() -> void:
	_on = false
	Foe.film = false
	story._calm_down()
	story._move = {}
	story._subject = null
	story._attr.dof_blur_far_enabled = false
	story._attr.dof_blur_near_enabled = false
	story.air.film = 0.0
	Person.close = false
	story.hud.cinema(false)
	story.player.cam.make_current()
	story.player.control = true


# ---- What he does himself ----

## The finishers, by the pair of movements: [from when in it, eye, what it looks at, angle, and where both have gone by the next picture].
## Measured from where he stands when it begins: x to the side of the camera, y up, z towards the enemy.
const KILLS := {
	1: [[-9.0, Vector3(3.3, 0.85, 0.5), Vector3(0, 1.05, 0.65), 44.0, Vector3(2.7, 0.75, 0.5), Vector3(0, 1.25, 0.6)],
		[0.40, Vector3(1.75, 0.75, 2.15), Vector3(0, 1.40, 0.35), 48.0, Vector3(1.65, 0.70, 2.05), Vector3(0, 1.00, 0.65)],
		[1.02, Vector3(-2.3, 0.45, 2.6), Vector3(0, 0.75, 0.8), 44.0, Vector3(-2.5, 0.50, 2.7), Vector3(0, 0.80, 0.8)]],
	2: [[-9.0, Vector3(3.2, 1.0, 0.6), Vector3(0, 1.05, 0.7), 44.0, Vector3(2.5, 1.05, 0.7), Vector3(0, 1.10, 0.8)],
		[0.62, Vector3(2.0, 1.55, -0.55), Vector3(0, 0.95, 1.05), 46.0, Vector3(2.05, 1.40, -0.45), Vector3(0, 0.90, 1.15)],
		[1.12, Vector3(-1.5, 0.30, 3.2), Vector3(0, 0.85, 0.9), 46.0, Vector3(-1.6, 0.35, 3.3), Vector3(0, 0.95, 0.6)]],
	3: [[-9.0, Vector3(3.3, 0.8, 0.6), Vector3(0, 1.0, 0.7), 46.0, Vector3(2.8, 0.75, 1.0), Vector3(0, 0.95, 1.0)],
		[0.74, Vector3(0.6, 0.38, 3.9), Vector3(0, 1.25, 1.0), 48.0, Vector3(0.55, 0.42, 3.8), Vector3(0, 1.30, 1.1)],
		[1.34, Vector3(-2.3, 0.70, 1.9), Vector3(0, 0.65, 1.8), 42.0, Vector3(-2.4, 0.75, 1.7), Vector3(0, 0.80, 1.6)]],
	4: [[-9.0, Vector3(3.2, 0.95, 0.6), Vector3(0, 1.05, 0.7), 44.0, Vector3(2.6, 1.0, 0.7), Vector3(0, 1.10, 0.7)],
		[0.42, Vector3(1.35, 1.20, 0.75), Vector3(0, 1.22, 0.70), 46.0, Vector3(1.20, 1.20, 0.75), Vector3(0, 1.22, 0.70)],
		[1.04, Vector3(-3.0, 0.65, 1.0), Vector3(0, 0.90, 0.9), 46.0, Vector3(-3.1, 0.60, 1.2), Vector3(0, 0.75, 1.1)]],
}
## Everything else, the same way but with seconds in front; a deed that takes longer begins again with the first. "face", "mouth": it looks at his head,
## and x, y, z are measured from there. More than one row: not the same picture every time.
const DEEDS := {
	"": [
		[[1.2, Vector3(2.2, 1.35, 1.7), Vector3(0, 1.20, 0.2), 40.0, Vector3(1.9, 1.30, 1.7)], [9.0, Vector3(-0.70, -0.03, 1.05), "face", 34.0, Vector3(-0.60, 0.0, 0.95)]],
		[[1.3, Vector3(-1.0, 1.75, -1.7), Vector3(0, 1.25, 0.7), 46.0, Vector3(-0.9, 1.70, -1.4)], [9.0, Vector3(0.85, 0.02, 0.85), "face", 34.0, Vector3(0.75, 0.0, 0.85)]],
	],
	"pickup": [
		[[0.95, Vector3(2.0, 1.25, 1.6), Vector3(0, 1.10, 0.4), 40.0, Vector3(1.8, 1.20, 1.5)], [9.0, Vector3(-0.85, 1.35, 1.25), Vector3(0, 1.05, 0.50), 38.0, Vector3(-0.75, 1.30, 1.15)]],
		[[1.0, Vector3(-0.8, 1.90, -0.9), Vector3(0, 0.95, 0.7), 46.0, Vector3(-0.7, 1.80, -0.75)], [9.0, Vector3(0.85, -0.02, 0.85), "face", 36.0, Vector3(0.75, 0.0, 0.85)]],
	],
	"kneel_work": [
		[[1.15, Vector3(2.2, 0.85, 1.6), Vector3(0, 0.80, 0.25), 42.0, Vector3(1.8, 0.65, 1.5)], [9.0, Vector3(0.95, 0.60, 1.45), Vector3(0, 0.34, 0.42), 36.0, Vector3(0.80, 0.52, 1.35)]],
		[[1.2, Vector3(-2.7, 0.55, 1.2), Vector3(0, 0.80, 0.3), 40.0, Vector3(-2.3, 0.45, 1.3)], [9.0, Vector3(-0.75, -0.02, 0.95), "face", 36.0, Vector3(-0.62, 0.0, 0.90)]],
		[[1.2, Vector3(0.7, 1.95, -1.3), Vector3(0, 0.55, 0.6), 46.0, Vector3(0.65, 1.55, -1.0)], [9.0, Vector3(-1.0, 0.45, 1.35), Vector3(0, 0.36, 0.40), 36.0, Vector3(-0.85, 0.42, 1.30)]],
	],
	"pray": [
		[[1.3, Vector3(2.1, 0.95, 1.7), Vector3(0, 0.85, 0.25), 42.0, Vector3(1.8, 0.85, 1.6)], [9.0, Vector3(-0.75, -0.02, 0.95), "face", 36.0, Vector3(-0.62, 0.0, 0.88)]],
		[[1.4, Vector3(-1.1, 1.35, -2.0), Vector3(0, 0.95, 1.0), 48.0, Vector3(-1.0, 1.25, -1.6)], [9.0, Vector3(0.85, 0.0, 0.85), "face", 36.0, Vector3(0.72, 0.02, 0.80)]],
	],
	"fell": [
		[[1.7, Vector3(2.7, 0.75, 0.9), Vector3(0, 0.95, 0.55), 42.0, Vector3(2.3, 0.70, 1.0)], [1.6, Vector3(1.25, 1.00, 2.7), Vector3(0, 1.00, 0.5), 46.0, Vector3(1.35, 0.95, 2.6)], [1.5, Vector3(-1.6, 1.55, -2.4), Vector3(0, 1.0, 0.8), 46.0, Vector3(-1.4, 1.50, -2.2)]],
	],
	"skin": [
		[[1.3, Vector3(2.2, 0.95, 1.5), Vector3(0, 0.60, 0.5), 42.0, Vector3(1.9, 0.85, 1.5)], [1.2, Vector3(-0.8, 0.10, 1.0), "face", 36.0, Vector3(-0.7, 0.08, 0.95)], [9.0, Vector3(0.75, 1.15, 1.35), Vector3(0, 0.40, 0.55), 40.0, Vector3(0.95, 1.05, 1.35)]],
	],
	"fish": [
		[[1.5, Vector3(2.4, 0.80, 1.7), Vector3(0, 0.60, 0.4), 40.0, Vector3(2.0, 0.65, 1.7)], [1.5, Vector3(-0.75, 0.0, 0.95), "face", 34.0, Vector3(-0.65, 0.0, 0.90)]],
	],
	"smoke": [
		[[2.3, Vector3(0.92, -0.02, 0.72), "mouth", 34.0, Vector3(0.98, -0.02, 0.55)], [2.1, Vector3(-0.45, -0.06, 1.25), "mouth", 36.0, Vector3(-0.62, -0.04, 1.35)], [2.6, Vector3(1.0, 1.75, -2.5), Vector3(0, 1.62, 1.5), 48.0, Vector3(1.15, 1.85, -3.1)]],
	],
	"open": [
		[[9.0, Vector3(1.5, 1.35, 1.45), Vector3(0, 0.80, 0.40), 42.0, Vector3(1.25, 1.25, 1.45)]],
		[[9.0, Vector3(-1.9, 1.10, 1.0), Vector3(0, 0.80, 0.45), 42.0, Vector3(-1.6, 1.05, 1.15)]],
	],
}


## He begins something: if nothing speaks against it, it is filmed until it is done.
func deed(what: String) -> void:
	var p := story.player
	var kill := what == "kill"
	# Out of the pack: until it is closed
	while get_tree().paused:
		await get_tree().process_frame
	if story.fast or story.rush or _on or acting or not p.alive() or story.quiet or story.chasing or story._turning or story.hud.in_cinema() or story.hud.dark() or p.small \
			or not kill and (story.busy or p.fighting() or not story.offer.is_empty()):
		return
	acting = true
	_deeds += 1
	var run := _deeds
	var state := p.state
	if kill:
		_held_still = true
		Foe.film = true
		p._side = 0.0
	elif what == "smoke":
		p.control = false
		p.lay_by()
	story._skippable = true
	story._skip = false
	story._prev = ""
	story.hud.prompt("", "")
	story.hud.cinema(true, true, true)
	story.air.film = 1.0
	Person.close = true
	if kill:
		await _film_kill(run)
	else:
		var rows: Array = DEEDS.get("pray" if what == "warm" else what, DEEDS[""])
		var row: Array = rows[run % rows.size()]
		var side := _side_for(p, row[0][1])
		var i := 0
		while _goes_on(run, state):
			var s: Array = row[i % row.size()]
			_take(p.global_position, p.forward(), side, s[1], s[2], s[3], s[4], s[2], s[0] if s[0] < 5.0 else 2.2)
			var till: float = s[0]
			while till > 0.0 and _goes_on(run, state):
				await get_tree().process_frame
				if not get_tree().paused:
					till -= get_process_delta_time()
			i += 1
			if i >= row.size() and what in ["smoke", "fish"]:
				break
	if run != _deeds:
		return
	acting = false
	_loosen()
	if what == "smoke":
		p.control = true
		p.take_up()
	story._move = {}
	story._subject = null
	story._attr.dof_blur_far_enabled = false
	story._attr.dof_blur_near_enabled = false
	story.air.film = 0.0
	Person.close = false
	story.hud.cinema(false)
	p.cam.make_current()


## Until no deed is being filmed any more.
func watched() -> void:
	while acting:
		await get_tree().process_frame


func _loosen() -> void:
	if _held_still and not story._turning:
		Foe.film = false
	_held_still = false


func _goes_on(run: int, state: String) -> bool:
	var p := story.player
	return run == _deeds and acting and not story._skip and p.alive() and p.state == state and (state == "execute" or not p.fighting())


func _film_kill(run: int) -> void:
	var p := story.player
	var v := p._victim
	var o := p.killing_from
	var f := ((v.global_position - o) * Vector3(1, 0, 1)).normalized()
	# Somebody great needs a wider picture; and who stays on his knees must not be filmed from behind
	var wide := maxf(1.0 + (v.size - 1.0) * 1.3, 1.0)
	var row: Array = KILLS[p.killing]
	if not p.killing_ends:
		row = [row[0], KILLS[2][1], KILLS[1][0].duplicate()]
		row[1] = row[1].duplicate()
		row[1][0] = 0.45 if p.killing == 1 else 0.62
		row[2][0] = 1.10
		row[2][1] = Vector3(-3.0, 0.8, 0.4)
		row[2][4] = Vector3(-3.2, 0.9, 0.3)
	var side := _side_for(p, row[0][1])
	for i in row.size():
		var s: Array = row[i]
		var next: float = row[i + 1][0] if i + 1 < row.size() else Person.moves["kill_%d" % p.killing].len
		_take(o, f, side, _back(s[1], wide), s[2] * Vector3(1, lerpf(1.0, wide, 0.4), 1), s[3], _back(s[4], wide), s[5] * Vector3(1, lerpf(1.0, wide, 0.4), 1), next - maxf(s[0], -0.4))
		while _goes_on(run, "execute") and p.killing_for() < next:
			await get_tree().process_frame
		if not _goes_on(run, "execute"):
			return


## A place of the camera, further off by so much.
func _back(eye: Vector3, wide: float) -> Vector3:
	var mid := Vector3(0, 0.9, 0.8)
	return mid + (eye - mid) * wide


## One picture, told in his own directions.
func _take(o: Vector3, f: Vector3, side: float, eye: Vector3, look: Variant, angle: float, eye_to: Vector3, look_to: Variant, secs: float) -> void:
	var r := f.cross(Vector3.UP) * side
	if look is String:
		o = story.player.person.bone_position("head") + Vector3.UP * 0.05
	var spot := func(q: Vector3) -> Vector3: return o + r * q.x + Vector3.UP * q.y + f * q.z
	var a: Vector3
	var b: Vector3
	if look is String:
		a = o + Vector3.DOWN * (0.11 if look == "mouth" else 0.0)
		b = a
	else:
		a = spot.call(look)
		b = spot.call(look_to)
	story.shot(_off_the_ground(story._drawn_in(a, spot.call(eye))), a, angle, secs, _off_the_ground(story._drawn_in(b, spot.call(eye_to))), b)


func _off_the_ground(q: Vector3) -> Vector3:
	return _over(q, 0.28)


## The side with more room for the camera; with room on both, now this one and now the other.
func _side_for(p: Player, eye: Vector3) -> float:
	var o := p.global_position + Vector3.UP * 1.1
	var r := p.forward().cross(Vector3.UP)
	var far := func(s: float) -> float: return o.distance_to(story._drawn_in(o, o + (r * s * absf(eye.x) + p.forward() * eye.z) * 1.15))
	var one: float = far.call(1.0)
	var other: float = far.call(-1.0)
	if absf(one - other) < 0.3:
		return 1.0 if _deeds % 2 else -1.0
	return 1.0 if one > other else -1.0


func _for(secs: float, run: int) -> void:
	await story.wait(secs)
	if run == _run and (story._skip or story.rush):
		_cut = true


func _face() -> void:
	story._frame(story.player.person.who)


## The pictures of one film: [from, look, angle, seconds, to, look to], or [seconds] for his face.
func _shots(how: String, at: Variant) -> Array:
	var p := story.player
	var head := p.person.bone_position("head")
	var ahead := p.forward()
	var o: Vector3 = p.global_position if at == null or at is Node3D and not is_instance_valid(at) else ((at as Node3D).global_position if at is Node3D else at)
	var way := (o - p.global_position) * Vector3(1, 0, 1)
	var far := way.length()
	way = way / far if far > 0.3 else ahead
	match how:
		"place":
			# Up over his head and towards it
			var from := _over(head - way * 3.0 + Vector3.UP * 1.0, 0.6)
			var to := _over(p.global_position + way * minf(far * 0.45, 45.0) + Vector3.UP * 8.0, 7.0)
			return [[from, o + Vector3.UP * 2.0, 46.0, 3.6, to, o + Vector3.UP * 1.5], [1.2]]
		"thing":
			# Seen from above its lid, or the view would begin inside it
			var eye := o + Vector3.UP * 1.25
			return [[story._drawn_in(eye, eye - way.rotated(Vector3.UP, 0.95) * 2.1 - Vector3.UP * 0.15), o + Vector3.UP * 0.35, 40.0, 2.0,
				story._drawn_in(eye, eye - way.rotated(Vector3.UP, 0.45) * 1.8 - Vector3.UP * 0.20), o + Vector3.UP * 0.35], [1.1]]
		"man":
			var face := _head_of(at, o)
			var mid := (head + face) / 2.0
			var side := way.cross(Vector3.UP)
			var off := side * (minf(far, 6.0) * 1.0 + 1.7)
			return [[story._drawn_in(mid, mid + off + way * 0.7), mid + Vector3.DOWN * 0.15, 40.0, 2.0, story._drawn_in(mid, mid + off - way * 0.3), mid + Vector3.DOWN * 0.15],
				[story._drawn_in(face, face - way.rotated(Vector3.UP, 0.4) * 1.5), face, 34.0, 1.4, story._drawn_in(face, face - way.rotated(Vector3.UP, 0.4) * 1.3), face]]
		"sky":
			var eye := head + Vector3.UP * 0.2
			var from := story._drawn_in(eye, eye - ahead * 2.4)
			return [[from, from + ahead * 10.0 + Vector3.UP * 13.0, 50.0, 3.4, from, from + ahead * 10.0 + Vector3.UP * 0.6]]
		"view":
			# From behind him up over the trees, to where the land lies open
			var eye := head + Vector3.UP * 0.3
			var open := _open(eye)
			p.facing = atan2(open.x, open.z)
			return [[story._drawn_in(eye, eye - open * 2.6), eye + open * 200.0, 50.0, 5.5, _over(eye - open * 12.0 + Vector3.UP * 44.0, 40.0), eye + open * 200.0 - Vector3.UP * 15.0]]
	# A deed: low, and half round him
	var low := p.global_position + Vector3.UP * (1.3 if p.state != "ride" else 2.0)
	var wide := 2.5 if p.state != "ride" else 4.2
	return [[story._drawn_in(low, low + ahead.rotated(Vector3.UP, 0.95) * wide - Vector3.UP * 0.6), low + Vector3.UP * 0.2, 44.0, 2.8,
		story._drawn_in(low, low + ahead.rotated(Vector3.UP, -0.45) * wide * 0.95 + Vector3.UP * 0.15), low + Vector3.UP * 0.3]]


func _head_of(who: Variant, o: Vector3) -> Vector3:
	if who is Actor or who is Fighter:
		return who.person.bone_position("head") + Vector3.UP * 0.05
	if who is Mare and who.body:
		return who.body.point("head", Vector3(0, 1.75, 1.2))
	if who is Beast:
		return o - who.global_basis.z.normalized() * 0.45 + Vector3.UP * 0.65
	return o + Vector3.UP * 0.8


## Which way the ground hides the least of the country.
func _open(eye: Vector3) -> Vector3:
	var best := Vector3.FORWARD
	var least := INF
	for i in 24:
		var d := Basis(Vector3.UP, TAU * i / 24.0) * Vector3.FORWARD
		var worst := -INF
		for far: float in [25.0, 60.0, 120.0, 220.0, 400.0]:
			var q := eye + d * far
			worst = maxf(worst, (story.valley.terrain.ground(q).y - eye.y) / far)
		if worst < least:
			least = worst
			best = d
	return best


## Not in the ground, and not in the slope.
func _over(q: Vector3, least: float) -> Vector3:
	if story.inside == "":
		q.y = maxf(q.y, story.valley.terrain.ground(q).y + least)
	return q


## Somebody of a kind that he has never fought comes at him: for two seconds everybody holds his breath, and he sees who it is.
func sight(f: Foe) -> void:
	var key := "sight_" + f.kind
	if f.boss() or f.team != 1 or Game.flag(key):
		return
	var p := story.player
	var left := 6.0
	while true:
		await get_tree().create_timer(0.1, false).timeout
		left -= 0.1
		if left < 0.0 or not is_instance_valid(f) or not f.alive() or not p.alive() or Game.flag(key):
			return
		if not _on and p.control and p.state in ["move", "guard"] and not p.small and not story.chasing and not story.quiet and not story._turning and not story.hud.in_cinema() and not story.hud.dark() \
				and Time.get_ticks_msec() / 1000.0 - _last_sight > BETWEEN and f.visible and f.state == "move" and f.flat_to(p) < 13.0 and p.cam.is_position_in_frustum(f.center()) \
				and story._clear(p.cam.global_position, f.heart()):
			break
	Game.set_flag(key)
	_last_sight = Time.get_ticks_msec() / 1000.0
	_on = true
	_run += 1
	var run := _run
	var lock := p.lock
	_begin()
	f.hold_still()
	var d := p.global_position - f.global_position
	f.facing = atan2(d.x, d.z)
	var tall := story._stands(f)
	var from := story._lens(f, 0.5, 4.2 * f.size, tall * 0.55)
	story.shot(from, f.global_position + Vector3.UP * tall * 0.88, 42.0, 2.0, story._lens(f, 0.2, 3.3 * f.size, tall * 0.75), f.global_position + Vector3.UP * tall * 1.0)
	var human: bool = f.data.get("human", false)
	f.person.play("ready" if human else "roar", 0.15)
	Sound.play_at("grunt" if human else "roar", f, 0.0, 1.1 if human else 1.25, 60.0)
	story.hud.banner(f.data.name, "", 1.0, Look.BLOOD)
	await _for(1.9, run)
	if run != _run:
		return
	_end()
	if is_instance_valid(lock) and lock.alive():
		p.lock = lock


func _process(dt: float) -> void:
	_t += dt
	if _t < 0.5:
		return
	_t = 0.0
	if _on or story.player == null or story.inside != "" or story.busy or Game.state.mission < 1:
		return
	# The first sight of a town
	var p := story.player.global_position
	for i in story.valley.wide.plan.places.size():
		var q: Array = story.valley.wide.plan.places[i]
		var far := Vector2(p.x - q[1], p.z - q[3]).length()
		if far < q[4] + 70.0 and far > 15.0 and not Game.flag("town%d" % i):
			play("place", Vector3(q[1], story.valley.terrain.height(q[1], q[3]), q[3]), [q[0], "", 3.0, Look.BONE, "house"], "town%d" % i)
			return
