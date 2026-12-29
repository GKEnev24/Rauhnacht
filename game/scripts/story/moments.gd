class_name Moments
extends Node
## Short films for what happens outside the chapters: a town seen for the first time, a chest, a lost name, a camp that is cleared, a
## bargain, a face nobody has met before. Each lasts a few seconds, one key ends it, and none begins in a fight, in a chapter's own
## scene or while a menu is open; then only the words are shown.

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
	while not _may():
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
	if _on:
		_run += 1
		_on = false
		Foe.film = false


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
	story.air.film = 0.0
	Person.close = false
	story.hud.cinema(false)
	story.player.cam.make_current()
	story.player.control = true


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
			var eye := o + Vector3.UP * 0.7
			return [[story._drawn_in(eye, eye - way.rotated(Vector3.UP, 0.95) * 2.1 + Vector3.UP * 0.35), o + Vector3.UP * 0.35, 38.0, 2.0,
				story._drawn_in(eye, eye - way.rotated(Vector3.UP, 0.45) * 1.7 + Vector3.UP * 0.25), o + Vector3.UP * 0.3], [1.1]]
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
