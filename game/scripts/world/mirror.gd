class_name Mirror
extends Node
## Planar reflections: while a sheet of ice is in the picture, the country is drawn a second time from under it, small and without shadows
## of lamps, and the ice shows that. Only the nearest sheet mirrors, only on High and Ultra, and nothing is drawn while there is none.

const REACH := 110.0
## The small things on the ground are left out (Cover, Growth)
const SMALL := 1 << 9
const SAME := ["ambient_light_color", "ambient_light_energy", "fog_light_color", "fog_density", "fog_depth_end"]

var air: Atmosphere
var _view := SubViewport.new()
var _cam := Camera3D.new()
var _env: Environment
var _on: MeshInstance3D


func _ready() -> void:
	process_priority = 1000 # after whoever moves the camera
	_env = air.env.duplicate()
	_env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	_env.tonemap_exposure = 1.0
	for k: String in ["glow_enabled", "ssao_enabled", "ssil_enabled", "ssr_enabled", "volumetric_fog_enabled", "adjustment_enabled"]:
		_env.set(k, false)
	_view.use_hdr_2d = true
	_view.positional_shadow_atlas_size = 0
	_view.mesh_lod_threshold = 6.0
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_cam.environment = _env
	_cam.cull_mask = 0xFFFFF & ~SMALL
	_cam.far = 900.0
	_view.add_child(_cam)
	add_child(_view)
	_cam.make_current()


func _process(_dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var best: MeshInstance3D = _nearest(cam) if cam and Game.settings.quality >= 2 else null
	if best != _on:
		if is_instance_valid(_on):
			_on.material_override.set_shader_parameter("mirrored", 0.0)
		_on = best
		_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if best else SubViewport.UPDATE_DISABLED
		if best:
			best.material_override.set_shader_parameter("mirror_tex", _view.get_texture())
			best.material_override.set_shader_parameter("mirrored", 1.0)
	if best == null:
		return
	var full := Vector2(get_viewport().get_visible_rect().size)
	var size := Vector2i(full * minf((0.5 if Game.settings.quality >= 3 else 0.36), 1080.0 / full.y))
	if _view.size != size:
		_view.size = size
	# The same kind of picture as the big one, or every shader is made ready a second time
	_view.msaa_3d = get_viewport().msaa_3d
	for k: String in SAME:
		_env.set(k, air.env.get(k))
	# The eye turned over in the ice. A mirrored picture cannot be drawn, so it is drawn with left and right swapped
	var t := cam.get_camera_transform()
	var turn := func(v: Vector3) -> Vector3: return Vector3(v.x, -v.y, v.z)
	_cam.global_transform = Transform3D(-turn.call(t.basis.x), turn.call(t.basis.y), turn.call(t.basis.z), Vector3(t.origin.x, 2.0 * (best.global_position.y + best.mesh.get_aabb().get_center().y) - t.origin.y, t.origin.z))
	_cam.fov = cam.fov
	_cam.near = cam.near


func _nearest(cam: Camera3D) -> MeshInstance3D:
	var best: MeshInstance3D
	var least := REACH
	var p := cam.global_position
	for m: MeshInstance3D in get_tree().get_nodes_in_group("ice"):
		var half: Vector2 = Vector2(m.mesh.get_aabb().size.x, m.mesh.get_aabb().size.z) * 0.5
		var q := p - m.global_position - m.mesh.get_aabb().get_center()
		var d := Vector2(maxf(absf(q.x) - half.x, 0.0), maxf(absf(q.z) - half.y, 0.0)).length()
		if q.y < 0.05 or q.y > 80.0 or d >= least or not m.is_visible_in_tree():
			continue
		var corners := [Vector3(-half.x, 0, -half.y), Vector3(half.x, 0, -half.y), Vector3(-half.x, 0, half.y), Vector3(half.x, 0, half.y)]
		if cam.get_frustum().any(func(f: Plane) -> bool: return corners.all(func(c: Vector3) -> bool: return f.is_point_over(m.global_position + m.mesh.get_aabb().get_center() + c))):
			continue
		best = m
		least = d
	return best
