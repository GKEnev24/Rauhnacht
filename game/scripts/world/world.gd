class_name World
extends Node3D
## Assembles the valley from layout.json and owns everything in it that is not a character.

signal progress(ratio: float)

const LIGHT_COLOURS := [Color("ffc04a"), Color("ff5a3c"), Color("5fd07a"), Color("6fb0ff")]

var layout: Dictionary
var terrain := Terrain.new()
var atmosphere := Atmosphere.new()
var lamps := {}
var braziers: Array[Lamp] = []
var bells: Array[Node3D] = []
var paper_stars: Array[Node3D] = []
var sleigh_bells: Array[Node3D] = []
var houses: Array[Dictionary] = []
var tree: Node3D
var tower: Node3D
var beacon: Fire
var beam: MeshInstance3D
var cottage: Node3D
var hung_lantern: Node3D
var letter: Node3D
var music_box: Node3D
var gate: StaticBody3D
var feast := Node3D.new()
var empty_candle: Fire
var _tree_star: Node3D
var _tree_lights: Array[OmniLight3D] = []
var _strings: Array[GeometryInstance3D] = []
var _gate_fx: GPUParticles3D
var _village_lit := 0.0


func build() -> void:
	set_process(false)
	layout = JSON.parse_string(FileAccess.get_file_as_string("res://assets/world/layout.json"))
	add_child(atmosphere)
	add_child(terrain)
	terrain.build(layout)
	await _tick(0.25)
	_lake()
	_scatter()
	await _tick(0.5)
	_village()
	await _tick(0.7)
	_props()
	_landmarks()
	await _tick(0.85)
	_story_objects()
	_feast()
	set_process(true)
	await _tick(1.0)


func _tick(r: float) -> void:
	progress.emit(r)
	await get_tree().process_frame


func spot(name: String) -> Vector3:
	var s: Array = layout.spots[name]
	return terrain.on_ground(s[0], s[1])


func spot_yaw(name: String) -> float:
	return layout.spots[name][2]


func _put(path: String, at: Vector3, yaw := 0.0, parent: Node3D = self, scl := 1.0) -> Node3D:
	var n := Assets.spawn(path)
	n.position = at
	n.rotation.y = yaw
	if scl != 1.0:
		n.scale = Vector3.ONE * scl
	parent.add_child(n)
	return n


# --- nature ------------------------------------------------------------------------


func _lake() -> void:
	var l: Array = layout.lake
	var body := StaticBody3D.new()
	body.position = Vector3(l[0], layout.ice_y, l[1])
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(l[2] * 2.3, 1.0, l[3] * 2.3)
	cs.shape = bx
	cs.position.y = -0.5
	body.add_child(cs)
	body.set_meta("ice", true)
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(l[2] * 2.3, l[3] * 2.3)
	mi.mesh = pm
	var thin := PackedVector3Array()
	for t: Array in layout.thin_ice:
		thin.append(Vector3(t[0], t[1], t[2]))
	mi.material_override = Assets.shader("ice", {"albedo_tex": Assets.texture("ice", "a"), "normal_tex": Assets.texture("ice", "n"), "thin": thin, "thin_count": thin.size()})
	body.add_child(mi)
	add_child(body)
	_put("nature/bare_0", terrain.on_ground(layout.island[0] + 1.8, layout.island[1] - 1.6), 1.0)
	_put("nature/rock_3", terrain.on_ground(layout.island[0] - 2.4, layout.island[1] - 2.2), 2.0)


## Trees and rocks are drawn as multimeshes per 50 m cell and share one physics body.
func _scatter() -> void:
	var cells := {}
	var body := StaticBody3D.new()
	add_child(body)
	var trunk := CylinderShape3D.new()
	trunk.radius = 0.32
	trunk.height = 5.0
	for t: Array in layout.trees:
		var p := terrain.on_ground(t[0], t[1])
		var b := Basis(Vector3.UP, t[4]).scaled(Vector3.ONE * t[3])
		_cell(cells, "nature/fir_%d" % int(t[2]), p, Transform3D(b, p + Vector3.DOWN * 0.1))
		if t[5] > 0:
			body.shape_owner_add_shape(_owner(body, Transform3D(Basis(), p + Vector3.UP * 2.0)), trunk)
	for r: Array in layout.rocks:
		var p := terrain.on_ground(r[0], r[1])
		var b := Basis(Vector3.UP, r[4]).scaled(Vector3.ONE * r[3])
		_cell(cells, "nature/rock_%d" % int(r[2]), p, Transform3D(b, p + Vector3.DOWN * 0.15))
		if r[5] > 0:
			var sph := SphereShape3D.new()
			sph.radius = [0.85, 1.35, 2.2, 0.4][int(r[2])] * r[3]
			body.shape_owner_add_shape(_owner(body, Transform3D(Basis(), p)), sph)
	for d: Array in layout.drifts:
		var p := terrain.on_ground(d[0], d[1])
		var up := terrain.normal(d[0], d[1])
		var b := Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, d[3])
		_cell(cells, "nature/drift", p, Transform3D(b.scaled(Vector3.ONE * d[2]), p))
	for key: Array in cells:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = Assets.mesh(key[0])
		var xf: Array = cells[key]
		mm.instance_count = xf.size()
		for i in xf.size():
			mm.set_instance_transform(i, xf[i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		add_child(mi)


func _cell(cells: Dictionary, path: String, p: Vector3, xf: Transform3D) -> void:
	var key := [path, int(floor(p.x / 50.0)), int(floor(p.z / 50.0))]
	if not cells.has(key):
		cells[key] = []
	cells[key].append(xf)


func _owner(body: StaticBody3D, xf: Transform3D) -> int:
	var o := body.create_shape_owner(body)
	body.shape_owner_set_transform(o, xf)
	return o


# --- village -------------------------------------------------------------------------


func _village() -> void:
	for h: Array in layout.houses:
		var p := terrain.on_ground(h[1], h[2])
		_house("village/" + h[0], p, atan2(-h[1], -h[2]) + h[3])
	_house("village/chapel", spot("chapel"), spot_yaw("chapel"))
	cottage = _house("village/cottage", spot("cottage"), spot_yaw("cottage"))
	# Garlands of lights fan out from the house fronts to the great tree.
	for i in 5:
		var h: Array = layout.houses[i]
		var v := Vector3(h[1], 0, h[2])
		var a := v - v.normalized() * 3.6 + Vector3.UP * 3.7
		_string_lights(a, v.normalized() * 2.3 + Vector3.UP * 8.2)
	var c := spot("chapel")
	_string_lights(c + Vector3(-5.0, 6.0, 6.4), Vector3(1.3, 8.2, -1.9))


func _house(path: String, at: Vector3, yaw: float) -> Node3D:
	var n := _put(path, at, yaw)
	var glow := OmniLight3D.new()
	glow.light_color = Color("ff9f4a")
	glow.omni_range = 9.0
	glow.omni_attenuation = 1.4
	glow.light_energy = 0.0
	glow.position = Vector3(1.4, 2.0, 4.6)
	glow.distance_fade_enabled = true
	glow.distance_fade_begin = 50.0
	n.add_child(glow)
	var smoke: GPUParticles3D = null
	var m := n.find_child("smoke", true, false)
	if m:
		smoke = _smoke()
		m.add_child(smoke)
	houses.append({"node": n, "glow": glow, "smoke": smoke, "delay": randf() * 1.6})
	return n


func _smoke() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 22
	p.lifetime = 7.0
	p.emitting = false
	var m := ParticleProcessMaterial.new()
	m.direction = Vector3(0.2, 1, 0)
	m.spread = 9.0
	m.initial_velocity_min = 0.7
	m.initial_velocity_max = 1.1
	m.gravity = Vector3(0.14, 0.05, 0.04)
	m.scale_min = 0.7
	m.scale_max = 1.3
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.25))
	sc.add_point(Vector2(1, 1.0))
	var sct := CurveTexture.new()
	sct.curve = sc
	m.scale_curve = sct
	m.color_ramp = Assets.fade(Color(0.6, 0.66, 0.8, 0.0), Color(0.55, 0.62, 0.78, 0.20), Color(0.5, 0.58, 0.75, 0.0))
	p.process_material = m
	var q := QuadMesh.new()
	q.size = Vector2(2.2, 2.2)
	q.material = Assets.sprite_material(Color.WHITE)
	p.draw_pass_1 = q
	return p


func _string_lights(a: Vector3, b: Vector3) -> void:
	var count := int(a.distance_to(b) / 0.75)
	var sag := a.distance_to(b) * 0.09
	var at := func(t: float) -> Vector3: return a.lerp(b, t) + Vector3.DOWN * sag * 4.0 * t * (1.0 - t)
	var wire := MultiMesh.new()
	wire.transform_format = MultiMesh.TRANSFORM_3D
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.012
	cyl.bottom_radius = 0.012
	cyl.height = 1.0
	cyl.radial_segments = 5
	cyl.rings = 0
	cyl.material = Assets.material("gloss_111114")
	wire.mesh = cyl
	wire.instance_count = count
	for i in count:
		var p: Vector3 = at.call(float(i) / count)
		var q: Vector3 = at.call(float(i + 1) / count)
		var bs := Basis(Quaternion(Vector3.UP, (q - p).normalized()))
		wire.set_instance_transform(i, Transform3D(bs * Basis.from_scale(Vector3(1, p.distance_to(q), 1)), (p + q) / 2.0))
	var wi := MultiMeshInstance3D.new()
	wi.multimesh = wire
	add_child(wi)
	for c in 4:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		var s := SphereMesh.new()
		s.radius = 0.055
		s.height = 0.15
		s.radial_segments = 10
		s.rings = 6
		s.material = Assets.material("bulb_" + LIGHT_COLOURS[c].to_html(false))
		mm.mesh = s
		var pts: Array[Vector3] = []
		for i in range(1, count):
			if i % 4 == c:
				pts.append(at.call(float(i) / count) + Vector3.DOWN * 0.09)
		mm.instance_count = pts.size()
		for i in pts.size():
			mm.set_instance_transform(i, Transform3D(Basis(), pts[i]))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_strings.append(mi)


func _props() -> void:
	for p: Array in layout.props:
		var model: String = p[0]
		var folder: String = {"ice_hut": "village/", "log": "nature/", "stump": "nature/"}.get(model, "props/")
		var n := _put(folder + model, terrain.on_ground(p[1], p[2]), p[3])
		if model == "ice_hut":
			houses.append({"node": n, "glow": null, "smoke": null, "delay": 0.0, "always": true})
			Assets.set_param(n, "lit", 1.0)
		elif model == "sled" or model == "fence" or model == "log":
			var up := terrain.normal(p[1], p[2])
			n.basis = Basis(Quaternion(Vector3.UP, up)) * n.basis


func _landmarks() -> void:
	for l: Array in layout.lamps:
		var p := terrain.on_ground(l[1], l[2])
		# The crook of each lamp reaches out over the nearest path.
		var to := _nearest_path(p) - p
		lamps[l[0]] = Lamp.make(self, l[0], p, atan2(to.x, to.z))
	for i in layout.braziers.size():
		var b: Array = layout.braziers[i]
		braziers.append(Lamp.make(self, "brazier_%d" % i, terrain.on_ground(b[0], b[1]), i * 1.3, true))
	tree = _put("nature/great_tree", Vector3.ZERO)
	_tree_star = _put("props/tree_star", tree.find_child("star", true, false).position, 0.0, tree)
	for i in 3:
		var o := OmniLight3D.new()
		o.position = Vector3(cos(i * TAU / 3) * 4.5, 2.5 + i * 3.0, sin(i * TAU / 3) * 4.5)
		o.light_color = Color("ffbe6a")
		o.omni_range = 17.0
		o.light_energy = 0.0
		o.visible = false
		tree.add_child(o)
		_tree_lights.append(o)
	Assets.set_param(tree, "lit", 0.0)
	var car := _put("village/carillon", spot("carillon"), spot_yaw("carillon"))
	for i in 4:
		bells.append(car.find_child("bell_%d" % i, true, false))
	tower = _put("village/tower", spot("tower"))
	Assets.set_param(tower, "lit", 0.0)
	beacon = Fire.make(tower, tower.find_child("beacon", true, false).position, 9.0, 5.0, 42.0, true)
	beacon.safe_radius = 14.0
	beam = MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 9.0
	bm.bottom_radius = 1.4
	bm.height = 150.0
	bm.cap_bottom = false
	bm.cap_top = false
	var mat := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = "shader_type spatial;\nrender_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;\nuniform float power = 0.0;\nvoid fragment() {\n\tfloat e = pow(abs(dot(NORMAL, VIEW)), 2.5);\n\tALBEDO = vec3(1.0, 0.72, 0.38) * e * power * pow(UV.y * 2.0, 1.6);\n}\n"
	mat.shader = sh
	beam.mesh = bm
	beam.material_override = mat
	beam.position = beacon.position + Vector3(0, 80, 0)
	beam.visible = false
	tower.add_child(beam)


func _nearest_path(p: Vector3) -> Vector3:
	var best := Vector3.ZERO
	var bd := 1e9
	for k: String in layout.paths:
		for q: Array in layout.paths[k]:
			var d := Vector2(q[0] - p.x, q[1] - p.z).length_squared()
			if d < bd:
				bd = d
				best = Vector3(q[0], p.y, q[1])
	return best


func _story_objects() -> void:
	var post := spot("lantern")
	hung_lantern = _put("props/lantern", Vector3.ZERO, 0.4)
	letter = _put("props/letter", Vector3.ZERO, 0.6)
	var stump := _put("nature/stump", post)
	stump.scale = Vector3.ONE * 0.9
	hung_lantern.position = post + Vector3(0.05, 0.99, 0.0)
	letter.position = post + Vector3(-0.02, 0.56, 0.27)
	var glow := Fire.make(hung_lantern, Vector3(0, -0.36, 0), 0.7, 0.9, 7.0)
	glow.ignite(false)
	glow.remove_from_group("safe_light")
	for i in layout.stars.size():
		var s: Array = layout.stars[i]
		var holder := Node3D.new()
		holder.position = Vector3(s[0], maxf(terrain.height(s[0], s[1]), layout.ice_y) + 0.85, s[1])
		add_child(holder)
		_put("props/paper_star", Vector3.ZERO, 0.0, holder, 1.15)
		var o := OmniLight3D.new()
		o.light_color = Color("ffd28a")
		o.omni_range = 3.2
		o.light_energy = 0.9
		o.distance_fade_enabled = true
		o.distance_fade_begin = 25.0
		holder.add_child(o)
		paper_stars.append(holder)
	for b: Array in layout.sleigh_bells:
		var holder := Node3D.new()
		holder.position = terrain.on_ground(b[0], b[1]) + Vector3.UP * 0.75
		add_child(holder)
		_put("props/sleigh_bell", Vector3.ZERO, 0.0, holder, 1.7)
		var snd := Sound.emitter("jingle", -2.0, 34.0, false)
		holder.add_child(snd)
		var tm := Timer.new()
		tm.wait_time = 3.4
		tm.autostart = true
		tm.timeout.connect(func() -> void: if holder.visible: snd.play())
		holder.add_child(tm)
		sleigh_bells.append(holder)
	music_box = _put("props/music_box", spot("music_box") + Vector3.UP * 0.62, spot_yaw("music_box"), self, 1.5)
	_put("nature/stump", spot("music_box"), 0.4, self, 1.15)
	# The storm that closes the mountain road
	gate = StaticBody3D.new()
	gate.position = spot("gate")
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(44, 30, 1.5)
	cs.shape = bx
	gate.add_child(cs)
	add_child(gate)
	_gate_fx = GPUParticles3D.new()
	_gate_fx.amount = 420
	_gate_fx.lifetime = 2.6
	_gate_fx.preprocess = 3.0
	_gate_fx.visibility_aabb = AABB(Vector3(-24, -4, -8), Vector3(48, 24, 16))
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(17, 5, 1.6)
	m.direction = Vector3(1, 0.1, 0)
	m.spread = 12.0
	m.initial_velocity_min = 4.0
	m.initial_velocity_max = 9.0
	m.gravity = Vector3.ZERO
	m.angle_max = 360.0
	m.scale_min = 0.5
	m.scale_max = 1.6
	m.turbulence_enabled = true
	m.turbulence_noise_strength = 3.0
	m.color_ramp = Assets.fade(Color(0.55, 0.66, 0.88, 0.0), Color(0.62, 0.72, 0.92, 0.34), Color(0.4, 0.5, 0.75, 0.0))
	_gate_fx.process_material = m
	var q := QuadMesh.new()
	q.size = Vector2(5.0, 5.0)
	q.material = Assets.sprite_material(Color.WHITE)
	_gate_fx.draw_pass_1 = q
	_gate_fx.position = Vector3(0, 3.5, -1.5)
	gate.add_child(_gate_fx)


func _feast() -> void:
	feast.position = spot("table")
	add_child(feast)
	_put("props/table", Vector3.ZERO, 0, feast)
	_put("props/feast", Vector3(0, 0.805, 0), 0, feast)
	for i in 6:
		for s: int in [-1, 1]:
			_put("props/chair", Vector3(-2.5 + i, 0, 0.82 * s), 0.0 if s < 0 else PI, feast)
	for x: float in [-1.5, 0.45, 2.05]:
		var c := _put("props/candle", Vector3(x, 0.80, 0.05), 0, feast)
		Fire.make(c, c.find_child("flame", true, false).position, 0.62, 0.22, 4.5).ignite(false)
	# One place is laid, but nobody sits there.
	var e := _put("props/candle", Vector3(0.5, 0.80, -0.16), 0, feast, 1.25)
	empty_candle = Fire.make(e, e.find_child("flame", true, false).position, 0.8, 0.5, 6.0)
	_put("props/gifts", Vector3(-3.4, 0, -4.4), 0.5, feast)
	_put("props/gifts", Vector3(3.2, 0, -4.8), 2.2, feast)
	_put("props/gifts", Vector3(1.2, 0, -5.6), 4.0, feast, 0.8)
	show_feast(false)


# --- state changes ----------------------------------------------------------------------


func show_feast(on: bool) -> void:
	feast.visible = on
	feast.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	for n: CollisionShape3D in feast.find_children("*", "CollisionShape3D", true, false):
		n.set_deferred("disabled", not on)
	for f: Node in get_tree().get_nodes_in_group("safe_light"):
		if feast.is_ancestor_of(f):
			f.remove_from_group("safe_light")


## Windows glow and chimneys smoke once the square is lit again.
func light_village(on: bool, animated := true) -> void:
	for h in houses:
		if h.get("always", false):
			continue
		var target := 1.0 if on else 0.0
		if h.smoke:
			h.smoke.emitting = on
		if animated:
			var t := create_tween()
			t.tween_interval(h.delay)
			t.tween_method(_house_level.bind(h), 1.0 - target, target, 1.4).set_trans(Tween.TRANS_BOUNCE)
		else:
			_house_level(target, h)


func _house_level(v: float, h: Dictionary) -> void:
	Assets.set_param(h.node, "lit", v)
	h.glow.light_energy = v * 1.5


func light_tree(on: bool, seconds := 0.0) -> void:
	var target := 1.0 if on else 0.0
	for l in _tree_lights:
		l.visible = true
	if seconds > 0.0:
		create_tween().tween_method(_tree_level, 1.0 - target, target, seconds)
	else:
		_tree_level(target)
	light_star(on, seconds)


func _tree_level(v: float) -> void:
	Assets.set_param(tree, "lit", v)
	for s in _strings:
		s.set_instance_shader_parameter("lit", v)
	for l in _tree_lights:
		l.light_energy = 1.9 * v
		l.visible = v > 0.0


func light_star(on: bool, seconds := 0.0) -> void:
	var v := 1.0 if on else 0.0
	if seconds > 0.0:
		var t := create_tween()
		t.tween_interval(seconds)
		t.tween_method(func(x: float) -> void: Assets.set_param(_tree_star, "lit", x), 1.0 - v, v, 1.2)
	else:
		Assets.set_param(_tree_star, "lit", v)


func light_beacon(on: bool, animated := true) -> void:
	beam.visible = on
	Assets.set_param(tower, "lit", 1.0 if on else 0.0)
	var mat: ShaderMaterial = beam.material_override
	if not on:
		beacon.douse()
		return
	beacon.ignite(animated)
	if animated:
		create_tween().tween_method(func(v: float) -> void: mat.set_shader_parameter("power", v), 0.0, 0.24, 4.0)
	else:
		mat.set_shader_parameter("power", 0.24)


func open_gate(on: bool, animated := true) -> void:
	_gate_fx.emitting = not on
	gate.get_child(0).set_deferred("disabled", on)
	if not animated:
		_gate_fx.visible = not on


## The thin patch under a point on the lake, or -1.
func thin_ice_at(p: Vector3) -> int:
	if p.y > layout.ice_y + 0.35:
		return -1
	for i in layout.thin_ice.size():
		var t: Array = layout.thin_ice[i]
		if Vector2(p.x - t[0], p.z - t[1]).length() < t[2]:
			return i
	return -1


func on_ice(p: Vector3) -> bool:
	return p.x > 60.0 and p.y < layout.ice_y + 0.25


func region(p: Vector3) -> String:
	if p.z < -46.0:
		return "mountain"
	if p.x < -44.0:
		return "forest"
	if p.x > 54.0:
		return "lake"
	return "village"


func _process(_d: float) -> void:
	var t := Time.get_ticks_msec() * 0.001
	for i in paper_stars.size():
		var s := paper_stars[i].get_child(0) as Node3D
		s.rotation.y = t * 0.8 + i
		s.position.y = 0.08 * sin(t * 1.4 + i)
	for i in sleigh_bells.size():
		(sleigh_bells[i].get_child(0) as Node3D).rotation = Vector3(0, t * 0.7, 0.25 * sin(t * 3.0 + i))
	_tree_star.rotation.y = t * 0.35
