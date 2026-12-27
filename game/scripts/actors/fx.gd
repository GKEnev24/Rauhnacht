class_name Fx
## Short-lived effects: blood, sparks, snow, shock rings, stains, light.

static var _mat := {}


static func _burst(parent: Node, at: Vector3, key: String, n: int, life: float, setup: Callable) -> void:
	var p := GPUParticles3D.new()
	p.amount = n
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = 0.92
	if key == "blood" or key.begins_with("sparks"):
		p.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Y_TO_VELOCITY
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not _mat.has(key):
		var m := ParticleProcessMaterial.new()
		var q := QuadMesh.new()
		setup.call(m, q)
		_mat[key] = [m, q]
	p.process_material = _mat[key][0]
	p.draw_pass_1 = _mat[key][1]
	p.finished.connect(p.queue_free)
	parent.add_child(p)
	p.global_position = at
	p.emitting = true


## Every effect once, deep under the ground while the screen is still black: the graphics card builds each the first time it is asked for,
## and that must not happen at the first blow.
static func warm(parent: Node3D) -> void:
	var at := Vector3(0, -400, 0)
	blood(parent, at, Vector3.FORWARD)
	chips(parent, at, Vector3.UP)
	sear(parent, at, false)
	sparks(parent, at)
	snow(parent, at)
	kick(parent, at, Vector3.FORWARD)
	shed(parent, at)
	heap(parent, at, Vector3.UP, 1.0, 0.1)
	ring(parent, at, 1.0, Color.BLACK)
	spikes(parent, at, 1.0, 1, "ice_clear", 0.1)


static func blood(parent: Node3D, at: Vector3, dir: Vector3, amount := 1.0) -> void:
	var root := parent.get_tree().current_scene
	var d := Vector3(dir.x, 0.35, dir.z).normalized()
	var p := Node3D.new()
	root.add_child(p)
	p.global_position = at
	if absf(d.dot(Vector3.UP)) < 0.99:
		p.look_at(at + d)
	_burst(p, at, "blood", int(34 * amount), 0.75, func(m: ParticleProcessMaterial, q: QuadMesh) -> void:
		m.direction = Vector3(0, 0, -1)
		m.spread = 28.0
		m.initial_velocity_min = 1.5
		m.initial_velocity_max = 6.5
		m.gravity = Vector3(0, -11, 0)
		m.scale_min = 0.3
		m.scale_max = 1.3
		m.color_ramp = Mats.ramp([Color(0.20, 0.006, 0.004, 1), Color(0.12, 0.003, 0.002, 0.9), Color(0.08, 0, 0, 0)])
		q.size = Vector2(0.075, 0.075)
		q.material = Mats.shader("blood"))
	p.get_tree().create_timer(1.6).timeout.connect(p.queue_free)
	stain(root, at + d * randf_range(0.4, 1.3), randf_range(0.5, 1.1) * amount)


static func _splat() -> Texture2D:
	if not _mat.has("splat"):
		var img := Image.create(128, 128, true, Image.FORMAT_RGBA8)
		var n := FastNoiseLite.new()
		n.frequency = 0.035
		for y in 128:
			for x in 128:
				var u := Vector2(x - 64, y - 64) / 64.0
				var r := u.length() + n.get_noise_2d(x, y) * 0.75 + n.get_noise_2d(x * 3.0, y * 3.0) * 0.25
				img.set_pixel(x, y, Color(0.16, 0.004, 0.003, smoothstep(0.55, 0.38, r) * smoothstep(1.0, 0.85, u.length()) * 0.93))
		img.generate_mipmaps()
		_mat["splat"] = ImageTexture.create_from_image(img)
	return _mat["splat"]


static func stain(root: Node, at: Vector3, size: float) -> void:
	var stains := root.get_tree().get_nodes_in_group("stain")
	if stains.size() > 46:
		stains[0].queue_free()
	var d := Decal.new()
	d.texture_albedo = _splat()
	d.size = Vector3(size * 1.6, 3.0, size * 1.6)
	d.upper_fade = 0.02
	d.lower_fade = 0.02
	d.normal_fade = 0.6 # it lies on the ground and does not run up walls
	d.cull_mask = 1
	d.distance_fade_enabled = true
	d.distance_fade_begin = 40.0
	d.add_to_group("stain")
	root.add_child(d)
	d.global_position = at + Vector3.DOWN * 0.9
	d.rotation.y = randf() * TAU


static func sparks(parent: Node3D, at: Vector3, color := Color(5, 3, 1.2)) -> void:
	_burst(parent.get_tree().current_scene, at, "sparks%s" % color, 30, 0.45, func(m: ParticleProcessMaterial, q: QuadMesh) -> void:
		m.direction = Vector3.UP
		m.spread = 90.0
		m.initial_velocity_min = 2.5
		m.initial_velocity_max = 8.0
		m.gravity = Vector3(0, -9, 0)
		m.scale_min = 0.3
		m.color_ramp = Mats.ramp([color, color * 0.6, Color(0.3, 0.05, 0, 0)])
		q.size = Vector2(0.035, 0.035)
		q.material = Mats.shader("spark"))
	glow(parent, at, Color(color.r, color.g, color.b) / 5.0, 1.8, 0.16, 5.0)


## Thrown snow: heavy clods that fall fast, and a thin torn haze that hangs a moment.
static func snow(parent: Node3D, at: Vector3, n := 24, force := 1.0) -> void:
	var root := parent.get_tree().current_scene
	_burst(root, at, "clod%.1f" % force, n * 2, 0.9, func(m: ParticleProcessMaterial, q: QuadMesh) -> void:
		m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		m.emission_sphere_radius = 0.25 * force
		m.direction = Vector3.UP
		m.spread = 60.0
		m.initial_velocity_min = 1.0 * force
		m.initial_velocity_max = 4.2 * force
		m.gravity = Vector3(0, -9.8, 0)
		m.scale_min = 0.3
		m.scale_max = 1.6
		m.color_ramp = Mats.ramp([Color(0.42, 0.46, 0.54, 0.8), Color(0.42, 0.46, 0.54, 0.7), Color(0.42, 0.46, 0.54, 0.0)])
		q.size = Vector2(0.035, 0.035)
		q.material = Mats.shader("clod_snow"))
	_burst(root, at, "haze%.1f" % force, maxi(int(n * 0.35), 4), 1.3, func(m: ParticleProcessMaterial, q: QuadMesh) -> void:
		m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		m.emission_sphere_radius = 0.4 * force
		m.direction = Vector3.UP
		m.spread = 85.0
		m.initial_velocity_min = 0.3 * force
		m.initial_velocity_max = 1.4 * force
		m.damping_min = 1.0
		m.damping_max = 2.0
		m.gravity = Vector3(0, -0.6, 0)
		m.scale_min = 0.6
		m.scale_max = 1.5
		m.angle_max = 360.0
		m.color_ramp = Mats.ramp([Color(0.40, 0.44, 0.52, 0.0), Color(0.40, 0.44, 0.52, 0.16), Color(0.40, 0.44, 0.52, 0.0)])
		q.size = Vector2(0.9, 0.9) * sqrt(force)
		q.material = Mats.haze())


static var _drift: ArrayMesh


## Snow lying over somebody: it heaves for so many seconds, falls apart when they break out, and lies about for a while.
static func heap(parent: Node3D, at: Vector3, up: Vector3, size: float, secs: float) -> void:
	if _drift == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var lumps := FastNoiseLite.new()
		lumps.frequency = 1.7
		const N := 26
		for i in N + 1:
			for j in N + 1:
				var x := i * 2.0 / N - 1.0
				var z := j * 2.0 / N - 1.0
				var r := Vector2(x, z).length() * (1.0 + 0.22 * lumps.get_noise_2d(x * 0.8 + 9.0, z * 0.8))
				var h := pow(maxf(1.0 - r * r, 0.0), 1.3)
				st.set_uv(Vector2(x, z))
				# Its rim runs down into the ground all the way round
				st.add_vertex(Vector3(x, h * (0.34 + 0.34 * lumps.get_noise_2d(x, z)) - 0.02 - 0.55 * smoothstep(0.85, 1.25, r), z))
		for i in N:
			for j in N:
				var q := i * (N + 1) + j
				for k: int in [q, q + N + 1, q + 1, q + 1, q + N + 1, q + N + 2]:
					st.add_index(k)
		st.generate_normals()
		st.generate_tangents()
		_drift = st.commit()
	var m := MeshInstance3D.new()
	m.mesh = _drift
	m.material_override = Mats.shader("heap", {"albedo_tex": Mats.tex("snow"), "normal_tex": Mats.tex("snow", "n")})
	parent.get_tree().current_scene.add_child(m)
	var lies := Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, randf() * TAU)
	m.global_transform = Transform3D(lies.scaled_local(Vector3(size, 0.02, size)), at)
	var t := m.create_tween()
	t.tween_method(func(k: float) -> void:
		# In three heaves, and shaking
		var h := (k * 3.0 - sin(k * 3.0 * TAU) / TAU) / 3.0
		m.global_transform = Transform3D((lies * Basis(Vector3.RIGHT, sin(k * 70.0) * 0.03 * k)).scaled_local(Vector3(size, maxf(size * h, 0.02), size)), at), 0.0, 1.0, secs)
	t.tween_method(func(k: float) -> void:
		m.global_transform = Transform3D(lies.scaled_local(Vector3(size * lerpf(1.0, 1.3, k), size * lerpf(1.0, 0.28, k), size * lerpf(1.0, 1.3, k))), at), 0.0, 1.0, 0.18)
	t.tween_interval(20.0)
	t.tween_property(m, "position:y", at.y - 0.35, 5.0)
	t.tween_callback(m.queue_free)


## Breath in the cold: a small cloud that leaves the mouth, slows and thins out.
static func breath() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 44
	p.lifetime = 1.5
	p.emitting = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not _mat.has("breath"):
		var m := ParticleProcessMaterial.new()
		m.direction = Vector3(0, -0.12, 1)
		m.spread = 15.0
		m.initial_velocity_min = 0.30
		m.initial_velocity_max = 0.80
		m.damping_min = 0.4
		m.damping_max = 0.6
		m.gravity = Vector3(0.10, 0.16, 0.04)
		m.angle_max = 360.0
		m.scale_min = 0.7
		m.scale_max = 1.2
		var c := CurveTexture.new()
		c.curve = Curve.new()
		c.curve.add_point(Vector2(0, 0.16))
		c.curve.add_point(Vector2(1, 1))
		m.scale_curve = c
		m.color_ramp = Mats.ramp([Color(0.55, 0.60, 0.68, 0.0), Color(0.42, 0.46, 0.52, 0.085), Color(0.42, 0.46, 0.52, 0.035), Color(0.55, 0.60, 0.68, 0.0)])
		var q := QuadMesh.new()
		q.size = Vector2(0.42, 0.42)
		q.material = Mats.shader("breath")
		_mat["breath"] = [m, q]
	p.process_material = _mat["breath"][0]
	p.draw_pass_1 = _mat["breath"][1]
	return p


## Snow slipping off a bough: it falls as a curtain, clods first, dust after.
static func shed(parent: Node3D, at: Vector3, fine := 1.0) -> void:
	_burst(parent, at, "shed%.1f" % fine, 150, 2.6, func(m: ParticleProcessMaterial, q: QuadMesh) -> void:
		m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		m.emission_box_extents = Vector3(1.1, 0.5, 1.1) * fine
		m.gravity = Vector3(0.25, -4.6, 0.1)
		m.damping_min = 0.5
		m.damping_max = 1.6
		m.scale_min = 0.3
		m.scale_max = 1.5
		var c := Color(0.55, 0.60, 0.70) * (0.35 + 0.65 * fine)
		m.color_ramp = Mats.ramp([Color(c, 0.9), Color(c, 0.7), Color(c, 0.0)])
		q.size = Vector2(0.05, 0.05) * fine
		q.material = Mats.shader("clod_bough"))
	_burst(parent, at, "shed_dust%.1f" % fine, 22, 4.2, func(m: ParticleProcessMaterial, q: QuadMesh) -> void:
		m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		m.emission_box_extents = Vector3(0.9, 1.5, 0.9) * fine
		m.gravity = Vector3(0.22, -1.7, 0.08)
		m.damping_min = 0.2
		m.damping_max = 0.6
		m.angle_max = 360.0
		m.scale_min = 0.6
		m.scale_max = 1.3
		m.color_ramp = Mats.ramp([Color(0.42, 0.47, 0.56, 0.0), Color(0.34, 0.38, 0.46, 0.10), Color(0.34, 0.38, 0.46, 0.06), Color(0.42, 0.47, 0.56, 0.0)])
		q.size = Vector2(1.5, 1.5) * fine
		q.material = Mats.haze())


## Powder thrown back by a running foot.
## Fat in the fire: a small puff, blue as long as all is well and black after that.
static func sear(parent: Node3D, at: Vector3, burnt: bool) -> void:
	_burst(parent.get_tree().current_scene, at, "sear%s" % burnt, 7, 1.6, func(m: ParticleProcessMaterial, q: QuadMesh) -> void:
		m.direction = Vector3.UP
		m.spread = 16.0
		m.initial_velocity_min = 0.25
		m.initial_velocity_max = 0.6
		m.gravity = Vector3(0.05, 0.2, 0.0)
		m.angle_max = 360.0
		m.scale_min = 0.5
		m.scale_max = 1.2
		var c := Color(0.06, 0.05, 0.05) if burnt else Color(0.52, 0.53, 0.56)
		m.color_ramp = Mats.ramp([Color(c, 0.0), Color(c, 0.7 if burnt else 0.4), Color(c, 0.0)])
		q.size = Vector2(0.34, 0.34)
		q.material = Mats.shader("wisp"))


static func kick(parent: Node3D, at: Vector3, dir: Vector3) -> void:
	_burst(parent.get_tree().current_scene, at - dir * 0.1 + Vector3.UP * 0.05, "kick", 16, 0.45, func(m: ParticleProcessMaterial, q: QuadMesh) -> void:
		m.direction = Vector3.UP
		m.spread = 55.0
		m.initial_velocity_min = 0.6
		m.initial_velocity_max = 1.9
		m.gravity = Vector3(0, -7.5, 0)
		m.scale_min = 0.4
		m.scale_max = 1.3
		m.color_ramp = Mats.ramp([Color(0.45, 0.49, 0.57, 0.8), Color(0.45, 0.49, 0.57, 0.0)])
		q.size = Vector2(0.022, 0.022)
		q.material = Mats.shader("clod_powder"))


## A foot set down in water.
static func splash(parent: Node3D, at: Vector3, speed: float) -> void:
	_burst(parent.get_tree().current_scene, at, "splash", 26, 0.6, func(m: ParticleProcessMaterial, q: QuadMesh) -> void:
		m.direction = Vector3.UP
		m.spread = 38.0
		m.initial_velocity_min = 0.7 + speed * 0.12
		m.initial_velocity_max = 1.6 + speed * 0.35
		m.scale_min = 0.4
		m.scale_max = 1.4
		m.color_ramp = Mats.ramp([Color(0.62, 0.68, 0.72, 0.9), Color(0.62, 0.68, 0.72, 0.0)])
		q.size = Vector2(0.026, 0.026)
		q.material = Mats.shader("clod_powder"))


static func glow(parent: Node3D, at: Vector3, color: Color, energy: float, life: float, reach := 8.0) -> void:
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = energy
	l.omni_range = reach
	l.light_specular = 0.15
	parent.get_tree().current_scene.add_child(l)
	l.global_position = at
	var t := l.create_tween()
	t.tween_property(l, "light_energy", 0.0, life)
	t.tween_callback(l.queue_free)


## A ring racing over the ground: shockwaves, frost, holy light.
static func ring(parent: Node3D, at: Vector3, radius: float, color: Color, life := 0.45) -> void:
	var m := MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = Vector2(2, 2)
	m.mesh = q
	var s := Mats.shader("ring_frost" if color.b > color.r else ("ring_holy" if color.g > color.r * 0.55 else "ring_shock"))
	s.set_shader_parameter("color", Vector3(color.r, color.g, color.b))
	m.material_override = s
	m.scale = Vector3.ONE * radius
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.get_tree().current_scene.add_child(m)
	m.global_position = at + Vector3.UP * 0.18
	var t := m.create_tween()
	t.tween_method(func(k: float) -> void: s.set_shader_parameter("k", k), 0.1, 1.0, life)
	t.tween_callback(m.queue_free)


## A broken splinter one metre tall, flat faced, no two sides alike.
static func _shard(n: int) -> Mesh:
	var key := "shard%d" % n
	if not _mat.has(key):
		var rng := RandomNumberGenerator.new()
		rng.seed = n + 40
		var rings: Array = []
		var lean := Vector2(rng.randf_range(-0.12, 0.12), rng.randf_range(-0.12, 0.12))
		for j in 4:
			var ring_: Array = []
			var y: float = [-0.5, -0.08, 0.22, 0.42][j]
			for i in 6:
				var a := i * TAU / 6.0 + rng.randf_range(-0.3, 0.3)
				var r: float = [0.20, 0.15, 0.085, 0.03][j] * rng.randf_range(0.65, 1.3)
				ring_.append(Vector3(cos(a) * r + lean.x * (y + 0.5), y + rng.randf_range(-0.06, 0.06), sin(a) * r + lean.y * (y + 0.5)))
			rings.append(ring_)
		var top := Vector3(lean.x, 0.5, lean.y)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_smooth_group(-1)
		for j in 4:
			for i in 6:
				var k := (i + 1) % 6
				if j == 3:
					_face(st, rings[3][i], top, rings[3][k])
				else:
					_face(st, rings[j][i], rings[j + 1][i], rings[j][k])
					_face(st, rings[j][k], rings[j + 1][i], rings[j + 1][k])
		st.generate_normals()
		st.generate_tangents()
		_mat[key] = st.commit()
	return _mat[key]


static func _face(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	for p: Vector3 in [a, c, b]:
		st.set_uv(Vector2(p.x + p.z, p.y) * 2.0)
		st.add_vertex(p)


## Ice or stone teeth bursting from the ground.
static func spikes(parent: Node3D, at: Vector3, radius: float, n := 14, mat := "ice_clear", stay := 1.6) -> void:
	var root := parent.get_tree().current_scene
	for i in n:
		var m := Node3D.new()
		var h := randf_range(0.6, 1.7)
		if mat == "rock":
			# Upthrust ground: a scanned boulder stood on end
			h *= 0.8
			var stone := Mats.prop("boulder_01", 0.0)
			var body: MeshInstance3D = stone if stone is MeshInstance3D else stone.find_children("*", "MeshInstance3D", true, false)[0]
			var box := body.mesh.get_aabb()
			var wide := h * randf_range(0.45, 0.7)
			stone.scale = Vector3(wide / box.size.x, h / box.size.y, wide / box.size.z)
			stone.position = -box.get_center() * stone.scale
			body.material_override = Mats.surface("cave_mine")
			m.add_child(stone)
		else:
			var ice := MeshInstance3D.new()
			ice.mesh = _shard(i % 6)
			ice.material_override = Mats.surface("shard_ice" if mat == "ice_clear" else mat)
			ice.scale = Vector3(h * randf_range(0.8, 1.3), h, h * randf_range(0.8, 1.3))
			m.add_child(ice)
			# Every tooth breaks the ground open round its foot
			for c in 3:
				var small := MeshInstance3D.new()
				small.mesh = _shard((i + c + 1) % 6)
				small.material_override = ice.material_override
				var b := c * 2.1 + randf()
				small.scale = Vector3.ONE * h * randf_range(0.3, 0.6)
				small.position = Vector3(cos(b), -0.32, sin(b)) * h * Vector3(0.24, 1, 0.24)
				small.rotation = Vector3(sin(b) * 0.55, randf() * TAU, -cos(b) * 0.55)
				m.add_child(small)
		root.add_child(m)
		var a := randf() * TAU
		var r := radius * sqrt(randf_range(0.08, 1.0))
		var p := at + Vector3(cos(a) * r, 0, sin(a) * r)
		m.global_position = p - Vector3.UP * h
		m.rotation = Vector3(sin(a) * 0.35, a, -cos(a) * 0.35)
		var t := m.create_tween()
		t.tween_property(m, "global_position:y", p.y + h * 0.22, 0.10).set_delay(r / radius * 0.12)
		t.tween_interval(stay)
		t.tween_property(m, "global_position:y", p.y - h, 0.5)
		t.tween_callback(m.queue_free)


## The ground where something is about to come down or burst up: it cracks open from the middle, spits grit, and glows through the cracks.
## It is laid on the ground itself, whatever its shape. By the time it is full size the blow falls.
static func warn(parent: Node3D, at: Vector3, radius: float, life: float, color := Color(1.0, 0.30, 0.08)) -> void:
	var root := parent.get_tree().current_scene
	var d := Decal.new()
	d.texture_albedo = load("res://assets/fx/burst_c.png")
	d.texture_emission = load("res://assets/fx/burst_e.png")
	d.modulate = Color(color.r, color.g, color.b).lerp(Color.WHITE, 0.15)
	d.emission_energy = 0.0
	d.albedo_mix = 0.0
	d.cull_mask = 1
	d.upper_fade = 0.4
	d.lower_fade = 0.4
	d.normal_fade = 0.4
	d.size = Vector3(radius * 0.9, 3.0, radius * 0.9)
	root.add_child(d)
	d.global_position = at
	d.rotation.y = randf() * TAU
	var full := Vector3(radius * 2.2, 3.0, radius * 2.2)
	var t := d.create_tween().set_parallel()
	t.tween_property(d, "size", full, life * 0.75).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	t.tween_property(d, "albedo_mix", 1.0, life * 0.3)
	t.tween_property(d, "emission_energy", 3.2, life).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	# The scar stays a moment after the glow has gone
	t.chain().tween_property(d, "emission_energy", 0.0, 0.35)
	t.chain().tween_interval(1.2)
	t.chain().tween_property(d, "albedo_mix", 0.0, 1.0)
	t.chain().tween_callback(d.queue_free)
	for i in 3:
		root.get_tree().create_timer(life * (0.1 + i * 0.28), false).timeout.connect(func() -> void:
			if is_instance_valid(d):
				_grit(root, at, radius))


## Snow and pebbles jumping on shaking ground.
## Wood, or stone, that has not seen the light before.
static func fresh(stone := false) -> StandardMaterial3D:
	var key := "fresh%s" % stone
	if not _mat.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.40, 0.42, 0.47) if stone else Color(0.86, 0.70, 0.46)
		m.roughness = 0.85
		_mat[key] = m
	return _mat[key]


## Splinters of wood or stone, tumbling away from the cut.
static func chips(parent: Node3D, at: Vector3, dir: Vector3, stone := false) -> void:
	if not _mat.has("chips"):
		var m := ParticleProcessMaterial.new()
		m.spread = 38.0
		m.initial_velocity_min = 1.4
		m.initial_velocity_max = 4.6
		m.gravity = Vector3(0, -9.8, 0)
		m.particle_flag_rotate_y = true
		m.angle_max = 360.0
		m.angular_velocity_min = -900.0
		m.angular_velocity_max = 900.0
		m.scale_min = 0.35
		m.scale_max = 1.5
		_mat["chips"] = [m, Mats.block(Vector3(0.040, 0.006, 0.017))]
	var p := GPUParticles3D.new()
	p.amount = 34
	p.lifetime = 1.1
	p.one_shot = true
	p.explosiveness = 0.97
	p.process_material = _mat["chips"][0].duplicate()
	p.process_material.direction = dir.normalized()
	p.draw_pass_1 = _mat["chips"][1]
	p.material_override = fresh(stone)
	p.finished.connect(p.queue_free)
	parent.get_tree().current_scene.add_child(p)
	p.global_position = at
	p.emitting = true


static func _grit(root: Node, at: Vector3, radius: float) -> void:
	_burst(root, at + Vector3.UP * 0.05, "grit%.1f" % radius, 22, 0.55, func(m: ParticleProcessMaterial, q: QuadMesh) -> void:
		m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
		m.emission_ring_axis = Vector3.UP
		m.emission_ring_height = 0.02
		m.emission_ring_radius = radius * 0.95
		m.emission_ring_inner_radius = radius * 0.2
		m.direction = Vector3.UP
		m.spread = 22.0
		m.initial_velocity_min = 0.8
		m.initial_velocity_max = 2.6
		m.gravity = Vector3(0, -9.8, 0)
		m.scale_min = 0.4
		m.scale_max = 1.6
		m.color_ramp = Mats.ramp([Color(0.40, 0.42, 0.46, 0.9), Color(0.30, 0.30, 0.32, 0.8), Color(0.3, 0.3, 0.32, 0.0)])
		q.size = Vector2(0.030, 0.030)
		q.material = Mats.shader("clod_grit"))


## The arc a blade leaves in the air, rebuilt from its last few positions.
class Trail extends MeshInstance3D:
	var tip: Node3D
	var a := Vector3.ZERO
	var b := Vector3.ZERO
	var on := false
	var color := Color(0.55, 0.62, 0.75)
	var _pts: Array = []
	var _age := 0.0
	var _im := ImmediateMesh.new()

	func _init() -> void:
		mesh = _im
		top_level = true
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		material_override = Mats.shader("trail")

	func _process(d: float) -> void:
		_age += d
		global_transform = Transform3D.IDENTITY
		if on and is_instance_valid(tip):
			_pts.push_front([tip.global_transform * a, tip.global_transform * b, _age])
		while not _pts.is_empty() and _age - _pts[-1][2] > 0.11:
			_pts.pop_back()
		_im.clear_surfaces()
		if _pts.size() < 3:
			return
		_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i in _pts.size():
			var k := pow(1.0 - float(i) / (_pts.size() - 1), 1.6) * smoothstep(0.0, 2.0, i + 0.5)
			_im.surface_set_color(Color(color.r, color.g, color.b, 0.0))
			_im.surface_set_uv(Vector2(float(i) / (_pts.size() - 1), 0.0))
			_im.surface_add_vertex(_pts[i][0].lerp(_pts[i][1], 0.45))
			_im.surface_set_color(Color(color.r, color.g, color.b, 0.09 * k))
			_im.surface_set_uv(Vector2(float(i) / (_pts.size() - 1), 1.0))
			_im.surface_add_vertex(_pts[i][1])
		_im.surface_end()
