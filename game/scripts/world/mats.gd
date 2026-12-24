class_name Mats
## Every material in the world, by name, and the loading of props and buildings.

const TEX := "res://assets/materials/%s_%s.jpg"
## name: texture set, metres covered by one tile, tint, extras
const SURFACES := {
	"stone": ["stone", 2.6, Color(1.02, 1.16, 1.42)], "plaster": ["plaster", 3.0, Color(0.86, 0.82, 0.76)], "siding": ["siding", 2.2, Color(0.90, 0.82, 0.76)], "plank": ["plank", 2.4, Color(1.05, 1.0, 0.96)],
	"plank_old": ["plank_old", 2.4, Color(0.80, 0.76, 0.73)], "beam": ["plank_old", 1.5, Color(0.72, 0.62, 0.54)], "shake": ["shake", 2.6, Color(0.62, 0.56, 0.5)], "slate": ["slate", 2.0, Color(0.8, 0.82, 0.9)],
	"snow": ["snow", 2.4, Color(1.35, 1.40, 1.48)], "iron": ["iron", 1.2, Color(0.85, 0.85, 0.88), 0.85], "rust": ["rust", 1.4, Color(0.62, 0.55, 0.5), 0.6], "steel": ["steel", 1.0, Color(0.9, 0.92, 0.96), 1.0],
	"brass": ["steel", 1.0, Color(0.78, 0.50, 0.20), 1.0], "flag": ["cobble", 3.4, Color(0.36, 0.38, 0.43)], "marble": ["marble", 3.0, Color(0.72, 0.70, 0.70)], "ashlar": ["marble", 2.2, Color(0.74, 0.72, 0.67)], "bark": ["bark", 1.6, Color(1.45, 1.42, 1.40)], "birch": ["bark", 1.6, Color(1.5, 1.46, 1.38)],
	"rope": ["rope", 0.4, Color(0.7, 0.62, 0.5)], "cloth": ["cloth", 0.8, Color(0.6, 0.5, 0.42)], "hide": ["leather", 1.2, Color(2.6, 1.9, 1.4)], "leather": ["leather", 0.8, Color(1.6, 1.1, 0.8)], "charred": ["plank_old", 1.5, Color(0.09, 0.08, 0.08)],
	"masonry": ["marble", 2.6, Color(0.50, 0.47, 0.42)], "slab": ["marble", 2.8, Color(0.33, 0.32, 0.31)], "vault": ["plaster", 5.0, Color(0.56, 0.62, 0.76)], "old_bone": ["plaster", 0.8, Color(0.62, 0.68, 0.76)],
	"pit_beam": ["plank_old", 1.5, Color(0.46, 0.50, 0.56)], "pit_plank": ["plank_old", 2.4, Color(0.52, 0.56, 0.62)],
	"cutwood": ["beam", 0.6, Color(2.6, 2.8, 3.0)], "rock": ["cliff", 1.4, Color(1.0, 0.98, 1.0)], "wax": ["plaster", 3.0, Color(0.95, 0.85, 0.65)], "paving": ["paving", 2.4, Color(0.7, 0.7, 0.75)],
	"edge": ["steel", 0.3, Color(1.5, 1.55, 1.6), 1.0], "black_steel": ["iron", 0.5, Color(0.75, 0.75, 0.85), 0.95], "linen": ["cloth", 0.7, Color(1.5, 1.4, 1.2)], "wool": ["cloth", 0.35, Color(0.62, 0.22, 0.16)], "horn": ["bark", 0.5, Color(0.22, 0.18, 0.15)], "bone": ["plaster", 0.6, Color(0.72, 0.64, 0.48)],
}
static var _cache := {}
static var _scenes := {}
static var _owned := {}
static var _for := ""


static func tex(name: String, kind := "c") -> Texture2D:
	return load(TEX % [name, kind])


static func shader(name: String, params := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % name)
	for k: String in params:
		m.set_shader_parameter(k, params[k])
	return m


## A name that ends in "_in" is the same stuff under a roof, where no snow falls.
static func surface(name: String, snow := 0.0) -> Material:
	if name.ends_with("_in"):
		return surface(name.trim_suffix("_in"), 0.0)
	# Broken out of the cave's own rock
	if name.begins_with("scree_"):
		if not _cache.has(name):
			_cache[name] = surface("cave_" + name.trim_prefix("scree_"), 0.0).duplicate()
			_cache[name].set_shader_parameter("bare", 1.0)
			_cache[name].set_shader_parameter("ore", 0.0)
			_cache[name].set_shader_parameter("scale", 0.5)
		return _cache[name]
	var key := "%s%.1f" % [name, snow]
	if _cache.has(key):
		return _cache[key]
	var m: Material
	match name:
		"glass_lit":
			m = shader("window")
		"glass", "void":
			m = StandardMaterial3D.new()
			m.albedo_color = Color(0.012, 0.014, 0.02)
			m.roughness = 0.08 if name == "glass" else 1.0
		"coals", "coals_cold":
			m = StandardMaterial3D.new()
			m.albedo_color = Color(0.03, 0.02, 0.02)
			m.emission_enabled = true
			m.emission_texture = tex("rock_vein", "r")
			m.emission = Color(1.0, 0.22, 0.03) if name == "coals" else Color(0.06, 0.30, 1.0)
			m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
			m.emission_energy_multiplier = 5.0
		"rune", "rune_edge", "holy":
			m = StandardMaterial3D.new()
			m.albedo_color = Color(0.2, 0.25, 0.3)
			m.metallic = 0.8
			m.roughness = 0.25
			m.emission_enabled = true
			m.emission = {"rune": Color(0.35, 0.75, 1.0), "rune_edge": Color(0.25, 0.55, 1.0), "holy": Color(1.0, 0.85, 0.5)}[name]
			m.emission_energy_multiplier = {"rune": 4.0, "rune_edge": 0.9, "holy": 6.0}[name]
		"ice_clear":
			m = StandardMaterial3D.new()
			m.albedo_color = Color(0.42, 0.58, 0.72, 0.62)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
			m.roughness = 0.12
			m.metallic_specular = 0.7
		"shard_ice":
			m = shader("shard", {"albedo_tex": tex("ice"), "normal_tex": tex("rock", "n")})
		"cave_mine":
			m = shader("rock", {"albedo_tex": tex("cliff"), "normal_tex": tex("cliff", "n"), "orm_tex": tex("cliff", "r"), "floor_tex": tex("gravel"), "tint": Color(0.56, 0.82, 1.25), "floor_tint": Color(0.60, 0.60, 0.64), "rough": 1.0, "scale": 0.24, "ore": 1.0})
		"cave_burrow":
			m = shader("rock", {"albedo_tex": tex("cliff"), "normal_tex": tex("cliff", "n"), "orm_tex": tex("cliff", "r"), "floor_tex": tex("dirt"), "tint": Color(0.56, 0.68, 0.86), "floor_tint": Color(0.40, 0.42, 0.46), "rough": 1.0, "scale": 0.24})
		"cave_salt":
			m = shader("rock", {"albedo_tex": tex("marble"), "normal_tex": tex("cliff", "n"), "orm_tex": tex("cliff", "r"), "floor_tex": tex("marble"), "tint": Color(0.70, 0.56, 0.50), "floor_tint": Color(0.60, 0.52, 0.48), "rough": 0.62, "scale": 0.20})
		"cave_lair":
			m = shader("rock", {"albedo_tex": tex("ice"), "normal_tex": tex("rock", "n"), "orm_tex": tex("ice", "r"), "floor_tex": tex("snow"), "tint": Color(0.72, 0.86, 1.0), "floor_tint": Color(0.40, 0.47, 0.56), "rough": 0.75, "scale": 0.13, "glow": Color(0.03, 0.12, 0.22), "deep": 1.0})
		_:
			var s: Array = SURFACES.get(name, SURFACES["rock"])
			m = shader("surface", {"albedo_tex": tex(s[0]), "normal_tex": tex(s[0], "n"), "orm_tex": tex(s[0], "r"), "snow_n": tex("snow", "n"), "tint": s[2], "uv_scale": 1.0 / s[1], "metal": s[3] if s.size() > 3 else 0.0, "snow": snow if name != "snow" else 0.0, "worn": 1.0 if name in ["flag", "paving", "slab"] else 0.0, "rough": {"ashlar": 11.0, "masonry": 12.0, "slab": 5.5}.get(name, 1.0), "blocks": {"masonry": Vector2(0.95, 0.42), "slab": Vector2(1.15, 0.80)}.get(name, Vector2.ZERO), "wall": {"stone": 1.0, "plaster": 0.6, "slate": 0.5, "masonry": 0.7, "vault": 0.6}.get(name, 0.0)})
	_cache[key] = m
	return m


## Re-dresses an imported scan in the world's surface shader, keeping its own textures.
static func scanned(src: Material, snow: float) -> Material:
	if not src is BaseMaterial3D:
		return src
	var key := "%d_%.1f" % [src.get_instance_id(), snow]
	if not _cache.has(key):
		_owned.get_or_add(_for, []).append(key)
		var b: BaseMaterial3D = src
		if "flame" in src.resource_name:
			# A candle's flame only adds light; its picture has a dark edge that must not show
			var f := StandardMaterial3D.new()
			f.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			f.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			f.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			f.cull_mode = BaseMaterial3D.CULL_DISABLED
			f.albedo_texture = b.emission_texture
			f.albedo_color = Color(2.6, 2.2, 1.7)
			_cache[key] = f
		elif b.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or b.albedo_texture == null:
			_cache[key] = src
		else:
			_cache[key] = shader("surface", {"albedo_tex": b.albedo_texture, "normal_tex": b.normal_texture if b.normal_enabled else tex("plaster", "n"), "orm_tex": b.roughness_texture, "snow_n": tex("snow", "n"), "metal_map": b.metallic if b.metallic_texture else 0.0, "snow": snow, "rough": 1.0})
	return _cache[key]


static func dress(node: Node, snow: float) -> void:
	for m: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		for i in m.mesh.get_surface_count():
			var src := m.mesh.surface_get_material(i)
			m.set_surface_override_material(i, scanned(src, snow))


static func keep(name: String, scene: PackedScene) -> void:
	_scenes[name] = scene


## Lets go of props that nobody is near any more; whatever still stands somewhere stays with those who use it.
static func forget(names: Array) -> void:
	for n: String in names:
		for k: String in _owned.get(n, []):
			_cache.erase(k)
		_owned.erase(n)
		_scenes.erase(n)


static func prop(name: String, snow := 0.0, child := -1) -> Node3D:
	_for = name
	if not _scenes.has(name):
		_scenes[name] = load("res://assets/props/%s.gltf" % name)
	var n: Node3D = _scenes[name].instantiate()
	if child >= 0:
		var keep: Node3D = n.find_children("*", "MeshInstance3D", true, false)[child]
		for c: Node in n.find_children("*", "MeshInstance3D", true, false):
			if c != keep:
				c.get_parent().remove_child(c)
				c.free()
		keep.position = Vector3.ZERO
	dress(n, snow)
	return n


static func building_mesh(name: String) -> Mesh:
	return _buildings()[name]


static func has_building(name: String) -> bool:
	return _buildings().has(name)


static func _buildings() -> Dictionary:
	if not _scenes.has("_b"):
		var s: Node = load("res://assets/buildings/buildings.glb").instantiate()
		var d := {}
		for m: MeshInstance3D in s.find_children("*", "MeshInstance3D", true, false):
			d[String(m.name)] = m.mesh
		_scenes["_b"] = d
		s.free()
	return _scenes["_b"]


static func building(name: String, snow := 0.9) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = name
	m.mesh = building_mesh(name)
	for i in m.mesh.get_surface_count():
		m.set_surface_override_material(i, surface(m.mesh.surface_get_material(i).resource_name, snow))
	return m


static func weapon(name: String) -> MeshInstance3D:
	if not _scenes.has("_w"):
		var s: Node = load("res://assets/weapons/weapons.glb").instantiate()
		var d := {}
		for m: MeshInstance3D in s.find_children("*", "MeshInstance3D", true, false):
			d[String(m.name)] = m.mesh
		_scenes["_w"] = d
		s.free()
	var w := MeshInstance3D.new()
	w.mesh = _scenes["_w"][name]
	for i in w.mesh.get_surface_count():
		w.set_surface_override_material(i, surface(w.mesh.surface_get_material(i).resource_name))
	return w


## A Percht mask on its own, taken from one of the characters. Its middle is the origin.
static func mask(who: String) -> Node3D:
	var key := "mask_" + who
	if not _cache.has(key):
		var p := Person.create(who)
		for m in p.meshes:
			if m.mesh.surface_get_material(0).resource_name.begins_with("mask"):
				_cache[key] = [m.mesh, m.get_surface_override_material(0)]
		p.free()
	var n := Node3D.new()
	var i := MeshInstance3D.new()
	i.mesh = _cache[key][0]
	i.material_override = _cache[key][1]
	i.position = -i.mesh.get_aabb().get_center()
	n.add_child(i)
	return n


static func solid(m: MeshInstance3D, layer := 1) -> StaticBody3D:
	var b := StaticBody3D.new()
	var s := CollisionShape3D.new()
	var key := "col_%d" % m.mesh.get_instance_id()
	if not _cache.has(key):
		_cache[key] = _solid_parts(m.mesh).create_trimesh_shape()
	s.shape = _cache[key]
	b.collision_layer = layer
	b.collision_mask = 0
	b.add_child(s)
	m.add_child(b)
	return b


## Icicles hang at head height under low eaves and must not stop anyone at a door.
static func _solid_parts(mesh: Mesh) -> Mesh:
	var keep := ArrayMesh.new()
	for i in mesh.get_surface_count():
		var mat := mesh.surface_get_material(i)
		if mat == null or not mat.resource_name in ["ice_clear", "void"]:
			keep.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, mesh.surface_get_arrays(i))
	return keep


static func sprite(color: Color, add := false, tex_: Texture2D = null) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if add else BaseMaterial3D.BLEND_MODE_MIX
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.vertex_color_use_as_albedo = true
	m.albedo_color = color
	m.albedo_texture = tex_ if tex_ else soft_dot()
	m.proximity_fade_enabled = true
	m.proximity_fade_distance = 0.3
	# Fog adds its colour to the whole square of a card that only adds light
	m.disable_fog = add
	return m


static func soft_dot() -> Texture2D:
	if not _cache.has("dot"):
		var g := Gradient.new()
		g.set_color(0, Color.WHITE)
		g.set_color(1, Color(1, 1, 1, 0))
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 64
		t.height = 64
		_cache["dot"] = t
	return _cache["dot"]


static func ramp(colors: Array) -> GradientTexture1D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(range(colors.size()).map(func(i: int) -> float: return float(i) / (colors.size() - 1)))
	g.colors = PackedColorArray(colors)
	var t := GradientTexture1D.new()
	t.gradient = g
	t.use_hdr = true
	return t


## A torn, cloudy puff: noise eaten away towards the rim.
static func wisp() -> Texture2D:
	if not _cache.has("wisp"):
		var noise := FastNoiseLite.new()
		noise.frequency = 0.035
		noise.fractal_octaves = 4
		var img := Image.create(128, 128, true, Image.FORMAT_RGBA8)
		for y in 128:
			for x in 128:
				var r := Vector2(x - 63.5, y - 63.5).length() / 63.5
				img.set_pixel(x, y, Color(1, 1, 1, clampf((1.0 - r) * 1.5 + noise.get_noise_2d(x, y) * 1.3 - 0.25, 0.0, 1.0) * smoothstep(1.0, 0.7, r)))
		img.generate_mipmaps()
		_cache["wisp"] = ImageTexture.create_from_image(img)
	return _cache["wisp"]


## The same puff, but lit by whatever burns or shines near it, so that it never glows in the dark.
static func haze() -> StandardMaterial3D:
	if not _cache.has("haze"):
		var m: StandardMaterial3D = sprite(Color(1.7, 1.7, 1.7), false, wisp()).duplicate()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
		m.proximity_fade_enabled = true
		m.proximity_fade_distance = 0.5
		_cache["haze"] = m
	return _cache["haze"]
