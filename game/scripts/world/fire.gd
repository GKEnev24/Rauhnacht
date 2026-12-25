class_name Fire
extends Node3D
## Flames with their light, embers and smoke: torches, camp fires, candles, burning houses.

const LOGS := 8
var energy := 3.0
## How much of the day is about: by the sun a fire lights little (set by Atmosphere).
static var sun := 0.0
var _light: OmniLight3D
var _cards: Array[MeshInstance3D] = []
var _seed := randf() * 100.0
static var _quad: QuadMesh


static func make(parent: Node, at: Vector3, size := 0.4, energy_ := 3.0, reach := 11.0, shadow := false, embers := false, color := Color("ff9a4a")) -> Fire:
	var f := Fire.new()
	f.energy = energy_ * (1.15 if size > 1.2 else (2.0 if size > 0.55 else (0.62 if size < 0.1 else 1.05)))
	parent.add_child(f)
	if size > 0.55:
		f.add_to_group("fires")
	f.position = at
	if _quad == null:
		_quad = QuadMesh.new()
		_quad.size = Vector2(1, 2)
		_quad.center_offset = Vector3(0, 0.94, 0)
	# A small fire is one clean flame, a large one several that burn into each other
	var big := size > 0.55
	for i in (3 if size > 0.75 else 1):
		var m := MeshInstance3D.new()
		m.mesh = _quad
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.scale = Vector3.ONE * size * (1.7 if big else 2.1) * (1.0 - i * 0.2)
		m.position = Vector3(randf_range(-0.35, 0.35), 0, randf_range(-0.35, 0.35)) * size * (1.0 if i > 0 else 0.0)
		m.visibility_range_end = 220.0
		m.material_override = _look(big, color, size < 0.1)
		f.add_child(m)
		f._cards.append(m)
	if big:
		var air := MeshInstance3D.new()
		air.mesh = _quad
		air.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		air.scale = Vector3(1.5, 1.7, 1.0) * size
		air.position.y = size * 1.3
		air.visibility_range_end = 30.0
		if not _looks.has("air"):
			_looks["air"] = Mats.shader("shimmer")
		air.material_override = _looks["air"]
		f.add_child(air)
	# A fire on the ground needs something to burn
	if embers and size > 0.45 and size < 1.6:
		var wood := Mats.weapon("firewood")
		wood.scale = Vector3.ONE * maxf(size, 0.6)
		wood.position.y = -0.1
		wood.rotation.y = randf() * TAU
		for m: Node in [wood] + wood.find_children("*", "MeshInstance3D", true, false):
			if m is MeshInstance3D:
				m.layers = LOGS
		f.add_child(wood)
		# Nobody walks through it; low enough for the camera to look over
		var wall := StaticBody3D.new()
		var ring := CollisionShape3D.new()
		ring.shape = CylinderShape3D.new()
		ring.shape.radius = size * 0.75
		ring.shape.height = 1.4
		ring.position.y = 0.2
		wall.collision_mask = 0
		wall.add_child(ring)
		f.add_child(wall)
		var bed := OmniLight3D.new()
		bed.light_color = Color(1.0, 0.36, 0.10)
		bed.light_energy = 1.3
		bed.omni_range = size * 2.6
		bed.light_specular = 0.0
		bed.light_cull_mask = LOGS
		bed.light_volumetric_fog_energy = 0.0
		bed.position.y = size * 0.5
		bed.distance_fade_enabled = true
		bed.distance_fade_begin = 40.0
		f.add_child(bed)
	if energy_ > 0.0:
		var l := OmniLight3D.new()
		l.omni_range = reach * (1.35 if big else 1.0)
		# A candle or a torch must not burn a white spot into the table or the snow beside it
		l.omni_attenuation = 1.25 if big else (0.55 if size < 0.1 else 0.85)
		# What a fire casts is paler than the flame itself; under a roof the air is thin enough to see across
		l.light_color = color.lerp(Color.WHITE, 0.22)
		l.light_size = 0.12
		# A candle stands so close to the table that its shine would be a white blot
		l.light_specular = 0.0 if size < 0.1 else 0.08
		l.light_cull_mask = 0xFFFFF & ~LOGS
		l.shadow_enabled = shadow
		l.shadow_bias = 0.08
		l.distance_fade_enabled = true
		l.distance_fade_begin = 75.0
		l.distance_fade_length = 25.0
		l.distance_fade_shadow = 32.0
		l.light_volumetric_fog_energy = 0.55 if parent.is_inside_tree() and f.global_position.y < -150.0 else 1.2
		l.position.y = size * 0.9
		f.add_child(l)
		f._light = l
	if embers:
		f.add_child(_embers(size))
		f.add_child(_smoke(size))
	return f


static var _looks := {}


## Blue or green: no fire that wood makes.
static func strange(color: Color) -> bool:
	return color.b > color.r or color.g > color.r


static func _look(big: bool, color: Color, still: bool) -> ShaderMaterial:
	var key := "%s%s%s" % [big, still, color if strange(color) else ""]
	if not _looks.has(key):
		_looks[key] = Mats.shader("flame_strange" if strange(color) else ("flame_pyre" if big else "flame_torch"), {"film": load("res://assets/fx/fire.png"), "pyre": 1.0 if big else 0.0, "cold": 1.0 if strange(color) else 0.0, "tint": color, "still": 1.0 if still else 0.0})
	return _looks[key]


static func _embers(size: float) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 34
	p.lifetime = 2.6
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-5, -1, -5), Vector3(10, 10, 10))
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.emission_sphere_radius = 0.35 * size
	m.direction = Vector3.UP
	m.spread = 24.0
	m.initial_velocity_min = 0.8 * size + 0.4
	m.initial_velocity_max = 2.2 * size + 0.6
	m.gravity = Vector3(0.5, 0.5, 0)
	m.scale_min = 0.4
	m.turbulence_enabled = true
	m.turbulence_noise_strength = 1.4
	m.color_ramp = Mats.ramp([Color(6, 3.2, 1.0, 1), Color(5, 1.4, 0.3, 1), Color(1, 0.1, 0, 0)])
	p.process_material = m
	var q := QuadMesh.new()
	q.size = Vector2(0.028, 0.028)
	q.material = Mats.shader("ember")
	p.draw_pass_1 = q
	return p


static func _smoke(size: float) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 14
	p.lifetime = 4.5
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-6, -1, -6), Vector3(12, 16, 12))
	p.position.y = size * 1.3
	var m := ParticleProcessMaterial.new()
	m.direction = Vector3.UP
	m.spread = 9.0
	m.initial_velocity_min = 0.8
	m.initial_velocity_max = 1.4
	m.gravity = Vector3(0.35, 0.12, 0.1)
	m.scale_min = 0.6 * size
	m.scale_max = 1.2 * size
	var c := CurveTexture.new()
	c.curve = Curve.new()
	c.curve.add_point(Vector2(0, 0.35))
	c.curve.add_point(Vector2(1, 1))
	m.scale_curve = c
	m.angle_max = 360.0
	m.color_ramp = Mats.ramp([Color(0.10, 0.07, 0.06, 0.0), Color(0.10, 0.09, 0.09, 0.22), Color(0.10, 0.10, 0.12, 0.0)])
	p.process_material = m
	var q := QuadMesh.new()
	q.size = Vector2(3, 3)
	q.material = Mats.shader("smoke")
	p.draw_pass_1 = q
	return p


func _process(_dt: float) -> void:
	if _light:
		var t := Time.get_ticks_msec() * 0.001 + _seed
		_light.light_energy = energy * (1.0 - 0.72 * sun) * (1.0 + 0.10 * sin(t * 11.0) * sin(t * 6.3) + 0.06 * sin(t * 23.0))
