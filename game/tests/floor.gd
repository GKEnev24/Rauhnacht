extends Node3D
## The daughter in the doorway of the house: is the floor where her soles are? floor.tscn -- --sandbox out=<absolute prefix>
func _ready() -> void:
	var v := Valley.new()
	add_child(v)
	var sky := Atmosphere.new()
	add_child(sky)
	sky.set_mood("night", 0.0)
	var cam := Camera3D.new()
	add_child(cam)
	cam.global_position = Valley.HOME + Vector3(1.3, 1.4, 1.0)
	cam.look_at(Valley.HOME + Vector3(0, 0.6, -1.5))
	cam.make_current()
	for i in 90:
		await get_tree().physics_frame
	for p: Vector3 in [Vector3(40, Valley.HOME.y, 598.5), Vector3(40, Valley.HOME.y, 597), v.terrain.ground(Vector3(39.8, 0, 594.5)), v.terrain.ground(Vector3(40, 0, 594.8)), v.terrain.ground(Vector3(40.2, 0, 588.4))]:
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 1.6, p + Vector3.DOWN * 2.0, 1))
		print("FLOOR %s real %.2f" % [p, hit.position.y if not hit.is_empty() else NAN])
	Actor.make(self, "liesl", Vector3(40, Valley.HOME.y, 598.5), PI, "crouch")
	for i in 40:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			get_viewport().get_texture().get_image().save_jpg(a.trim_prefix("out=") + "liesl.jpg", 0.9)
	get_tree().quit()
