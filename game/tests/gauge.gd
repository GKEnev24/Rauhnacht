extends Node
## What the picture costs: stands at a few places, measures the graphics card's time for one frame, and again with one thing switched off at a time.
## godot --path game --resolution 1920x1080 res://tests/gauge.tscn -- --sandbox --mission=1 --step=1 [parts] [at=x,z,yaw;x,z,yaw...] [room=mine]   (with a room, x and z count from its door)

const PLACES := {"village": Vector3(12, 330, 0.3), "forest": Vector3(-150, 205, 2.0), "home": Vector3(41, 570, 0.4), "lake": Vector3(200, 40, -1.2)}
var main: Main


func _ready() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().create_timer(3.0).timeout
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var parts := OS.get_cmdline_user_args().has("parts")
	var places := PLACES
	var room := ""
	for q in OS.get_cmdline_user_args():
		if q.begins_with("at="):
			places = {}
			for one in q.substr(3).split(";"):
				var v := one.split_floats(",")
				places["at" if places.is_empty() else "at%d" % places.size()] = Vector3(v[0], v[1], v[2])
		elif q.begins_with("room="):
			room = q.substr(5)
	for n: String in places:
		var p: Vector3 = places[n]
		if room:
			await main.story.into(room, p.x, p.y, p.z)
		else:
			main.story.stage(main.valley.terrain.ground(Vector3(p.x, 0, p.y)) + Vector3.UP * 0.2, p.z)
		await get_tree().create_timer(2.5).timeout
		main.player.yaw = p.z + PI
		if OS.get_cmdline_user_args().has("ember"):
			main.player.ember = 9.0
		print("%-10s %s" % [n, await _read(vp)])
		if OS.get_cmdline_user_args().has("shots"):
			get_viewport().get_texture().get_image().save_jpg("res://../.tools/v5/gauge_%s.jpg" % (room + n))
		if parts:
			await _parts(vp)
	var info := {"video MB": RenderingServer.RENDERING_INFO_VIDEO_MEM_USED, "textures MB": RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED, "buffers MB": RenderingServer.RENDERING_INFO_BUFFER_MEM_USED}
	for k: String in info:
		print(k, " ", RenderingServer.get_rendering_info(info[k]) / 1048576)
	if OS.get_cmdline_user_args().has("textures"):
		_textures("res://assets")
	for k: String in ["CANVAS", "MESH", "SURFACE", "DRAW", "SPECIALIZATION"]:
		print("pipelines %s %d" % [k, Performance.get_monitor(ClassDB.class_get_integer_constant("Performance", "PIPELINE_COMPILATIONS_" + k))])
	var out := []
	OS.execute("powershell", ["-NoProfile", "-Command", "$p = Get-Process -Id %d; '{0:n0} MB in use, {1:n0} MB reserved' -f ($p.WorkingSet64/1MB), ($p.PrivateMemorySize64/1MB)" % OS.get_process_id()], out)
	print("memory ", String(out[0]).strip_edges(), ", engine ", OS.get_static_memory_usage() / 1048576, " MB")
	Game.leave()


func _read(vp: RID) -> String:
	var gpu := 0.0
	var cpu := 0.0
	var from := Time.get_ticks_usec()
	for i in 90:
		await get_tree().process_frame
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp) / 90.0
		cpu += (RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu()) / 90.0
	return "gpu %5.2f ms  cpu %5.2f ms  fps %4d  draws %5d  triangles %5.2f M" % [gpu, cpu, 90e6 / (Time.get_ticks_usec() - from), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1e6]


func _parts(vp: RID) -> void:
	var env: Environment = main.air.env
	var v := get_viewport()
	var only := []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = Array(a.trim_prefix("only=").split(","))
	var tests := {
		"msaa": func(on: bool) -> void: v.msaa_3d = Viewport.MSAA_4X if on else Viewport.MSAA_DISABLED,
		"ssao": func(on: bool) -> void: env.ssao_enabled = on,
		"ssil": func(on: bool) -> void: env.ssil_enabled = on,
		"ssr": func(on: bool) -> void: env.ssr_enabled = on,
		"volumetric": func(on: bool) -> void: env.volumetric_fog_enabled = on,
		"soft 2": func(on: bool) -> void: RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM if on else RenderingServer.SHADOW_QUALITY_SOFT_LOW),
		"penumbra": func(on: bool) -> void: main.air._moon.light_angular_distance = 0.5 if on else 0.0,
		"blend splits": func(on: bool) -> void: main.air._moon.directional_shadow_blend_splits = on,
		"fill+rim+bounce": func(on: bool) -> void:
			for l: Light3D in [main.air._fill, main.air._rim, main.air._bounce]:
				l.visible = on,
		"near trees": func(on: bool) -> void: main.valley.find_children("*", "Forest", true, false)[0]._reach = Forest.REACH[2] if on else [8.0, 60.0, 0.0, 95.0],
		"moon shadow": func(on: bool) -> void: main.air._moon.shadow_enabled = on,
		"glow": func(on: bool) -> void: env.glow_enabled = on,
		"lens": func(on: bool) -> void: main.air._lens.visible = on,
		"snow": func(on: bool) -> void: main.air._flakes.visible = on,
		"cover": func(on: bool) -> void: main.valley.find_children("*", "Cover", true, false)[0].process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED; main.valley.find_children("*", "Cover", true, false)[0].visible = on,
		"terrain": func(on: bool) -> void: main.valley.terrain.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED; main.valley.terrain.visible = on,
		"trees+rocks": func(on: bool) -> void:
			for m: Node in main.valley.get_children():
				if m is MultiMeshInstance3D or m is Forest:
					m.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
					m.visible = on,
		"scale 0.77": func(on: bool) -> void: v.scaling_3d_scale = 1.0 if on else 0.77,
	}
	for k: String in tests:
		if not only.is_empty() and not k in only:
			continue
		tests[k].call(false)
		for i in 8:
			await get_tree().process_frame
		print("   without %-12s %s" % [k, await _read(vp)])
		tests[k].call(true)
		for i in 4:
			await get_tree().process_frame


## Every picture that is on the graphics card now.
func _textures(dir: String) -> void:
	for d in DirAccess.get_directories_at(dir):
		_textures(dir.path_join(d))
	for f in DirAccess.get_files_at(dir):
		var path := dir.path_join(f)
		if f.get_extension() in ["jpg", "png"] and ResourceLoader.has_cached(path):
			var t: Texture2D = load(path)
			if t is CompressedTexture2D:
				print("tex %6d KB %5dx%-5d %2d %s" % [Image.create_empty(t.get_width(), t.get_height(), true, t.get_format()).get_data_size() / 1024, t.get_width(), t.get_height(), t.get_format(), path])
