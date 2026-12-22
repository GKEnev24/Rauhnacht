extends Node3D
## End-to-end test: a bot plays the whole story through the real input, physics and dialogue code.
## godot --path game res://tests/playthrough.tscn -- --sandbox [ending=name|banish] [stars] [from=<step>] [shots=<dir>] [speed=<n>]
## Exits 0 when the credits finish, 1 when the bot gets stuck or anything times out.

const LIMIT := 1500.0  # game seconds

var main: Node3D
var opts := {"ending": "name", "from": "0", "shots": "", "speed": "4"}
var all_stars := false
var grid := AStarGrid2D.new()
var path: PackedVector3Array = []
var goal := Vector3.INF
var time := 0.0
var still := 0.0
var last := Vector3.ZERO
var shot_i := 0
var shot_t := 0.0
var tap := 0.0
var setbacks := 0
var retries := 0
var was_busy := false
var listened := false
var ring_i := 0
var log_step := -1
var frames := 0
var slow := 0.0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "stars":
			all_stars = true
		elif "=" in a:
			opts[a.get_slice("=", 0)] = a.get_slice("=", 1)
	assert(Game.sandbox, "run with --sandbox so the player's save is left alone")
	Engine.time_scale = float(opts.speed)
	Engine.physics_ticks_per_second = int(60 * float(opts.speed))
	Engine.max_physics_steps_per_frame = 64
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	while not main.menu.visible:
		await get_tree().process_frame
	await get_tree().create_timer(3.0).timeout
	_shot("title")
	await get_tree().physics_frame
	_build_grid()
	main.player.flame_out.connect(func() -> void: setbacks += 1)
	main.player.fell_through_ice.connect(func() -> void: _fail("fell through ice on the safe route"))
	for c in main.story.finished.get_connections():
		main.story.finished.disconnect(c.callable)  # the game would go back to its title here
	main.story.finished.connect(_done)
	if int(opts.from) > 0:
		_jump(int(opts.from))
	else:
		main.menu.new_game.emit()


## Start from a later step with the state a player would have there.
func _jump(step: int) -> void:
	main.playing = true
	main.menu.visible = false
	main.player.visible = true
	main.player.set_physics_process(true)
	Game.new_game()
	var st := Game.state
	st.step = step
	var S := Story.Step
	if step > S.HOME: st.lamps.append("home")
	if step > S.VILLAGE: st.lamps.append_array(Story.VILLAGE_LAMPS)
	if step > S.QUESTS:
		st.lamps.append_array(["forest_1", "forest_2", "lake"])
		st.bells = [0, 1, 2]
		for f: String in ["hammer", "music", "met_bram", "met_osric"]:
			st.flags[f] = true
	if step >= S.FEAST:
		st.ending = opts.ending
	var at := {S.CLIMB: Vector2(0, -34), S.ANSELM: Vector2(-4, -154), S.BEACON: Vector2(-2, -166), S.QUESTS: Vector2(8, 14), S.BELLS: Vector2(3, -16)}
	if at.has(step):
		var p: Vector3 = main.world.terrain.on_ground(at[step].x, at[step].y)
		st.pos = [p.x, p.y, p.z]
	main.story.resume()


func _build_grid() -> void:
	var w: World = main.world
	grid.region = Rect2i(-150, -190, 310, 290)
	grid.cell_size = Vector2.ONE
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	var space := get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var s := CylinderShape3D.new()
	s.radius = 0.40
	s.height = 1.0
	q.shape = s
	q.collision_mask = 1
	q.exclude = [w.terrain.get_rid()]
	var open := 0
	for z in range(grid.region.position.y, grid.region.end.y):
		for x in range(grid.region.position.x, grid.region.end.x):
			var c := Vector2i(x, z)
			var g := w.terrain.ground(x, z)
			var y := maxf(w.terrain.height(x, z), w.layout.ice_y)
			var ok: bool = g.a < 0.16 and (w.terrain.normal(x, z).y > 0.76 or y == w.layout.ice_y)
			if ok:
				var p := Vector3(x, y, z)
				for t: Array in w.layout.thin_ice:
					if Vector2(x - t[0], z - t[1]).length() < t[2] + 0.4 and y < 0.0:
						ok = false
				q.transform.origin = p + Vector3.UP * 0.75
				ok = ok and space.intersect_shape(q, 1).is_empty()
			grid.set_point_solid(c, not ok)
			if ok:
				open += 1
				grid.set_point_weight_scale(c, 1.0 + 1.5 * (1.0 - g.r))
	print("grid: %d open cells" % open)


func _process(delta: float) -> void:
	if main == null or not main.playing:
		return
	frames += 1
	time += delta
	shot_t += delta
	if time > LIMIT:
		_fail("time limit")
	var hud: Hud = main.hud
	var p: Player = main.player
	if Game.state.step != log_step:
		log_step = Game.state.step
		print("[%5.0f s] step %s  flame %.2f  setbacks %d" % [time, Story.Step.keys()[log_step], p.flame, setbacks])
		_shot("step%d" % log_step)
	if hud.busy != was_busy:
		was_busy = hud.busy
		if hud.busy:
			get_tree().create_timer(1.4).timeout.connect(_shot.bind("talk"))
	if shot_t > 9.0:
		shot_t = 0.0
		_shot("roam")
	tap -= delta
	if hud.busy:
		_steer(Vector3.ZERO)
		if tap < 0.0:
			tap = 1.5
			if hud._choice.get_child_count() > 0:
				_shot("choice")
				(hud._choice.get_child(1 if opts.ending == "name" else 0) as Button).pressed.emit()
			else:
				_press("advance")
		return
	if not p.controls:
		_steer(Vector3.ZERO)
		still = 0.0
		return
	_drive(p, delta)


func _press(action: String) -> void:
	for on: bool in [true, false]:
		var e := InputEventAction.new()
		e.action = action
		e.pressed = on
		Input.parse_input_event(e)


func _next_goal() -> Vector3:
	var w: World = main.world
	var p: Vector3 = main.player.position
	var st := Game.state
	var out := []
	# Feed the lantern when it runs low, as a player would.
	if all_stars and st.step >= Story.Step.VILLAGE and st.step < Story.Step.ANSELM:
		for i in w.paper_stars.size():
			if not st.stars.has(i) and w.paper_stars[i].position.distance_to(p) < 34.0:
				out.append(w.paper_stars[i].position)
	if st.step == Story.Step.CLIMB:
		for l: Lamp in w.braziers + [w.lamps.mount_1, w.lamps.mount_2]:
			if not l.lit and l.position.distance_to(p) < 24.0 and l.position.z > main.story.people.anselm.position.z:
				out.append(l.use.global_position)
	if st.step == Story.Step.QUESTS:
		for n: String in ["forest_1", "forest_2", "lake"]:
			if not w.lamps[n].lit and w.lamps[n].position.distance_to(p) < 14.0:
				out.append(w.lamps[n].use.global_position)
		if Game.flag("met_osric") and not Game.flag("hammer") and st.bells.size() < 3:
			for i in 3:
				if not st.bells.has(i):
					out.append(w.sleigh_bells[i].position)
	if out.is_empty():
		var g: Variant = main.story._goal()
		if g == null:
			return Vector3.INF
		return g
	return main.story._nearest(out)


func _drive(p: Player, delta: float) -> void:
	var st := Game.state
	if p.position.distance_to(last) > 0.25:
		last = p.position
		still = 0.0
	still += delta
	if still > 7.0:
		retries += 1
		still = 0.0
		goal = Vector3.INF
		if retries > 6:
			_fail("stuck at %s heading for %s" % [p.position, goal])
			return
	if p.wisp_drain > 0.0 and p.flame > 0.3 and tap < 0.0:
		tap = 1.6
		_press("flare")
	if st.step == Story.Step.BELLS and p.position.distance_to(main.world.spot("carillon")) < 6.0:
		_play_bells(p)
		return
	if st.step == Story.Step.BEACON:
		_climb(p)
		return
	if p.target != null and tap < 0.0 and _wanted(p.target):
		tap = 1.0
		_press("interact")
		return
	var g := _next_goal()
	if g == Vector3.INF:
		_steer(Vector3.ZERO)
		return
	if g.distance_to(goal) > 1.0 or path.is_empty():
		goal = g
		_route(p.position, g)
	while path.size() > 1 and _flat(path[0] - p.position) < 0.8:
		path.remove_at(0)
	if not path.is_empty():
		_steer(path[0] - p.position)
		if path.size() == 1 and _flat(path[0] - p.position) < 0.5:
			path.clear()


func _wanted(t: Interactable) -> bool:
	# Skip small talk that does not move the story on.
	if t.prompt.begins_with("Talk to"):
		var n := t.prompt.trim_prefix("Talk to ").to_lower()
		match n:
			"marta": return Game.state.step == Story.Step.MARTA
			"osric": return Game.state.step == Story.Step.QUESTS and (not Game.flag("met_osric") or (Game.flag("hammer") and not Game.flag("osric_done")))
			"bram": return Game.state.step == Story.Step.QUESTS and (not Game.flag("met_bram") or (Game.flag("music") and not Game.flag("bram_done")))
			"anselm": return Game.state.step == Story.Step.ANSELM
		return false
	if t.prompt.begins_with("Approach"):
		return Game.state.bells.size() == 3
	return true


func _flat(v: Vector3) -> float:
	return Vector2(v.x, v.z).length()


func _cell(p: Vector3) -> Vector2i:
	var c := Vector2i(roundi(p.x), roundi(p.z))
	if grid.is_in_boundsv(c) and not grid.is_point_solid(c):
		return c
	for r in range(1, 6):
		for z in range(-r, r + 1):
			for x in range(-r, r + 1):
				var q := c + Vector2i(x, z)
				if grid.is_in_boundsv(q) and not grid.is_point_solid(q):
					return q
	return c


func _route(from: Vector3, to: Vector3) -> void:
	path.clear()
	for c in grid.get_id_path(_cell(from), _cell(to)):
		path.append(Vector3(c.x, 0, c.y))
	if path.is_empty():
		_fail("no route from %s to %s" % [from, to])


func _steer(v: Vector3) -> void:
	var p: Player = main.player
	if _flat(v) > 0.05:
		p.yaw = lerp_angle(p.yaw, atan2(-v.x, -v.z), 0.35)
		var local := Basis(Vector3.UP, p.yaw).inverse() * Vector3(v.x, 0, v.z).normalized()
		Input.action_press("run")
		for a: Array in [["right", local.x], ["left", -local.x], ["back", local.z], ["forward", -local.z]]:
			if a[1] > 0.0:
				Input.action_press(a[0], a[1])
			else:
				Input.action_release(a[0])
	else:
		for a: String in ["run", "right", "left", "back", "forward"]:
			Input.action_release(a)


func _play_bells(p: Player) -> void:
	var s: Story = main.story
	still = 0.0
	if s._ringing:
		_steer(Vector3.ZERO)
		return
	var use: Interactable = s._uses.listen if not listened else s._uses["bell_%d" % Story.TUNE[s._ring]]
	var to := use.global_position + (use.global_basis.z * 0.35) - p.position
	if p.target == use:
		_steer(Vector3.ZERO)
		if tap < 0.0:
			tap = 0.9
			listened = true
			_press("interact")
	else:
		_steer(to)


func _climb(p: Player) -> void:
	# Follow the spiral stair: angles as in tools/blender/build_village.py
	var o: Vector3 = main.world.tower.position
	var d := p.position - o
	var r := _flat(d)
	var a0 := -PI / 2 + 0.32
	var h := d.y / 9.16
	if h < 0.02:
		var foot := o + Vector3(cos(a0 - 0.18) * 5.0, 0, -sin(a0 - 0.18) * 5.0)
		if _flat(foot - p.position) > 0.7 and not (r < 6.3 and d.z > 3.0 and d.x > 0.4):
			_steer(foot - p.position)
			return
	var a := atan2(-d.z, d.x) + 0.22
	_steer(o + Vector3(cos(a) * 4.95, 0, -sin(a) * 4.95) - p.position)


func _shot(name: String) -> void:
	if opts.shots == "" or DisplayServer.get_name() == "headless":
		return
	shot_i += 1
	var im := get_viewport().get_texture().get_image()
	im.resize(960, 540)
	im.save_jpg("%s/%03d_%s.jpg" % [opts.shots, shot_i, name], 0.88)


func _done() -> void:
	set_process(false)
	var ok: bool = Game.state.ending == opts.ending and Game.state.step == Story.Step.DONE
	if int(opts.from) == 0:
		ok = ok and Game.state.lamps.size() == 15 and (not all_stars or Game.state.stars.size() == 10)
	print("%s ending=%s lamps=%d stars=%d setbacks=%d retries=%d game_time=%.0fs" % ["PASS" if ok else "FAIL", Game.state.ending, Game.state.lamps.size(), Game.state.stars.size(), setbacks, retries, time])
	get_tree().quit(0 if ok else 1)


func _fail(why: String) -> void:
	set_process(false)
	_shot("fail")
	print("FAIL %s | step %s flame %.2f pos %s setbacks %d" % [why, Story.Step.keys()[Game.state.step], main.player.flame, main.player.position, setbacks])
	get_tree().quit(1)
