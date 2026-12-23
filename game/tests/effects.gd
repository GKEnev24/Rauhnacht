extends Node3D
## Development only. Pictures of effects from near by: ice teeth, a camp fire, blood on clothes, Perchta. effects.tscn -- out=prefix
var v := Valley.new()
var air := Atmosphere.new()
var cam := Camera3D.new()
var n := 0
var out := ""


func _ready() -> void:
	for s in OS.get_cmdline_user_args():
		if s.begins_with("out="):
			out = s.get_slice("=", 1)
	get_tree().current_scene = self
	add_child(v)
	add_child(air)
	add_child(cam)
	cam.far = 8000
	cam.make_current()
	air.set_mood("night", 0.0)
	var at := v.terrain.ground(Vector3(-3, 0, 330))
	Fx.spikes(self, at, 2.6, 12, "ice_clear", 3.0)
	await shot(at + Vector3.UP * 0.6, Vector3(0.6, 1.0, 4.6), 40)
	await get_tree().create_timer(4.0).timeout
	Fire.make(self, at, 0.8, 3.0, 12.0, true, true)
	await shot(at + Vector3.UP * 0.6, Vector3(0.5, 0.9, 3.4), 50)
	var i := 0
	for w: String in ["matthias", "matthias", "hanne", "perchta"]:
		var p := Person.create(w)
		add_child(p)
		p.position = v.terrain.ground(at + Vector3(i * 1.1 - 1.6, 0, 1.6))
		p.play("idle")
		p.gore = [0.25, 0.8, 0.5, 0.0][i]
		i += 1
	await shot(at + Vector3(0, 1.0, 1.6), Vector3(0, 0.3, 3.4), 40)
	get_tree().quit()


func shot(to: Vector3, off: Vector3, wait: int) -> void:
	cam.global_position = to + off
	cam.look_at(to)
	for i in wait:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s%02d.jpg" % [out, n], 0.92)
	n += 1
