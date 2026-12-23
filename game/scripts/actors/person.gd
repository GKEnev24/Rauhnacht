class_name Person
extends Node3D
## A character's body: the model, its materials, the shared animation library, attachments and the face.

const PEOPLE := "res://assets/people/%s.gltf"
const LOOPS: Array[String] = ["stance", "walk_f", "walk_l", "walk_r", "walk_b", "jog_f", "jog_l", "jog_r", "jog_b", "sprint", "charge", "slide", "shield", "prowl", "shamble", "lurk", "guard", "guard_walk", "charge_hold", "boss_idle", "idle", "talk", "arms_folded",
	"lantern", "sit", "sit_talk", "kneel_work", "carry", "pray", "push", "walk_old", "shoot_idle", "ready", "lean", "crouch", "fall", "climb", "chop"]
## Those whose life shows on their skin.
const ROUGH: Array[String] = ["butcher", "overman", "soldier", "veit", "krampus", "korbinian", "matthias", "matthias_horned", "man_2"]
## How deep the years have cut.
const AGE := {"matthias": 0.8, "matthias_horned": 1.0, "liesl": 0.0, "benedikt": 1.3, "hanne": 0.55, "korbinian": 0.75, "voss": 1.1, "reiss": 0.6, "ottilie": 0.2, "veit": 1.5, "man_1": 0.3, "man_2": 1.2, "woman_1": 0.15, "marta": 0.5,
	"child_1": 0.0, "child_2": 0.0, "child_3": 0.0, "krampus": 1.4, "perchta": 0.0, "perchta_crone": 1.6, "saint": 1.3, "carver_man": 1.6, "soldier": 0.35, "agnes": 0.15, "jost": 1.0, "butcher": 1.2, "brine": 0.0}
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
	var n := src.resource_name.get_slice(".", 0)
	var b: BaseMaterial3D = src
	if b.albedo_texture and (n == "skin" or n.begins_with("eye") or n.begins_with("hair") or n.begins_with("fur") or n.begins_with("cloth")):
		var made: ShaderMaterial
		if n == "skin":
			made = Mats.shader("skin", {"albedo_tex": b.albedo_texture, "pores": Mats.tex("pores", "n"), "face_fine": Mats.tex("face_fine", "n"), "face_age": Mats.tex("face_age", "n"), "face_tone": load("res://assets/materials/face_tone.jpg"),
				"age": AGE.get(who, 0.6), "freckles": 0.6 if who in ["ottilie", "child_2", "man_1", "marta"] else 0.3, "stubble": 0.85 if who in ["matthias", "matthias_horned", "reiss", "soldier", "jost", "man_1"] else 0.0,
				"grime": 0.55 if who in ROUGH else 0.12, "cold": 0.0 if who in ["krampus", "perchta", "perchta_crone", "brine", "saint"] else 1.0})
		elif n.begins_with("eye"):
			made = Mats.shader("eye", {"albedo_tex": b.albedo_texture})
			if n == "eye_glow":
				made.set_shader_parameter("glow", (Vector3(1.0, 0.26, 0.04) if who == "krampus" else (Vector3(1.0, 0.22, 0.12) if who == "perchta_crone" else Vector3(0.45, 0.78, 1.0))) * 3.0)
		elif n.begins_with("cloth"):
			var hide := "boot" in n or "leather" in n or "belt" in n or "glove" in n or "shoe" in n
			made = Mats.shader("garment", {"albedo_tex": b.albedo_texture, "normal_tex": b.normal_texture if b.normal_enabled else Mats.tex("cloth", "n"), "weave_c": Mats.tex("leather" if hide else "cloth"), "weave_n": Mats.tex("leather" if hide else "cloth", "n"), "leather": 1.0 if hide else 0.0,
				"cut": 0.4 if b.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED else 0.0})
		elif "brow" in n or "lash" in n:
			made = Mats.shader("brow", {"albedo_tex": b.albedo_texture, "strength": 0.95 if "brow" in n else 0.6})
		else:
			var pelt := n.begins_with("fur")
			made = Mats.shader("fibre", {"albedo_tex": b.albedo_texture, "fur": 1.0 if pelt else 0.0, "gain": 2.0 if pelt else 1.3, "cut": 0.36 if pelt else 0.30, "frost": 0.30 if pelt else 0.10})
			if not pelt:
				made.next_pass = made.duplicate()
				made.next_pass.shader = load("res://shaders/fringe.gdshader")
		made.resource_name = n
		_mats[key] = made
		return made
	var m: StandardMaterial3D = src.duplicate()
	m.resource_name = n
	if n.begins_with("mask"):
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.vertex_color_use_as_albedo = true
	elif n == "ember":
		m.emission_enabled = true
		m.emission = Color(1.0, 0.33, 0.06)
		m.emission_energy_multiplier = 7.0
	_mats[key] = m
	return m


func play(anim: String, blend := 0.15, speed := 1.0, from := 0.0) -> void:
	current = anim
	# The same move twice in a row starts again; Godot would otherwise let the first one run on
	var again := player.is_playing() and player.current_animation == anim
	player.play(anim, blend, speed)
	if from > 0.0 or again:
		player.seek(from)


## Keeps a looping animation going without restarting it.
func loop(anim: String, blend := 0.2, speed := 1.0) -> void:
	if current == anim and not player.is_playing() and player.get_animation(anim).loop_mode == Animation.LOOP_NONE:
		return # a pose that ends, like lying on the ground, is held and not acted out again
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


## Puts a weapon in a hand: the fingers close round the haft and stay closed, edge towards the knuckles. up slides it along the haft.
func hold(node: Node3D, side := "r", up := 0.2, size := 1.0) -> BoneAttachment3D:
	var grip := skeleton.get_node_or_null("Grip_" + side) as Grip
	if grip == null:
		grip = Grip.new()
		grip.name = "Grip_" + side
		skeleton.add_child(grip)
		grip.close(skeleton, side)
	return attach(node, "hand_" + side, grip.haft * Transform3D(Basis.from_scale(Vector3.ONE * size), Vector3.UP * up * size))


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


## Keeps the fingers of one hand shut round what it carries, whatever the animation does with them.
class Grip extends SkeletonModifier3D:
	## Where a haft lies in the closed hand, seen from the hand bone: Y up the haft, Z towards the knuckles.
	var haft := Transform3D.IDENTITY
	var _bend := {}

	func close(sk: Skeleton3D, side: String) -> void:
		var lib := Person.library().get_animation("stance")
		var tube := Vector3.ZERO
		var from := Vector3.ZERO
		var to := Vector3.ZERO
		var knuckles := Vector3.ZERO
		for f: String in ["thumb", "index", "middle", "ring", "pinky"]:
			var pose := Transform3D.IDENTITY
			for i in range(1, 4):
				var b := sk.find_bone("%s_0%d_%s" % [f, i, side])
				var track := lib.find_track(NodePath("Skeleton3D:" + sk.get_bone_name(b)), Animation.TYPE_ROTATION_3D)
				var rest := sk.get_bone_rest(b)
				var q := rest.basis.get_rotation_quaternion()
				if track >= 0:
					q = lib.rotation_track_interpolate(track, 0.35)
				_bend[b] = q
				pose = pose * Transform3D(Basis(q), rest.origin)
				if f != "thumb":
					tube += pose.origin / 12.0
					if i == 1:
						knuckles += pose.origin / 4.0
				if f == "index":
					to += pose.origin / 3.0
				elif f == "pinky":
					from += pose.origin / 3.0
		var y := (to - from).normalized()
		var z := knuckles - tube
		z = (z - y * z.dot(y)).normalized()
		# The edge leads the way the second knuckles point, a quarter turn from the back of the hand (measured by tests/axe.tscn)
		haft = Transform3D(Basis(y.cross(z), y, z) * Basis(Vector3.UP, deg_to_rad(83.0 if side == "r" else -83.0)), tube)

	func _process_modification_with_delta(_dt: float) -> void:
		var sk := get_skeleton()
		for b: int in _bend:
			sk.set_bone_pose_rotation(b, _bend[b])
