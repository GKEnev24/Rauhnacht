class_name Hush
extends Node3D
## The silence itself, at the top of the mountain.

var _dissolve := 1.0


static func make(parent: Node3D) -> Hush:
	var h := Hush.new()
	parent.add_child(h)
	h.add_child(Assets.spawn("characters/hush"))
	Assets.set_param(h, "lit", 1.0)
	h._set_dissolve(1.0)
	return h


func _set_dissolve(v: float) -> void:
	_dissolve = v
	visible = v < 0.99
	Assets.set_param(self, "dissolve", v)


func fade_to(v: float, seconds: float) -> void:
	await create_tween().tween_method(_set_dissolve, _dissolve, v, seconds).finished


func warm(seconds: float) -> void:
	await create_tween().tween_method(func(v: float) -> void: Assets.set_param(self, "warm", v), 0.0, 1.0, seconds).finished


func _process(_d: float) -> void:
	var t := Time.get_ticks_msec() * 0.001
	get_child(0).position.y = 0.10 * sin(t * 0.8)
	get_child(0).rotation.z = 0.03 * sin(t * 0.5)
