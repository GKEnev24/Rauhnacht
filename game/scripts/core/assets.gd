class_name Assets
## Spawns the Blender-built models and gives their named surfaces the shared game materials.

const TEX := "res://assets/textures/%s_%s.png"
# Reciprocal of each texture's mean luminance, so a tint keeps its intended brightness.
const GAIN := {"wood": 20.5, "planks": 27.5, "plaster": 2.0, "stone": 11.7, "shingles": 28.0, "bark": 31.1, "rock": 19.7, "needles": 71.0}
const UV := {"wood": 0.8, "planks": 0.62, "plaster": 0.4, "stone": 0.36, "shingles": 0.42, "bark": 0.8, "rock": 0.4, "needles": 0.9}
const GOLDS := ["d8b04a", "c79a45", "b98a3c", "c08f3e", "e2b650"]

static var _scenes := {}
static var _materials := {}


static func spawn(path: String) -> Node3D:
	if not _scenes.has(path):
		_scenes[path] = load("res://assets/models/%s.glb" % path)
	var node: Node3D = _scenes[path].instantiate()
	for mi: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		dress(mi.mesh)
	for cs: CollisionShape3D in node.find_children("*", "CollisionShape3D", true, false):
		if cs.shape is ConcavePolygonShape3D:
			cs.shape.backface_collision = true
	return node


static func mesh(path: String) -> Mesh:
	var n := spawn(path)
	var m: Mesh = (n.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	n.free()
	return m


static func dress(m: Mesh) -> void:
	if m == null or m.has_meta("dressed"):
		return
	m.set_meta("dressed", true)
	for i in m.get_surface_count():
		var src := m.surface_get_material(i)
		if src:
			m.surface_set_material(i, material(src.resource_name))


static func texture(name: String, kind: String) -> Texture2D:
	return load(TEX % [name, kind])


static func shader(name: String, params := {}) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/%s.gdshader" % name)
	for k: String in params:
		mat.set_shader_parameter(k, params[k])
	return mat


static func material(full: String) -> Material:
	full = full.split(".")[0]
	if not _materials.has(full):
		var parts := full.split("_")
		var tinted := parts.size() > 1
		_materials[full] = _make(parts[0], Color(parts[1]) if tinted else Color.WHITE, tinted, parts[1] if tinted else "")
	return _materials[full]


static func _make(kind: String, tint: Color, tinted: bool, hex: String) -> Material:
	if GAIN.has(kind):
		var leaf := kind == "needles"
		var m := shader("surface", {
			"albedo_tex": texture(kind, "a"), "normal_tex": texture(kind, "n"), "tint": tint, "uv_scale": UV[kind],
			"tint_gain": GAIN[kind] if tinted else 0.0, "snow_amount": 0.66 if leaf else 0.92, "sway": 1.0 if leaf else 0.0, "normal_depth": 0.8 if leaf else 1.0})
		return m
	match kind:
		"snow":
			return shader("snow", {"normal_tex": texture("snow", "n")})
		"window":
			return shader("window")
		"flame":
			return shader("flame")
		"bulb":
			return shader("bulb", {"tint": tint, "power": 1.9 if hex != "ffffff" else 1.2, "twinkle": 0.45 if hex != "ffffff" else 0.0})
		"starlight":
			return shader("bulb", {"tint": Color("ffc45e"), "power": 2.6})
		"hush":
			return shader("hush")
		"husheye":
			return shader("bulb", {"tint": Color("bcd8ff"), "power": 5.0})
	var s := StandardMaterial3D.new()
	s.albedo_color = tint
	match kind:
		"ice":
			s.albedo_color = Color(0.62, 0.80, 0.92, 0.75)
			s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			s.roughness = 0.08
		"glass":
			s.albedo_color = Color(1.0, 0.92, 0.75, 0.13)
			s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			s.roughness = 0.1
			s.cull_mode = BaseMaterial3D.CULL_DISABLED
		"metal":
			_textured(s, "metal", 1.2)
			s.albedo_color = tint if tinted else Color(0.2, 0.2, 0.22)
			s.metallic = 0.85
			s.roughness = 0.55
		"gloss":
			s.roughness = 0.26
			if GOLDS.has(hex):
				s.metallic = 0.9
				s.roughness = 0.3
				s.albedo_color = tint.lightened(0.15)
			else:
				s.clearcoat_enabled = true
				s.clearcoat = 0.5
		"cloth", "knit", "fur":
			_textured(s, "knit" if kind == "knit" else "cloth", {"cloth": 1.7, "knit": 2.6, "fur": 5.0}[kind])
			s.albedo_color = (tint * (1.12 if kind == "cloth" else 1.2)).clamp()
			s.normal_scale = {"cloth": 0.6, "knit": 1.3, "fur": 1.6}[kind]
			s.rim_enabled = true
			s.rim = 0.45 if kind == "fur" else 0.25
			s.rim_tint = 0.6
		"furpaint":
			_textured(s, "cloth", 4.0)
			s.vertex_color_use_as_albedo = true
			s.rim_enabled = true
			s.rim = 0.35
		"skin":
			s.roughness = 0.62
			s.subsurf_scatter_enabled = true
			s.subsurf_scatter_strength = 0.18
			s.subsurf_scatter_skin_mode = true
			s.rim_enabled = true
			s.rim = 0.15
		"blush":
			s.albedo_color = Color(0.90, 0.42, 0.36, 0.42)
			s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			s.roughness = 0.7
		"wax":
			s.albedo_color = Color(0.95, 0.90, 0.78)
			s.emission_enabled = true
			s.emission = Color(0.9, 0.45, 0.15)
			s.emission_energy_multiplier = 0.25
		"paper":
			s.albedo_color = Color(0.98, 0.93, 0.78)
			s.emission_enabled = true
			s.emission = Color(1.0, 0.75, 0.35)
			s.emission_energy_multiplier = 0.9
			s.cull_mode = BaseMaterial3D.CULL_DISABLED
		_:
			push_warning("Unknown surface '%s'" % kind)
	return s


static func _textured(s: StandardMaterial3D, tex: String, scale: float) -> void:
	s.albedo_texture = texture(tex, "a")
	s.normal_enabled = true
	s.normal_texture = texture(tex, "n")
	s.roughness = 0.9
	s.uv1_scale = Vector3(scale, scale, scale)
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC


## Sets a per-instance shader parameter on every mesh below node.
static func set_param(node: Node, param: StringName, value: Variant) -> void:
	if node is GeometryInstance3D:
		node.set_instance_shader_parameter(param, value)
	for c in node.get_children():
		set_param(c, param, value)


## A soft round sprite used by snow, smoke and embers.
static func puff() -> GradientTexture2D:
	if not _materials.has("#puff"):
		var g := Gradient.new()
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.45), Color(1, 1, 1, 0)])
		g.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
		var t := GradientTexture2D.new()
		t.gradient = g
		t.width = 64
		t.height = 64
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(0.5, 0.0)
		_materials["#puff"] = t
	return _materials["#puff"]


static func sprite_material(color: Color, additive := false, lit := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = puff()
	m.albedo_color = color
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX if lit else BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if additive else BaseMaterial3D.BLEND_MODE_MIX
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	return m


static func fade(from: Color, mid: Color, to: Color) -> GradientTexture1D:
	var g := Gradient.new()
	g.colors = PackedColorArray([from, mid, to])
	g.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	var t := GradientTexture1D.new()
	t.gradient = g
	return t
