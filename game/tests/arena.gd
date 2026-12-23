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
	if a.has("feel"):
		await call("_feel_" + a.feel)
		get_tree().quit()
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


func _shoot(n: int) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s%d.jpg" % [a.out, n], 0.85)


func _foes() -> Array:
	return get_tree().get_nodes_in_group("fighters").filter(func(f: Fighter) -> bool: return f.team == 1 and f.alive())


## Setting off, running, turning about, stopping, drinking on the way: speeds, and how far the soles slide while they carry him.
func _feel_walk() -> void:
	for f: Node in _foes():
		f.queue_free()
	for i in 40:
		await get_tree().physics_frame
	p.yaw = float(a.get("yaw", "0"))
	var plan := [["walk", Vector2(0, -0.5), false, 1.5], ["jog", Vector2(0, -1), false, 1.6], ["run", Vector2(0, -1), true, 1.6], ["back", Vector2(0, 1), false, 1.4], ["stop", Vector2.ZERO, false, 0.8], ["drink", Vector2(0, 1), false, 1.4]]
	var shot := 0
	for q: Array in plan:
		p.bot = {"on": true, "move": q[1], "sprint": q[2]}
		if q[0] == "drink":
			p.hp = 40.0
			p.press_key("heal")
		var t := 0.0
		var pace := ""
		var slid := 0.0
		var n := 0
		var was := {}
		while t < q[3]:
			await get_tree().physics_frame
			t += 1.0 / 60.0
			if n % 8 == 0:
				pace += "%.1f " % Vector2(p.velocity.x, p.velocity.z).length()
			n += 1
			if t > q[3] * 0.5:
				var lo := minf(p.person.bone_position("foot_l").y, p.person.bone_position("foot_r").y)
				for b: String in ["foot_l", "foot_r"]:
					var at := p.person.bone_position(b)
					if was.has(b) and at.y < lo + 0.02:
						slid = maxf(slid, 0.0) + Vector2(at.x - was[b].x, at.z - was[b].z).length()
					was[b] = at
			if absf(t - (q[3] * 0.75 if q[0] != "drink" else 0.6)) <= 0.00834:
				_shoot(shot)
				shot += 1
		print("%-6s %s | %s | state %s, sole moved %.2f m in %.1f s" % [q[0], pace, p.person.current, p.state, slid, q[3] * 0.5])


## Four of them and a man who only stands there: who strikes when.
func _feel_turns() -> void:
	p.immortal = true
	p.max_hp = 9999.0
	p.hp = 9999.0
	p.toggle_lock()
	var t := 0.0
	var was := {}
	var blows: Array = []
	var most := 0
	var away := 0.0
	var k := 0
	while t < 26.0:
		await get_tree().physics_frame
		t += 1.0 / 60.0
		var n := 0
		for f: Foe in _foes():
			if f.state == "attack":
				n += 1
			if f.state != was.get(f, "") or f._rush and not was.get([f], false):
				if f.state == "attack" or f._rush:
					blows.append("%.1f %s%d %s d %.1f" % [t, f.kind, f.get_index() % 10, "RUSH" if f._rush else f.move.get("anim", ""), f.flat_to(p)])
			was[f] = f.state
			was[[f]] = f._rush
			if not Foe._tokens.has(f):
				away += f.flat_to(p) / 60.0
		most = maxi(most, n)
		if int(t * 60.0) % 170 == 100 and k < 9:
			_shoot(k)
			k += 1
	print("\n".join(blows))
	print("most at once ", most, "; mean distance of those waiting ", away / 26.0 / maxf(_foes().size() - 1, 1))


## Running past them through the trees: do they stay in sight?
func _feel_run() -> void:
	p.immortal = true
	p.max_hp = 9999.0
	p.hp = 9999.0
	var t := 0.0
	var k := 0
	var near_t := 0.0
	p.yaw = float(a.get("yaw", "1.5"))
	while t < 22.0:
		await get_tree().physics_frame
		t += 1.0 / 60.0
		p.bot = {"on": true, "move": Vector2(1.0 if p.is_on_wall() else 0.0, -1), "sprint": true}
		var ds := _foes().map(func(f: Foe) -> float: return f.flat_to(p))
		if ds.min() < 14.0:
			near_t += 1.0 / 60.0
		if int(t * 60.0) % 120 == 0:
			print("%.0f s at %s speed %.1f distances %s cuts %s" % [t, p.global_position.round(), Vector2(p.velocity.x, p.velocity.z).length(), ds.map(func(d: float) -> int: return int(d)), _foes().map(func(f: Foe) -> int: return f._cuts)])
			if k < 9:
				_shoot(k)
				k += 1
	print("someone within 14 m for %.0f of 22 s" % near_t)


## Whether the mark on a boss stays on his body while he strikes.
func _feel_mark() -> void:
	p.immortal = true
	p.max_hp = 9999.0
	p.hp = 9999.0
	for i in 30:
		await get_tree().physics_frame
	p.lock = _foes()[0]
	var far := {}
	var t := 0.0
	var k := 0
	while t < 26.0:
		await get_tree().physics_frame
		t += 1.0 / 60.0
		var f: Foe = _foes()[0]
		var what: String = f.move.get("anim", "") if f.state == "attack" else f.state
		var hips := f.person.bone_position("pelvis")
		var m: Array = far.get_or_add(what, [0.0, 0.0])
		m[0] = maxf(m[0], Vector2(hips.x - p.focus.x, hips.z - p.focus.z).length())
		m[1] = maxf(m[1], Vector2(hips.x - f.global_position.x, hips.z - f.global_position.z).length())
		if f.state == "attack" and f.t > 0.4 and f.t < 0.42 and k < 9:
			_shoot(k)
			k += 1
	for w: String in far:
		print("%-10s mark to hips %.2f m, body to hips %.2f m" % [w, far[w][0], far[w][1]])
