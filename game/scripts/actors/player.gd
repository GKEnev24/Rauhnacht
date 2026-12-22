class_name Player
extends CharacterBody3D
## Wren: movement, camera, the lantern and its flame.

signal flame_out
signal flared
signal fell_through_ice

const WALK := 2.7
const RUN := 5.6
const PRINTS := 56

var world: World
var figure: Figure
var controls := false
var has_lantern := false
var flame := 1.0
var cold := 0.0  # flame lost per second away from warmth
var wisp_drain := 0.0
var safe := true
var target: Interactable
var camera := Camera3D.new()
var yaw := 0.0
var pitch := -0.22
var safe_position := Vector3.ZERO

var _arm := SpringArm3D.new()
var _pivot := Node3D.new()
var _tree: AnimationTree
var _lantern: Node3D
var _light := OmniLight3D.new()
var _fire: Node3D
var _hand: BoneAttachment3D
var _swing := Vector2.ZERO
var _swing_v := Vector2.ZERO
var _last_hand := Vector3.ZERO
var _hold := 0.0
var _stride := 0.0
var _foot := 1.0
var _flare := 0.0
var _flare_ready := 0.0
var _prints: Array[Decal] = []
var _print_i := 0
var _breath: GPUParticles3D
var _breath_t := 2.0
var _ice_t := 0.0
var _pick_t := 0.0
var _speed := 0.0


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	floor_max_angle = deg_to_rad(47)
	floor_snap_length = 0.45
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.27
	cap.height = 1.25
	cs.shape = cap
	cs.position.y = 0.625
	add_child(cs)
	figure = Figure.make("wren", self)
	_build_animation()

	_pivot.top_level = true
	add_child(_pivot)
	var ball := SphereShape3D.new()
	ball.radius = 0.22
	_arm.shape = ball
	_arm.spring_length = 3.5
	_arm.margin = 0.05
	_arm.collision_mask = 1
	_arm.add_excluded_object(get_rid())
	_pivot.add_child(_arm)
	camera.fov = 62.0
	camera.near = 0.08
	camera.far = 600.0
	_arm.add_child(camera)
	camera.make_current()

	_hand = BoneAttachment3D.new()
	figure.skeleton.add_child(_hand)
	_hand.bone_name = "hand.R" if figure.skeleton.find_bone("hand.R") >= 0 else "hand_R"
	_lantern = Assets.spawn("props/lantern")
	_lantern.top_level = true
	add_child(_lantern)
	_fire = Assets.spawn("props/flame")
	_fire.position = _lantern.find_child("flame", true, false).position
	_lantern.add_child(_fire)
	_light.light_color = Fire.WARM
	_light.omni_attenuation = 0.55
	_light.shadow_enabled = true
	_light.shadow_bias = 0.05
	_light.shadow_blur = 1.6
	_light.light_size = 0.05
	_light.light_volumetric_fog_energy = 1.2
	_light.position = _fire.position
	_lantern.add_child(_light)
	for mi: MeshInstance3D in _lantern.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	give_lantern(false)

	var tex := GradientTexture2D.new()
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(0.22, 0.29, 0.45, 0.62), Color(0.26, 0.34, 0.5, 0.5), Color(0.3, 0.4, 0.6, 0)])
	g.offsets = PackedFloat32Array([0, 0.55, 1])
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.02)
	for i in PRINTS:
		var d := Decal.new()
		d.size = Vector3(0.15, 0.5, 0.30)
		d.texture_albedo = tex
		d.cull_mask = 1
		d.top_level = true
		d.visible = false
		add_child(d)
		_prints.append(d)

	_breath = GPUParticles3D.new()
	_breath.amount = 9
	_breath.lifetime = 1.5
	_breath.one_shot = true
	_breath.explosiveness = 0.75
	_breath.emitting = false
	var m := ParticleProcessMaterial.new()
	m.direction = Vector3(0, 0.15, 1)
	m.spread = 13.0
	m.initial_velocity_min = 0.25
	m.initial_velocity_max = 0.55
	m.gravity = Vector3(0, 0.12, 0)
	m.scale_min = 0.6
	m.scale_max = 1.4
	m.color_ramp = Assets.fade(Color(0.85, 0.9, 1, 0.0), Color(0.85, 0.9, 1, 0.16), Color(0.85, 0.9, 1, 0.0))
	_breath.process_material = m
	var q := QuadMesh.new()
	q.size = Vector2(0.17, 0.17)
	q.material = Assets.sprite_material(Color.WHITE)
	_breath.draw_pass_1 = q
	_breath.position = Vector3(0, 1.0, 0.24)
	figure.add_child(_breath)


func _build_animation() -> void:
	var player := figure.anim
	player.stop()
	var root := AnimationNodeBlendTree.new()
	var move := AnimationNodeBlendSpace1D.new()
	move.min_space = 0.0
	move.max_space = 2.0
	move.sync = true
	for i in 3:
		var n := AnimationNodeAnimation.new()
		n.animation = ["idle", "walk", "run"][i]
		move.add_blend_point(n, float(i), -1, n.animation)
	root.add_node("move", move)
	var pace := AnimationNodeTimeScale.new()
	root.add_node("pace", pace)
	var hold_clip := AnimationNodeAnimation.new()
	hold_clip.animation = "hold"
	root.add_node("hold_clip", hold_clip)
	var hold := AnimationNodeBlend2.new()
	hold.filter_enabled = true
	root.add_node("hold", hold)
	var lift_clip := AnimationNodeAnimation.new()
	lift_clip.animation = "lift"
	root.add_node("lift_clip", lift_clip)
	var lift := AnimationNodeOneShot.new()
	lift.filter_enabled = true
	lift.fadein_time = 0.15
	lift.fadeout_time = 0.25
	root.add_node("lift", lift)
	var clip := player.get_animation("lift")
	for i in clip.get_track_count():
		var path := clip.track_get_path(i)
		var bone := String(path.get_concatenated_subnames())
		if bone.begins_with("upper_arm") or bone.begins_with("forearm") or bone.begins_with("hand"):
			if bone.ends_with("R"):
				hold.set_filter_path(path, true)
				lift.set_filter_path(path, true)
		elif bone in ["chest", "head"]:
			lift.set_filter_path(path, true)
	root.connect_node("pace", 0, "move")
	root.connect_node("hold", 0, "pace")
	root.connect_node("hold", 1, "hold_clip")
	root.connect_node("lift", 0, "hold")
	root.connect_node("lift", 1, "lift_clip")
	root.connect_node("output", 0, "lift")
	_tree = AnimationTree.new()
	_tree.tree_root = root
	player.get_parent().add_child(_tree)
	_tree.anim_player = _tree.get_path_to(player)
	_tree.active = true


func give_lantern(on: bool) -> void:
	has_lantern = on
	_tree.active = true
	_lantern.visible = on
	_light.visible = on


func place(at: Vector3, facing: float) -> void:
	global_position = at + Vector3.UP * 0.05
	velocity = Vector3.ZERO
	figure.rotation.y = facing
	yaw = facing + PI
	pitch = -0.2
	_pivot.global_position = global_position + Vector3.UP * 1.18
	safe_position = at
	_ice_t = 0.0


func _unhandled_input(event: InputEvent) -> void:
	if not controls:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_look(event.relative * 0.0024)
	elif event.is_action_pressed("interact") and target:
		get_viewport().set_input_as_handled()
		var t := target
		target = null
		t.action.call(self)
	elif event.is_action_pressed("flare"):
		flare()


func _look(d: Vector2) -> void:
	var s: float = Game.settings.sensitivity
	yaw = wrapf(yaw - d.x * s, -PI, PI)
	pitch = clampf(pitch - d.y * s * (-1.0 if Game.settings.invert_y else 1.0), -1.15, 0.45)


func flare() -> void:
	if not has_lantern or _flare_ready > 0.0 or flame < 0.12:
		return
	_flare_ready = 1.3
	flame -= 0.07
	_flare = 1.0
	_tree.set("parameters/lift/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	Sound.play("flare", -3.0)
	flared.emit()


## The lantern-arm swing on its own, used for ringing bells.
func flare_pose() -> void:
	_tree.set("parameters/lift/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


func burst() -> void:
	_flare = 1.6


func sit() -> void:
	_tree.active = false
	figure.play("sit", 0.0)


func lift_lantern() -> void:
	var was := controls
	controls = false
	_tree.set("parameters/lift/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	await get_tree().create_timer(0.55).timeout
	controls = was


func _physics_process(delta: float) -> void:
	var dir := Vector3.ZERO
	var run := false
	if controls:
		var i := Input.get_vector("left", "right", "forward", "back")
		dir = Basis(Vector3.UP, yaw) * Vector3(i.x, 0, i.y)
		run = Input.is_action_pressed("run")
		_look(Input.get_vector("look_left", "look_right", "look_up", "look_down") * delta * 2.6)
	var want := dir * (RUN if run else WALK)
	# The valley's edge: the storm turns Wren back.
	var out := world.terrain.ground(position.x, position.z).a
	if out > 0.34:
		want += -Vector3(position.x, 0, position.z).normalized() * (out - 0.34) * 40.0
	var ice := world.on_ice(global_position) and is_on_floor()
	var grip := 3.2 if ice else 12.0
	velocity.x = lerpf(velocity.x, want.x, 1.0 - exp(-grip * delta))
	velocity.z = lerpf(velocity.z, want.z, 1.0 - exp(-grip * delta))
	velocity.y = -0.5 if is_on_floor() else velocity.y - 14.0 * delta
	move_and_slide()
	_speed = Vector2(velocity.x, velocity.z).length()
	if dir.length() > 0.1:
		figure.rotation.y = lerp_angle(figure.rotation.y, atan2(dir.x, dir.z), 1.0 - exp(-11.0 * delta))
	if is_on_floor() and _speed > 0.4:
		_stride += _speed * delta
		if _stride > (1.28 if _speed > 3.6 else 0.78):
			_stride = 0.0
			_step(ice)
	if global_position.y < world.terrain.height(position.x, position.z) - 6.0:
		place(safe_position, figure.rotation.y)
	_check_ice(delta, ice)


func _step(ice: bool) -> void:
	_foot = -_foot
	var surface := "ice" if ice else "snow"
	if not ice and global_position.y > world.terrain.height(position.x, position.z) + 0.25:
		surface = "wood"
	Sound.play_at("step_%s_%d" % [surface, randi() % 5], self, -7.0 if _speed < 3.6 else -4.0, randf_range(0.92, 1.1), 18.0)
	if surface == "snow":
		var d := _prints[_print_i]
		_print_i = (_print_i + 1) % PRINTS
		var side := figure.global_basis.x * 0.075 * _foot
		var at := global_position + side
		var up := world.terrain.normal(at.x, at.z)
		d.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, figure.rotation.y), world.terrain.on_ground(at.x, at.z))
		d.visible = true


func _check_ice(delta: float, ice: bool) -> void:
	if not ice or not controls or world.thin_ice_at(global_position) < 0:
		_ice_t = maxf(_ice_t - delta * 0.7, 0.0)
		return
	var before := _ice_t
	_ice_t += delta * (1.35 if _speed > 3.6 else 1.0)
	for mark: float in [0.02, 0.55, 1.0]:
		if before < mark and _ice_t >= mark:
			Sound.play("ice_crack_%d" % (randi() % 2), -3.0, randf_range(0.85, 1.15))
	if _ice_t > 1.45:
		_ice_t = 0.0
		Sound.play("ice_break")
		fell_through_ice.emit()


func ice_strain() -> float:
	return clampf(_ice_t / 1.45, 0.0, 1.0)


func _process(delta: float) -> void:
	var k := 1.0 if _speed < 0.15 else 0.0
	var blend := clampf(_speed / WALK, 0.0, 1.0) + clampf((_speed - WALK) / (RUN - WALK), 0.0, 1.0)
	_tree.set("parameters/move/blend_position", blend)
	_tree.set("parameters/pace/scale", 1.0 if k > 0.0 else clampf(_speed / lerpf(1.55, 4.1, clampf(blend - 1.0, 0.0, 1.0)), 0.7, 1.7))
	_hold = move_toward(_hold, 1.0 if has_lantern else 0.0, delta * 3.0)
	_tree.set("parameters/hold/blend_amount", _hold)

	var focus := global_position + Vector3.UP * 1.18
	_pivot.global_position = _pivot.global_position.lerp(focus, 1.0 - exp(-14.0 * delta))
	_pivot.rotation = Vector3(pitch, yaw, 0)
	_arm.position = Vector3(0.28, 0, 0)
	camera.fov = lerpf(camera.fov, 62.0 + 5.0 * clampf((_speed - WALK) / 3.0, 0.0, 1.0), 1.0 - exp(-4.0 * delta))
	camera.h_offset = ice_strain() * 0.02 * sin(Time.get_ticks_msec() * 0.05)

	_update_lantern(delta)
	_update_flame(delta)
	_pick_t -= delta
	if _pick_t <= 0.0:
		_pick_t = 0.1
		_pick()
	_breath_t -= delta * (1.8 if _speed > 3.6 else 1.0)
	if _breath_t < 0.0:
		_breath_t = 3.1
		_breath.restart()


func _update_lantern(delta: float) -> void:
	if not has_lantern:
		RenderingServer.global_shader_parameter_set("lantern_range", 0.0)
		return
	var hand := _hand.global_position + _hand.global_basis.y * 0.045
	# A damped pendulum driven by the hand's motion
	var v := (hand - _last_hand) / maxf(delta, 0.001) if _last_hand != Vector3.ZERO else Vector3.ZERO
	_last_hand = hand
	if v.length() > 20.0:
		v = Vector3.ZERO
	var local := figure.global_basis.inverse() * v
	_swing_v += (Vector2(-local.z, local.x).limit_length(6.0) * 1.7 - _swing * 42.0 - _swing_v * 3.6) * minf(delta, 0.03)
	_swing = (_swing + _swing_v * minf(delta, 0.03)).limit_length(0.6)
	_lantern.global_transform = Transform3D(Basis(Vector3.UP, figure.global_rotation.y) * Basis.from_euler(Vector3(-_swing.x, 0, _swing.y)), hand)
	_flare = move_toward(_flare, 0.0, delta * 1.5)
	_flare_ready -= delta
	var t := Time.get_ticks_msec() * 0.001
	var gutter := 1.0 if flame > 0.25 else 0.75 + 0.25 * sin(t * 31.0) * sin(t * 17.0)
	var flick := (1.0 + 0.05 * sin(t * 12.0) * sin(t * 7.1)) * gutter
	var level := 0.22 + 0.78 * sqrt(maxf(flame, 0.0))
	_light.light_energy = (1.15 * level + _flare * 5.0) * flick
	_light.omni_range = 4.0 + 7.5 * level + _flare * 7.0
	_fire.scale = Vector3.ONE * (0.55 + 0.55 * level + _flare * 0.6)
	RenderingServer.global_shader_parameter_set("lantern_pos", _light.global_position)
	RenderingServer.global_shader_parameter_set("lantern_range", _light.omni_range)


func _update_flame(delta: float) -> void:
	safe = false
	for f: Fire in get_tree().get_nodes_in_group("safe_light"):
		if f.global_position.distance_to(global_position + Vector3.UP) < f.safe_radius:
			safe = true
			break
	if not has_lantern or not controls:
		wisp_drain = 0.0
		return
	if safe:
		flame = minf(flame + delta * 0.38, 1.0)
		if is_on_floor() and not world.on_ice(global_position):
			safe_position = global_position
	else:
		flame -= (cold + wisp_drain) * delta
	wisp_drain = 0.0
	if flame <= 0.0:
		flame = 0.0
		flame_out.emit()


func _pick() -> void:
	target = null
	if not controls:
		return
	var best := 1e9
	for i: Interactable in get_tree().get_nodes_in_group("interactable"):
		if not i.enabled or not i.is_visible_in_tree():
			continue
		var d := i.global_position - (global_position + Vector3.UP * 0.6)
		var flat := Vector2(d.x, d.z).length()
		if flat > i.reach or absf(d.y) > 2.2:
			continue
		var facing := figure.global_basis.z.dot(d.normalized())
		var score := flat - facing * 0.6
		if score < best:
			best = score
			target = i
