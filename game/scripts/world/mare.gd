class_name Mare
extends Node3D
## Korbinian's mare. She comes when she is whistled for, carries Matthias, and waits where he leaves her.

const TROT := 6.4
const GALLOP := 13.5
## Metres that one full round of the legs covers.
const STRIDE_ := [2.5, 5.6]
## How high he sits, and how high above the ground the eye of the camera turns.
var seat := 0.90
var high := 2.35

var player: Player
var valley: Valley
var ridden := false
var _coming := false
var _speed := 0.0
var _beat := 0.0
var _run := 0.0
var _graze := 0.0
var _t := 0.0
var _parts: Array[MeshInstance3D] = []


func _ready() -> void:
	for i in 3:
		var m := MeshInstance3D.new()
		m.mesh = Beast.shapes()[["mare", "mare_hair", "mare_tack"][i]]
		m.material_override = Mats.shader(["mare_hide", "mare_hair", "mare_tack"][i], {"part": i})
		m.extra_cull_margin = 1.0
		m.layers = 2
		m.rotation.y = PI # she looks along the way he does
		add_child(m)
		_parts.append(m)


## Whether the ground and the hour allow it.
static func may(p: Player) -> bool:
	return Game.state.mission >= 1 and p.control and p.alive() and not (p.small or p.unarmed or p.run_only or p.hushed) and p.global_position.y > -50.0 and not p.fighting()


## She comes out of the trees at a gallop, or is simply there when nobody can see where she comes from.
func call_to() -> void:
	if ridden:
		return
	Sound.play("whistle", -4.0)
	var gap := global_position.distance_to(player.global_position)
	if not visible or gap > 60.0:
		var from := Paths.hidden(player.global_position, 18.0, 46.0)
		if from == Vector3.INF:
			from = player.global_position - player.forward() * 16.0
		global_position = valley.terrain.ground(from)
	visible = true
	_coming = true


func mount() -> void:
	ridden = true
	_coming = false
	_speed = 0.0
	player.facing = rotation.y
	player.global_position = global_position + Vector3.UP * 0.05
	player.ride(self)
	Sound.play_at("snort", self, -4.0)


## Set down beside her, on the side where there is room.
func leave() -> void:
	ridden = false
	for side: float in [1.0, -1.0]:
		var p := player.global_position + Basis(Vector3.UP, rotation.y).x * side * 0.95
		if Paths.open(p):
			player.global_position = valley.terrain.ground(p) + Vector3.UP * 0.05
			return


## How far the saddle rises and falls; mare.gdshader moves her back the same way.
func bob() -> float:
	return (sin(_beat + 2.0) * 0.085 * _run + sin(_beat * 2.0 + 0.6) * 0.022 * (1.0 - _run)) * smoothstep(0.0, 2.0, _speed)


## By how much he leans with what he sits on.
func tilt() -> Vector2:
	return Vector2.ZERO


## One frame under him: steers towards where he wants to go and returns how fast she goes there.
func carry(want: Vector3, hurry: bool, dt: float) -> Vector3:
	var goal := 0.0
	if want.length() > 0.15:
		var turn := angle_difference(player.facing, atan2(want.x, want.z))
		player.facing += clampf(turn, -1.0, 1.0) * dt * lerpf(2.9, 1.5, _speed / GALLOP)
		goal = (GALLOP * (1.12 if Game.has("y1") else 1.0) if hurry else TROT * want.length()) * lerpf(1.0, 0.45, clampf(absf(turn) / 2.0, 0.0, 1.0))
	# Uphill she is slower, and nothing solid is ridden through
	var ahead := valley.terrain.ground(global_position + player.forward() * 2.5).y - global_position.y
	goal *= clampf(1.0 - maxf(ahead / 2.5 - 0.15, 0.0) * 1.1, 0.25, 1.0)
	if player.is_on_wall():
		_speed = minf(_speed, 2.0)
	_speed = move_toward(_speed, goal, dt * (5.0 if goal > _speed else 7.5))
	return player.forward() * _speed


func _physics_process(dt: float) -> void:
	if not visible:
		return
	_t += dt
	if ridden:
		global_position = player.global_position
		rotation.y = player.facing
	else:
		_alone(dt)
	var there := valley.terrain
	if global_position.y > -50.0:
		var f := Basis(Vector3.UP, rotation.y).z
		var slope := atan2(there.height(global_position.x + f.x, global_position.z + f.z) - there.height(global_position.x - f.x, global_position.z - f.z), 2.0)
		rotation.x = lerp_angle(rotation.x, -slope * 0.8, 1.0 - exp(-6.0 * dt))
	_run = move_toward(_run, smoothstep(6.8, 9.5, _speed), dt * 2.5)
	var before := _beat
	_beat += dt * _speed / lerpf(STRIDE_[0], STRIDE_[1], _run) * TAU
	_graze = move_toward(_graze, 1.0 if not ridden and not _coming and fposmod(_t, 17.0) > 8.0 else 0.0, dt * 0.6)
	for m in _parts:
		m.set_instance_shader_parameter("beat", _beat)
		m.set_instance_shader_parameter("run", _run)
		m.set_instance_shader_parameter("moving", smoothstep(0.0, 2.0, _speed))
		m.set_instance_shader_parameter("graze", _graze)
	if _speed > 0.5 and int(before / PI) != int(_beat / PI):
		var side := Basis(Vector3.UP, rotation.y).x * (0.15 if int(_beat / PI) % 2 else -0.15)
		valley.terrain.press(global_position + side, 0.10, 0.9, Basis(Vector3.UP, rotation.y).z, 1.3)
		Sound.play_at("hoof", self, -9.0 + 6.0 * _run, randf_range(0.92, 1.08))
		if _run > 0.5:
			Fx.kick(get_parent(), global_position + side, Basis(Vector3.UP, rotation.y).z)


func _alone(dt: float) -> void:
	var d := (player.global_position - global_position) * Vector3(1, 0, 1)
	if d.length() > 260.0:
		visible = false
		_coming = false
	var goal := 0.0
	if _coming:
		if d.length() < 3.2:
			_coming = false
		else:
			var to := (Paths.toward(global_position, player.global_position) - global_position) * Vector3(1, 0, 1)
			rotation.y = rotate_toward(rotation.y, atan2(to.x, to.z), dt * 3.0)
			goal = clampf((d.length() - 2.6) * 1.1, 1.2, 11.0)
	_speed = move_toward(_speed, goal, dt * 7.0)
	global_position = valley.terrain.ground(global_position + Basis(Vector3.UP, rotation.y).z * _speed * dt)
