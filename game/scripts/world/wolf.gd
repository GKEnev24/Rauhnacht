class_name Wolf
extends Beast
## A wolf of a pack. They go round a man at a distance and come in one at a time, as everybody does who hunts together; when half of them
## lie in the snow, the others remember that they have somewhere else to be. No wolf comes near a fire.

## Metres between them and him while they wait.
const ROUND := 8.5
const BITE := 9.0

var _turn_t := 0.0
var _side_way := 1.0
var _bitten := false
var _howl := 0.0


func hunts() -> bool:
	return alive() and state in ["ring", "crouch", "spring", "past"]


func _pack() -> Array:
	return herd.filter(func(o: Variant) -> bool: return is_instance_valid(o) and o.alive())


func wound(dmg: float) -> void:
	super(dmg)
	if not alive():
		var left := _pack()
		if left.size() * 2 <= herd.size():
			for o: Wolf in left:
				o.state = ""
				o._bolt_off()
		else:
			for o: Wolf in left:
				o._turn_t = maxf(o._turn_t, 2.6)


## A wolf that is hurt does not run while the pack stands.
func _bolt_off() -> void:
	if alive() and state != "" and herd.size() > 1 and _pack().size() * 2 > herd.size() or herd.size() == 1 and hp > data.hp * 0.3:
		_rouse()
		return
	if state != "flee":
		Sound.play_at("snarl", self, -10.0, 1.6)
	super()


func _rouse() -> void:
	for o: Wolf in _pack():
		if not o.state in ["ring", "crouch", "spring", "past", "flee"]:
			o.state = "ring"
			o._t = 0.0
			o._side_way = 1.0 if randf() < 0.5 else -1.0
			o._turn_t = 2.0 + 1.7 * herd.find(o) + randf()


func _physics_process(dt: float) -> void:
	if state in ["dead", "flee"] or not alive():
		super(dt)
		return
	_t += dt
	var to := (player.global_position - global_position) * Vector3(1, 0, 1)
	var gap := to.length()
	if state in ["graze", "look"]:
		if Rooms.sheltered():
			_go(0.0, dt)
			return
		# They have heard him long ago. They come and look
		_dir = _dir.slerp(to.normalized(), 1.0 - exp(-3.0 * dt)).normalized() if _dir.dot(to.normalized()) > -0.95 else _dir.rotated(Vector3.UP, dt)
		_howl -= dt
		if herd.find(self) == 0 and _howl <= 0.0 and gap > 25.0:
			_howl = 30.0
			Sound.play_at("wolf", self, 2.0, randf_range(0.95, 1.05), 200.0)
		_go(3.0 if gap > 24.0 else data.walk, dt)
		if gap < 17.0:
			Sound.play_at("snarl", self, -4.0, randf_range(0.9, 1.05))
			_rouse()
		return
	if not player.alive() or player.global_position.y < -50.0 or Rooms.sheltered() or _fire_near() or gap > 70.0:
		state = ""
		for o: Wolf in _pack():
			o.state = "flee"
			o._t = 0.0
		return
	_turn_t -= dt
	match state:
		"ring":
			# Round him, never quite still, and nobody treads on another's tail
			var want := ROUND + 1.6 * sin(_t * 0.6 + _side * 2.0)
			var way := to.normalized().cross(Vector3.UP) * _side_way + to.normalized() * clampf((gap - want) * 0.45, -1.2, 1.4)
			for o: Wolf in _pack():
				var off := (global_position - o.global_position) * Vector3(1, 0, 1)
				if o != self and off.length() < 3.2 and off.length() > 0.01:
					way += off.normalized() * (3.2 - off.length()) * 0.7
			if not Paths.open(global_position + way.normalized() * 1.6):
				_side_way = -_side_way
			_dir = _dir.slerp(way.normalized(), 1.0 - exp(-5.0 * dt)).normalized() if _dir.dot(way.normalized()) > -0.95 else way.normalized()
			_go(7.5 if gap > want + 5.0 else 2.6, dt)
			if _turn_t <= 0.0 and gap < 13.0 and not _pack().any(func(o: Wolf) -> bool: return o.state in ["crouch", "spring"]) and player.state != "down":
				state = "crouch"
				_t = 0.0
				Sound.play_at("snarl", self, 0.0, randf_range(0.95, 1.1))
		"crouch":
			# Everybody can see this coming
			_dir = _dir.slerp(to.normalized(), 1.0 - exp(-9.0 * dt)).normalized() if _dir.dot(to.normalized()) > -0.95 else _dir.rotated(Vector3.UP, dt * 5.0)
			_graze = move_toward(_graze, 0.45, dt * 2.5)
			_go(0.8, dt, false)
			if _t > 0.75:
				state = "spring"
				_t = 0.0
				_bitten = false
		"spring":
			if gap > 2.6:
				_dir = _dir.slerp(to.normalized(), 1.0 - exp(-3.2 * dt)).normalized()
			_go(data.speed * 1.25, dt)
			if not _bitten and gap < 1.25 + data.long * 0.5 and _dir.dot(to.normalized()) > 0.2:
				_bitten = true
				var got := player.take(null, BITE * (1.6 if data.has("legend") else 1.0), {"at": global_position})
				if got in ["parried", "blocked"]:
					wound(8.0 if got == "blocked" else 24.0)
			if _bitten and _t > 0.25 or _t > 1.7:
				if state == "spring":
					state = "past"
				_t = 0.0
		"past":
			_go(data.speed, dt)
			if _t > 0.7:
				state = "ring"
				_t = 0.0
				var hold := 1.0 if Game.settings.difficulty == 2 else 1.6
				_turn_t = hold * maxf(_pack().size(), 1.5) + randf()
				for o: Wolf in _pack():
					if o != self:
						o._turn_t = maxf(o._turn_t, hold)


func _fire_near() -> bool:
	for f: Node3D in get_tree().get_nodes_in_group("fires"):
		if f.global_position.distance_to(player.global_position) < 8.0:
			return true
	return false


func _go(want: float, dt: float, upright := true) -> void:
	_speed = move_toward(_speed, want, (16.0 if want > _speed else 11.0) * dt)
	if upright:
		_graze = move_toward(_graze, 0.0, dt * 3.0)
	_step(dt)
