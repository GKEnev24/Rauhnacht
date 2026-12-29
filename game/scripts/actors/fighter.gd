class_name Fighter
extends CharacterBody3D
## What the player and every enemy share: a body, health, posture, attacks on a timeline, and being hit.

signal died(who: Fighter)
signal damaged(amount: float)

## Enemy time runs slower than this during Black Hour.
static var tempo := 1.0
## How far the wrist turns the weapon in each attack, so that the edge leads (measured by tests/axe.tscn).
const TWIST := {"light_1": 8.0, "heavy": 42.0, "execute": 20.0, "sweep": 67.0, "backhand": -36.0, "slam": 29.0}

## Set to leave the ground with the next step, metres a second.
var lift := -1.0
var person: Person
var team := 1
var hp := 100.0
var max_hp := 100.0
var posture := 0.0
var max_posture := 60.0
var size := 1.0
var radius := 0.4
var state := "move"
var t := 0.0
var move: Dictionary = {}
var facing := 0.0
var weapon: Node3D
var _grip := Transform3D.IDENTITY
var _long := false
var _twist := 0.0
var trail := Fx.Trail.new()
var frozen := 0.0
var burning := 0.0
var push := Vector3.ZERO
## Speed that the move itself gives the body, over and above being pushed.
var _carry := 0.0
const STEPPING := ["attack", "parry", "charge", "cast", "hit", "execute", "stagger", "broken"]
var _lunge := 0.0
var _hit: Array = []
var _struck := {}
var _calm := 0.0
var _step := 0.0
var _burn_tick := 0.0


func setup(who: String, scale_ := 1.0) -> void:
	embody(who, scale_)
	floor_snap_length = 0.5
	floor_max_angle = deg_to_rad(54)
	add_child(trail)
	add_to_group("fighters")


## The body somebody goes about in, and the room it takes up.
func embody(who: String, scale_ := 1.0) -> void:
	size = scale_
	person = Person.create(who)
	person.scale = Vector3.ONE * scale_
	add_child(person)
	radius = 0.38 * maxf(1.0, person.skeleton.motion_scale * scale_)
	var c := CollisionShape3D.new()
	var s := CapsuleShape3D.new()
	s.radius = radius
	s.height = 1.75 * maxf(0.7, person.skeleton.motion_scale * scale_)
	c.shape = s
	c.position.y = s.height / 2.0
	add_child(c)


## Scanned weapons that are not from the smithy file: how they are turned, their size, and where the hand goes, from the butt up.
const HELD := {"wooden_handle_saber": [PI / 2, 1.0, 0.15], "antique_estoc": [PI / 2, 0.84, 0.11], "ornate_medieval_mace": [0.0, 1.22, 0.10], "ornate_war_hammer": [PI / 2, 1.30, 0.10]}


## A weapon on its own. The hand belongs a little below its origin.
static func blade(mesh: String) -> Node3D:
	if not HELD.has(mesh):
		return Mats.weapon(mesh)
	var h: Array = HELD[mesh]
	var w := Node3D.new()
	var g := Mats.prop(mesh)
	g.basis = Basis(Vector3.UP, h[0]).scaled(Vector3.ONE * h[1])
	w.add_child(g)
	var m: MeshInstance3D = g.find_children("*", "MeshInstance3D", true, false)[0]
	var box := m.transform * m.get_aabb() # some scans lie down inside their file
	g.position = Vector3(0, -(box.position.y + h[2]) * h[1] - 0.2, 0)
	w.set_meta("top", box.end.y * h[1] + g.position.y)
	return w


func arm(mesh: String, up := 0.2) -> void:
	if weapon:
		weapon.get_parent().queue_free()
		weapon = null
	if mesh == "":
		return
	var k := person.skeleton.motion_scale
	weapon = blade(mesh)
	person.hold(weapon, "r", up, k)
	_grip = weapon.transform
	_long = mesh == "musket"
	trail.tip = weapon
	trail.a = Vector3(0, 0.1, 0)
	trail.b = Vector3(0, weapon.get_meta("top", 0.45 if up > 0.1 else 0.9), 0.1)


## The arms of the shooting poses are made for a pistol: whatever is longer is laid along the line of sight, its butt to the shoulder.
func level(w: Node3D, dir: Vector3, grip := 0.12) -> void:
	var up := (Vector3.UP - dir * dir.y).normalized()
	var k := person.skeleton.motion_scale
	var hand := (person.bone_position("hand_r") + person.bone_position("hand_l")) * 0.5
	w.global_transform = Transform3D(Basis(dir.cross(up), dir, up).scaled(Vector3.ONE * k), hand + dir * grip * k + up * 0.03 * k)


func flat_to_point(p: Vector3) -> float:
	return Vector2(p.x - global_position.x, p.z - global_position.z).length()


func alive() -> bool:
	return hp > 0.0


func forward() -> Vector3:
	return Vector3(sin(facing), 0, cos(facing))


func turn_to(p: Vector3, speed: float, dt: float) -> void:
	var d := p - global_position
	if Vector2(d.x, d.z).length() > 0.05:
		facing = rotate_toward(facing, atan2(d.x, d.z), speed * dt)


func flat_to(o: Node3D) -> float:
	return Vector2(o.global_position.x - global_position.x, o.global_position.z - global_position.z).length()


func center() -> Vector3:
	return global_position + Vector3.UP * 1.15 * size


## The middle of the body as it really is just now, crouched, leaping or thrown down: where others look and aim.
func heart() -> Vector3:
	return person.bone_position("spine_02") if person.visible else center()


func enter(s: String) -> void:
	state = s
	t = 0.0
	trail.on = false


## Starts an attack. Its blow falls when the animation reaches the measured swing.
func strike(m: Dictionary) -> void:
	enter("attack")
	move = m
	_struck.clear()
	_hit = Person.moves[m.anim].hit
	# What the move steps forward by itself need not be thrown in as well
	_lunge = maxf(m.get("lunge", 0.0) - person.travel(m.anim, _hit[0]) + person.travel(m.anim, 0.0), 0.0)
	person.play(m.anim, 0.10, m.wind)


## Advances an attack; returns true when it has finished.
func strike_step(dt: float, target: Fighter) -> bool:
	var h0: float = _hit[0]
	var before := t
	var speed: float = move.wind if t < h0 else 1.0
	t += dt * speed
	person.player.speed_scale = (1.0 if t < h0 else 1.0 / move.wind) * dt_scale()
	var close := target != null and flat_to(target) < radius + target.radius + 0.55
	var by := person.travel(move.anim, t) - person.travel(move.anim, before)
	_carry = by / maxf(dt, 0.001) if by < 0.0 or not close else 0.0
	var lunge := _lunge
	if lunge > 0.0 and t > h0 - 0.32 * move.wind and t < h0:
		var go: float = lunge / 0.32
		if close:
			go = 0.0
		push = forward() * go
	trail.on = t > h0 - 0.12 and t < _hit[1] + 0.10
	if t >= h0 and before < h0:
		on_swing()
		if not Loose.strike(self, 1.5 + 0.7 * size):
			_ring_out()
	if t >= h0 and t <= _hit[1] + 0.05:
		on_strike_window()
	return t > _hit[1] + move.get("rec", 0.4)


func dt_scale() -> float:
	return 1.0


func on_swing() -> void:
	Sound.play_at("swing_big" if size > 1.05 or move.get("heavy", false) else "swing", self, -4.0, randf_range(0.9, 1.1))


func on_strike_window() -> void:
	for o: Node in get_tree().get_nodes_in_group("fighters"):
		var f := o as Fighter
		if f == self or f.team == team or not f.alive() or _struck.has(f):
			continue
		if (in_reach(f, move.get("reach", 2.0), move.get("arc", 100.0)) or move.has("ring") and flat_to(f) < move.ring + f.radius and absf(f.global_position.y - global_position.y) < 1.2) and not walled(f):
			_struck[f] = true
			person.gore = minf(person.gore + 0.008, 0.6)
			land(f)


## Whether the wall of a house stands between them. An open door lets a blow through.
func walled(f: Fighter) -> bool:
	if not Rooms.under_roof(global_position) and not Rooms.under_roof(f.global_position):
		return false
	# Below the windows, which are holes in the wall
	var low := Vector3.DOWN * 0.45
	return not get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(center() + low, f.center() + low, 1)).is_empty()


func in_reach(f: Fighter, reach: float, arc: float) -> bool:
	var d := f.global_position - global_position
	if absf(d.y) > 2.2:
		return false
	d.y = 0
	var l := d.length()
	if l > reach * size + f.radius:
		return false
	return l < 0.7 or absf(angle_difference(facing, atan2(d.x, d.z))) < deg_to_rad(arc) * 0.5 + 0.01


func land(_f: Fighter) -> void:
	pass


func hurt(amount: float) -> void:
	hp = maxf(hp - amount, 0.0)
	person.gore = minf(person.gore + amount / max_hp * 0.4, 0.9)
	damaged.emit(amount)


## Common bookkeeping: posture recovers, frost and fire wear off, gravity, shoves.
func settle(dt: float, want: Vector3) -> void:
	_calm += dt
	if _calm > 1.8 and state != "broken":
		posture = maxf(posture - dt * max_posture * 0.14, 0.0)
	frozen = maxf(frozen - dt, 0.0)
	if burning > 0.0 and alive():
		burning -= dt
		_burn_tick += dt
		if _burn_tick > 0.5:
			_burn_tick = 0.0
			Fx.sparks(self, center())
			burn(4.0)
	push = push.move_toward(Vector3.ZERO, dt * 26.0)
	var pace := dt_scale()
	velocity.x = (want.x + push.x + sin(facing) * _carry) * pace
	velocity.z = (want.z + push.z + cos(facing) * _carry) * pace
	_carry = 0.0
	# Whatever moves the body in the middle of something else, a lunge, a blow taken, the rest of a run: the feet step after it
	person.tread((Vector3(want.x + push.x, 0, want.z + push.z) * pace * dt) if alive() and is_on_floor() and state in STEPPING else Vector3.ZERO, dt)
	if state != "scene" and alive():
		_make_way()
	person.grounded = is_on_floor() and alive()
	velocity.y = maxf(velocity.y - 22.0 * dt, -40.0) if not is_on_floor() else maxf(lift, -1.0)
	lift = -1.0
	var flat := Vector3(velocity.x, 0, velocity.z)
	if is_on_floor() and flat.length() > 0.5:
		_step_up(flat * dt)
	move_and_slide()
	for i in get_slide_collision_count():
		var hit := get_slide_collision(i)
		var thing := hit.get_collider() as Loose
		if thing:
			# It is pushed along no faster than he walks
			var way := (-hit.get_normal() * Vector3(1, 0, 1)).normalized()
			var more := flat.dot(way) * 0.8 - thing.linear_velocity.dot(way)
			if more > 0.0:
				thing.shove(way * more * 0.4, hit.get_position())
		# Whoever is thrown against a thing goes through it, and so does a giant at a run
		var frail: Node3D = thing if thing else (hit.get_collider() as Node3D).get_parent_node_3d() if hit.get_collider() is StaticBody3D else null
		if frail and (thing or frail.is_in_group("frail")) and _flung(flat):
			Loose.wear(frail, 3, flat.limit_length(3.0))
	person.rotation.y = facing
	if weapon:
		_twist = move_toward(_twist, deg_to_rad(TWIST.get(person.current, 0.0)), dt * 9.0)
		if _long and person.current in ["shoot_idle", "shoot"] and alive():
			level(weapon, forward(), 0.02)
		else:
			weapon.transform = _grip * Transform3D(Basis(Vector3.UP, _twist), Vector3.ZERO)


## Whether he goes so fast, against his will or by his weight, that wood gives way.
func _flung(_flat: Vector3) -> bool:
	return false


## People are solid: whoever walks into one slides round.
func _make_way() -> void:
	for a: Node3D in get_tree().get_nodes_in_group("actors"):
		var off := (global_position - a.global_position) * Vector3(1, 0, 1)
		var l := off.length()
		if l < radius + 0.32 and l > 0.01 and absf(a.global_position.y - global_position.y) < 1.2 and a.visible and not (a is Actor and a.down()):
			var n := off / l
			var v := Vector3(velocity.x, 0, velocity.z)
			v = v - n * minf(v.dot(n), 0.0) + n * minf((radius + 0.32 - l) * 9.0, 2.2)
			velocity.x = v.x
			velocity.z = v.z


## A blow that meets a wall, a post or a rock rings and throws sparks instead of passing through unnoticed.
func _ring_out() -> void:
	var from := center()
	var tip := from + forward() * (0.9 + 0.7 * size)
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, tip, 1))
	if weapon and not hit.is_empty() and hit.normal.y < 0.6:
		Fx.sparks(self, hit.position + hit.normal * 0.05)
		Sound.play_at("hit_stone", self, -6.0, randf_range(0.9, 1.15))
		push = hit.normal * Vector3(1, 0, 1) * 2.4


## Climbs doorsteps and ledges up to half a metre.
func _step_up(by: Vector3) -> void:
	var ahead := by.normalized() * maxf(by.length(), 0.12)
	if not test_move(global_transform, ahead):
		return
	# Under a low roof there may be less than half a metre of headroom
	var hit := KinematicCollision3D.new()
	var rise := 0.52
	if test_move(global_transform, Vector3.UP * rise, hit):
		rise = hit.get_travel().y - 0.01
	var up := global_transform.translated(Vector3.UP * rise)
	if rise < 0.05 or test_move(up, ahead):
		return
	if test_move(up.translated(ahead), Vector3.DOWN * rise, hit) and hit.get_normal().y > 0.7:
		global_position.y += rise + hit.get_travel().y + 0.01


func burn(amount: float) -> void:
	hurt(amount)


## Tracks and sounds for whoever is walking.
func footsteps(dt: float, speed: float, terrain: Terrain) -> void:
	if speed < 0.4 or not is_on_floor():
		return
	_step += dt * (0.9 + speed * 0.36)
	if _step >= 1.0:
		_step -= 1.0
		var side := 1.0 if int(Time.get_ticks_msec() / 300) % 2 else -1.0
		var r := person.global_basis.x.normalized() * 0.14 * side
		var land_depth := terrain.depth(global_position) if terrain else 0.0
		if terrain and surface() != "step_stone":
			terrain.press(global_position + r, 0.075 * size, 0.8, forward(), 1.7)
			if surface() == "step_water":
				Fx.splash(self, global_position + r + Vector3.UP * land_depth, speed)
			elif speed > 4.0 and surface() == "step_snow":
				Fx.kick(self, global_position + r, forward())
		Sound.play_at("%s_%d" % [surface(), randi() % 4], self, -13.0 if team == 0 else -10.0, randf_range(0.9, 1.1), 24.0)


func surface() -> String:
	if global_position.y < -50.0 or Rooms.under_roof(global_position):
		return "step_stone"
	var land: Terrain = get("terrain")
	if land and land.on_ice(global_position):
		return "step_ice"
	if land and land.depth(global_position) > 0.06:
		return "step_water"
	return "step_snow"
