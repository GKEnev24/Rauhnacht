class_name Wreck
extends Node3D
## What is left of a thing that was broken: its boards, staves and hoops, each with a weight of its own. They lie about for as long as
## anybody is near. Nobody stumbles over them.

const MOST := 10
const GONE := 70.0
const CLAY := Color(0.50, 0.29, 0.18)

static var all: Array[Wreck] = []
static var _meshes := {}

var _age := 0.0
var _still := false


## box: the thing as it stood, about at. way: where the blow went, in metres a second.
static func of(parent: Node, kind: String, at: Transform3D, box: AABB, way: Vector3) -> void:
	var w := Wreck.new()
	w.top_level = true
	parent.add_child(w)
	w.global_transform = Transform3D(at.basis.orthonormalized(), at.origin)
	all.append(w)
	var s := box.size
	var c := box.get_center()
	var low := box.position.y
	var r := (s.x + s.z) / 4.0
	match kind:
		"cask", "bucket":
			var n := 10 if kind == "cask" else 7
			for i in n:
				var a := i * TAU / n
				w._bit(_board(Vector3(TAU * r / n * 0.94, s.y * [1.0, 0.94, 0.62][i % 3], 0.024)), "plank_old", c + Vector3(sin(a), 0, cos(a)) * r * 0.92, Vector3(0, a, 0), way)
			for y: float in [0.25, 0.75] if kind == "cask" else [0.7]:
				w._bit(_hoop(r), "black_steel", Vector3(c.x, low + s.y * y, c.z), Vector3.ZERO, way * 0.6)
			for x: float in [-0.5, 0.5]:
				w._bit(_board(Vector3(r * 0.8, 0.024, r * 1.5)), "plank_old", Vector3(c.x + x * r * 0.85, low + 0.05, c.z), Vector3.ZERO, way * 0.4)
		"crate":
			for k in 4:
				var a := k * PI / 2.0
				var wide := s.x if k % 2 == 0 else s.z
				var out := (s.z if k % 2 == 0 else s.x) / 2.0
				for j in 3:
					w._bit(_board(Vector3(wide * [0.98, 0.60, 0.98][(j + k) % 3], s.y * 0.29, 0.022)), "plank_old", Vector3(c.x, low + s.y * (0.17 + 0.33 * j), c.z) + Vector3(sin(a), 0, cos(a)) * out * 0.95, Vector3(0, a, 0), way)
			for j in 3:
				w._bit(_board(Vector3(s.x * 0.30, 0.022, s.z * 0.95)), "plank_old", Vector3(c.x + (j - 1) * s.x * 0.32, low + s.y * 0.92, c.z), Vector3.ZERO, way)
		"seat":
			for k in 4:
				w._bit(_board(Vector3(0.045, s.y * 0.48, 0.045)), "beam", c + Vector3([-0.4, 0.4, 0.4, -0.4][k] * s.x, -s.y * 0.2, [-0.4, -0.4, 0.4, 0.4][k] * s.z), Vector3.ZERO, way)
			for x: float in [-0.25, 0.25]:
				w._bit(_board(Vector3(s.x * 0.48, 0.03, s.z * 0.95)), "plank_old", c + Vector3(x * s.x, 0.05, 0), Vector3.ZERO, way)
			w._bit(_board(Vector3(s.x * 0.8, 0.10, 0.025)), "plank_old", Vector3(c.x, low + s.y * 0.85, c.z), Vector3.ZERO, way)
		"wicker":
			for i in 12:
				var a := i * TAU / 12.0
				w._bit(_board(Vector3(0.012, s.y * (0.7 + 0.1 * (i % 4)), 0.012)), "beam", c + Vector3(sin(a), 0, cos(a)) * r * 0.9, Vector3(0.4, a, 0.3), way)
		"jug":
			for i in 8:
				var a := i * TAU / 8.0
				w._bit(Fx._shard(i % 4), "clay", c + Vector3(sin(a) * r * 0.7, (i % 3 - 1) * s.y * 0.25, cos(a) * r * 0.7), Vector3(0, a, i), way, Vector3(0.4, 0.42, 0.12) * s.y)
		"stave":
			for y: float in [-0.25, 0.25]:
				w._bit(_board(Vector3(maxf(s.x, 0.03), maxf(s.y, 0.03), maxf(s.z, 0.03)) * Vector3(1.0 if s.x < s.z else 0.5, 1.0, 0.5 if s.x < s.z else 1.0)), "plank_old", c + (Vector3(0, 0, y * s.z * 2.0) if s.x < s.z else Vector3(y * s.x * 2.0, 0, 0)), Vector3.ZERO, way)
		"fence":
			for x: float in [-0.46, 0.0, 0.46]:
				w._bit(_board(Vector3(0.12, 1.15, 0.12)), "beam", Vector3(c.x + x * s.x, 0.58, c.z), Vector3.ZERO, way * 0.5)
			for y: float in [0.50, 0.86]:
				for x: float in [-0.36, -0.10, 0.15, 0.38]:
					w._bit(_board(Vector3(s.x * 0.24, 0.15, 0.03)), "plank_old", Vector3(c.x + x * s.x, y, c.z), Vector3(0, 0, 0.1 * signf(x)), way)
		"spikes":
			for i in 8:
				w._bit(_board(Vector3(0.09, 1.7, 0.09)), "bark", Vector3(c.x + (i - 3.5) * s.x * 0.12, 0.65, c.z), Vector3(0.7 if i % 2 else -0.7, 0, 0), way * 0.7)
	while all.size() > MOST:
		all[0]._leave()


static func _board(size: Vector3) -> Mesh:
	var key := size.snapped(Vector3.ONE * 0.01)
	if not _meshes.has(key):
		_meshes[key] = Mats.block(size)
	return _meshes[key]


static func _hoop(r: float) -> Mesh:
	var key := "hoop%.2f" % r
	if not _meshes.has(key):
		var t := TorusMesh.new()
		t.inner_radius = r * 0.97
		t.outer_radius = r * 1.01
		t.rings = 24
		t.ring_segments = 6
		_meshes[key] = t
	return _meshes[key]


func _bit(mesh: Mesh, stuff: String, at: Vector3, turn: Vector3, way: Vector3, size := Vector3.ONE) -> void:
	var b := RigidBody3D.new()
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.scale = size
	if stuff == "clay":
		if not _meshes.has("clay"):
			_meshes["clay"] = StandardMaterial3D.new()
			_meshes["clay"].albedo_color = CLAY
			_meshes["clay"].roughness = 0.7
		m.material_override = _meshes["clay"]
	else:
		m.material_override = Mats.surface(stuff, 0.1)
	m.visibility_range_end = GONE
	b.add_child(m)
	var s := CollisionShape3D.new()
	s.shape = BoxShape3D.new()
	s.shape.size = (mesh.get_aabb().size * size).max(Vector3.ONE * 0.03)
	s.position = mesh.get_aabb().get_center() * size
	b.add_child(s)
	b.mass = 1.0
	# They meet the ground and the walls, but neither one another nor anybody's feet
	b.collision_layer = 0
	b.collision_mask = 1
	b.angular_damp = 1.2
	b.linear_damp = 0.2
	b.continuous_cd = true
	b.position = at
	b.rotation = turn
	add_child(b)
	var out := (global_basis * at * Vector3(1, 0, 1)).normalized()
	b.linear_velocity = way * randf_range(0.5, 1.1) + out * randf_range(0.6, 1.6) + Vector3.UP * randf_range(0.8, 2.6)
	b.angular_velocity = Vector3(randf_range(-7, 7), randf_range(-5, 5), randf_range(-7, 7))


func _exit_tree() -> void:
	all.erase(self)


func _physics_process(dt: float) -> void:
	_age += dt
	if not _still and _age > 7.0:
		_still = true
		for b: Node in get_children():
			if b.linear_velocity.length() > 1.0:
				b.queue_free()
			else:
				b.freeze = true
	if _still:
		var cam := get_viewport().get_camera_3d()
		if cam and cam.global_position.distance_to(global_position) > GONE:
			_leave()


## The oldest go into the snow when there are too many.
func _leave() -> void:
	all.erase(self)
	set_physics_process(false)
	for b: RigidBody3D in get_children():
		b.freeze = true
	var t := create_tween()
	t.tween_property(self, "global_position:y", global_position.y - 0.9, 3.0)
	t.tween_callback(queue_free)
