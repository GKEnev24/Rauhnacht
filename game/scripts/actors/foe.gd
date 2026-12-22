class_name Foe
extends Fighter
## Every enemy and boss (and the smith, when he fights beside you). Bosses add phases and special moves.

signal broken_open
signal phase_changed(n: int)

## At most this many ordinary enemies press the attack at once.
const PRESS := 2

var kind := ""
var data: Dictionary
var target: Fighter
var awake := false
var home := Vector3.ZERO
var patrol: PackedVector3Array = []
var sight := 17.0
var terrain: Terrain
var phase := 0
## Tells apart a boss that must not die by ordinary damage (the story ends the fight).
var spare := false
var arena := Vector3.INF
var arena_r := 20.0
var summons := 0
## Someone to walk beside when there is nobody to fight.
var friend: Fighter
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
	max_hp = data.hp
	hp = max_hp
	max_posture = data.post
	arm(data.weapon, 0.0 if data.weapon in ["bell_staff", "scythe", "crozier", "great_hammer"] else 0.18)
	if data.weapon == "great_hammer" and weapon:
		weapon.get_parent().position = Vector3.ZERO
	if data.get("shield", false):
		var s := Mats.prop("kite_shield")
		s.scale = Vector3.ONE * 0.5
		s.position = Vector3(0, -0.55, 0)
		var pivot := Node3D.new()
		pivot.add_child(s)
		person.attach(pivot, "lowerarm_l", person.skeleton.get_bone_global_rest(person.skeleton.find_bone("lowerarm_l")).affine_inverse() * Transform3D(Basis(Vector3.UP, 0.7), person.skeleton.get_bone_global_rest(person.skeleton.find_bone("lowerarm_l")).origin + Vector3(0.12, -0.12, 0.06)))
	_side = 1.0 if randf() < 0.5 else -1.0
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
	if state == "dead":
		t += raw
		if t < 1.5:
			settle(raw, Vector3.ZERO)
		return
	if global_position.y < home.y - 60.0:
		_die(null)
		return
	if state != "attack":
		t += dt
	var want := Vector3.ZERO
	_think -= dt
	if _think <= 0.0:
		_think = 0.25
		_look()
	match state:
		"move":
			want = _calmly(dt) if not awake else _hunt(dt)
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
				enter("move")
		"down":
			if t > 1.0 and person.current != "getup":
				person.play("getup", 0.15, 1.3)
			if t > 2.1:
				enter("move")
		"gone":
			_gone -= dt
			if _gone <= 0.0:
				_return()
	if state != "dead":
		settle(dt if dt > 0.0 else raw * 0.01, want)
		footsteps(dt, Vector2(velocity.x, velocity.z).length() if state == "move" else 0.0, terrain)


func _look() -> void:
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
	if not awake:
		var d := target.global_position - global_position
		var a := absf(angle_difference(facing, atan2(d.x, d.z)))
		if near < 5.0 or near < sight and a < 1.25:
			wake()
	elif near > 60.0 and not boss():
		awake = false


func wake() -> void:
	if awake or not alive():
		return
	awake = true
	_wait = randf_range(0.3, 1.2)
	Sound.play_at("percht_%d" % (randi() % 3) if not data.get("human", kind in ["guard", "reiss", "smith"]) else "grunt", self, 0.0, randf_range(0.85, 1.1), 45.0)
	for o: Node in get_tree().get_nodes_in_group("fighters"):
		if o is Foe and o.team == team and not o.awake and o.global_position.distance_to(global_position) < 13.0:
			o.wake()


func _calmly(dt: float) -> Vector3:
	if friend and is_instance_valid(friend) and friend.alive():
		var d := flat_to(friend)
		if d > 32.0:
			global_position = _ground(friend.global_position - friend.forward() * 7.0) + Vector3.UP * 0.2
		if d > 4.5:
			turn_to(friend.global_position, 7.0, dt)
			person.loop("sprint" if d > 9.0 else "jog_f", 0.25)
			return _steer(forward()) * (7.0 if d > 9.0 else 4.6)
		person.loop(data.idle, 0.3)
		return Vector3.ZERO
	if patrol.is_empty():
		if global_position.distance_to(home) > 3.0:
			turn_to(home, 4.0, dt)
			person.loop("walk_f", 0.25)
			return forward() * 1.5
		person.loop(data.idle, 0.3)
		return Vector3.ZERO
	var p := patrol[_leg % patrol.size()]
	if Vector2(p.x - global_position.x, p.z - global_position.z).length() < 1.6:
		_leg += 1
	turn_to(p, 3.0, dt)
	person.loop("shamble", 0.25)
	return forward() * 1.35


func _pressing() -> int:
	var n := 0
	for o: Node in get_tree().get_nodes_in_group("fighters"):
		if o is Foe and o != self and o.team == team and o.state == "attack" and not o.boss():
			n += 1
	return n


func _hunt(dt: float) -> Vector3:
	if target == null:
		return _calmly(dt)
	var d := flat_to(target)
	turn_to(target.global_position, 6.5, dt)
	_wait -= dt
	if _queue >= 0:
		var q := _queue
		_queue = -1
		_begin(data.moves[q])
		return Vector3.ZERO
	var keep: float = data.get("keep", 0.0)
	if _wait <= 0.0 and (boss() or team == 0 or _pressing() < PRESS + Game.settings.difficulty - 1 or keep > 0.0):
		var m := _choose(d)
		if not m.is_empty():
			_begin(m)
			return Vector3.ZERO
	_side_t -= dt
	if _side_t <= 0.0:
		_side_t = randf_range(1.0, 2.6)
		_side = -_side if randf() < 0.6 else _side
	var speed: float = data.speed
	var f := forward()
	var r := Vector3(f.z, 0, -f.x)
	var near := 2.0 * size + target.radius
	if keep > 0.0:
		if d < keep * 0.6:
			person.loop("walk_b", 0.2, 1.4)
			return _steer(-f + r * _side * 0.4) * speed * 0.6
		if d < keep * 1.3:
			person.loop("walk_l" if _side > 0 else "walk_r", 0.2)
			return _steer(r * _side) * 1.4
	elif _wait > 0.0 and d < near + 2.6 or d < near:
		if d < near:
			person.loop("walk_b", 0.2)
			return _steer(-f * 0.7 + r * _side * 0.8) * 1.5
		person.loop("walk_l" if _side > 0 else "walk_r", 0.2, 1.1)
		return _steer(r * _side + f * 0.15) * 1.7
	person.loop("sprint" if speed > 5.0 and d > 7.0 else ("jog_f" if d > near + 1.0 else "walk_f"), 0.2, clampf(speed / 4.4, 0.8, 1.25))
	return _steer(f) * speed


## Walks round what is in the way: feels ahead with three rays.
func _steer(dir: Vector3) -> Vector3:
	dir = dir.normalized()
	if global_position.distance_to(_last) < 0.02:
		_stuck += 0.02
	else:
		_stuck = maxf(_stuck - 0.05, 0.0)
	_last = global_position
	var space := get_world_3d().direct_space_state
	var from := global_position + Vector3.UP * 0.9
	for a: float in [0.0, 0.6, -0.6, 1.2, -1.2, 1.8, -1.8]:
		var d := dir.rotated(Vector3.UP, a * (_side if _stuck < 0.6 else -_side))
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + d * (1.5 + radius), 1)).is_empty():
			return d
	return dir


func _choose(d: float) -> Dictionary:
	var pool: Array = range(data.moves.size())
	if data.has("phases"):
		pool = data.phases[mini(phase, data.phases.size() - 1)]
	var sum := 0.0
	var fit := []
	for i: int in pool:
		var m: Dictionary = data.moves[i]
		var far: float = m.get("far", m.get("reach", 2.0) * size + m.get("lunge", 0.0) * 0.6)
		if m.w <= 0 or d > far + target.radius or d < m.get("min", 0.0):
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


func _helpers() -> int:
	return get_tree().get_nodes_in_group("fighters").filter(func(f: Fighter) -> bool: return f is Foe and f != self and f.team == team and f.alive() and not f.boss()).size()


func _sees() -> bool:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(center(), target.center(), 1)).is_empty()


func _asleep_near() -> Array:
	return get_tree().get_nodes_in_group("fighters").filter(func(f: Fighter) -> bool: return f is Foe and f.team == team and f.state == "dead" and f.t < 25.0 and not f.boss() and not f.data.has("base") and f.global_position.distance_to(global_position) < 22.0 and not f.get_meta("raised", false))


func _begin(m: Dictionary) -> void:
	_aim_t = m.get("aim", 0.0)
	_fired = false
	if phase > 0:
		m = m.duplicate()
		m.wind *= 1.0 + 0.10 * phase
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
	if over and state == "attack":
		enter("move")
		if move.has("next") and target and flat_to(target) < 6.0 * size and (boss() or randf() < 0.65):
			_queue = move.next
			_wait = 0.0
		else:
			_wait = randf_range(data.rest[0], data.rest[1]) * (1.0 - 0.18 * phase)
	return Vector3.ZERO


func _impact() -> void:
	if move.has("ring"):
		var at := global_position + forward() * (1.6 * size if move.anim == "slam" else 0.0)
		Fx.snow(self, at, 40, 1.6)
		Fx.ring(self, at, move.ring * 1.5, Color(0.4, 0.45, 0.55) if move.get("fx", "") != "holy" else Color(2.2, 1.6, 0.7))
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
		if f.team != team and f.alive() and not _struck.has(f) and flat_to(f) < radius + f.radius + 0.7:
			_struck[f] = true
			_deal(f, move.dmg, move)
	var wall: bool = is_on_wall() and run > 0.2
	if wall:
		_quake(0.8)
		Sound.play_at("slam", self, 4.0)
		posture += max_posture * 0.45
		stagger(1.6)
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
			p.y = maxf(terrain.height(p.x, p.z), arena.y - 1.0)
	elif terrain and p.y > -50.0:
		p.y = terrain.height(p.x, p.z)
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
				f.wake()
				Fx.snow(f, f.global_position, 40, 1.5)
				f.died.connect(func(_f: Fighter) -> void: pass)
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
				f.arena = arena
				f.arena_r = arena_r
				f.wake()
				Fx.snow(f, f.global_position, 40, 1.5)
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
			Fx.glow(self, p + Vector3.UP * 2, Color(1, 0.8, 0.45), 12.0, 0.4, 10.0)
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
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color(1.6, 1.1, 0.5, 0.55)
	mat.rim_enabled = true
	m.material_override = mat
	get_tree().current_scene.add_child(m)
	m.global_position = p + Vector3.UP * 8.0
	var tw := m.create_tween()
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.45)
	tw.parallel().tween_property(m, "scale", Vector3(0.2, 1, 0.2), 0.45)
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
	b.material_override = Mats.surface({"shard": "rune", "knife": "steel", "year": "holy"}[type])
	get_tree().current_scene.add_child(b)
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
					await get_tree().physics_frame
					continue
			break
		await get_tree().physics_frame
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
	if not alive() or state == "gone":
		return false
	target = from if target == null or from is Player else target
	wake()
	var d := from.global_position - global_position
	var front := absf(angle_difference(facing, atan2(d.x, d.z))) < 1.2
	_calm = 0.0
	if data.get("shield", false) and front and state in ["move", "attack"] and (state == "move" or t < _hit[0]) and not m.get("pierce", false) and not m.get("full", false):
		posture += post * 1.3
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
	if state == "broken":
		dmg *= 1.35
	hurt(dmg)
	posture += post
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
	elif m.get("knock", false) and not data.get("armor", false):
		enter("down")
		person.play("knockdown", 0.06)
		push = -d.normalized() * 6.0
	elif not data.get("armor", false) and not (state == "attack" and t > _hit[0] - 0.12) or m.get("heavy", false) and not boss() and state != "broken":
		push = -d.normalized() * 3.0
		stagger(0.45 if not data.get("armor", false) else 0.3)
	return true


func burn(amount: float) -> void:
	hurt(amount)
	if hp <= 0.0:
		if spare:
			hp = 1.0
			_break(true)
		else:
			_die(null)


func _phase() -> void:
	if not data.has("phases"):
		return
	var n: int = data.phases.size()
	var p := mini(int((1.0 - hp / max_hp) * n), n - 1)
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
	if state in ["dead", "broken"]:
		return
	_laser(false)
	_aim_t = 0.0
	enter("stagger")
	_stun = sec
	_queue = -1
	person.play(["hit_f", "hit_l", "hit_r"][randi() % 3], 0.05)


func parried(by: Player) -> void:
	posture += 42.0 if not boss() else 34.0
	_calm = 0.0
	push = (global_position - by.global_position).normalized() * 4.0
	if posture >= max_posture:
		_break()
	else:
		stagger(1.05 if not boss() else 0.85)


func dragged(by: Player) -> void:
	posture += 25.0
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


func held_for_execution(_by: Player) -> void:
	_hold = true


func executed(by: Player) -> void:
	_hold = false
	if boss():
		hurt(60.0 + by.power() * 4.0)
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
		push = -forward() * 7.0
		_phase()
	else:
		hp = 0.0
		_die(by)


func _die(by: Fighter) -> void:
	hp = 0.0
	_laser(false)
	enter("dead")
	collision_layer = 0
	collision_mask = 1
	person.player.speed_scale = 1.0
	person.play(["death_1", "death_2", "death_3"][randi() % 3] if not boss() else "death_3", 0.1)
	Sound.play_at("percht_die" if not data.get("human", kind in ["guard", "reiss"]) else "grunt", self, 0.0, randf_range(0.85, 1.1))
	if team == 1 and data.xp > 0:
		Game.add_xp(data.xp)
		if by is Player and Game.has("r5"):
			by.hp = minf(by.hp + 7.0, by.max_hp)
	died.emit(self)
	if not boss():
		get_tree().create_timer(26.0, false).timeout.connect(func() -> void:
			if state == "dead":
				queue_free())


## A Bellringer calls the fallen back up.
func rise() -> void:
	set_meta("raised", true)
	hp = max_hp * 0.5
	posture = 0.0
	collision_layer = 4
	collision_mask = 1 | 2 | 4
	enter("down")
	person.play("getup", 0.2, 0.9)
	Fx.glow(self, center(), Color(1, 0.6, 0.2), 2.2, 0.8)
	awake = true
	get_tree().call_group("director", "adopt", self)
