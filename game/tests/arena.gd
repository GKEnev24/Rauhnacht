extends Node3D
## Development only. A bot fights in the valley. arena.tscn -- foes=reaver,runner axe=1 out=prefix time=40 [pin: walls a boss in and stands behind the wall] [skills=b1,..] [abilities=chain,..]
var p: Player
var v: Valley
var a := {}
var log_t := 0.0
func _ready() -> void:
	for s in OS.get_cmdline_user_args():
		a[s.get_slice("=", 0)] = s.get_slice("=", 1)
	Game.state.axe = int(a.get("axe", "1"))
	if a.has("skills"): Game.state.skills = Array(a.skills.split(","))
	if a.has("abilities"): Game.state.abilities = Array(a.abilities.split(","))
	v = Valley.new()
	add_child(v)
	var atm := Atmosphere.new()
	add_child(atm)
	atm.set_mood(a.get("mood", "forest"), 0.0)
	p = Player.new()
	add_child(p)
	p.add_to_group("player")
	p.terrain = v.terrain
	var way := Paths.new()
	way.player = p
	add_child(way)
	Game.settings.difficulty = int(a.get("diff", "1"))
	var c := v.terrain.ground(Vector3(float(a.get("x", "-430")), 0, float(a.get("z", "84"))))
	p.global_position = c + Vector3.UP * 0.2
	p.rest()
	var i := 0
	for k: String in a.foes.split(","):
		var f := Foe.spawn(self, k, v.terrain.ground(c + Vector3(-3 + i * 2.5, 0, -11)) + Vector3.UP * 0.2)
		f.terrain = v.terrain
		f.arena = c if f.boss() else Vector3.INF
		f.arena_r = 24.0
		f.wake()
		i += 1
	if a.has("warn"):
		await _warn(c)
		return
	if a.has("roll"):
		await _roll()
		return
	if a.has("pin"):
		await _pin(c)
		return
	if a.has("ring"):
		await _circle()
		return
	var bot := Bot.new()
	bot.p = p
	add_child(bot)
	var shots := 0
	var secs := float(a.get("time", "40"))
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < secs * 1000.0:
		await get_tree().create_timer(secs / 12.0, true, false, true).timeout
		await RenderingServer.frame_post_draw
		if shots < 9:
			get_viewport().get_texture().get_image().save_jpg("%s%d.jpg" % [a.out, shots], 0.85)
			shots += 1
		var left := get_tree().get_nodes_in_group("fighters").filter(func(f: Fighter) -> bool: return f.team == 1 and f.alive())
		print("%.1fs hp %.0f st %.0f wr %.0f fl %d %s | %s" % [(Time.get_ticks_msec() - start) / 1000.0, p.hp, p.stamina, p.wrath, p.flasks, p.state, left.map(func(f: Fighter) -> String: return "%s %.0f/%.0f %s" % [f.kind, f.hp, f.posture, f.state])])
		if left.is_empty() or not p.alive():
			break
	print("fps ", Engine.get_frames_per_second(), " ", bot.stats)
	get_tree().quit()


## The ground that gives warning, seen as the player sees it: early, half way, about to burst, after.
func _warn(c: Vector3) -> void:
	for f: Node in get_tree().get_nodes_in_group("fighters"):
		if f is Foe:
			f.queue_free()
	for i in 60:
		await get_tree().physics_frame
	var to := -get_viewport().get_camera_3d().global_basis.z
	to = Vector3(to.x, 0, to.z).normalized()
	Fx.warn(p, v.terrain.ground(p.global_position + to * 3.6 + to.cross(Vector3.UP) * 1.4), 1.9, 1.2, Color(1, 0.2, 0.08))
	Fx.warn(p, v.terrain.ground(p.global_position + to * 5.5 - to.cross(Vector3.UP) * 3.0), 2.4, 1.2, Color(0.3, 0.7, 1.4))
	for i in 4:
		await get_tree().create_timer([0.3, 0.4, 0.4, 0.6][i]).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s%d.jpg" % [a.out, i], 0.9)
	get_tree().quit()


## A man who only stands there: how many come at once, and what the others do meanwhile.
func _circle() -> void:
	var most := 0
	var gap := 0.0
	var wide := 0.0
	var n := 0
	var turns := {}
	for i in 1500:
		await get_tree().physics_frame
		p.hp = p.max_hp
		if i < 240:
			continue
		var at := []
		var out := []
		for f: Node in get_tree().get_nodes_in_group("fighters"):
			if f is Foe and f.alive():
				if f.state == "attack":
					at.append(f)
					turns[f.get_instance_id()] = true
				elif not Foe._tokens.has(f):
					out.append(f)
		most = maxi(most, at.size())
		for f: Foe in out:
			gap += f.flat_to(p)
			wide += Vector2(f.velocity.x, f.velocity.z).length()
			n += 1
		if i % 250 == 0:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("%s%d.jpg" % [a.out, i / 250 - 1], 0.88)
	print("RING difficulty %d: at most %d struck at once, %d took turns; the rest stood %.1f m off, moving %.1f m/s" % [Game.settings.difficulty, most, turns.size(), gap / maxi(n, 1), wide / maxi(n, 1)])
	get_tree().quit()


## Two dodges in quick succession: the body has to roll twice, for as long as it travels.
func _roll() -> void:
	for f: Node in get_tree().get_nodes_in_group("fighters"):
		if f is Foe:
			f.queue_free()
	for i in 60:
		await get_tree().physics_frame
	Input.action_press("forward")
	var last := p.global_position
	for i in 110:
		if i in [20, 42]:
			p.press_key("dodge")
		await get_tree().physics_frame
		if i % 4 == 0:
			print("ROLL %.2fs %-6s %s %.2f  %.1f m/s" % [i / 60.0, p.state, p.person.player.current_animation, p.person.player.current_animation_position, p.global_position.distance_to(last) * 15.0])
			last = p.global_position
	get_tree().quit()


## The old trick: get a boss stuck in a corner and hit it, or just stand where it cannot come.
func _pin(c: Vector3) -> void:
	var f: Foe = get_tree().get_nodes_in_group("fighters").filter(func(o: Fighter) -> bool: return o is Foe)[0]
	var at := v.terrain.ground(c + Vector3(0, 0, -8))
	f.global_position = at + Vector3.UP * 0.1
	for w: Array in [[Vector3(0, 0, 2.2), Vector3(7, 5, 0.5)], [Vector3(-3.2, 0, -1), Vector3(0.5, 5, 7)], [Vector3(3.2, 0, -1), Vector3(0.5, 5, 7)]] + ([[Vector3(0, 0, -4), Vector3(7, 5, 0.5)]] if a.pin == "closed" else []):
		var b := StaticBody3D.new()
		var s := CollisionShape3D.new()
		var q := BoxShape3D.new()
		q.size = w[1]
		s.shape = q
		b.add_child(s)
		add_child(b)
		b.global_position = at + w[0]
	var clock := 0.0
	var leaps := 0
	var was := ""
	var next := 0.0
	while clock < 16.0:
		await get_tree().physics_frame
		clock += get_physics_process_delta_time()
		if a.has("hit") and clock > next and f.state != "spring" and f.global_position.distance_to(at) < 3.0:
			next = clock + 0.45
			f.take(p, 12.0, 8.0, {})
		if f.state != was:
			if f.state == "spring":
				leaps += 1
				print("PIN leap at %.1fs" % clock)
			was = f.state
		p.hp = p.max_hp
	print("PIN %s: leaps %d, boss %.1f m from its corner, hp %.0f of %.0f" % [f.kind, leaps, f.global_position.distance_to(at), f.hp, f.max_hp])
	get_tree().quit()
