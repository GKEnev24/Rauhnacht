class_name Terrain
extends Node3D
## The valley floor: height data, the rings of ground around the camera, collision, and tracks in the snow.

const N := 1537
const HALF := 768.0
## Over so many metres the valley's edge passes into the country round it; land.gdshaderinc has the same number.
const SEAM := 32.0
## The country round it: samples across and down, metres between them, and half of the whole.
const WIDE := Vector2i(3841, 3841)
const COARSE := 8.0
const LIMIT := Vector2(15360.0, 15360.0)
const SMALL := 512
## Rings of ground, each twice as coarse as the one inside it. The finest is small enough to hold a footprint.
const LEVELS := 8
const FINEST := 0.125
const TRAIL := 768
const TRAIL_M := 64.0

var heights: PackedFloat32Array
var _far: PackedFloat32Array
var _wild: PackedByteArray
var _small: PackedFloat32Array
var _mask: Image
## Frozen water: x, z, half width, half length, height of the ice.
var lakes: Array = [[330.0, 20.0, 190.0, 190.0, 0.0]]
## What every shader is told that needs to know the lie of the land.
static var land := {}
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
	var way := Image.create_from_data(N, N, false, Image.FORMAT_RGH, FileAccess.get_file_as_bytes("res://assets/land/road.bin"))
	var far := Image.create_from_data(WIDE.x, WIDE.y, false, Image.FORMAT_RH, FileAccess.get_file_as_bytes("res://assets/land/wide_h.bin"))
	var wild_ := Image.new()
	wild_.load_png_from_buffer(FileAccess.get_file_as_bytes("res://assets/land/wide_m.bin"))
	_wild = wild_.get_data()
	_small = FileAccess.get_file_as_bytes("res://assets/land/detail.bin").to_float32_array()
	land = {"height_tex": ImageTexture.create_from_image(img), "mask_tex": load("res://assets/land/mask.png"), "road_tex": ImageTexture.create_from_image(way), "wide_tex": ImageTexture.create_from_image(far),
		"wide_mask": ImageTexture.create_from_image(wild_), "detail_tex": ImageTexture.create_from_image(Image.create_from_data(SMALL, SMALL, false, Image.FORMAT_RF, _small.to_byte_array()))}
	_mask = (land.mask_tex as Texture2D).get_image()
	if _mask.is_compressed():
		_mask.decompress()
	far.convert(Image.FORMAT_RF)
	_far = far.get_data().to_float32_array()
	_trail = Image.create(TRAIL, TRAIL, false, Image.FORMAT_R8)
	_trail_tex = ImageTexture.create_from_image(_trail)
	material = Mats.shader("terrain", land.merged({"trail_tex": _trail_tex, "snow_c": Mats.tex("snow"), "snow_n": Mats.tex("snow", "n"), "snow_r": Mats.tex("snow", "r")}))
	for n: String in ["mud", "needles", "patchy", "cobble", "gravel"]:
		for k: String in ["c", "n", "r"] if n != "gravel" else ["c", "n"]:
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
		m.custom_aabb = AABB(Vector3(-64 * cell, -20, -64 * cell), Vector3(128 * cell, 1800, 128 * cell))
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
	add_child(b)
	_hide_behind_hills()
	_drift.mesh = _ring(0.6, false)
	_drift.material_override = Mats.shader("drift", land)
	_drift.custom_aabb = AABB(Vector3(-40, -50, -40), Vector3(80, 1800, 80))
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
	var out := maxf(absf(x), absf(z)) - HALF
	if out <= 0.0:
		return _near(x, z)
	if out >= SEAM:
		return _wide(x, z)
	return lerpf(_near(x, z), _wide(x, z), smoothstep(0.0, SEAM, out))


## The same sum as wide_height() in land.gdshaderinc: a smooth curve through the coarse samples, and the small shapes on top.
func _wide(x: float, z: float) -> float:
	var cx := clampf((x + LIMIT.x) / COARSE, 1.0, WIDE.x - 2.001)
	var cz := clampf((z + LIMIT.y) / COARSE, 1.0, WIDE.y - 2.001)
	var ix := int(cx)
	var iz := int(cz)
	var f := cx - ix
	var g := cz - iz
	var a := f * f
	var b := a * f
	var x0 := (1.0 - f) * (1.0 - f) * (1.0 - f) / 6.0
	var x1 := (4.0 - 6.0 * a + 3.0 * b) / 6.0
	var x3 := b / 6.0
	var x2 := 1.0 - x0 - x1 - x3
	a = g * g
	b = a * g
	var z0 := (1.0 - g) * (1.0 - g) * (1.0 - g) / 6.0
	var z1 := (4.0 - 6.0 * a + 3.0 * b) / 6.0
	var z3 := b / 6.0
	var i := (iz - 1) * WIDE.x + ix - 1
	var y := z0 * (_far[i] * x0 + _far[i + 1] * x1 + _far[i + 2] * x2 + _far[i + 3] * x3)
	i += WIDE.x
	y += z1 * (_far[i] * x0 + _far[i + 1] * x1 + _far[i + 2] * x2 + _far[i + 3] * x3)
	i += WIDE.x
	y += (1.0 - z0 - z1 - z3) * (_far[i] * x0 + _far[i + 1] * x1 + _far[i + 2] * x2 + _far[i + 3] * x3)
	i += WIDE.x
	y += z3 * (_far[i] * x0 + _far[i + 1] * x1 + _far[i + 2] * x2 + _far[i + 3] * x3)
	var k := (iz * WIDE.x + ix) * 4 + 2
	var l := k + WIDE.x * 4
	var crag := lerpf(lerpf(_wild[k], _wild[k + 4], f), lerpf(_wild[l], _wild[l + 4], f), g) / 255.0
	var road := lerpf(lerpf(_wild[k + 1], _wild[k + 5], f), lerpf(_wild[l + 1], _wild[l + 5], f), g) / 255.0
	var rough := (0.9 + 13.0 * maxf(crag * 2.0 - 1.01, 0.0)) * smoothstep(0.30, 0.49, crag) * (0.08 + 0.92 * smoothstep(0.06, 0.28, road))
	var sx := x - 0.5
	var sz := z - 0.5
	var jx := floori(sx)
	var jz := floori(sz)
	f = sx - jx
	g = sz - jz
	var r0 := posmod(jz, SMALL) * SMALL
	var r1 := posmod(jz + 1, SMALL) * SMALL
	jx = posmod(jx, SMALL)
	var j1 := posmod(jx + 1, SMALL)
	return y + rough * lerpf(lerpf(_small[r0 + jx], _small[r0 + j1], f), lerpf(_small[r1 + jx], _small[r1 + j1], f), g)


## Outside the valley: road with a sign, forest, water and crags, road without a sign.
func wild(x: float, z: float) -> Color:
	var i := (clampi(roundi((z + LIMIT.y) / COARSE), 0, WIDE.y - 1) * WIDE.x + clampi(roundi((x + LIMIT.x) / COARSE), 0, WIDE.x - 1)) * 4
	return Color8(_wild[i], _wild[i + 1], _wild[i + 2], _wild[i + 3])


## Trodden, shaded by trees, near water: anywhere.
func ways(x: float, z: float) -> Color:
	if maxf(absf(x), absf(z)) < HALF:
		return _mask.get_pixel(clampi(int(x + HALF), 0, N - 1), clampi(int(z + HALF), 0, N - 1))
	var k := wild(x, z)
	var road := k.a * 63.75
	return Color(1.0 - smoothstep(1.5, 5.0, road), smoothstep(0.25, 0.75, k.g), clampf(1.0 - k.b * 2.0, 0.0, 1.0))


## Heights a metre apart for a square of ground.
func patch(corner: Vector2i, side: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(side * side)
	for z in side:
		for x in side:
			out[z * side + x] = height(corner.x + x, corner.y + z)
	return out


func _near(x: float, z: float) -> float:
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
	for l: Array in lakes:
		if Vector2((p.x - l[0]) / l[2], (p.z - l[1]) / l[3]).length() < 1.0:
			return Vector3(p.x, maxf(y, l[4] + 0.03), p.z)
	return Vector3(p.x, y, p.z)


## How deep one stands in running water.
func depth(p: Vector3) -> float:
	return maxf(Falls.level(self, p) - height(p.x, p.z), 0.0) if Falls.near(p) else 0.0


## Whether these feet stand on ice.
func on_ice(p: Vector3) -> bool:
	for l: Array in lakes:
		if p.y < l[4] + 0.35 and Vector2((p.x - l[0]) / l[2], (p.z - l[1]) / l[3]).length() < 1.0:
			return true
	return false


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
