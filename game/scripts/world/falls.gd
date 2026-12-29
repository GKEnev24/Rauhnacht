class_name Falls
extends Node3D
## The Veil: a brook that does not freeze. It comes to the edge of the bank above the lake of Kaltental, falls into a basin half way down and
## from there into a pool, and runs out under the ice. The gorge is cut by tools/make_falls.py; places in it are given as there: t metres
## down the fall line, s across it. The bed, the light on it and the washed rock belong to the ground (terrain.gdshader).

const AT := Vector2(232.0, -222.0)
const WAY := Vector2(0.375343, 0.926887)
const BASIN := 36.6
const POOL := 0.7
const LAKE := 0.0
## Where the water leaves the top, and where it leaves the basin.
const EDGE := -14.6
const NOTCH := -2.4
const KEY := "veil"
const CHEST := Vector2(1.9, -1.2)

var wilds: Wilds
var _spray: Array[GPUParticles3D] = []
var _chest: Node3D


static func near(p: Vector3) -> bool:
	return Vector2(p.x - AT.x, p.z - AT.y).length_squared() < 5200.0


static func along(p: Vector3) -> Vector2:
	var d := Vector2(p.x - AT.x, p.z - AT.y)
	return Vector2(d.dot(WAY), d.x * WAY.y - d.y * WAY.x)


static func at(t: float, s: float, y := 0.0) -> Vector3:
	return Vector3(AT.x + WAY.x * t + WAY.y * s, y, AT.y + WAY.y * t - WAY.x * s)


## How far the brook runs beside the fall line, below the pool and above the edge.
static func bend(t: float) -> float:
	return 3.2 * sin((t - 20.0) * 0.16) * smoothstep(20.0, 30.0, t) if t > 0.0 else 2.4 * sin(t * 0.11 + 1.4) * (1.0 - smoothstep(-34.0, -16.0, t))


## How high the water stands here; far below everything where there is none.
static func level(land: Terrain, p: Vector3) -> float:
	var q := along(p)
	if absf(q.y) > 14.0 or q.x < -64.0 or q.x > 55.0:
		return -1e6
	if q.x < EDGE:
		var mid := at(q.x, bend(q.x))
		return land.height(mid.x, mid.z) + 0.42 if absf(q.y - bend(q.x)) < 3.0 else -1e6
	return BASIN if q.x < -1.5 else lerpf(POOL, LAKE, smoothstep(20.0, 52.0, q.x))


func _ready() -> void:
	var land := wilds.valley.terrain
	var white := Mats.shader("water", {"plunge": Vector2(at(4.4, 0).x, at(4.4, 0).z), "force": 1.0})
	_water(_pool(), white, true)
	var upper: ShaderMaterial = white.duplicate()
	upper.set_shader_parameter("plunge", Vector2(at(-11.6, 0).x, at(-11.6, 0).z))
	_water(_basin(), upper)
	var brook: ShaderMaterial = white.duplicate()
	brook.set_shader_parameter("force", 0.0)
	_water(_brook(20.2, 55.0, 3.4, func(t: float) -> float: return lerpf(POOL, LAKE, smoothstep(20.0, 52.0, t)) + 0.004), brook)
	_water(_brook(-62.0, EDGE + 0.3, 2.7, func(t: float) -> float: return level(land, at(minf(t, EDGE - 0.1), bend(t)))), brook)
	# The two falls, each of three sheets that leave the edge with different haste
	for q: Array in [[EDGE, level(land, at(EDGE - 0.2, bend(EDGE))), BASIN, 1.9, bend(EDGE)], [NOTCH, BASIN + 0.05, POOL, 2.5, 0.0]]:
		for i in 3:
			var m := MeshInstance3D.new()
			m.mesh = _sheet(q[0], q[1], q[2], q[3] * [1.0, 0.86, 0.66][i], q[4], [1.35, 1.75, 2.2][i], i)
			m.material_override = Mats.shader("fall", {"seed": 3.1 + i * 11.7 + q[1], "dense": [0.54, 0.40, 0.30][i]}).duplicate()
			m.material_override.render_priority = 1 + i
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(m)
	var ice := MeshInstance3D.new()
	ice.mesh = _curtains(land)
	ice.material_override = Mats.shader("curtain")
	add_child(ice)
	_stones()
	for q: Array in [[at(4.6, 0, POOL), 5.0, 70, 9.0], [at(-11.2, 0, BASIN), 3.4, 36, 6.0]]:
		_spray.append(_mist(q[0], q[1], q[2]))
		_spray.append(_drops(q[0], q[1], q[2] * 3))
		var f := FogVolume.new()
		f.size = Vector3(q[3] * 2.6, q[3] * 1.5, q[3] * 2.6)
		f.shape = RenderingServer.FOG_VOLUME_SHAPE_ELLIPSOID
		var air := FogMaterial.new()
		air.density = 0.022
		air.albedo = Color(0.86, 0.91, 0.96)
		air.edge_fade = 0.7
		f.material = air
		f.position = q[0] + Vector3.UP * 2.0
		add_child(f)
		var roar := Sound.emitter("loop_falls", -2.0 if q[1] > 4.0 else -7.0, 150.0)
		roar.position = q[0] + Vector3.UP
		add_child(roar)
	var here := at(CHEST.x, CHEST.y)
	here.y = land.height(here.x, here.z)
	_chest = wilds.valley.place("treasure_chest", here, atan2(WAY.x, WAY.y) + 0.25, 0.95, -1, 0.0, true, self)
	if Waysides.found(KEY):
		Waysides.lift(_chest, true)
	wilds.story.spot(here, "Open the chest", func() -> void:
		Game.state.finds.append(KEY)
		wilds.ways._open(_chest, 6, 15)
		wilds.story.moment("thing", here, ["Behind the Veil", "Where nobody looks", 8.0, Look.BONE, "spring", "Somebody has scratched a line into the rock behind the water, no higher than a child can reach: Here she does not hear us."]), 2.3, func() -> bool: return not Waysides.found(KEY) and wilds.ways._on_road())


func _process(_dt: float) -> void:
	var p := wilds.player.global_position
	var far := Vector2(p.x - AT.x, p.z - AT.y).length()
	for s in _spray:
		s.emitting = far < 160.0
	visible = far < 900.0
	if far < 75.0 and p.y > -50.0 and not KEY in Game.state.known:
		Waysides.know(KEY)
		wilds.story.moment("place", Vector3(AT.x, wilds.valley.terrain.height(AT.x, AT.y) + 8.0, AT.y), ["The Veil", "The water that does not freeze", 4.5, Look.BONE, "spring"])


# ---- Water ----

func _water(mesh: ArrayMesh, mat: ShaderMaterial, mirror := false) -> void:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if mirror:
		m.add_to_group("ice")
	add_child(m)


## A net of points over t and s. what(t, s) gives [place, current along t, current along s, foam].
static func _net(ts: Array, ss: Array, what: Callable) -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var idx := PackedInt32Array()
	var w := ss.size()
	for i in ts.size():
		for j in w:
			var q: Array = what.call(ts[i], ss[j])
			v.append(q[0])
			n.append(Vector3.UP)
			var f := Vector2(WAY.x * q[1] + WAY.y * q[2], WAY.y * q[1] - WAY.x * q[2]) / 4.0
			c.append(Color(clampf(f.x + 0.5, 0, 1), clampf(f.y + 0.5, 0, 1), clampf(q[3], 0, 1)))
			if i > 0 and j > 0:
				var a := i * w + j
				idx.append_array([a - w - 1, a - w, a, a - w - 1, a, a - 1])
	if (v[idx[1]] - v[idx[0]]).cross(v[idx[2]] - v[idx[0]]).y > 0.0:
		idx.reverse()
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


static func _steps(from: float, to: float, step: float) -> Array:
	var out := []
	for i in int(ceilf((to - from) / step)) + 1:
		out.append(minf(from + i * step, to))
	return out


## Away from where the fall strikes, and in the end all of it towards the way out.
static func _drive(t: float, s: float, hit: float, way_out: Vector2, reach: float) -> Array:
	var r := Vector2(t - hit, s)
	var d := r.length()
	var out := (way_out - Vector2(t, s)).normalized() * lerpf(0.25, 1.1, exp(-way_out.distance_to(Vector2(t, s)) / 3.0))
	var f := r / maxf(d, 0.6) * 1.7 * exp(-d / reach) + out
	return [f.x, f.y, 1.15 * exp(-pow(d / (reach * 0.62), 2.0))]


static func _pool() -> ArrayMesh:
	return _net(_steps(0.6, 20.3, 0.6), _steps(-12.0, 12.0, 0.6), func(t: float, s: float) -> Array:
		return [at(t, s, POOL)] + _drive(t, s, 4.4, Vector2(21, 0), 5.0))


static func _basin() -> ArrayMesh:
	return _net(_steps(-14.0, NOTCH + 0.3, 0.6), _steps(-8.0, 8.0, 0.6), func(t: float, s: float) -> Array:
		return [at(t, clampf(s, -2.3, 2.3) if t > -3.6 else s, BASIN)] + _drive(t, s, -11.6, Vector2(NOTCH, 0), 3.4))


static func _brook(from: float, to: float, half: float, high: Callable) -> ArrayMesh:
	return _net(_steps(from, to, 0.8), _steps(-half, half, 0.45), func(t: float, s: float) -> Array:
		var turn := (bend(t + 0.3) - bend(t - 0.3)) / 0.6
		var pace := 1.5 * (1.0 - 0.6 * absf(s) / half)
		return [at(t, bend(t) + s, high.call(t)), pace, pace * turn, 0.16 + 0.22 * maxf(sin(t * 1.9 + s * 1.3), 0.0)])


## A sheet that leaves the edge at a walk and then only falls: every row of it is a moment.
static func _sheet(t0: float, top: float, foot: float, half: float, mid: float, haste: float, n: int) -> ArrayMesh:
	const ROWS := 44
	const COLS := 18
	var v := PackedVector3Array()
	var nor := PackedVector3Array()
	var tan := PackedFloat32Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var idx := PackedInt32Array()
	var all := sqrt((top - foot) / 4.9)
	for i in ROWS + 1:
		var k := float(i) / ROWS
		var time := all * k
		for j in COLS + 1:
			var u := float(j) / COLS
			var s := (u - 0.5) * 2.0 * half * (1.0 + 0.38 * k)
			var bulge := 0.35 * cos((u - 0.5) * PI) + 0.22 * sin(u * 9.0 + n * 2.0) * k
			v.append(at(t0 - 0.5 + haste * time + bulge, mid * (1.0 - k) + s, top - 4.9 * time * time + 0.03))
			var down := Vector2(haste, -9.8 * maxf(time, 0.05)).normalized()
			nor.append(Vector3(WAY.x * -down.y, down.x, WAY.y * -down.y))
			tan.append_array([WAY.y, 0.0, -WAY.x, 1.0])
			uv.append(Vector2(s, time))
			uv2.append(Vector2(u, k))
			if i > 0 and j > 0:
				var a := i * (COLS + 1) + j
				idx.append_array([a - COLS - 2, a - COLS - 1, a, a - COLS - 2, a, a - 1])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = nor
	a[Mesh.ARRAY_TANGENT] = tan
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2
	a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


# ---- What stands round it ----

## Where the rock is at this height, looking up the gorge.
static func _wall(land: Terrain, s: float, y: float, from: float) -> float:
	var t := from
	while t > from - 22.0:
		var p := at(t, s)
		if land.height(p.x, p.z) >= y:
			return t
		t -= 0.2
	return t


## Ice on both sides of the water, grown down the rock.
static func _curtains(land: Terrain) -> ArrayMesh:
	const SIDES := 8
	var rng := RandomNumberGenerator.new()
	rng.seed = 24
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var idx := PackedInt32Array()
	for q: Array in [[POOL - 0.3, BASIN, 2.7, 7.5, 9.0, 120], [BASIN - 0.3, 67.0, 1.9, 5.0, -4.0, 70]]:
		for i: int in q[5]:
			var s := lerpf(q[2], q[3], pow(rng.randf(), 2.2)) * (1.0 if i % 2 else -1.0)
			var y := lerpf(q[0] + 3.0, q[1], pow(rng.randf(), 0.6))
			var long := minf(rng.randf_range(5.0, 20.0) * (1.25 - absf(s) / 10.0), y - q[0])
			var wide := minf(rng.randf_range(0.10, 0.42), long * 0.035)
			var rows := maxi(int(long / 0.55), 4)
			var turn := rng.randf() * TAU
			var last := INF
			for r in rows + 1:
				var k := float(r) / rows
				var here := y - long * k
				# Where the rock steps forward it lies on it; where it runs out flat below, the ice hangs free
				var t := minf(_wall(land, s, here, q[4]), last + 0.22)
				last = t
				var fat := wide * (1.0 - pow(k, 2.2)) * (1.0 + 0.30 * sin(here * 2.1 + turn) + 0.18 * sin(here * 5.3 + s)) 
				var mid := at(t + 0.12 - 0.7 * smoothstep(0.12, 0.0, k), s + 0.12 * sin(here * 0.8 + turn), here)
				for c in SIDES:
					var a := TAU * c / SIDES
					var d := Vector3(cos(a), 0, sin(a))
					v.append(mid + d * (fat + 0.01))
					n.append((d + Vector3.UP * 0.1).normalized())
					if r > 0:
						var b := v.size() - 1
						var e := b - c + (c + 1) % SIDES
						idx.append_array([b - SIDES, b, e - SIDES, e - SIDES, b, e])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


## Boulders that came down with the water: round the pool, in it, and along the brook.
func _stones() -> void:
	var land := wilds.valley.terrain
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var all := {2: []} # of Valley.ROCKS
	for q: Array in [[7.5, -8.2, 1.0], [10.5, 9.0, 1.25], [14.2, -8.6, 0.8], [16.6, 6.8, 1.1], [18.8, -4.4, 0.9], [19.4, 3.4, 0.55], [12.8, 4.6, 1.0], [5.0, 8.4, 0.9], [4.2, -7.4, 0.8],
		[25.0, -1.6, 0.6], [28.5, 5.6, 0.7], [33.0, 0.4, 0.55], [37.5, 3.6, 0.8], [43.0, 1.3, 0.7], [-6.0, 5.6, 0.7], [-9.5, -5.6, 0.8]]:
		var p := at(q[0], q[1])
		p.y = land.height(p.x, p.z) - 0.12
		all[2].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * q[2] * rng.randf_range(0.85, 1.15)), p))
	wilds.valley.lay(all, self)


func _mist(where: Vector3, r: float, amount: int) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = 3.4
	p.preprocess = 3.0
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-14, -2, -14), Vector3(28, 16, 28))
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	m.emission_ring_axis = Vector3.UP
	m.emission_ring_radius = r * 0.55
	m.emission_ring_inner_radius = 0.0
	m.emission_ring_height = 0.6
	m.direction = Vector3(WAY.x, 0.9, WAY.y)
	m.spread = 50.0
	m.initial_velocity_min = 0.5
	m.initial_velocity_max = 1.9
	m.gravity = Vector3(0.10, -0.10, 0.14)
	m.scale_min = 0.7
	m.scale_max = 1.7
	m.angle_max = 360.0
	m.color_ramp = Mats.ramp([Color(0.50, 0.55, 0.60, 0.0), Color(0.50, 0.55, 0.60, 0.11), Color(0.50, 0.55, 0.60, 0.06), Color(0.50, 0.55, 0.60, 0.0)])
	p.process_material = m
	var q := QuadMesh.new()
	q.size = Vector2.ONE * r * 0.62
	q.material = Mats.haze()
	p.draw_pass_1 = q
	p.position = where + Vector3.UP * 0.5
	add_child(p)
	return p


func _drops(where: Vector3, r: float, amount: int) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = 0.9
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-8, -2, -8), Vector3(16, 8, 16))
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	m.emission_ring_axis = Vector3.UP
	m.emission_ring_radius = r * 0.45
	m.emission_ring_inner_radius = 0.0
	m.emission_ring_height = 0.1
	m.direction = Vector3.UP
	m.spread = 42.0
	m.initial_velocity_min = 1.4
	m.initial_velocity_max = 4.2
	m.scale_min = 0.5
	m.scale_max = 1.6
	m.color_ramp = Mats.ramp([Color(0.62, 0.68, 0.72, 0.85), Color(0.62, 0.68, 0.72, 0.0)])
	p.process_material = m
	var q := QuadMesh.new()
	q.size = Vector2(0.030, 0.030)
	q.material = Mats.shader("clod_powder")
	p.draw_pass_1 = q
	p.position = where + Vector3.UP * 0.05
	add_child(p)
	return p
