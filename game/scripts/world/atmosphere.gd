class_name Atmosphere
extends Node3D
## Sky, moonlight, fog, snowfall and wind. Moods blend into one another.

const MOODS := {
	"dusk": {"zenith": Color("1a1f33"), "horizon": Color("6b5362"), "stars": 0.35, "cloud": 0.75, "moon": 1.20, "moon_c": Color("a9b4e0"), "ambient": Color("7d7a97"), "ambient_e": 0.94, "fog": Color("4d4556"), "fog_d": 0.002, "vol": 0.006, "snow": 0.35, "gust": 0.18, "sat": 0.94},
	"title": {"zenith": Color("05070d"), "horizon": Color("2c2024"), "stars": 0.2, "cloud": 0.85, "moon": 1.08, "moon_c": Color("9fb2dc"), "ambient": Color("4c5468"), "ambient_e": 0.5, "fog": Color("1c1a20"), "fog_d": 0.004, "vol": 0.014, "snow": 1.0, "gust": 0.35, "sat": 0.82},
	"night": {"zenith": Color("070c1b"), "horizon": Color("1d2c47"), "stars": 0.8, "cloud": 0.45, "moon": 1.52, "moon_c": Color("a8c0f0"), "ambient": Color("5e7197"), "ambient_e": 1.08, "fog": Color("202e46"), "fog_d": 0.0016, "vol": 0.005, "snow": 0.30, "gust": 0.2, "sat": 0.90},
	"forest": {"zenith": Color("091225"), "horizon": Color("294252"), "stars": 0.4, "cloud": 0.6, "moon": 1.74, "moon_c": Color("a5c3e8"), "ambient": Color("597688"), "ambient_e": 1.42, "fog": Color("233643"), "fog_d": 0.0038, "vol": 0.01, "snow": 0.25, "gust": 0.15, "sat": 0.84},
	"lake": {"zenith": Color("0a1c3d"), "horizon": Color("416388"), "stars": 1.1, "cloud": 0.25, "moon": 2.09, "moon_c": Color("b5cdf8"), "ambient": Color("6d8bb3"), "ambient_e": 0.68, "fog": Color("2b435c"), "fog_d": 0.0016, "vol": 0.005, "snow": 0.2, "gust": 0.35, "sat": 0.86},
	"blizzard": {"zenith": Color("24324f"), "horizon": Color("596c88"), "stars": 0.0, "cloud": 1.0, "moon": 0.86, "moon_c": Color("a8b8d4"), "ambient": Color("788aa7"), "ambient_e": 1.35, "fog": Color("647999"), "fog_d": 0.030, "vol": 0.040, "snow": 1.0, "gust": 1.0, "sat": 0.72},
	# Red low in the sky and in nothing else: the snow stays white, or it all turns to brown
	"dread": {"zenith": Color("0f1220"), "horizon": Color("6e2f2a"), "stars": 0.0, "cloud": 0.9, "moon": 1.70, "moon_c": Color("c0bccb"), "ambient": Color("6f748d"), "ambient_e": 1.32, "fog": Color("3b3440"), "fog_d": 0.0024, "vol": 0.007, "snow": 0.45, "gust": 0.45, "sat": 0.96},
	# The same by day: a lid of cloud with a sore edge
	"omen": {"zenith": Color("5d6b82"), "horizon": Color("d9a48c"), "stars": 0.0, "cloud": 0.85, "moon": 1.9, "moon_c": Color("ffe0c6"), "ambient": Color("aab4c8"), "ambient_e": 1.45, "fog": Color("b3a9a9"), "fog_d": 0.0022, "vol": 0.005, "snow": 0.30, "gust": 0.35, "sat": 1.0, "day": 0.9, "dir": Vector3(0.6, 0.32, 0.5)},
	"cave": {"zenith": Color("000000"), "horizon": Color("020304"), "stars": 0.0, "cloud": 1.0, "moon": 0.00, "moon_c": Color("a8c0f0"), "ambient": Color("596c8d"), "ambient_e": 1.15, "fog": Color("090c10"), "fog_d": 0.018, "vol": 0.016, "snow": 0.0, "gust": 0.0, "sat": 0.88},
	"ice_cave": {"zenith": Color("000000"), "horizon": Color("04121c"), "stars": 0.0, "cloud": 1.0, "moon": 0.00, "moon_c": Color("a8c0f0"), "ambient": Color("6a9ecf"), "ambient_e": 0.84, "fog": Color("102b40"), "fog_d": 0.010, "vol": 0.015, "snow": 0.05, "gust": 0.0, "sat": 0.88},
	"nave": {"zenith": Color("000000"), "horizon": Color("060404"), "stars": 0.0, "cloud": 1.0, "moon": 0.00, "moon_c": Color("a8c0f0"), "ambient": Color("677186"), "ambient_e": 0.94, "fog": Color("1b120e"), "fog_d": 0.006, "vol": 0.011, "snow": 0.0, "gust": 0.0, "sat": 0.94},
	"burrow": {"zenith": Color("000000"), "horizon": Color("060403"), "stars": 0.0, "cloud": 1.0, "moon": 0.00, "moon_c": Color("ffd0a0"), "ambient": Color("78849b"), "ambient_e": 0.81, "fog": Color("181009"), "fog_d": 0.010, "vol": 0.012, "snow": 0.0, "gust": 0.0, "sat": 0.88},
	"crypt": {"zenith": Color("000000"), "horizon": Color("030303"), "stars": 0.0, "cloud": 1.0, "moon": 0.00, "moon_c": Color("a8c0f0"), "ambient": Color("7d8d7a"), "ambient_e": 1.22, "fog": Color("0d110d"), "fog_d": 0.016, "vol": 0.017, "snow": 0.0, "gust": 0.0, "sat": 0.80},
	"salt": {"zenith": Color("000000"), "horizon": Color("060404"), "stars": 0.0, "cloud": 1.0, "moon": 0.00, "moon_c": Color("ffd0c0"), "ambient": Color("7d849e"), "ambient_e": 0.94, "fog": Color("1c1412"), "fog_d": 0.012, "vol": 0.013, "snow": 0.0, "gust": 0.0, "sat": 0.82},
	"city": {"zenith": Color("120a0a"), "horizon": Color("bd4d1f"), "stars": 0.0, "cloud": 1.0, "moon": 1.42, "moon_c": Color("f09058"), "ambient": Color("6a5e67"), "ambient_e": 1.42, "fog": Color("763920"), "fog_d": 0.006, "vol": 0.011, "snow": 0.6, "gust": 0.35, "sat": 0.86},
	"dawn": {"zenith": Color("23344f"), "horizon": Color("c08a68"), "stars": 0.08, "cloud": 0.35, "moon": 1.88, "moon_c": Color("ffc79a"), "ambient": Color("8c94ac"), "ambient_e": 0.85, "fog": Color("927c78"), "fog_d": 0.0016, "vol": 0.007, "snow": 0.12, "gust": 0.05, "sat": 1.0},
	# By day "moon" is the sun; dir says where it stands
	"morning": {"zenith": Color("6484b4"), "horizon": Color("f2c4a0"), "stars": 0.0, "cloud": 0.35, "moon": 2.7, "moon_c": Color("ffc99a"), "ambient": Color("b4c0da"), "ambient_e": 1.45, "fog": Color("cdbab2"), "fog_d": 0.0016, "vol": 0.005, "snow": 0.10, "gust": 0.1, "sat": 1.0, "day": 0.8, "dir": Vector3(0.8, 0.24, -0.25)},
	"day": {"zenith": Color("3d6ca8"), "horizon": Color("b9cfe6"), "stars": 0.0, "cloud": 0.3, "moon": 2.5, "moon_c": Color("fff0dc"), "ambient": Color("a9bddc"), "ambient_e": 1.15, "fog": Color("b4c6dc"), "fog_d": 0.0014, "vol": 0.003, "snow": 0.08, "gust": 0.12, "sat": 1.02, "day": 1.0, "dir": Vector3(0.3, 0.45, 0.6)},
	"flurry": {"zenith": Color("a9b5c4"), "horizon": Color("d8dfe7"), "stars": 0.0, "cloud": 0.95, "moon": 1.4, "moon_c": Color("e6ebf2"), "ambient": Color("bcc6d4"), "ambient_e": 1.9, "fog": Color("ccd4de"), "fog_d": 0.0045, "vol": 0.008, "snow": 0.70, "gust": 0.3, "sat": 0.94, "day": 1.0, "dir": Vector3(0.3, 0.45, 0.6)},
	# Snow in the dark: a grey sky with the moon somewhere behind it, and no wind
	"snowfall": {"zenith": Color("141c2c"), "horizon": Color("33415a"), "stars": 0.0, "cloud": 0.95, "moon": 1.05, "moon_c": Color("b0c0de"), "ambient": Color("6a7a98"), "ambient_e": 1.30, "fog": Color("3a4860"), "fog_d": 0.0042, "vol": 0.009, "snow": 0.75, "gust": 0.12, "sat": 0.86},
	# A white morning in which a fir at eighty paces is a guess; by noon it has thinned
	"mist": {"zenith": Color("a3aebb"), "horizon": Color("d6d2cc"), "stars": 0.0, "cloud": 0.9, "moon": 1.15, "moon_c": Color("ffe6c8"), "ambient": Color("b6bfcc"), "ambient_e": 1.75, "fog": Color("d3d6da"), "fog_d": 0.040, "vol": 0.004, "snow": 0.04, "gust": 0.03, "sat": 0.90, "day": 0.9, "dir": Vector3(0.8, 0.24, -0.25)},
	"haze": {"zenith": Color("6f8fb8"), "horizon": Color("cfd8e2"), "stars": 0.0, "cloud": 0.55, "moon": 2.0, "moon_c": Color("ffefd8"), "ambient": Color("b0bfd6"), "ambient_e": 1.40, "fog": Color("c8d2de"), "fog_d": 0.0085, "vol": 0.003, "snow": 0.04, "gust": 0.06, "sat": 0.97, "day": 1.0, "dir": Vector3(0.3, 0.45, 0.6)},
	"frosty": {"zenith": Color("040a1c"), "horizon": Color("17304a"), "stars": 1.35, "cloud": 0.06, "moon": 1.75, "moon_c": Color("b4ccf8"), "ambient": Color("5a7399"), "ambient_e": 1.10, "fog": Color("1c2f4a"), "fog_d": 0.0011, "vol": 0.003, "snow": 0.03, "gust": 0.05, "sat": 0.94, "aurora": 0.75},
	"gold": {"zenith": Color("4b638f"), "horizon": Color("f0b070"), "stars": 0.0, "cloud": 0.4, "moon": 2.3, "moon_c": Color("ffb870"), "ambient": Color("aab4d0"), "ambient_e": 1.25, "fog": Color("c9a48c"), "fog_d": 0.0018, "vol": 0.006, "snow": 0.12, "gust": 0.15, "sat": 1.04, "day": 0.9, "dir": Vector3(-0.75, 0.22, 0.4)},
}
## What the sky does through a day: from this hour on, this mood. The weather of the day changes some of them.
const HOURS := [[0.0, "night"], [6.5, "morning"], [8.5, "day"], [14.0, "gold"], [16.5, "dusk"], [18.5, "night"]]
const INSIDE := ["cave", "ice_cave", "nave", "crypt", "salt", "burrow"]
## The skies that belong to an hour and not to a chapter.
const BY_HOUR := ["night", "morning", "day", "flurry", "gold", "dusk", "snowfall", "mist", "haze", "frosty"]
## The weather of each day, in turn, and what it makes of the hours. A night belongs to the day before it until morning comes.
const DAYS := ["clear", "snow", "mist", "clear", "snow", "frost"]
const TURNS := {
	"clear": {},
	"snow": {"morning": "flurry", "day": "flurry", "gold": "flurry", "night": "snowfall"},
	"mist": {"morning": "mist", "day": "haze"},
	"frost": {"night": "frosty"},
}
## What is said of it in the morning, and what it is good for.
const SAID := {
	"snow": "Snow today. Fish bite sooner.",
	"mist": "Mist until noon. Animals see little.",
	"frost": "Hard frost. A clear night ahead.",
}
const MOON := Vector3(-0.45, 0.42, -0.6)

## Where the light comes from, before and after a change.
var _dir_from := MOON
var _dir_to := MOON
var _dir := MOON

var env := Environment.new()
var current := ""
var flash := 0.0
## 1 while a scene is being filmed: faces and furs get more light.
var film := 0.0
var _now := {}
var _from := {}
var _to := {}
var _t := 1.0
var _dur := 1.0
var _sky: ShaderMaterial
var _moon := DirectionalLight3D.new()
var _fill := DirectionalLight3D.new()
var _rim := DirectionalLight3D.new()
var _bounce := DirectionalLight3D.new()
## Indoors, a soft shadowless light goes with the player, so that nothing near is ever plain black.
var _near := OmniLight3D.new()
var _flakes := GPUParticles3D.new()
var _streaks := GPUParticles3D.new()
var _time := 0.0
var _peaks := MeshInstance3D.new()
var _lens := ColorRect.new()
## Colour grading: what black, dark, middle, light and white become. The dark takes the colour of the sky, the light that of sun and moon.
const GREYS := [0.0, 0.22, 0.5, 0.80, 1.0]
## By day the shadows are deep and the snow is bright; by night nothing is taken from the dark.
const DEEP := [0.0, 0.135, 0.425, 0.835, 1.0]
var _grade := GradientTexture1D.new()
## How dark it is outside, for whatever shines by itself; and how thick the mist lies in the hollows
var night := 0.0
var mist := 0.0


func _ready() -> void:
	_sky = Mats.shader("sky", {"moon_dir": MOON, "aurora": 0.0})
	var sky := Sky.new()
	sky.sky_material = _sky
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.35
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.03
	env.glow_hdr_threshold = 1.1
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.set_glow_level(2, 0.7)
	env.set_glow_level(4, 0.5)
	env.set_glow_level(5, 0.3)
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 0.0
	env.fog_depth_curve = 1.0
	env.fog_sky_affect = 0.2
	env.fog_aerial_perspective = 0.25
	env.volumetric_fog_length = 80.0
	env.volumetric_fog_gi_inject = 0.0
	env.volumetric_fog_anisotropy = 0.55
	env.volumetric_fog_albedo = Color(0.62, 0.66, 0.74)
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.10
	_grade.gradient = Gradient.new()
	_grade.gradient.offsets = GREYS
	_grade.width = 256
	env.adjustment_color_correction = _grade
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	_moon.basis = Basis.looking_at(-MOON, Vector3.UP)
	_moon.shadow_enabled = true
	_moon.directional_shadow_blend_splits = true
	_moon.light_volumetric_fog_energy = 0.7
	_moon.light_specular = 0.22
	add_child(_moon)
	# People get a soft key and a cold rim that follow the camera, as on a film set; the land does not.
	for l: DirectionalLight3D in [_fill, _rim]:
		l.light_cull_mask = 2
		l.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
		l.light_volumetric_fog_energy = 0.0
		l.light_specular = 0.35
		add_child(l)
	# Moonlight thrown back up by the snow: it opens the undersides of eaves, boughs and faces
	_bounce.basis = Basis.looking_at(Vector3(0.25, 1, 0.3), Vector3.RIGHT)
	_bounce.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	_bounce.light_volumetric_fog_energy = 0.0
	_bounce.light_specular = 0.0
	add_child(_bounce)
	_near.omni_range = 17.0
	_near.omni_attenuation = 0.7
	_near.light_specular = 0.15
	_near.light_volumetric_fog_energy = 0.0
	add_child(_near)
	_fill.light_color = Color("c8d2ea")
	_rim.light_color = Color("a9c6ff")
	_snow(_flakes, 5200, Vector2(0.032, 0.032), Vector3(30, 3, 30), 9.0)
	_snow(_streaks, 5600, Vector2(0.018, 0.20), Vector3(28, 9, 28), 2.2)
	_streaks.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Y_TO_VELOCITY
	var pm: ParticleProcessMaterial = _streaks.process_material
	pm.direction = Vector3(1, -0.22, 0.25)
	pm.spread = 7.0
	pm.initial_velocity_min = 15.0
	pm.initial_velocity_max = 24.0
	(_streaks.draw_pass_1.material as ShaderMaterial).set_shader_parameter("tall", 1.0)
	var over := CanvasLayer.new()
	over.layer = -1
	_lens.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lens.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lens.material = Mats.shader("film")
	over.add_child(_lens)
	add_child(over)
	_raise_peaks()
	Game.settings_changed.connect(apply_quality)
	apply_quality()
	set_mood("night", 0.0)


## The mountains round the valley, a ring whose steps widen with distance.
func _raise_peaks() -> void:
	const A := 900
	const R := 96
	var v := PackedVector3Array()
	var idx := PackedInt32Array()
	for r in R:
		var far := 640.0 * pow(12.2, r / float(R - 1))
		for a in A:
			v.append(Vector3(cos(a * TAU / A) * far, 0, sin(a * TAU / A) * far))
			if r > 0:
				var i := r * A + a
				var j := r * A + (a + 1) % A
				idx.append_array([i - A, i, j, i - A, j, j - A])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_peaks.mesh = m
	_peaks.custom_aabb = AABB(Vector3(-8000, -100, -8000), Vector3(16000, 2200, 16000))
	_peaks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_peaks.material_override = Mats.shader("peaks", Terrain.land.merged({"rock_c": Mats.tex("cliff")}))
	add_child(_peaks)


func _snow(p: GPUParticles3D, amount: int, size: Vector2, box: Vector3, life: float) -> void:
	p.amount = amount
	p.lifetime = life
	p.preprocess = life
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3(-45, -40, -45), Vector3(90, 70, 90))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = box
	m.direction = Vector3(0.3, -1, 0.1)
	m.spread = 14.0
	m.initial_velocity_min = 1.1
	m.initial_velocity_max = 2.0
	m.gravity = Vector3.ZERO
	m.scale_min = 0.5
	m.scale_max = 1.4
	m.turbulence_enabled = true
	m.turbulence_noise_strength = 0.6
	m.turbulence_noise_scale = 4.0
	m.turbulence_influence_min = 0.03
	m.turbulence_influence_max = 0.10
	p.process_material = m
	var q := QuadMesh.new()
	q.size = size
	q.material = Mats.shader("flake")
	p.draw_pass_1 = q
	add_child(p)


func apply_quality() -> void:
	var q: int = Game.settings.quality  # 0 low, 1 medium, 2 high, 3 ultra
	_lens.visible = q >= 1
	env.ssao_enabled = q >= 1
	env.ssao_radius = 1.6
	env.ssao_intensity = 1.8
	env.ssil_enabled = q >= 2
	_mirror()
	env.ssr_max_steps = 40
	env.volumetric_fog_enabled = q >= 1
	RenderingServer.environment_set_volumetric_fog_volume_size([64, 64, 96, 128][q], [64, 64, 80, 96][q])
	_moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if q >= 2 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	# Shadows that grow softer with distance cost a search at every pixel; below Ultra all are equally soft
	_moon.light_angular_distance = 0.5 if q >= 3 else 0.0
	_moon.shadow_blur = 1.0 if q >= 3 else 1.6
	_moon.directional_shadow_max_distance = [45.0, 70.0, 100.0, 140.0][q]
	RenderingServer.directional_shadow_atlas_set_size([1024, 2048, 4096, 4096][q], true)
	var vp := get_viewport()
	vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED, Viewport.MSAA_2X][q]
	vp.use_debanding = true
	# How sharp the ground and the walls stay where one looks along them: 2, 4, 8 and 16 samples
	vp.anisotropic_filtering_level = [Viewport.ANISOTROPY_2X, Viewport.ANISOTROPY_4X, Viewport.ANISOTROPY_8X, Viewport.ANISOTROPY_16X][q]
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA if q >= 1 else Viewport.SCREEN_SPACE_AA_FXAA
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if q <= 1 else Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = [0.67, 0.85, 1.0, 1.0][q]
	vp.mesh_lod_threshold = [5.0, 3.0, 1.6, 1.0][q]
	vp.positional_shadow_atlas_size = [1024, 2048, 4096, 4096][q]


## Snow mirrors nothing, and ice has a mirror of its own (mirror.gd): these are only worked out on the floors under a roof, on Ultra.
func _mirror() -> void:
	env.ssr_enabled = Game.settings.quality >= 3 and current in INSIDE


static func at_hour(hour: float) -> String:
	var mood := "night"
	for h: Array in HOURS:
		if fposmod(hour, 24.0) >= h[0]:
			mood = h[1]
	return TURNS[weather(hour)].get(mood, mood)


## The weather at an hour counted from the first day: "clear", "snow", "mist" or "frost".
static func weather(hour: float) -> String:
	return DAYS[int(maxf(hour - HOURS[1][0], 0.0) / 24.0) % DAYS.size()]


## The weather right now, for whoever is out in it.
static func today() -> String:
	return weather(Game.state.hour)


func set_mood(name: String, seconds := 6.0) -> void:
	if name == current:
		return
	var cut := (name in INSIDE) != (current in INSIDE)
	current = name
	_to = {"day": 0.0, "aurora": 0.0}.merged(MOODS[name], true)
	_dir_from = _dir
	_dir_to = _to.get("dir", MOON)
	_to.erase("dir")
	_from = _now.duplicate() if _now.has("moon") else _to
	_t = 0.0
	_dur = maxf(seconds, 0.001)
	if seconds <= 0.0 or cut:
		_t = 1.0
		_blend(1.0)
	_mirror()
	_moon.visible = not name in INSIDE
	_peaks.visible = _moon.visible and name != "city" # that town lies under the valley
	# Under a roof it turns round and comes softly from above instead
	_bounce.basis = Basis.looking_at(Vector3(0.25, 1, 0.3) if _moon.visible else Vector3(0.35, -1, -0.45), Vector3.RIGHT)
	_near.visible = not _moon.visible
	_flakes.emitting = not name in INSIDE
	Person.icy = not name in ["burrow", "salt"]


## Houses close by, under whose roofs it does not snow, and whether the player is in one of them: there the wind is far away.
func roofs(houses: Array, indoors: bool) -> void:
	_roofed = indoors
	var into := []
	var size := []
	for h: Node3D in houses.slice(0, 8):
		var kind: String = h.get_meta("kind")
		var s := Rooms.half(kind)
		into.append(Projection(h.global_transform.affine_inverse()))
		size.append(Vector4(s.x, Rooms.GROUND + Rooms.HIGH[kind][1], s.y, Rooms.HIGH[kind][2]))
	for f: GPUParticles3D in [_flakes, _streaks]:
		var m: ShaderMaterial = f.draw_pass_1.material
		m.set_shader_parameter("roofed", into.size())
		if not into.is_empty():
			m.set_shader_parameter("roofs", into)
			m.set_shader_parameter("halls", size)


var _roofed := false
var _hush := 0.0


func _blend(k: float) -> void:
	for key: String in _to:
		var a: Variant = _from[key]
		_now[key] = a.lerp(_to[key], k) if a is Color else lerpf(a, _to[key], k)
	for u: String in ["zenith", "horizon", "stars", "cloud", "day", "aurora"]:
		_sky.set_shader_parameter(u, _now[u])
	# Sun and moon do not swing across the sky: one fades away, and then the other comes up
	_dir = _dir_from if k < 0.5 else _dir_to
	_sky.set_shader_parameter("moon_dir", _dir)
	_sky.set_shader_parameter("light_c", _now.moon_c)
	_moon.basis = Basis.looking_at(-_dir, Vector3.UP)
	Fire.sun = _now.day
	env.fog_light_color = _now.fog
	# Haze thickens with distance but never swallows the mountains on a clear night
	env.fog_density = clampf(0.50 + _now.fog_d * 110.0, 0.0, 1.0)
	env.fog_depth_end = 6.0 / _now.fog_d
	env.volumetric_fog_density = _now.vol
	env.adjustment_saturation = _now.sat
	_graded(_now.ambient.lerp(_now.zenith, 0.35), _now.moon_c, _now.day)
	night = (1.0 - smoothstep(0.0, 0.5, _now.day)) * (1.0 if _moon.visible else 0.0)
	# Thickest while the sun is low, thin at noon, and gone in a wind
	mist = lerpf(0.045, 0.022 if _dir.y < 0.3 else 0.006, _now.day) * (1.0 - smoothstep(0.2, 0.7, _now.gust))
	# Light one can see: the sun through trees and mist, softer the higher it stands
	_moon.light_volumetric_fog_energy = lerpf(1.1, 0.95 if _dir.y < 0.3 else 1.1, _now.day)
	for m: MeshInstance3D in get_tree().get_nodes_in_group("ice"):
		m.material_override.set_shader_parameter("night", night)
	_moon.light_energy = _now.moon * (1.0 if _dir_from == _dir_to else absf(2.0 * k - 1.0))
	_moon.light_color = _now.moon_c
	# A low sun would burn a hole into wet stone
	_moon.light_specular = lerpf(0.22, 0.05, _now.day)
	_near.light_color = Color(_now.ambient).lerp(Color(1.0, 0.85, 0.7), 0.4)
	_near.light_energy = 2.9
	_bounce.light_color = _now.moon_c.lerp(_now.ambient, 0.5)


func _graded(dark: Color, light: Color, day: float) -> void:
	# Only the colour of the two, not how bright they are
	var pure := func(c: Color, much: float) -> Vector3:
		var v := Vector3(c.r, c.g, c.b) / maxf(c.get_luminance(), 0.01)
		return Vector3.ONE.lerp(v.clampf(0.5, 1.7), much)
	var low: Vector3 = pure.call(dark, lerpf(0.20, 0.10, day))
	var high: Vector3 = pure.call(light, 0.13)
	var c := PackedColorArray()
	for i in GREYS.size():
		var g := lerpf(GREYS[i], DEEP[i], day)
		var v: Vector3 = Vector3.ONE * g * low.lerp(high, smoothstep(0.15, 0.75, g))
		c.append(Color(v.x, v.y, v.z).lerp(Color(g, g, g), smoothstep(0.8, 1.0, g)))
	_grade.gradient.colors = c


func _process(delta: float) -> void:
	if _t < 1.0:
		_t = minf(_t + delta / _dur, 1.0)
		_blend(smoothstep(0.0, 1.0, _t))
	flash = move_toward(flash, 0.0, delta * 2.5)
	env.tonemap_exposure = (lerpf(1.62, 1.22, _now.day) if _moon.visible else 1.9) + flash
	_time += delta
	# Wind comes in gusts that everything in the open feels together
	var gust := 0.72 + 0.28 * sin(_time * 0.37) * sin(_time * 0.21 + 1.3) + 0.22 * maxf(sin(_time * 0.83) * sin(_time * 0.17), 0.0)
	RenderingServer.global_shader_parameter_set("wind_strength", (0.25 + _now.gust) * gust if _moon.visible else 0.04)
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	_peaks.position = Vector3(snappedf(cam.global_position.x, 64.0), 0, snappedf(cam.global_position.z, 64.0))
	# Beams are only looked for while the moon is in the picture or just beside it
	var up_there := cam.global_position + _dir.normalized() * 1000.0
	var beams := 0.0
	var spot := Vector2(0.5, 0.5)
	if _moon.visible and Game.settings.quality >= 2 and not cam.is_position_behind(up_there):
		spot = cam.unproject_position(up_there) / get_viewport().get_visible_rect().size
		var out := (spot - Vector2(0.5, 0.5)).abs()
		beams = smoothstep(0.85, 0.5, maxf(out.x, out.y)) * _now.moon * (1.0 - 0.45 * _now.cloud) * (1.0 - 0.8 * _now.day)
	_lens.material.set_shader_parameter("moon", Vector3(spot.x, spot.y, beams))
	_lens.material.set_shader_parameter("moon_c", _now.moon_c)
	var side := cam.global_basis.x
	var fwd := (-cam.global_basis.z * Vector3(1, 0, 1)).normalized()
	var lift := clampf(_now.ambient_e / 0.4, 0.6, 1.15)
	_fill.basis = Basis.looking_at(fwd * 0.45 + side + Vector3.DOWN * 0.6)
	_fill.light_energy = (0.50 + 0.25 * film) * lift
	_rim.basis = Basis.looking_at(-fwd + side * 0.55 + Vector3.DOWN * 0.6)
	_rim.light_energy = (0.75 + 0.5 * film) * lift
	_rim.light_color = _now.moon_c
	_near.global_position = cam.global_position + fwd * 5.0 + Vector3.UP * 1.6
	var ahead := -cam.global_basis.z * Vector3(1, 0, 1) * 8.0
	_flakes.global_position = cam.global_position + ahead + Vector3(-3, 9, 0)
	_streaks.global_position = cam.global_position + ahead + Vector3(-14, 3, -4)
	var low: float = 0.45 if Game.settings.quality == 0 else 1.0
	_flakes.amount_ratio = clampf(_now.snow, 0.02, 1.0) * low
	_streaks.emitting = _now.gust > 0.55
	_streaks.amount_ratio = clampf((_now.gust - 0.5) * 2.0, 0.02, 1.0) * low
	var swell := 0.8 + 0.2 * sin(_time * 0.4) * sin(_time * 0.23 + 1.0)
	_hush = move_toward(_hush, 1.0 if _roofed else 0.0, delta * 1.5)
	_lens.material.set_shader_parameter("frost", smoothstep(0.6, 1.0, _now.gust) * (1.0 - _hush))
	# What the snow throws up and the blue of the sky do not come through floors and roofs
	_bounce.light_energy = (_now.moon * 0.34 if _moon.visible else 0.75) * (1.0 - 0.85 * _hush)
	var grey: float = (_now.ambient as Color).get_luminance()
	env.ambient_light_color = (_now.ambient as Color).lerp(Color(grey * 1.06, grey, grey * 0.92), 0.8 * _hush)
	env.ambient_light_energy = _now.ambient_e * (1.0 - 0.45 * _hush)
	swell *= 1.0 - 0.7 * _hush
	Sound.layer("loop_wind", (0.03 + _now.gust * 0.13) * swell if not current in INSIDE else 0.0)
	Sound.layer("loop_blizzard", maxf(_now.gust - 0.4, 0.0) * 0.36 * swell)
	Sound.layer("loop_cave", 0.35 if current in INSIDE else 0.0)
