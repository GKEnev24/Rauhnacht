class_name Foe
extends Fighter
## Every enemy and boss (and the smith, when he fights beside you). Bosses add phases and special moves.

signal broken_open
signal phase_changed(n: int)
## While a scene is played in the middle of a fight nobody in it moves by himself or can be hurt.
static var film := false

## Attack tokens: only those who hold one may close in and strike the player; the rest keep their distance, circle, and wait.
## See Rules.TOKENS and Rules.price().
static var _tokens := {}
static var _next_token := 0.0

var kind := ""
var data: Dictionary
var target: Fighter
var awake := false
## Only for those without eyes: how long since they last heard whom they hunt, where that was, and a sound that draws them away.
var _lost := 0.0
var _shut := 0.0
var _heard := Vector3.INF
var _drawn := Vector3.INF
var _drawn_t := 0.0
var home := Vector3.ZERO
var patrol: PackedVector3Array = []
var sight := 17.0
var terrain: Terrain
var phase := 0
## How much of its life is left when it changes: never quite the same twice, and nothing shows it.
var _turns: Array[float] = []
## Tells apart a boss that must not die by ordinary damage (the story ends the fight).
var spare := false
var arena := Vector3.INF
var arena_r := 20.0
var summons := 0
## Someone to walk beside when there is nobody to fight.
var friend: Fighter
## How sure a sleeper is that somebody is there: from 0.3 it looks round, at 1 it wakes.
var _alarm := 0.0
var _silenced := false
var _wait := 1.0
var _side := 1.0
var _side_t := 0.0
var _queue := -1
var _stun := 0.0
var _hold := false
var _aim_t := 0.0
var _fired := false
var _light: OmniLight3D
var _stuck := 0.0
var _last := Vector3.ZERO
var _think := 0.0
var _gone := 0.0
var _leg := 0
## How far out this one waits for a turn.
var _ring := 5.0
var _idle_t := 0.0
var _taunt := 4.0
var _last_go := -20.0
var _way := Vector3.INF
var _way_t := 0.0
var _aside := Vector3.ZERO
var _aside_t := 0.0
var _stuck_for := 0.0
var _pinned := 0.0
var _suffered := 0.0
var _firm := 0.0
var _unreached := 0.0
var _spring_cd := 0.0
## When it last leapt at him and last called for others. The common ones share one leap between them, or a pack would always have somebody in the air.
var _mine := {}
static var _ours := {}
var _arc := 3.2
## Its turn has come and it is storming in; and how long it keeps back once it has had its turn.
var _rush := false
var _retire := 0.0
## When its turn was interrupted by a blow.
var _cut_short := 0.0
## Makes room for the one whose turn it is.
var _room := 0.0
var _pace := Vector3.ZERO
var _still := 0.0
## Hanging behind a player on the run, and how often it has found a shorter way already.
var _behind := 0.0
var _cuts := 0
## Its guard is torn aside for so long.
var _open := 0.0
## Light blows taken one after another, and blows caught on the guard.
var _lit := 0
var _caught := 0
var _hop_cd := 0.0
var _hop := Vector3.ZERO


static func spawn(parent: Node, kind_: String, at: Vector3, face := 0.0, team_ := 1) -> Foe:
	var f := Foe.new()
	f.kind = kind_
	f.data = Rules.foe(kind_)
	f.team = team_
	f.facing = face
	f.home = at
	parent.add_child(f)
	f.global_position = at
	return f


func _ready() -> void:
	setup(data.who, data.size)
	collision_layer = 4 if team == 1 else 2
	collision_mask = 1 | 2 | 4
	max_hp = data.hp * (Rules.tough(boss()) if team == 1 else 1.0)
	hp = max_hp
	max_posture = data.post
	var parts: int = data.get("phases", []).size()
	for i in range(1, parts):
		_turns.append(1.0 - float(i) / parts + randf_range(-0.11, 0.11))
	arm(data.weapon, 0.0 if data.weapon in ["bell_staff", "scythe", "crozier", "great_hammer"] else 0.18)
	if data.weapon == "great_hammer" and weapon:
		weapon.get_parent().position = Vector3.ZERO
	if data.get("shield", false):
		var s := Mats.prop("kite_shield")
		_shield = s
		s.scale = Vector3.ONE * 0.5
		s.position = Vector3(0, -0.55, 0)
		var pivot := Node3D.new()
		pivot.add_child(s)
		person.attach(pivot, "lowerarm_l", person.skeleton.get_bone_global_rest(person.skeleton.find_bone("lowerarm_l")).affine_inverse() * Transform3D(Basis(Vector3.UP, 0.7), person.skeleton.get_bone_global_rest(person.skeleton.find_bone("lowerarm_l")).origin + Vector3(0.12, -0.12, 0.06)))
	_side = 1.0 if randf() < 0.5 else -1.0
	_ring = randf_range(5.4, 7.2)
	_last = global_position
	person.loop(data.idle, 0.0)
	person.player.seek(randf() * 1.5)


func dt_scale() -> float:
	return (Fighter.tempo if team == 1 else 1.0) * (0.0 if frozen > 0.0 else 1.0)


func boss() -> bool:
	return data.get("boss", false)


func _physics_process(raw: float) -> void:
	var k := dt_scale()
	var dt := raw * k
	if state != "attack":
		person.player.speed_scale = k
	if frozen > 0.0:
		settle(raw, Vector3.ZERO)
		return
	person.gaze = target if (awake or _alarm > 0.3) and is_instance_valid(target) else null
	if film and not _hold and state in ["move", "attack", "stagger", "down", "evade", "broken"]:
		if state != "move" or person.current in ["walk_f", "walk_b", "walk_l", "walk_r", "jog_f", "jog_b", "jog_l", "jog_r", "sprint"]:
			hold_still()
		settle(raw, Vector3.ZERO)
		return
	if state == "dead":
		t += raw
		if t > 0.5 and t < 2.6:
			_lie(raw)
		if t < 1.5:
			settle(raw, Vector3.ZERO)
		return
	if global_position.y < home.y - 60.0:
		_die(null)
		return
	_firm = maxf(_firm - dt, 0.0)
	_retire = maxf(_retire - dt, 0.0)
	_open = maxf(_open - dt, 0.0)
	_hop_cd = maxf(_hop_cd - dt, 0.0)
	if _calm > 1.6:
		_lit = 0
	_spring_cd = maxf(_spring_cd - dt, 0.0)
	_suffered = maxf(_suffered - dt * 0.8, 0.0)
	if state != "attack":
		t += dt
	var want := Vector3.ZERO
	_think -= dt
	if _think <= 0.0:
		_think = 0.25
		_look()
	match state:
		"move":
			want = _calmly(dt) if not awake else (_grope(dt) if groping() else _hunt(dt))
		"attack":
			want = _attack(dt)
		"stagger":
			if t > _stun:
				enter("move")
				_wait = randf_range(0.15, 0.6)
		"broken":
			if _hold:
				pass
			elif t > (4.2 if boss() else 3.6):
				posture = 0.0
				_firm = 6.0 if boss() else 0.0
				enter("move")
		"down":
			if t > 1.0 and person.current != "getup":
				person.play("getup", 0.15, 1.3)
			if t > 2.1:
				enter("move")
		"evade":
			want = _hop * 7.0 * (1.0 - smoothstep(0.25, 0.6, t))
			if t > 0.62:
				enter("move")
				_wait = minf(_wait, 0.25)
		"spring":
			_fly(raw)
			return
		"leave":
			var d := (global_position - target.global_position) * Vector3(1, 0, 1) if is_instance_valid(target) else forward()
			# Away from him, by a way that leads round whatever stands there
			_way_t -= dt
			if _way_t <= 0.0:
				_way_t = 0.3
				for off: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6]:
					var at := global_position + d.normalized().rotated(Vector3.UP, off) * 12.0
					_way = Paths.toward(global_position, at)
					if Paths.open(at) and Paths.reaches(global_position, terrain.ground(at)):
						break
			# Caught on something that the map of the ground does not know: a few steps wherever there is room, and then on
			_stuck_for = _stuck_for + dt if (global_position - _last).length() < 0.6 * dt else 0.0
			_last = global_position
			_aside_t -= dt
			if _stuck_for > 0.4:
				_stuck_for = 0.0
				_aside_t = 1.2
				var room := -1.0
				for n in 12:
					var o := Vector3.RIGHT.rotated(Vector3.UP, n * TAU / 12.0 + randf() * 0.5)
					var r := minf(Paths.free_ahead(self, o, 4.0, radius, 0.5, terrain), Paths.free_ahead(self, o, 4.0, radius, 1.2, terrain)) + randf()
					if r > room:
						room = r
						_aside = o
			want = _aside * 2.7 if _aside_t > 0.0 else _steer(_way - global_position) * 2.7
			turn_to(global_position + want, 4.0, dt)
			person.go("jog_f", 2.7, 0.3)
		"gone":
			_gone -= dt
			if _gone <= 0.0:
				_return()
	if state == "move":
		# Weight: speed is gained and lost over a step or two
		_pace = _pace.move_toward(want, (20.0 if _rush or boss() else 13.0) * dt)
		want = _pace
	else:
		_pace = want
	if state != "attack":
		person.player.speed_scale = k
	if state != "dead":
		settle(dt if dt > 0.0 else raw * 0.01, want)
		footsteps(dt, Vector2(velocity.x, velocity.z).length() if state in ["move", "leave"] else 0.0, terrain)


## The way into a fight: he comes running from where the player cannot see him, if it can be from ahead, and shouts, so that nobody is
## surprised from nowhere. Only where there is no such place, as in a small bare room, does he leap in out of the dark.
func come_in() -> void:
	var cam := get_viewport().get_camera_3d()
	var who := get_tree().get_first_node_in_group("player") as Player
	var me := who.global_position if who else global_position
	var pace := Vector2(who.velocity.x, who.velocity.z).length() if who else 0.0
	var from := Vector3.INF
	if cam:
		var best := -INF
		for i in 5:
			var p := Paths.hidden(me, 12.0 + pace, 26.0 + pace * 1.5)
			var ahead := -cam.global_basis.z.dot((p - me).normalized()) if p != Vector3.INF else -INF
			if ahead > best:
				best = ahead
				from = p
	if from == Vector3.INF:
		from = Paths.hidden(me, 6.0, 16.0)
	wake()
	Sound.play_at("grunt" if data.get("human", false) else "roar", self, 0.0, randf_range(1.15, 1.3), 60.0)
	if from != Vector3.INF:
		global_position = from + Vector3.UP * 0.1
		facing = atan2(me.x - from.x, me.z - from.z)
		return
	var at := global_position
	var back := (at - me) * Vector3(1, 0, 1)
	_from = at + back.normalized() * 4.0
	if not Paths.open(_from) or not Paths.reaches(_from, at):
		_from = at
	_to = at
	var over := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP, at + Vector3.UP * 6.0, 1))
	_arc = 0.9 if data.get("human", false) else (2.6 if over.is_empty() else clampf(over.position.y - at.y - 2.2 * size, 0.2, 2.6))
	global_position = _from
	enter("spring")
	person.play("leap", 0.0, 1.7, 0.35)
	person.current = "spring"
	Fx.snow(self, _from, 30, 1.4)


func unaware() -> bool:
	return not awake and alive() and state == "move" and not boss()


## Awake, but it has lost whoever it was after.
func groping() -> bool:
	return awake and _lost > 1.2


## How far away somebody can be heard.
static func loud(f: Fighter) -> float:
	if f.state in ["attack", "roll", "charge"]:
		return 14.0
	var pace := Vector2(f.velocity.x, f.velocity.z).length()
	return 0.9 if pace < 0.4 else (1.7 if pace < 2.6 else (8.5 if pace < 5.6 else 15.0))


## The blind listen. A quiet step loses them again.
func _listen(near: float) -> void:
	if randf() < 0.05:
		Sound.play_at("snip", self, -5.0, randf_range(0.85, 1.1), 26.0)
	var hears := near < loud(target)
	if not awake:
		if hears:
			_doubt(0.25 / lerpf(0.3, 1.3, clampf(near / 14.0, 0.0, 1.0)))
			_drawn_t = 0.0
		else:
			_alarm = maxf(_alarm - 0.06, 0.0)
	elif hears or near < 2.4 or state == "attack":
		_lost = 0.0
		_heard = target.global_position
	else:
		_lost += 0.25
		if _lost > 4.0 and not boss() and not _hold:
			awake = false
			_lost = 0.0
			_alarm = 0.0


## Something rings or falls over there: whoever has not heard anything better goes to see.
func lure(to: Vector3, secs: float) -> void:
	if data.get("blind", false) and unaware():
		_drawn = to
		_drawn_t = secs
		_alarm = 0.0


## A bell close by fills its head and leaves room for nothing else.
func deafen() -> void:
	if not alive() or state in ["broken", "gone", "spring"]:
		return
	_lost = 2.0
	_bruise(max_posture * 0.5)
	if posture >= max_posture:
		_break()
	else:
		stagger(2.2)


## Feels its way to the last sound, and from there to wherever the next one may have been.
func _grope(dt: float) -> Vector3:
	if _heard == Vector3.INF or Vector2(_heard.x - global_position.x, _heard.z - global_position.z).length() < 1.4:
		person.loop("lurk", 0.35)
		_wait -= dt
		if _wait <= 0.0:
			_wait = randf_range(1.2, 2.2)
			_heard = target.global_position + Vector3(randf_range(-7, 7), 0, randf_range(-7, 7))
			Sound.play_at("snip", self, 0.0, 0.8, 40.0)
		return Vector3.ZERO
	turn_to(_heard, 3.0, dt)
	_go("walk_f", 2.0)
	return _apart(_steer(_heard - global_position)) * 2.0


func _doubt(n: float) -> void:
	var was := _alarm
	_alarm += n
	if _alarm >= 1.0:
		wake()
	elif was <= 0.3 and _alarm > 0.3:
		Sound.play_at("percht_%d" % (randi() % 3) if not data.get("human", kind in ["guard", "reiss", "smith"]) else "grunt", self, -12.0, randf_range(0.7, 0.8), 25.0)


func _look() -> void:
	if _hold:
		return
	var best: Fighter = null
	var near := 1e9
	for o: Node in get_tree().get_nodes_in_group("fighters"):
		var f := o as Fighter
		if f.team == team or not f.alive() or f is Foe and (f as Foe).state == "gone":
			continue
		var d := global_position.distance_to(f.global_position) * (0.8 if f == target else 1.0)
		if d < near:
			near = d
			best = f
	target = best
	if target == null:
		awake = false
		return
	if data.get("blind", false):
		_listen(near)
	elif not awake:
		var d := target.global_position - global_position
		var a := absf(angle_difference(facing, atan2(d.x, d.z)))
		# Running is heard from afar, a soft step only at arm's length, and it is harder to see as well
		var pace := Vector2(target.velocity.x, target.velocity.z).length()
		var soft := pace < 2.6
		var heard := 1.2 if soft else (5.0 if pace < 5.6 else 9.0)
		if near < heard and not Rooms.sheltered() or near < sight * (0.6 if soft else 1.0) and a < 1.25 and _sees():
			_doubt(0.25 / lerpf(0.35, 1.5, clampf(near / sight, 0.0, 1.0)) * (0.6 if soft else 1.0))
		else:
			_alarm = maxf(_alarm - 0.06, 0.0)
	elif near > 60.0 and not boss():
		awake = false
	elif not boss() and target is Player and Rooms.sheltered() and not Rooms.under_roof(global_position) and not _sees():
		# He is behind a door that has closed: after a while they give him up
		_shut += 0.25
		if _shut > 7.0:
			_shut = 0.0
			_alarm = 0.0
			awake = false
	else:
		_shut = 0.0


func wake() -> void:
	if awake or not alive():
		return
	awake = true
	get_tree().call_group("director", "sighted", self)
	_wait = randf_range(0.3, 1.2)
	Sound.play_at("percht_%d" % (randi() % 3) if not data.get("human", kind in ["guard", "reiss", "smith"]) else "grunt", self, 0.0, randf_range(0.85, 1.1), 45.0)
	for o: Node in get_tree().get_nodes_in_group("fighters"):
		if o is Foe and o.team == team and not o.awake and o.global_position.distance_to(global_position) < 13.0:
			o.wake()


func _calmly(dt: float) -> Vector3:
	if friend and is_instance_valid(friend) and friend.alive():
		var d := flat_to(friend)
		if d > 32.0:
			var p := Paths.hidden(friend.global_position, 9.0, 22.0)
			if p != Vector3.INF:
				global_position = p + Vector3.UP * 0.2
		if d > 4.5:
			_way_t -= dt
			if _way_t <= 0.0:
				_way_t = 0.35
				_way = Paths.toward(global_position, friend.global_position)
			turn_to(_way, 7.0, dt)
			_go("sprint" if d > 9.0 else "jog_f", 8.8 if d > 9.0 else 4.6)
			return _apart(_steer(_way - global_position)) * (8.8 if d > 9.0 else 4.6)
		person.loop(data.idle, 0.3)
		return Vector3.ZERO
	if _alarm > 0.3 and is_instance_valid(target):
		turn_to(target.global_position, 1.6, dt)
		person.loop("stance", 0.3)
		return Vector3.ZERO
	if _drawn_t > 0.0:
		_drawn_t -= dt
		if Vector2(_drawn.x - global_position.x, _drawn.z - global_position.z).length() < 1.8:
			person.loop("lurk", 0.35)
			return Vector3.ZERO
		_way_t -= dt
		if _way_t <= 0.0:
			_way_t = 0.4
			_way = Paths.toward(global_position, _drawn)
		turn_to(_way, 4.0, dt)
		_go("jog_f", 3.2)
		return _apart(_steer(_way - global_position)) * 3.2
	if patrol.is_empty():
		if global_position.distance_to(home) > 3.0:
			turn_to(home, 4.0, dt)
			_go("walk_f", 1.5)
			return forward() * 1.5
		person.loop(data.idle, 0.3)
		return Vector3.ZERO
	var p := patrol[_leg % patrol.size()]
	if Vector2(p.x - global_position.x, p.z - global_position.z).length() < 1.6:
		_leg += 1
	turn_to(p, 3.0, dt)
	_go("shamble", 1.35)
	return forward() * 1.35


## Gives the next turn to whoever is best placed. Everyone who hunts the player calls it; it acts at most a few times a second.
static func _deal_turns(tree: SceneTree) -> void:
	var now := _clock()
	for f: Variant in _tokens.keys():
		var over: bool = not is_instance_valid(f) or not f.alive() or not f.target is Player or f.state == "gone"
		if not over and f.state in ["stagger", "broken", "down"]:
			# Whoever is interrupted keeps the turn for a moment: beating one of them holds the others off
			if f._cut_short == 0.0:
				f._cut_short = now
			over = now - f._cut_short > 2.0
		elif not over:
			f._cut_short = 0.0
			over = now - _tokens[f] > 8.0 and f.state != "attack"
		if over:
			_tokens.erase(f)
			_leave_off(f)
			_next_token = maxf(_next_token, now + Rules.pause(_crowd) * 0.6)
	if now < _next_token:
		return
	var waiting: Array[Foe] = []
	var crowd := 0
	var free := Rules.TOKENS
	var lord := false
	for o: Node in tree.get_nodes_in_group("fighters"):
		var f := o as Foe
		if f == null or f.team != 1 or not f.alive() or not f.awake or not f.target is Player:
			continue
		if f.boss():
			lord = true
			# While the lord strikes, his people wait
			if f.state == "attack":
				free = 0
			continue
		crowd += 1
		if _tokens.has(f):
			free -= Rules.price(f.data)
		elif f.state == "move" and f._retire <= 0.0:
			waiting.append(f)
	_crowd = crowd
	# A meeting begins with everyone taking up their places
	if _tokens.is_empty() and now - _last_deal > 9.0 and crowd > 1:
		_last_deal = now
		_next_token = now + 1.1
		return
	var best: Foe = null
	var score := 1e9
	for f in waiting:
		if (Rules.TOKENS if lord else Rules.price(f.data)) > free:
			continue
		var p := f.target as Player
		# Nobody is set upon while he lies on the ground
		if p.state == "down":
			return
		# Those he sees come before those he does not. Then the near ones and the one he is fighting; whoever has waited
		# longest gains on them; a blow just taken wants answering
		var mark := f.flat_to(p) + (0.0 if _on_screen(f) else 100.0) - (2.0 if p.lock == f else 0.0) \
			- minf(now - f._last_go, 16.0) * 0.5 - f._suffered * 1.5
		if mark < score:
			score = mark
			best = f
	if best:
		_tokens[best] = now
		_last_deal = now
		best._cut_short = 0.0
		best._last_go = now
		best._step_in()
		_next_token = now + Rules.pause(crowd) * randf_range(0.7, 1.3)


static func _clock() -> float:
	return Time.get_ticks_msec() * 0.001 * Fighter.tempo


static var _last_deal := -100.0
static var _crowd := 0


static func _leave_off(f: Variant) -> void:
	if is_instance_valid(f):
		(f as Foe)._rush = false


static func _on_screen(f: Foe) -> bool:
	var cam := f.get_viewport().get_camera_3d()
	return cam == null or cam.is_position_in_frustum(f.center())


## Legs that keep time with the ground, and that stand when the way is blocked.
func _go(anim: String, speed: float) -> void:
	var real := Vector2(get_real_velocity().x, get_real_velocity().z).length()
	_still = _still + get_physics_process_delta_time() if real < 0.3 and speed > 0.6 else 0.0
	if _still > 0.35:
		person.loop("stance" if awake else data.idle, 0.3)
	else:
		person.go(anim, speed, 0.22)


func _my_turn() -> bool:
	if team == 0 or not target is Player:
		return true
	if boss():
		# One at a time: he lets a helper finish
		return _tokens.keys().all(func(f: Variant) -> bool: return not is_instance_valid(f) or f.state != "attack")
	# Nobody strikes from where he cannot see them: they come round to the front first
	return _tokens.has(self) and (_on_screen(self) or _clock() - _tokens[self] > 4.0)


func _hunt(dt: float) -> Vector3:
	if target == null:
		return _calmly(dt)
	if target is Player:
		Foe._deal_turns(get_tree())
	var d := flat_to(target)
	if _slips(d):
		return Vector3.ZERO
	_wait -= dt
	var mine := _my_turn()
	if _queue >= 0:
		var q := _queue
		_queue = -1
		if not _rested(_costly(data.moves[q])):
			pass
		elif boss() or team == 0 or not target is Player or _tokens.has(self):
			_begin(data.moves[q])
			return Vector3.ZERO
	var near := 2.0 * size + target.radius
	if boss() and _cornered(dt, d):
		return Vector3.ZERO
	if not boss() and _off_ground() > 0.0:
		# The player cannot leave the ground of this fight, so nobody may wait for him outside it
		return _approach(dt, d, near)
	var keep: float = data.get("keep", 0.0)
	if _wait <= 0.0 and mine:
		turn_to(target.global_position, 6.5, dt)
		var m := _choose(d)
		if not m.is_empty() and (m.has("special") or keep > 0.0 or _sees()):
			_begin(m)
			return Vector3.ZERO
	_side_t -= dt
	if _side_t <= 0.0:
		_side_t = randf_range(1.4, 3.4)
		_side = -_side if randf() < 0.5 else _side
	# With a wall between, neither distance nor patience means anything: come round
	if not _sees() and d > near:
		return _approach(dt, d, near)
	if keep > 0.0:
		turn_to(target.global_position, 6.5, dt)
		if d < keep * 0.6:
			_go("walk_b" if data.speed * 0.6 < 2.6 else "jog_b", data.speed * 0.6)
			return _apart(_steer(target.global_position - global_position, -1.0)) * data.speed * 0.6
		if d < keep * 1.3:
			return _watch(dt, d, keep)
		return _approach(dt, d, near)
	if not mine and not boss():
		if d > _ring + 2.2:
			return _approach(dt, d, near)
		return _watch(dt, d, _ring)
	if _rush and d > near:
		return _approach(dt, d, near)
	if _wait > 0.0 and d < near + 2.0 or d < near * 0.85:
		turn_to(target.global_position, 6.5, dt)
		var f := forward()
		var r := Vector3(f.z, 0, -f.x)
		if d < near * 0.85:
			_go("walk_b", 1.5)
			return _apart(_steer(-f + r * _side * 0.5)) * 1.5
		_go("walk_l" if _side > 0 else "walk_r", 1.35)
		return _apart(_steer(r * _side)) * 1.35
	return _approach(dt, d, near)


## A slow heavy blow is seen coming: the quick ones roll out from under it.
func _slips(d: float) -> bool:
	var p := target as Player
	if p == null or _hop_cd > 0.0 or d > 3.6 or not data.has("evades") or _open > 0.0:
		return false
	if not (p.state == "charge" and p._charge > 0.35 or p.state == "attack" and p.move.get("heavy", false) and p.t < p._hit[0] - 0.08):
		return false
	_hop_cd = randf_range(2.6, 4.5)
	if randf() > data.evades * Rules.wary():
		return false
	var away := (global_position - p.global_position) * Vector3(1, 0, 1)
	_hop = _steer(away.normalized().rotated(Vector3.UP, _side * randf_range(0.7, 1.3)))
	if _hop == Vector3.ZERO:
		return false
	enter("evade")
	facing = atan2(_hop.x, _hop.z)
	person.play("roll", 0.06, 2.1)
	Sound.play_at("roll", self, -6.0)
	return true


## The turn is given: it throws itself forward with a cry, so that the player knows which one is coming.
func _step_in() -> void:
	_wait = 0.0
	if keeps_off():
		return
	_rush = true
	# The others give it room, and the nearest eggs it on
	var urged := false
	for o: Node in get_tree().get_nodes_in_group("fighters"):
		var f := o as Foe
		if f and f != self and f.team == team and f.alive() and f.awake and f.state == "move" and not f.boss() and not f.keeps_off() and f.flat_to(target) < 11.0:
			f._room = 0.9
			if not urged:
				f._taunt = minf(f._taunt, 0.9)
				urged = true
	if data.get("human", kind in ["guard", "reiss"]):
		Sound.play_at("grunt", self, -1.0, randf_range(0.9, 1.1), 35.0)
	else:
		Sound.play_at("percht_%d" % (randi() % 3), self, -1.0, randf_range(1.05, 1.25), 40.0)


func keeps_off() -> bool:
	return data.get("keep", 0.0) > 0.0


## Waiting for a turn. The ones without a token make a loose ring about the player: they share out the space, circle, feint and shout,
## fall back when he comes at them, and keep to where he can see them.
func _watch(dt: float, d: float, ring: float) -> Vector3:
	turn_to(target.global_position, 6.0, dt)
	_idle_t -= dt
	_taunt -= dt
	_room -= dt
	if _room > 0.0:
		ring += 1.6
	var f := forward()
	var right := Vector3(f.z, 0, -f.x)
	if d < ring - 1.0:
		# Its blow is struck, or he is coming: out of reach first
		var off := 3.6 if d < ring - 1.8 else 1.5
		_go("jog_b" if off > 2.6 else "walk_b", off)
		return _apart(_steer(-f + right * _side * 0.35)) * off
	if _taunt <= 0.0:
		_taunt = randf_range(5.0, 11.0)
		if not data.get("shield", false) and not data.get("human", kind in ["guard", "reiss"]):
			_idle_t = 1.4
			person.play("roar", 0.25, 1.7)
			person.current = "taunt"
			Sound.play_at("percht_%d" % (randi() % 3), self, -3.0, randf_range(0.9, 1.15), 40.0)
	if person.current == "taunt" and _idle_t > 0.0:
		return Vector3.ZERO
	# Round to the side with the most room; and out from behind his back
	var mine := atan2(-f.x, -f.z)
	var push := 0.0
	for o: Node in get_tree().get_nodes_in_group("fighters"):
		var q := o as Foe
		if q == null or q == self or q.team != team or not q.alive() or q.target != target or q.flat_to(target) > ring + 4.0:
			continue
		var v := q.global_position - target.global_position
		var a := angle_difference(atan2(v.x, v.z), mine)
		if absf(a) < 1.0:
			push += (1.0 - absf(a)) * (signf(a) if absf(a) > 0.01 else _side)
	var cam := get_viewport().get_camera_3d()
	if cam and target is Player:
		var look := -cam.global_basis.z
		var a := angle_difference(atan2(look.x, look.z), mine)
		if absf(a) > 1.0:
			push -= signf(a) * 0.5
	if absf(push) > 0.12:
		_side = signf(push)
		_idle_t = maxf(_idle_t, 0.4)
	elif _idle_t <= 0.0:
		_idle_t = randf_range(2.2, 4.4)
		_side = -_side if randf() < 0.4 else _side
	if absf(push) > 0.12 or _idle_t > 0.8:
		# Walking right round him: a positive turn is to its own left
		var way := _apart(_steer(right * -_side + f * clampf((d - ring) * 0.5, -0.4, 0.4)))
		_go("walk_l" if way.dot(right) > 0 else "walk_r", 1.25)
		return way * 1.25
	person.loop("guard" if data.weapon != "" and data.weapon not in ["musket", "scythe", "great_hammer", "bell_staff"] and not data.get("shield", false) else data.idle, 0.35)
	return _apart(Vector3.ZERO) * 1.2


## Goes to the target by the way that is open.
func _approach(dt: float, d: float, near: float) -> Vector3:
	_way_t -= dt
	if _way_t <= 0.0 or _way == Vector3.INF:
		_way_t = randf_range(0.25, 0.45)
		# Whoever runs is not followed but headed off
		var at := target.global_position
		if d > 9.0 and target is Player:
			at += Vector3(target.velocity.x, 0, target.velocity.z) * clampf(d / 9.0, 0.0, 2.2)
			if not Paths.open(at):
				at = target.global_position
		_way = Paths.toward(global_position, at)
	var speed: float = data.speed
	if target is Player and not boss():
		if _rush and not keeps_off():
			speed = maxf(speed * 1.25, 5.0)
		var runs := Vector2(target.velocity.x, target.velocity.z).length()
		if (d > 9.0 or _rush) and runs > 3.0:
			speed = maxf(speed, minf(runs + 0.9, 7.8))
		_overtake(dt, d, runs)
	turn_to(_way if d > near + 0.5 else target.global_position, 7.5, dt)
	_go("sprint" if speed > 5.4 else ("jog_f" if speed > 2.4 else "walk_f"), speed)
	var to := (_way - global_position) * Vector3(1, 0, 1)
	return _apart(_steer(to if to.length() > 0.3 else forward())) * speed


## The player outruns them through the forest. Whoever has dropped far behind, where nobody can see it, comes out again ahead of him
## between the trees, as if it had known a shorter way. Twice; then he has got away.
func _overtake(dt: float, d: float, runs: float) -> void:
	_behind = _behind + dt if d > 20.0 and runs > 3.5 else maxf(_behind - dt, 0.0)
	if _behind < 1.6 or _cuts >= 2 or arena != Vector3.INF or global_position.y < -50.0 or Paths.seen(global_position):
		return
	_behind = 0.0
	var p := Paths.hidden(target.global_position + Vector3(target.velocity.x, 0, target.velocity.z).normalized() * 21.0, 0.0, 12.0)
	if p == Vector3.INF or p.distance_to(target.global_position) < 12.0:
		return
	_cuts += 1
	global_position = p + Vector3.UP * 0.15
	velocity = Vector3.ZERO
	_pace = Vector3.ZERO
	_way_t = 0.0
	turn_to(target.global_position, 100.0, 1.0)


## Keeps a crowd from walking into itself.
func _apart(dir: Vector3) -> Vector3:
	var out := dir
	for o: Node in get_tree().get_nodes_in_group("fighters"):
		var f := o as Fighter
		if f == self or not f.alive() or f == target:
			continue
		var d := (global_position - f.global_position) * Vector3(1, 0, 1)
		var room := radius + f.radius + 0.9
		if d.length() < room and d.length() > 0.01:
			out += d.normalized() * (1.0 - d.length() / room) * 1.3
	return out.limit_length(1.0)


## How far outside the ground of the fight it stands; less than nothing inside, and where there is no such ground.
func _off_ground() -> float:
	return ((global_position - arena) * Vector3(1, 0, 1)).length() - arena_r if arena != Vector3.INF else -INF


## Feels its way past what stands close by. way -1 walks away from dir.
func _steer(dir: Vector3, way := 1.0) -> Vector3:
	dir = (dir * way * Vector3(1, 0, 1)).normalized()
	if _off_ground() > -1.0 and target and dir.dot((target.global_position - global_position).normalized()) < 0.5:
		# Falling back ends at the edge of the ground: along it, not over it
		var out := ((global_position - arena) * Vector3(1, 0, 1)).normalized()
		dir = (dir.slide(out) - out * 0.6).normalized()
	var space := get_world_3d().direct_space_state
	var from := global_position + Vector3.UP * 0.7
	for a: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6]:
		var d := dir.rotated(Vector3.UP, a * _side)
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + d * (0.7 + radius), 1)).is_empty():
			return d
	return Vector3.ZERO


## A boss cannot be held in a corner: when it is boxed in, beaten without an answer, or cannot reach its target, it leaps clear.
var _post := Vector3.INF
var _nowhere := 0.0


func _cornered(dt: float, d: float) -> bool:
	var moved := (global_position - _last).length()
	_last = global_position
	var near := 2.0 * size + target.radius + 0.8
	_pinned = _pinned + dt if d > near and moved < 0.5 * dt else maxf(_pinned - dt * 2.0, 0.0)
	_unreached = _unreached + dt if d > near and Engine.get_physics_frames() % 15 == 0 and not Paths.reaches(global_position, target.global_position) else (_unreached if Engine.get_physics_frames() % 15 != 0 else 0.0)
	# Shuffling to and fro behind something is being stuck too
	if d < near or _post.distance_to(global_position) > 1.8:
		_post = global_position
		_nowhere = 0.0
	_nowhere += dt
	if _spring_cd > 0.0:
		return false
	# Out of a corner it may always leap, out of mere anger only now and then
	if _pinned > 0.9 or _nowhere > 2.6 or _unreached > 0.1 or _suffered > 1.5 and _walls() >= 3 or _suffered > 4.5 and _rested("leap"):
		_spring()
		return true
	return false


func _walls() -> int:
	var n := 0
	var space := get_world_3d().direct_space_state
	var from := global_position + Vector3.UP * 1.0
	for i in 8:
		var a := i * TAU / 8.0
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3(cos(a), 0, sin(a)) * (radius + 1.6), 1)).is_empty():
			n += 1
	return n


var _from := Vector3.ZERO
var _to := Vector3.ZERO


## Leaps over everything to open ground, and throws back whoever stood too close.
func _spring() -> void:
	_spring_cd = 7.0
	_spend("leap")
	_pinned = 0.0
	_nowhere = 0.0
	_suffered = 0.0
	_queue = -1
	var mid := arena if arena != Vector3.INF else target.global_position
	var best := _ground(target.global_position)
	var score := -1e9
	for i in 16:
		var a := i * TAU / 16.0
		for l: float in [4.5, 7.5]:
			var p := target.global_position + Vector3(sin(a), 0, cos(a)) * l
			if not Paths.open(p):
				continue
			p = _ground(p)
			# Towards the middle of the fight, and not back where it was stuck
			var mark := -p.distance_to(mid) + minf(p.distance_to(global_position), 6.0)
			if absf(p.y - target.global_position.y) < 1.5 and mark > score:
				score = mark
				best = p
	_from = global_position
	_to = best
	_arc = 3.2
	enter("spring")
	person.play("leap", 0.08, 1.7, 0.35)
	person.current = "spring"
	Fx.snow(self, global_position, 40, 1.6)
	Sound.play_at("roar", self, 2.0, 1.25, 60.0)
	_quake(0.4)
	if target is Player and flat_to(target) < 3.4 * size:
		target.push = (target.global_position - global_position).normalized() * 9.0


func _fly(raw: float) -> void:
	t += raw * dt_scale()
	var k := clampf(t / 0.7, 0.0, 1.0)
	global_position = _from.lerp(_to, k) + Vector3.UP * sin(k * PI) * _arc
	velocity = Vector3.ZERO
	if target:
		turn_to(target.global_position, 8.0, raw)
	person.rotation.y = facing
	if k >= 1.0:
		global_position = _to + Vector3.UP * 0.05
		Fx.snow(self, _to, 50, 1.8)
		Sound.play_at("slam", self, 2.0)
		_quake(0.5)
		enter("move")
		_wait = 0.45
		_firm = 3.0


func _choose(d: float) -> Dictionary:
	var pool: Array = range(data.moves.size())
	if data.has("phases"):
		pool = data.phases[mini(phase, data.phases.size() - 1)]
	var sum := 0.0
	var fit := []
	for i: int in pool:
		var m: Dictionary = data.moves[i]
		var far: float = m.get("far", m.get("reach", 2.0) * size + m.get("lunge", 0.0) * 0.6)
		if m.w <= 0 or d > far + target.radius or d < m.get("min", 0.0) or not _ready_for(m):
			continue
		if m.get("special", "") == "ring" and _asleep_near().is_empty() and summons >= 2:
			continue
		if m.get("special", "") == "call" and (summons >= 6 or _helpers() >= 2):
			continue
		if m.has("special") and m.special in ["shot", "charge", "chain"] and not _sees():
			continue
		fit.append(m)
		sum += m.w
	var pick := randf() * sum
	for m: Dictionary in fit:
		pick -= m.w
		if pick <= 0.0:
			return m
	return {}


## What a move is that nobody wants to see twice in half a minute.
func _costly(m: Dictionary) -> String:
	var sp: String = m.get("special", "")
	return "call" if sp in ["call", "ring"] else ("leap" if m.anim == "leap" else (sp if boss() and Rules.PAUSES.has(sp) else ""))


## Whether a move cannot be parried, itself or the one it leads to.
func _hard(m: Dictionary) -> bool:
	return boss() and (m.get("hard", false) or m.has("next") and data.moves[m.next].get("hard", false))


func _ready_for(m: Dictionary) -> bool:
	return _rested(_costly(m)) and (not _hard(m) or _rested("hard"))


func _rested(what: String) -> bool:
	if what == "" or team != 1:
		return true
	return _seconds() - _book(what).get(what, -INF) > Rules.PAUSES.get(what, Rules.PAUSE)


## Bosses each keep their own time, common foes one together; and what cannot be parried is one for all.
func _book(what: String) -> Dictionary:
	return _mine if boss() and what != "hard" else _ours


static func _seconds() -> float:
	return Game.clock


func _spend(what: String) -> void:
	if what != "" and team == 1:
		_book(what)[what] = _seconds()


func _helpers() -> int:
	return get_tree().get_nodes_in_group("fighters").filter(func(f: Fighter) -> bool: return f is Foe and f != self and f.team == team and f.alive() and not f.boss()).size()


func _sees() -> bool:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(center(), target.center(), 1)).is_empty()


func _asleep_near() -> Array:
	return get_tree().get_nodes_in_group("fighters").filter(func(f: Fighter) -> bool: return f is Foe and f.team == team and f.state == "dead" and f.t < 25.0 and not f.boss() and not f.data.has("base") and f.global_position.distance_to(global_position) < 22.0 and not f.get_meta("raised", false))


func _begin(m: Dictionary) -> void:
	_spend(_costly(m))
	if _hard(m):
		_spend("hard")
	_rush = false
	_aim_t = m.get("aim", 0.0)
	_fired = false
	if phase > 0:
		m = m.duplicate()
		m.wind *= 1.0 + 0.10 * phase
	if team == 1:
		m = m.duplicate()
		m.wind *= Rules.slow()
		if target is Player and not m.has("special") and not m.get("hard", false) and randf() < Rules.feint():
			# Held back a moment longer than he expects
			m.wind *= 0.7
	if _aim_t > 0.0:
		enter("attack")
		move = m
		_struck.clear()
		_hit = Person.moves[m.anim].hit
		person.play("shoot_idle", 0.2)
	else:
		strike(m)
	if m.get("hard", false):
		_tell()


## A red flash at the head: this one cannot be parried.
func _tell() -> void:
	Sound.play_at("tell", self, -2.0)
	Fx.glow(self, center() + Vector3.UP * 0.8 * size, Color(1, 0.08, 0.04), 5.0, 0.5, 5.0)
	var s := Sprite3D.new()
	s.texture = Mats.soft_dot()
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.no_depth_test = true
	s.pixel_size = 0.006
	s.modulate = Color(4, 0.25, 0.1, 0.9)
	add_child(s)
	s.position = Vector3(0, 1.95 * person.skeleton.motion_scale * size, 0)
	var tw := s.create_tween()
	tw.tween_property(s, "scale", Vector3(3.2, 0.12, 1), 0.28)
	tw.tween_property(s, "modulate:a", 0.0, 0.2)
	tw.tween_callback(s.queue_free)


func _attack(dt: float) -> Vector3:
	if _aim_t > 0.0:
		_aim_t -= dt
		if target:
			turn_to(target.global_position, 5.0, dt)
		_laser(true)
		if _aim_t <= 0.0:
			_laser(false)
			person.play(move.anim, 0.05, 1.0)
		return Vector3.ZERO
	if target and t < _hit[0] - 0.12:
		turn_to(target.global_position, 3.4 if boss() else 2.6, dt)
	var sp: String = move.get("special", "")
	if sp == "charge" and t >= _hit[0]:
		return _charge(dt)
	var over := strike_step(dt, target)
	if t >= _hit[0] and not _fired:
		_fired = true
		if sp != "":
			_special(sp)
		_impact()
	if t >= _hit[0]:
		_suffered = 0.0
	if over and state == "attack":
		enter("move")
		if move.has("next") and target and flat_to(target) < 6.0 * size and (boss() or randf() < 0.65):
			_queue = move.next
			_wait = 0.0
		else:
			_wait = randf_range(data.rest[0], data.rest[1]) * (1.0 - 0.12 * phase) * Rules.calm()
			if _tokens.erase(self):
				# Its turn is over: back out of reach, and let the others have theirs
				_retire = randf_range(2.2, 3.4) if _crowd > 1 else 0.6
				_room = 1.4 if _crowd > 1 else 0.0
				_next_token = _clock() + Rules.pause(_crowd) * randf_range(0.7, 1.2)
	return Vector3.ZERO


func _flung(flat: Vector3) -> bool:
	return push.length() > 2.5 and state != "attack" or size > 1.2 and flat.length() > 4.0


func _impact() -> void:
	if move.has("ring"):
		var at := global_position + forward() * (1.6 * size if move.anim == "slam" else 0.0)
		Loose.burst(self, at, move.ring * 0.8)
		Fx.snow(self, at, 40, 1.6)
		if move.get("fx", "") == "holy":
			Fx.ring(self, at, move.ring * 1.5, Color(2.2, 1.6, 0.7))
		Sound.play_at("slam", self, 4.0, randf_range(0.85, 1.0), 60.0)
		_quake(0.55)
		if move.get("fx", "") == "ice":
			Fx.spikes(self, at, move.ring, 16)
		if move.get("fx", "") == "quake":
			Fx.spikes(self, at, move.ring * 0.9, 10, "rock", 0.9)
	elif move.anim == "roar":
		Sound.play_at("roar", self, 5.0, 1.1 - 0.15 * size, 80.0)
		_quake(0.4)


func _quake(n: float) -> void:
	var p := get_tree().get_first_node_in_group("player") as Player
	if p:
		p.shake(n * clampf(1.4 - flat_to(p) / 22.0, 0.0, 1.0))


func land(f: Fighter) -> void:
	if move.has("special") and not move.special in ["charge"]:
		return
	_deal(f, move.dmg, move)


func _deal(f: Fighter, dmg: float, m: Dictionary) -> void:
	if f is Player:
		(f as Player).take(self, dmg, m)
	else:
		(f as Foe).take(self, dmg, dmg * 0.6, m)


func on_strike_window() -> void:
	if not move.has("special"):
		super()


func _charge(dt: float) -> Vector3:
	if not _fired:
		_fired = true
		person.play("charge", 0.1, 1.2)
		Sound.play_at("roar", self, 2.0, 1.2, 60.0)
	t += dt
	var run: float = t - _hit[0]
	person.player.speed_scale = dt_scale()
	if target and run < 0.5:
		turn_to(target.global_position, 1.2, dt)
	for o: Node in get_tree().get_nodes_in_group("fighters"):
		var f := o as Fighter
		if f.team != team and f.alive() and not _struck.has(f) and flat_to(f) < radius + f.radius + 0.7 and not walled(f):
			_struck[f] = true
			_deal(f, move.dmg, move)
	var wall: bool = is_on_wall() and run > 0.2
	if wall:
		_quake(0.8)
		Sound.play_at("slam", self, 4.0)
		# It shakes the wall off: running it into things costs it little
		_bruise(max_posture * 0.10)
		enter("stagger")
		_stun = 0.8
		person.play("hit_f", 0.05)
		if posture >= max_posture:
			_break()
		return Vector3.ZERO
	if run > 1.7:
		enter("move")
		_wait = 0.9
	return forward() * 11.0


func _ground(p: Vector3) -> Vector3:
	if global_position.y < -50.0:
		p.y = global_position.y
		var from := p + Vector3.UP * 2.2
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 9.0, 1))
		if hit.is_empty() or not get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(center(), hit.position + Vector3.UP * 1.2, 1)).is_empty():
			return global_position
		p = hit.position
	if arena != Vector3.INF:
		p.y = arena.y if global_position.y > -50.0 else p.y
		var d := p - arena
		if d.length() > arena_r:
			p = arena + d.normalized() * arena_r
		if arena.y > -50.0 and terrain:
			p.y = maxf(terrain.ground(p).y, arena.y - 1.0)
	elif terrain and p.y > -50.0:
		p = terrain.ground(p)
	return p


func _special(s: String) -> void:
	match s:
		"shot":
			Sound.play_at("shot", self, 6.0, randf_range(0.95, 1.05), 90.0)
			var from := person.bone_position("hand_r") + forward() * 0.6
			Fx.sparks(self, from)
			Fx.snow(self, from, 14, 0.6)
			if target and _sees() and absf(angle_difference(facing, atan2(target.global_position.x - global_position.x, target.global_position.z - global_position.z))) < 0.30:
				_deal(target, move.dmg, move)
		"ring":
			Sound.play_at("toll", self, 4.0, 1.3, 80.0)
			Fx.ring(self, global_position, 14.0, Color(1.5, 0.9, 0.3), 1.0)
			var up := _asleep_near()
			if up.size() > 0:
				for f: Foe in up.slice(0, 2):
					f.rise()
			elif summons < 2:
				summons += 1
				var a := randf() * TAU
				var f := Foe.spawn(get_parent(), "runner", _ground(global_position + Vector3(cos(a) * 5, 0, sin(a) * 5)))
				f.terrain = terrain
				f.come_in()
				get_tree().call_group("director", "adopt", f)
		"vanish":
			state = "gone"
			_gone = 1.5
			visible = false
			collision_layer = 0
			Fx.snow(self, center(), 60, 2.2)
			Sound.play_at("vanish", self, 2.0)
		"rocks", "ice", "light":
			_rain(s)
		"shards":
			for i in 5 + phase * 2:
				_bolt((i - 2 - phase) * 0.20, "shard")
			Sound.play_at("frost", self, 0.0, 1.4)
		"knives":
			for i in 3 + phase * 2:
				_bolt((i - 1 - phase) * 0.16, "knife")
			Sound.play_at("swing", self, 2.0, 1.4)
		"call":
			Sound.play_at("bells_far", self, 4.0, 1.2, 80.0)
			for i in 2:
				var a := randf() * TAU
				var f := Foe.spawn(get_parent(), data.calls[randi() % data.calls.size()], _ground(global_position + Vector3(cos(a), 0, sin(a)) * 6.0))
				f.terrain = terrain
				f.arena = arena
				f.arena_r = arena_r
				f.come_in()
				get_tree().call_group("director", "adopt", f)
				summons += 1
		"years":
			for i in 3:
				get_tree().create_timer(i * 0.35, false).timeout.connect(func() -> void:
					if state != "dead":
						_bolt(0.0, "year"))
			Sound.play_at("choir", self, 2.0)
		"chain":
			Sound.play_at("chain", self, 3.0)
			if target and _sees():
				if target is Player:
					var r := (target as Player).take(self, move.dmg, {})
					if r == "hit":
						target.push = (global_position - target.global_position).normalized() * 17.0
						(target as Player)._throw_chain(self)


## Things fall from above, or burst from below, where the player stands and where they might run.
func _rain(s: String) -> void:
	if target == null:
		return
	var m := move
	var n: int = {"rocks": 9, "ice": 5, "light": 7}[s] + phase * 2
	for i in n:
		var p := target.global_position + target.velocity * 0.35 * (1 if i == 0 else 0)
		if i > 0:
			var a := randf() * TAU
			p += Vector3(cos(a), 0, sin(a)) * randf_range(1.5, 9.0)
		if s == "ice":
			var d := (target.global_position - global_position) * Vector3(1, 0, 1)
			p = global_position + d.normalized() * (2.5 + i * 2.6)
		p = _ground(p)
		var r := 1.7 if s != "light" else 1.9
		var wait := 0.55 + i * (0.12 if s != "ice" else 0.10)
		Fx.warn(self, p, r, wait, {"rocks": Color(1, 0.25, 0.08), "ice": Color(0.3, 0.7, 1.4), "light": Color(1.6, 1.1, 0.4)}[s])
		get_tree().create_timer(wait, false).timeout.connect(func() -> void: _fall(s, p, r, m))


func _fall(s: String, p: Vector3, r: float, m: Dictionary) -> void:
	if not is_inside_tree() or state == "dead":
		return
	match s:
		"rocks":
			Fx.spikes(self, p, r * 0.6, 7, "rock", 0.8)
			Fx.snow(self, p, 26, 1.3)
			Sound.play_at("rock", self, 0.0, randf_range(0.8, 1.1))
		"ice":
			Fx.spikes(self, p, r * 0.8, 9)
			Sound.play_at("ice_break", self, 0.0, randf_range(0.9, 1.2))
		"light":
			Fx.ring(self, p, r * 1.5, Color(3, 2.1, 0.9), 0.4)
			Fx.glow(self, p + Vector3.UP * 2, Color(1, 0.8, 0.45), 5.0, 0.45, 9.0)
			_pillar(p, r)
			Sound.play_at("holy", self, 0.0, randf_range(0.9, 1.15))
	_quake(0.25)
	for o: Node in get_tree().get_nodes_in_group("fighters"):
		var f := o as Fighter
		if f.team != team and f.alive() and Vector2(f.global_position.x - p.x, f.global_position.z - p.z).length() < r + f.radius * 0.6 and absf(f.global_position.y - p.y) < 2.5:
			_deal(f, m.get("dmg", 24), {"hard": true, "knock": m.get("knock", false)})


func _pillar(p: Vector3, r: float) -> void:
	var m := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = r * 0.55
	c.bottom_radius = r * 0.7
	c.height = 16.0
	c.cap_top = false
	c.cap_bottom = false
	m.mesh = c
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/pillar.gdshader")
	mat.set_shader_parameter("k", 0.0)
	m.material_override = mat
	get_tree().current_scene.add_child(m)
	m.global_position = p + Vector3.UP * 8.0
	var tw := m.create_tween()
	tw.tween_property(mat, "shader_parameter/k", 1.0, 0.55)
	tw.parallel().tween_property(m, "scale", Vector3(0.45, 1, 0.45), 0.55)
	tw.tween_callback(m.queue_free)


## A flying thing: ice shards spread out, stolen years home in slowly.
func _bolt(spread: float, type: String) -> void:
	if target == null:
		return
	var b := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.09 if type != "year" else 0.22
	s.height = 1.1 if type != "year" else 0.44
	s.radial_segments = 6 if type != "year" else 16
	s.rings = 3 if type != "year" else 8
	b.mesh = s
	b.material_override = Mats.surface({"shard": "rune", "knife": "steel", "year": "years"}[type])
	get_tree().current_scene.add_child(b)
	# Nobody moves it on once he is gone: it would hang in the air
	tree_exiting.connect(b.queue_free)
	var from := person.bone_position("hand_l") + Vector3.UP * 0.3
	b.global_position = from
	var l := OmniLight3D.new()
	l.light_color = Color(0.4, 0.8, 1) if type != "year" else Color(1, 0.8, 0.4)
	l.omni_range = 4.0
	l.light_energy = 0.0 if type == "knife" else 1.0
	b.add_child(l)
	var v := (target.center() - from).normalized().rotated(Vector3.UP, spread) * (17.0 if type != "year" else 7.5)
	var dmg: float = move.dmg
	var life := 2.2 if type != "year" else 5.0
	while life > 0.0 and is_instance_valid(b) and is_inside_tree():
		var dt := get_physics_process_delta_time() * dt_scale()
		life -= dt
		if type == "year" and target:
			v = v.lerp((target.center() - b.global_position).normalized() * 8.5, 1.0 - exp(-2.2 * dt))
		b.global_position += v * dt
		if type != "year":
			b.quaternion = Quaternion(Vector3.UP, v.normalized())
		if target and target.alive() and b.global_position.distance_to(target.center()) < 0.75:
			if target is Player:
				var r := (target as Player).take(self, dmg, {"hard": type == "year"})
				if r == "hit" and type == "year":
					hp = minf(hp + 18.0, max_hp)
				if r == "dodged":
					await Game.tick()
					continue
			break
		await Game.tick()
	if is_instance_valid(b):
		if is_inside_tree():
			Fx.sparks(self, b.global_position, Color(1.5, 3, 5) if type != "year" else Color(5, 3.6, 1.4))
		b.queue_free()


func _return() -> void:
	visible = true
	collision_layer = 4
	enter("move")
	if target:
		var b := -(target as Fighter).forward() * 3.2
		global_position = _ground(target.global_position + b) + Vector3.UP * 0.1
		facing = atan2(-b.x, -b.z)
	Fx.snow(self, center(), 50, 2.0)
	_queue = 0
	_wait = 0.0


func _laser(on: bool) -> void:
	if on and _light == null:
		_light = OmniLight3D.new()
		_light.light_color = Color(1, 0.35, 0.1)
		_light.omni_range = 2.5
		_light.light_energy = 0.0
		add_child(_light)
		_light.position = Vector3(0, 1.45, 0.7)
		Sound.play_at("fuse", self, -2.0)
	if _light:
		if on:
			_light.light_energy += 0.06
			if Engine.get_physics_frames() % 5 == 0:
				Fx.sparks(self, person.bone_position("hand_r"), Color(2, 0.8, 0.2))
		else:
			_light.queue_free()
			_light = null


# ---- Being hit ----

## Returns false when the blow was stopped or dodged.
func take(from: Fighter, dmg: float, post: float, m: Dictionary) -> bool:
	if film or not alive() or state in ["gone", "held"]:
		return false
	target = from if target == null or from is Player else target
	if groping():
		dmg *= 1.5
	wake()
	_lost = 0.0
	var d := from.global_position - global_position
	var front := absf(angle_difference(facing, atan2(d.x, d.z))) < 1.2
	_calm = 0.0
	if state == "spring" or state == "evade" and t < 0.4:
		return false
	if m.get("open", false) and not boss():
		_open = 3.0
	_lit += 1 if m.has("chain") else 0
	_suffered += 1.0 + (0.6 if m.get("heavy", false) else 0.0)
	post *= Rules.crack()
	if data.get("shield", false) and _open <= 0.0 and front and state in ["move", "attack"] and (state == "move" or t < _hit[0]) and not m.get("pierce", false) and not m.get("full", false):
		_bruise(post * 1.3)
		Sound.play_at("block", self, 0.0, randf_range(0.9, 1.1))
		Fx.sparks(self, center() + forward() * 0.5)
		person.play("shield_break", 0.05)
		person.current = ""
		if posture >= max_posture:
			_break()
		return false
	if data.has("parries") and front and state == "move" and randf() < data.parries + 0.1 * phase:
		Sound.play_at("parry", self, 2.0, 0.9)
		Fx.sparks(self, center() + forward() * 0.6)
		person.play("parry", 0.04)
		person.current = ""
		_queue = 0
		_wait = 0.0
		return false
	# The same quick blows over and over are caught, and answered. Anything heavier goes through
	if data.has("guards") and m.has("chain") and front and _open <= 0.0 and (state == "move" or state == "stagger" and _lit >= 3) \
			and randf() < (data.guards + 0.15 * _lit) * Rules.wary():
		_caught += 1
		_bruise(post * 0.7)
		Sound.play_at("block", self, 0.0, randf_range(1.0, 1.2))
		Fx.sparks(self, center() + forward() * 0.5)
		push = -d.normalized() * 2.0
		if posture >= max_posture:
			_break()
			return false
		enter("move")
		person.play("parry", 0.04)
		person.current = ""
		_wait = 0.35
		# It answers, unless it is somebody else's turn
		if _caught >= 2 and from is Player and (_tokens.is_empty() or _tokens.has(self)):
			_caught = 0
			_lit = 0
			_tokens[self] = _clock()
			_queue = 0
		return false
	if state == "broken":
		dmg *= 1.35
	hurt(dmg)
	_bruise(post)
	Fx.blood(self, center(), -d.normalized())
	Sound.play_at("hit_axe", self, 0.0, randf_range(0.9, 1.1))
	if hp <= 0.0:
		if spare:
			hp = 1.0
			_break(true)
			return true
		_die(from)
	elif posture >= max_posture and state != "broken":
		_break()
	elif boss():
		_phase()
	elif m.get("open", false) and state != "broken":
		# A guard torn aside, a blow stopped before it is struck
		push = -d.normalized() * (7.0 if m.has("shove") else 2.0) * (0.4 if data.get("armor", false) else 1.0)
		stagger(0.5 if data.get("armor", false) else 1.0)
	elif m.get("knock", false) and not data.get("armor", false):
		enter("down")
		person.play("knockdown", 0.06)
		push = -d.normalized() * 6.0
	elif not data.get("armor", false) and not (state == "attack" and t > _hit[0] - 0.12) or m.get("heavy", false) and not boss() and state != "broken":
		push = -d.normalized() * 3.0
		stagger(0.45 if not data.get("armor", false) else 0.3)
	return true


## Wears down the guard. A boss that has just been broken open, or has just leapt clear, stands firm for a while.
func _bruise(n: float) -> void:
	posture += n * (0.25 if _firm > 0.0 else 1.0)


func burn(amount: float) -> void:
	hurt(amount)
	if hp <= 0.0:
		if spare:
			hp = 1.0
			_break(true)
		else:
			_die(null)


## Lets go of whatever it was about to do.
func hold_still() -> void:
	_laser(false)
	_aim_t = 0.0
	_queue = -1
	_tokens.erase(self)
	burning = 0.0
	push = Vector3.ZERO
	enter("move")
	person.player.speed_scale = 1.0
	person.loop(data.idle, 0.25)


func _phase() -> void:
	var p := _turns.filter(func(k: float) -> bool: return hp / max_hp < k).size()
	if p > phase:
		phase = p
		posture = 0.0
		_queue = -1
		strike({"anim": "roar", "wind": 1.0, "rec": 0.8, "reach": 0.0, "arc": 1.0, "dmg": 0, "ring": 0.0})
		_fired = false
		var who := get_tree().get_first_node_in_group("player") as Player
		if who and flat_to(who) < 6.0:
			who.push = (who.global_position - global_position).normalized() * 13.0
		phase_changed.emit(phase)


func stagger(sec: float) -> void:
	if state in ["dead", "broken", "held", "spring"]:
		return
	_laser(false)
	_aim_t = 0.0
	enter("stagger")
	_stun = sec
	_queue = -1
	person.play(["hit_f", "hit_l", "hit_r"][randi() % 3], 0.05)


func parried(by: Player) -> void:
	_bruise(42.0 if not boss() else 34.0)
	_calm = 0.0
	push = (global_position - by.global_position).normalized() * 4.0
	if posture >= max_posture:
		_break()
	else:
		stagger(1.05 if not boss() else 0.85)


func dragged(by: Player) -> void:
	_bruise(25.0)
	_calm = 0.0
	if boss() or data.get("armor", false):
		push = (by.global_position - global_position).normalized() * 6.0
		if posture >= max_posture:
			_break()
		return
	var d := (by.global_position - global_position) * Vector3(1, 0, 1)
	stagger(1.2)
	push = d.normalized() * minf(sqrt(2.0 * 26.0 * maxf(d.length() - 1.6, 0.1)), 30.0)


func _break(final := false) -> void:
	# Beaten is beaten: a late blow, or the fire on him, does not begin it again
	if state == "held":
		return
	_laser(false)
	_aim_t = 0.0
	posture = max_posture
	enter("broken")
	_queue = -1
	_hold = final
	person.play("broken", 0.12)
	Sound.play_at("break", self, 2.0)
	Fx.glow(self, center(), Color(1, 0.7, 0.3), 1.8, 0.4, 5.0)
	broken_open.emit()


var _fallen := false
var _shield: Node3D
var _dropped: Array[RigidBody3D] = []


func held_for_execution(by: Player) -> void:
	frozen = 0.0
	person.player.speed_scale = 1.0
	if unaware():
		_silenced = true
		enter("broken")
		person.play("idle", 0.2)
	else:
		if state != "broken":
			# Struck down on his feet: whatever he was about to do comes to nothing, and his knees give way
			_laser(false)
			_aim_t = 0.0
			_queue = -1
			enter("broken")
			person.play("broken", 0.22)
		var d := by.global_position - global_position
		facing = atan2(d.x, d.z)
	_hold = true


## Whether a finisher by this man is the end of him.
func ends(by: Player) -> bool:
	if data.get("yields", false) or boss() and spare:
		return false
	return not boss() or hp <= _finisher_costs(by)


func _finisher_costs(by: Player) -> float:
	return 60.0 + by.power() * 4.0


## lies: the finisher itself has laid him down, and he only stays there.
func executed(by: Player, lies := false) -> void:
	_hold = false
	_fallen = lies
	if _silenced:
		# Nobody hears it; but whoever is looking this way turns to see what fell
		for o: Node in get_tree().get_nodes_in_group("fighters"):
			var f := o as Foe
			if f and f != self and f.team == team and f.unaware() and f.flat_to(self) < 12.0:
				var d := global_position - f.global_position
				if f.flat_to(self) < 3.0 or absf(angle_difference(f.facing, atan2(d.x, d.z))) < 1.25:
					f._doubt(maxf(0.7 - f._alarm, 0.0))
	if boss():
		hurt(_finisher_costs(by))
		posture = 0.0
		if hp <= 0.0:
			if spare:
				hp = 1.0
				died.emit(self)
				remove_from_group("fighters")
				enter("held")
			else:
				_die(by)
			return
		enter("move")
		_wait = 1.0
		_firm = 7.0
		push = -forward() * 7.0
		_phase()
	else:
		hp = 0.0
		_die(by)


## One who is wanted does not die of it: beaten, he kneels in the snow and lays down what he fought with.
func _give_in() -> void:
	hp = 0.0
	_laser(false)
	_tokens.erase(self)
	_hold = true
	remove_from_group("fighters")
	collision_layer = 0
	enter("held")
	person.player.speed_scale = 1.0
	person.play("broken", 0.15)
	Sound.play_at("grunt", self, 0.0, 0.85)
	Game.add_xp(data.xp)
	if weapon:
		var there := weapon.global_transform
		var w: Node3D = weapon.duplicate()
		add_child(w)
		w.top_level = true
		w.global_transform = Transform3D(Basis(Vector3.UP, facing + 0.7) * Basis(Vector3.RIGHT, PI / 2.0) * Basis.from_scale(there.basis.get_scale()), _ground(global_position + forward() * 0.75) + Vector3.UP * (0.21 if data.weapon == "great_hammer" else 0.04))
		weapon.visible = false
	died.emit(self)


func go_free() -> void:
	_way_t = 0.0
	_aside_t = 0.0
	_stuck_for = 0.0
	enter("leave")


## What he held, and his shield, fall out of his hands and lie where they come to rest.
func let_fall() -> void:
	if not is_inside_tree():
		return
	for held: Node3D in [weapon, _shield]:
		if held and held.visible:
			_drop(held)


func _drop(held: Node3D) -> void:
	var at := held.global_transform
	var box := AABB()
	for m: MeshInstance3D in held.find_children("*", "MeshInstance3D", true, false) + ([held] if held is MeshInstance3D else []):
		var part := (at.affine_inverse() * m.global_transform) * m.mesh.get_aabb()
		box = box.merge(part) if box.has_volume() else part
	var b := RigidBody3D.new()
	b.collision_layer = 0
	b.collision_mask = 1
	b.mass = 3.0
	b.angular_damp = 2.0
	b.continuous_cd = true
	var s := CollisionShape3D.new()
	s.shape = BoxShape3D.new()
	s.shape.size = (box.size * at.basis.get_scale()).max(Vector3.ONE * 0.03)
	s.position = box.get_center() * at.basis.get_scale()
	b.add_child(s)
	get_parent().add_child(b)
	b.global_transform = Transform3D(at.basis.orthonormalized(), at.origin)
	var w: Node3D = held.duplicate()
	b.add_child(w)
	w.global_transform = at
	b.linear_velocity = -forward() * 0.4 + forward().cross(Vector3.UP) * randf_range(0.5, 1.1) * (1.0 if held == weapon else -1.0)
	b.angular_velocity = Vector3(randf_range(-2.0, 2.0), randf_range(-1.0, 1.0), randf_range(-2.0, 2.0))
	held.visible = false
	tree_exited.connect(b.queue_free)
	_dropped.append(b)


func _die(by: Fighter) -> void:
	if data.get("yields", false):
		if state != "held":
			_give_in()
		return
	hp = 0.0
	_laser(false)
	_tokens.erase(self)
	person.position.y = 0.0
	enter("dead")
	collision_layer = 0
	collision_mask = 1
	person.player.speed_scale = 1.0
	if not _fallen:
		person.play(["death_1", "death_2", "death_3"][randi() % 3] if not boss() else "death_3", 0.1)
	_fallen = false
	if not boss():
		let_fall()
	Sound.play_at("percht_die" if not data.get("human", kind in ["guard", "reiss"]) else "grunt", self, -16.0 if _silenced else 0.0, randf_range(0.85, 1.1))
	if team == 1 and data.xp > 0:
		Game.add_xp(data.xp)
		if by is Player and Game.has("r5"):
			by.hp = minf(by.hp + 7.0, by.max_hp)
	died.emit(self)
	if team == 1 and by is Player:
		(by as Player).felled(boss())
		by.hp = minf(by.hp + Rules.spoils(), by.max_hp)
	if not boss():
		# The snow takes the fallen; they do not blink out
		get_tree().create_timer(26.0, false).timeout.connect(func() -> void:
			if state == "dead":
				var tw := create_tween()
				tw.tween_property(person, "position:y", -1.4 * size, 5.0)
				for b in _dropped:
					b.freeze = true
					tw.parallel().tween_property(b, "position:y", b.position.y - 1.0, 5.0)
				tw.tween_callback(queue_free))


## A body lies along the slope, not level through it.
func _lie(dt: float) -> void:
	var space := get_world_3d().direct_space_state
	var h := []
	for d: Vector3 in [forward(), -forward(), forward().cross(Vector3.UP), -forward().cross(Vector3.UP)]:
		var p := global_position + d * 0.8 * size
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.9, p + Vector3.DOWN * 1.4, 1))
		if hit.is_empty():
			return
		h.append(hit.position)
	var up: Vector3 = ((h[0] - h[1]) as Vector3).cross(h[2] - h[3]).normalized()
	up = up if up.y > 0.0 else -up
	if up.y < 0.65:
		return
	var flat := Basis(Vector3.UP, facing)
	person.basis = person.basis.orthonormalized().slerp(Basis(Quaternion(Vector3.UP, up)) * flat, 1.0 - exp(-5.0 * dt)).scaled(Vector3.ONE * size)


## A Bellringer calls the fallen back up.
func rise() -> void:
	person.basis = Basis(Vector3.UP, facing).scaled(Vector3.ONE * size)
	set_meta("raised", true)
	for b in _dropped:
		tree_exited.disconnect(b.queue_free)
		b.queue_free()
	_dropped.clear()
	for held: Node3D in [weapon, _shield]:
		if held:
			held.visible = true
	hp = max_hp * 0.5
	posture = 0.0
	collision_layer = 4
	collision_mask = 1 | 2 | 4
	enter("down")
	person.play("getup", 0.2, 0.9)
	Fx.glow(self, center(), Color(1, 0.6, 0.2), 2.2, 0.8)
	awake = true
	get_tree().call_group("director", "adopt", self)
