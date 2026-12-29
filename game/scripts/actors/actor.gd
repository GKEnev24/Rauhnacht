class_name Actor
extends Node3D
## Someone in a scene: stands, turns, walks where told, talks.

signal arrived

var person: Person
var who := ""
var rest := "idle"
var facing := 0.0
var watch: Node3D
var _goal := Vector3.INF
var _speed := 1.5
var _once := 0.0
var _way := Vector3.INF
var _way_t := 0.0
var _leaving := false
var _check := 0.0
## Errands in quiet times, one after another: [place, facing, pose there, seconds there, pace].
var rounds: Array = []
var _leg := 0
var _stay := 0.0
var _step := 0.0
## Within a house the way is known, corner by corner.
var straight := false
## What to do on arrival: [facing, pose]. And a way broken off because a scene began: [goal, speed, facing, pose].
var _then: Array = []
var _held: Array = []
## Has only just been called in: a scene that opens now wants them in place, not on the way.
var fresh := 0.0
var _from := Vector3.INF
var _from_t := 0.0
## Whoever is speaking in a scene, and whether the village is at peace.
static var speaker: Node3D
static var calm := false


static func make(parent: Node, name_: String, at: Vector3, face := 0.0, anim := "idle", model := "") -> Actor:
	var a := Actor.new()
	a.who = name_
	a.rest = anim
	a.facing = face
	a.person = Person.create(model if model != "" else name_)
	a.add_child(a.person)
	parent.add_child(a)
	a.add_to_group("actors")
	a.global_position = at
	a.rotation.y = face
	a.person.loop(anim, 0.0)
	a.person.player.seek(randf() * 1.5)
	if anim == "sit":
		a._take_seat()
	return a


func seated() -> bool:
	return rest.begins_with("sit")


## Whoever sits down draws the nearest stool under them, as high as they need it, or has one of their own: the pose alone would be sitting on the air.
func _take_seat(over := 0.0) -> void:
	var k := person.skeleton.motion_scale * person.scale.y
	var at := (global_position if over <= 0.0 else _spot) + Town.SEAT.rotated(Vector3.UP, facing) * k
	var near: Node3D = null
	for s: Node3D in get_tree().get_nodes_in_group("seats"):
		if not s.is_queued_for_deletion() and s.global_position.distance_to(at) < (0.6 if near == null else near.global_position.distance_to(at)):
			near = s
	if near == null:
		near = Town.seat(get_parent(), at, facing)
		tree_exited.connect(near.queue_free)
	var fit := Vector3.ONE * Town.STOOL * k
	if over <= 0.0:
		near.global_position = at
		near.scale = fit
		return
	var t := create_tween().set_parallel()
	t.tween_property(self, "global_position", _spot, over)
	t.tween_property(near, "global_position", at, over)
	t.tween_property(near, "scale", fit, over)


## The place they were sent to, once they are there.
var _spot := Vector3.INF


func walk(p: Vector3, speed := 1.45) -> void:
	_goal = p
	_speed = speed
	_way_t = 0.0
	_from = Vector3.INF
	_then = []
	_held = []
	# Who gets up to go somewhere stands when they are there
	if seated():
		rest = "idle"


## Walks to a place and takes up a pose there.
func settle_at(p: Vector3, face: float, pose: String, speed := 1.45) -> void:
	walk(p, speed)
	rest = "idle"
	_then = [face, pose]


## Is simply there, in a pose.
func put(p: Vector3, face: float, pose: String) -> void:
	_goal = Vector3.INF
	_then = []
	_held = []
	_fell = 0.0
	global_position = p
	facing = face
	rotation.y = face
	rest = pose
	person.loop(pose, 0.0)
	if pose == "sit":
		_take_seat()


## A scene begins: whoever was on the way somewhere stops where they are, so that nobody strolls out of the picture.
func halt() -> void:
	if _leaving:
		queue_free()
		return
	if _fell > 0.0:
		_fell = 0.0
		person.loop(rest, 0.2)
	if _goal == Vector3.INF:
		return
	if fresh > 0.0 and not _then.is_empty():
		put(_goal, _then[0], _then[1])
		return
	_held = [_goal, _speed] + (_then if not _then.is_empty() else [INF, rest])
	_goal = Vector3.INF
	_then = []
	rest = "idle"
	person.loop(rest, 0.3)


## The scene is over: on with it, unless the scene gave them something else to do.
func resume() -> void:
	if _held.is_empty() or _goal != Vector3.INF or rest != "idle":
		return
	var h := _held
	settle_at(h[0], h[2], h[3], h[1])


## Pulls itself up out of the drift that had covered it.
func dig_out() -> void:
	person.position.y = -1.1
	Fx.snow(self, global_position, 50, 1.4)
	Sound.play_at("rock", self, -8.0, 1.4)
	create_tween().tween_property(person, "position:y", 0.0, 1.1).set_trans(Tween.TRANS_SINE)


func _arrive() -> void:
	_spot = _goal
	_goal = Vector3.INF
	if not _then.is_empty():
		if _then[0] != INF:
			facing = _then[0]
		rest = _then[1]
		_then = []
	# Nobody marches on the spot
	if rest.begins_with("walk") or rest.begins_with("jog") or rest == "sprint":
		rest = "idle"
	if seated():
		# Something stood in the way: nobody sits down where there is no seat
		if flat_to_point(_spot) > 0.5:
			rest = "idle"
		else:
			_take_seat(0.35)
	person.loop(rest, 0.35)
	arrived.emit()


## Run over by a horse: down on his back, up again after a while, and on with whatever he was doing.
var _fell := 0.0
var _thrown := Vector3.ZERO

const LIES := 1.5


func bowl_over(way: Vector3, fast: float) -> void:
	facing = atan2(-way.x, -way.z)
	rotation.y = facing
	_thrown = way * clampf(fast * 0.55, 2.5, 7.0)
	_fell = LIES + person.length("getup") / 1.3
	_once = 0.0
	person.play("knockdown", 0.06, 1.2)
	Sound.play_at("hit_flesh", self, 0.0, 0.7)
	Sound.play_at("grunt", self, 0.0, randf_range(0.95, 1.2), 40.0)
	if not Rooms.under_roof(global_position):
		Fx.snow(self, global_position + Vector3.UP * 0.3, 30, 1.4)


func down() -> bool:
	return _fell > 0.0


func child() -> bool:
	return person.bone_position("head").y - global_position.y < 1.3


func _lie(dt: float) -> void:
	var was := _fell
	_fell -= dt
	var to := global_position + _thrown * dt
	if _thrown.length() > 0.1 and Paths.open(to):
		global_position = to
		_drop()
	else:
		_thrown = Vector3.ZERO
	_thrown = _thrown.move_toward(Vector3.ZERO, 9.0 * dt)
	var up := person.length("getup") / 1.3
	if was > up and _fell <= up:
		person.play("getup", 0.2, 1.3)
	if _fell <= 0.0:
		_from = Vector3.INF
		person.loop(rest, 0.3)


## Goes away for good: off the scene on foot, and gone only once nobody can see it.
func leave(speed := 1.9) -> void:
	_leaving = true
	watch = null
	rest = "idle"
	if _goal == Vector3.INF:
		_speed = speed


func flat_to_point(p: Vector3) -> float:
	return Vector2(p.x - global_position.x, p.z - global_position.z).length()


## A gesture, then back to resting.
func act(anim: String, speed := 1.0) -> void:
	if _fell > 0.0:
		return
	if seated():
		if anim != "talk":
			return
		anim = "sit_talk"
	person.play(anim, 0.2, speed)
	_once = person.length(anim) / speed - 0.2


func look(p: Vector3) -> void:
	# On a seat only the head turns
	if seated():
		return
	var d := p - global_position
	if Vector2(d.x, d.z).length() > 0.05:
		facing = atan2(d.x, d.z)


func _depart(dt: float) -> void:
	_check -= dt
	if _check > 0.0:
		return
	_check = 0.4
	var p := Paths.it.player if Paths.it else null
	if p == null or p.global_position.distance_to(global_position) > 10.0 and not Paths.seen(global_position):
		queue_free()
		return
	for o: Node in get_tree().get_nodes_in_group("fighters"):
		if o is Foe and o.team == 1 and o.awake and o.alive() and o.flat_to(self) < 30.0:
			_speed = maxf(_speed, 5.2)
	if _goal == Vector3.INF:
		var to := Paths.hidden(global_position, 8.0, 30.0)
		_goal = to if to != Vector3.INF else global_position + ((global_position - p.global_position) * Vector3(1, 0, 1)).normalized() * 15.0


func _physics_process(dt: float) -> void:
	if _fell > 0.0:
		_lie(dt)
		return
	_attend()
	fresh -= dt
	if _leaving:
		_depart(dt)
	elif calm and not rounds.is_empty() and Paths.it and Paths.it.player.global_position.distance_to(global_position) < 33.0 and _goal == Vector3.INF and _once <= 0.0:
		_stay -= dt
		if _stay <= 0.0:
			_errand()
	if _goal != Vector3.INF:
		var d := (_goal - global_position) * Vector3(1, 0, 1)
		if d.length() < 0.15:
			_arrive()
		elif _blocked(dt):
			if _leaving:
				_goal = Vector3.INF
				person.loop("idle", 0.3)
			else:
				_arrive()
		else:
			_way_t -= dt
			if _way_t <= 0.0:
				_way_t = 0.4
				_way = _goal if straight else Paths.toward(global_position, _goal)
			var to := (_way - global_position) * Vector3(1, 0, 1)
			if to.length() < 0.2:
				to = d
				_way_t = 0.0
			facing = rotate_toward(facing, atan2(to.x, to.z), 7.0 * dt)
			var by := to.normalized() * minf(_speed * dt, to.length())
			global_position += by
			_round_others(dt)
			_tread(by.length())
			person.go("sprint" if _speed > 5.3 else ("jog_f" if _speed > 2.5 else "walk_f"), _speed, 0.25)
			_drop()
	elif _once > 0.0:
		_once -= dt
		if _once <= 0.0:
			person.loop(rest, 0.3)
	if watch and is_instance_valid(watch) and _goal == Vector3.INF:
		look(watch.global_position)
	rotation.y = rotate_toward(rotation.y, facing, 5.0 * dt) if absf(angle_difference(rotation.y, facing)) > 0.01 else facing


## Sets off for the next errand, if there is a way.
func _errand() -> void:
	_leg = (_leg + 1) % rounds.size()
	var r: Array = rounds[_leg]
	_stay = r[3] * randf_range(0.7, 1.4)
	if not Paths.reaches(global_position, r[0]):
		return
	settle_at(r[0], r[1], r[2], r[4])


## Whether the way has led nowhere for a while: something stands in it.
func _blocked(dt: float) -> bool:
	_from_t += dt
	if _from == Vector3.INF:
		_from = global_position
		_from_t = 0.0
	if _from_t < 0.9:
		return false
	var got := ((global_position - _from) * Vector3(1, 0, 1)).length()
	_from = global_position
	_from_t = 0.0
	return got < _speed * 0.9 * 0.2


## Eyes go to whoever speaks, or to the stranger who comes close.
func _attend() -> void:
	var p := Paths.it.player if Paths.it else null
	if is_instance_valid(speaker) and speaker != self and speaker.global_position.distance_to(global_position) < 14.0:
		person.gaze = speaker
	elif p and p.is_inside_tree() and p.global_position.distance_to(global_position) < (14.0 if speaker == self else 6.0):
		person.gaze = p
	else:
		person.gaze = null


## Two people do not walk through one another.
func _round_others(dt: float) -> void:
	var near: Array = get_tree().get_nodes_in_group("actors")
	if Paths.it and Paths.it.player:
		near.append(Paths.it.player)
	for o: Node3D in near:
		var off := (global_position - o.global_position) * Vector3(1, 0, 1)
		var l := off.length()
		if o != self and l < 0.75 and l > 0.01 and o.visible:
			var side := off.cross(Vector3.UP) * 0.7
			global_position += (off + side).normalized() * (0.75 - l) * 6.0 * dt


## Tracks and footfalls.
func _tread(by: float) -> void:
	_step += by / (0.72 if _speed < 2.5 else 1.15)
	if _step < 1.0:
		return
	_step -= 1.0
	_leg_side = -_leg_side
	var p := Paths.it.player if Paths.it else null
	if p == null or p.global_position.distance_to(global_position) > 28.0:
		return
	var out := global_position.y > -50.0 and not Rooms.under_roof(global_position)
	if p.terrain and out:
		p.terrain.press(global_position + global_basis.x.normalized() * 0.11 * _leg_side, 0.07, 0.75, global_basis.z, 1.7)
	Sound.play_at("step_%s_%d" % ["snow" if out else "stone", randi() % 4], self, -15.0, randf_range(0.9, 1.1), 18.0)


var _leg_side := 1.0


func _drop(by := 0.3, knee := 0.4) -> void:
	# No higher than a step: from the hip a sill, a balcony and an eave would each be the next stair, up to the ridge
	var from := global_position + Vector3.UP * knee
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 4.0, 1))
	if not hit.is_empty():
		global_position.y = lerpf(global_position.y, hit.position.y, by)
