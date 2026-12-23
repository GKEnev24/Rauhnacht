class_name Life
extends Node3D
## What goes on in the valley without anyone asking: chimneys smoke, boughs drop their snow, crows feed and fly up, hares bolt, something calls in the dark.

const HOUSES := ["inn", "manor", "smithy", "house_a", "house_b", "house_c", "house_d", "farm"]

var story: Director
var player: Player
var valley: Valley
var _shapes := {}
var _crows: Array[Dictionary] = []
var _hare := {}
var _next := {"crow": 14.0, "hare": 24.0, "bough": 4.0, "call": 18.0}
var _coat := {}


func _ready() -> void:
	var scene: Node = load("res://assets/animals/animals.glb").instantiate()
	for m: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		_shapes[String(m.name)] = m.mesh
	scene.free()
	_coat = {"crow": Mats.shader("beast"), "hare": Mats.shader("beast", {"coat": Color(0.46, 0.45, 0.45), "sheen": Color.BLACK, "fur": 1.0})}
	for b: Array in valley.land.buildings:
		if b[0] in HOUSES:
			_chimney(b)


## The highest stones of a house are its chimney.
func _chimney(b: Array) -> void:
	var mesh := Mats.building_mesh(b[0])
	for i in mesh.get_surface_count():
		if mesh.surface_get_material(i).resource_name != "stone":
			continue
		var v: PackedVector3Array = mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
		var high := -INF
		for p in v:
			high = maxf(high, p.y)
		var mid := Vector3.ZERO
		var n := 0
		for p in v:
			if p.y > high - 0.05:
				mid += p
				n += 1
		var s := _plume()
		add_child(s)
		s.position = Transform3D(Basis(Vector3.UP, b[4]), Vector3(b[1], b[2], b[3])) * (mid / n) + Vector3.UP * 0.2


var _plume_mat := []


func _plume() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 26
	p.lifetime = 11.0
	p.preprocess = 11.0
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-6, -1, -8), Vector3(26, 20, 20))
	p.visibility_range_end = 220.0
	if _plume_mat.is_empty():
		var m := ParticleProcessMaterial.new()
		m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		m.emission_sphere_radius = 0.14
		m.direction = Vector3(0.1, 1, 0)
		m.spread = 7.0
		m.initial_velocity_min = 0.85
		m.initial_velocity_max = 1.15
		m.damping_min = 0.03
		m.damping_max = 0.06
		m.gravity = Vector3(0.10, 0.0, 0.035)
		m.angle_max = 360.0
		m.angular_velocity_min = -12.0
		m.angular_velocity_max = 12.0
		var c := CurveTexture.new()
		c.curve = Curve.new()
		c.curve.add_point(Vector2(0, 0.12))
		c.curve.add_point(Vector2(1, 1))
		m.scale_curve = c
		m.color_ramp = Mats.ramp([Color(0.22, 0.21, 0.21, 0.0), Color(0.24, 0.23, 0.24, 0.34), Color(0.30, 0.31, 0.34, 0.16), Color(0.32, 0.34, 0.38, 0.0)])
		var q := QuadMesh.new()
		q.size = Vector2(4.6, 4.6)
		q.material = Mats.haze()
		_plume_mat = [m, q]
	p.process_material = _plume_mat[0]
	p.draw_pass_1 = _plume_mat[1]
	return p


func _process(dt: float) -> void:
	var out := player.global_position.y > -100.0
	_fly(dt)
	_run(dt)
	if not out or story.hud.in_cinema():
		return
	var quiet: bool = story.alive_foes().is_empty()
	for k: String in _next:
		_next[k] -= dt
		if _next[k] > 0.0:
			continue
		match k:
			"bough":
				_next[k] = randf_range(5.0, 13.0)
				_shed()
			"crow":
				_next[k] = randf_range(35.0, 70.0) if quiet and _flock() else 8.0
			"hare":
				_next[k] = randf_range(45.0, 100.0) if quiet and _start_hare() else 10.0
			"call":
				_next[k] = randf_range(30.0, 75.0)
				if quiet:
					var who: String = ["owl", "owl", "wolf", "caw"][randi() % 4]
					var a := randf() * TAU
					var from := Sound.emitter(who, -4.0, 190.0, false)
					from.pitch_scale = randf_range(0.92, 1.06)
					from.finished.connect(from.queue_free)
					add_child(from)
					from.global_position = player.global_position + Vector3(sin(a) * 60.0, 12.0, cos(a) * 60.0)
					from.play()


func _near_town(p: Vector3) -> bool:
	return Vector2(p.x, p.z - 306.0).length() < 85.0


# ---- Boughs ----

## Snow slides off a branch somewhere in front of the player and comes down as dust.
func _shed() -> void:
	var eye := get_viewport().get_camera_3d()
	if eye == null:
		return
	var best := Vector3.INF
	for i in 14:
		var d := (-eye.global_basis.z * Vector3(1, 0, 1)).normalized().rotated(Vector3.UP, randf_range(-0.7, 0.7)) * randf_range(7.0, 26.0)
		var t := valley.tree_near(player.global_position + d, 5.0)
		if t != Vector3.INF:
			best = t
			break
	if best == Vector3.INF:
		return
	var a := randf() * TAU
	var at := best + Vector3(sin(a) * 1.5, randf_range(4.5, 7.5), cos(a) * 1.5)
	Fx.shed(self, at)
	var s := Sound.emitter("step_snow_%d" % (randi() % 4), -5.0, 34.0, false)
	s.pitch_scale = 0.5
	s.finished.connect(s.queue_free)
	add_child(s)
	s.global_position = best
	get_tree().create_timer(0.9, false).timeout.connect(s.play)


# ---- Crows ----

func _body(shape: String, coat: String) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = _shapes[shape]
	m.material_override = _coat[coat]
	m.layers = 2
	add_child(m)
	m.set_instance_shader_parameter("moving", 0.0)
	return m


func _flock() -> bool:
	if not _crows.is_empty():
		return false
	var c := Paths.hidden(player.global_position, 18.0, 34.0)
	if c == Vector3.INF or _near_town(c) and randf() < 0.5:
		return false
	for i in randi_range(4, 8):
		var a := randf() * TAU
		var at := valley.terrain.ground(c + Vector3(sin(a), 0, cos(a)) * randf_range(0.4, 2.6))
		if at.y < 0.1 or not Paths.open(at):
			continue
		var m := _body("crow_sit", "crow")
		m.global_position = at + Vector3.DOWN * 0.01
		m.rotation.y = randf() * TAU
		m.scale = Vector3.ONE * randf_range(1.15, 1.4)
		_crows.append({"m": m, "up": false, "t": randf() * 4.0, "wait": INF, "v": Vector3.ZERO})
	return not _crows.is_empty()


func _fly(dt: float) -> void:
	if _crows.is_empty():
		return
	var p := player.global_position
	var alarm := false
	for c in _crows:
		if not c.up and (c.m as Node3D).global_position.distance_to(p) < (11.0 if player.velocity.length() > 2.5 else 7.0):
			alarm = true
	for c: Dictionary in _crows.duplicate():
		var m: MeshInstance3D = c.m
		c.t += dt
		if not c.up:
			if alarm and c.wait == INF:
				c.wait = randf_range(0.0, 0.55)
			c.wait -= dt
			if c.wait <= 0.0:
				c.up = true
				c.t = randf() * 6.0
				m.mesh = _shapes["crow_fly"]
				var away := ((m.global_position - p) * Vector3(1, 0, 1)).normalized().rotated(Vector3.UP, randf_range(-0.8, 0.8))
				c.v = away * randf_range(3.0, 4.5) + Vector3.UP * randf_range(2.4, 3.4)
				if randf() < 0.6:
					Sound.play_at("caw", m, -4.0, randf_range(0.88, 1.15), 45.0)
				Sound.play_at("flutter", m, -8.0, randf_range(0.9, 1.2), 25.0)
			else:
				# hop, peck, look about
				var peck := maxf(sin(c.t * 5.0), 0.0) * (1.0 if fposmod(c.t * 0.31, 1.0) < 0.35 else 0.0)
				m.rotation.x = -0.75 * peck
				if fposmod(c.t, 3.1) < dt:
					m.rotation.y += randf_range(-1.2, 1.2)
			if m.global_position.distance_to(p) > 70.0:
				m.queue_free()
				_crows.erase(c)
			continue
		var fast := clampf(1.0 - (c.v as Vector3).y * 0.02, 0.7, 1.0)
		c.v = (c.v as Vector3).lerp((c.v * Vector3(1, 0, 1)).normalized().rotated(Vector3.UP, sin(c.t * 0.5) * 0.25) * 8.5 + Vector3.UP * 2.2, dt * 0.7)
		m.global_position += c.v * dt
		m.basis = Basis.looking_at((c.v as Vector3).normalized(), Vector3.UP).scaled(Vector3.ONE * m.scale.x)
		m.set_instance_shader_parameter("moving", 1.0)
		m.set_instance_shader_parameter("beat", c.t * 21.0 * fast)
		if m.global_position.distance_to(p) > 90.0:
			m.queue_free()
			_crows.erase(c)


# ---- The hare ----

func _start_hare() -> bool:
	if not _hare.is_empty():
		return false
	var at := Paths.hidden(player.global_position, 13.0, 26.0)
	if at == Vector3.INF or at.y < 0.2 or _near_town(at):
		return false
	var m := _body("hare", "hare")
	m.global_position = valley.terrain.ground(at)
	m.rotation.y = randf() * TAU
	_hare = {"m": m, "t": 0.0, "dir": Vector3.ZERO, "off": false, "hop": 0.0}
	return true


func _run(dt: float) -> void:
	if _hare.is_empty():
		return
	var m: MeshInstance3D = _hare.m
	var p := player.global_position
	var d := (m.global_position - p) * Vector3(1, 0, 1)
	_hare.t += dt
	if d.length() > 75.0:
		m.queue_free()
		_hare = {}
		return
	if not _hare.off:
		if d.length() < 12.0 or _hare.t > 9.0 and Paths.seen(m.global_position, 30.0):
			_hare.off = true
			_hare.t = 0.0
			_hare.dir = d.normalized().rotated(Vector3.UP, 0.7 if randf() < 0.5 else -0.7)
		return
	# It doubles back and forth, and goes round what is in its way
	var dir: Vector3 = _hare.dir
	var want := d.normalized().rotated(Vector3.UP, sin(_hare.t * 1.9) * 0.9)
	for turn: float in [0.0, 0.5, -0.5, 1.0, -1.0]:
		if Paths.open(m.global_position + want.rotated(Vector3.UP, turn) * 1.6):
			want = want.rotated(Vector3.UP, turn)
			break
	dir = dir.slerp(want, 1.0 - exp(-4.0 * dt)).normalized() if dir.dot(want) > -0.95 else want
	_hare.dir = dir
	var before: float = _hare.hop
	_hare.hop += dt * 2.9
	var k := fposmod(_hare.hop, 1.0)
	var to := m.global_position + dir * 8.8 * dt
	var here := valley.terrain.ground(to)
	m.global_position = here + Vector3.UP * (sin(k * PI) * 0.24 + 0.02)
	var ahead := (valley.terrain.ground(to + dir * 0.4) - here).normalized()
	m.basis = Basis.looking_at((ahead + Vector3.UP * cos(k * PI) * 0.28).normalized(), Vector3.UP)
	m.set_instance_shader_parameter("moving", 1.0)
	m.set_instance_shader_parameter("beat", _hare.hop * TAU)
	if int(before) != int(_hare.hop):
		for s: float in [-0.06, 0.06]:
			valley.terrain.press(here + dir.cross(Vector3.UP) * s, 0.055, 0.8, dir, 1.6)
		Fx.kick(self, here, dir)
