class_name Yule
extends Node3D
## A tree for the house. A young fir stands in the wood behind it; he cuts it, drags it home, and hangs on it what the country has to
## sell: eight things from eight different counters. Game.state.finds holds "fir" once it stands, and "trim_beads" for the beads on it.

const FIR := Vector2(56.0, 540.0)
## By the two windows, where the light of the stove reaches.
const CORNER := Vector3(3.55, 0.0, 2.50)
const TALL := 0.44
const LIFT := 0.36
## So far behind him that he does not walk among the boughs.
const ROPE := 1.15
## What he says when he hangs it.
const TRIMS := {
	"apples": ["matthias", "Marta always ate the lowest one, and always said that it was the cat."],
	"brass_star": ["matthias", "Korbinian says it is crooked. It is the ceiling that is crooked."],
	"straws": ["matthias", "Eleven stars. Liesl would have made twelve, and one of them would have been a horse."],
	"wafers": ["matthias", "Bread on a tree. In the hungry year they would have hanged a man for that."],
	"nuts": ["matthias", "Gold on the outside, and inside only a nut. I have known officers like that."],
	"roses": ["matthias", "Roses, in this cold. Well. They are paper. So is the song."],
	"beads": ["matthias", "You can see the whole room in each of them, very small, and nobody is missing."],
	"tapers": ["matthias", "Now it looks as it did when I was a boy. I had forgotten that I was one."],
}
const FULL := ["matthias", "There. Eight things from eight people, and not one of them asked me what it was for. Merry Christmas, Marta."]

var story: Director
var _was := "?"
var _t := 0.0
var _spots := []
var _fir: Node3D
var _rope: MeshInstance3D
## He has the rope in his hand; the tree lies where he let go of it.
var _drags := false:
	set(on):
		_drags = on
		if story and story.player:
			story.player.hauls = on
var _lies := false
var _works := false
static var _mesh: Mesh


static func hung(id: String) -> bool:
	return Waysides.found("trim_" + id)


static func count() -> int:
	return TRIMS.keys().filter(hung).size()


static func seller(id: String) -> String:
	for who: String in Rules.SHOPS:
		if id in Rules.SHOPS[who].goods.get("For the tree", []):
			return Rules.SHOPS[who].name
	return ""


static func _brought() -> Array:
	return TRIMS.keys().filter(func(id: String) -> bool: return Game.count(id) > 0 and not hung(id))


## Green under a roof, white in the wood.
static func fir(snow: float) -> Node3D:
	if _mesh == null:
		var s: Node = load("res://assets/trees/trees.glb").instantiate()
		_mesh = (s.find_child("fir_d", true, false) as MeshInstance3D).mesh
		s.free()
	var n := Node3D.new()
	var m := MeshInstance3D.new()
	m.mesh = _mesh
	for i in _mesh.get_surface_count():
		m.set_surface_override_material(i, Mats.shader("fir_bough", {"albedo_tex": load("res://assets/trees/bough_c.png"), "normal_tex": load("res://assets/trees/bough_n.jpg"), "snow": snow, "sway": snow, "opens": 0.0})
				if _mesh.surface_get_material(i).resource_name == "bough" else Mats.surface("bark", 0.0))
	m.scale = Vector3.ONE * TALL
	n.add_child(m)
	return n


func _process(dt: float) -> void:
	if _drags:
		_drag()
	elif _lies and story.player.global_position.distance_to(_fir.global_position) > 80.0:
		# Left behind, and back where it grew
		_was = "?"
	_t -= dt
	if _t > 0.0:
		return
	_t = 0.6
	story = get_tree().get_first_node_in_group("director")
	if story == null or story.player == null:
		return
	var now := "%s %d %s" % [Waysides.found("fir"), count(), Game.state.mission >= 1]
	if now != _was:
		_was = now
		_build()


func _exit_tree() -> void:
	if _drags:
		_drags = false
	_clear()


func _clear() -> void:
	if story:
		for s: Dictionary in _spots:
			story.spots.erase(s)
	_spots.clear()


func _free_hands() -> bool:
	return not story.busy and story.offer.is_empty() and not story.player.fighting() and not story.player.unarmed and not story.player.small


func _build() -> void:
	_clear()
	_drags = false
	_lies = false
	for c in get_children():
		c.queue_free()
	_fir = null
	if Game.state.mission < 1:
		return
	var corner := Valley.HOME + CORNER
	if not Waysides.found("fir"):
		_fir = fir(0.8)
		add_child(_fir)
		_rope = Contest._part(self, Contest._drum(0.009, 1.0, -1.0, 8), "rope", Vector3.ZERO)
		_rope.visible = false
		_fir.global_position = story.valley.terrain.ground(Vector3(FIR.x, 0, FIR.y))
		_spots.append(story.spot(_fir.global_position, "Cut the young fir", _cut, 2.2, func() -> bool: return not _drags and not _lies and not _works and _fir != null and _free_hands()))
		_spots.append(story.spot(_fir, "Take up the rope", func() -> void:
			_lies = false
			_drags = true, 2.6, func() -> bool: return _lies and _free_hands()))
		_spots.append(story.spot(corner + Vector3(-0.8, 0, -0.8), "Set the tree up", _set_up, 2.0, func() -> bool: return _drags and not story.busy))
		return
	var wood := story.valley.terrain.ground(Vector3(FIR.x, 0, FIR.y))
	_stump(wood)
	_litter(self, wood, 40, 0)
	var tree := fir(0.0)
	add_child(tree)
	tree.global_position = corner + Vector3.UP * LIFT
	var pail := Mats.prop("wooden_bucket_01")
	add_child(pail)
	pail.global_position = corner
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = CylinderShape3D.new()
	shape.shape.radius = 0.36
	shape.shape.height = 2.0
	shape.position.y = 1.0 - LIFT
	body.add_child(shape)
	tree.add_child(body)
	for id: String in TRIMS:
		if hung(id):
			call("_" + id, tree)
	_spots.append(story.spot(corner + Vector3(-0.8, 0, -0.8), "Hang what you have brought", _hang, 2.0, func() -> bool: return not _brought().is_empty() and _free_hands()))


# ---- From the wood to the house ----

## Where the axe meets the trunk in "fell": metres ahead of him, to his side and above the snow, and when.
const REACH := Vector3(0.14, 0.51, 0.93)
const LANDS := 0.17
const STROKES := 5


func _cut() -> void:
	var p := story.player
	var f := _fir
	var foot := f.global_position
	var way := ((foot - p.global_position) * Vector3(1, 0, 1)).normalized()
	var from := p.global_position
	var stand := story.valley.terrain.ground(foot - way * REACH.z - way.cross(Vector3.UP) * REACH.x)
	_works = true
	p.control = false
	p.facing = atan2(way.x, way.z)
	p.enter("cast")
	p.person.loop("fell", 0.3)
	# He begins by drawing back
	p.person.player.seek(0.40)
	var bough := (f.get_child(0) as MeshInstance3D).get_surface_override_material(1) as ShaderMaterial
	for i in STROKES:
		var was := 1.0
		var till := Time.get_ticks_msec() + 2500
		while Time.get_ticks_msec() < till:
			await get_tree().physics_frame
			if not is_instance_valid(f) or p.state != "cast" or p.fighting():
				# Somebody has other plans for him
				_works = false
				p.control = true
				return
			p.t = 0.0
			from = from.lerp(stand, 0.2)
			p.global_position = Vector3(from.x, p.global_position.y, from.z)
			var now: float = p.person.player.current_animation_position
			if was < LANDS and now >= LANDS and now < 0.5:
				break
			was = now
		_bite(f, way, i, bough)
	_works = false
	await get_tree().create_timer(0.35, false).timeout
	p.control = true
	p.enter("move")
	if not is_instance_valid(f):
		return
	# It goes over away from him, slowly at first
	Sound.play_at("timber", p, 2.0)
	_stump(foot)
	var axis := Vector3.UP.cross(way)
	var tw := create_tween()
	tw.tween_method(func(a: float) -> void:
		f.global_transform = Transform3D(Basis(axis, a), foot + Vector3.UP * 0.30 * minf(a * 3.0, 1.0)), 0.0, 1.42, 1.08).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
	await tw.finished
	for k in 3:
		Fx.snow(p, story.valley.terrain.ground(foot + way * (0.6 + k * 0.6)) + Vector3.UP * 0.1, 22, 0.8)
	Fx.shed(self, foot + way * 1.2 + Vector3.UP * 0.6, 0.5)
	p.shake(0.22)
	var back := create_tween()
	back.tween_method(func(a: float) -> void: f.basis = Basis(axis, 1.42 - sin(a * PI) * 0.07 * (1.0 - a)), 0.0, 1.0, 0.35)
	await back.finished
	_drags = true
	story.hud.gain("Drag the fir home and set it up by the stove", Look.BONE, "fir")


## One blow: splinters, a deeper notch, and the snow comes down out of the boughs.
func _bite(f: Node3D, way: Vector3, i: int, bough: ShaderMaterial) -> void:
	var p := story.player
	var at := f.global_position + Vector3.UP * REACH.y
	Sound.play_at("chop", p, 3.0, randf_range(0.92, 1.08))
	Fx.chips(p, at - way * 0.05, Vector3.UP * 0.8 - way * 0.7 + way.cross(Vector3.UP) * randf_range(-0.5, 0.5))
	if i < 4:
		Fx.shed(self, at + Vector3.UP * (0.9 - i * 0.12), 0.5)
	bough.set_shader_parameter("snow", lerpf(0.8, 0.12, (i + 1.0) / STROKES))
	p.shake(0.10)
	var notch := f.get_node_or_null("notch") as MeshInstance3D
	if notch == null:
		notch = Contest._part(f, Mats.block(Vector3.ONE), "cutwood", Vector3.ZERO)
		notch.name = "notch"
		notch.material_override = Fx.fresh()
	notch.position = Vector3(0, REACH.y, 0) - way * 0.032
	notch.basis = Basis(Vector3.UP, atan2(way.x, way.z)).scaled_local(Vector3(0.085, 0.022 + 0.011 * i, 0.045 + 0.004 * i))
	_litter(self, story.valley.terrain.ground(f.global_position - way * 0.3), 9, i)
	var axis := Vector3.UP.cross(way)
	var tw := create_tween()
	tw.tween_method(func(t: float) -> void:
		if is_instance_valid(f):
			f.basis = Basis(axis, sin(t * 34.0) * 0.035 * exp(-t * 5.0)), 0.0, 0.7, 0.7)


## What the axe left on the snow.
func _litter(root: Node3D, at: Vector3, n: int, sort: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 40 + sort
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = Mats.block(Vector3(0.042, 0.006, 0.018))
	mm.instance_count = n
	var m := MultiMeshInstance3D.new()
	for k in n:
		var a := rng.randf() * TAU
		var o := story.valley.terrain.ground(at + Vector3(sin(a), 0, cos(a)) * rng.randf_range(0.08, 0.75))
		mm.set_instance_transform(k, Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, rng.randf_range(-0.3, 0.3))).scaled(Vector3.ONE * rng.randf_range(0.6, 1.5)), o + Vector3.UP * 0.008))
	m.multimesh = mm
	m.material_override = Fx.fresh()
	m.visibility_range_end = 40.0
	root.add_child(m)


func _stump(at: Vector3) -> void:
	var root := Node3D.new()
	add_child(root)
	root.global_position = at
	Contest._part(root, Contest._drum(0.062, 0.62, 0.050, 14), "bark", Vector3(0, 0.09, 0))
	Contest._part(root, Contest._drum(0.047, 0.012, 0.044, 14), "cutwood", Vector3(0, 0.402, 0), Vector3(0.10, 0, 0.06)).material_override = Fx.fresh()


## He has it by the trunk; the top follows over the snow.
func _drag() -> void:
	var p := story.player
	if _fir == null or p == null:
		return
	# With both hands full of something else he lets go of it
	if p.fighting() or p.state == "ride" or p.global_position.distance_to(_fir.global_position) > 14.0:
		_drags = false
		_lies = true
		_rope.visible = false
		return
	var hand := p.person.hauling_hand()
	var top := _fir.global_position + _fir.basis.y * 2.0
	var far := 2.0 + ROPE
	top = hand + (top - hand).normalized() * far
	var foot := hand.lerp(top, ROPE / far)
	top.y = _floor(top) + 0.34
	foot.y = _floor(foot) + 0.44
	var up := (top - foot).normalized()
	var side := up.cross(Vector3.UP).normalized()
	_fir.global_transform = Transform3D(Basis(side, up, side.cross(up)), foot)
	# The rope, from the hand to a knot round the trunk
	var knot := foot + up * 0.06
	var d := hand - knot
	_rope.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, d.normalized())).scaled_local(Vector3(1, d.length(), 1)), (hand + knot) * 0.5)
	_rope.visible = true


func _floor(p: Vector3) -> float:
	var h := Valley.HOME
	return h.y if absf(p.x - h.x) < 4.4 and absf(p.z - h.z) < 4.4 else story.valley.terrain.height(p.x, p.z)


func _set_up() -> void:
	_drags = false
	story.player.enter("cast")
	story.player.person.play("kneel_work", 0.2, 1.4)
	Sound.play("clack", -4.0, 0.7)
	Game.state.finds.append("fir")
	Game.add_xp(60)
	story.bark("matthias", "She wanted one last year, and I said that a tree belongs in the wood. I say a great many things.")
	story.hud.banner("A tree for the house", "Eight things to hang on it", 4.0, Look.BRASS, "fir", "Somebody sells each of them. Look in the shops for what is meant for the tree.")
	story.main.wilds.save()


func _hang() -> void:
	story.player.enter("cast")
	story.player.person.play("pickup", 0.2, 1.0)
	for id: String in _brought():
		Game.state.goods.erase(id)
		Game.state.finds.append("trim_" + id)
		Game.add_xp(25)
		story.hud.gain(Rules.GOODS[id].name, Look.BRASS, id)
		story.bark(TRIMS[id][0], TRIMS[id][1])
	Sound.play("name", -6.0)
	if count() == TRIMS.size():
		Game.state.points += 1
		story.hud.gain("A skill point", Look.BRASS, "points")
		story.hud.banner("A tree for the house", "Eight things from eight people", 5.0, Look.BRASS, "fir")
		story.bark(FULL[0], FULL[1])
		Sound.play("carol", -8.0)
	story.main.wilds.save()


# ---- What hangs on it ----

## Ends of boughs all round the tree, from the lowest to the top: the k-th kind of thing, n places. Each is a transform that looks outward.
func _ends(k: int, n: int, drop := 0.05, low := 0.30, high := 1.72) -> Array:
	var tips: PackedVector3Array = _mesh.surface_get_arrays(1)[Mesh.ARRAY_VERTEX]
	var out := []
	for i in n:
		var h := lerpf(low, high, (i + 0.5) / n) / TALL
		var a := i * 2.399963 + k * 0.785
		var best := Vector3.ZERO
		var far := -1.0
		for v in tips:
			if absf(v.y - h) < 0.20 and absf(angle_difference(atan2(v.x, v.z), a)) < 0.32:
				var r := Vector2(v.x, v.z).length()
				if r > far:
					far = r
					best = v
		if far > 0.0:
			var at := best * TALL * Vector3(0.92, 1.0, 0.92)
			out.append(Transform3D(Basis(Vector3.UP, atan2(best.x, best.z)), at - Vector3.UP * drop))
	return out


## One thing made of several parts, at many places: [mesh, material, where in the thing].
func _strew(tree: Node3D, parts: Array, ends: Array) -> void:
	for q: Array in parts:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = q[0]
		mm.instance_count = ends.size()
		for i in ends.size():
			mm.set_instance_transform(i, ends[i] * (q[2] as Transform3D))
		var m := MultiMeshInstance3D.new()
		m.multimesh = mm
		m.material_override = q[1]
		m.visibility_range_end = 60.0
		tree.add_child(m)


static func _ball(r: float, squash := 1.0) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0 * squash
	s.radial_segments = 20
	s.rings = 10
	return s


## Leaf and polish that still shine where there is little to mirror.
static func _bright(color: Color, metal: float, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metal
	m.roughness = rough
	return m


static func _thread(long: float) -> Array:
	return [Contest._drum(0.0009, long, -1.0, 5), Mats.surface("rope"), Transform3D(Basis.IDENTITY, Vector3.UP * long * 0.5)]


static func _spike(long: float, wide: float, deep: float) -> PrismMesh:
	var p := PrismMesh.new()
	p.size = Vector3(wide, long, deep)
	return p


func _apples(tree: Node3D) -> void:
	var node := Mats.prop("food_apple_01")
	var src: MeshInstance3D = node if node is MeshInstance3D else node.find_children("*", "MeshInstance3D", true, false)[0]
	var box := src.mesh.get_aabb()
	var k := 0.066 / box.get_longest_axis_size()
	_strew(tree, [[src.mesh, src.get_active_material(0), Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * k), -box.get_center() * k - Vector3.UP * 0.03)], _thread(0.05)], _ends(0, 8, 0.05, 0.28, 1.45))
	node.free()


func _brass_star(tree: Node3D) -> void:
	var brass := _bright(Color(0.80, 0.52, 0.17), 0.45, 0.38)
	var top := Transform3D(Basis(Vector3.UP, -2.3), Vector3(0, 4.61 * TALL + 0.03, 0))
	for i in 8:
		var long := 0.115 if i % 2 == 0 else 0.065
		var m := MeshInstance3D.new()
		m.mesh = _spike(long, 0.042, 0.016)
		m.material_override = brass
		tree.add_child(m)
		m.transform = top * Transform3D(Basis(Vector3.BACK, i * TAU / 8.0), Vector3.ZERO) * Transform3D(Basis.IDENTITY, Vector3.UP * long * 0.5)
	Contest._part(tree, Contest._drum(0.010, 0.10, -1.0, 10), "brass", Vector3(0, 4.61 * TALL - 0.03, 0))


func _straws(tree: Node3D) -> void:
	var straw := Mats.surface("cutwood")
	var parts := [_thread(0.05)]
	for i in 6:
		parts.append([Mats.block(Vector3(0.115 if i % 2 == 0 else 0.085, 0.005, 0.0025)), straw, Transform3D(Basis(Vector3.BACK, i * PI / 6.0), Vector3(0, -0.055, i * 0.0008))])
	_strew(tree, parts, _ends(1, 11))


func _wafers(tree: Node3D) -> void:
	var white := _bright(Color(0.60, 0.55, 0.46), 0.0, 0.85)
	_strew(tree, [_thread(0.05), [Contest._drum(0.037, 0.005, -1.0, 28), white, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, -0.034, 0))],
		[Contest._drum(0.022, 0.008, 0.020, 24), white, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, -0.034, 0))]], _ends(2, 8))


func _nuts(tree: Node3D) -> void:
	_strew(tree, [_thread(0.05), [_ball(0.019, 1.2), _bright(Color(0.84, 0.58, 0.20), 0.40, 0.42), Transform3D(Basis.IDENTITY, Vector3(0, -0.02, 0))]], _ends(3, 12))


func _roses(tree: Node3D) -> void:
	var paper := Mats.surface("wool")
	var parts := []
	for i in 9:
		var ring := 0.0 if i == 0 else (0.012 if i < 4 else 0.024)
		var a := i * 2.4
		parts.append([_ball(0.019 if i > 0 else 0.013, 0.20), paper, Transform3D(Basis(Vector3.BACK, a) * Basis(Vector3.RIGHT, 0.9 if i > 0 else PI / 2.0), Vector3(cos(a + PI / 2.0) * ring, sin(a + PI / 2.0) * ring, 0.02 - ring * 0.35))])
	_strew(tree, parts, _ends(4, 9, 0.0))


func _beads(tree: Node3D) -> void:
	var glass := _bright(Color(0.16, 0.42, 0.50), 0.30, 0.10)
	glass.clearcoat_enabled = true
	_strew(tree, [_thread(0.05), [_ball(0.024), glass, Transform3D(Basis.IDENTITY, Vector3(0, -0.024, 0))], [Contest._drum(0.007, 0.010, -1.0, 10), Mats.surface("brass"), Transform3D(Basis.IDENTITY, Vector3(0, 0.003, 0))]], _ends(5, 12))


## They stand on the boughs. One lamp shines for all of them.
func _tapers(tree: Node3D) -> void:
	var ends := _ends(6, 12, -0.012, 0.42, 1.65)
	_strew(tree, [[Contest._drum(0.007, 0.075, 0.0065, 10), Mats.surface("wax"), Transform3D(Basis.IDENTITY, Vector3.UP * 0.037)], [Contest._drum(0.016, 0.006, 0.019, 14), Mats.surface("brass"), Transform3D.IDENTITY]], ends)
	for t: Transform3D in ends:
		Fire.make(tree, t.origin + Vector3.UP * 0.078, 0.036, 0.0, 1.0)
	var l := OmniLight3D.new()
	l.light_color = Color("ffb469")
	l.light_energy = 1.3
	l.omni_range = 4.5
	l.light_specular = 0.0
	l.light_volumetric_fog_energy = 0.0
	l.distance_fade_enabled = true
	l.distance_fade_begin = 40.0
	l.position = Vector3(-0.75, 1.1, -0.75)
	tree.add_child(l)
