extends Node3D
## Development only. Pictures of what moves: people on a slope and in a gale, breath, birds, the hare, chimneys, snow off a bough. alive.tscn -- out=prefix
var v := Valley.new()
var air := Atmosphere.new()
var cam := Camera3D.new()
var n := 0
var out := ""


func _ready() -> void:
	for s in OS.get_cmdline_user_args():
		if s.begins_with("out="):
			out = s.get_slice("=", 1)
	add_child(v)
	add_child(air)
	add_child(cam)
	cam.far = 8000
	cam.make_current()
	air.film = 0.6
	air.set_mood("night", 0.0)
	# A slope: feet, the lean of the soles
	var at := v.terrain.ground(Vector3(-60, 0, 235))
	for i in 900:
		var p := v.terrain.ground(Vector3(-200 + (i % 30) * 12, 0, 150 + i / 30 * 9))
		var g := (v.terrain.height(p.x + 1, p.z) - v.terrain.height(p.x - 1, p.z)) / 2.0
		if absf(g) > 0.30 and absf(g) < 0.45 and v.terrain.height(p.x, p.z + 4) < p.y + 0.4 and v.tree_near(p, 6.0) == Vector3.INF:
			at = p
			break
	var row: Array[Person] = []
	for w: String in ["matthias", "hanne", "voss"]:
		var p := Person.create(w)
		add_child(p)
		p.position = v.terrain.ground(at + Vector3(row.size() * 1.3 - 1.3, 0, 0))
		p.play("idle")
		row.append(p)
	await shot(at + Vector3(0, 0.9, 0), Vector3(0.3, 0.3, 3.8), 40)
	for p in row:
		p.play("walk_f")
	await shot(at + Vector3(0, 0.4, 0), Vector3(0.2, 0.0, 2.6), 45)
	# The same people run into a gale
	for w in 2:
		air.set_mood(["blizzard", "night"][w], 0.0)
		for i in 60:
			for p in row:
				p.play("jog_f") if p.current != "jog_f" else null
				p.rotation.y = 0.5
				p.position += p.global_basis.z * 4.2 / 60.0
				p.position = v.terrain.ground(p.position)
			await get_tree().process_frame
		await shot(row[1].position + Vector3.UP * 1.0, Vector3(3.2, 0.5, 0.6), 1)
	for p in row:
		p.queue_free()
	# Face to face, for the breath and the turn of the head
	var sq := v.terrain.ground(Vector3(-3, 0, 326))
	var a := Person.create("ottilie")
	var b := Person.create("korbinian")
	for p: Person in [a, b]:
		add_child(p)
		p.play("idle")
	a.position = sq
	b.position = v.terrain.ground(sq + Vector3(1.6, 0, 0.6))
	a.rotation.y = 1.3
	b.rotation.y = -1.8
	a.gaze = b
	b.gaze = a
	a._lung = 0.0
	b._lung = 0.5
	await shot(sq + Vector3(0.8, 1.5, 0.3), Vector3(-0.3, 0.1, 2.0), 78)
	# Animals
	var life := Life.new()
	life.valley = v
	add_child(life)
	life.set_process(false)
	var field := v.terrain.ground(Vector3(20, 0, 326))
	for i in 5:
		var m := life._body("crow_sit" if i < 3 else "crow_fly", "crow")
		m.scale = Vector3.ONE * 1.25
		m.position = v.terrain.ground(field + Vector3(i * 0.45, 0, sin(i * 2.0) * 0.3)) + Vector3.UP * (0.0 if i < 3 else 0.9)
		m.rotation.y = i * 1.3
		if i >= 3:
			m.set_instance_shader_parameter("moving", 1.0)
			m.set_instance_shader_parameter("beat", i * 2.4)
	for i in 3:
		var m := life._body("hare", "hare")
		m.position = v.terrain.ground(field + Vector3(-0.2 + i * 0.8, 0, 1.2)) + Vector3.UP * 0.05
		m.rotation.y = -PI / 2
		m.set_instance_shader_parameter("moving", float(i > 0))
		m.set_instance_shader_parameter("beat", i * 1.7)
	await shot(field + Vector3(0.9, 0.4, 0.5), Vector3(0, 0.8, 2.8), 30)
	await shot(v.terrain.ground(Vector3(0, 0, 300)) + Vector3.UP * 5.0, Vector3(10, 6, 62), 30)
	await shot(v.terrain.ground(Vector3(24, 0, 288)) + Vector3.UP * 2.2, Vector3(-8, 0.4, 5), 20)
	var t := v.tree_near(v.terrain.ground(Vector3(-120, 0, 224)), 40.0)
	Fx.shed(self, t + Vector3(1.4, 6.0, 1.4))
	await shot(t + Vector3(0.7, 3.0, 0.7), Vector3(5, 0.5, 9), 75)
	get_tree().quit()


func shot(to: Vector3, off: Vector3, wait: int) -> void:
	cam.global_position = to + off
	cam.global_position.y = maxf(cam.global_position.y, v.terrain.height(cam.global_position.x, cam.global_position.z) + 0.25)
	cam.look_at(to)
	for i in wait:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s%02d.jpg" % [out, n], 0.9)
	n += 1
