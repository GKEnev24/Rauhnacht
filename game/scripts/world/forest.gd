class_name Forest
extends Node3D
## Eighteen thousand trees, of which only those are handed to the graphics card that the camera can see right now: whole ones
## close by, light ones behind them. Beyond that a tree is a photograph on two cards, and those are cheap enough to stay.

const KINDS: Array[String] = ["fir_a", "fir_b", "fir_c", "fir_d", "oak", "beech", "birch", "hazel"]
const CELL := 24.0
const HIGH := 26.0
## By quality: how far whole trees, light trees and the two sorts of shadow reach.
const REACH := [[12.0, 60.0, 0.0, 45.0], [16.0, 80.0, 16.0, 70.0], [22.0, 105.0, 22.0, 95.0], [42.0, 180.0, 50.0, 140.0]]

var _cells := {}
var _sets := {}
var _bands := []
## Kind to its two shadow meshes; [square, kind] to the node that throws that shadow now, and nodes waiting to be used again.
var _shades := {}
var _thrown := {}
var _spare: Array[MultiMeshInstance3D] = []
## For the trees near by and for those further off: how far he may go on before they are gathered again, from where they were, what is still to be handed to the card.
const SLACK := [2.0, 7.0]
var _seen: Array[Transform3D] = [Transform3D(), Transform3D()]
var _new := [{}, {}]
var _shaded := Vector3.INF
## The round that is going on: from where, which column is next, what it has met.
const NONE := 1 << 30
var _column := NONE
var _cast_from := Vector3.INF
var _leapt := false
var _want := {}
var _fov := [0.0, 0.0]
var _reach: Array = REACH[2]
var _cards := {}
var _tiles := {}


## at: kind to transforms.
func plant(at: Dictionary) -> void:
	# After everyone who may move the camera, so that a cut never shows a bare hill
	process_priority = 1000
	var scene: Node = load("res://assets/trees/trees.glb").instantiate()
	var leaf := {"albedo_tex": load("res://assets/trees/bough_c.png"), "normal_tex": load("res://assets/trees/bough_n.jpg")}
	var stems := {}
	for part: String in ["", "_mid"]:
		stems[part] = {"bough": Mats.shader("fir_bough", leaf), "bark": Mats.surface("bark", 0.55).duplicate(), "birch": Mats.surface("birch", 0.55).duplicate()}
		_bands.append(stems[part].values())
	var card := Mats.shader("fir_far", {"albedo_tex": load("res://assets/trees/far_c.png"), "normal_tex": load("res://assets/trees/far_n.jpg"), "sway": 0.0, "cut": 0.40, "snow": 0.9, "boost": 0.12, "picture": 1.0})
	_bands.append([card])
	var shade := Mats.shader("tree_shadow", {"albedo_tex": leaf.albedo_tex})
	var shade_card := Mats.shader("tree_shadow", {"albedo_tex": load("res://assets/trees/far_c.png")})
	var mesh := {}
	for m: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		mesh[String(m.name)] = m.mesh
	scene.free()
	for k: String in KINDS:
		var stem := func(part: String) -> Callable: return func(n: String) -> Material: return stems[part].get(n, stems[part].bark)
		_add(k, _dress(mesh[k], stem.call("")))
		_add(k + "_mid", _dress(mesh[k + "_mid"], stem.call("_mid")))
		_shades[k] = [_dress(mesh[k + "_mid"], func(n: String) -> Material: return shade if n == "bough" else Mats.surface("bark", 0.0)), _dress(mesh[k + "_far"], func(_n: String) -> Material: return shade_card)]
		_cards[k] = _dress(mesh[k + "_far"], func(_n: String) -> Material: return card)
		var squares := {}
		for t: Transform3D in at.get(k, []):
			var c := Vector2i(floori(t.origin.x / CELL), floori(t.origin.z / CELL))
			_cells.get_or_add(c, {}).get_or_add(k, PackedFloat32Array()).append_array(_row(t))
			squares.get_or_add(Vector2i(floori(t.origin.x / 256.0), floori(t.origin.z / 256.0)), PackedFloat32Array()).append_array(_row(t))
		for c: Vector2i in squares:
			_stand(k, squares[c])
	for c: Vector2i in _cells:
		_middle(c)
	Game.settings_changed.connect(_measure)
	_measure()


func _stand(kind: String, rows: PackedFloat32Array) -> MultiMeshInstance3D:
	var i := _instance(_cards[kind])
	i.multimesh.instance_count = rows.size() / 12
	i.multimesh.buffer = rows
	return i


func _middle(c: Vector2i) -> void:
	var low := 0.0
	for k: String in _cells[c]:
		low = _cells[c][k][7]
	_cells[c]["mid"] = Vector3((c.x + 0.5) * CELL, low + 10.0, (c.y + 0.5) * CELL)


## A piece of forest outside the valley comes, and goes again.
func raise(tile: Vector2i, rows: Dictionary, far: Dictionary) -> void:
	for c: Vector2i in rows:
		_cells[c] = rows[c]
		_middle(c)
	_tiles[tile] = [rows.keys(), far.keys().map(func(k: String) -> Node: return _stand(k, far[k]))]
	_seen[0].origin = Vector3.INF
	_seen[1].origin = Vector3.INF
	_shaded = Vector3.INF


func fell(tile: Vector2i) -> void:
	for c: Vector2i in _tiles[tile][0]:
		_cells.erase(c)
	for n: Node in _tiles[tile][1]:
		n.queue_free()
	_tiles.erase(tile)
	_seen[0].origin = Vector3.INF
	_seen[1].origin = Vector3.INF
	_shaded = Vector3.INF


static func _row(t: Transform3D) -> PackedFloat32Array:
	var b := t.basis
	return PackedFloat32Array([b.x.x, b.y.x, b.z.x, t.origin.x, b.x.y, b.y.y, b.z.y, t.origin.y, b.x.z, b.y.z, b.z.z, t.origin.z])


static func _dress(src: Mesh, with: Callable) -> ArrayMesh:
	var m := ArrayMesh.new()
	for i in src.get_surface_count():
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, src.surface_get_arrays(i))
		m.surface_set_material(i, with.call(src.surface_get_material(i).resource_name))
	return m


func _instance(mesh: Mesh) -> MultiMeshInstance3D:
	var i := MultiMeshInstance3D.new()
	i.multimesh = MultiMesh.new()
	i.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	i.multimesh.mesh = mesh
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(i)
	return i


func _add(name_: String, mesh: Mesh) -> void:
	var i := _instance(mesh)
	i.custom_aabb = AABB(Vector3(-5200, -50, -15400), Vector3(10400, 1800, 30800))
	_sets[name_] = i


func _measure() -> void:
	_reach = REACH[Game.settings.quality]
	var bands := [Vector2(-1.0, _reach[0]), Vector2(_reach[0], _reach[1]), Vector2(_reach[1], 1e6)]
	for i in 3:
		for m: ShaderMaterial in _bands[i]:
			m.set_shader_parameter("band", bands[i])
	_seen[0].origin = Vector3.INF
	_seen[1].origin = Vector3.INF
	_shaded = Vector3.INF


func _process(_dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var eye := cam.global_position
	visible = eye.y > -100.0
	if not visible:
		return
	if _column == NONE and eye.distance_to(_shaded) > 3.0:
		# After a leap through the country all at once, on the way a few columns in each picture
		_leapt = eye.distance_to(_cast_from) > 40.0
		_shaded = eye
		_cast_from = eye
		_column = floori((eye.x - _reach[3]) / CELL)
		_want.clear()
	if _column != NONE:
		_shadow(_cast_from, Time.get_ticks_usec() + (1 << 30 if _leapt else 700))
	# What is gathered reaches a little beyond the picture, so that this need not be done again for every turn of the head
	for r in 2:
		var was := _seen[r]
		var turned := cam.global_basis.z.dot(was.basis.z) < 0.9945 or cam.global_basis.x.dot(was.basis.x) < 0.9945 or absf(cam.fov - _fov[r]) > 3.0
		if turned or eye.distance_to(was.origin) > SLACK[r]:
			_seen[r] = cam.global_transform
			_fov[r] = cam.fov
			_gather(eye, r, cam.get_frustum())
			if turned:
				_hand_over(r, 1 << 60)
	# Whoever only walks on still has everything in the picture: the card gets the new list kind by kind
	var till := Time.get_ticks_usec() + 600
	for r in 2:
		_hand_over(r, till)


## Fills the sets with the squares of forest that lie in their ring and in the picture.
func _gather(eye: Vector3, r: int, planes: Array) -> void:
	var out := {}
	var from: float = -1.0 if r == 0 else _reach[0]
	var to: float = _reach[r]
	var far := to + CELL
	var half := CELL * 0.71
	var more: float = SLACK[r] + 1.0
	for x in range(floori((eye.x - far) / CELL), floori((eye.x + far) / CELL) + 1):
		for z in range(floori((eye.z - far) / CELL), floori((eye.z + far) / CELL) + 1):
			var cell: Variant = _cells.get(Vector2i(x, z))
			if cell == null:
				continue
			var mid: Vector3 = cell.mid
			var d := Vector2(mid.x - eye.x, mid.z - eye.z).length()
			# The shader changes over tree by tree, so near the border it needs a little of both
			if d - half - more >= to or d + half + more <= from * 0.88:
				continue
			var hidden := false
			for p: Plane in planes:
				if p.distance_to(mid) > HIGH + 4.0 + SLACK[r] + d * 0.13:
					hidden = true
					break
			if hidden:
				continue
			for k: String in cell:
				if k != "mid":
					out.get_or_add(k, []).append(cell[k])
	_new[r] = {}
	for k: String in KINDS:
		_new[r][k] = out.get(k, [])


func _hand_over(r: int, till: int) -> void:
	for k: String in _new[r].keys():
		if Time.get_ticks_usec() > till:
			return
		var i: MultiMeshInstance3D = _sets[k + ["", "_mid"][r]]
		var all := PackedFloat32Array()
		for part: PackedFloat32Array in _new[r][k]:
			all.append_array(part)
		_new[r].erase(k)
		var n := all.size() / 12
		i.visible = n > 0
		if n == 0:
			continue
		if i.multimesh.instance_count < n:
			i.multimesh.instance_count = nearest_po2(n)
		all.resize(i.multimesh.instance_count * 12)
		i.multimesh.buffer = all
		i.multimesh.visible_instance_count = n


## Shadows stand square by square, each with its true bounds: every layer of the shadow map then draws only the trees that fall into it.
func _shadow(eye: Vector3, till: int) -> void:
	var far: float = _reach[3]
	var last := floori((eye.x + far) / CELL)
	while _column <= last:
		for z in range(floori((eye.z - far) / CELL), floori((eye.z + far) / CELL) + 1):
			var c := Vector2i(_column, z)
			if not _cells.has(c):
				continue
			var d := Vector2(_cells[c].mid.x - eye.x, _cells[c].mid.z - eye.z).length()
			if d < far:
				for k: String in _cells[c]:
					if k != "mid":
						_want[[c, k]] = true
						_throw(c, k, 0 if d < _reach[2] else 1)
		_column += 1
		if Time.get_ticks_usec() > till:
			return
	_column = NONE
	for key: Array in _thrown.keys():
		if not _want.has(key):
			_thrown[key].visible = false
			_spare.append(_thrown[key])
			_thrown.erase(key)


func _throw(c: Vector2i, k: String, coarse: int) -> void:
	var mesh: Mesh = _shades[k][coarse]
	var i: MultiMeshInstance3D = _thrown.get([c, k])
	if i and i.multimesh.mesh == mesh:
		return
	if i == null:
		i = _spare.pop_back() if not _spare.is_empty() else _instance(mesh)
		i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		i.visible = true
		_thrown[[c, k]] = i
	# Emptied first: to measure a full set with another mesh, the engine reads it back from the card, and everything waits for that
	var rows: PackedFloat32Array = _cells[c][k]
	i.multimesh.instance_count = 0
	i.multimesh.mesh = mesh
	i.multimesh.instance_count = rows.size() / 12
	i.multimesh.buffer = rows
