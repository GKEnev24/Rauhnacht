class_name Person
extends Node3D
## A character's body: the model, its materials, the shared animation library, attachments and the face.

const PEOPLE := "res://assets/people/%s.gltf"
const LOOPS: Array[String] = ["stance", "walk_f", "walk_l", "walk_r", "walk_b", "jog_f", "jog_l", "jog_r", "jog_b", "sprint", "charge", "slide", "shield", "prowl", "shamble", "lurk", "guard", "guard_walk", "charge_hold", "boss_idle", "idle", "talk", "arms_folded",
	"lantern", "sit", "sit_talk", "kneel_work", "carry", "pray", "push", "walk_old", "shoot_idle", "ready", "lean", "crouch", "fall", "climb", "chop"]
const REST_HIPS := 0.9775

static var _library: AnimationLibrary
static var moves: Dictionary
static var _mats := {}

var who := ""
var skeleton: Skeleton3D
var player: AnimationPlayer
var meshes: Array[MeshInstance3D] = []
var face: Array[Array] = []
var speech := 0.0
var mood := {}
var current := ""
var _rng := RandomNumberGenerator.new()
var _blink := 2.0
var _mouth := {}
var _snow := 0.0


static func create(name: String) -> Person:
	var p := Person.new()
	p.who = name
	p._build()
	return p


static func library() -> AnimationLibrary:
	if _library:
		return _library
	moves = JSON.parse_string(FileAccess.get_file_as_string("res://assets/moves.json"))
	var scene: Node = load("res://assets/anims.glb").instantiate()
	var src: AnimationPlayer = scene.find_children("*", "AnimationPlayer")[0]
	_library = AnimationLibrary.new()
	for n in src.get_animation_list():
		var a: Animation = src.get_animation(n).duplicate()
		for i in range(a.get_track_count() - 1, -1, -1):
			var path := String(a.track_get_path(i))
			if ":" not in path or a.track_get_type(i) == Animation.TYPE_SCALE_3D:
				a.remove_track(i)
			else:
				a.track_set_path(i, "Skeleton3D:" + path.get_slice(":", 1))
		a.loop_mode = Animation.LOOP_LINEAR if n in LOOPS else Animation.LOOP_NONE
		_library.add_animation(n, a)
	scene.free()
	return _library


func _build() -> void:
	var scene: Node3D = load(PEOPLE % who).instantiate()
	add_child(scene)
	skeleton = scene.find_children("*", "Skeleton3D")[0]
	var hips := skeleton.get_bone_global_rest(skeleton.find_bone("pelvis")).origin.y
	skeleton.motion_scale = hips / REST_HIPS
	for m: MeshInstance3D in scene.find_children("*", "MeshInstance3D"):
		meshes.append(m)
		m.extra_cull_margin = 1.0
		m.layers = 2
		for i in m.mesh.get_surface_count():
			m.set_surface_override_material(i, material(m.mesh.surface_get_material(i)))
		for i in m.get_blend_shape_count():
			face.append([m, i, String(m.mesh.get_blend_shape_name(i))])
	player = AnimationPlayer.new()
	skeleton.get_parent().add_child(player)
	player.root_node = player.get_path_to(skeleton.get_parent())
	player.playback_default_blend_time = 0.15
	player.add_animation_library("", library())
	_rng.randomize()


## Turns the simple exported materials into the game's skin, hair, cloth, fur and metal.
func material(src: Material) -> Material:
	var key := src.resource_name + str(src.get_instance_id())
	if _mats.has(key):
		return _mats[key]
	var m: StandardMaterial3D = src.duplicate()
	var n := src.resource_name.get_slice(".", 0)
	m.resource_name = n
	if n == "skin":
		m.subsurf_scatter_enabled = true
		m.subsurf_scatter_strength = 0.28
		m.subsurf_scatter_skin_mode = true
		m.roughness = 0.52
		m.metallic_specular = 0.42
	elif n.begins_with("hair") or n.begins_with("fur"):
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.38
		m.alpha_antialiasing_mode = BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE
		m.alpha_antialiasing_edge = 0.3
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.roughness = 0.72
		m.metallic_specular = 0.25
		if n.begins_with("fur"):
			m.vertex_color_use_as_albedo = true
			m.backlight_enabled = true
			m.backlight = Color(0.12, 0.10, 0.09)
	elif n.begins_with("mask"):
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.vertex_color_use_as_albedo = true
	elif n == "ember" or n == "eye_glow":
		m.emission_enabled = true
		m.emission = Color(1.0, 0.33, 0.06) if n == "ember" or who == "krampus" else (Color(1, 0.25, 0.15) if who == "perchta_crone" else Color(0.6, 0.85, 1.0))
		if n == "eye_glow":
			m.emission_texture = m.albedo_texture
			m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		m.emission_energy_multiplier = 7.0 if n == "ember" else 5.0
	elif n == "eye":
		m.roughness = 0.08
		m.metallic_specular = 0.7
	elif n.begins_with("cloth"):
		m.metallic_specular = 0.2
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		if m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	_mats[key] = m
	return m


func play(anim: String, blend := 0.15, speed := 1.0, from := 0.0) -> void:
	current = anim
	player.play(anim, blend, speed)
	if from > 0.0:
		player.seek(from)


## Keeps a looping animation going without restarting it.
func loop(anim: String, blend := 0.2, speed := 1.0) -> void:
	if current != anim or not player.is_playing():
		play(anim, blend, speed)
	player.speed_scale = 1.0
	if absf(player.get_playing_speed() - speed) > 0.05:
		player.play(anim, blend, speed)


func length(anim: String) -> float:
	return moves[anim].len if moves.has(anim) else library().get_animation(anim).length


func attach(node: Node3D, bone: String, at := Transform3D.IDENTITY) -> BoneAttachment3D:
	var b := BoneAttachment3D.new()
	b.bone_name = bone
	skeleton.add_child(b)
	b.add_child(node)
	node.transform = at
	return b


## Puts another character's mask on this face. Returns what to free to take it off.
func wear(who: String) -> Array[Node]:
	var on: Array[Node] = []
	var src := Person.create(who)
	var from := src.skeleton.get_bone_global_rest(src.skeleton.find_bone("head")).affine_inverse()
	for m in src.meshes:
		if String(m.name).contains("_mask"):
			var i := MeshInstance3D.new()
			i.mesh = m.mesh
			i.material_override = m.get_surface_override_material(0)
			on.append(attach(i, "head", from))
	src.free()
	return on


## Puts a weapon in a hand so that it runs across the palm. up slides it along the haft.
func hold(node: Node3D, side := "r", up := 0.2, size := 1.0) -> BoneAttachment3D:
	var at := func(b: String) -> Vector3: return skeleton.get_bone_global_rest(skeleton.find_bone(b % side)).origin
	var hand := skeleton.get_bone_global_rest(skeleton.find_bone("hand_" + side))
	var k := skeleton.motion_scale
	var haft: Vector3 = (at.call("index_01_%s") - at.call("pinky_01_%s")).normalized()
	var fingers: Vector3 = (at.call("middle_01_%s") - hand.origin).normalized()
	var palm := haft.cross(fingers).normalized() * (1.0 if side == "r" else -1.0)
	var grip: Vector3 = (at.call("middle_01_%s") + at.call("index_01_%s") + at.call("ring_01_%s")) / 3.0
	var f := (fingers - haft * fingers.dot(haft)).normalized()
	var m := Transform3D(Basis(f.cross(haft).normalized(), haft, -f).orthonormalized(), grip + (f * 0.02 + palm * 0.035) * k + haft * up * size)
	m.basis = Basis(m.basis.y.cross(m.basis.z), m.basis.y, m.basis.z).scaled(Vector3.ONE * size)
	return attach(node, "hand_" + side, hand.affine_inverse() * m)


func bone_position(bone: String) -> Vector3:
	return skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin


## Shows or hides the pieces whose material starts with a prefix (a mask, a mantle, a hood).
func show_part(prefix: String, on: bool) -> void:
	for m in meshes:
		for i in m.mesh.get_surface_count():
			if m.get_surface_override_material(i).resource_name.begins_with(prefix):
				m.visible = on


func set_overlay(mat: Material) -> void:
	for m in meshes:
		m.material_overlay = mat


func _process(dt: float) -> void:
	if face.is_empty():
		return
	_blink -= dt
	if _blink < -0.16:
		_blink = _rng.randf_range(1.8, 5.5)
	var lid := clampf(1.0 - absf(_blink + 0.08) / 0.08, 0.0, 1.0)
	for f in face:
		var n: String = f[2]
		var v: float = mood.get(n, 0.0) + _mouth.get(n, 0.0)
		if n.begins_with("eyeBlink"):
			v = maxf(v, lid)
		f[0].set_blend_shape_value(f[1], v)


## Mouth shapes for speech: name to weight, set by the dialogue player each frame.
func say(shapes: Dictionary) -> void:
	_mouth = shapes
