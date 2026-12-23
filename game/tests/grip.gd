extends Node3D
## Development only: the weapon hand from four sides in several animations. grip.tscn -- who=matthias weapon=axe_2 anims=stance,jog_f out=file.jpg
func _ready() -> void:
	var a := {"who": "matthias", "weapon": "axe_2", "anims": "stance,idle,jog_f,sprint", "out": "grip.jpg", "up": "0.2"}
	for s in OS.get_cmdline_user_args():
		a[s.get_slice("=", 0)] = s.get_slice("=", 1)
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.25, 0.27, 0.3)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.8, 0.85, 1.0)
	e.ambient_light_energy = 0.7
	var we := WorldEnvironment.new()
	we.environment = e
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 35, 0)
	sun.light_energy = 1.6
	add_child(sun)
	var f := Fighter.new()
	add_child(f)
	f.setup(a.who)
	f.arm(a.weapon, float(a.up))
	var cam := Camera3D.new()
	cam.near = 0.02
	add_child(cam)
	var list: PackedStringArray = a.anims.split(",")
	var sheet := Image.create(400 * 4, 400 * list.size(), false, Image.FORMAT_RGB8)
	for i in list.size():
		f.person.play(list[i], 0.0)
		f.person.player.seek(0.35, true)
		f.person.player.pause()
		for k in 4:
			var h := f.person.bone_position("middle_01_r")
			cam.position = h + Vector3(sin(k * TAU / 4 + 0.5), 0.35, cos(k * TAU / 4 + 0.5)) * 0.42
			cam.fov = 48
			cam.look_at(h)
			for q in 4:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var im := get_viewport().get_texture().get_image()
			var s := im.get_height()
			im = im.get_region(Rect2i((im.get_width() - s) / 2, 0, s, s))
			im.resize(400, 400)
			im.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(im, Rect2i(0, 0, 400, 400), Vector2i(k * 400, i * 400))
	sheet.save_jpg(a.out, 0.9)
	get_tree().quit()
