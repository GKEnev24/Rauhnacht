class_name Wisp
extends Node3D
## A scrap of the Hush. It is drawn to a carried flame, shies from lamps, and scatters in a flare.

var player: Player
var anchor: Vector3
var active := true
var _vel := Vector3.ZERO
var _gone := 0.0
var _shown := 0.0
var _seed := randf() * 50.0
var _voice: AudioStreamPlayer3D


static func make(parent: Node3D, at: Vector3, p: Player) -> Wisp:
	var w := Wisp.new()
	w.player = p
	w.anchor = at + Vector3.UP * 1.3
	parent.add_child(w)
	w.global_position = w.anchor
	var m := Assets.spawn("characters/wisp")
	m.scale = Vector3.ONE * 1.25
	w.add_child(m)
	Assets.set_param(m, "lit", 1.0)
	Assets.set_param(m, "dissolve", 1.0)
	w._voice = Sound.emitter("loop_wisp", -40.0, 11.0)
	w.add_child(w._voice)
	p.flared.connect(w._on_flare)
	return w


func _on_flare() -> void:
	if _shown > 0.3 and global_position.distance_to(player.global_position) < 8.5:
		_gone = 14.0
		_vel = (global_position - player.global_position).normalized() * 7.0
		Sound.play_at("wisp_fade", self, 0.0, randf_range(0.9, 1.15))


func _process(delta: float) -> void:
	_gone -= delta
	var here := active and _gone < 0.0
	var to := player.global_position + Vector3.UP * 0.9 - global_position
	var dist := to.length()
	if dist > 45.0 and _shown <= 0.0:
		return
	_shown = move_toward(_shown, 1.0 if here else 0.0, delta * (0.8 if here else 2.4))
	visible = _shown > 0.01
	Assets.set_param(self, "dissolve", 1.0 - _shown * 0.93)
	_voice.volume_db = linear_to_db(maxf(_shown * 0.55, 0.0001))
	if not visible:
		if not here:
			global_position = global_position.lerp(anchor, delta)
		return
	var t := Time.get_ticks_msec() * 0.001 + _seed
	var hunting := player.controls and player.has_lantern and not player.safe and dist < 10.0 and anchor.distance_to(player.global_position) < 22.0
	var goal := anchor + Vector3(sin(t * 0.31) * 3.0, sin(t * 0.9) * 0.3, cos(t * 0.27) * 3.0)
	if hunting:
		var orbit := Vector3(sin(t * 1.1), 0.12 * sin(t * 2.0), cos(t * 1.1)) * 1.25
		goal = player.global_position + Vector3.UP * 0.9 + orbit
	var pull := (goal - global_position).limit_length(1.0) * (2.35 if hunting else 1.0)
	for f: Fire in get_tree().get_nodes_in_group("safe_light"):
		var away := global_position - f.global_position
		if away.length() < f.safe_radius + 1.0:
			pull += away.normalized() * 4.0
	_vel = _vel.lerp(pull, 1.0 - exp(-2.2 * delta))
	global_position += _vel * delta
	global_position.y = maxf(global_position.y, player.world.terrain.height(global_position.x, global_position.z) + 0.8)
	if hunting and dist < 2.4:
		player.wisp_drain = minf(player.wisp_drain + 0.055, 0.11)
	var look := to if hunting else _vel
	rotation.y = lerp_angle(rotation.y, atan2(look.x, look.z), 1.0 - exp(-4.0 * delta))
