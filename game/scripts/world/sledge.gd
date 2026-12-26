class_name Sledge
extends Mare
## A horn sledge, as woodcutters use to bring logs down in winter: two runners of ash that curl up into horns, and a man between them who
## steers with his weight and brakes with his heels. It goes where the slope goes, and it does not stop because somebody wants it to.

const WIDE := 0.29
const DECK := 0.36
## The runners ride on the snow, whose surface lies a little above the ground that carries feet.
const LIFT := 0.07
## Metres a second that a push with the feet still helps.
const PUSH := 4.6

var lean := 0.0
## Hits against walls and trees since he sat down.
var knocks := 0
var _vel := Vector3.ZERO
var _press := 0.0
var _spray := 0.0
var _sore := 0.0
var _hiss: AudioStreamPlayer3D
var _had := false


func _ready() -> void:
	seat = -0.11 + LIFT
	high = 1.40
	var wood := Node3D.new()
	wood.position = Vector3(0, LIFT, -0.30) # he sits over the point round which it turns
	add_child(wood)
	build(wood)
	_hiss = Sound.emitter("slide", -60.0, 40.0)
	add_child(_hiss)


## A bar of wood bent along a line of points in the plane of the runner: x is across, the points are (along, up).
static func bent(x: float, line: Array, wide: float, high: float) -> ArrayMesh:
	var c := Curve3D.new()
	for i in line.size():
		var here := Vector3(x, line[i].y, line[i].x)
		var dir := Vector3.ZERO
		if i > 0 and i < line.size() - 1:
			dir = Vector3(0, line[i + 1].y - line[i - 1].y, line[i + 1].x - line[i - 1].x) / 6.0
		c.add_point(here, -dir, dir)
	c.bake_interval = 0.04
	var p := c.get_baked_points()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := []
	var far := 0.0
	for i in p.size():
		var way := (p[mini(i + 1, p.size() - 1)] - p[maxi(i - 1, 0)]).normalized()
		var up := way.cross(Vector3.RIGHT).normalized()
		if i > 0:
			far += p[i].distance_to(p[i - 1])
		# The horns grow thinner towards their ends
		var k := lerpf(1.0, 0.62, smoothstep(0.55, 1.0, i / float(p.size() - 1)))
		rings.append([p[i], Vector3.RIGHT * wide * 0.5 * k, up * high * 0.5 * k, far])
	for i in rings.size() - 1:
		var a: Array = rings[i]
		var b: Array = rings[i + 1]
		for q: Array in [[1, 1, -1, 1, Vector3(0, 0, 1)], [-1, 1, -1, -1, Vector3(-1, 0, 0)], [-1, -1, 1, -1, Vector3(0, 0, -1)], [1, -1, 1, 1, Vector3(1, 0, 0)]]:
			var n: Vector3 = (a[1].normalized() * q[4].x + a[2].normalized() * q[4].z)
			var v := [a[0] + a[1] * q[0] + a[2] * q[1], a[0] + a[1] * q[2] + a[2] * q[3], b[0] + b[1] * q[0] + b[2] * q[1], b[0] + b[1] * q[2] + b[2] * q[3]]
			for j: int in [0, 1, 2, 1, 3, 2]:
				st.set_normal(n)
				st.set_uv(Vector2((j % 2) * 0.07, (a[3] if j < 2 else b[3])))
				st.add_vertex(v[j])
	for e: Array in [[rings[0], -1.0], [rings[-1], 1.0]]:
		var r: Array = e[0]
		var n: Vector3 = r[1].cross(r[2]).normalized() * -e[1]
		var v := [r[0] - r[1] - r[2], r[0] + r[1] - r[2], r[0] + r[1] + r[2], r[0] - r[1] + r[2]]
		for j: int in ([0, 1, 2, 0, 2, 3] if e[1] < 0.0 else [0, 2, 1, 0, 3, 2]):
			st.set_normal(n)
			st.set_uv(Vector2(v[j].x, v[j].y))
			st.add_vertex(v[j])
	st.generate_tangents()
	return st.commit()


## Runners, posts, cross bars, a deck of slats, a bar for the heels and a rope across the horns.
static func build(root: Node3D) -> void:
	for s: float in [-1.0, 1.0]:
		var runner := [Vector2(-1.02, 0.045), Vector2(-0.5, 0.03), Vector2(0.1, 0.03), Vector2(0.58, 0.05), Vector2(0.86, 0.17), Vector2(0.98, 0.40), Vector2(0.94, 0.66), Vector2(0.80, 0.88), Vector2(0.66, 0.99)]
		Contest._part(root, bent(s * WIDE, runner, 0.055, 0.052), "plank_old", Vector3.ZERO)
		Contest._part(root, bent(s * WIDE, runner.slice(0, 5).map(func(v: Vector2) -> Vector2: return v + Vector2(0.004, -0.030)), 0.045, 0.012), "iron", Vector3.ZERO)
		Contest._part(root, bent(s * WIDE, [Vector2(-0.98, DECK - 0.045), Vector2(0.0, DECK - 0.045), Vector2(0.60, DECK - 0.045), Vector2(0.96, DECK + 0.01)], 0.045, 0.05), "plank_old", Vector3.ZERO)
		for z: float in [-0.80, -0.25, 0.32]:
			Contest._part(root, Mats.block(Vector3(0.045, DECK - 0.08, 0.06)), "beam", Vector3(s * WIDE, DECK / 2.0 - 0.02, z))
	for z: float in [-0.80, -0.25, 0.32]:
		Contest._part(root, Mats.block(Vector3(WIDE * 2.0 + 0.10, 0.05, 0.065)), "beam", Vector3(0, DECK - 0.09, z))
	for i in 6:
		Contest._part(root, Mats.block(Vector3(0.088, 0.022, 1.36)), "plank_old", Vector3((i - 2.5) * 0.104, DECK - 0.010, -0.32 + 0.012 * sin(i * 2.4)))
	# His heels stand against this one
	Contest._part(root, Contest._drum(0.022, WIDE * 2.0 + 0.08, -1.0, 14), "beam", Vector3(0, 0.15, 0.80), Vector3(0, 0, PI / 2.0))
	Contest._part(root, Contest._drum(0.010, WIDE * 2.0, -1.0, 8), "rope", Vector3(0, 0.80, 0.865), Vector3(0, 0, PI / 2.0))
	Contest._part(root, Mats.block(Vector3(0.52, 0.035, 0.42)), "wool", Vector3(0, DECK + 0.015, -0.03))


func call_to() -> void:
	pass


func mount() -> void:
	super()
	_vel = Vector3.ZERO
	# Both hands are for the horns: the axe goes on his back until he gets up
	_had = player.stowed
	player.stowed = true
	player.refresh()
	player.person.loop("sledge", 0.3)
	_hiss.play()


func leave() -> void:
	super()
	_hiss.stop()
	player.stowed = _had
	player.refresh()


func bob() -> float:
	return 0.004 * sin(_t * 31.0) * smoothstep(3.0, 14.0, _speed)


## The slope pulls, snow and air hold, and he can only help: a push at the start, his heels, and his weight to one side.
func carry(want: Vector3, _hurry: bool, dt: float) -> Vector3:
	var look := Basis(Vector3.UP, player.yaw)
	var side := want.dot(look.x)
	var fore := -want.dot(look.z)
	var land := valley.terrain
	var f := player.forward()
	var p := global_position
	var fall := (land.ground(p - f * 1.5).y - land.ground(p + f * 1.5).y) / 3.0
	# The map of the roads is coarse: four looks round him, and any part of a road carries
	var firm := 0.0
	for o: Vector2 in [Vector2(3, 3), Vector2(-3, 3), Vector2(3, -3), Vector2(-3, -3)]:
		firm += land.ways(p.x + o.x, p.z + o.y).r * 0.25
	var soft := 1.0 - smoothstep(0.0, 0.35, firm)
	var heels := fore < -0.3
	var gain := 25.0 * fall - (0.24 + soft * 2.4) - 0.0046 * _speed * _speed
	if fore > 0.3 and _speed < PUSH:
		gain = maxf(gain, 0.0) + 3.2
	if heels:
		gain -= 6.5
	_speed = maxf(_speed + gain * dt, 0.0)
	lean = lerpf(lean, side, 1.0 - exp(-6.0 * dt))
	player.facing -= lean * dt * lerpf(1.7, 0.95, smoothstep(4.0, 20.0, _speed)) * (1.35 if heels else 1.0) * smoothstep(0.2, 2.5, _speed)
	# The runners hold the track, but not at once: at speed it swings out before it follows
	_vel = _vel.lerp(player.forward() * _speed, 1.0 - exp(-lerpf(9.0, 3.6, smoothstep(5.0, 18.0, _speed)) * dt))
	_sore = maxf(_sore - dt, 0.0)
	if player.is_on_wall() and _speed > 2.0:
		if _speed > 5.0 and _sore <= 0.0:
			knocks += 1
			_sore = 1.0
			player.shake(0.5)
			Sound.play_at("break", self, -6.0, 0.8)
			Fx.snow(get_parent(), p + f * 0.9 + Vector3.UP * 0.3, 18, 1.0)
		_speed *= 0.35
		_vel *= 0.35
	# The eye comes round behind him by itself
	player.yaw = lerp_angle(player.yaw, player.facing + PI, 1.0 - exp(-3.2 * dt))
	_brakes(dt, heels, soft)
	return _vel


func _brakes(dt: float, heels: bool, soft: float) -> void:
	_spray -= dt
	var swing := absf(_vel.dot(player.forward().cross(Vector3.UP)))
	if _spray <= 0.0 and _speed > 4.0 and (heels or swing > 1.6 or soft > 0.6):
		_spray = 0.09
		Fx.kick(get_parent(), player.global_position + player.forward() * (0.75 if heels else -0.6) + player.forward().cross(Vector3.UP) * WIDE * signf(lean), player.forward())


func _physics_process(dt: float) -> void:
	_t += dt
	if not ridden:
		_hiss.volume_db = -60.0
		if player and global_position.distance_to(player.global_position) > 70.0:
			queue_free()
		return
	var was := global_position
	global_position = player.global_position
	rotation.y = player.facing
	var f := Basis(Vector3.UP, rotation.y)
	var land := valley.terrain
	var up := land.ground(global_position + f.z * 0.9).y - land.ground(global_position - f.z * 0.9).y
	var tip := land.ground(global_position + f.x * 0.45).y - land.ground(global_position - f.x * 0.45).y
	rotation.x = lerp_angle(rotation.x, -atan2(up, 1.8), 1.0 - exp(-12.0 * dt))
	rotation.z = lerp_angle(rotation.z, atan2(tip, 0.9) + lean * 0.10 * smoothstep(3.0, 12.0, _speed), 1.0 - exp(-10.0 * dt))
	_press += was.distance_to(global_position)
	if _press > 0.24:
		_press = 0.0
		for s: float in [-1.0, 1.0]:
			land.press(global_position + f.x * WIDE * s, 0.045, 0.75, f.z, 4.0)
	_hiss.volume_db = lerpf(-34.0, -9.0, smoothstep(1.0, 16.0, _speed))
	_hiss.pitch_scale = lerpf(0.7, 1.15, smoothstep(2.0, 20.0, _speed))


## His body goes with the sledge, and he puts his weight into the bend.
func tilt() -> Vector2:
	return Vector2(rotation.x, rotation.z + lean * 0.16 * smoothstep(2.0, 9.0, _speed))
