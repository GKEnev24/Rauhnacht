class_name Terrain
extends Node3D
## The valley floor: height data, the rings of ground around the camera, collision, and tracks in the snow.

const N := 1537
const HALF := 768.0
## Rings of ground, each twice as coarse as the one inside it. The finest is small enough to hold a footprint.
const LEVELS := 8
const FINEST := 0.125
const TRAIL := 768
const TRAIL_M := 64.0

var heights: PackedFloat32Array
var material: ShaderMaterial
var _rings: Array[MeshInstance3D] = []
var _trail: Image
var _trail_tex: ImageTexture
## Snow that the wind drives over the ground near the eye.
var _drift := MeshInstance3D.new()
var _dirty := false
var _last_cell := Vector2i(99999, 0)


func _ready() -> void:
	heights = FileAccess.get_file_as_bytes("res://assets/land/height.bin").to_float32_array()
	var img := Image.create_from_data(N, N, false, Image.FORMAT_RF, heights.to_byte_array())
	_trail = Image.create(TRAIL, TRAIL, false, Image.FORMAT_R8)
	_trail_tex = ImageTexture.create_from_image(_trail)
	material = Mats.shader("terrain", {"height_tex": ImageTexture.create_from_image(img), "mask_tex": load("res://assets/land/mask.png"), "trail_tex": _trail_tex, "snow_c": Mats.tex("snow"), "snow_n": Mats.tex("snow", "n")})
	var way := Image.create_from_data(N, N, false, Image.FORMAT_RGH, FileAccess.get_file_as_bytes("res://assets/land/road.bin"))
	material.set_shader_parameter("road_tex", ImageTexture.create_from_image(way))
	for n: String in ["mud", "needles", "patchy", "cobble"]:
		for k: String in ["c", "n", "r"]:
			material.set_shader_parameter("%s_%s" % [n, k], Mats.tex(n, k))
	for k: String in ["c", "n", "r"]:
		material.set_shader_parameter("rock_" + k, Mats.tex("cliff", k))
	for level in LEVELS:
		var m := MeshInstance3D.new()
		var cell := FINEST * pow(2.0, level)
		m.mesh = _ring(cell, level > 0)
		var mat: ShaderMaterial = material.duplicate()
		mat.set_shader_parameter("cell", cell)
		mat.set_shader_parameter("trail_tex", _trail_tex)
		m.material_override = mat
		m.custom_aabb = AABB(Vector3(-64 * cell, -20, -64 * cell), Vector3(128 * cell, 500, 128 * cell))
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if level in [3, 4] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
		_rings.append(m)
	var shape := HeightMapShape3D.new()
	shape.map_width = N
	shape.map_depth = N
	shape.map_data = heights
	var c := CollisionShape3D.new()
	c.shape = shape
	var b := StaticBody3D.new()
	b.collision_mask = 0
	b.add_child(c)
	# Whoever climbs over the crests goes no further than this. The rooms and towns elsewhere in the world lie well outside
	for side: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		var end := BoxShape3D.new()
		end.size = Vector3(8.0 if side.x else 2.0 * HALF, 700.0, 8.0 if side.z else 2.0 * HALF)
		var w := CollisionShape3D.new()
		w.shape = end
		w.position = side * (HALF - 20.0) + Vector3.UP * 300.0
		b.add_child(w)
	add_child(b)
	_hide_behind_hills()
	_drift.mesh = _ring(0.6, false)
	_drift.material_override = Mats.shader("drift", {"height_tex": material.get_shader_parameter("height_tex"), "mask_tex": load("res://assets/land/mask.png")})
	_drift.custom_aabb = AABB(Vector3(-40, -50, -40), Vector3(80, 900, 80))
	_drift.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_drift)


## A coarse copy of the land, a little below the real one: whatever lies wholly behind it is not drawn at all.
func _hide_behind_hills() -> void:
	const STEP := 16
	const SIDE := (N - 1) / STEP + 1
	var v := PackedVector3Array()
	var idx := PackedInt32Array()
	for z in SIDE:
		for x in SIDE:
			var low := INF
			for a in range(maxi(z * STEP - STEP, 0), mini(z * STEP + STEP, N - 1) + 1, 4):
				for b in range(maxi(x * STEP - STEP, 0), mini(x * STEP + STEP, N - 1) + 1, 4):
					low = minf(low, heights[a * N + b])
			v.append(Vector3(x * STEP - HALF, low - 1.0, z * STEP - HALF))
			if x < SIDE - 1 and z < SIDE - 1:
				var i := z * SIDE + x
				idx.append_array([i, i + 1, i + SIDE, i + 1, i + SIDE + 1, i + SIDE])
	var hills := ArrayOccluder3D.new()
	hills.set_arrays(v, idx)
	var o := OccluderInstance3D.new()
	o.occluder = hills
	add_child(o)


func _ring(cell: float, hollow: bool) -> ArrayMesh:
	var v := PackedVector3Array()
	var idx := PackedInt32Array()
	for z in range(-64, 65):
		for x in range(-64, 65):
			v.append(Vector3(x * cell, 0, z * cell))
	for z in range(-64, 64):
		for x in range(-64, 64):
			if hollow and x >= -30 and x < 30 and z >= -30 and z < 30:
				continue
			var i := (z + 64) * 129 + x + 64
			idx.append_array([i, i + 1, i + 129, i + 1, i + 130, i + 129])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


func height(x: float, z: float) -> float:
	var fx := clampf(x + HALF, 0.0, N - 2.0)
	var fz := clampf(z + HALF, 0.0, N - 2.0)
	var ix := int(fx)
	var iz := int(fz)
	fx -= ix
	fz -= iz
	var i := iz * N + ix
	return lerpf(lerpf(heights[i], heights[i + 1], fx), lerpf(heights[i + N], heights[i + N + 1], fx), fz)


## Where feet stand: on the ground, or on the ice of the lake above its bed.
func ground(p: Vector3) -> Vector3:
	var y := height(p.x, p.z)
	return Vector3(p.x, maxf(y, 0.03) if Vector2(p.x - 330.0, p.z - 20.0).length() < 190.0 else y, p.z)


func _process(_dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	visible = cam.global_position.y > -100.0
	_drift.visible = Game.settings.quality >= 1
	_drift.position = Vector3(snappedf(cam.global_position.x, 0.6), 0, snappedf(cam.global_position.z, 0.6))
	for i in _rings.size():
		var s := FINEST * 2.0 * pow(2.0, i)
		_rings[i].position = Vector3(snappedf(cam.global_position.x, s), 0, snappedf(cam.global_position.z, s))
	# Wipe old tracks from the strip that wraps round ahead of the camera
	var here := Vector2i(floori(cam.global_position.x), floori(cam.global_position.z))
	if here != _last_cell:
		var per := TRAIL / TRAIL_M
		var far := int(TRAIL_M / 2)
		for d: int in [here.x + far, here.x - far]:
			_trail.fill_rect(Rect2i(int(posmod(d, int(TRAIL_M)) * per), 0, int(per), TRAIL), Color.BLACK)
		for d: int in [here.y + far, here.y - far]:
			_trail.fill_rect(Rect2i(0, int(posmod(d, int(TRAIL_M)) * per), TRAIL, int(per)), Color.BLACK)
		_last_cell = here
	if _dirty:
		_trail_tex.update(_trail)
		_dirty = false


## Presses a mark into the snow. r is in metres; long stretches it along dir.
func press(at: Vector3, r := 0.14, depth := 0.9, dir := Vector3.FORWARD, long := 1.9) -> void:
	var per := TRAIL / TRAIL_M
	var c := Vector2(at.x, at.z) * per
	var d := Vector2(dir.x, dir.z).normalized()
	var reach := int(r * long * per) + 2
	for y in range(-reach, reach + 1):
		for x in range(-reach, reach + 1):
			var q := Vector2(x, y)
			var l := Vector2(q.dot(d) / long, q.cross(d)).length() / (r * per)
			var k := clampf(1.35 - l, 0.0, 1.0) * depth
			if k > 0.0:
				var px := posmod(int(c.x) + x, TRAIL)
				var py := posmod(int(c.y) + y, TRAIL)
				_trail.set_pixel(px, py, Color(maxf(_trail.get_pixel(px, py).r, k), 0, 0))
	_dirty = true
