class_name Cover
extends Node3D
## Grass, ferns, branches and stones on the open ground, in squares around the camera. Where each blade stands is worked out beside the
## game, because a rider needs nine new squares every second.

const CELL := 12.0
## file, how it looks, how far it shows
const KINDS := {
	"grass_01": ["grass_medium_01", {"wither": 0.88, "tint": Vector3(1.35, 1.2, 1.0), "reach": 34.0, "snow": 0.35}, 34.0], "grass_02": ["grass_medium_02", {"wither": 0.80, "tint": Vector3(1.0, 0.9, 0.78), "reach": 34.0, "snow": 0.4}, 34.0],
	"fern_02": ["fern_02", {"wither": 0.70, "tint": Vector3(0.95, 0.72, 0.5), "reach": 36.0, "snow": 0.7}, 36.0],
	"dry_branches_01": ["dry_branches_medium_01", {"tint": Vector3(0.7, 0.66, 0.62), "bend": 0.0, "reach": 38.0, "snow": 0.7}, 38.0], "namaqualand_stones_01": ["namaqualand_stones_01", {"tint": Vector3(0.36, 0.50, 0.74), "bend": 0.0, "reach": 30.0, "snow": 0.9}, 30.0],
}
const DENSITY := [0.0, 0.5, 1.0, 1.35]

var terrain: Terrain
var _meshes := {}
var _cells := {}
var _asked := {}
var _done := []
var _lock := Mutex.new()
var _at := Vector2i(99999, 0)
var _blocks := {}


func _init(t: Terrain, buildings: Array) -> void:
	terrain = t
	var scene: Node = load("res://assets/cover/cover.glb").instantiate()
	for kind: String in KINDS:
		var k: Array = KINDS[kind]
		var p: Dictionary = k[1].duplicate()
		p["albedo_tex"] = load("res://assets/cover/%s_c.png" % k[0])
		p["normal_tex"] = load("res://assets/cover/%s_n.jpg" % k[0])
		var mat := Mats.shader("cover", p)
		var list := []
		for m: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			if String(m.name).begins_with(kind):
				m.mesh.surface_set_material(0, mat)
				list.append(m.mesh)
		_meshes[kind] = list
	scene.free()
	# Nothing grows through a floor
	for b: Array in buildings:
		var box: AABB = Mats.building_mesh(b[0]).get_aabb().grow(0.2)
		var inv := Transform3D(Basis(Vector3.UP, b[4]), Vector3(b[1], b[2], b[3])).affine_inverse()
		var r := Vector2(box.size.x, box.size.z).length()
		for x in range(floori((b[1] - r) / CELL), floori((b[1] + r) / CELL) + 1):
			for z in range(floori((b[3] - r) / CELL), floori((b[3] + r) / CELL) + 1):
				_blocks.get_or_add(Vector2i(x, z), []).append([inv, box])


func _process(_dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	visible = cam.global_position.y > -100.0 and Game.settings.quality > 0
	if not visible:
		return
	var here := Vector2i(floori(cam.global_position.x / CELL), floori(cam.global_position.z / CELL))
	if here != _at:
		_at = here
		var want: Array[Vector2i] = []
		for x in range(-4, 5):
			for z in range(-4, 5):
				var c := here + Vector2i(x, z)
				if not _cells.has(c) and not _asked.has(c) and Vector2(x, z).length() < 4.4:
					want.append(c)
		want.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return (a - here).length_squared() < (b - here).length_squared())
		for c: Vector2i in _cells.keys():
			if (c - here).length() > 5.5:
				_cells[c].queue_free()
				_cells.erase(c)
		for c in want:
			_asked[c] = WorkerThreadPool.add_task(_ask.bind(c, DENSITY[Game.settings.quality]))
	for i in 2:
		_lock.lock()
		var made: Array = _done.pop_front() if not _done.is_empty() else []
		_lock.unlock()
		if made.is_empty():
			break
		WorkerThreadPool.wait_for_task_completion(_asked[made[0]])
		_asked.erase(made[0])
		if (made[0] - here).length() < 5.5:
			_set_down(made[0], made[1])


func _exit_tree() -> void:
	for id: int in _asked.values():
		WorkerThreadPool.wait_for_task_completion(id)


func _ask(c: Vector2i, dense: float) -> void:
	var made := _grow(c, dense)
	_lock.lock()
	_done.append([c, made])
	_lock.unlock()


func _free_at(c: Vector2i, p: Vector3) -> bool:
	for b: Array in _blocks.get(c, []):
		var q: Vector3 = b[0] * p
		if (b[1] as AABB).has_point(Vector3(q.x, (b[1] as AABB).get_center().y, q.z)):
			return false
	return true


## Beside the game, so this only reads: what grows in a square, rows for a MultiMesh by kind and shape.
func _grow(c: Vector2i, dense: float) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(c)
	var out := {}
	var tries := int(330 * dense)
	# Growth comes in patches: a few centres to each square, and strays between
	var hubs := []
	for i in 5:
		hubs.append([Vector2(rng.randf(), rng.randf()) * CELL, rng.randf_range(0.6, 2.4), rng.randi() % 10])
	for i in tries:
		var hub: Array = hubs[rng.randi() % 5]
		var q: Vector2 = Vector2(c) * CELL + (Vector2(rng.randf(), rng.randf()) * CELL if rng.randf() < 0.25 else hub[0] + Vector2.from_angle(rng.randf() * TAU) * hub[1] * sqrt(rng.randf()))
		var m := terrain.ways(q.x, q.y)
		var y := terrain.height(q.x, q.y)
		var slope := Vector2(terrain.height(q.x + 0.7, q.y) - terrain.height(q.x - 0.7, q.y), terrain.height(q.x, q.y + 0.7) - terrain.height(q.x, q.y - 0.7)).length() / 1.4
		if y < 0.25 or m.b > 0.6 or slope > 0.75 or m.r > 0.55 or terrain.depth(Vector3(q.x, y, q.y)) > 0.0:
			continue
		var kind := "grass_01"
		var roll := rng.randf()
		if m.r > 0.2:
			kind = "namaqualand_stones_01" if roll < 0.7 else "grass_01"
			if rng.randf() < 0.5:
				continue
		elif m.g > 0.35:
			kind = "fern_02" if hub[2] < 3 else ("dry_branches_01" if roll < 0.35 else ("namaqualand_stones_01" if roll < 0.55 else "grass_01"))
			if rng.randf() < 0.55:
				continue
		else:
			kind = "grass_02" if hub[2] < 4 else ("namaqualand_stones_01" if roll < 0.06 else "grass_01")
		var p := Vector3(q.x, y, q.y)
		if not _free_at(c, p):
			continue
		var list: Array = _meshes[kind]
		var size := rng.randf_range(0.7, 1.35) * (0.55 if kind == "fern_02" else 1.0)
		var lean := Basis(Vector3(rng.randfn(0, 0.12), 1, rng.randfn(0, 0.12)).normalized(), rng.randf() * TAU)
		if kind == "dry_branches_01":
			lean = Basis(Vector3.UP, rng.randf() * TAU)
			p.y += 0.01
		elif kind == "namaqualand_stones_01":
			size *= rng.randf_range(0.5, 1.5) * (0.6 if rng.randf() < 0.8 else 1.4)
			p.y -= 0.02
		var key := [kind, rng.randi() % list.size()]
		if not out.has(key):
			out[key] = PackedFloat32Array()
		out[key].append_array(Forest._row(Transform3D(lean.scaled(Vector3.ONE * size), p - Vector3(c.x * CELL, 0, c.y * CELL))))
	return out


func _set_down(c: Vector2i, out: Dictionary) -> void:
	var root := Node3D.new()
	add_child(root)
	_cells[c] = root
	root.position = Vector3(c.x * CELL, 0, c.y * CELL)
	for key: Array in out:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _meshes[key[0]][key[1]]
		mm.instance_count = out[key].size() / 12
		mm.buffer = out[key]
		var n := MultiMeshInstance3D.new()
		n.multimesh = mm
		n.layers = Mirror.SMALL
		n.visibility_range_end = KINDS[key[0]][2] + CELL
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if key[0] == "fern_02" and Game.settings.quality >= 2 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(n)
