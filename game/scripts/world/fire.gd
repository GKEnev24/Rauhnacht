class_name Fire
extends Node3D
## A flame with its light, embers and crackle: lamps, braziers and candles all use it.

const WARM := Color("ff9e45")

var lit := false
var safe_radius := 7.0
var _light := OmniLight3D.new()
var _flame: Node3D
var _embers: GPUParticles3D
var _sound: AudioStreamPlayer3D
var _energy: float
var _size: float
var _seed := randf() * 100.0
var _level := 0.0


static func make(parent: Node3D, at: Vector3, size: float, energy: float, reach: float, big := false) -> Fire:
	var f := Fire.new()
	f._size = size
	f._energy = energy
	f._light.omni_range = reach
	f._light.omni_attenuation = 0.8
	f._light.light_color = WARM
	f._light.shadow_enabled = reach > 8.0
	f._light.shadow_bias = 0.06
	f._light.shadow_blur = 1.5
	f._light.light_size = 0.06
	f._light.distance_fade_enabled = true
	f._light.distance_fade_begin = 60.0
	f._light.distance_fade_length = 20.0
	f._light.distance_fade_shadow = 17.0
	f._light.omni_shadow_mode = OmniLight3D.SHADOW_DUAL_PARABOLOID
	f._light.light_volumetric_fog_energy = 1.6
	f.position = at
	parent.add_child(f)
	f._flame = Assets.spawn("props/flame")
	f._flame.scale = Vector3.ONE * size
	f._flame.visible = false
	for mi: MeshInstance3D in f._flame.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	f.add_child(f._flame)
	f._light.position.y = 0.05 * size
	f._light.visible = false
	f.add_child(f._light)
	if big:
		f._embers = _make_embers(size)
		f.add_child(f._embers)
		f._sound = Sound.emitter("loop_fire", -6.0, 14.0)
		f._sound.autoplay = false
		f.add_child(f._sound)
	return f


static func _make_embers(size: float) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 26
	p.lifetime = 1.9
	p.emitting = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.emission_sphere_radius = 0.035 * size
	m.direction = Vector3.UP
	m.spread = 22.0
	m.initial_velocity_min = 0.5
	m.initial_velocity_max = 1.3
	m.gravity = Vector3(0.25, 0.35, 0)
	m.scale_min = 0.4
	m.scale_max = 1.0
	m.turbulence_enabled = true
	m.turbulence_noise_strength = 0.8
	m.color_ramp = Assets.fade(Color(4, 2.2, 0.7, 1), Color(3, 0.9, 0.2, 0.9), Color(1, 0.1, 0.0, 0))
	p.process_material = m
	var q := QuadMesh.new()
	q.size = Vector2(0.022, 0.022)
	q.material = Assets.sprite_material(Color.WHITE, true)
	p.draw_pass_1 = q
	return p


func ignite(animated := true) -> void:
	if lit:
		return
	lit = true
	_flame.visible = true
	_light.visible = true
	if _embers:
		_embers.emitting = true
		_sound.play(randf() * 6.0)
	if animated:
		var t := create_tween()
		t.tween_property(self, "_level", 1.9, 0.25).set_ease(Tween.EASE_OUT)
		t.tween_property(self, "_level", 1.0, 0.9)
	else:
		_level = 1.0
	add_to_group("safe_light")


func douse() -> void:
	lit = false
	_level = 0.0
	_flame.visible = false
	_light.visible = false
	if _embers:
		_embers.emitting = false
		_sound.stop()
	remove_from_group("safe_light")


func _process(_delta: float) -> void:
	if not lit:
		return
	var t := Time.get_ticks_msec() * 0.001 + _seed
	var flick := 1.0 + 0.07 * sin(t * 11.0) * sin(t * 6.3) + 0.04 * sin(t * 23.0)
	_light.light_energy = _energy * _level * flick
	_flame.scale = Vector3(1, 0.95 + 0.12 * sin(t * 13.0), 1) * _size * clampf(_level, 0.05, 1.4)
