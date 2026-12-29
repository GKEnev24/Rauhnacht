class_name Mare
extends Node3D
## The horse he has bought (Stable). She comes when she is whistled for, carries Matthias, and waits where he leaves her.

signal hint(action: String, words: String)

const WALK := 1.7
const TROT := 5.0
const CANTER := 8.2
const GALLOP := 13.5
## Up from the ground when she leaps, metres a second.
const LEAP := 7.4
## From the saddle to her nose.
const NOSE := 1.45
## How high he sits, and how high above the ground the eye of the camera turns.
var seat := 0.90
var high := 2.35

var player: Player
var valley: Valley
var ridden := false
## What she has left for a gallop, 1 to 0. Blown, she will not be asked again until she has got some of it back.
var wind := 1.0
var blown := false
## The hour of the last step: whoever sleeps or lets time pass finds her rested.
var _hour := 0.0
var body: Steed
## Which of the horses she is: a row of Stable.HORSES.
var horse: Dictionary = Stable.HORSES.vroni
var _coming := false
var _speed := 0.0
var _pushed := 0.0
var _hop := -1.0
## How fast she was when she met a wall in this step.
var struck := 0.0
var _turn := 0.0
var _was_facing := 0.0
var _t := 0.0
var _had := false


func _ready() -> void:
	body = Steed.make(func(x: float, z: float) -> float: return valley.terrain.ground(Vector3(x, 0, z)).y)
	body.trod.connect(_trod)
	add_child(body)
	dress()


func dress() -> void:
	horse = Stable.ridden()
	body.wear(horse.look)


## Whether the ground and the hour allow it.
static func may(p: Player) -> bool:
	return Game.state.mission >= 1 and p.control and p.alive() and not (p.small or p.unarmed or p.run_only or p.hushed) and p.global_position.y > -50.0 and not Rooms.sheltered() and not p.fighting()


## She comes out of the trees at a gallop, or is simply there when nobody can see where she comes from.
func call_to() -> void:
	if ridden:
		return
	Sound.play("whistle", -4.0)
	var gap := global_position.distance_to(player.global_position)
	if not visible or gap > 60.0:
		var from := Paths.hidden(player.global_position, 18.0, 46.0)
		if from == Vector3.INF:
			from = player.global_position - player.forward() * 16.0
		global_position = valley.terrain.ground(from)
		body.stand()
	visible = true
	_coming = true


## He goes to her side, takes hold of her, and gets his foot into the stirrup.
func get_on() -> void:
	_coming = false
	_speed = 0.0
	player.board(self)


## at_once: he is simply in the saddle, as when a race begins. side: 1.0 when he gets on from her left, -1.0 from her right.
func mount(at_once := true, side := 1.0) -> void:
	ridden = true
	_coming = false
	_speed = 0.0
	_hop = -1.0
	# Both hands are for the reins: the axe goes on his back until he gets down
	_had = player.stowed
	player.stowed = true
	player.refresh()
	player.person.astride(body, at_once, side, angle_difference(rotation.y, player.facing))
	player.facing = rotation.y
	player.global_position = global_position + Vector3.UP * 0.05
	player.ride(self)
	Sound.play_at("snort", self, -4.0)
	if body:
		hint.emit("sprint", "Hold to gallop, as long as her wind lasts. Strike from the saddle as you do on foot")


## Set down beside her, on the side where there is room.
func leave() -> void:
	_part()
	for side: float in [1.0, -1.0]:
		var p := player.global_position + Basis(Vector3.UP, rotation.y).x * side * 0.95
		if Paths.open(p):
			player.global_position = valley.terrain.ground(p) + Vector3.UP * 0.05
			return


func _part() -> void:
	ridden = false
	player.person.astride(null)
	player.stowed = _had and player.stowed
	player.refresh()


## He is swept out of the saddle. She runs on without him for a while, round whatever is in her way.
func lose() -> void:
	_part()
	Sound.play_at("snort", self, 0.0, 1.15)


## Over a fence or a trunk, if she is fast enough for it. False: she stands or walks.
func leap() -> bool:
	if _speed < CANTER * 0.75:
		return false
	if _hop < 0.0 and player.is_on_floor():
		_hop = 0.0
		player.lift = LEAP * horse.leap
		Sound.play_at("hoof", self, 0.0, 0.8)
	return true


## How far the saddle rises and falls.
func bob() -> float:
	return 0.0


## By how much he leans with what he sits on.
func tilt() -> Vector2:
	return Vector2.ZERO


## How far into a gallop she is, 0 to 1.
func rush() -> float:
	return smoothstep(CANTER, GALLOP, _speed)


## One frame under him: steers towards where he wants to go and returns how fast she goes there.
func carry(want: Vector3, hurry: bool, dt: float) -> Vector3:
	var goal := 0.0
	var land := valley.terrain
	var road := smoothstep(0.05, 0.45, land.ways(global_position.x, global_position.z).r)
	var pull := 5.0
	if want.length() > 0.15:
		var turn := angle_difference(player.facing, atan2(want.x, want.z))
		if _hop < 0.0:
			player.facing += clampf(turn * 1.6, -1.0, 1.0) * dt * lerpf(2.6, 1.15, clampf(_speed / GALLOP, 0.0, 1.0))
		# First a canter; the gallop comes when she is asked for more
		_pushed = _pushed + dt if hurry else 0.0
		if hurry:
			var top: float = GALLOP * horse.pace * (1.12 if Game.has("y1") else 1.0) * lerpf(0.84, 1.0, road)
			goal = CANTER * (0.88 if blown else 1.0) if blown or _pushed < 0.7 and _speed < CANTER else top
		else:
			goal = TROT if want.length() > 0.6 else WALK
			pull = 3.2
		goal *= lerpf(1.0, 0.40, smoothstep(0.7, 2.4, absf(turn)))
		if absf(turn) > 2.0:
			pull = 9.0
	else:
		_pushed = 0.0
	# Uphill she is slower, and nothing solid is ridden through
	var ahead := land.ground(global_position + player.forward() * 2.5).y - global_position.y
	goal *= clampf(1.0 - maxf(ahead / 2.5 - 0.15, 0.0) * 1.1, 0.25, 1.0)
	if player.is_on_wall() and _hop < 0.0:
		_speed = minf(_speed, 2.0)
	struck = 0.0
	if _hop < 0.0 and _speed > 0.1:
		var stop := _speed * _speed / 180.0
		var free := _room(player.facing, NOSE + stop + _speed * dt)
		if free < NOSE + _speed * dt:
			# Against a wall or a trunk at speed he does not stay in the saddle; from a walk she just stands
			struck = _speed if _room(player.facing, NOSE + 0.6, 0.16, high) < NOSE + 0.6 else 0.0
			_speed = 0.0
			goal = 0.0
		elif free < NOSE + stop and _room(player.facing, NOSE + stop + 0.6, 0.16, high) >= NOSE + stop + 0.6:
			# She will not run into a fence that nobody asks her to leap
			_speed = maxf(_speed - 90.0 * dt, 1.0)
			goal = minf(goal, _speed)
	if _hop < 0.0:
		_speed = move_toward(_speed, goal, dt * (4.6 if goal > _speed else pull))
	_breathe(dt, road)
	_land(dt)
	return player.forward() * _speed


## How far it is free in front of her, up to this many metres; by default at the height of her chest.
func _room(angle: float, reach: float, wide := 0.34, up := 1.15) -> float:
	return Paths.free_ahead(self, Basis(Vector3.UP, angle).z, reach, wide, up, valley.terrain, [player.get_rid()])


## The way nearest to the wanted one on which she does not run into anything.
func _steer(want: float) -> float:
	var way := Paths.past(self, Basis(Vector3.UP, want).z, NOSE + 0.4 + _speed * 0.35, 0.34, 1.15, valley.terrain, [player.get_rid()])
	return atan2(way.x, way.z)


## A gallop costs wind, deep snow more of it than a road.
func _breathe(dt: float, road: float) -> void:
	if _speed > CANTER + 0.8:
		wind -= dt / (lerpf(28.0, 62.0, road) * horse.wind * (1.33 if Game.owns("horseshoe") else 1.0)) * (0.75 if Game.has("y1") else 1.0)
		if _pushed > 3.0:
			hint.emit("dodge", "Leap over what lies in the way")
	if wind <= 0.0 and not blown:
		wind = 0.0
		blown = true
		Sound.play_at("snort", self, 0.0, 0.85)


## It comes back at a trot as fast as when she stands, and no faster for his getting off: only time helps.
func _rest(dt: float) -> void:
	var hours: float = Game.state.hour - _hour
	_hour = Game.state.hour
	if not visible or _speed <= CANTER + 0.8:
		wind = minf(wind + maxf(dt / (60.0 if visible and _speed > TROT + 1.0 else 30.0), hours), 1.0)
	if wind > 0.5:
		blown = false


func _land(dt: float) -> void:
	if _hop < 0.0:
		return
	_hop += dt
	if _hop > 0.15 and player.is_on_floor():
		_hop = -1.0
		player.shake(0.22)
		Sound.play_at("hoof", self, 2.0, 0.75)
		Fx.kick(get_parent(), global_position + player.forward() * 0.5, player.forward())


func _physics_process(dt: float) -> void:
	_rest(dt)
	if not visible:
		return
	_t += dt
	if ridden:
		global_position = player.global_position
		rotation.y = player.facing
	else:
		_alone(dt)
	_turn = lerpf(_turn, angle_difference(_was_facing, rotation.y) / dt, 1.0 - exp(-8.0 * dt))
	_was_facing = rotation.y
	body.speed = _speed
	body.turning = _turn
	body.air = _hop > 0.0
	body.rise = player.velocity.y
	body.graze = move_toward(body.graze, 1.0 if not ridden and not _coming and _speed < 0.1 and fposmod(_t, 17.0) > 8.0 else 0.0, dt * 0.6)
	body.go(dt)
	body.paint("beat", body.beat * TAU)
	body.paint("run", smoothstep(1.2, 3.0, body.gait))
	body.paint("moving", smoothstep(0.0, 2.0, _speed))


## Every hoof leaves its own print where it really came down.
func _trod(at: Vector3, force: float) -> void:
	var f := Basis(Vector3.UP, rotation.y).z
	if at.y > -50.0:
		valley.terrain.press(at - f * 0.05, 0.075, 0.9, f, 1.2)
	Sound.play_at("hoof", self, -14.0 + 7.0 * force, randf_range(0.90, 1.10))
	if body.gait > 1.4:
		Fx.kick(get_parent(), at, f)


func _alone(dt: float) -> void:
	var d := (player.global_position - global_position) * Vector3(1, 0, 1)
	if d.length() > 260.0:
		visible = false
		_coming = false
	var goal := 0.0
	if _coming:
		if d.length() < 3.2:
			_coming = false
		else:
			var to := (Paths.toward(global_position, player.global_position) - global_position) * Vector3(1, 0, 1)
			rotation.y = rotate_toward(rotation.y, _steer(atan2(to.x, to.z)), dt * 3.0)
			goal = clampf((d.length() - 2.6) * 1.1, 1.2, CANTER * 0.88 if blown else 11.0)
	elif _speed > 0.3:
		rotation.y = rotate_toward(rotation.y, _steer(rotation.y), dt * 4.5)
	_speed = move_toward(_speed, goal, dt * 7.0)
	if _speed > 0.0 and _room(rotation.y, NOSE + _speed * dt) < NOSE + _speed * dt:
		_speed = 0.0
	global_position = valley.terrain.ground(global_position + Basis(Vector3.UP, rotation.y).z * _speed * dt)
