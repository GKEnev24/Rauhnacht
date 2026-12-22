extends Node3D
## Development aid: renders the world from given viewpoints.
## godot --path game res://tests/look.tscn -- --sandbox mood lit out.png x,y,z tx,ty,tz [fov] ...


func _ready() -> void:
	var a := Array(OS.get_cmdline_user_args())
	a.erase("--sandbox")
	var w := World.new()
	add_child(w)
	await w.build()
	var cam := Camera3D.new()
	add_child(cam)
	cam.make_current()
	while a.size() >= 5:
		w.atmosphere.current = ""
		w.atmosphere.set_mood(a[0], 0.0)
		var lit: bool = a[1] != "0"
		w.light_village(lit, false)
		w.light_tree(a[1] == "2", 0.0)
		w.light_beacon(a[1] == "2", false)
		w.show_feast(a[1] == "2")
		for l: Lamp in w.lamps.values():
			l.set_lit(lit, false)
		var p := Array(a[3].split(",")).map(func(s: String) -> float: return float(s))
		var q := Array(a[4].split(",")).map(func(s: String) -> float: return float(s))
		cam.position = Vector3(p[0], p[1] + w.terrain.height(p[0], p[2]), p[2])
		cam.look_at(Vector3(q[0], q[1] + w.terrain.height(q[0], q[2]), q[2]))
		cam.fov = 60
		for i in 50:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_jpg(a[2], 0.9)
		print("SHOT ", a[2], " fps ", Engine.get_frames_per_second(), " prims ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), " draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		a = a.slice(5)
	get_tree().quit()
