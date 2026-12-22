class_name Terrain
extends StaticBody3D
## Loads the baked heightmap, builds chunked meshes and a matching collision shape.

const CHUNK := 40

var n: int
var origin: Vector2
var _h: PackedFloat32Array
var _ground: Image


func build(layout: Dictionary) -> void:
	n = int(layout.n)
	origin = Vector2(layout.x0, layout.z0)
	_h = FileAccess.get_file_as_bytes("res://assets/world/height.bin").to_float32_array()
	assert(_h.size() == (n + 1) * (n + 1))
	var tex: Texture2D = load("res://assets/world/ground.png")
	_ground = tex.get_image()
	if _ground.is_compressed():
		_ground.decompress()
	var mat := Assets.shader("terrain", {
		"ground": tex, "origin": origin, "size": float(n), "snow_n": Assets.texture("snow", "n"),
		"packed_a": Assets.texture("packed", "a"), "packed_n": Assets.texture("packed", "n"),
		"rock_a": Assets.texture("rock", "a"), "rock_n": Assets.texture("rock", "n")})
	var normals := PackedVector3Array()
	normals.resize(_h.size())
	var w := n + 1
	for z in w:
		for x in w:
			var i := z * w + x
			var dx := _h[i + 1 if x < n else i] - _h[i - 1 if x > 0 else i]
			var dz := _h[i + w if z < n else i] - _h[i - w if z > 0 else i]
			normals[i] = Vector3(-dx, 2.0, -dz).normalized()
	for cz in n / CHUNK:
		for cx in n / CHUNK:
			_chunk(cx * CHUNK, cz * CHUNK, normals, mat)
	var shape := HeightMapShape3D.new()
	shape.map_width = w
	shape.map_depth = w
	shape.map_data = _h
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = Vector3(origin.x + n / 2.0, 0, origin.y + n / 2.0)
	add_child(cs)


func _chunk(x0: int, z0: int, normals: PackedVector3Array, mat: Material) -> void:
	var verts := PackedVector3Array()
	var nrm := PackedVector3Array()
	var uvs := PackedVector2Array()
	var tan := PackedFloat32Array()
	var idx := PackedInt32Array()
	var w := n + 1
	for z in range(z0, z0 + CHUNK + 1):
		for x in range(x0, x0 + CHUNK + 1):
			var i := z * w + x
			verts.append(Vector3(origin.x + x, _h[i], origin.y + z))
			nrm.append(normals[i])
			uvs.append(Vector2(x, z))
			tan.append_array([1.0, 0.0, 0.0, 1.0])
	var c := CHUNK + 1
	for z in CHUNK:
		for x in CHUNK:
			var a := z * c + x
			# Alternate the diagonal to match the collision shape's triangles closely.
			idx.append_array([a, a + 1, a + c, a + 1, a + c + 1, a + c])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = nrm
	arr[Mesh.ARRAY_TANGENT] = tan
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.mesh = m
	add_child(mi)


func height(x: float, z: float) -> float:
	var fx := clampf(x - origin.x, 0.0, n - 0.001)
	var fz := clampf(z - origin.y, 0.0, n - 0.001)
	var i := int(fz) * (n + 1) + int(fx)
	var u := fx - int(fx)
	var v := fz - int(fz)
	return lerpf(lerpf(_h[i], _h[i + 1], u), lerpf(_h[i + n + 1], _h[i + n + 2], u), v)


func on_ground(x: float, z: float) -> Vector3:
	return Vector3(x, height(x, z), z)


func normal(x: float, z: float) -> Vector3:
	return Vector3(height(x - 0.5, z) - height(x + 0.5, z), 1.0, height(x, z - 0.5) - height(x, z + 0.5)).normalized()


## r = path, a = how far outside the playable valley (1 = 50 m).
func ground(x: float, z: float) -> Color:
	return _ground.get_pixel(clampi(int(x - origin.x), 0, n), clampi(int(z - origin.y), 0, n))
