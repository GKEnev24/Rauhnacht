class_name Valley
extends Node3D
## Kaltental: ground, forest, rocks, the lake, and everything people have built.

const CHUNK := 64.0
const ROCKS: Array = [["boulder_01", -1, 0.9], ["rock_moss_set_01", 0, 0.9], ["namaqualand_boulder_04", -1, 0.9], ["rock_moss_set_02", 2, 0.9], ["namaqualand_boulder_04", -1, 0.8, 1.5], ["boulder_01", -1, 0.8, 2.2], ["namaqualand_boulder_04", -1, 0.7, 4.0], ["boulder_01", -1, 0.7, 5.0],
	["tree_stump_01", -1, 0.8], ["tree_stump_02", -1, 0.8], ["dead_tree_trunk", -1, 0.7], ["dry_branches_medium_01", 1, 0.6]]
## From here to LITTER they are great rocks on the slopes: closed boulders at a multiple of their size, never the scanned sheets of a cliff, which show
## that there is nothing behind them.
const CRAG := 4
## From here on the ROCKS are wood; the last of them is too thin to stop anybody.
const LITTER := 8
const LIT := {"house_a": 1, "house_b": 1, "house_c": 1, "house_d": 1, "inn": 2, "manor": 2, "smithy": 1, "church": 1}

## How thick the stem is to whoever walks into it.
const TRUNK := {"fir_a": 0.32, "fir_b": 0.36, "fir_c": 0.22, "oak": 0.34, "beech": 0.32, "birch": 0.18}

var terrain := Terrain.new()
var land: Dictionary
var ice: MeshInstance3D
var forest := Forest.new()
var wide: Wide
var _stones := []


func _ready() -> void:
	land = JSON.parse_string(FileAccess.get_file_as_string("res://assets/land/land.json"))
	add_child(terrain)
	wide = Wide.new(self)
	for l: Array in wide.plan.lakes:
		terrain.lakes.append(l)
	# The places outside have their bells, too
	for p: Array in wide.plan.places:
		land.shrines.append([p[0], p[7][0], terrain.height(p[7][0], p[7][1]), p[7][1]])
		land.buildings.append(["shrine", p[7][0], terrain.height(p[7][0], p[7][1]), p[7][1], 0.0])
	Waysides.bells = land.shrines
	ice = freeze(Vector3(330, 0.02, 20), Vector2(440, 440))
	_forest()
	_rocks()
	var houses: Array = land.buildings.duplicate()
	for s: Array in wide.sites:
		for b: Array in s[6]:
			if Town.HOUSES.has(b[0]) or b[0] in ["church", "smithy"]:
				houses.append([b[0], b[1], 0.0, b[2], b[3]])
	add_child(Cover.new(terrain, houses))
	for b: Array in land.buildings:
		build(b)
	for p: Array in land.props:
		_prop(p)
	for c: Array in land.camps:
		Fire.make(self, Vector3(c[1], c[2], c[3]), 1.3, 5.5, 20.0, true, true)
		place("stone_fire_pit", Vector3(c[1], c[2] - 0.05, c[3]))
	Fire.make(self, terrain.ground(Vector3(0, 0, 306)) + Vector3.UP * 0.2, 1.1, 6.0, 24.0, true, true)
	add_child(wide)
	for i in land.lamps.size():
		_torch(Vector3(land.lamps[i][0], land.lamps[i][1], land.lamps[i][2]))


## Matthias's house: one room with stove, table and bench, and Liesl's bed behind the partition. The floor is at HOME.
const HOME := Vector3(40.0, 15.5, 600.0)


## Where he splits his wood: he stands at (41.6, 586.5) and the edge comes down here.
const BLOCK := Vector2(42.5, 587.32)


func _home() -> void:
	_rooms_near = Node3D.new()
	add_child(_rooms_near)
	var block := terrain.ground(Vector3(BLOCK.x, 0, BLOCK.y))
	for q: Array in [[Contest._drum(0.31, 0.36, 0.30, 20), "bark", 0.08, Vector3.ZERO, 0.3], [Contest._drum(0.295, 0.366, 0.285, 20), "cutwood", 0.08, Vector3.ZERO, 0.0],
			[Contest._drum(0.085, 0.50, 0.08, 14), "bark", 0.345, Vector3(PI / 2.0, -0.671, 0), 0.1], [Contest._drum(0.077, 0.506, 0.073, 14), "cutwood", 0.345, Vector3(PI / 2.0, -0.671, 0), 0.0]]:
		Contest._part(self, q[0], q[1], block + Vector3.UP * q[2], q[3], q[4])
	var body := StaticBody3D.new()
	body.collision_mask = 0
	var round_ := CollisionShape3D.new()
	round_.shape = CylinderShape3D.new()
	round_.shape.radius = 0.31
	round_.shape.height = 0.8
	round_.position = block
	body.add_child(round_)
	add_child(body)
	for q: Array in [["GothicCommode_01", -4.0, 0.3, PI / 2, 0.85], ["spinning_wheel_01", -3.4, -2.5, 0.8, 1.0],
			["scandinavian_masonry_heater", 1.7, 2.75, 0.0, 1.0], ["wicker_basket_01", 2.7, 2.6, 0.4, 1.0], ["wooden_bookshelf_worn", -0.82, 2.45, PI / 2, 0.95],
			["WoodenTable_01", 2.95, -0.4, PI / 2, 1.36], ["painted_wooden_bench", 4.0, -0.4, -PI / 2, 1.05], ["wooden_stool_01", 2.2, -0.9, 0.5, 1.0], ["wooden_stool_01", 2.25, 0.35, 2.1, 1.0],
			["wooden_bucket_01", 1.3, -3.0, 0.7, 1.0], ["wine_barrel_01", 3.9, -2.9, 0.2, 0.9]]:
		place(q[0], HOME + Vector3(q[1], 0, q[2]), q[3], q[4], -1, 0.0, true, _rooms_near)
	for q: Array in [["wooden_bowl_01", 3.0, -0.85, 1.0], ["wooden_bowl_01", 3.05, 0.15, 1.0], ["jug_01", 3.35, 0.35, 1.0], ["carved_wooden_plate", 3.2, -0.75, 1.0], ["wooden_candlestick", 2.95, -0.25, 1.0]]:
		_put_on(q[0], HOME + Vector3(q[1], 0, q[2]), q[3])
	_put_on("brass_pot_01", HOME + Vector3(-4.0, 0, 0.1), 0.9)
	_put_on("wooden_candlestick", HOME + Vector3(-4.0, 0, 0.6), 1.0)
	for q: Array in [["wooden_cutting_board", 2.75, 0.30, 1.0], ["yellow_onion", 2.70, 0.30, 0.9], ["food_apple_01", 3.05, 0.15, 0.8], ["wooden_spoon", 3.25, -0.45, 1.0], ["brass_pan_01", -4.0, -0.25, 0.9], ["book_encyclopedia_set_01", -4.05, 0.32, 0.6]]:
		_put_on(q[0], HOME + Vector3(q[1], 0, q[2]), q[3])
	var broom := place("wooden_broom", HOME + Vector3(0.95, 0.15, -2.98), 0.0, 1.0, -1, 0.0, false, _rooms_near)
	broom.rotation.x = -0.09
	bed(_rooms_near, HOME + Vector3(-2.6, 0, 2.2), PI)
	var hide := Mats.building("hide", 0.0)
	hide.position = HOME + Vector3(1.6, 0, 1.2)
	hide.rotation.y = 0.2
	_rooms_near.add_child(hide)
	for q: Array in [["wooden_bowl_01", 1.25, 2.15], ["jug_01", 1.25, 2.72], ["wooden_bowl_01", 0.85, 2.7], ["wicker_basket_01", 2.6, 2.45]]:
		_put_on(q[0], HOME + Vector3(-0.80, 0, q[2]), 0.55 if q[0] == "wicker_basket_01" else 0.9, q[1])
	# The glow of the stove's open door
	var stove := OmniLight3D.new()
	stove.light_color = Color("ff8a3c")
	stove.light_energy = 2.6
	stove.omni_range = 7.5
	stove.light_size = 0.25
	stove.light_specular = 0.0
	stove.shadow_enabled = true
	stove.distance_fade_enabled = true
	stove.distance_fade_begin = 40.0
	stove.position = HOME + Vector3(1.6, 0.75, 1.75)
	_rooms_near.add_child(stove)
	# Under the roof the light of the sky does not count, only that of the fire
	var air := ReflectionProbe.new()
	air.size = Vector3(8.7, 2.9, 6.7)
	air.position = HOME + Vector3(0, 1.4, 0)
	air.interior = true
	air.box_projection = true
	air.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	air.ambient_color = Color(0.30, 0.20, 0.13)
	air.ambient_color_energy = 1.0
	_rooms_near.add_child(air)
	_rooms_near.add_child(Deeds.new())
	_rooms_near.add_child(Yule.new())
	_rooms_near.add_child(Smudge.new())
	_tops.clear()


## What stands inside the house: brought in from the disk, in the background, when somebody comes near, and thrown out when they are far.
var _rooms_near: Node3D
const FURNITURE: Array[String] = ["GothicCommode_01", "spinning_wheel_01", "scandinavian_masonry_heater", "wicker_basket_01", "wooden_bookshelf_worn", "WoodenTable_01", "painted_wooden_bench", "wooden_stool_01",
	"wooden_bowl_01", "jug_01", "carved_wooden_plate", "wooden_candlestick", "brass_pot_01", "wooden_broom", "book_encyclopedia_set_01", "wooden_cutting_board", "food_apple_01", "yellow_onion", "wooden_spoon", "brass_pan_01", "brass_goblets"]


func _process(_dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	Loose.tend(cam.global_position)
	var d := cam.global_position.distance_to(HOME)
	if _rooms_near:
		if d > 170.0:
			_rooms_near.queue_free()
			_rooms_near = null
			Mats.forget(FURNITURE)
	elif d < 50.0:
		_home()
	elif d < 130.0:
		if Mats.expect(FURNITURE):
			_home()


var _tops := {}


## Sets something down on whatever furniture stands at that place, no higher than above; a candle with its flame.
func _put_on(name: String, at: Vector3, size: float, above := 2.6, root: Node3D = _rooms_near, lying := false) -> void:
	var top := at.y
	for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if m.global_position.distance_squared_to(at) > 9.0:
			continue
		var box := (m.global_transform * m.mesh.get_aabb()).grow(0.01)
		if not box.has_point(Vector3(at.x, box.get_center().y, at.z)):
			continue
		if not _tops.has(m.mesh):
			_tops[m.mesh] = m.mesh.generate_triangle_mesh()
		var back := m.global_transform.affine_inverse()
		var hit: Dictionary = _tops[m.mesh].intersect_ray(back * (at + Vector3.UP * above), (back.basis * Vector3.DOWN).normalized())
		if not hit.is_empty():
			top = maxf(top, (m.global_transform * (hit.position as Vector3)).y)
	var n := place(name, Vector3(at.x, top, at.z), at.x * 7.0, size, -1, 0.0, false, root)
	if lying:
		lay_down(n, top)
	if name == "wooden_candlestick":
		Fire.make(root, Vector3(at.x, top + 0.215 * size, at.z), 0.07, 0.9, 5.0)


## Lays a thing on its flat side, with its middle where it stood and its lowest point at that height.
static func lay_down(n: Node3D, height: float) -> void:
	var m: MeshInstance3D = n.find_children("*", "MeshInstance3D", true, false)[0]
	var box := (n.global_transform.affine_inverse() * m.global_transform * m.mesh.get_aabb()).size
	if box.y > minf(box.x, box.z):
		n.basis = n.basis * Basis(Vector3.BACK if box.x < box.z else Vector3.RIGHT, PI / 2)
	var now := m.global_transform * m.mesh.get_aabb()
	var c := now.get_center()
	n.global_position += Vector3(n.global_position.x - c.x, height - now.position.y, n.global_position.z - c.z)


## A stake with a burning head: they line the village streets and mark the old roads.
func _torch(at: Vector3) -> void:
	Valley.torch(self, at, 2.2, 0.42, 3.2, 13.0)


## Every flame that is not on the ground stands on something: a stake, driven in where at is, with the fire at its head.
static func torch(parent: Node, at: Vector3, high: float, size := 0.3, energy := 2.8, reach := 12.0, shadow := false, color := Color("ff9a4a")) -> void:
	var post := Mats.weapon("torch_post")
	post.position = at + Vector3.DOWN * 0.08
	post.rotation = Vector3(randf_range(-0.04, 0.04), randf() * TAU, randf_range(-0.04, 0.04))
	parent.add_child(post)
	var stem := high - 0.12
	post.scale = Vector3(1.0, stem, 1.0)
	var head := Mats.weapon("torch_head")
	parent.add_child(head)
	if Fire.strange(color):
		for i in head.mesh.get_surface_count():
			if head.mesh.surface_get_material(i).resource_name == "coals":
				head.set_surface_override_material(i, Mats.surface("coals_cold"))
	head.position = post.transform * Vector3.UP + Vector3.UP * 0.10
	head.rotation = post.rotation
	Fire.make(head, Vector3.UP * 0.07, size, energy, reach, shadow, true, color)


## Water that has frozen over, level at that height.
func freeze(at: Vector3, size: Vector2) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var p := PlaneMesh.new()
	p.size = size
	p.subdivide_depth = 8
	p.subdivide_width = 8
	m.mesh = p
	m.position = at
	m.add_to_group("ice")
	m.material_override = Mats.shader("ice", Terrain.land.merged({"albedo_tex": Mats.tex("ice"), "normal_tex": Mats.tex("ice", "n"), "snow_n": Mats.tex("snow", "n")}))
	add_child(m)
	var b := StaticBody3D.new()
	b.collision_mask = 0
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(size.x, 1, size.y)
	c.shape = s
	c.position.y = -0.52
	b.add_child(c)
	b.set_meta("ice", true)
	m.add_child(b)
	return m


func _multimesh(mesh: Mesh, xf: Array, mats: Array, near: float, far: float, parent: Node3D = self) -> void:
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
	if mats.size() == 1:
		m.material_override = mats[0]
	parent.add_child(m)


func _forest() -> void:
	# Bare oak, beech and birch stand in groves among the spruce; hazel fills their edges
	var grove := FastNoiseLite.new()
	grove.seed = 11
	grove.frequency = 0.0055
	var d := FileAccess.get_file_as_bytes("res://assets/land/trees.bin").to_float32_array()
	var stand := {}
	var bodies := {}
	for i in range(0, d.size(), 6):
		var at := Vector3(d[i], d[i + 1], d[i + 2])
		var k: String = ["fir_a", "fir_b", "fir_c", "fir_d"][int(d[i + 5])]
		var r := fposmod(sin(at.x * 12.9898 + at.z * 78.233) * 43758.5453, 1.0)
		var leafy := grove.get_noise_2d(at.x, at.z) * 2.0 - maxf(at.y - 60.0, 0.0) * 0.012
		if leafy > 0.10 + r * 0.35:
			var q := fposmod(r * 7.0, 1.0)
			if k == "fir_d":
				k = "hazel"
			elif k == "fir_c":
				k = "hazel" if q < 0.55 else "birch"
			else:
				k = "beech" if q < 0.45 else ("oak" if q < 0.72 else "birch")
		var t := Transform3D(Basis(Vector3.UP, d[i + 3]).scaled(Vector3.ONE * d[i + 4]), at)
		var c := Vector2i(floori(at.x / CHUNK), floori(at.z / CHUNK))
		stand.get_or_add(k, []).append(t)
		if TRUNK.has(k):
			bodies.get_or_add(c, []).append([at, TRUNK[k] * d[i + 4]])
		# What fell or was felled, a step away from some of them
		var luck := fposmod(r * 91.0, 1.0)
		if luck < 0.16:
			var out := at + Vector3(sin(r * 40.0), 0, cos(r * 40.0)) * 2.4
			var piece := litter(luck / 0.16)
			if terrain.ways(out.x, out.z).r < 0.05 and lies(out.x, out.z, piece):
				_litter.append([piece, Transform3D(Basis(Vector3.UP, r * TAU * 3.0).scaled(Vector3.ONE * (0.85 + 0.4 * r)), terrain.ground(out))])
	add_child(forest)
	forest.plant(stand)
	trunks = bodies
	for c: Vector2i in bodies:
		add_child(stems(bodies[c]))


var _litter := []


## Which piece of wood lies there, by luck from 0 to 1: mostly branches, few upturned roots.
static func litter(luck: float) -> int:
	return LITTER + (3 if luck < 0.55 else (0 if luck < 0.74 else (1 if luck < 0.93 else 2)))


## Whether the ground is level enough there: a slope would swallow half a stump. Called from other threads, too.
func lies(x: float, z: float, piece: int) -> bool:
	var fall := Vector2(terrain.height(x + 1.0, z) - terrain.height(x - 1.0, z), terrain.height(x, z + 1.0) - terrain.height(x, z - 1.0)).length() / 2.0
	return fall < (0.45 if piece == LITTER + 3 else 0.20)


## A body of trunks: [place, radius] each.
static func stems(all: Array) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_mask = 0
	for b: Array in all:
		var s := CylinderShape3D.new()
		s.radius = b[1]
		s.height = 5.0
		var o := body.create_shape_owner(body)
		body.shape_owner_add_shape(o, s)
		body.shape_owner_set_transform(o, Transform3D(Basis.IDENTITY, b[0] + Vector3.UP * 2.0))
	return body


## Trunks by square of CHUNK metres: [place, radius].
var trunks := {}


## The tree that stands closest to a point, or INF.
func tree_near(p: Vector3, within: float) -> Vector3:
	var best := Vector3.INF
	for b: Array in trunks.get(Vector2i(floori(p.x / CHUNK), floori(p.z / CHUNK)), []):
		var l := Vector2(b[0].x - p.x, b[0].z - p.z).length()
		if l < within:
			within = l
			best = b[0]
	return best


## A wooden bed, and what lies on it if somebody sleeps there.
func bed(parent: Node3D, at: Vector3, rot: float, size := 1.0, made := true) -> void:
	for part: String in ["bed", "bedding"] if made else ["bed"]:
		var m := Mats.building(part, 0.0)
		m.position = at + Vector3.UP * (0.42 * size if part == "bedding" else 0.0)
		m.rotation.y = rot
		m.scale = Vector3.ONE * size
		parent.add_child(m)
		if part == "bed":
			Mats.solid(m)


func _first_mesh(n: Node) -> MeshInstance3D:
	return n.find_children("*", "MeshInstance3D", true, false)[0]


func _rocks() -> void:
	var d := FileAccess.get_file_as_bytes("res://assets/land/rocks.bin").to_float32_array()
	var groups := {}
	for i in range(0, d.size(), 6):
		# No stone rests on a cliff
		var steep := Vector2(terrain.height(d[i] + 3.0, d[i + 2]) - terrain.height(d[i] - 3.0, d[i + 2]), terrain.height(d[i], d[i + 2] + 3.0) - terrain.height(d[i], d[i + 2] - 3.0)).length() / 6.0
		if steep > 0.95:
			continue
		var k := int(d[i + 5])
		var t := Transform3D(Basis(Vector3.UP, d[i + 3]).scaled(Vector3.ONE * d[i + 4]), Vector3(d[i], d[i + 1], d[i + 2]))
		# Small squares: how finely a stone is drawn goes by how near its square is
		var side := 32.0 if k < 4 else 64.0
		groups.get_or_add([Vector2i(floori(d[i] / side), floori(d[i + 2] / side)), k], []).append(t)
	for l: Array in _litter:
		var o: Vector3 = l[1].origin
		groups.get_or_add([Vector2i(floori(o.x / 32.0), floori(o.z / 32.0)), l[0]], []).append(l[1])
	_litter.clear()
	var hulls := {}
	for r: Array in ROCKS:
		var node := Mats.prop(r[0], r[2], r[1])
		var m := _first_mesh(node)
		var stuff: ShaderMaterial = m.get_surface_override_material(0)
		if not hulls.has(r[0]):
			hulls[r[0]] = m.mesh.create_convex_shape(true, true) if _stones.size() < LITTER else m.mesh.create_trimesh_shape()
		if r.size() > 3:
			# Water runs down a rock of this size and freezes on it
			stuff = stuff.duplicate()
			stuff.shader = load("res://shaders/scan_face.gdshader")
		if r[0].begins_with("namaqualand"): # red desert rock, greyed for the Alps
			stuff.set_shader_parameter("tint", Color(0.62, 0.76, 0.96))
		_stones.append([m.mesh, stuff, m.transform.basis.scaled(Vector3.ONE * (r[3] if r.size() > 3 else 1.0)), hulls[r[0]]])
		node.free()
	for key: Array in groups:
		lay({key[1]: groups[key]}, self)


## Sets stones down: kind to transforms.
func lay(all: Dictionary, parent: Node3D) -> void:
	for kind: int in all:
		var s: Array = _stones[kind]
		var box: AABB = s[0].get_aabb()
		var rows: Array = all[kind]
		var xf: Array = rows.map(func(t: Transform3D) -> Transform3D:
			if kind >= CRAG and kind < LITTER:
				t = _bedded(t, box.size.x * s[2].get_scale().x * t.basis.get_scale().x * 0.5)
			var u := t * Transform3D(s[2], Vector3.ZERO)
			return u.translated(Vector3.DOWN * _gap(u, box)))
		if kind >= CRAG and kind < LITTER:
			xf = xf.filter(func(u: Transform3D) -> bool: return not _on_road(u, box))
			if xf.is_empty():
				continue
		_multimesh(s[0], xf, [s[1]], 0.0, 160.0 if kind < 4 else (90.0 if kind >= LITTER else 700.0), parent)
		if kind == LITTER + 3:
			continue
		var body := StaticBody3D.new()
		body.collision_mask = 0
		parent.add_child(body)
		for t: Transform3D in xf:
			var c := CollisionShape3D.new()
			c.shape = s[3]
			c.transform = t
			body.add_child(c)


## Whether a road goes through something so wide.
func _on_road(u: Transform3D, box: AABB) -> bool:
	for i in 7:
		for k in 7:
			var p := u * (box.position + box.size * Vector3(i / 6.0, 0.5, k / 6.0))
			if terrain.ways(p.x, p.z).r > 0.35:
				return true
	return false


## A great rock lies back into its slope, a quarter of it in the ground, and no two turn the same side to the valley. r: half its width.
func _bedded(t: Transform3D, r: float) -> Transform3D:
	var o := t.origin
	var fall := Vector3(terrain.height(o.x - r, o.z) - terrain.height(o.x + r, o.z), 2.0 * r, terrain.height(o.x, o.z - r) - terrain.height(o.x, o.z + r))
	var up := Vector3.UP.slerp(fall.normalized(), 0.85)
	o.y = terrain.height(o.x, o.z) - r * 0.35
	return Transform3D(Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, fposmod(o.x * 7.3 + o.z * 3.1, TAU)) * t.basis, o)


## How far the underside of a thing hangs over the lowest ground beneath it.
func _gap(t: Transform3D, box: AABB) -> float:
	var low := INF
	for x: float in [0.08, 0.5, 0.92]:
		for z: float in [0.08, 0.5, 0.92]:
			var p := t * (box.position + box.size * Vector3(x, 0.0, z))
			low = minf(low, terrain.height(p.x, p.z) - p.y)
	return clampf(0.03 - low, 0.0, box.size.y * t.basis.get_scale().y * 0.45)


## Where the door of a house is, along its front; as in tools/blender/buildings.py.
static func door_x(wide: float) -> float:
	var n := maxi(1, int(wide / 2.7))
	return (n / 2 + 0.5) * wide / n - wide / 2.0


## The two steps before a door belong to the house. Where the ground falls away before it there is masonry under them, and as many more as it takes.
func _stoop(m: MeshInstance3D, size: Array) -> void:
	var x := door_x(size[1])
	var low := func(z: float) -> float:
		var y := INF
		for s: float in [-1.0, 0.0, 1.0]:
			var p := m.transform * Vector3(x + s, 0.0, z)
			y = minf(y, terrain.height(p.x, p.z) - m.position.y)
		return y
	var front: float = size[0] + 1.65
	if low.call(front) > -0.04:
		return
	var steps := [[1.0, front, 0.02]]
	var top := 0.02
	while low.call(front) < top - 0.24 and steps.size() < 9:
		top -= 0.2
		steps.append([front - 0.05, front + 0.36, top])
		front += 0.36
	for q: Array in steps:
		var s := MeshInstance3D.new()
		var deep: float = q[1] - (size[0] if q == steps[0] else q[0])
		s.mesh = Mats.block(Vector3(2.02, 1.3, deep))
		s.material_override = Mats.surface("stone", 0.6)
		s.position = Vector3(x, q[2] - 0.65, q[1] - deep / 2.0)
		s.visibility_range_end = 260.0
		m.add_child(s)
		Mats.solid(s)


## With base, a house stands so high that its door is not in the snow, and masonry fills what is open under it further down the slope.
func build(b: Array, parent: Node3D = self, base := false) -> void:
	var m := Mats.building(b[0])
	m.position = Vector3(b[1], b[2], b[3])
	m.rotation.y = b[4]
	parent.add_child(m)
	if base:
		m.set_meta("house", b[0])
		var size: Array = Town.HOUSES[b[0]]
		for s: float in [-1.0, 0.0, 1.0]:
			var p := m.transform * Vector3(door_x(size[1]) + s, 0.0, size[0] + 1.7)
			m.position.y = maxf(m.position.y, terrain.height(p.x, p.z) - 0.05)
		# Nor does the hillside behind it come up through the floor
		for x: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
			for z: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
				var p := m.transform * Vector3(x * size[1] / 2.0, 0.0, z * size[0])
				m.position.y = maxf(m.position.y, terrain.height(p.x, p.z) - Rooms.GROUND + 0.10)
		var low := 0.0
		for x: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
			for z: float in [-1.0, 0.0, 1.0]:
				var p := m.transform * Vector3(x * size[1] / 2.0, 0.0, z * size[0])
				low = maxf(low, m.position.y - terrain.height(p.x, p.z))
		if low > 1.6:
			var s := MeshInstance3D.new()
			# A hand's breadth further out than the house, and up to where its own footing ends
			s.mesh = Mats.block(Vector3(size[1] + 0.56, low - 0.6, size[0] * 2.0 + 0.56))
			s.material_override = Mats.surface("stone", 0.4)
			s.position.y = -1.1 - (low - 0.6) / 2.0
			m.add_child(s)
			Mats.solid(s)
	elif LEAN.has(b[0]) or ALONG.has(b[0]):
		_lean(m, m.mesh.get_aabb(), ALONG.has(b[0]))
	else:
		m.position.y -= _gap(m.transform, m.mesh.get_aabb())
	Mats.solid(m)
	if Town.HOUSES.has(b[0]) and b[0] != "tent":
		Rooms.hang(m, b[0])
		_stoop(m, Town.HOUSES[b[0]])
	# Nobody sees through a house: what stands behind the walls need not be drawn
	if b[0] in ["house_a", "house_b", "house_c", "house_d", "inn", "manor"]:
		var walls := BoxOccluder3D.new()
		var box := m.mesh.get_aabb()
		walls.size = Vector3(box.size.x * 0.66, box.size.y * 0.45, box.size.z * 0.66)
		var o := OccluderInstance3D.new()
		o.occluder = walls
		o.position = box.get_center() + Vector3.DOWN * box.size.y * 0.25
		m.add_child(o)
	if b[0] in ["fence", "stone_wall", "palisade", "spikes", "grave", "woodpile", "tent", "cage", "effigy"]:
		m.visibility_range_end = 260.0
	if Loose.MADE.has(b[0]):
		m.set_meta("made", b[0])
		m.add_to_group("frail")
	if b[0] == "cage":
		_gibbet(m)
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
			parent.add_child(l)


## What the chain of a cage hangs from, where no roof is above it.
func _gibbet(cage: MeshInstance3D) -> void:
	for q: Array in [[Vector3(0.20, 6.2, 0.20), Vector3(1.25, 2.2, 0), 0.0], [Vector3(2.05, 0.18, 0.18), Vector3(0.45, 5.08, 0), 0.0], [Vector3(0.12, 1.5, 0.12), Vector3(0.76, 4.52, 0), 0.80], [Vector3(2.09, 0.06, 0.20), Vector3(0.45, 5.20, 0), 0.0, "snow"]]:
		var m := MeshInstance3D.new()
		m.mesh = BoxMesh.new()
		m.mesh.size = q[0]
		m.material_override = Mats.surface(q[3] if q.size() > 3 else "beam", 0.35)
		m.position = q[1]
		m.rotation.z = q[2]
		m.visibility_range_end = 260.0
		cage.add_child(m)
		if q[0].y > 6.0:
			Mats.solid(m)


func _prop(p: Array) -> void:
	place(p[0], Vector3(p[1], p[2], p[3]), p[4], p[5], int(p[6]))


func place(name: String, at: Vector3, rot := 0.0, size := 1.0, child := -1, snow := 0.8, body := true, parent: Node3D = self) -> Node3D:
	var n := Mats.prop(name, snow, child)
	n.position = at
	n.rotation.y = rot
	n.scale = Vector3.ONE * size
	parent.add_child(n)
	var loose := body and Loose.KINDS.has(name)
	if at.y > -100.0 and not loose and LEAN.has(name) and at.y - terrain.height(at.x, at.z) < 0.4:
		_lean(n, _box_of(n), false)
	elif at.y > -100.0:
		var drop := 0.0
		for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			var hung := at.y - terrain.height(at.x, at.z) > 0.4
			drop = maxf(drop, 0.0 if hung else _gap(m.global_transform, m.mesh.get_aabb()))
		n.position.y -= drop
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		if name != "modular_fort_01":
			m.visibility_range_end = 180.0
		if name == "stone_fire_pit":
			m.layers = Fire.LOGS
		if body and not loose:
			Mats.solid(m)
	if loose:
		# On a floor or a table it stays as high as it was put
		Loose.make(n, name, terrain if at.y > -100.0 and absf(at.y - terrain.ground(at).y) < 0.4 and at.y != HOME.y else null)
	return n


## What lies or stands on the slope as the slope is, and what follows it only along its own length, because its posts stand upright.
const LEAN := ["treasure_chest", "painted_wooden_bench", "dead_tree_trunk", "dry_branches_medium_01", "stone_fire_pit", "cannon_01", "picke_dirty_01", "tent", "wagon", "cart", "ore_cart", "rails",
	"grave", "woodpile", "spikes", "debris_0", "debris_1"]
const ALONG := ["fence", "stone_wall", "palisade"]


func _box_of(n: Node3D) -> AABB:
	var box := AABB()
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		var part := (n.global_transform.affine_inverse() * m.global_transform) * m.mesh.get_aabb()
		box = box.merge(part) if box.has_volume() else part
	return box


## Turns a thing so that it lies on the ground with its whole underside, and sets it down there. What has a footing of its own (the
## buildings do) stands with its zero on the ground, everything else with its lowest point.
func _lean(n: Node3D, box: AABB, along: bool) -> void:
	const STEEP := 0.45
	var turn := Basis(Vector3.UP, n.rotation.y)
	var big := n.scale
	var o := n.position
	var c := box.get_center() * big
	var h := func(x: float, z: float) -> float:
		var p := o + turn * Vector3(c.x + x * box.size.x * big.x * 0.42, 0, c.z + z * box.size.z * big.z * 0.42)
		return terrain.height(p.x, p.z)
	var sx := clampf((h.call(1, -1) + h.call(1, 0) + h.call(1, 1) - h.call(-1, -1) - h.call(-1, 0) - h.call(-1, 1)) / (3.0 * maxf(box.size.x * big.x * 0.84, 0.1)), -STEEP, STEEP)
	var sz := 0.0 if along else clampf((h.call(-1, 1) + h.call(0, 1) + h.call(1, 1) - h.call(-1, -1) - h.call(0, -1) - h.call(1, -1)) / (3.0 * maxf(box.size.z * big.z * 0.84, 0.1)), -STEEP, STEEP)
	var up := Vector3(-sx, 1.0, -sz).normalized()
	var right := (Vector3.RIGHT - up * up.x).normalized()
	n.basis = turn * Basis(right, up, right.cross(up)) * Basis.from_scale(big)
	# As high as its underside lies on the ground on the whole, and no corner in the air
	var foot := maxf(box.position.y, 0.0) if box.position.y > -0.25 else 0.0
	var skirt := maxf(foot - box.position.y, 0.0) * big.y
	var mean := 0.0
	var low := INF
	for x: float in [-1.0, 0.0, 1.0]:
		for z: float in [-1.0, 0.0, 1.0]:
			var p := n.basis * Vector3(box.get_center().x + x * box.size.x * 0.42, foot, box.get_center().z + z * box.size.z * 0.42)
			var y := terrain.height(o.x + p.x, o.z + p.z) - p.y
			mean += y / 9.0
			low = minf(low, y)
	n.position.y = minf(mean, low + skirt + 0.04)


func site(name: String) -> Vector3:
	var s: Array = land.sites[name]
	return Vector3(s[0], terrain.height(s[0], s[1]), s[1])
