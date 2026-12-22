class_name Valley
extends Node3D
## Kaltental: ground, forest, rocks, the lake, and everything people have built.

const CHUNK := 64.0
const ROCKS: Array = [["boulder_01", -1, 0.9], ["rock_moss_set_01", 0, 0.9], ["namaqualand_boulder_04", -1, 0.9], ["rock_moss_set_02", 2, 0.9], ["rock_face_02", -1, 0.8], ["rock_face_01", -1, 0.8], ["namaqualand_cliff_02", -1, 0.7], ["mountainside", -1, 0.7]]
const LIT := {"house_a": 1, "house_b": 1, "house_c": 1, "house_d": 1, "inn": 2, "manor": 2, "smithy": 1, "church": 1}

var terrain := Terrain.new()
var land: Dictionary
var ice: MeshInstance3D
var _lod := []


func _ready() -> void:
	land = JSON.parse_string(FileAccess.get_file_as_string("res://assets/land/land.json"))
	add_child(terrain)
	_lake()
	_forest()
	_rocks()
	add_child(Cover.new(terrain, land.buildings))
	for b: Array in land.buildings:
		_building(b)
	for p: Array in land.props:
		_prop(p)
	for c: Array in land.camps:
		Fire.make(self, Vector3(c[1], c[2], c[3]), 1.3, 5.5, 20.0, true, true)
		place("stone_fire_pit", Vector3(c[1], c[2] - 0.05, c[3]))
	Fire.make(self, terrain.ground(Vector3(0, 0, 306)) + Vector3.UP * 0.2, 1.1, 6.0, 24.0, true, true)
	for i in land.lamps.size():
		_torch(Vector3(land.lamps[i][0], land.lamps[i][1], land.lamps[i][2]))


## A stake with a burning head: they line the village streets and mark the old roads.
func _torch(at: Vector3) -> void:
	Valley.torch(self, at, 2.2, 0.42, 3.2, 13.0)


## Every flame that is not on the ground stands on something: a stake, driven in where at is, with the fire at its head.
static func torch(parent: Node, at: Vector3, high: float, size := 0.3, energy := 2.8, reach := 12.0, shadow := false, color := Color("ff9a4a")) -> void:
	var m := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.05
	c.bottom_radius = 0.07
	c.height = high + 0.35
	c.radial_segments = 8
	m.mesh = c
	m.material_override = Mats.surface("bark", 0.0 if at.y < -50.0 else 0.4)
	m.position = at + Vector3.UP * (high - c.height / 2.0)
	m.rotation = Vector3(randf_range(-0.05, 0.05), 0, randf_range(-0.05, 0.05))
	parent.add_child(m)
	# The head: rags and pitch in an iron ring
	var h := MeshInstance3D.new()
	var k := CylinderMesh.new()
	k.top_radius = 0.10
	k.bottom_radius = 0.055
	k.height = 0.22
	k.radial_segments = 10
	h.mesh = k
	h.material_override = Mats.surface("charred", 0.0)
	h.position.y = c.height / 2.0
	m.add_child(h)
	Fire.make(m, Vector3.UP * (c.height / 2.0 + 0.04), size, energy, reach, shadow, false, color)


func _lake() -> void:
	ice = MeshInstance3D.new()
	var p := PlaneMesh.new()
	p.size = Vector2(440, 440)
	p.subdivide_depth = 8
	p.subdivide_width = 8
	ice.mesh = p
	ice.position = Vector3(330, 0.02, 20)
	ice.material_override = Mats.shader("ice", {"albedo_tex": Mats.tex("ice"), "normal_tex": Mats.tex("ice", "n"), "snow_n": Mats.tex("snow", "n")})
	add_child(ice)
	var b := StaticBody3D.new()
	b.collision_mask = 0
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(440, 1, 440)
	c.shape = s
	c.position.y = -0.52
	b.add_child(c)
	b.set_meta("ice", true)
	ice.add_child(b)


func _multimesh(mesh: Mesh, xf: Array, mats: Array, near: float, far: float, shadow := GeometryInstance3D.SHADOW_CASTING_SETTING_ON) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xf.size()
	var c := Vector3.ZERO
	for t: Transform3D in xf:
		c += t.origin
	c /= xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, Transform3D(xf[i].basis, xf[i].origin - c))
	var m := MultiMeshInstance3D.new()
	m.multimesh = mm
	m.position = c
	m.visibility_range_begin = near
	m.visibility_range_end = far
	m.cast_shadow = shadow
	if mats.size() == 1:
		m.material_override = mats[0]
	add_child(m)


func _forest() -> void:
	var scene: Node = load("res://assets/trees/trees.glb").instantiate()
	var meshes := {}
	var bough := Mats.shader("tree", {"albedo_tex": load("res://assets/trees/bough_c.png"), "normal_tex": load("res://assets/trees/bough_n.jpg")})
	var far_mat := Mats.shader("tree", {"albedo_tex": load("res://assets/trees/far_c.png"), "normal_tex": load("res://assets/trees/far_n.jpg"), "sway": 0.0, "cut": 0.40, "snow": 0.9, "boost": 0.12, "picture": 1.0})
	for m: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		for i in m.mesh.get_surface_count():
			var n: String = m.mesh.surface_get_material(i).resource_name
			m.mesh.surface_set_material(i, bough if n == "bough" else (far_mat if n == "far" else Mats.surface("bark", 0.6)))
		meshes[String(m.name)] = m.mesh
	scene.free()
	var d := FileAccess.get_file_as_bytes("res://assets/land/trees.bin").to_float32_array()
	var near := {}
	var far := {}
	var bodies := {}
	for i in range(0, d.size(), 6):
		var at := Vector3(d[i], d[i + 1], d[i + 2])
		var k: String = ["fir_a", "fir_b", "fir_c", "fir_d"][int(d[i + 5])]
		var t := Transform3D(Basis(Vector3.UP, d[i + 3]).scaled(Vector3.ONE * d[i + 4]), at)
		var c := Vector2i(floori(at.x / CHUNK), floori(at.z / CHUNK))
		near.get_or_add([c, k], []).append(t)
		far.get_or_add([Vector2i(floori(at.x / 128.0), floori(at.z / 128.0)), k], []).append(t)
		if k != "fir_d":
			bodies.get_or_add(c, []).append([at, {"fir_a": 0.30, "fir_b": 0.36, "fir_c": 0.22}[k] * d[i + 4]])
	# The middle version throws the shadow for the near one too: the difference cannot be seen on the ground
	var none := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shade := Mats.shader("tree_shadow", {"albedo_tex": load("res://assets/trees/bough_c.png")})
	var shades := {}
	for k: String in ["fir_a", "fir_b", "fir_c", "fir_d"]:
		var src: Mesh = meshes[k + "_mid"]
		var m := ArrayMesh.new()
		for i in src.get_surface_count():
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, src.surface_get_arrays(i))
			m.surface_set_material(i, shade if src.surface_get_material(i) == bough else src.surface_get_material(i))
		shades[k] = m
	for key: Array in near:
		_multimesh(meshes[key[1]], near[key], [], 0.0, 70.0, none)
		_multimesh(meshes[key[1] + "_mid"], near[key], [], 70.0, 230.0, none)
		_multimesh(shades[key[1]], near[key], [], 0.0, 110.0, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
	for key: Array in far:
		_multimesh(meshes[key[1] + "_far"], far[key], [], 230.0, 0.0, none)
	for c: Vector2i in bodies:
		var body := StaticBody3D.new()
		body.collision_mask = 0
		for b: Array in bodies[c]:
			var s := CylinderShape3D.new()
			s.radius = b[1]
			s.height = 5.0
			var o := body.create_shape_owner(body)
			body.shape_owner_add_shape(o, s)
			body.shape_owner_set_transform(o, Transform3D(Basis.IDENTITY, b[0] + Vector3.UP * 2.0))
		add_child(body)


func _first_mesh(n: Node) -> MeshInstance3D:
	return n.find_children("*", "MeshInstance3D", true, false)[0]


func _rocks() -> void:
	var d := FileAccess.get_file_as_bytes("res://assets/land/rocks.bin").to_float32_array()
	var groups := {}
	for i in range(0, d.size(), 6):
		var k := int(d[i + 5])
		var t := Transform3D(Basis(Vector3.UP, d[i + 3]).scaled(Vector3.ONE * d[i + 4]), Vector3(d[i], d[i + 1], d[i + 2]))
		groups.get_or_add([Vector2i(floori(d[i] / 128.0), floori(d[i + 2] / 128.0)), k], []).append(t)
	var src := []
	for r: Array in ROCKS:
		var node := Mats.prop(r[0], r[2], r[1])
		var m := _first_mesh(node)
		var hull: Shape3D = m.mesh.create_convex_shape(true, true) if src.size() < 4 else m.mesh.create_trimesh_shape()
		src.append([m.mesh, m.get_surface_override_material(0), m.transform.basis, hull])
		node.free()
	for key: Array in groups:
		var s: Array = src[key[1]]
		var box: AABB = s[0].get_aabb()
		var xf: Array = groups[key].map(func(t: Transform3D) -> Transform3D:
			var u := t * Transform3D(s[2], Vector3.ZERO)
			return u.translated(Vector3.DOWN * _gap(u, box)))
		_multimesh(s[0], xf, [s[1]], 0.0, 160.0 if key[1] < 4 else 700.0)
		var body := StaticBody3D.new()
		body.collision_mask = 0
		add_child(body)
		for t: Transform3D in xf:
			var c := CollisionShape3D.new()
			c.shape = s[3]
			c.transform = t
			body.add_child(c)


## How far the underside of a thing hangs over the lowest ground beneath it.
func _gap(t: Transform3D, box: AABB) -> float:
	var low := INF
	for x: float in [0.08, 0.5, 0.92]:
		for z: float in [0.08, 0.5, 0.92]:
			var p := t * (box.position + box.size * Vector3(x, 0.0, z))
			low = minf(low, terrain.height(p.x, p.z) - p.y)
	return clampf(0.03 - low, 0.0, box.size.y * t.basis.get_scale().y * 0.45)


func _building(b: Array) -> void:
	var m := Mats.building(b[0])
	m.position = Vector3(b[1], b[2], b[3])
	m.rotation.y = b[4]
	add_child(m)
	m.position.y -= _gap(m.transform, m.mesh.get_aabb())
	Mats.solid(m)
	if b[0] in ["fence", "stone_wall", "palisade", "spikes", "grave", "woodpile", "tent", "cage", "effigy"]:
		m.visibility_range_end = 260.0
	if LIT.has(b[0]):
		for i: int in LIT[b[0]]:
			var l := OmniLight3D.new()
			l.light_color = Color("ff9d50")
			l.light_energy = 2.0
			l.omni_range = 9.0
			l.position = m.transform * Vector3(-2.2 + i * 4.4, 2.6, 5.4 if b[0] != "church" else 11.5)
			l.distance_fade_enabled = true
			l.distance_fade_begin = 90.0
			l.distance_fade_length = 30.0
			add_child(l)


func _prop(p: Array) -> void:
	place(p[0], Vector3(p[1], p[2], p[3]), p[4], p[5], int(p[6]))


func place(name: String, at: Vector3, rot := 0.0, size := 1.0, child := -1, snow := 0.8, body := true) -> Node3D:
	var n := Mats.prop(name, snow, child)
	n.position = at
	n.rotation.y = rot
	n.scale = Vector3.ONE * size
	add_child(n)
	if at.y > -100.0:
		var drop := 0.0
		for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			var hung := at.y - terrain.height(at.x, at.z) > 0.4
			drop = maxf(drop, 0.0 if hung else _gap(m.global_transform, m.mesh.get_aabb()))
		n.position.y -= drop
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		if name != "modular_fort_01":
			m.visibility_range_end = 180.0
		if body:
			Mats.solid(m)
	return n


func site(name: String) -> Vector3:
	var s: Array = land.sites[name]
	return Vector3(s[0], terrain.height(s[0], s[1]), s[1])
