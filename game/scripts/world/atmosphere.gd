class_name Atmosphere
extends Node3D
## Sky, moonlight, fog, snowfall and wind. Moods blend smoothly into one another.

const MOODS := {
	"storm": {"zenith": Color("0a1430"), "horizon": Color("2c3953"), "stars": 0.15, "aurora": 0.0, "cloud": 1.0, "moon": 0.55, "ambient": Color("657494"), "ambient_e": 0.50, "fog": Color("32425e"), "fog_d": 0.0135, "vol": 0.020, "snow": 0.55, "wind": 0.45, "gust": 0.35},
	"village": {"zenith": Color("091230"), "horizon": Color("32415e"), "stars": 0.65, "aurora": 0.0, "cloud": 0.55, "moon": 0.75, "ambient": Color("6a7a9b"), "ambient_e": 0.50, "fog": Color("354664"), "fog_d": 0.0075, "vol": 0.014, "snow": 0.4, "wind": 0.25, "gust": 0.18},
	"forest": {"zenith": Color("07132a"), "horizon": Color("28404a"), "stars": 0.4, "aurora": 0.0, "cloud": 0.6, "moon": 0.75, "ambient": Color("58747f"), "ambient_e": 0.46, "fog": Color("2e454f"), "fog_d": 0.016, "vol": 0.030, "snow": 0.3, "wind": 0.25, "gust": 0.16},
	"lake": {"zenith": Color("081634"), "horizon": Color("395670"), "stars": 1.0, "aurora": 0.28, "cloud": 0.2, "moon": 1.0, "ambient": Color("7086a5"), "ambient_e": 0.50, "fog": Color("3c5670"), "fog_d": 0.0065, "vol": 0.010, "snow": 0.18, "wind": 0.3, "gust": 0.25},
	"blizzard": {"zenith": Color("141f3a"), "horizon": Color("3e4c65"), "stars": 0.0, "aurora": 0.0, "cloud": 1.0, "moon": 0.35, "ambient": Color("76849e"), "ambient_e": 0.56, "fog": Color("475670"), "fog_d": 0.032, "vol": 0.040, "snow": 1.0, "wind": 1.0, "gust": 1.0},
	"summit": {"zenith": Color("060c20"), "horizon": Color("253147"), "stars": 0.5, "aurora": 0.0, "cloud": 0.7, "moon": 0.7, "ambient": Color("5f6c8a"), "ambient_e": 0.44, "fog": Color("293651"), "fog_d": 0.010, "vol": 0.016, "snow": 0.35, "wind": 0.5, "gust": 0.4},
	"hush": {"zenith": Color("03050f"), "horizon": Color("12182b"), "stars": 0.0, "aurora": 0.0, "cloud": 1.0, "moon": 0.18, "ambient": Color("49526e"), "ambient_e": 0.32, "fog": Color("131a2b"), "fog_d": 0.022, "vol": 0.030, "snow": 0.6, "wind": 0.7, "gust": 0.5},
	"feast": {"zenith": Color("08112c"), "horizon": Color("334963"), "stars": 1.2, "aurora": 1.0, "cloud": 0.05, "moon": 0.95, "ambient": Color("70829e"), "ambient_e": 0.48, "fog": Color("364b65"), "fog_d": 0.0035, "vol": 0.007, "snow": 0.26, "wind": 0.1, "gust": 0.06},
}
const MOON := Vector3(-0.45, 0.42, -0.6)

var env := Environment.new()
var current := ""
var wind := 0.3
var _now := {}
var _from := {}
var _to := {}
var _t := 1.0
var _dur := 1.0
var _sky: ShaderMaterial
var _moon := DirectionalLight3D.new()
var _flakes := GPUParticles3D.new()
var _streaks := GPUParticles3D.new()
var _time := 0.0


func _ready() -> void:
	_sky = Assets.shader("sky", {"moon_dir": MOON})
	var sky := Sky.new()
	sky.sky_material = _sky
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.25
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_intensity = 0.65
	env.glow_strength = 1.05
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.set_glow_level(1, 0.6)
	env.set_glow_level(2, 1.0)
	env.set_glow_level(4, 0.9)
	env.set_glow_level(6, 0.5)
	env.fog_enabled = true
	env.fog_sky_affect = 0.25
	env.fog_aerial_perspective = 0.35
	env.volumetric_fog_length = 70.0
	env.volumetric_fog_gi_inject = 0.0
	env.volumetric_fog_anisotropy = 0.35
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.08
	env.adjustment_contrast = 1.08
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	_moon.basis = Basis.looking_at(-MOON, Vector3.UP)
	_moon.light_color = Color("b9ccf5")
	_moon.shadow_enabled = true
	_moon.light_angular_distance = 0.6
	_moon.directional_shadow_blend_splits = true
	_moon.shadow_blur = 1.4
	_moon.light_volumetric_fog_energy = 0.8
	add_child(_moon)

	_snow(_flakes, 5200, Vector2(0.035, 0.035), Vector3(34, 3, 34), 9.0)
	_snow(_streaks, 5200, Vector2(0.022, 0.20), Vector3(30, 9, 30), 2.2)
	_streaks.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Y_TO_VELOCITY
	var pm: ParticleProcessMaterial = _streaks.process_material
	pm.direction = Vector3(1, -0.22, 0.25)
	pm.spread = 7.0
	pm.initial_velocity_min = 15.0
	pm.initial_velocity_max = 24.0
	(_streaks.draw_pass_1.material as StandardMaterial3D).billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y

	Game.settings_changed.connect(apply_quality)
	apply_quality()
	set_mood("village", 0.0)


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
	m.scale_max = 1.5
	m.turbulence_enabled = true
	m.turbulence_noise_strength = 0.6
	m.turbulence_noise_scale = 4.0
	m.turbulence_influence_min = 0.03
	m.turbulence_influence_max = 0.10
	p.process_material = m
	var q := QuadMesh.new()
	q.size = size
	q.material = Assets.sprite_material(Color(0.88, 0.93, 1.0, 0.85), false, false)
	p.draw_pass_1 = q
	add_child(p)


func apply_quality() -> void:
	var q: int = Game.settings.quality  # 0 low, 1 medium, 2 high, 3 ultra
	env.ssao_enabled = q >= 1
	env.ssao_radius = 1.4
	env.ssao_intensity = 2.2
	env.ssil_enabled = q >= 3
	env.ssr_enabled = q >= 2
	env.ssr_max_steps = 48
	env.volumetric_fog_enabled = q >= 1
	_moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if q >= 2 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	_moon.directional_shadow_max_distance = [45.0, 70.0, 110.0, 150.0][q]
	RenderingServer.directional_shadow_atlas_set_size([1024, 2048, 4096, 8192][q], true)
	var vp := get_viewport()
	vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_4X][q]
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if q == 0 else Viewport.SCREEN_SPACE_AA_DISABLED
	vp.scaling_3d_scale = [0.67, 0.9, 1.0, 1.0][q]
	vp.mesh_lod_threshold = [6.0, 4.0, 2.0, 1.0][q]
	_flakes.amount_ratio = 1.0
	_now["_q"] = q


func set_mood(name: String, seconds := 5.0) -> void:
	if name == current:
		return
	current = name
	_to = MOODS[name]
	_from = _now.duplicate() if _now.has("moon") else _to
	_t = 0.0
	_dur = maxf(seconds, 0.001)
	if seconds <= 0.0:
		_t = 1.0
		_blend(1.0)


func _blend(k: float) -> void:
	for key: String in _to:
		var a: Variant = _from[key]
		_now[key] = a.lerp(_to[key], k) if a is Color else lerpf(a, _to[key], k)
	_sky.set_shader_parameter("zenith", _now.zenith)
	_sky.set_shader_parameter("horizon", _now.horizon)
	_sky.set_shader_parameter("stars", _now.stars)
	_sky.set_shader_parameter("aurora", _now.aurora)
	_sky.set_shader_parameter("cloud", _now.cloud)
	env.ambient_light_color = _now.ambient.lerp(Color(0.3, 0.9, 0.7), _now.aurora * 0.12)
	env.ambient_light_energy = _now.ambient_e
	env.fog_light_color = _now.fog
	env.fog_density = _now.fog_d
	env.volumetric_fog_density = _now.vol
	env.volumetric_fog_albedo = Color(0.75, 0.82, 0.95)
	_moon.light_energy = _now.moon
	wind = _now.wind
	RenderingServer.global_shader_parameter_set("wind_strength", wind)


func _process(delta: float) -> void:
	if _t < 1.0:
		_t = minf(_t + delta / _dur, 1.0)
		_blend(smoothstep(0.0, 1.0, _t))
	_time += delta
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var ahead := -cam.global_basis.z * Vector3(1, 0, 1) * 8.0
	_flakes.global_position = cam.global_position + ahead + Vector3(-3, 9, 0)
	_streaks.global_position = cam.global_position + ahead + Vector3(-14, 3, -4)
	var low: float = 0.45 if Game.settings.quality == 0 else 1.0
	_flakes.amount_ratio = clampf(_now.snow, 0.02, 1.0) * low
	_streaks.emitting = _now.gust > 0.55
	_streaks.amount_ratio = clampf((_now.gust - 0.5) * 2.0, 0.02, 1.0) * low
	var swell := 0.8 + 0.2 * sin(_time * 0.4) * sin(_time * 0.23 + 1.0)
	Sound.layer("loop_wind", (0.10 + _now.gust * 0.35) * swell)
	Sound.layer("loop_blizzard", maxf(_now.gust - 0.3, 0.0) * 0.8 * swell)
