extends Node3D
## Development only. A bot fights in the valley. arena.tscn -- foes=reaver,runner axe=1 out=prefix time=40 [skills=b1,..] [abilities=chain,..]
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
