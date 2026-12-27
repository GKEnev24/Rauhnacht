class_name Growth
extends Node3D
## What the graphics card sows by itself, square by square round the eye: dry grass as far as a stone's throw and further, the blue lights
## that wander over bogs and ice at night, and the mist that lies in the hollows. No list of places is kept anywhere: every cell of the
## ground works out from its own number whether something stands in it (sow.gdshader, stray.gdshader).

const CELL := 1.05
const SIDE := [0, 110, 150, 180]

var air: Atmosphere
var _grass := GPUParticles3D.new()
var _stray := GPUParticles3D.new()
var _mist := FogVolume.new()


func _ready() -> void:
	process_priority = 990
	_sown(_grass, "sow", _tuft(), "stalk", 120.0)
	_grass.fixed_fps = 12
	var q := QuadMesh.new()
	q.size = Vector2(0.9, 0.9)
	_sown(_stray, "stray", q, "stray_light", 80.0)
	_stray.amount = 169
	_mist.size = Vector3(150, 26, 150)
	_mist.material = Mats.shader("mist", Terrain.land)
	add_child(_mist)
	Game.settings_changed.connect(_quality)
	_quality()


func _sown(p: GPUParticles3D, how: String, mesh: Mesh, look: String, reach: float) -> void:
	p.process_material = Mats.shader(how, Terrain.land)
	mesh.surface_set_material(0, Mats.shader(look))
	p.draw_pass_1 = mesh
	p.lifetime = 600.0
	p.explosiveness = 1.0
	p.interpolate = false
	p.layers = Mirror.SMALL
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-reach, -200, -reach), Vector3(reach * 2.0, 400, reach * 2.0))
	add_child(p)


func _quality() -> void:
	var q: int = Game.settings.quality
	_grass.visible = q >= 1
	if q >= 1 and _grass.amount != SIDE[q] * SIDE[q]:
		_grass.amount = SIDE[q] * SIDE[q]
		_grass.process_material.set_shader_parameter("side", SIDE[q])
		_grass.restart()
	_mist.visible = q >= 1


func _process(_dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var p := cam.global_position
	visible = p.y > -100.0
	if not visible:
		return
	# The nodes only follow so that the engine knows they are in the picture
	_grass.global_position = p
	_stray.global_position = p
	_mist.global_position = p + Vector3(0, -4, 0)
	_grass.process_material.set_shader_parameter("eye", p)
	_stray.process_material.set_shader_parameter("eye", p)
	_stray.visible = air.night > 0.05
	_stray.draw_pass_1.surface_get_material(0).set_shader_parameter("night", air.night)
	_mist.material.set_shader_parameter("thick", air.mist * (1.0 - air._hush))


## Seven bent blades out of one root.
static func _tuft() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var t := SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 7:
		var way := Vector3.RIGHT.rotated(Vector3.UP, i * 0.9 + rng.randf() * 0.5)
		var side := way.cross(Vector3.UP) * rng.randf_range(0.007, 0.012)
		var tall := rng.randf_range(0.28, 0.62)
		var lean := rng.randf_range(0.06, 0.24)
		var foot := way * rng.randf_range(0.01, 0.07)
		var mid := foot + way * lean * 0.35 + Vector3.UP * tall * 0.6
		var tip := foot + way * lean + Vector3.UP * tall
		t.set_normal((way * 0.5 + Vector3.UP).normalized())
		for v: Array in [[foot - side, -1, 0.0], [foot + side, 1, 0.0], [mid + side * 0.7, 1, 0.6], [foot - side, -1, 0.0], [mid + side * 0.7, 1, 0.6], [mid - side * 0.7, -1, 0.6], [mid - side * 0.7, -1, 0.6], [mid + side * 0.7, 1, 0.6], [tip, 0, 1.0]]:
			t.set_uv(Vector2(v[1], v[2]))
			t.set_color(Color(side.x * 50.0 + 0.5, 0.5, side.z * 50.0 + 0.5, rng.randf()))
			t.add_vertex(v[0])
	return t.commit()
