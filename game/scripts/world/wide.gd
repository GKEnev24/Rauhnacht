class_name Wide
extends Node3D
## The country round Kaltental, thirty kilometres by thirty. Nothing of it exists until somebody comes near: ground to stand on, trees,
## stones and houses are worked out beside the game, square by square, set down when they are ready and thrown away again behind him.

## Squares of ground and trunks, squares of forest and stones (metres), and how many of them on every side.
const GROUND := 64
const WOOD := 192
const FEET := 2
const TREES := [3, 4, 5, 6]
const STONES := 2

var valley: Valley
var player: Node3D
var plan: Dictionary
var _ground := {}
var _wood := {}
var _stone := {}
var _homes := {}
## Places first, then what stands beside the roads and where the story goes: rows as in wide.json.
var sites: Array
var _build := []
var _lying := []
var _stood := []
var _asked := {}
var _done := []
var _lock := Mutex.new()
var _grove := FastNoiseLite.new()
## Where Waysides puts something down, by square of forest.
var _bare := {}


func _init(v: Valley) -> void:
	valley = v
	plan = JSON.parse_string(FileAccess.get_file_as_string("res://assets/land/wide.json"))
	sites = plan.places + Waysides.steads()
	for s: Dictionary in Director.stages().values():
		sites.append(["", s.to[0], 0.0, s.to[1], s.r, "stage", s.things])
	for q: Array in Waysides.clearings():
		for x: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]:
				var list: Array = _bare.get_or_add(square(Vector3(q[0] + x * q[2], 0, q[1] + z * q[2]), WOOD), [])
				if not q in list:
					list.append(q)
	_grove.seed = 11
	_grove.frequency = 0.0055


func _ready() -> void:
	# A cut must never show a bare hill, so this comes before the forest sorts itself, and after everybody who moves
	process_priority = 900
	for l: Array in plan.lakes:
		valley.freeze(Vector3(l[0], l[4] + 0.02, l[1]), Vector2(l[2], l[3]) * 2.5)


func _exit_tree() -> void:
	for id: int in _asked.values():
		WorkerThreadPool.wait_for_task_completion(id)


static func square(p: Vector3, side: int) -> Vector2i:
	return Vector2i(floori(p.x / side), floori(p.z / side))


## Whether a square lies in the valley, where everything has its place already.
static func _inner(c: Vector2i, side: int) -> bool:
	return maxf(absf((c.x + 0.5) * side), absf((c.y + 0.5) * side)) < Terrain.HALF


func _process(_dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	# All the ground there is, but only one square of forest in a picture
	_lock.lock()
	var ready_ := _done.filter(func(j: Array) -> bool: return j[0][0] == "g")
	_done = _done.filter(func(j: Array) -> bool: return j[0][0] != "g")
	if not _done.is_empty():
		ready_.append(_done.pop_front())
	_lock.unlock()
	for job: Array in ready_:
		WorkerThreadPool.wait_for_task_completion(_asked[job[0]])
		_asked.erase(job[0])
		_set_down(job[0], job[1])
	if cam.global_position.y < -100.0:
		return
	var eyes: Array[Vector3] = [cam.global_position]
	if player and player.global_position.y > -100.0:
		var edge := Terrain.LIMIT - Vector2(40, 40)
		player.global_position.x = clampf(player.global_position.x, -edge.x, edge.x)
		player.global_position.z = clampf(player.global_position.z, -edge.y, edge.y)
		eyes.append(player.global_position)
	var stands: Array = eyes.map(func(e: Vector3) -> Vector2i: return square(e, GROUND))
	if stands != _stood or not ready_.is_empty() or Engine.get_process_frames() % 8 == 0:
		_stood = stands
		_look_round(cam, eyes)
	# Whoever travels by bell stands in the middle of it: then all at once
	var t0 := Time.get_ticks_usec()
	while not _build.is_empty() and (Time.get_ticks_usec() - t0 < 2500 or Vector2(_build[0][1][1] - cam.global_position.x, _build[0][1][2] - cam.global_position.z).length() < 160.0):
		var job: Array = _build.pop_front()
		if is_instance_valid(job[0]) and not job[0].is_queued_for_deletion():
			_put(job[1], job[0])
	while not _lying.is_empty() and Time.get_ticks_usec() - t0 < 1500:
		var job: Array = _lying.pop_front()
		if is_instance_valid(job[0]) and not job[0].is_queued_for_deletion():
			valley.lay(job[1], job[0])


## What has come near is asked for, and what is far behind goes.
func _look_round(cam: Camera3D, eyes: Array[Vector3]) -> void:
	var feet := {}
	for e in eyes:
		var c := square(e, GROUND)
		for x in range(-FEET, FEET + 1):
			for z in range(-FEET, FEET + 1):
				if not _inner(c + Vector2i(x, z), GROUND):
					feet[c + Vector2i(x, z)] = maxi(absi(x), absi(z))
	for c: Vector2i in feet:
		if not _ground.has(c) and not _asked.has(["g", c]):
			if feet[c] == 0:
				_set_down(["g", c], _shape(c))
			else:
				_ask(["g", c], _shape.bind(c))
	for c: Vector2i in _ground.keys():
		if not feet.has(c) and (c - square(eyes[0], GROUND)).length() > FEET * 1.42 + 2.0:
			_ground[c].queue_free()
			_ground.erase(c)
	var here := square(cam.global_position, WOOD)
	var far: int = TREES[Game.settings.quality]
	for x in range(-far, far + 1):
		for z in range(-far, far + 1):
			var c := here + Vector2i(x, z)
			if Vector2(x, z).length() < far + 0.5 and not _wood.has(c) and not _asked.has(["w", c]) and not _inner(c, WOOD) and _asked.size() < 14:
				_ask(["w", c], _grow.bind(c))
	for c: Vector2i in _wood.keys():
		if Vector2(c - here).length() > far + 2.0:
			valley.forest.fell(c)
			for t: Vector2i in _wood[c].trunks:
				valley.trunks.erase(t)
			_wood.erase(c)
		elif Vector2(c - here).length() < STONES + 0.5 and not _stone.has(c):
			_stone[c] = Node3D.new()
			add_child(_stone[c])
			for kind: int in _wood[c].stones:
				_lying.append([_stone[c], {kind: _wood[c].stones[kind]}])
	for c: Vector2i in _stone.keys():
		if Vector2(c - here).length() > STONES + 2.0 or not _wood.has(c):
			_stone[c].queue_free()
			_stone.erase(c)
	for i in sites.size():
		var p: Array = sites[i]
		var near := 620.0 if i < plan.places.size() else 400.0
		var d := Vector2(p[1] - cam.global_position.x, p[3] - cam.global_position.z).length()
		if d < near and not _homes.has(i):
			_homes[i] = Node3D.new()
			add_child(_homes[i])
			for b: Array in p[6]:
				_build.append([_homes[i], b])
		elif d > near + 140.0 and _homes.has(i):
			_homes[i].queue_free()
			_homes.erase(i)


func _ask(key: Array, what: Callable) -> void:
	_asked[key] = WorkerThreadPool.add_task(func() -> void:
		var made: Variant = what.call()
		_lock.lock()
		_done.append([key, made])
		_lock.unlock())


func _set_down(key: Array, made: Variant) -> void:
	var c: Vector2i = key[1]
	if key[0] == "g":
		if _ground.has(c):
			return
		var b := StaticBody3D.new()
		b.collision_mask = 0
		var s := CollisionShape3D.new()
		s.shape = made
		s.position = Vector3((c.x + 0.5) * GROUND, 0, (c.y + 0.5) * GROUND)
		b.add_child(s)
		add_child(b)
		_ground[c] = b
		_stem(c)
	else:
		_wood[c] = made
		valley.forest.raise(c, made.rows, made.far)
		valley.trunks.merge(made.trunks)
		for t: Vector2i in made.trunks:
			_stem(t)


## Trunks to walk into belong to the ground they stand on.
func _stem(c: Vector2i) -> void:
	if _ground.has(c) and valley.trunks.has(c) and _ground[c].get_child_count() == 1:
		var n := Node3D.new()
		_ground[c].add_child(n)
		n.add_child(Valley.stems(valley.trunks[c]))


# ---- Worked out beside the game: these only read

func _shape(c: Vector2i) -> HeightMapShape3D:
	var s := HeightMapShape3D.new()
	s.map_width = GROUND + 1
	s.map_depth = GROUND + 1
	s.map_data = valley.terrain.patch(c * GROUND, GROUND + 1)
	return s


func _grow(c: Vector2i) -> Dictionary:
	var land := valley.terrain
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(c) ^ 1648
	var rows := {}
	var far := {}
	var trunks := {}
	var stones := {}
	const G := 4.8
	var bare: Array = _bare.get(c, [])
	var n := int(WOOD / G)
	for a in n:
		for b in n:
			var x := c.x * WOOD + (a + rng.randf()) * G
			var z := c.y * WOOD + (b + rng.randf()) * G
			var luck := rng.randf()
			var young := rng.randf()
			var size := rng.randf_range(0.75, 1.25)
			var turn := rng.randf() * TAU
			var k := land.wild(x, z)
			if luck > k.g * 0.64 or bare.any(func(q: Array) -> bool: return Vector2(x - q[0], z - q[1]).length() < q[2]):
				continue
			var kind := "fir_d" if young < 0.20 else ("fir_c" if young < 0.48 else ("fir_a" if young < 0.78 else "fir_b"))
			var y := land.height(x, z)
			if _grove.get_noise_2d(x, z) * 2.0 - maxf(y - 220.0, 0.0) * 0.008 > 0.10 + size * 0.28:
				var q := fposmod(young * 37.0, 1.0)
				kind = "hazel" if young < 0.33 else ("birch" if q < 0.4 else ("beech" if q < 0.75 else "oak"))
			var slope := Vector2(land.height(x + 1.0, z) - y, land.height(x, z + 1.0) - y).length()
			var t := Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * size), Vector3(x, y - 0.15 - 0.4 * slope, z))
			var row := Forest._row(t)
			(rows.get_or_add(Vector2i(floori(x / Forest.CELL), floori(z / Forest.CELL)), {}).get_or_add(kind, []) as Array).append(row)
			(far.get_or_add(kind, []) as Array).append(row)
			if Valley.TRUNK.has(kind):
				(trunks.get_or_add(Vector2i(floori(x / GROUND), floori(z / GROUND)), []) as Array).append([t.origin, Valley.TRUNK[kind] * size])
	for part: Array in [[9.0, 0.05, 0, 4, 0.5, 1.5], [14.0, 0.45, 4, 2, 0.9, 1.9], [32.0, 0.6, 6, 2, 0.8, 1.7]]:
		var m := int(WOOD / part[0])
		for a in m:
			for b in m:
				var x: float = c.x * WOOD + (a + rng.randf()) * part[0]
				var z: float = c.y * WOOD + (b + rng.randf()) * part[0]
				var luck := rng.randf()
				var size := rng.randf_range(part[4], part[5])
				var kind: int = part[2] + rng.randi() % part[3]
				var turn := rng.randf() * TAU
				if luck > part[1]:
					continue
				var k := land.wild(x, z)
				if k.b < 0.49 or k.a * 63.75 < (8.0 if kind < 4 else 16.0) or near_place(x, z) or bare.any(func(q: Array) -> bool: return Vector2(x - q[0], z - q[1]).length() < q[2] + 2.0):
					continue
				var s := Vector2(land.height(x + 2.0, z) - land.height(x - 2.0, z), land.height(x, z + 2.0) - land.height(x, z - 2.0)) / 4.0
				if kind < 4 and s.length() < 0.8 or kind >= 4 and s.length() > 0.62 and s.length() < 0.95:
					if kind >= 4:
						turn = atan2(-s.x, -s.y)
					(stones.get_or_add(kind, []) as Array).append(Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * size), Vector3(x, land.height(x, z) - (0.25 if kind < 4 else 1.2), z)))
	for i in 260:
		var x := (c.x + rng.randf()) * WOOD
		var z := (c.y + rng.randf()) * WOOD
		var turn := rng.randf() * TAU
		var piece := Valley.litter(rng.randf())
		var k := land.wild(x, z)
		if rng.randf() > k.g * 0.7 or k.a * 63.75 < 6.0 or k.b < 0.49 or near_place(x, z) or bare.any(func(q: Array) -> bool: return Vector2(x - q[0], z - q[1]).length() < q[2] + 1.0) or not valley.lies(x, z, piece):
			continue
		(stones.get_or_add(piece, []) as Array).append(Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * rng.randf_range(0.85, 1.25)), Vector3(x, land.height(x, z), z)))
	var join := func(all: Array) -> PackedFloat32Array:
		var out := PackedFloat32Array()
		for r: PackedFloat32Array in all:
			out.append_array(r)
		return out
	for cell: Dictionary in rows.values():
		for k: String in cell:
			cell[k] = join.call(cell[k])
	for k: String in far:
		far[k] = join.call(far[k])
	return {"rows": rows, "far": far, "trunks": trunks, "stones": stones}


func near_place(x: float, z: float) -> bool:
	for p: Array in plan.places:
		if Vector2(x - p[1], z - p[3]).length() < p[4] + 4.0:
			return true
	return false


## A house, or something that stands about.
func _put(b: Array, root: Node3D) -> void:
	var at := valley.terrain.ground(Vector3(b[1], 0, b[2]))
	if b.size() > 5:
		valley.place(b[0], at, b[3], b[4], int(b[5]), 0.8, true, root)
	elif b[0] == "torch":
		Valley.torch(root, at, 2.2, 0.42, 3.2, 13.0)
	elif b[0] == "fire":
		Fire.make(root, at + Vector3.UP * 0.2, 1.1, 6.0, 24.0, true, true)
		valley.place("stone_fire_pit", at, 0.0, 1.0, -1, 0.3, true, root)
	else:
		valley.build([b[0], at.x, at.y, at.z, b[3]], root, Town.HOUSES.has(b[0]) and b[0] != "tent")
