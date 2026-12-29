class_name Person
extends Node3D
## A character's body: the model, its materials, the shared animation library, attachments and the face.

const PEOPLE := "res://assets/people/%s.gltf"
const LOOPS: Array[String] = ["fists", "fists_f", "fists_b", "fists_l", "fists_r", "cover", "stance", "walk_f", "walk_l", "walk_r", "walk_b", "jog_f", "jog_l", "jog_r", "jog_b", "sprint", "charge", "slide", "shield", "prowl", "shamble", "lurk", "guard", "guard_walk", "charge_hold", "boss_idle", "idle", "talk", "arms_folded",
	"lantern", "sit", "sit_talk", "sledge", "kneel_work", "carry", "pray", "push", "walk_old", "shoot_idle", "ready", "lean", "crouch", "fall", "climb", "chop", "fell", "hew", "broken_say"]
## Poses in which the soles belong on the ground and the head is free.
const UPRIGHT: Array[String] = ["stance", "idle", "talk", "arms_folded", "lantern", "lean", "guard", "guard_walk", "boss_idle", "prowl", "shamble", "carry", "shield", "shoot_idle", "ready", "charge_hold", "parry", "light_1", "light_2", "light_3", "light_4", "heavy", "cast", "drink", "nod", "no", "open", "interact", "call"]
## Whether breath freezes where the camera is; the sky decides.
static var icy := true
## Those whose life shows on their skin.
const ROUGH: Array[String] = ["butcher", "overman", "soldier", "veit", "krampus", "korbinian", "matthias", "matthias_horned", "man_2"]
## How deep the years have cut.
const AGE := {"matthias": 0.22, "matthias_horned": 0.7, "liesl": 0.0, "benedikt": 0.75, "hanne": 0.22, "korbinian": 0.3, "voss": 0.7, "reiss": 0.25, "ottilie": 0.10, "veit": 1.0, "man_1": 0.08, "man_2": 0.75, "woman_1": 0.04, "marta": 0.26,
	"child_1": 0.0, "child_2": 0.0, "child_3": 0.0, "krampus": 1.4, "perchta": 0.0, "perchta_crone": 1.6, "saint": 0.9, "carver_man": 1.6, "soldier": 0.1, "agnes": 0.06, "jost": 0.45, "butcher": 1.2, "brine": 0.0}
const REST_HIPS := 0.9775
## Metres a second that each walk really covers when it is played as it was recorded (measured by tests/stride.gd). Played at any other
## rate than speed over stride, the soles slide over the ground.
const STRIDE := {"walk_f": 0.95, "walk_b": 0.95, "walk_l": 0.95, "walk_r": 0.95, "jog_f": 5.5, "jog_b": 5.5, "jog_l": 5.5, "jog_r": 5.5, "sprint": 5.0, "charge": 5.0, "shamble": 0.91, "prowl": 0.6, "guard_walk": 0.95, "walk_old": 0.71, "carry": 0.6, "fists_f": 0.95, "fists_b": 0.95, "fists_l": 0.95, "fists_r": 0.95}
## Where in each walk the left sole lands.
const LANDS := {"walk_b": 0.68, "fists_b": 0.68, "jog_b": 0.83}
## Moves that step forward in earnest. The step is taken out of the pose and given to whoever moves the body, so that body, blow,
## camera and the mark on a target stay together.
const STEPS: Array[String] = ["light_1", "light_2", "light_3", "riposte", "heavy"]
static var _steps := {}
## Moves that leave the ground or run by themselves.
const FLIGHTS := ["leap", "charge", "shield_dash", "roll", "slide", "knockdown", "getup"]

static var _library: AnimationLibrary
static var moves: Dictionary
## Who has been on stage lately: name to {scene, mats, n (how many stand there now), left (when the last one went)}.
static var _known := {}
## So many of those who are gone stay in memory, in case they come back; whoever left first is forgotten first.
const KEPT := 7

var who := ""
var _mats: Dictionary
var skeleton: Skeleton3D
var player: AnimationPlayer
var meshes: Array[MeshInstance3D] = []
var face: Array[Array] = []
var speech := 0.0
var mood := {}
var _lamp: Lamp
var current := ""
var _rng := RandomNumberGenerator.new()
var _blink := 2.0
var _mouth := {}
## What the eyes and the head turn to: a Node3D, a point, or nothing.
var gaze: Variant = null
## Set by whoever moves the body: the feet are on the ground.
var grounded := true
## Snow lying on the clothes, and blood, from 0 to 1.
var settled := 0.0
var gore := 0.0
var _glance := Glance.new()
var _sip := Sip.new()
var _puff := Puff.new()
var _haul := Haul.new()
var _shoulder := Shoulder.new()
var _soles := Soles.new()
var _tread := Tread.new()
var _astride := Astride.new()
var _breath: GPUParticles3D
## A camera stands before the face: breath must not hide it.
static var close := false
## Stands where it is warm: no breath to be seen.
var indoors := false
var _lung := 0.0
var _was := Vector3.INF
var _lag := Vector3.ZERO
var _lag_v := Vector3.ZERO
var _look_t := 0.0
var _fine := true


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
		if n in STEPS:
			_take_steps(n, a, scene.find_children("*", "Skeleton3D")[0])
		_library.add_animation(n, a)
	scene.free()
	return _library


static func _take_steps(n: String, a: Animation, sk: Skeleton3D) -> void:
	var b := sk.find_bone("pelvis")
	var up := sk.get_bone_global_rest(sk.get_bone_parent(b)) if sk.get_bone_parent(b) >= 0 else Transform3D.IDENTITY
	var track := a.find_track(NodePath("Skeleton3D:pelvis"), Animation.TYPE_POSITION_3D)
	var way := PackedFloat32Array()
	for i in int(a.length * 60.0) + 2:
		way.append((up * a.position_track_interpolate(track, minf(i / 60.0, a.length))).z)
	for i in a.track_get_key_count(track):
		var at: Vector3 = up * (a.track_get_key_value(track, i) as Vector3)
		at.z = 0.0
		a.track_set_key_value(track, i, up.affine_inverse() * at)
	_steps[n] = way


## How far a move has carried the body forward by a time, in metres.
func travel(anim: String, at: float) -> float:
	var way: PackedFloat32Array = _steps.get(anim, PackedFloat32Array())
	if way.is_empty():
		return 0.0
	var i := clampf(at * 60.0, 0.0, way.size() - 1.001)
	return lerpf(way[int(i)], way[int(i) + 1], i - int(i)) * skeleton.motion_scale * scale.y


## Walks, jogs or runs at a real speed: the legs keep time with the ground, and one gait passes into the next on the same foot.
func go(anim: String, speed: float, blend := 0.2) -> void:
	var rate: float = clampf(speed / (STRIDE.get(anim, 1.0) * skeleton.motion_scale * scale.y), 0.45, 2.5)
	if STRIDE.has(anim) and STRIDE.has(current) and anim != current and player.is_playing() and player.current_animation == current:
		var k: float = player.current_animation_position / player.current_animation_length - LANDS.get(current, 1.0) + LANDS.get(anim, 1.0)
		play(anim, blend, rate)
		player.seek(fposmod(k, 1.0) * player.current_animation_length)
		return
	loop(anim, blend, rate)


## The body has been moved so far by something that is not in the pose.
func tread(by: Vector3, dt: float) -> void:
	_tread.on = by != Vector3.ZERO and not STRIDE.has(current) and not current in FLIGHTS or _tread.on and by == Vector3.ZERO and not STRIDE.has(current)
	if _tread.on:
		_tread.slip += by
		_tread.pace = by / maxf(dt, 0.001)


## Drinks from the flask while the legs go on with what they do.
func drink() -> void:
	_sip.drink()


## Smokes a pipe while the legs go on with what they do, or puts it away.
func puff(on: bool) -> void:
	_puff.light() if on else _puff.stop()


## The right hand goes up over its shoulder and comes back, whatever the legs are doing. It is there after Shoulder.THERE seconds.
func haul(on: bool) -> void:
	_haul.on = on
	_haul.to = Haul.BACK
	_haul.at = skeleton.get_bone_global_pose(skeleton.find_bone("hand_l")).origin


## Where the hand that carries something is held, from the shoulder.
func offers(to: Vector3) -> void:
	_haul.to = to


## Inside the fist, a little below the wrist.
func hauling_hand() -> Vector3:
	return skeleton.global_transform * (_haul.at + Vector3(0.0, -0.05, -0.06))


## Up on a horse, from where he stands; null: down again.
func astride(s: Steed, at_once := false, side := 1.0, turned := 0.0) -> void:
	if _astride.steed and is_instance_valid(_astride.steed):
		_astride.steed.held = []
	_astride.steed = s
	_astride.k = 1.0 if at_once else 0.0
	_astride.side = side
	_astride.turned = turned
	_astride.at = -1.0
	_astride.tool = null
	if s:
		var back := s.global_transform.affine_inverse()
		for b: String in ["pelvis", "foot_l", "foot_r", "hand_l", "hand_r"]:
			_astride.from[b] = back * bone_position(b)


func seat() -> Astride:
	return _astride


func over_shoulder() -> void:
	_shoulder.go()


func _build() -> void:
	var me: Dictionary = _known.get_or_add(who, {"scene": null, "mats": {}, "n": 0, "left": 0})
	if me.scene == null:
		var path := PEOPLE % who
		var t := Time.get_ticks_msec()
		me.scene = ResourceLoader.load_threaded_get(path) if ResourceLoader.load_threaded_get_status(path) in [ResourceLoader.THREAD_LOAD_LOADED, ResourceLoader.THREAD_LOAD_IN_PROGRESS] else load(path)
		Mats.waited(who, t)
	me.n += 1
	_mats = me.mats
	var scene: Node3D = me.scene.instantiate()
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
			var shape := String(m.mesh.get_blend_shape_name(i))
			face.append([m, i, shape, shape.begins_with("eyeBlink"), 0.0])
	player = AnimationPlayer.new()
	skeleton.get_parent().add_child(player)
	player.root_node = player.get_path_to(skeleton.get_parent())
	player.playback_default_blend_time = 0.15
	player.add_animation_library("", library())
	_rng.randomize()
	_lung = _rng.randf() * 3.0
	settled = _rng.randf_range(0.3, 0.9)
	skeleton.add_child(_glance)
	skeleton.add_child(_sip)
	skeleton.add_child(_puff)
	skeleton.add_child(_shoulder)
	skeleton.add_child(_haul)
	skeleton.add_child(_tread)
	skeleton.add_child(_soles)
	skeleton.add_child(_astride)
	_soles.root = self


## Starts loading people in the background, so that nothing stops when they step out of the trees.
static func expect(names: Array) -> void:
	for n: String in names:
		if not _known.has(n):
			_known[n] = {"scene": null, "mats": {}, "n": 0, "left": Time.get_ticks_msec()}
			ResourceLoader.load_threaded_request(PEOPLE % n, "", true)


## Skins, clothes and shapes of those who left the stage are given back to the graphics card, all but the last few.
static func _forget() -> void:
	var gone := _known.keys().filter(func(n: String) -> bool: return _known[n].n <= 0 and _known[n].scene != null)
	gone.sort_custom(func(a: String, b: String) -> bool: return _known[a].left < _known[b].left)
	for n: String in gone.slice(0, maxi(gone.size() - KEPT, 0)):
		_known.erase(n)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _known.has(who):
		_known[who].n -= 1
		_known[who].left = Time.get_ticks_msec()
		if _known[who].n <= 0:
			_forget()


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
			made = Mats.shader("eye_glow" if n == "eye_glow" else "eye_man", {"albedo_tex": b.albedo_texture})
			if n == "eye_glow":
				made.set_shader_parameter("glow", (Vector3(1.0, 0.26, 0.04) if who == "krampus" else (Vector3(1.0, 0.22, 0.12) if who == "perchta_crone" else Vector3(0.45, 0.78, 1.0))) * 3.0)
		elif n.begins_with("cloth"):
			var hide := "boot" in n or "leather" in n or "belt" in n or "glove" in n or "shoe" in n
			made = Mats.shader("wear_" + _woven(n), {"albedo_tex": b.albedo_texture, "normal_tex": b.normal_texture if b.normal_enabled else Mats.tex("cloth", "n"), "weave_c": Mats.tex("leather" if hide else "cloth"), "weave_n": Mats.tex("leather" if hide else "cloth", "n"), "leather": 1.0 if hide else 0.0, "over": 1.0 if "apron" in n else 0.0, "sway": _loose(n),
				"cut": 0.4 if b.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED else 0.0})
		elif "brow" in n or "lash" in n:
			made = Mats.shader("brow_hair" if "brow" in n else "brow_lash", {"albedo_tex": b.albedo_texture, "strength": 0.95 if "brow" in n else 0.6})
		else:
			var pelt := n.begins_with("fur")
			made = Mats.shader(n if n in PELTS else ("hair_beard" if "beard" in n else "hair_locks"), {"albedo_tex": b.albedo_texture, "fur": 1.0 if pelt else 0.0, "gain": 2.0 if pelt else 1.3, "cut": 0.36 if pelt else 0.30, "frost": 0.30 if pelt else 0.10})
			if not pelt:
				made.next_pass = made.duplicate()
				made.next_pass.shader = load("res://shaders/fringe.gdshader")
		made.resource_name = n
		_mats[key] = made
		return made
	var m: Material
	if n.begins_with("mask"):
		m = Mats.shader("mask_metal" if "metal" in n else "mask_wood", {"albedo_tex": b.albedo_texture, "normal_tex": b.normal_texture if b.normal_enabled else null, "metal": b.metallic, "rough": b.roughness})
	elif n == "teeth":
		m = Mats.shader("teeth", {"albedo_tex": b.albedo_texture})
	elif n == "ember":
		m = Mats.shader("ember_mask")
	else:
		m = src.duplicate()
	m.resource_name = n
	_mats[key] = m
	return m


func play(anim: String, blend := 0.15, speed := 1.0, from := 0.0) -> void:
	current = anim
	if (anim == "lantern") != (_lamp != null):
		_light(anim == "lantern")
	if (anim == "lean") != (_stick != null):
		if _stick:
			_stick.queue_free()
			_stick = null
		else:
			_stick = Stick.new()
			_stick.who = self
			add_child(_stick)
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


## What somebody leans on who stands about leaning.
var _stick: Stick


## Whoever stands as if holding up a lantern holds one.
func _light(on: bool) -> void:
	if on:
		_lamp = Lamp.new()
		hold(_lamp, "r", 0.0)
	else:
		_lamp.get_parent().queue_free()
		_lamp = null
	(skeleton.get_node("Grip_r") as Grip).active = on


## Throws a shadow without being drawn.
func unseen(on: bool) -> void:
	for m: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		if on:
			m.set_meta("shadow", m.cast_shadow)
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		elif m.has_meta("shadow"):
			m.cast_shadow = m.get_meta("shadow")


func length(anim: String) -> float:
	return moves[anim].len if moves.has(anim) else library().get_animation(anim).length


func attach(node: Node3D, bone: String, at := Transform3D.IDENTITY) -> BoneAttachment3D:
	var b := BoneAttachment3D.new()
	b.bone_name = bone
	skeleton.add_child(b)
	b.add_child(node)
	node.transform = at
	return b


var _armor: Array[MeshInstance3D] = []


## Armor worn over the clothes. The pieces are cut to Matthias's own shape and move with the same bones.
func armor(pieces: Array) -> void:
	for m in _armor:
		meshes.erase(m)
		m.queue_free()
	_armor.clear()
	var own: MeshInstance3D = null
	for m in meshes:
		if m.get_surface_override_material(0).resource_name.begins_with("cloth_viking_tunic"):
			own = m
			own.visible = true
	for id: String in pieces:
		var src: Node = load("res://assets/people/wear_%s.gltf" % id).instantiate()
		for m: MeshInstance3D in src.find_children("*", "MeshInstance3D", true, false):
			var i := MeshInstance3D.new()
			i.mesh = m.mesh
			i.skin = m.skin
			i.layers = 2
			i.extra_cull_margin = 1.0
			for k in i.mesh.get_surface_count():
				var mat := i.mesh.surface_get_material(k)
				if mat.resource_name.begins_with("under"):
					# His own tunic, without what the coat hides
					i.set_surface_override_material(k, own.get_surface_override_material(0))
					own.visible = false
				else:
					i.set_surface_override_material(k, _made_of(mat))
			skeleton.add_child(i)
			i.skeleton = NodePath("..")
			_armor.append(i)
			meshes.append(i)
		src.free()


## What armor is made of: its colour alone comes from the model, the weave and the wear from here.
func _made_of(src: BaseMaterial3D) -> Material:
	var n := src.resource_name.get_slice(".", 0)
	if not _mats.has(n):
		var c := src.albedo_color
		if n.begins_with("plate"):
			_mats[n] = Mats.shader("plate_gilt" if n == "plate_brass" else "plate_steel", {"tint": c, "brass": 1.0 if n == "plate_brass" else 0.0})
		else:
			var dot := Image.create(1, 1, false, Image.FORMAT_RGB8)
			dot.set_pixel(0, 0, c)
			var hide := "leather" in n
			_mats[n] = Mats.shader("wear_" + _woven(n), {"albedo_tex": ImageTexture.create_from_image(dot), "weave_c": Mats.tex("leather" if hide else "cloth"), "weave_n": Mats.tex("leather" if hide else "cloth", "n"), "leather": 1.0 if hide else 0.0,
				"quilted": 1.0 if n == "cloth_quilt" else 0.0})
		_mats[n].resource_name = n
	return _mats[n]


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


## How far the hips give on the ground underfoot, in metres. bone_position() does not know about it.
func sunk() -> float:
	return _soles.give() if _soles.want > 0.0 else 0.0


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
	var cam := get_viewport().get_camera_3d()
	var far := cam.global_position.distance_to(global_position) if cam else 0.0
	var near := far < 32.0 and is_visible_in_tree()
	var stands := current in UPRIGHT or current.begins_with("walk") or current.begins_with("jog")
	_soles.active = near and far < 22.0
	_soles.want = 1.0 if grounded and stands else 0.0
	_glance.active = near
	_far_off(dt, far)
	# The shadow of single hairs is lost on anyone who stands further off, and costs as much as the hairs themselves
	if (far < 16.0) != _fine:
		_fine = far < 16.0
		for m in meshes:
			var n := m.get_surface_override_material(0).resource_name
			if n.begins_with("fur") or n.begins_with("hair"):
				m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if _fine else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if near:
		_look_about(dt, stands or current.begins_with("sit"))
		_sway(dt)
		_breathe(dt)
	else:
		_was = Vector3.INF
	if face.is_empty() or not near:
		return
	_blink -= dt
	if _blink < -0.16:
		_blink = _rng.randf_range(1.8, 5.5)
	var lid := clampf(1.0 - absf(_blink + 0.08) / 0.08, 0.0, 1.0)
	for f in face:
		var v: float = mood.get(f[2], 0.0) + _mouth.get(f[2], 0.0)
		if f[3]:
			v = maxf(v, lid)
		if v != f[4]:
			f[4] = v
			f[0].set_blend_shape_value(f[1], v)


var _owed := 0.0


## Whoever is far away moves in every second or third picture only: at that distance nobody sees it, and a street full of people costs half.
func _far_off(dt: float, far: float) -> void:
	var every := 1 if far < 40.0 else (2 if far < 65.0 else 3)
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE if every == 1 else AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	if every == 1:
		_owed = 0.0
		return
	_owed += dt
	if (Engine.get_process_frames() + get_instance_id()) % every == 0:
		player.advance(_owed)
		_owed = 0.0


## How freely a garment swings: a boot not at all, a sleeve a little, a skirt fully.
const PELTS := ["fur_fringe", "fur_mantle", "fur_coat", "fur_hood"]
## Which cloth it is. The first word that fits counts, so the narrower ones come first.
const WOVEN := [["sweater", "knit"], ["tunic", "tunic"], ["skirt", "skirt"], ["shawl", "shawl"], ["monk", "robe"], ["apron", "apron"], ["band", "band"], ["hide", "pelt"], ["wrap", "wrap"],
	["scarf", "scarf"], ["buff", "buff"], ["strap", "strap"], ["riding", "riding"], ["boot", "boot"], ["glove", "glove"], ["pants", "breeches"], ["trousers", "breeches"], ["dress", "dress"],
	["cap", "cap"], ["hat", "felt"], ["beanie", "felt"], ["veil", "veil"], ["kimono", "coat"], ["mitre", "brocade"], ["wizard", "brocade"], ["quilt", "jack"], ["tongue", "tongue"], ["coat", "coat"]]


static func _woven(cloth: String) -> String:
	for w: Array in WOVEN:
		if w[0] in cloth:
			return w[1]
	return "coat"


static func _loose(cloth: String) -> float:
	for stiff: String in ["boot", "belt", "glove", "shoe", "strap", "hat", "beanie", "cap", "band", "mitre", "tongue"]:
		if stiff in cloth:
			return 0.0
	for free_: String in ["skirt", "robe", "dress", "kimono", "apron", "veil", "scarf"]:
		if free_ in cloth:
			return 1.0
	return 0.3


## The head follows what the eyes want; with nothing to look at, they wander.
func _look_about(dt: float, free_: bool) -> void:
	_glance.want = 1.0 if free_ else 0.0
	# Whoever was being looked at may be gone: that has to be asked before anything else about them
	if typeof(gaze) == TYPE_OBJECT and not is_instance_valid(gaze):
		gaze = null
	if gaze != null:
		var p: Vector3 = gaze if gaze is Vector3 else (gaze.person.bone_position("head") if "person" in gaze and gaze.person else gaze.global_position + Vector3.UP * 1.5)
		_glance.dir = (global_basis.orthonormalized().inverse() * (p - bone_position("head"))).normalized()
		return
	_look_t -= dt
	if _look_t <= 0.0:
		_look_t = _rng.randf_range(1.6, 5.5)
		var a := _rng.randfn(0.0, 0.42)
		_glance.dir = Vector3(sin(a), _rng.randf_range(-0.16, 0.06), cos(a)).normalized()


## Loose cloth and hair trail behind a body that moves, overshoot when it stops, and carry snow and blood.
func _sway(dt: float) -> void:
	var v := (global_position - _was) / maxf(dt, 0.001) if _was != Vector3.INF else Vector3.ZERO
	_was = global_position
	if v.length() > 14.0:
		v = Vector3.ZERO
	var h := minf(dt, 0.033)
	_lag_v += ((v - _lag) * 70.0 - _lag_v * 8.0) * h
	_lag = (_lag + _lag_v * h).limit_length(9.0)
	for m in meshes:
		m.set_instance_shader_parameter("drag", _lag * -0.028)
		m.set_instance_shader_parameter("settled", settled if global_position.y > -100.0 else 0.0)
		m.set_instance_shader_parameter("gore", gore)


## Breath shows in the cold: slow when at rest, quick after running.
func _breathe(dt: float) -> void:
	if _breath == null:
		var head := skeleton.get_bone_global_rest(skeleton.find_bone("head"))
		_breath = Fx.breath()
		attach(_breath, "head", head.affine_inverse() * Transform3D(Basis.IDENTITY, head.origin + Vector3(0, 0.045, 0.13) * skeleton.motion_scale))
	var pace := clampf(_lag.length() / 5.0, 0.0, 1.0)
	_lung += dt * lerpf(0.27, 0.85, pace)
	_breath.amount_ratio = 0.35 if close else 1.0
	_breath.emitting = icy and not indoors and fposmod(_lung, 1.0) < 0.34 and not current.begins_with("death")


## Mouth shapes for speech: name to weight, set by the dialogue player each frame.
func say(shapes: Dictionary) -> void:
	_mouth = shapes


## Keeps the fingers of one hand shut round what it carries, whatever the animation does with them.
## A stick stood on the ground, with both fists on it: the pose alone would be leaning on the air.
class Stick extends Node3D:
	var who: Person
	var _wood := MeshInstance3D.new()

	func _ready() -> void:
		top_level = true
		var c := CylinderMesh.new()
		c.top_radius = 0.019
		c.bottom_radius = 0.014
		c.height = 1.0
		c.radial_segments = 9
		c.rings = 1
		_wood.mesh = c
		_wood.material_override = Mats.surface("bark")
		_wood.visibility_range_end = 70.0
		add_child(_wood)

	func _process(_dt: float) -> void:
		var fists := (who.bone_position("middle_01_l") + who.bone_position("middle_01_r")) * 0.5
		var ahead := who.global_basis.z.normalized()
		var foot := Vector3(fists.x, who.global_position.y, fists.z) + ahead * 0.10
		var up := (fists - foot).normalized()
		var long := fists.distance_to(foot) + 0.12
		var side := up.cross(ahead).normalized()
		global_transform = Transform3D(Basis(side, up * long, side.cross(up)), foot + up * (long * 0.5 - 0.03))


## A lantern that hangs straight down from the fingers, whatever the hand does, and swings a little.
class Lamp extends Node3D:
	const SIZE := 0.82
	var _t := randf() * 9.0
	## Where in the hand it hangs, as hold() has set it.
	var _at := Vector3.INF
	static var _glass: ShaderMaterial

	func _ready() -> void:
		top_level = true
		var box := Mats.prop("wooden_lantern_01")
		add_child(box)
		if _glass == null:
			_glass = Mats.shader("lamp_glass")
		for m: MeshInstance3D in box.find_children("*", "MeshInstance3D", true, false):
			# Its own light burns inside it
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			for i in m.mesh.get_surface_count():
				if m.mesh.surface_get_material(i).resource_name.ends_with("glass"):
					m.set_surface_override_material(i, _glass)
		Fire.make(self, Vector3.UP * 0.10, 0.07, 1.7, 10.0, true)

	func _process(dt: float) -> void:
		_t += dt
		if _at == Vector3.INF:
			_at = transform.origin
		var hand := get_parent() as Node3D
		var turn := Basis(Vector3.UP, hand.global_rotation.y) * Basis(Vector3.RIGHT, sin(_t * 2.1) * 0.05) * Basis(Vector3.BACK, sin(_t * 1.6 + 1.0) * 0.04)
		global_transform = Transform3D(turn.scaled(Vector3.ONE * SIZE), hand.global_transform * _at - turn.y * 0.505 * SIZE)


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


## Lifts a flask to the mouth with the left hand and tips the head back, whatever the legs are doing.
class Sip extends SkeletonModifier3D:
	const LONG := 1.15
	var flask: Node3D
	var _t := LONG

	func drink() -> void:
		_t = 0.0
		if flask == null:
			flask = Node3D.new()
			for part: Array in [[0.036, 0.13, 0.0, "leather"], [0.013, 0.05, -0.085, "brass"]]:
				var m := MeshInstance3D.new()
				var c := CapsuleMesh.new()
				c.radius = part[0]
				c.height = part[1]
				m.mesh = c
				m.position.y = part[2]
				m.material_override = Mats.surface(part[3])
				flask.add_child(m)
			get_skeleton().add_child(flask)

	func _process_modification_with_delta(dt: float) -> void:
		if _t >= LONG:
			return
		_t += dt
		var k := smoothstep(0.0, 0.34, _t) * (1.0 - smoothstep(0.82, LONG, _t))
		flask.visible = _t < LONG - 0.1
		var sk := get_skeleton()
		var h := sk.find_bone("head")
		var head := sk.get_bone_global_pose(h)
		head.basis = Basis(Vector3.RIGHT, -0.34 * k) * head.basis
		sk.set_bone_global_pose(h, head)
		var tip := Vector3(0.18, 0.1 + 0.3 * k, 0.85).normalized()
		var middle := head.origin + Vector3(-0.015, -0.055, 0.12) + tip * 0.115
		var hand := sk.find_bone("hand_l")
		var was := sk.get_bone_global_pose(hand)
		var to := was.origin.lerp(middle + Vector3(0.07, -0.09, 0.0), k)
		Person.bend(sk, sk.find_bone("upperarm_l"), sk.find_bone("lowerarm_l"), hand, to, Vector3(0.75, -0.6, 0.1))
		var palm := sk.get_bone_global_pose(hand).origin
		flask.transform = Transform3D(Basis(Quaternion(Vector3.UP, tip)), middle + (palm - middle - Vector3(0.07, -0.09, 0.0)))


## A clay pipe in the left hand: twice to the mouth, and after each pull the smoke comes out again.
class Puff extends SkeletonModifier3D:
	const LONG := 9.0
	const PULLS: Array[float] = [0.7, 4.7]
	var pipe: Node3D
	var _t := LONG
	var _k := 0.0
	var _ember: MeshInstance3D
	var _thread: GPUParticles3D
	var _cloud: GPUParticles3D
	var _fist := {}
	## Where a round thing lies in the closed hand, seen from the hand bone: Y from the little finger to the forefinger, Z to the knuckles.
	var _tube := Transform3D.IDENTITY

	func light() -> void:
		_t = 0.0
		if pipe == null:
			_make()

	func stop() -> void:
		_t = maxf(_t, LONG - 0.3)

	func _make() -> void:
		var closed := Grip.new()
		closed.close(get_skeleton(), "l")
		_fist = closed._bend
		_tube = Transform3D(closed.haft.basis * Basis(Vector3.UP, deg_to_rad(83.0)), closed.haft.origin)
		closed.free()
		pipe = Node3D.new()
		var clay := StandardMaterial3D.new()
		clay.albedo_color = Color("cfc4b2")
		clay.roughness = 0.55
		# The stem from the mouth forwards, and the bowl upright at its end
		for part: Array in [[0.0032, 0.0048, 0.150, Vector3(0, 0, 0.075), PI / 2], [0.0125, 0.0085, 0.036, Vector3(0, 0.014, 0.156), 0.0]]:
			var c := CylinderMesh.new()
			c.top_radius = part[1] if part[4] != 0.0 else part[0]
			c.bottom_radius = part[0] if part[4] != 0.0 else part[1]
			c.height = part[2]
			c.radial_segments = 14
			var m := MeshInstance3D.new()
			m.mesh = c
			m.position = part[3]
			m.rotation.x = part[4]
			m.material_override = clay
			pipe.add_child(m)
		_ember = MeshInstance3D.new()
		var disc := CylinderMesh.new()
		disc.top_radius = 0.0095
		disc.bottom_radius = 0.0095
		disc.height = 0.003
		_ember.mesh = disc
		_ember.position = Vector3(0, 0.0315, 0.156)
		var hot := StandardMaterial3D.new()
		hot.albedo_color = Color("2a1a14")
		hot.emission_enabled = true
		hot.emission = Color("ff5a1c")
		_ember.material_override = hot
		pipe.add_child(_ember)
		_thread = _smoke(12, 2.4, 0.17, 0.10, Vector3.UP, 0.5)
		_thread.position = Vector3(0, 0.04, 0.156)
		pipe.add_child(_thread)
		_cloud = _smoke(30, 2.8, 0.40, 0.42, Vector3(0, 0.05, 1), 0.95)
		get_skeleton().add_child(pipe)
		get_skeleton().add_child(_cloud)

	func _smoke(n: int, life: float, size: float, speed: float, way: Vector3, thick: float) -> GPUParticles3D:
		var p := Smudge._smoke()
		p.amount = n
		p.lifetime = life
		p.emitting = false
		var m: ParticleProcessMaterial = p.process_material
		m.emission_sphere_radius = 0.006
		m.direction = way
		m.initial_velocity_min = speed * 0.6
		m.initial_velocity_max = speed
		m.damping_min = speed * 0.4
		m.damping_max = speed * 0.7
		m.color_ramp = Mats.ramp([Color(0.62, 0.64, 0.68, 0.0), Color(0.62, 0.64, 0.68, thick), Color(0.55, 0.57, 0.62, thick * 0.45), Color(0.5, 0.52, 0.56, 0.0)])
		(p.draw_pass_1 as QuadMesh).size = Vector2(size, size)
		return p

	func _process_modification_with_delta(dt: float) -> void:
		if _t >= LONG:
			return
		_t += dt
		var on := smoothstep(0.0, 0.5, _t) * (1.0 - smoothstep(LONG - 0.7, LONG - 0.1, _t))
		var pull := 0.0
		var out := false
		for from: float in PULLS:
			pull = maxf(pull, smoothstep(from - 0.5, from, _t) * (1.0 - smoothstep(from + 1.6, from + 2.1, _t)))
			out = out or _t > from + 2.0 and _t < from + 3.1
		_k = move_toward(_k, on, dt * 4.0)
		pipe.visible = _t < LONG and on > 0.05
		_thread.emitting = pipe.visible
		_cloud.emitting = out and pipe.visible
		(_ember.material_override as StandardMaterial3D).emission_energy_multiplier = 0.6 + 3.0 * pull
		var sk := get_skeleton()
		var h := sk.find_bone("head")
		var head := sk.get_bone_global_pose(h)
		var rel := head.basis.orthonormalized() * sk.get_bone_global_rest(h).basis.orthonormalized().inverse()
		var mouth := head.origin + rel * Vector3(0.010, -0.034, 0.107)
		_cloud.transform = Transform3D(rel, mouth + rel * Vector3(0, 0, 0.02))
		# The pipe decides where the hand has to be: at his lips, or between two pulls before his chest
		var near := Transform3D(rel * Basis(Vector3.RIGHT, 0.20), mouth)
		var low := Transform3D(rel * Basis(Vector3.UP, 0.25) * Basis(Vector3.RIGHT, 0.05), mouth + rel * Vector3(0.055, -0.235, 0.09))
		var goal := low.interpolate_with(near, pull)
		# The bowl stands in the fingers, its rim over the forefinger, the back of the hand outwards and the wrist below
		var y := (goal.basis * Vector3(0.10, 0.80, -0.58)).normalized()
		var z := goal.basis * Vector3(0.80, 0.10, 0.45)
		z = (z - y * z.dot(y)).normalized()
		var hold := Basis(y.cross(z), y, z) * _tube.basis.inverse()
		var bowl := goal * Vector3(0, 0.012, 0.156)
		var hand := sk.find_bone("hand_l")
		var was := sk.get_bone_global_pose(hand)
		var at := Transform3D(hold, bowl - y * 0.030 - hold * _tube.origin)
		Person.bend(sk, sk.find_bone("upperarm_l"), sk.find_bone("lowerarm_l"), hand, was.origin.lerp(at.origin, _k), Vector3(0.75, -0.6, 0.1))
		var there := Transform3D(Basis(was.basis.get_rotation_quaternion().slerp(hold.get_rotation_quaternion(), _k)), sk.get_bone_global_pose(hand).origin)
		sk.set_bone_global_pose(hand, there)
		for b: int in _fist:
			sk.set_bone_pose_rotation(b, sk.get_bone_pose_rotation(b).slerp(_fist[b], _k))
		pipe.transform = there * at.affine_inverse() * goal


## The right hand to the back of the right shoulder: where the axe hangs.
class Shoulder extends SkeletonModifier3D:
	const THERE := 0.42
	const LONG := 0.95
	var _t := LONG

	func go() -> void:
		_t = 0.0

	func _process_modification_with_delta(dt: float) -> void:
		if _t >= LONG:
			return
		_t += dt
		var k := smoothstep(0.0, THERE, _t) * (1.0 - smoothstep(THERE + 0.08, LONG, _t))
		var sk := get_skeleton()
		var arm := sk.find_bone("upperarm_r")
		var hand := sk.find_bone("hand_r")
		var from := sk.get_bone_global_pose(hand).origin
		var joint := sk.get_bone_global_pose(arm).origin
		# Up in front of the shoulder first, then over it
		var by := joint + Vector3(-0.36, 0.10, 0.24)
		var to := joint + Vector3(0.03, 0.17, -0.13)
		var at := from.lerp(by, k).lerp(by.lerp(to, k), k)
		Person.bend(sk, arm, sk.find_bone("lowerarm_r"), hand, at, Vector3(-0.45, -0.7, -0.35).lerp(Vector3(-0.45, 0.35, 0.8), k))
		var neck := sk.find_bone("neck_01")
		var pose := sk.get_bone_global_pose(neck)
		sk.set_bone_global_pose(neck, Transform3D(Basis(Vector3.UP, -0.22 * k) * Basis(Vector3.RIGHT, 0.12 * k) * pose.basis, pose.origin))


## Pulls something along behind: the left arm is stretched back to the rope, whatever the legs do.
class Haul extends SkeletonModifier3D:
	const BACK := Vector3(0.10, -0.42, -0.30)
	var on := false
	## From the shoulder to where the hand is wanted.
	var to := BACK
	var at := Vector3(0.3, 0.9, -0.3)
	var _k := 0.0

	func _process_modification_with_delta(dt: float) -> void:
		_k = move_toward(_k, 1.0 if on else 0.0, dt * 3.0)
		if _k <= 0.0:
			return
		var sk := get_skeleton()
		var arm := sk.find_bone("upperarm_l")
		var hand := sk.find_bone("hand_l")
		var joint := sk.get_bone_global_pose(arm).origin
		var from := sk.get_bone_global_pose(hand).origin
		at = Person.bend(sk, arm, sk.find_bone("lowerarm_l"), hand, from.lerp(joint + to, smoothstep(0.0, 1.0, _k)), Vector3(0.6, -0.2, -0.7))


## In the saddle: the hips on it, a leg on each side of the horse with the foot in the stirrup, both hands at the reins, and the back
## going with her: upright at a walk, up and down at a trot, forward over her neck at a gallop.
class Astride extends SkeletonModifier3D:
	## How long it takes him to get on.
	const LONG := 1.9
	## Getting on from her left, as she stands: when; his hips; the ankle nearer to her head side (it goes into the stirrup), the ankle that
	## goes over her back; the hand on her mane and the hand on the saddle; how far he is still turned to her; how far he bends.
	const CLIMB := [
		[0.24, Vector3(0.62, 0.98, -0.02), Vector3(0.40, 0.95, -0.06), Vector3(0.66, 0.09, -0.26), Vector3(0.18, 1.76, 0.26), Vector3(0.22, 1.72, -0.26), 0.85, 0.25],
		[0.34, Vector3(0.58, 1.06, -0.02), Vector3(0.38, 0.94, -0.06), Vector3(0.64, 0.20, -0.30), Vector3(0.18, 1.76, 0.26), Vector3(0.22, 1.72, -0.26), 0.80, 0.40],
		[0.56, Vector3(0.44, 1.74, 0.00), Vector3(0.38, 0.94, -0.06), Vector3(0.50, 0.92, -0.34), Vector3(0.12, 1.84, 0.30), Vector3(0.16, 1.74, -0.10), 0.55, 0.40],
		[0.70, Vector3(0.22, 1.98, 0.04), Vector3(0.38, 0.94, -0.06), Vector3(0.24, 1.74, -0.76), Vector3(0.08, 1.86, 0.32), Vector3(-0.02, 1.84, 0.20), 0.25, 0.48],
		[0.79, Vector3(0.10, 2.00, 0.03), Vector3(0.38, 0.94, -0.06), Vector3(-0.14, 1.88, -0.66), Vector3(0.08, 1.86, 0.32), Vector3(-0.06, 1.85, 0.22), 0.10, 0.42],
		[0.88, Vector3(0.02, 1.90, 0.02), Vector3(0.38, 0.94, -0.06), Vector3(-0.50, 1.36, -0.34), Vector3(0.075, 1.86, 0.33), Vector3(-0.075, 1.86, 0.30), 0.0, 0.25],
	]
	## The arm that strikes, on her right and on her left, from the reins (-1) over his shoulder (-0.5) to where he carries the axe (0), up (1),
	## down (2) and back (3): where the hand is, and where the axe points.
	const ARM := {
		-1.0: [[-1.0, Vector3(-0.075, 1.855, 0.33), Vector3(0, 1, 0.3)], [-0.5, Vector3(-0.20, 2.26, -0.14), Vector3(0.3, 0.75, -0.5)], [0.0, Vector3(-0.36, 1.88, 0.24), Vector3(-0.15, 0.9, 0.4)],
			[1.0, Vector3(-0.42, 2.48, -0.12), Vector3(-0.1, 0.65, -0.75)], [1.25, Vector3(-0.55, 2.34, 0.25), Vector3(-0.2, 0.8, 0.55)], [1.5, Vector3(-0.66, 1.84, 0.34), Vector3(-0.45, -0.5, 0.75)],
			[2.0, Vector3(-0.56, 1.76, -0.26), Vector3(-0.35, -0.45, -0.8)], [2.5, Vector3(-0.60, 1.84, 0.0), Vector3(-0.9, 0.3, 0.0)], [3.0, Vector3(-0.36, 1.88, 0.24), Vector3(-0.15, 0.9, 0.4)]],
		1.0: [[-1.0, Vector3(-0.075, 1.855, 0.33), Vector3(0, 1, 0.3)], [-0.5, Vector3(-0.20, 2.26, -0.14), Vector3(0.3, 0.75, -0.5)], [0.0, Vector3(-0.36, 1.88, 0.24), Vector3(-0.15, 0.9, 0.4)],
			[1.0, Vector3(-0.22, 2.54, 0.02), Vector3(-0.25, 0.7, -0.65)], [1.25, Vector3(0.10, 2.48, 0.32), Vector3(0.25, 0.75, 0.6)], [1.5, Vector3(0.34, 2.10, 0.42), Vector3(0.65, -0.35, 0.65)],
			[2.0, Vector3(0.34, 2.02, 0.22), Vector3(0.8, -0.5, -0.3)], [2.5, Vector3(0.06, 2.22, 0.36), Vector3(0.3, 0.9, 0.2)], [3.0, Vector3(-0.36, 1.88, 0.24), Vector3(-0.15, 0.9, 0.4)]],
	}
	var steed: Steed
	## Where hips, hands and feet were when he began, as she sees it.
	var from := {}
	var k := 0.0
	## Which side he gets on from, 1.0 her left; by how much he was turned.
	var side := 1.0
	var turned := 0.0
	## The arm that strikes: how far (ARM), and with what.
	var at := -1.0
	var tool: Node3D
	## On which side of her: -1.0 her right, 1.0 her left.
	var blow := -1.0
	var _lean := 0.0

	func _turn(sk: Skeleton3D, bone: String, b: Basis) -> void:
		var i := sk.find_bone(bone)
		var pose := sk.get_bone_global_pose(i)
		sk.set_bone_global_pose(i, Transform3D(b * pose.basis, pose.origin))

	## A row between two rows, and smoothly through all of them.
	static func _between(rows: Array, t: float) -> Array:
		var i := 0
		while i < rows.size() - 2 and t > rows[i + 1][0]:
			i += 1
		var a: Array = rows[i]
		var b: Array = rows[i + 1]
		var u := clampf((t - a[0]) / (b[0] - a[0]), 0.0, 1.0)
		var p: Array = rows[maxi(i - 1, 0)]
		var n: Array = rows[mini(i + 2, rows.size() - 1)]
		var out := [t]
		for c in range(1, a.size()):
			if a[c] is Vector3:
				out.append((a[c] as Vector3).cubic_interpolate_in_time(b[c], p[c], n[c], u, b[0] - a[0], minf(p[0] - a[0], -0.001), maxf(n[0] - a[0], b[0] - a[0] + 0.001)))
			else:
				out.append(lerpf(a[c], b[c], smoothstep(0.0, 1.0, u)))
		return out

	func _process_modification_with_delta(dt: float) -> void:
		if steed == null or not is_instance_valid(steed):
			return
		k = minf(k + dt / LONG, 1.0)
		var sk := get_skeleton()
		var g := sk.global_transform
		var inv := g.affine_inverse()
		var lie := g.basis.orthonormalized().inverse() * steed.lie()
		var trot := clampf(1.0 - absf(steed.gait - 1.0), 0.0, 1.0) * smoothstep(1.5, 3.0, steed.speed)
		var run := smoothstep(1.4, 3.0, steed.gait)
		_lean = lerpf(_lean, 0.03 + 0.10 * trot + 0.42 * run - (0.25 if steed.air and steed.rise < -1.0 else 0.0), 1.0 - exp(-4.0 * dt))
		# Where everything belongs: hips, near and far ankle, near and far hand; how far he is turned; how far he bends
		var near := "l" if side > 0.0 else "r"
		var other := "r" if side > 0.0 else "l"
		var flip := Vector3(side, 1, 1)
		var over := Vector3(-side, 1, 1)
		var sole := Vector3(0, 0.092, -0.105)
		var row := [k, Steed.HIPS + Vector3(0, 0.055 * trot * maxf(sin(TAU * steed.beat * 1.0), 0.0) + 0.050 * run, 0.05 * run), (Steed.TREAD + sole) * flip, (Steed.TREAD + sole) * over,
			(Steed.HAND + Vector3(0, 0.02 * run, 0.16 * run)) * flip, (Steed.HAND + Vector3(0, 0.02 * run, 0.16 * run)) * over, 0.0, 0.0]
		var on := 1.0
		var yaw := 0.0
		if k < 1.0:
			var rows := [[0.0, from.pelvis, from["foot_" + near], from["foot_" + other], from["hand_" + near], from["hand_" + other], 1.0, 0.0]]
			for c: Array in CLIMB:
				rows.append(c.map(func(v: Variant) -> Variant: return v * flip if v is Vector3 else v))
			row[0] = 1.0
			rows.append(row)
			row = _between(rows, k)
			on = smoothstep(0.0, 0.22, k)
			yaw = turned * row[6]
		var twist := Basis(Vector3.UP, yaw)
		# The arm that strikes
		var arm := _between(ARM[-1.0 if blow < 0.0 else 1.0], at)
		var free := smoothstep(-1.0, -0.75, at)
		var deep := smoothstep(1.0, 1.5, at) * (1.0 - smoothstep(2.0, 3.0, at))
		var pelvis := sk.find_bone("pelvis")
		var pose := sk.get_bone_global_pose(pelvis)
		sk.set_bone_global_pose(pelvis, Transform3D(twist * Basis.IDENTITY.slerp(lie, on) * pose.basis, inv * steed.point("chest", row[1])))
		# His back answers hers, so that his head stays where it is
		var tip := lie.get_euler().x
		var bow: float = (_lean - tip * 0.85) * smoothstep(0.8, 1.0, k) + row[7] + deep * 0.22
		var across := twist * Vector3.RIGHT
		_turn(sk, "spine_01", Basis(across, bow * 0.6))
		_turn(sk, "spine_02", Basis(across, bow * 0.4))
		if at > 0.0:
			# Into the blow with the whole back: down to that side, the shoulder forward
			var s := blow
			_turn(sk, "spine_01", Basis(Vector3.BACK, -s * 0.34 * deep) * Basis(Vector3.UP, (0.55 * deep if s > 0.0 else -0.30 * smoothstep(0.0, 1.0, at) * (1.0 - smoothstep(1.0, 1.5, at)))))
		_turn(sk, "neck_01", Basis(across, -bow * 0.65))
		var hands := []
		for s: float in [1.0, -1.0]:
			var q := "l" if s > 0.0 else "r"
			var is_near := s * side > 0.0
			var foot := sk.find_bone("foot_" + q)
			var knee := lie * twist * Vector3(0.62 * s, 0.15, 1.0)
			var end := Person.bend(sk, sk.find_bone("thigh_" + q), sk.find_bone("calf_" + q), foot, inv * steed.point("chest", row[2 if is_near else 3]), knee)
			var flat := lie * twist * Basis(Vector3.UP, 0.22 * s) * Basis(Vector3.RIGHT, -0.10) * sk.get_bone_global_rest(foot).basis
			sk.set_bone_global_pose(foot, Transform3D(sk.get_bone_global_pose(foot).basis.orthonormalized().slerp(flat.orthonormalized(), on), end))
			var hand := sk.find_bone("hand_" + q)
			var goal: Vector3 = row[4 if is_near else 5]
			var elbow := twist * Vector3(0.55 * s, -0.65, -0.55)
			var strikes := s < 0.0 and at > -1.0
			if strikes:
				goal = goal.lerp(arm[1], free)
			var where := Person.bend(sk, sk.find_bone("upperarm_" + q), sk.find_bone("lowerarm_" + q), hand, inv * steed.point("chest", goal), elbow)
			if strikes and tool and is_instance_valid(tool):
				# The axe lies in the plane of the blow, its edge ahead
				var up := (arm[2] as Vector3).normalized()
				var edge := Vector3.RIGHT.cross(up).normalized()
				var blade := lie * Basis(up.cross(edge), up, edge)
				var was := sk.get_bone_global_pose(hand).basis
				var wrist := blade * tool.transform.basis.orthonormalized().inverse()
				sk.set_bone_global_pose(hand, Transform3D(was.orthonormalized().slerp(wrist.orthonormalized(), free), where))
			var fist := sk.find_bone("middle_01_" + q)
			hands.append(steed.global_transform.affine_inverse() * (g * (sk.get_bone_global_pose(fist).origin if fist >= 0 else where)))
		if at > -0.9:
			# One hand holds both reins
			hands[1] = hands[0] + Vector3(-0.04, 0.0, 0.0)
		steed.held = hands if k >= 1.0 else []


## Bends a leg or an arm so that its end comes to a point; returns where the end really got to.
static func bend(sk: Skeleton3D, upper: int, lower: int, tip: int, to: Vector3, side := Vector3.ZERO) -> Vector3:
	var a := sk.get_bone_global_pose(upper)
	var b := sk.get_bone_global_pose(lower)
	var c := sk.get_bone_global_pose(tip).origin
	var l1 := a.origin.distance_to(b.origin)
	var l2 := b.origin.distance_to(c)
	var d := clampf(a.origin.distance_to(to), absf(l1 - l2) + 0.01, (l1 + l2) * 0.998)
	var dir := (to - a.origin).normalized()
	var pole := side if side != Vector3.ZERO else (b.origin - a.origin).slide((c - a.origin).normalized())
	pole = (pole if pole.length() > 0.01 else Vector3.BACK).slide(dir).normalized()
	var x := (l1 * l1 + d * d - l2 * l2) / (2.0 * d)
	var knee := a.origin + dir * x + pole * sqrt(maxf(l1 * l1 - x * x, 0.0))
	var end := a.origin + dir * d
	var q := Quaternion((b.origin - a.origin).normalized(), (knee - a.origin).normalized())
	var r := Quaternion((c - b.origin).normalized(), (end - knee).normalized())
	sk.set_bone_global_pose(upper, Transform3D(Basis(q) * a.basis, a.origin))
	sk.set_bone_global_pose(lower, Transform3D(Basis(r) * b.basis, knee))
	return end


## Turns neck and head towards something, as far as a neck goes.
class Glance extends SkeletonModifier3D:
	var dir := Vector3.BACK
	var want := 0.0
	var _yaw := 0.0
	var _pitch := 0.0

	func _process_modification_with_delta(dt: float) -> void:
		var yaw := atan2(dir.x, dir.z)
		var pitch := asin(clampf(dir.y, -1.0, 1.0))
		var on := want if absf(yaw) < 1.9 else 0.0
		var k := 1.0 - exp(-4.5 * minf(dt, 0.1))
		_yaw = lerpf(_yaw, clampf(yaw, -1.05, 1.05) * on, k)
		_pitch = lerpf(_pitch, clampf(pitch, -0.45, 0.4) * on, k)
		if absf(_yaw) + absf(_pitch) < 0.01:
			return
		var sk := get_skeleton()
		for part: Array in [["neck_01", 0.4], ["head", 0.45]]:
			var b := sk.find_bone(part[0])
			var pose := sk.get_bone_global_pose(b)
			var turn := Basis(Vector3.UP, _yaw * part[1]) * Basis(Vector3.RIGHT, -_pitch * part[1])
			sk.set_bone_global_pose(b, Transform3D(turn * pose.basis, pose.origin))


## Feet that stay where they stand while the body is pushed on, and then step after it, one at a time.
class Tread extends SkeletonModifier3D:
	const REACH := 0.20
	var on := false
	var slip := Vector3.ZERO
	var pace := Vector3.ZERO
	var _off := [Vector3.ZERO, Vector3.ZERO]
	var _from := [Vector3.ZERO, Vector3.ZERO]
	var _to := [Vector3.ZERO, Vector3.ZERO]
	var _k := [1.0, 1.0]

	func _process_modification_with_delta(dt: float) -> void:
		var by := slip
		slip = Vector3.ZERO
		if not on:
			# The legs walk by themselves again
			for i in 2:
				_k[i] = 1.0
				_off[i] = (_off[i] as Vector3).lerp(Vector3.ZERO, 1.0 - exp(-16.0 * dt))
		elif by.length() < 0.0002:
			pace = Vector3.ZERO
		if by == Vector3.ZERO and _off[0].length() + _off[1].length() < 0.01 and _k[0] + _k[1] >= 2.0:
			return
		var fast := pace.length()
		var secs := clampf(0.42 / maxf(fast, 0.1), 0.09, 0.20)
		var lift := [0.0, 0.0]
		for i in 2:
			if _k[i] < 1.0:
				_k[i] = minf(_k[i] + dt / secs, 1.0)
				_off[i] = (_from[i] as Vector3).lerp(_to[i], smoothstep(0.0, 1.0, _k[i]))
				lift[i] = sin(_k[i] * PI) * clampf(0.05 + 0.03 * fast, 0.05, 0.14)
			else:
				_off[i] = ((_off[i] as Vector3) - by).limit_length(0.5)
		if on and _k[0] >= 1.0 and _k[1] >= 1.0:
			var i := 0 if _off[0].length() > _off[1].length() else 1
			if _off[i].length() > (REACH if fast > 0.3 else 0.05):
				_k[i] = 0.0
				_from[i] = _off[i]
				_to[i] = pace.normalized() * clampf(fast * secs * 0.8, 0.0, 0.34) if fast > 0.3 else Vector3.ZERO
		var sk := get_skeleton()
		var inv := sk.global_transform.affine_inverse()
		for i in 2:
			var q := "l" if i == 0 else "r"
			var foot := sk.find_bone("foot_" + q)
			var was := sk.get_bone_global_pose(foot)
			var end := Person.bend(sk, sk.find_bone("thigh_" + q), sk.find_bone("calf_" + q), foot, inv * (sk.global_transform * was.origin + (_off[i] as Vector3) + Vector3.UP * lift[i]))
			sk.set_bone_global_pose(foot, Transform3D(was.basis, end))


## Puts both soles on whatever ground is really under them: one knee bends on a slope or a step, and the hips give.
class Soles extends SkeletonModifier3D:
	var root: Node3D
	var want := 1.0
	var _on := 0.0
	var _lift := [0.0, 0.0]
	var _tilt := [Vector3.UP, Vector3.UP]

	func _ground(at: Vector3) -> Dictionary:
		var base := root.global_position.y
		var hit := root.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(at.x, base + 0.55, at.z), Vector3(at.x, base - 0.5, at.z), 1))
		return {} if hit.is_empty() or hit.normal.y < 0.6 else {"up": clampf(hit.position.y - base, -0.34, 0.42), "normal": hit.normal}

	## Where the hips will come to rest, also while nobody is near enough for the soles to be at work.
	func give() -> float:
		var sk := get_skeleton()
		var low := INF
		for foot: String in ["foot_l", "foot_r"]:
			low = minf(low, _ground(sk.global_transform * sk.get_bone_global_pose(sk.find_bone(foot)).origin).get("up", 0.0))
		return low

	func _process_modification_with_delta(dt: float) -> void:
		var k := 1.0 - exp(-14.0 * minf(dt, 0.1))
		_on = lerpf(_on, want, k)
		if _on < 0.02:
			return
		var sk := get_skeleton()
		var g := sk.global_transform
		var feet := []
		for i in 2:
			var foot := sk.get_bone_global_pose(sk.find_bone("foot_l" if i == 0 else "foot_r"))
			feet.append(foot)
			var hit := _ground(g * foot.origin)
			_lift[i] = lerpf(_lift[i], hit.get("up", 0.0), k)
			_tilt[i] = (_tilt[i] as Vector3).lerp(hit.get("normal", Vector3.UP), k).normalized()
		var inv := g.basis.inverse()
		var drop := minf(_lift[0], _lift[1]) * _on
		var pelvis := sk.find_bone("pelvis")
		var hips := sk.get_bone_global_pose(pelvis)
		sk.set_bone_global_pose(pelvis, Transform3D(hips.basis, hips.origin + inv * Vector3.UP * drop))
		for i in 2:
			var s: String = "l" if i == 0 else "r"
			_reach(sk, sk.find_bone("thigh_" + s), sk.find_bone("calf_" + s), sk.find_bone("foot_" + s), feet[i], (feet[i] as Transform3D).origin + inv * Vector3.UP * (_lift[i] * _on), (g.basis.orthonormalized().inverse() * (_tilt[i] as Vector3)).normalized())

	func _reach(sk: Skeleton3D, thigh: int, calf: int, foot: int, was: Transform3D, to: Vector3, up: Vector3) -> void:
		var end := Person.bend(sk, thigh, calf, foot, to)
		var lean := Quaternion(Vector3.UP, up) if up.y < 0.9999 else Quaternion.IDENTITY
		sk.set_bone_global_pose(foot, Transform3D(Basis(Quaternion.IDENTITY.slerp(lean, _on * 0.8)) * was.basis, end))
