class_name Photo
extends Node3D
## The camera on its own, while everything else stands still: it flies round the place where it was let go, and keeps what it sees.

const REACH := 16.0

var menu: Menu
var hud: Hud
var player: Player
## Where pictures are kept.
var folder := ""
var last := ""
var _lens := Camera3D.new()
var _attr := CameraAttributesPractical.new()
var _before: Camera3D
var _home := Vector3.ZERO
var _yaw := 0.0
var _pitch := 0.0
var _roll := 0.0
var _blur := 0.0
var _words: Control
var _said: Label
var _seen := true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_before = get_viewport().get_camera_3d()
	add_child(_lens)
	_lens.global_transform = _before.global_transform
	_lens.fov = _before.fov
	_lens.near = _before.near
	_lens.far = _before.far
	_lens.attributes = _attr
	var e := _before.global_basis.get_euler()
	_yaw = e.y
	_pitch = e.x
	_home = _lens.global_position
	_lens.make_current()
	hud.visible = false
	player.person.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if folder == "":
		folder = OS.get_system_dir(OS.SYSTEM_DIR_PICTURES).path_join("Rauhnacht") if not Game.sandbox else OS.get_user_data_dir().path_join("pictures_test")


func _exit_tree() -> void:
	if is_instance_valid(_before):
		_before.make_current()
	hud.visible = true


## The keys along the lower edge.
func words() -> Control:
	_words = VBoxContainer.new()
	_words.add_theme_constant_override("separation", 10)
	_said = Look.label("", 24, Look.BONE)
	_said.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_words.add_child(_said)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 26)
	_words.add_child(row)
	for q: Array in [["light", "Take the picture"], ["move", "Move"], ["dodge", "Up"], ["parry", "Down"], ["heavy", "Closer"], ["aim", "Wider"], ["ability_1", "Blur"], ["ability_2", "Tilt"], ["stow", "Hide this"], ["pause", "Back"]]:
		if q[0] in ["ability_1", "ability_2"]:
			var h := Look.hint(q[0], "", 21)
			h.add_child(Look.cap(Look.key({"ability_1": "ability_3", "ability_2": "ability_4"}[q[0]]), 17))
			h.add_child(Look.label(q[1], 21))
			row.add_child(h)
		else:
			row.add_child(Look.hint(q[0], q[1], 21))
	return _words


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		var k: float = 0.0022 * Game.settings.sensitivity * _lens.fov / 62.0
		_turn(-e.relative.x * k, -e.relative.y * k * (-1.0 if Game.settings.invert_y else 1.0))
	elif e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_lens.fov = clampf(_lens.fov * (0.93 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.07), 12.0, 90.0)
	elif e.is_action_pressed("light"):
		take()
	elif e.is_action_pressed("stow"):
		_seen = not _seen
		_words.visible = _seen


func _turn(x: float, y: float) -> void:
	_yaw += x
	_pitch = clampf(_pitch + y, -1.45, 1.45)


func _process(dt: float) -> void:
	var look := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	_turn(-look.x * 1.8 * dt, -look.y * 1.4 * dt * (-1.0 if Game.settings.invert_y else 1.0))
	_lens.fov = clampf(_lens.fov * exp((Input.get_action_strength("aim") - Input.get_action_strength("heavy")) * dt * 0.9), 12.0, 90.0)
	_blur = clampf(_blur + Input.get_axis("ability_3", "ability_1") * dt * 0.6, 0.0, 1.0)
	_roll = clampf(_roll + Input.get_axis("ability_2", "ability_4") * dt * 0.5, -0.8, 0.8)
	var b := Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, _pitch)
	var to := Input.get_vector("left", "right", "forward", "back")
	var go := (b.x * to.x + b.z * to.y + Vector3.UP * Input.get_axis("parry", "dodge")) * dt * (7.0 if Input.is_action_pressed("sprint") else 2.6)
	if go.length() > 0.0:
		_fly(go)
	_lens.global_basis = b * Basis(Vector3.BACK, _roll)
	_attr.dof_blur_far_enabled = _blur > 0.02
	_attr.dof_blur_near_enabled = _blur > 0.02
	if _blur > 0.02:
		var d := _sharp()
		_attr.dof_blur_far_distance = lerpf(_attr.dof_blur_far_distance, d + 0.8, 0.15)
		_attr.dof_blur_far_transition = 2.0 + d * 0.6
		_attr.dof_blur_near_distance = lerpf(_attr.dof_blur_near_distance, maxf(d - 0.9, 0.05), 0.15)
		_attr.dof_blur_near_transition = d * 0.4
		_attr.dof_blur_amount = 0.02 + _blur * 0.16


## Sharp is whoever stands nearest to the middle of the picture, and if nobody does, whatever is there.
func _sharp() -> float:
	var at := _lens.global_position
	var size := get_viewport().get_visible_rect().size
	var best := 0.62
	var d := 0.0
	for n: Node in get_tree().get_nodes_in_group("fighters") + get_tree().get_nodes_in_group("actors") + [player]:
		var o := n as Node3D
		if o == null or not o.is_visible_in_tree() or o.global_position.distance_to(at) > 30.0:
			continue
		var head := o.global_position + Vector3.UP * 1.5
		if _lens.is_position_behind(head):
			continue
		var off := ((_lens.unproject_position(head) - size / 2.0) / size.y).length()
		if off < best:
			best = off
			d = at.distance_to(head)
	if d > 0.0:
		return d
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at, at - _lens.global_basis.z * 60.0, 1))
	return at.distance_to(hit.position) if not hit.is_empty() else 60.0


## Not through walls, not under the snow, and not out of sight of where it began.
func _fly(go: Vector3) -> void:
	var at := _lens.global_position
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + go + go.normalized() * 0.25, 1))
	if not hit.is_empty():
		go = go.slide(hit.normal)
		if not get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + go + go.normalized() * 0.25, 1)).is_empty():
			return
	at = _home + (at + go - _home).limit_length(REACH)
	if at.y > -100.0:
		at.y = maxf(at.y, player.terrain.ground(at).y + 0.2)
	_lens.global_position = at


func take() -> void:
	if not is_processing_unhandled_input():
		return
	set_process_unhandled_input(false)
	menu.visible = false
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	menu.visible = true
	DirAccess.make_dir_recursive_absolute(folder)
	last = folder.path_join("Rauhnacht %s.png" % Time.get_datetime_string_from_system(false, true).replace(":", "."))
	var kept := img.save_png(last) == OK
	Sound.play("piece", -6.0)
	_said.text = "Kept in Pictures, in the folder Rauhnacht" if kept else "The picture could not be saved: %s" % last
	set_process_unhandled_input(true)
