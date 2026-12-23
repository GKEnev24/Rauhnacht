extends Node3D
## Development only. view.tscn -- mood=night out=prefix at=x,y,z,tx,ty,tz;...   (y values are above ground)
func _ready() -> void:
	var a := {}
	for s in OS.get_cmdline_user_args():
		a[s.get_slice("=", 0)] = s.get_slice("=", 1)
	var t0 := Time.get_ticks_msec()
	var v := Valley.new()
	add_child(v)
	print("valley ", Time.get_ticks_msec() - t0, " ms")
	var atm := Atmosphere.new()
	add_child(atm)
	atm.set_mood(a.get("mood", "night"), 0.0)
	for x: String in a.get("off", "").split(","):
		match x:
			"ssil": atm.env.ssil_enabled = false
			"ssao": atm.env.ssao_enabled = false
			"ssr": atm.env.ssr_enabled = false
			"vol": atm.env.volumetric_fog_enabled = false
			"msaa": get_viewport().msaa_3d = Viewport.MSAA_DISABLED
			"msaa2": get_viewport().msaa_3d = Viewport.MSAA_2X
			"nosdfgi", "": pass
			"sdfgi":
				atm.env.sdfgi_enabled = true
				atm.env.sdfgi_use_occlusion = true
				atm.env.sdfgi_read_sky_light = false
				atm.env.sdfgi_energy = 1.6
			"shadow": atm._moon.shadow_enabled = false
			"trees": v.find_children("*", "MultiMeshInstance3D", true, false).map(func(m: Node) -> void: m.visible = false)
	var cam := Camera3D.new()
	cam.fov = float(a.get("fov", "62"))
	atm.film = float(a.get("film", "0"))
	cam.far = 8000
	add_child(cam)
	if a.has("who"):
		var i := 0
		for w: String in a.who.split(","):
			var p := Person.create(w)
			add_child(p)
			p.play(a.get("anim", "stance"))
			var f: PackedStringArray = a.at.split(";")[0].split(",")
			p.position = v.terrain.ground(Vector3(float(f[3]) + i * 1.6, 0, float(f[5])))
			p.look_at(Vector3(float(f[0]), p.position.y, float(f[2])), Vector3.UP, true)
			i += 1
	var k := 0
	for shot: String in a.at.split(";"):
		var f := shot.split(",")
		var g := func(i: int) -> Vector3: return v.terrain.ground(Vector3(float(f[i]), 0, float(f[i + 2]))).max(Vector3(-INF, 0, -INF)) + Vector3.UP * float(f[i + 1])
		cam.position = g.call(0)
		cam.look_at(g.call(3))
		for q in 45:
			await get_tree().process_frame
		var u := Time.get_ticks_usec()
		for q in 30:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		print("shot %d: %.1f ms, %d draws, %.1fM tris" % [k, (Time.get_ticks_usec() - u) / 30000.0, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1e6])
		get_viewport().get_texture().get_image().save_jpg("%s%d.jpg" % [a.out, k], 0.88)
		k += 1
	print("vram ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576, " MB")
	get_tree().quit()
