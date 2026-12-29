class_name Herbs
## What still grows in the snow: juniper, mugwort, Christmas roses, and resin on old stumps. Two hundred places, from tools/make_herbs.py.
## They sell, and one of each goes on the coals when the house is smoked (see Smudge). Game.state.finds holds "herb12" for what was gathered.

## In the order of the kinds in herbs.json: [good, what is offered, what he says to the first of them].
const KINDS := [
	["juniper", "Gather juniper berries", ["matthias", "Juniper. My mother hung it in the stable against the evil eye. It is also good with hare."]],
	["mugwort", "Cut the mugwort", ["matthias", "Mugwort. Dry as paper, and it still smells of August."]],
	["xrose", "Pick the Christmas roses", ["matthias", "A Christmas rose. It flowers when everything else has given up. Poisonous, naturally."]],
	["resin", "Scrape off the resin", ["matthias", "Resin. A tree bleeds slowly, and it does not complain."]],
]
static var _all := []
static var _made := {}


static func all() -> Array:
	if _all.is_empty():
		_all = JSON.parse_string(FileAccess.get_file_as_string("res://assets/land/herbs.json"))
	return _all


static func grow(root: Node3D, spots: Array, i: int, ways: Waysides) -> void:
	var h: Array = all()[i]
	var kind: Array = KINDS[int(h[2])]
	var at := ways.at(h[0], h[1])
	var rng := RandomNumberGenerator.new()
	rng.seed = 700 + i
	# What stays when it has been gathered, and what is taken
	var stays := Node3D.new()
	var taken := Node3D.new()
	for n: Node3D in [stays, taken]:
		root.add_child(n)
		n.global_position = at
	var turn := rng.randf() * TAU
	match kind[0]:
		"juniper": _juniper(stays, taken, rng)
		"mugwort": _mugwort(stays, taken, rng)
		"xrose": _rose(stays, taken, rng, func(p: Vector3) -> float: return ways.valley.terrain.height(p.x, p.z))
		"resin": _resin(ways.valley.place("tree_stump_01", at, turn, 1.15, -1, 0.6, true, root), taken, rng)
	var key := "herb%d" % i
	if ways.found(key):
		taken.queue_free()
		return
	spots.append(ways.story.spot(at, kind[1], func() -> void:
		var p := ways.player
		var first := not KINDS.any(func(k: Array) -> bool: return k == kind and "knew_" + k[0] in Game.state.finds)
		var high: bool = kind[0] == "juniper"
		if not await p.reach("pickup" if high else "kneel_work", 1.9 if high else 3.0, at, 0.95 if high else 0.62, 0.48 if high else 1.0) or ways.found(key):
			return
		Game.state.finds.append(key)
		Sound.play_at("snip", p, -10.0, 0.9)
		Fx.snow(p, at + Vector3.UP * 0.2, 8, 0.5)
		Game.add_goods(kind[0], 2)
		if first:
			Game.state.finds.append("knew_" + kind[0])
			ways.story.bark(kind[2][0], kind[2][1])
			ways.story.hud.gain("For the pan by the stove, in the twelve nights", Look.DIM, "smudge")
		var tw := taken.create_tween()
		tw.tween_interval(1.0 if high else 1.9)
		tw.tween_callback(taken.queue_free)
		ways.wilds.save(), 2.1, func() -> bool: return ways._on_road() and not ways.found(key)))


# ---- How they look ----

static func _many(root: Node3D, mesh: Mesh, stuff: Material, rows: Array) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = rows.size()
	for i in rows.size():
		mm.set_instance_transform(i, rows[i])
	var m := MultiMeshInstance3D.new()
	m.multimesh = mm
	m.material_override = stuff
	m.visibility_range_end = 90.0
	root.add_child(m)


static func _stuff(key: String, make: Callable) -> Variant:
	if not _made.has(key):
		_made[key] = make.call()
	return _made[key]


static func _dull(key: String, c: Color, rough := 0.8) -> StandardMaterial3D:
	return _stuff(key, func() -> StandardMaterial3D:
		var m := Yule._bright(c, 0.0, rough)
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		return m)


static func _juniper(stays: Node3D, taken: Node3D, rng: RandomNumberGenerator) -> void:
	var bushes: Array[Node3D] = []
	for k in 4:
		bushes.append(Yule.fir(0.75))
	var tips: Array = _stuff("tips", func() -> Array:
		var out := []
		var v: PackedVector3Array = Yule._mesh.surface_get_arrays(1)[Mesh.ARRAY_VERTEX]
		for i in range(0, v.size(), 7):
			if Vector2(v[i].x, v[i].z).length() > 0.45:
				out.append(v[i])
		return out)
	var rows := []
	for k in 4:
		var bush := bushes[k]
		stays.add_child(bush)
		var a := k * TAU / 3.0 + rng.randf()
		bush.position = Vector3(sin(a), -0.02, cos(a)) * (0.20 if k < 3 else 0.0)
		bush.rotation = Vector3(cos(a) * 0.32, rng.randf() * TAU, -sin(a) * 0.32) if k < 3 else Vector3.ZERO
		bush.scale = Vector3(0.46, 0.40, 0.46) * rng.randf_range(0.8, 1.05)
		var t := bush.transform * Transform3D(Basis().scaled(Vector3.ONE * Yule.TALL), Vector3.ZERO)
		for q in 26:
			var at: Vector3 = t * tips[rng.randi() % tips.size()]
			if at.y > 0.10:
				for e in 2:
					rows.append(Transform3D(Basis().scaled(Vector3.ONE * rng.randf_range(0.8, 1.25)), at + Vector3(rng.randf_range(-0.02, 0.02), rng.randf_range(-0.012, 0.006), rng.randf_range(-0.02, 0.02))))
	_many(taken, Yule._ball(0.0095), _dull("berry", Color(0.13, 0.17, 0.33), 0.5), rows)


static func _mugwort(stays: Node3D, taken: Node3D, rng: RandomNumberGenerator) -> void:
	var stems := []
	var stubs := []
	var heads := []
	var leaves := []
	for k in 11:
		var foot := Vector3(rng.randf_range(-0.16, 0.16), -0.03, rng.randf_range(-0.16, 0.16))
		var lean := Vector3(foot.x * 1.5 + rng.randf_range(-0.12, 0.12), 1.0, foot.z * 1.5 + rng.randf_range(-0.12, 0.12)).normalized()
		var tall := rng.randf_range(0.65, 1.05)
		var up := Basis(Quaternion(Vector3.UP, lean))
		stubs.append(Transform3D(up.scaled_local(Vector3(1, 0.12, 1)), foot + lean * 0.06))
		stems.append(Transform3D(up.scaled_local(Vector3(1, tall, 1)), foot + lean * tall * 0.5))
		for q in 9:
			var h := lerpf(0.42, 0.98, q / 8.0)
			var a := q * 2.4 + k
			var out := (Vector3(sin(a), 1.1, cos(a))).normalized()
			var long := 0.17 * (1.15 - h)
			var at := foot + lean * tall * h
			stems.append(Transform3D(Basis(Quaternion(Vector3.UP, out)).scaled_local(Vector3(0.5, long, 0.5)), at + out * long * 0.5))
			for e in 5:
				heads.append(Transform3D(Basis(Quaternion(Vector3.UP, out)).scaled_local(Vector3(1, 1.7, 1) * rng.randf_range(0.7, 1.2)), at + out * long * (0.3 + 0.17 * e) + Vector3(rng.randf_range(-0.008, 0.008), 0, rng.randf_range(-0.008, 0.008))))
			if q < 5:
				leaves.append(Transform3D(Basis.from_euler(Vector3(1.9 + rng.randf(), a, rng.randf())).scaled(Vector3.ONE * rng.randf_range(0.5, 0.9)), foot + lean * tall * (h - 0.25)))
	var straw := _dull("stalk", Color(0.36, 0.27, 0.17))
	var stem: Mesh = _stuff("stem", func() -> Mesh: return Contest._drum(0.0048, 1.0, 0.0030, 6))
	_many(stays, stem, straw, stubs)
	_many(taken, stem, straw, stems)
	_many(taken, Yule._ball(0.0062), _dull("seed", Color(0.50, 0.43, 0.31), 0.95), heads)
	_many(taken, _leaf(), _dull("dry", Color(0.40, 0.38, 0.27), 0.95), leaves)


## One leaflet, folded along its middle; it points along Z.
static func _leaf() -> Mesh:
	return _stuff("leaf", func() -> Mesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var row := func(k: int) -> Array:
			var t := k / 7.0
			var w := 0.022 * sin(PI * pow(t, 0.8)) + 0.001
			var mid := Vector3(0, 0.014 * sin(t * 2.6) - 0.03 * t * t, 0.13 * t)
			return [mid + Vector3(-w, w * 0.35, 0), mid, mid + Vector3(w, w * 0.35, 0)]
		for k in 7:
			var a: Array = row.call(k)
			var b: Array = row.call(k + 1)
			for s in 2:
				for v: Vector3 in [a[s], b[s], a[s + 1], a[s + 1], b[s], b[s + 1]]:
					st.set_uv(Vector2(v.x * 20.0 + 0.5, v.z / 0.13))
					st.add_vertex(v)
		st.generate_normals()
		return st.commit())


## Five petals in a shallow cup. UV: across each petal, and outwards.
static func _bloom() -> Mesh:
	return _stuff("bloom", func() -> Mesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for p in 5:
			var point := func(i: int, j: int) -> Array:
				var out := j / 6.0
				var across := i / 6.0 * 2.0 - 1.0
				var wide := 0.70 * pow(sin(PI * clampf(0.12 + out * 0.80, 0.0, 1.0)), 0.6)
				var a := p * TAU / 5.0 + across * wide
				var r := 0.046 * out * (1.0 - 0.10 * across * across)
				return [Vector3(sin(a) * r, 0.016 * out * out + 0.0016 * (p % 2) + 0.004 * across * across * out, cos(a) * r), Vector2(across * 0.5 + 0.5, out)]
			for i in 6:
				for j in 6:
					for q: Array in [[i, j], [i, j + 1], [i + 1, j], [i + 1, j], [i, j + 1], [i + 1, j + 1]]:
						var v: Array = point.call(q[0], q[1])
						st.set_uv(v[1])
						st.add_vertex(v[0])
		st.generate_normals()
		return st.commit())


static func _rose(stays: Node3D, taken: Node3D, rng: RandomNumberGenerator, height: Callable) -> void:
	var leaves := []
	var stems := []
	var blooms := []
	var hearts := []
	for k in 26:
		var a := k * 2.4 + rng.randf() * 0.5
		var r := rng.randf_range(0.07, 0.30)
		var at := Vector3(sin(a) * r, 0, cos(a) * r)
		at.y = height.call(stays.global_position + at) - stays.global_position.y + rng.randf_range(0.07, 0.13)
		# A hand of five on every stalk
		for f in 5:
			leaves.append(Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.15, 0.22), a + (f - 2) * 0.62, 0), EULER_ORDER_YXZ).scaled(Vector3.ONE * rng.randf_range(0.85, 1.2)), at))
	for k in 9:
		var a := k * 2.4 + 0.8
		var r := 0.05 + 0.028 * k * rng.randf_range(0.7, 1.1)
		var foot := Vector3(sin(a) * r * 0.6, 0, cos(a) * r * 0.6)
		foot.y = height.call(taken.global_position + foot) - taken.global_position.y
		var top := Vector3(sin(a) * r, foot.y + rng.randf_range(0.17, 0.26), cos(a) * r)
		var d := top - foot
		stems.append(Transform3D(Basis(Quaternion(Vector3.UP, d.normalized())).scaled_local(Vector3(0.6, d.length(), 0.6)), (foot + top) * 0.5))
		var look := Basis(Quaternion(Vector3.UP, (d.normalized() + Vector3(sin(a), 0.5, cos(a)) * 0.7).normalized())) * Basis(Vector3.UP, rng.randf() * TAU)
		blooms.append(Transform3D(look.scaled_local(Vector3.ONE * rng.randf_range(0.85, 1.15)), top))
		for e in 14:
			var b := e * 2.4
			hearts.append(Transform3D(look.scaled_local(Vector3(1, 2.4, 1)), top + look * Vector3(sin(b) * 0.0022 * sqrt(e) * 1.4, 0.006, cos(b) * 0.0022 * sqrt(e) * 1.4)))
	_many(stays, _leaf(), _dull("evergreen", Color(0.075, 0.15, 0.065), 0.5), leaves)
	_many(taken, _stuff("stem", func() -> Mesh: return Contest._drum(0.0048, 1.0, 0.0030, 6)), _dull("stalk_red", Color(0.34, 0.30, 0.16)), stems)
	_many(taken, _bloom(), _stuff("petal", func() -> Material: return Mats.shader("petal")), blooms)
	_many(taken, Yule._ball(0.0018), _dull("pollen", Color(0.86, 0.68, 0.18)), hearts)


static func _resin(stump: Node3D, taken: Node3D, rng: RandomNumberGenerator) -> void:
	# On the flank of the stump, wherever its bark really is
	var m: MeshInstance3D = stump.find_children("*", "MeshInstance3D", true, false)[0]
	var arrays := m.mesh.surface_get_arrays(0)
	var side := rng.randf() * TAU
	var wounds := []
	for i in range(0, arrays[Mesh.ARRAY_VERTEX].size(), 13):
		var at: Vector3 = m.global_transform * arrays[Mesh.ARRAY_VERTEX][i]
		var n: Vector3 = (m.global_transform.basis * arrays[Mesh.ARRAY_NORMAL][i]).normalized()
		var h := at.y - taken.global_position.y
		if h > 0.12 and h < 0.45 and absf(n.y) < 0.35 and n.dot(Vector3(sin(side), 0, cos(side))) > 0.55:
			wounds.append([at - taken.global_position, n])
	var drops := []
	for k in mini(34, wounds.size()):
		var w: Array = wounds[rng.randi() % wounds.size()]
		var face := Basis.looking_at(-w[1], Vector3.UP)
		var long := rng.randf_range(1.0, 3.4)
		var wide := rng.randf_range(0.7, 1.3)
		drops.append(Transform3D(face.scaled_local(Vector3(wide, long, wide * 0.7)), w[0]))
		drops.append(Transform3D(face.scaled_local(Vector3(wide, wide, wide) * 1.25), w[0] - Vector3.UP * long * 0.016))
	_many(taken, Yule._ball(0.019), _stuff("resin", func() -> Material: return Mats.shader("resin")), drops)
