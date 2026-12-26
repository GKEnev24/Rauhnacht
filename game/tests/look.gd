extends Node3D
## Development only. look.tscn -- people=a,b anim=stance out=file.png [face]
func _ready() -> void:
	var a := {}
	Person.icy = false
	for s in OS.get_cmdline_user_args():
		a[s.get_slice("=", 0)] = s.get_slice("=", 1)
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.05, 0.06, 0.09)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.45, 0.55, 0.8)
	e.ambient_light_energy = 0.35
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.ssao_enabled = true
	e.glow_enabled = true
	var we := WorldEnvironment.new()
	we.environment = e
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-28, 25, 0)
	sun.light_color = Color(1, 0.85, 0.68)
	sun.light_energy = 1.7
	sun.shadow_enabled = true
	add_child(sun)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-20, 200, 0)
	rim.light_color = Color(0.55, 0.7, 1)
	rim.light_energy = 1.6
	add_child(rim)
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	fl.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.09, 0.09, 0.10)
	fl.material_override = fm
	add_child(fl)
	var names: PackedStringArray = a.people.split(",")
	var gap := 1.15
	var close: bool = a.has("face")
	var cam := Camera3D.new()
	add_child(cam)
	var i := 0
	var heads: Array[Person] = []
	for n in names:
		var p := Person.create(n)
		add_child(p)
		p.position.x = (i - (names.size() - 1) / 2.0) * gap
		if a.has("hold"):
			p.hold(Mats.weapon(a.hold.split(",")[i]), "r", 0.2, p.skeleton.motion_scale)
		# One pose for all, or one for each, as anim@second
		var poses: PackedStringArray = a.get("anim", "idle").split(",")
		var q := poses[i % poses.size()]
		p.play(q.get_slice("@", 0), 0.0)
		p.player.seek(float(q.get_slice("@", 1)) if "@" in q else float(a.get("t", "0.4")), true)
		p.player.speed_scale = 0.0 if a.has("still") else 1.0
		p.rotation.y = float(a.get("turn", "0"))
		heads.append(p)
		i += 1
	for k in 30:
		await get_tree().process_frame
	if close:
		var strip: Image
		for k in heads.size():
			var h := heads[k].bone_position("head")
			cam.position = h + (Vector3(0.45, 0.08, 1.35) if not a.has("zoom") else heads[k].global_basis * Vector3(1.4 * sin(float(a.get("turn", "0.35"))), -0.02, 1.4 * cos(float(a.get("turn", "0.35")))))
			cam.fov = 28 if not a.has("zoom") else 13.5
			heads[k].gaze = cam.position
			cam.look_at(h + Vector3(0, 0.05 + 0.02 * float(a.has("zoom")), 0.03))
			await get_tree().create_timer(1.3).timeout
			await RenderingServer.frame_post_draw
			var im := get_viewport().get_texture().get_image()
			var s := im.get_height()
			im = im.get_region(Rect2i((im.get_width() - s) / 2, 0, s, s))
			var px := int(a.get("size", "460"))
			im.resize(px, px, Image.INTERPOLATE_LANCZOS)
			if strip == null:
				strip = Image.create(px * mini(4, heads.size()), px * ceili(heads.size() / 4.0), false, im.get_format())
			strip.blit_rect(im, Rect2i(0, 0, px, px), Vector2i(k % 4 * px, k / 4 * px))
		strip.save_jpg(a.out, 0.88)
	else:
		cam.position = Vector3(0.5, 1.45, 7.0)
		cam.fov = 20
		cam.look_at(Vector3(0, 1.08, 0))
		for q in 8:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg(a.out, 0.88)
	get_tree().quit()
