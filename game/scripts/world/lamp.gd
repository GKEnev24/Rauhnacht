class_name Lamp
extends Node3D
## One of the valley's lamps, or a mountain brazier. Lighting one makes a safe, warm place.

signal kindled(lamp: Lamp)

var id := ""
var brazier := false
var fire: Fire
var use: Interactable
var lit: bool:
	get:
		return fire.lit


static func make(parent: Node3D, lamp_id: String, at: Vector3, yaw: float, is_brazier := false) -> Lamp:
	var l := Lamp.new()
	l.id = lamp_id
	l.brazier = is_brazier
	l.position = at
	l.rotation.y = yaw
	parent.add_child(l)
	var model := Assets.spawn("props/brazier" if is_brazier else "village/lamp_post")
	l.add_child(model)
	var spot: Vector3 = model.find_child("flame", true, false).position
	l.fire = Fire.make(l, spot, 3.0 if is_brazier else 1.25, 2.6 if is_brazier else 3.6, 13.0 if is_brazier else 15.0, true)
	l.fire.safe_radius = 6.0 if is_brazier else 7.5
	l.use = Interactable.make(l, "Light the brazier" if is_brazier else "Light the lamp", 2.3, l._kindle, Vector3(0, 0.8, 0.0 if is_brazier else 0.5))
	return l


func _kindle(player: Player) -> void:
	use.enabled = false
	await player.lift_lantern()
	set_lit(true)
	Sound.play_at("lamp_light", fire, 2.0)
	kindled.emit(self)


func set_lit(on: bool, animated := true) -> void:
	use.enabled = not on
	if on:
		fire.ignite(animated)
	else:
		fire.douse()
