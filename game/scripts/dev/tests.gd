class_name Tests
## Development only: starts at any mission and plays it unattended. main.tscn -- --sandbox --mission=3 --step=0 --bot [--fast] [--only] [--shots=dir/]

static func prepare(a: Dictionary) -> void:
	var m := int(a.mission)
	var s := Game.state
	s.mission = m
	s.step = int(a.get("step", "0"))
	s.axe = [1, 1, 2, 2, 3, 3, 3, 3, 3, 3, 3, 4, 4, 4, 4, 4, 4, 4, 4, 5, 5, 5, 5, 5][m]
	s.shrines = [1] if m >= 2 else []
	if m >= 5:
		s.shrines = [1, 2, 4]
	s.level = 1 + m
	s.skills = ["r1", "b1", "r2", "b2", "w1", "r3", "b3", "r4", "w2", "b4", "r5", "w3", "b5", "w4", "r6", "b6", "w5", "w6"].slice(0, mini(m, 18))
	s.abilities = Rules.ABILITY_ORDER.slice(0, 0 if m < 3 else (1 if m == 3 else (2 if m < 8 else (3 if m < 15 else 4))))
	var start: Array = [[41, 586], [40, 588], [12, 312], [-420, 70], [-466, -222], [152, 50], [-414, 252], [128, 60], [345, 15], [112, 306], [-14, 306], [0, 312], [4, 306], [8, 300], [16, 292], [30, -552], [31, 556], [34, -546], [12, 262], [2, 310], [0, 300], [-3, 274], [-430, 452], [-430, 452]][m]
	s.pos = [start[0], 0.0, start[1]]
	if a.has("at"):
		s.pos = [float(a.at.get_slice(",", 0)), 0.0, float(a.at.get_slice(",", 1))]
	if a.has("hour"):
		s.hour = float(a.hour)
	# Whoever starts in the middle has had time to buy a horse
	if s.mission >= 1 and not a.has("on_foot"):
		s.stable = ["vroni"]
		s.steed = "vroni"
	if a.has("names"):
		s.names = range(12)
	if a.has("level"):
		Game.settings.difficulty = int(a.level)
	if a.has("ending"):
		Game.autoplay = int(a.ending)


class Runner extends Node:
	var main: Main
	var args: Dictionary
	var bot := Bot.new()
	var _t := 0.0
	var _clock := 0.0
	var _n := 0
	var _last := ""
	var _start := 0
	var _frames := 0
	var _slow := 0.0
	var _astar := AStar3D.new()
	var _best := INF
	var _stuck := 0.0
	var _pos := Vector3.ZERO
	var _path: PackedVector3Array = []
	var _for := Vector3.INF
	var _deaths := 0

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		bot.p = main.player
		add_child(bot)
		_start = Game.state.mission
		if args.has("talk"):
			_talk()
		if Game.autoplay < 0:
			Game.autoplay = 0
		var n := 0
		for p: Array in main.valley.land.paths:
			var prev := -1
			for q: Array in p:
				var at := main.story.g(q[0], q[1])
				var id := n
				var near := _astar.get_closest_point(at) if n > 0 else -1
				if near >= 0 and _astar.get_point_position(near).distance_to(at) < 3.0:
					id = near
				else:
					_astar.add_point(n, at)
					n += 1
				if prev >= 0 and prev != id:
					_astar.connect_points(prev, id)
				prev = id
		for q: Vector3 in [Vector3(40, 15.5, 600.5), Vector3(40, 15.5, 598), Vector3(40, 15, 594.5)]:
			_astar.add_point(n, q)
			if n > 0:
				_astar.connect_points(n - 1, n) if q.z < 600 else null
			n += 1
		for line: Array in [["mine", [0, -2], [0, -14], [5, -26], [5, -38], [5, -46], [-1, -55], [-4, -62], [-14, -74], [-14, -90], [-14, -100]], ["lair", [0, -4], [0, -16], [6, -30], [0, -42], [0, -64], [0, -82], [0, -96], [0, -105]], ["burrow", [0, -2], [0, -12], [-5, -24], [-5, -36], [-5, -45], [4, -54], [4, -62], [4, -82]], ["salt", [0, -2], [0, -18], [8, -30], [12, -42], [22, -44], [32, -48], [34, -53]], ["salt", [0, -2], [12, -42], [12, -50], [2, -62], [-6, -72], [-10, -92]], ["crypt", [0, -2], [0, -18], [0, -33], [0, -45], [12, -45], [18, -44.7]], ["crypt", [0, -2], [0, -45], [-12, -45], [-18, -44.7]], ["crypt", [0, -2], [0, -45], [0, -56]], ["crypt", [0, -2], [0, -56], [0, -80], [0, -97], [0, -107]], ["hall", [0, -2], [0, -20], [0, -34], [0, -48], [0, -62], [0, -74], [0, -84]], ["hall", [0, -48], [3.6, -45]], ["city", [0, -2], [0, -20], [0, -38], [0, -56], [0, -74], [0, -92], [0, -110], [0, -126], [0, -146]]]:
			for i in range(1, line.size()):
				var o: Vector3 = Director.ROOMS[line[0]]
				if line[0] == "crypt" and line[i][1] < -57:
					o.y -= 6.0
				_astar.add_point(n, o + Vector3(line[i][0], 0, line[i][1]))
				if i > 1:
					_astar.connect_points(n - 1, n)
				n += 1
		var ids := _astar.get_point_ids()
		for i in ids:
			for j in ids:
				if j > i and _astar.get_point_position(i).distance_to(_astar.get_point_position(j)) < (22.0 if _astar.get_point_position(i).y > -50.0 else 3.0) and not _astar.are_points_connected(i, j):
					_astar.connect_points(i, j)

	## --talk: stands in front of whoever the story waits for, small talk on offer too, and presses the key like a player.
	func _talk() -> void:
		set_physics_process(false)
		while main.hud.goal == Vector3.INF or main.hud.in_cinema():
			await get_tree().physics_frame
		var before := main.hud.goal
		var step := Game.state.step as int
		main.player.global_position = before + Vector3(1.3, 0.3, 0.6)
		for i in 90:
			await get_tree().physics_frame
		var here: Array = main.story.spots.filter(func(s: Dictionary) -> bool: return (s.at.global_position if s.at is Node3D else s.at).distance_to(before) < 3.0).map(func(s: Dictionary) -> String: return s.words)
		log_("TALK offered %s, chosen: %s" % [here, main.story._spot.get("words", "nothing")])
		main.story.use_spot()
		while Game.state.step == step:
			await get_tree().physics_frame
		for i in 60:
			await get_tree().physics_frame
		log_("TALK done, goal now %.0f m from there: %s" % [main.hud.goal.distance_to(before), main.hud.goal])
		Game.leave()

	func log_(s: String) -> void:
		var line := "[%5.0fs] m%d.%d %s" % [_clock, Game.state.mission, Game.state.step, s]
		print(line)
		if args.has("log"):
			var f := FileAccess.open(args.log, FileAccess.READ_WRITE if FileAccess.file_exists(args.log) else FileAccess.WRITE)
			f.seek_end()
			f.store_line(line)

	func shoot(tag: String) -> void:
		if args.has("shots"):
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("%s%d_%03d_%s.jpg" % [args.shots, _start, _n, tag], 0.82)
			_n += 1

	func _process(dt: float) -> void:
		_t += dt
		_clock = Time.get_ticks_msec() / 1000.0
		if main.menu.open == "journal":
			main.menu.close()
		if Game.state.mission >= 2 and Game.forge():
			main.player.refresh()
		if Game.state.points > 0:
			for id: String in ["r1", "b1", "r2", "w1", "b2", "r3", "b3", "w2", "r4", "b4", "w3", "r5", "b5", "w4", "r6", "b6", "w5", "w6"]:
				if not Game.has(id):
					Game.state.points -= 1
					Game.state.skills.append(id)
					main.player.refresh()
					break
		if main.menu.open == "credits":
			log_("END %s after %.1f minutes, deaths %d, level %d, axe %d" % [Game.state.ending, _clock / 60.0, _deaths, Game.state.level, Game.state.axe])
			Game.leave()
		_frames += 1
		_slow = maxf(_slow, dt) if _frames > 200 else 0.0
		var now := "%d.%d %s" % [Game.state.mission, Game.state.step, main.hud._objective.get_child(-1).text if main.hud._objective.get_child_count() else ""]
		if now != _last:
			_last = now
			log_("%s | hp %.0f fl %d axe %d lv %d ore %d" % [now, main.player.hp, main.player.flasks, Game.state.axe, Game.state.level, Game.state.ore])
		if int(_clock / 20.0) != int((_clock - dt) / 20.0) and not main.story.alive_foes().is_empty():
			log_("FOES before %s (%s, %s, control %s, idle %s, he may finish %s), waves %d: %s" % [main.player.global_position.snappedf(0.1), main.player.state, main.player.person.current, main.player.control, bot.idle, main.player.broken_near(), Game.state.waves, main.story.alive_foes().map(func(f: Foe) -> String: return "%s %.0f m off %+.0f up, %s, awake %s, hp %.0f, lost %.0f" % [f.kind, f.flat_to(main.player), f.global_position.y - main.player.global_position.y, f.state, f.awake, f.hp, f.get_meta("lost", 0.0)])])
		if args.has("only") and Game.state.mission > _start:
			log_("DONE deaths %d fps %d" % [_deaths, Engine.get_frames_per_second()])
			Game.leave()
		if _t > float(args.get("every", "6")):
			_t = 0.0
			shoot("a")
		if _clock > float(args.get("limit", "900")):
			log_("FPS mean %.0f, slowest frame %.0f ms" % [_frames / maxf(_clock - 4.0, 1.0), _slow * 1000.0])
			log_("TIMEOUT at %s goal %s state %s foes %s" % [main.player.global_position, main.hud.goal, main.player.state, main.story.alive_foes().map(func(f: Foe) -> String: return "%s %s %s %.0f" % [f.kind, f.global_position, f.state, f.hp])])
			Game.leave()

	func _physics_process(dt: float) -> void:
		var p := main.player
		if get_tree().paused or main.hud.in_cinema():
			return
		if args.has("weak"):
			for f: Foe in main.story.alive_foes():
				if not f.has_meta("weak"):
					f.set_meta("weak", true)
					f.hp *= float(args.weak) if float(args.weak) > 0.0 else 0.12
		if args.has("still"): # stands and watches the world go by
			p.yaw += dt * 0.12
			if int(_clock) % 8 == 0 and int(_clock - dt) % 8 != 0:
				log_("FOLK %s calm %s" % [get_tree().get_nodes_in_group("actors").map(func(a: Actor) -> String: return "%s %s %.0f,%.0f" % [a.who, a.person.current, a.global_position.x, a.global_position.z]), Actor.calm])
				for l: Node in main.get_children():
					if l is Life:
						log_("BEASTS crows %d (up %d) others %s" % [l._crows.size(), l._crows.filter(func(c: Dictionary) -> bool: return c.up).size(), main.player.quarry.beasts.map(func(b: Beast) -> String: return b.kind + " " + b.state)])
			return
		if not p.alive():
			_deaths += 1
			log_("DIED in front of %s" % [main.story.alive_foes().map(func(f: Foe) -> String: return "%s %.0f/%.0f" % [f.kind, f.hp, f.max_hp])])
			p.hp = p.max_hp
			p.enter("move")
			p.rest()
			return
		if not main.story._spot.is_empty() and main.story._spot.at is Vector3 == false or main.hud.goal != Vector3.INF and not main.story._spot.is_empty():
			var at: Vector3 = main.story._spot.at.global_position if main.story._spot.at is Node3D else main.story._spot.at
			if at.distance_to(main.hud.goal) < 3.0:
				main.story.use_spot()
				return
		var enemies := get_tree().get_nodes_in_group("fighters").any(func(f: Fighter) -> bool: return f.team == 1 and f.alive() and (f as Foe).awake and p.global_position.distance_to(f.global_position) < 26.0)
		if enemies and not main.story.chasing or main.hud.goal == Vector3.INF:
			return
		bot.idle = true
		var goal := main.hud.goal
		if main.story.quiet:
			var off := (goal - p.global_position) * Vector3(1, 0, 1)
			p.yaw = lerp_angle(p.yaw, atan2(-off.x, -off.z), 0.2)
			p.bot = {"on": true, "move": Vector2(0, -1) if off.length() > 0.8 and not main.story.still else Vector2.ZERO}
			return
		# The long roads outside the valley are not walked in a test; under a roof the goal may still be the last one outside
		if main.story.inside == "" and goal.y > -50.0 and p.global_position.distance_to(goal) > 420.0 and maxf(maxf(absf(goal.x), absf(goal.z)), maxf(absf(p.global_position.x), absf(p.global_position.z))) > Terrain.HALF:
			var off := Vector3(-0.8, 0, 0.6) * 46.0
			p.global_position = main.story.g(goal.x + off.x, goal.z + off.z) + Vector3.UP * 0.5
			p.velocity = Vector3.ZERO
			log_("RODE to %s" % goal)
			return
		var to := goal
		if _for.distance_to(goal) <= 1.0 and _path.is_empty():
			pass
		elif (goal.y < -50.0 or maxf(absf(goal.x), absf(goal.z)) < Terrain.HALF) and p.global_position.distance_to(goal) > (30.0 if goal.y > -50.0 else 9.0) and not main.story.chasing:
			if _for.distance_to(goal) > 1.0:
				_for = goal
				_path = _astar.get_point_path(_astar.get_closest_point(p.global_position), _astar.get_closest_point(goal))
			while _path.size() > 0 and Vector2(_path[0].x - p.global_position.x, _path[0].z - p.global_position.z).length() < (4.0 if goal.y > -50.0 else 1.6):
				_path.remove_at(0)
			if _path.size() > 0:
				to = _path[0]
		# Out of the farmhouse by its door
		var here := p.global_position
		if absf(here.x - 40.0) < 5.2 and here.z > 596.0 and here.z < 604.0 and here.y > 0.0 and goal.distance_to(here) > 12.0:
			to = Vector3(40, 0, 598.6 if absf(here.x - 40.0) > 0.5 else 592.0)
		var d := (to - p.global_position) * Vector3(1, 0, 1)
		if to.distance_to(_pos) > 1.0:
			_pos = to
			_best = INF
		if d.length() < _best - 1.0:
			_best = d.length()
			_stuck = 0.0
		_stuck += dt
		p.yaw = lerp_angle(p.yaw, atan2(-d.x, -d.z), 0.2)
		var side := 0.0
		if _stuck > 1.0:
			# Ever wider to one side and then the other
			side = 1.0 if int(sqrt(_stuck)) % 2 else -1.0
		if _stuck > 24.0:
			var hits := []
			for i in p.get_slide_collision_count():
				var c := p.get_slide_collision(i)
				hits.append("%s n%s" % [(c.get_collider() as Node).get_parent().name, c.get_normal()])
			log_("STUCK at %s toward %s (goal %s) state %s vel %s hits %s" % [p.global_position, to, goal, p.state, p.velocity, hits])
			p.global_position = main.story.g(to.x, to.z) + Vector3.UP if to.y > -50.0 else to + Vector3.UP
			_stuck = 0.0
		if d.length() > 0.6:
			p.bot = {"on": true, "move": Vector2(side, -1.0 if side == 0.0 else -0.35), "sprint": d.length() > 4.0 or main.story.chasing}


## Opens every screen in turn, saves a picture of each and reports any text that overlaps, leaves the screen or is cut off.
class Screens extends Node:
	var main: Main
	var args: Dictionary

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		await get_tree().create_timer(3.0).timeout
		Game.gamepad = args.has("pad")
		if args.has("pad"):
			Game.settings.subtitle_size = 2
		var m := main.menu
		if main.hud == null:
			await look("title")
			if not args.has("pad"):
				await _operate()
				await _rekey()
			Menu.veil = {"name": "The Man Who Carved Faces", "part": "V", "tip": Lore.DEATHS[1]}
			m.loading()
			await look("loading")
			Menu.veil = {}
			for s: Array in [["settings", m.settings], ["keys", m.keys], ["confirm", m._confirm], ["credits", m.credits.bind(false)]]:
				s[1].call()
				await look(s[0], 9.0 if s[0] == "credits" else 0.5)
		else:
			var h := main.hud
			Game.state.abilities = Rules.ABILITY_ORDER.duplicate()
			Game.state.ore = 30
			h.objective("Find out what happened to the children of Kaltental before midnight", main.player.global_position + Vector3(0, 0, 40))
			h.prompt("interact", "Rest at the bell of Gallows Wood")
			h.tip("parry", "Parry just before a blow lands. A broken enemy can be executed with a light attack.", 60.0)
			h.banner("The Kennels", "Percht camp", 60.0)
			h.subtitle("Father Benedikt", "They drew lots in the famine winter, and I held the bowl, and every one of them looked at me and not at the paper. I have not slept a whole night since, Matthias.")
			for i in 6:
				h.gain("Level %d. One skill point" % i, Look.BRASS, ["level", "xp", "ore", "points", "flask", "camp"][i])
			await look("hud", 1.5)
			await _rise(h)
			h.boss = null
			h._choice.visible = false
			h.choose("Whose hand closes the bargain?", [["Wear the horns", "The bargains hold. The valley lives. You do not come home.", "father"], ["Burn the book", "No child is ever owed again. The snow comes for Kaltental tonight.", "pyre"]])
			await look("choice", 0.9)
			h._choice.visible = false
			h.cinema(false)
			Game.state.mission = 11
			Game.state.names = range(9)
			Game.state.shrines = range(main.valley.land.shrines.size())
			Game.state.camps = [0, 2, 3]
			Game.set_flag("board")
			m.pause()
			await look("pause")
			m.fighting()
			await look("fighting")
			h.lesson(Rules.TECHNIQUES[1])
			m.close()
			await look("lesson", 0.8)
			for i in 4:
				m.journal(i)
				await look("journal%d" % i, 1.2)
			for who: String in Rules.SHOPS:
				m.shop(who)
				await look("shop_" + who, 1.0)
			await _wander()
			await _climb()
			m.death(true)
			await look("death", 1.8)
		Game.leave()

	## What the display does by itself: a level, a find, a blow from behind, a power that is not ready, a quiet walk.
	func _rise(h: Hud) -> void:
		var p := main.player
		for box: Control in [h._tip, h._prompt, h._gains]:
			for c in box.get_children():
				c.queue_free()
		h._prompt_text = ""
		h.subtitle("", "")
		Game.state.xp = 0
		Game.state.points = 0
		var level: int = Game.state.level
		Game.add_xp(20)
		Game.add_xp(14)
		_tell("experience is added up", h._earned == 34 and h._risen == 0.0)
		Game.add_xp(Game.xp_needed())
		Game.add_ore(3)
		h.objective("Find the carver's hut")
		_tell("the old task is ticked off", h._was.get_child_count() == 1 and h._tick > 0.9)
		h.banner("Lisl Brandner", "A lost name", 60.0, Look.FROST, "n3", "A comb with four teeth left. She was combing her sister's hair.")
		await get_tree().create_timer(2.4).timeout
		_tell("the ring rises to the new level", int(h._ring) == level + 1 and h._risen > 0.0)
		p.wrath = 0.0
		p.struck = p.global_position - p.cam.global_basis.x * 3.0
		p.hurt(5.0)
		p.struck = p.global_position + p.cam.global_basis.z * 3.0
		p.hurt(5.0)
		p._ability(0)
		_tell("two blows, and a power refused", h._blows.size() == 2 and h._refused.has("ability_1"))
		await look("rise", 0.12)
		p.hp = p.max_hp
		for c in h._banner.get_children():
			c.queue_free()
		await get_tree().create_timer(0.7).timeout
		h._calm = 6.9
		await get_tree().create_timer(2.0).timeout
		_tell("the bars step back on a quiet walk", h._near == 0.0)
		await look("quiet", 0.0)
		p.wrath = 60.0
		await get_tree().create_timer(0.5).timeout
		_tell("and return when something changes", h._near == 1.0)
		Game.state.points = 0
		Game.state.xp = 0

	func look(name_: String, wait := 0.6) -> void:
		await get_tree().create_timer(wait).timeout
		await RenderingServer.frame_post_draw
		var size := get_viewport().get_visible_rect()
		get_viewport().get_texture().get_image().save_jpg("%s_%s.jpg" % [args.ui, name_], 0.85)
		var found: Array = []
		for c: Control in get_tree().root.find_children("*", "Control", true, false):
			if not c.is_visible_in_tree() or not (c is Label or c is Button) or c.text == "":
				continue
			var r := c.get_global_rect()
			if c is Label:
				var w := 0.0
				for line in (c as Label).text.split("\n"):
					w = maxf(w, (c as Label).get_theme_font("font").get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, (c as Label).get_theme_font_size("font_size")).x)
				if (c as Label).autowrap_mode == TextServer.AUTOWRAP_OFF and w > c.size.x + 1.0:
					print("UI %s CUT %s" % [name_, c.text.left(40)])
				if (c as Label).get_visible_line_count() < (c as Label).get_line_count():
					print("UI %s LINES LOST %s" % [name_, c.text.left(40)])
			var p := c.get_parent()
			var hidden_ := false
			while p is Control:
				if p is ScrollContainer or (p as Control).clip_contents:
					hidden_ = true
				p = p.get_parent()
			if hidden_:
				continue
			if not size.grow(1).encloses(r):
				print("UI %s OFF SCREEN %s %s" % [name_, c.text.left(40), r])
			for q: Array in found:
				# Words that are part of a button lie on it
				if r.grow(-2).intersects(q[0]) and c.get_canvas_layer_node() == q[2] and not (q[3] as Node).is_ancestor_of(c) and not c.is_ancestor_of(q[3]):
					print("UI %s OVERLAP '%s' and '%s'" % [name_, c.text.left(30), q[1].left(30)])
			found.append([r, c.text, c.get_canvas_layer_node(), c])
		print("UI %s checked %d texts" % [name_, found.size()])


	## The settings, worked by keys, by a leaning stick and by the mouse.
	func _operate() -> void:
		main.menu.settings()
		await _frames()
		var dial := func(name_: String) -> Dial:
			for d: Dial in main.menu.find_children("*", "Dial", true, false):
				if d.text == name_:
					return d
			return null
		var right := InputEventAction.new()
		right.action = "ui_right"
		right.pressed = true
		await _send(right)
		_tell("a key changes a word", Game.settings.difficulty == 2)
		await _send(right)
		_tell("the last word is the last", Game.settings.difficulty == 2)
		var music: Dial = dial.call("Music")
		music.grab_focus()
		var before: float = Game.settings.music
		for x: float in [0.6, 0.7, 0.8, 0.9]:
			var stick := InputEventJoypadMotion.new()
			stick.axis = JOY_AXIS_LEFT_X
			stick.axis_value = -x
			Input.parse_input_event(stick)
		await _frames()
		_tell("a leaning stick counts once", is_equal_approx(Game.settings.music, before - 0.05))
		var still := InputEventJoypadMotion.new()
		still.axis = JOY_AXIS_LEFT_X
		await _send(still)
		Game.gamepad = false
		var subs: Dial = dial.call("Subtitles")
		await _press(subs, Vector2(subs.size.x - 20, subs.size.y / 2))
		_tell("a click turns subtitles off, still a yes or no", Game.settings.subtitles is bool and not Game.settings.subtitles)
		await _press(subs, Vector2(subs.size.x - 20, subs.size.y / 2))
		_tell("and on again", Game.settings.subtitles == true)
		await _press(music, Vector2(music.size.x - Dial.WIDE + 120, music.size.y / 2))
		_tell("a click sets a bar", is_equal_approx(Game.settings.music, 0.5))
		Game.set_setting("difficulty", 1)

	## The page of keys: a new key, a key that another action has, one that is refused, and all of them back.
	func _rekey() -> void:
		var m := main.menu
		m.keys()
		await _frames()
		var ask := func(action: String, e: InputEvent) -> void:
			var row := m.find_child(action, true, false) as Button
			await _press(row, row.size / 2)
			await _send(e)
		var key := func(code: Key) -> InputEventKey:
			var e := InputEventKey.new()
			e.physical_keycode = code
			e.pressed = true
			return e
		var hears := func(action: String, e: InputEvent) -> bool: return InputMap.event_is_action(e, action)
		await ask.call("heal", key.call(KEY_F))
		_tell("a line takes a new key", Game.keys.heal == KEY_F and hears.call("heal", key.call(KEY_F)) and not hears.call("heal", key.call(KEY_R)))
		_tell("the display shows it", Look.key("heal") == "F")
		await ask.call("dodge", key.call(KEY_Q))
		_tell("a key in use changes places", Game.keys.dodge == KEY_Q and Game.keys.parry == KEY_SPACE and hears.call("parry", key.call(KEY_SPACE)))
		await ask.call("parry", key.call(KEY_ESCAPE))
		_tell("escape changes nothing and stays here", Game.keys.parry == KEY_SPACE and m.open == "keys")
		var wheel := InputEventMouseButton.new()
		wheel.button_index = MOUSE_BUTTON_MIDDLE
		wheel.pressed = true
		_tell("the wheel button locks on", hears.call("lock", wheel))
		await ask.call("parry", wheel)
		_tell("until another action takes it", hears.call("parry", wheel) and not hears.call("lock", wheel))
		await look("rekeyed")
		var file := "user://keys_test.cfg"
		var kept := Game.keys.duplicate()
		Game.write_settings(file)
		Game.keys = Game.KEYS.duplicate()
		Game.read_settings(file)
		_tell("the keys are still there after a restart", Game.keys == kept)
		var cfg := ConfigFile.new()
		cfg.set_value("settings", "music", 0.5)
		cfg.save(file)
		Game.read_settings(file)
		_tell("a file from an older version gives the first keys", Game.keys == Game.KEYS)
		cfg.set_value("keys", "heal", KEY_E)
		cfg.set_value("keys", "map", "nonsense")
		cfg.save(file)
		Game.read_settings(file)
		_tell("a damaged one too", Game.keys == Game.KEYS)
		DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
		var pad := InputEventJoypadButton.new()
		pad.button_index = JOY_BUTTON_B
		_tell("the gamepad keeps its buttons", hears.call("dodge", pad))
		Game.reset_keys()
		_tell("the first keys come back", Game.keys == Game.KEYS and hears.call("dodge", key.call(KEY_SPACE)) and hears.call("lock", wheel))
		Game.gamepad = false

	## The map: nearer, moved, and a bell found by a click.
	func _wander() -> void:
		var m := main.menu
		var pad := Game.gamepad
		m.journal(0)
		await get_tree().create_timer(0.4).timeout
		var c := m.find_children("*", "Chart", true, false)[0] as Chart
		var p := c.size * Vector2(0.4, 0.4)
		var under := c._middle + (p - c.size / 2) / c._scale
		for i in 4:
			c.zoom(1.18, p)
		_tell("the map comes nearer round the pointer", (c.spot(under.x, under.y) - p).length() < 1.0)
		await look("map_near")
		for i in 30:
			c.zoom(0.8, p)
		_tell("and shows the country from border to border", c._paper.size.x <= c.size.x + 1.0 and absf(c._paper.position.x) <= 1.0)
		await look("map_far")
		c.look_at_place(Vector2(9999, 9999))
		c.zoom(3.0, c.size / 2)
		c.look_at_place(Vector2(9999, 9999))
		_tell("the paper stays in the view", c._paper.position.x + c._paper.size.x >= c.size.x - 1.0 and c._paper.position.y + c._paper.size.y >= c.size.y - 1.0)
		c.choose(6)
		await get_tree().create_timer(0.6).timeout
		var q: Array = main.valley.land.shrines[6]
		_tell("it glides to a bell", Rect2(Vector2.ZERO, c.size).has_point(c.spot(q[1], q[3])))
		await _press(c, c.spot(q[1], q[3]))
		var f := m.get_viewport().gui_get_focus_owner() as Button
		_tell("a click finds the bell in the list, and stays", f != null and f.text == q[0] and m.open == "journal")
		Game.gamepad = pad

	## The skill tree by keyboard, then one page of each kind in the inventory.
	func _climb() -> void:
		var m := main.menu
		Game.state.skills = ["b1", "b2", "w1", "r1", "r2", "r3"]
		Game.state.points = 2
		m._entry.erase("skills")
		m.journal(1)
		await look("learn", 1.0)
		var press := func(act: String) -> void:
			var e := InputEventAction.new()
			e.action = act
			e.pressed = true
			await _send(e)
		_tell("the tree opens on a skill that can be learned", m._entry.get("skills", "") == "b3")
		await press.call("ui_accept")
		_tell("a skill is learned for a point", Game.has("b3") and Game.state.points == 1)
		_tell("and stays chosen", m._entry.get("skills", "") == "b3")
		await press.call("ui_up")
		_tell("up climbs the limb", m._entry.get("skills", "") == "b4")
		await press.call("ui_right")
		_tell("right finds the skill beside the limb", m._entry.get("skills", "") == "b9")
		await press.call("ui_right")
		await press.call("ui_right")
		_tell("and then the next limb", m._entry.get("skills", "") == "w4")
		await press.call("ui_accept")
		_tell("a locked skill stays locked", not Game.has("w4") and Game.state.points == 1)
		m._tree = 1
		m._entry.erase("skills")
		m.journal(1)
		await look("wanderer", 1.0)
		await press.call("ui_accept")
		_tell("the second tree teaches too", Game.has("s1") and Game.state.points == 0)
		m._tree = 2
		m._entry.erase("skills")
		m.journal(1)
		await look("idler", 1.0)
		m._tree = 0
		m.fighting()
		await look("fighting", 0.8)
		for q: String in ["ember", "The ledger", "n7"]:
			m._entry["inventory"] = q
			m.journal(3)
			await look("page_" + q.get_slice(" ", 0) if q != "The ledger" else "page_ledger", 0.6)

	func _tell(what: String, good: bool) -> void:
		print("UI %s: %s" % ["ok" if good else "FAIL", what])

	func _frames() -> void:
		for i in 4:
			await get_tree().process_frame

	func _send(e: InputEvent) -> void:
		Input.parse_input_event(e)
		await _frames()
		if e is InputEventAction:
			var up := e.duplicate() as InputEventAction
			up.pressed = false
			Input.parse_input_event(up)
			await _frames()

	func _press(c: Control, at: Vector2) -> void:
		for down: bool in [true, false]:
			var e := InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_LEFT
			e.pressed = down
			e.position = c.get_viewport().get_screen_transform() * (c.get_global_transform_with_canvas() * at)
			e.global_position = e.position
			Input.parse_input_event(e)
			await _frames()


## New game, death, retry, title, continue: the whole life of a save file, in a file of its own.
class Flow extends Node:
	static var stage := 0
	static var want := {}
	var main: Main

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		var now := stage
		stage += 1
		await get_tree().create_timer(2.5).timeout
		match now:
			0:
				print("FLOW fresh: has save %s" % Game.has_save())
				main.menu.start.emit(true)
			1:
				print("FLOW new game: mission %d step %d, in play %s" % [Game.state.mission, Game.state.step, main.player != null])
				main.story.uncine()
				Game.state.mission = 2
				Game.state.step = 1
				Game.state.ore = 9
				Game.state.skills = ["b1", "r1"]
				Game.state.axe = 2
				main.player.global_position = main.valley.terrain.ground(Vector3(12, 0, 312))
				main.story.remember()
				want = Game.state.duplicate(true)
				Game.state.ore = 1
				main.player.enter("move")
				main.player.control = true
				main.player._iframes = 0.0
				main.player.take(null, 9999.0, {})
				await get_tree().create_timer(4.0).timeout
				print("FLOW death screen: %s" % main.menu.open)
				main.menu.retry.emit()
			2:
				check("after retry")
				print("FLOW alive %s at %s" % [main.player.alive(), main.player.global_position])
				main.menu.pause()
				await get_tree().create_timer(0.3).timeout
				main.menu.to_title.emit()
			3:
				Game.state = {}
				# As a save from an older version, which knew nothing of waves
				var old: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Game.save_path))
				old.erase("waves")
				var file := FileAccess.open(Game.save_path, FileAccess.WRITE)
				file.store_string(JSON.stringify(old))
				file.close()
				print("FLOW title: has save %s" % Game.has_save())
				for s in OS.get_cmdline_user_args():
					if s.begins_with("--shot="):
						await RenderingServer.frame_post_draw
						get_viewport().get_texture().get_image().save_jpg(s.trim_prefix("--shot="), 0.85)
				main.menu.start.emit(false)
			4:
				check("after continue")
				print("FLOW alive %s at %s axe %d" % [main.player.alive(), main.player.global_position, Game.state.axe])
				DirAccess.remove_absolute(ProjectSettings.globalize_path(Game.save_path))
				Game.leave()

	func check(what: String) -> void:
		for k: String in ["mission", "step", "ore", "skills", "axe"]:
			print("FLOW %s %s: %s" % [what, k, "ok" if str(Game.state[k]) == str(want[k]) else "WRONG %s wanted %s" % [Game.state[k], want[k]]])


## What a death costs: a scene that was seen passes in a moment, beaten waves stay beaten. Runs over several rebuilds of the scene.
class Again extends Node:
	static var stage := 0
	static var first := 0.0
	var main: Main
	var args: Dictionary

	func _tell(what: String, good: bool) -> void:
		print("AGAIN %s: %s" % ["ok" if good else "FAIL", what])

	func _wait(sec: float) -> void:
		await get_tree().create_timer(sec, true, false, true).timeout

	## Walks to the goal at once and says how long it is until the player can move again before a foe.
	func _arrive() -> float:
		while main.hud.goal == Vector3.INF:
			await get_tree().process_frame
		main.player.global_position = main.hud.goal + Vector3.UP * 0.3
		while not main.hud.in_cinema():
			await get_tree().process_frame
		var from := Time.get_ticks_msec()
		if stage == 0:
			var line := main.hud._line.text
			get_tree().paused = true
			await _wait(9.0)
			_tell("nobody talks on while the game is paused", main.hud._line.text == line)
			get_tree().paused = false
			from = Time.get_ticks_msec()
			await _wait(0.3)
			for on: bool in [true, false]:
				var e := InputEventKey.new()
				e.physical_keycode = KEY_SPACE
				e.pressed = on
				Input.parse_input_event(e)
				await _wait(0.1)
			_tell("a tap goes to the next line only", main.hud.in_cinema() and not main.story.rush)
			await _wait(0.4)
			if args.has("shots"):
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_jpg(args.shots + "skip.jpg", 0.85)
			var e := InputEventKey.new()
			e.physical_keycode = KEY_SPACE
			e.pressed = true
			Input.parse_input_event(e)
			await _wait(0.6)
			if args.has("shots"):
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_jpg(args.shots + "hold.jpg", 0.85)
			while main.hud.in_cinema():
				await get_tree().process_frame
			e = e.duplicate()
			e.pressed = false
			Input.parse_input_event(e)
		while main.hud.in_cinema():
			await get_tree().process_frame
		return (Time.get_ticks_msec() - from) / 1000.0

	func _kill() -> void:
		main.player.control = true
		main.player.immortal = false
		main.player._iframes = 0.0
		main.player.mercy = false
		main.player.enter("move")
		main.player.take(null, 9999.0, {})
		while main.menu.open != "death":
			await _wait(0.1)
		stage += 1
		main.menu.retry.emit()

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		await _wait(2.0)
		match stage:
			0, 1:
				var secs := await _arrive()
				await _wait(0.8)
				_tell("%s, the boss stands there after %.1f s" % ["held key" if stage == 0 else "second time", secs], is_instance_valid(main.hud.boss) and secs < (4.5 if stage == 0 else 2.0))
				_tell("the picture and the sound are back", main.hud._cover.modulate.a < 0.05 and not AudioServer.is_bus_mute(AudioServer.get_bus_index("Sfx")))
				if stage == 1:
					Game.new_game()
					Tests.prepare({"mission": "5", "step": "2"})
					Game._kept = Game.state.duplicate(true)
				await _kill()
			2:
				await _wait(2.0)
				var before := main.story.alive_foes().map(func(f: Foe) -> String: return f.kind)
				for f: Foe in main.story.alive_foes():
					f._die(null)
				await _wait(2.5)
				var now := main.story.alive_foes().map(func(f: Foe) -> String: return f.kind)
				_tell("a wave is counted: %s, then %s" % [before, now], Game.state.waves == 1 and now.size() == 4)
				await _kill()
			3:
				await _wait(2.0)
				var now := main.story.alive_foes().map(func(f: Foe) -> String: return f.kind)
				_tell("after a death the second wave comes, not the first: %s" % [now], now.size() == 4 and "ringer" in now)
				for f: Foe in main.story.alive_foes():
					f._die(null)
				await _wait(2.5)
				_tell("and the story goes on: %s" % main.hud.objective_text(), Game.state.waves == 2 and main.hud.objective_text() == "Help the man in the snow")
				Game.new_game()
				Tests.prepare({"mission": "4", "step": "2"})
				Game._kept = Game.state.duplicate(true)
				await _kill()
			4:
				# Carried down the road faster than he could run
				for i in 60:
					main.player.immortal = true
					main.player.global_position = main.story.g(main.hud.goal.x, main.hud.goal.z) + Vector3.UP * 0.1
					await _wait(0.12)
					if Game.state.waves > 0:
						break
				_tell("a third of the chase is kept: %d m" % Game.state.waves, Game.state.waves > 0)
				first = Game.state.waves
				# Behind the menu nobody runs on
				var kr: Vector3 = main.story.cast["krampus"].global_position
				main.menu.pause()
				await _wait(3.0)
				_tell("in the pause he stands still too", main.story.cast["krampus"].global_position.distance_to(kr) < 0.6)
				main.menu.close()
				await _kill()
			5:
				var at := main.player.global_position
				_tell("the chase goes on from there: %s" % at, main.story.chasing and Game.state.waves >= first and at.distance_to(main.story.g(71, -118)) > first * 0.6)
				Game.leave()


## Meets all three neighbours who need help on the road.
class Rescue extends Node:
	var main: Main
	var args: Dictionary

	func _wait(sec: float) -> void:
		await get_tree().create_timer(sec, true, false, true).timeout

	func _ready() -> void:
		await _wait(3.0)
		var w := main.wilds
		var p := main.player
		p.immortal = true
		main.story.busy = false
		for n in 3:
			w._cry = 0.5
			p.global_position = main.story.g(-150, 226) + Vector3.UP * 0.3
			# A place out of sight is drawn by lot, as on the road, and not every draw has one
			for i in 120:
				p.velocity = Vector3(-6, 0, -2.4)
				w._trouble(0.5, p.global_position)
				if w._live.has("trouble"):
					break
				await _wait(0.1)
			if not w._live.has("trouble"):
				print("RESCUE FAIL %d: nobody came" % n)
				continue
			var a: Actor = main.story.cast.trouble
			var foes: Array = w._live.trouble
			await _wait(2.0)
			print("RESCUE %s at %s, %.0f m off, foes %s, awake %s" % [a.person.who, a.global_position, a.global_position.distance_to(p.global_position), foes.map(func(f: Foe) -> String: return "%s %.1f" % [f.kind, a.global_position.distance_to(f.global_position)]), foes.any(func(f: Foe) -> bool: return f.awake)])
			var d := (p.global_position - a.global_position) * Vector3(1, 0, 1)
			p.global_position = main.story.g(a.global_position.x + d.normalized().x * 9.0, a.global_position.z + d.normalized().z * 9.0) + Vector3.UP * 0.3
			p.yaw = atan2(d.x, d.z)
			await _wait(1.0)
			if args.has("shots"):
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_jpg("%srescue_%d.jpg" % [args.shots, n], 0.85)
			var ore: int = Game.state.ore
			for f: Foe in foes:
				f._die(null)
			await _wait(4.0)
			if args.has("shots"):
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_jpg("%srescue_%d_thanks.jpg" % [args.shots, n], 0.85)
			print("RESCUE %s: ore %d to %d, helped %s, he is %s" % ["ok" if Game.flag("helped%d" % n) else "FAIL", ore, Game.state.ore, Game.flag("helped%d" % n), a.person.current])
			await _wait(8.0)
			main.story.dismiss("trouble", true)
			await _wait(0.5)
		Game.leave()


## Those who fight from afar stay where the player can reach them, also when he drives them to the edge of the ground.
class Pen extends Node:
	var main: Main

	func _ready() -> void:
		await get_tree().create_timer(3.0).timeout
		var s := main.story
		var p := main.player
		p.immortal = true
		s.busy = true
		var c := s.g(38, 572)
		p.global_position = c + Vector3.UP * 0.3
		s.fence(c, 24.0)
		for kind: String in ["ringer", "marksman"]:
			var f := s.foe(kind, s.g(38, 562))
			f.global_position = s.g(38, 541) + Vector3.UP * 0.3
			await get_tree().create_timer(9.0).timeout
			print("PEN %s: %s came in, %.1f m from the edge" % ["ok" if f._off_ground() < 0.0 else "FAIL", kind, -f._off_ground()])
			var most := -INF
			var until := Time.get_ticks_msec() + 14000
			while Time.get_ticks_msec() < until:
				# From the middle outwards at him, again and again
				var d := (f.global_position - c) * Vector3(1, 0, 1)
				p.global_position = s.g(c.x + d.x * 0.8, c.z + d.z * 0.8) + Vector3.UP * 0.1
				await get_tree().create_timer(0.3).timeout
				most = maxf(most, f._off_ground())
			print("PEN %s: driven outwards for 14 s, %s got to %.1f m from the edge" % ["ok" if most < 0.5 else "FAIL", kind, -most])
			f._die(null)
			await get_tree().create_timer(1.0).timeout
		s.unfence()
		Game.leave()


## Do his soles stay where they are set down? Slide of the planted foot in every gait, and how soon he stands.
class Steps extends Node:
	var main: Main
	var args: Dictionary

	func _ready() -> void:
		await get_tree().create_timer(3.0).timeout
		var p := main.player
		main.story.busy = true
		p.immortal = true
		p.control = true
		var there := main.story.g(-414, 130)
		var mark := Node3D.new()
		main.add_child(mark)
		# name, keys, keys after a second, looks at a mark, slide allowed
		for q: Array in [["walk", Vector2(0, -0.4), Vector2(0, -0.4), 0.45], ["jog", Vector2(0, -1), Vector2(0, -1), 0.8], ["turn", Vector2(0, -1), Vector2(1, 0), 1.0], ["back", Vector2(0, -1), Vector2(0, 1), 1.85], ["aslant", Vector2(1, -1), Vector2(1, -1), 1.0], ["halt", Vector2(0, -1), Vector2.ZERO, 0.8]]:
			p.global_position = there + Vector3.UP * 0.2
			p.yaw = 0.0
			p.facing = PI
			p.bot = {"on": true}
			await get_tree().create_timer(0.6).timeout
			var foe: Foe = null
			if q[0] == "aslant":
				foe = Foe.spawn(main, "brute", there + Vector3(0, 0.1, -14), 0.0)
				foe.set_physics_process(false)
				p.lock = foe
			p.bot = {"on": true, "move": q[1]}
			await get_tree().create_timer(1.0).timeout
			p.bot = {"on": true, "move": q[2]}
			var seen := []
			var from := p.global_position
			var stood := -1.0
			var far := 0.0
			for i in 60:
				await get_tree().physics_frame
				if stood < 0.0 and p.velocity.length() < 1.2:
					stood = i / 60.0
					far = from.distance_to(p.global_position)
				seen.append([p.person.bone_position("foot_l"), p.person.bone_position("foot_r"), p.global_position.y])
			var slide := []
			for f in 2:
				var low := INF
				for s: Array in seen:
					low = minf(low, s[f].y - s[2])
				for i in range(1, seen.size()):
					if seen[i][f].y - seen[i][2] < low + 0.02 and seen[i - 1][f].y - seen[i - 1][2] < low + 0.02:
						slide.append(Vector2(seen[i][f].x - seen[i - 1][f].x, seen[i][f].z - seen[i - 1][f].z).length() * 60.0)
			var mean: float = slide.reduce(func(a: float, b: float) -> float: return a + b, 0.0) / maxf(slide.size(), 1.0)
			print("STEPS %s: %s, planted feet slide %.2f m/s (%d)%s" % ["ok" if mean < q[3] and (q[0] != "halt" or far < 0.5) else "FAIL", q[0], mean, slide.size(), ", stands after %.2f s and %.2f m" % [stood, far] if q[0] == "halt" else ""])
			if foe:
				p.lock = null
				foe.queue_free()
		p.bot = {}
		Game.leave()


## --wedge=x,y,z: can he get away from there? Walks off in eight directions and tells how far he came each time.
class Wedge extends Node:
	var main: Main
	var args: Dictionary

	func _ready() -> void:
		await get_tree().create_timer(3.0).timeout
		while main.hud.in_cinema():
			await get_tree().process_frame
		var c: PackedStringArray = args.wedge.split(",")
		var at := Vector3(float(c[0]), float(c[1]), float(c[2]))
		var p := main.player
		p.immortal = true
		var out := []
		for i in 8:
			p.global_position = at + Vector3.UP * 0.1
			p.velocity = Vector3.ZERO
			p.yaw = i * TAU / 8.0
			p.bot = {"on": true}
			await get_tree().create_timer(0.3).timeout
			var from := p.global_position
			p.bot = {"on": true, "move": Vector2(0, -1)}
			await get_tree().create_timer(1.0).timeout
			out.append("%.1f" % Vector2(p.global_position.x - from.x, p.global_position.z - from.z).length())
		print("WEDGE %s: %s" % [at, " ".join(out)])
		Game.leave()


## Coming up on someone who does not know it.
class Soft extends Node:
	var main: Main
	var args: Dictionary
	var p: Player

	func _tell(what: String, good: bool) -> void:
		print("SOFT %s: %s" % ["ok" if good else "FAIL", what])

	func _wait(sec: float) -> void:
		await get_tree().create_timer(sec, true, false, true).timeout

	func _shot(file: String) -> void:
		if args.has("shots"):
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg(args.shots + file + ".jpg", 0.85)

	func _stand(from: Vector3, x: float, z: float, face: float, kind := "reaver") -> Foe:
		var f := Foe.spawn(main, kind, main.valley.terrain.ground(from + Vector3(x, 0, z)) + Vector3.UP * 0.1, face)
		main.story.adopt(f)
		return f

	func _back(from: Vector3) -> void:
		Input.action_release("forward")
		for f: Foe in main.story.alive_foes():
			f._die(null)
		p.global_position = from
		p.yaw = 0.0
		await _wait(1.5)

	func _ready() -> void:
		await _wait(2.5)
		p = main.player
		main.story.busy = true
		p.control = true
		p.immortal = true
		var from := main.story.g(-414, 130) + Vector3.UP * 0.2
		await _back(from)
		var one := _stand(from, 0, -9, PI)
		var other := _stand(from, 5, -15, PI)
		Input.action_press("sneak")
		Input.action_press("forward")
		await _wait(1.6)
		await _shot("walk")
		for i in 60:
			await _wait(0.1)
			if p.unaware_near():
				break
		Input.action_release("forward")
		_tell("a soft step comes within reach unheard", p.unaware_near() == one and not one.awake)
		await _wait(0.3)
		_tell("the display offers the blow", main.story._prey != "")
		await _shot("behind")
		p.press_key("light")
		await _wait(0.35)
		await _shot("strike")
		await _wait(1.2)
		_tell("one blow is enough", not one.alive())
		_tell("the one who looks away goes on dreaming", other.alive() and not other.awake and other._alarm < 0.3)
		Input.action_release("sneak")
		await _back(from)
		one = _stand(from, 0, -14, PI)
		Input.action_press("forward")
		Input.action_press("sprint")
		var near := 99.0
		for i in 60:
			await _wait(0.05)
			near = p.flat_to(one)
			if one.awake:
				break
		Input.action_release("sprint")
		_tell("running feet are heard, at %.1f m" % near, one.awake and near > 2.5)
		await _back(from)
		one = _stand(from, 0, -8, 0.0)
		var secs := 0.0
		while not one.awake and secs < 6.0:
			await _wait(0.1)
			secs += 0.1
			if absf(secs - 0.9) < 0.05:
				await _shot("doubt")
		_tell("before its eyes nobody stays unseen, %.1f s" % secs, secs > 0.6 and secs < 4.0)
		await _back(from)
		one = _stand(from, 0, -8, PI)
		await _wait(4.0)
		_tell("whoever stands still behind it is not noticed", not one.awake)
		await _back(from)
		one = _stand(from, 0, -6, 0.0, "beak")
		await _wait(3.0)
		_tell("a Beaked One looks right at him and does not know it", not one.awake)
		one.lure(from + Vector3(12, 0, -8), 8.0)
		await _wait(5.0)
		_tell("a knock draws it away", one.global_position.x > from.x + 7.0 and not one.awake)
		one.wake()
		await _wait(6.0)
		_tell("it forgets whoever keeps still", not one.awake)
		p.global_position = one.global_position + Vector3(0, 0.2, 7)
		Input.action_press("forward")
		await _wait(0.8)
		Input.action_release("forward")
		_tell("and comes for the first loud step", one.awake or one._alarm > 0.3)
		await _back(from)
		one = _stand(from, 0, -7, 0.0, "beak_mother")
		one.wake()
		await _wait(0.5)
		one.deafen()
		_tell("a bell stops even the Long Beak", one.state in ["stagger", "broken"] and one.groping())
		var places := {[9, 3]: 9, [10, 0]: 10, [10, 2]: 11, [11, 0]: 12, [12, 0]: 13, [12, 1]: 14, [13, 2]: 15, [14, 0]: 16, [14, 2]: 17, [15, 1]: 18, [16, 0]: 19, [16, 1]: 20, [18, 0]: 22, [18, 1]: 23}
		_tell("an older save keeps its chapter", places.keys().all(func(k: Array) -> bool: return Game._moved(k[0], k[1]) == places[k]))
		var file := "user://keys_test.cfg"
		var cfg := ConfigFile.new()
		for a: String in Game.KEYS:
			if a != "sneak":
				cfg.set_value("keys", a, Game.KEYS[a])
		cfg.set_value("keys", "dodge", KEY_CTRL)
		cfg.save(file)
		Game.read_settings(file)
		_tell("a key already in use is left alone", Game.keys.dodge == KEY_CTRL and Game.keys.sneak == KEY_C)
		DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
		Game.leave()


## The controls themselves: running, locking on and changing over, a dodge at the right moment, the way to the goal, the last blow.
class Hands extends Node:
	var main: Main
	var args: Dictionary

	func _tell(what: String, good: bool) -> void:
		print("HANDS %s: %s" % ["ok" if good else "FAIL", what])

	## Loads every shader there is, so that a mistake in any of them shows in the log, and looks for one that nothing uses.
	func _shaders() -> void:
		var code := ""
		for dir: String in ["core", "actors", "story", "world", "ui"]:
			for f in DirAccess.get_files_at("res://scripts/" + dir):
				if f.ends_with(".gd"):
					code += FileAccess.get_file_as_string("res://scripts/%s/%s" % [dir, f])
		var all := 0
		var idle: Array[String] = []
		for f in DirAccess.get_files_at("res://shaders"):
			if not f.ends_with(".gdshader"):
				continue
			all += 1
			var kept: Shader = load("res://shaders/" + f)
			var n := f.get_basename()
			var family := n.get_slice("_", 0)
			var of := n.trim_prefix(family + "_")
			var used: bool = "\"%s\"" % n in code or "/%s.gdshader" % n in code or (family == "surf" and Mats.SURFACES.has(of)) or (family == "scan" and of in Mats.SCANS.values()) \
				or (family == "scree" and "\"cave_%s\"" % of in code) or (family == "icon" and Press.MADE.has(of)) or (family == "wear" and Person.WOVEN.any(func(w: Array) -> bool: return w[1] == of))
			if kept == null or not used:
				idle.append(n)
		_tell("%d shaders, none of them idle %s" % [all, idle], idle.is_empty())

	func _wait(sec: float) -> void:
		await get_tree().create_timer(sec, true, false, true).timeout

	func _ready() -> void:
		_shaders()
		await _wait(2.5)
		var p := main.player
		var hud := main.hud
		main.story.busy = true
		p.global_position = main.story.g(-414, 130) + Vector3.UP * 0.2
		p.control = true
		p.immortal = true
		p.yaw = 0.0
		await _wait(0.5)
		Input.action_press("forward")
		Input.action_press("sprint")
		await _wait(0.12)
		Input.action_release("sprint")
		await _wait(1.0)
		_tell("a tap keeps him running", p._sprint)
		await _wait(4.5)
		var v := Vector2(p.velocity.x, p.velocity.z).length()
		_tell("an open road lengthens the stride, %.1f m/s" % v, v > Player.RUN + 0.8)
		if args.has("shots"):
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg(args.shots + "run.jpg", 0.85)
		Input.action_release("forward")
		await _wait(0.6)
		Input.action_press("forward")
		await _wait(0.4)
		_tell("standing still ends the run", not p._sprint)
		Input.action_release("forward")
		await _wait(0.4)
		var goal := p.global_position + Vector3(60, 0, 5)
		hud.objective("Somewhere", goal)
		await _wait(0.2)
		p.yaw = 2.0
		p.toggle_lock()
		await _wait(1.0)
		# The compass leads in stretches: he looks to the end of the next one
		var d := hud.lead - p.global_position
		_tell("with no enemy near, the key looks along the way to the goal, %.0f m on" % d.length(), hud.lead != Vector3.INF and p.lock == null and absf(angle_difference(p.yaw, atan2(-d.x, -d.z))) < 0.1)
		p.yaw = 0.0
		var foes: Array[Foe] = []
		for x: float in [-4.0, 0.0, 4.0]:
			var at := main.valley.terrain.ground(p.global_position + Vector3(x, 0, -7))
			var f := Foe.spawn(main, "reaver", at + Vector3.UP * 0.1, 0.0)
			main.story.adopt(f)
			f.set_physics_process(false)
			foes.append(f)
		await _wait(0.3)
		p.toggle_lock()
		_tell("it locks on to the one in front", p.lock == foes[1])
		p._flick(140.0)
		_tell("a flick to the right changes over", p.lock == foes[2])
		await _wait(0.5)
		p._flick(-140.0)
		await _wait(0.5)
		p._flick(-140.0)
		_tell("and two to the left", p.lock == foes[0])
		await _wait(0.5)
		for i in 30:
			p._flick(8.0 if i % 2 else -6.0)
		_tell("a trembling hand changes nothing", p.lock == foes[0])
		p.press_key("dodge")
		await _wait(0.12)
		var hp := p.hp
		var got := p.take(foes[0], 20.0, {"hard": true})
		_tell("a dodge in time slows the moment and costs nothing", got == "dodged" and p.hp == hp and Engine.time_scale < 0.5 and p._riposte > 0.0)
		if args.has("shots"):
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg(args.shots + "dodge.jpg", 0.85)
		await _wait(0.45)
		p.press_key("light")
		await _wait(0.35)
		_tell("a strike after it is a counter", p.move.get("anim", "") == "riposte")
		_tell("time runs on", is_equal_approx(Engine.time_scale, 1.0) or p._stop > 0.0)
		await _wait(1.5)
		foes[2].awake = true
		foes[0]._die(p)
		foes[1]._die(p)
		_tell("one is left, nothing slows", p._drag == 1.0)
		foes[2]._die(p)
		_tell("the last one falls slowly", Engine.time_scale < 0.5)
		await _wait(1.2)
		_tell("and time runs on again", Engine.time_scale == 1.0)
		# The lesson about changing over must have gone first
		await _wait(3.0)
		hud.goal = p.global_position + Vector3(90, 0, 0)
		while hud._aim != hud.goal:
			await get_tree().process_frame
		hud._astray = 49.0
		await _wait(2.5)
		_tell("a wanderer is told of the way", hud._astray < 0.0)
		# Somebody big steps between him and the camera
		p.yaw = 0.0
		await _wait(0.6)
		var lens := p.cam.global_position
		var a := Actor.make(main, "krampus", Vector3(lens.x, p.global_position.y, lens.z), 0.0)
		await _wait(0.2)
		var skin: MeshInstance3D = a.person.meshes[0]
		_tell("whoever stands in the picture is only a shadow", skin.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
		p.cam.current = false
		await _wait(0.2)
		_tell("and is seen again when a scene begins", skin.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
		p.cam.make_current()
		a.queue_free()
		var v2 := Actor.make(main, "veit", main.valley.terrain.ground(p.global_position + Vector3(0, 0, -2.4)), 0.0, "lantern")
		await _wait(0.4)
		var lamp := v2.person._lamp
		var top := lamp.global_position + lamp.global_basis.y * 0.505
		_tell("a lantern hangs from the hand, %.0f cm off, upright" % (top.distance_to(v2.person.bone_position("hand_r")) * 100.0), top.distance_to(v2.person.bone_position("hand_r")) < 0.16 and lamp.global_basis.y.normalized().y > 0.98)
		if args.has("shots"):
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg(args.shots + "lantern.jpg", 0.85)
		v2.person.loop("idle")
		await _wait(0.1)
		_tell("and is put away with the pose", v2.person._lamp == null and not is_instance_valid(lamp))
		Game.leave()


## The open valley: rests, travels, clears a camp, opens its chest, finds a name, mines silver, finishes a hunt.
class Wild extends Node:
	var main: Main
	var args: Dictionary
	var bot := Bot.new()

	## Pictures of all of it, when asked for.
	func _film() -> void:
		var n := 0
		while args.has("shots"):
			await get_tree().create_timer(float(args.get("every", "2"))).timeout
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("%swild_%03d.jpg" % [args.shots, n], 0.8)
			n += 1

	func use(at: Vector3) -> void:
		main.player.global_position = main.story.g(at.x + 1.0, at.z) + Vector3.UP * 0.3
		main.player.velocity = Vector3.ZERO
		await get_tree().create_timer(1.0).timeout
		if main.story._spot.is_empty():
			print("WILD nothing to use at %s, player %s %s busy %s, near %s" % [at, main.player.global_position, main.player.state, main.story.busy, main.story.alive_foes().size()])
		else:
			print("WILD use: " + main.story._spot.words)
			main.story.use_spot()

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(bot)
		bot.p = main.player
		_film()
		await get_tree().create_timer(2.5).timeout
		var land: Dictionary = main.valley.land
		var g := main.valley.terrain
		Game.set_flag("board")
		main.story.busy = false
		await use(Vector3(land.shrines[4][1], land.shrines[4][2], land.shrines[4][3]))
		await get_tree().create_timer(2.0).timeout
		print("WILD rested: menu %s, shrines %s" % [main.menu.open, Game.state.shrines])
		main.menu.close()
		Journey.fate = "none"
		await main.wilds.arrive(1)
		print("WILD travelled to %s (bell at %s)" % [main.player.global_position, land.shrines[1]])
		await use(g.ground(Vector3(Lore.NAMES[0][2], 0, Lore.NAMES[0][3])))
		print("WILD names %s" % [Game.state.names])
		main.player.flasks = 1
		for i in Lore.CROSSES.size():
			var x: Array = Lore.CROSSES[i]
			main.player.yaw = float(x[4])
			await use(g.ground(Vector3(x[2] + sin(x[4]) * 1.5 - 1.0, 0, x[3] + cos(x[4]) * 1.5)))
			await get_tree().create_timer(0.6).timeout
			if args.has("shots"):
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_jpg("%scross_%02d.jpg" % [args.shots, i], 0.85)
		print("WILD crosses %d, flasks %d of %d, points %d" % [Wilds.crosses_read(), main.player.flasks, main.player.full_flasks(), Game.state.points])
		var ore: int = Game.state.ore
		for s: Dictionary in main.story.spots:
			if s.words == "Break out the silver":
				await use(s.at)
				await get_tree().create_timer(4.0).timeout
				break
		print("WILD silver %d to %d" % [ore, Game.state.ore])
		var c: Array = land.camps[0]
		main.player.hp = main.player.max_hp
		# From far off, as a player comes: a camp fills only while nobody can see it
		main.player.global_position = g.ground(Vector3(c[1] + 100, 0, c[3])) + Vector3.UP * 0.3
		await get_tree().create_timer(2.0).timeout
		main.player.global_position = g.ground(Vector3(c[1] + 14, 0, c[3])) + Vector3.UP * 0.3
		for i in 40:
			await get_tree().create_timer(1.0).timeout
			if 0 in Game.state.camps:
				break
			if not main.player.alive():
				main.player.hp = main.player.max_hp
				main.player.enter("move")
		print("WILD camp cleared %s" % [Game.state.camps])
		await use(g.ground(Vector3(c[1] + 4, 0, c[3] + 3)))
		print("WILD chests %s ore %d" % [Game.state.chests, Game.state.ore])
		main.player.global_position = g.ground(Vector3(-128 + 100, 0, 512)) + Vector3.UP * 0.3
		await get_tree().create_timer(2.0).timeout
		main.player.global_position = g.ground(Vector3(-128 + 9, 0, 512)) + Vector3.UP * 0.3
		await get_tree().create_timer(2.0).timeout
		var beast: Array = main.wilds._live.get("hunt0", [])
		print("WILD hunt: %s" % [beast.map(func(f: Foe) -> String: return f.data.name)])
		for f: Foe in beast:
			f._die(null)
		await get_tree().create_timer(1.5).timeout
		print("WILD hunts done %s points %d" % [Game.state.hunts, Game.state.points])
		Game.leave()


## Names whoever holds the picture up: calls everybody's steps in their place and prints each that takes longer than it may.
class Sleuth extends Node:
	const MAY := 6.0
	var _all := [[], []]

	func _ready() -> void:
		process_physics_priority = -1000
		process_priority = -1000
		get_tree().node_added.connect(_meet)
		for n: Node in get_tree().root.find_children("*", "", true, false):
			_meet(n)

	func _meet(n: Node) -> void:
		if n == self or n.get_script() == null or n.get_script().resource_path.ends_with("tests.gd"):
			return
		for k in 2:
			if n.has_method(["_process", "_physics_process"][k]):
				_all[k].append(n)

	func _round(k: int, dt: float) -> void:
		var step: String = ["_process", "_physics_process"][k]
		for n: Variant in _all[k].duplicate():
			if not is_instance_valid(n):
				continue
			var on: bool = n.is_physics_processing() if k else n.is_processing()
			if not on or not n.is_inside_tree() or not n.can_process():
				continue
			var t := Time.get_ticks_usec()
			n.call(step, dt)
			var ms := (Time.get_ticks_usec() - t) / 1000.0
			if ms > MAY:
				print("SMOOTH   %.1f s: %s of %s took %.0f ms" % [t / 1e6, step, n.get_script().resource_path.get_file(), ms])
			# Its own call is still to come this frame: not twice. Whoever has just stopped himself stays so
			if not is_instance_valid(n):
				continue
			if k and n.is_physics_processing():
				n.set_physics_process(false)
				n.set_physics_process.call_deferred(true)
			elif not k and n.is_processing():
				n.set_process(false)
				n.set_process.call_deferred(true)

	func _process(dt: float) -> void:
		_all[0] = _all[0].filter(func(n: Variant) -> bool: return is_instance_valid(n))
		_round(0, dt)

	func _physics_process(dt: float) -> void:
		_all[1] = _all[1].filter(func(n: Variant) -> bool: return is_instance_valid(n))
		_round(1, dt)


## Coins and shops, armor and weapons, food and drink: --mission=6 --trade [--shots=dir/]
class Trade extends Duel:
	## As somebody comes from the valley: a few coins, a bag of silver.
	func _click_and_buy(m: Menu) -> void:
		var kept: Dictionary = Game.state.duplicate(true)
		Game.state.gear = ["axe"]
		Game.state.goods = {}
		Game.state.coins = 40
		Game.state.ore = 23
		m.shop("st_arms")
		await _wait(0.5)
		await _point(_button("Leather bracers") if _button("Leather bracers") else _button(Rules.GOODS.bracers.name))
		var sell := _button("silver ore for")
		_tell("too dear: the page offers silver for what is missing", sell != null)
		if sell:
			await _point(sell)
		_tell("silver sold with the pointer: %d coins, %d ore" % [Game.state.coins, Game.state.ore], Game.state.coins >= Rules.asks("bracers") and Game.state.ore < 23)
		var buy := _button("Buy for")
		if buy:
			await _point(buy)
		_tell("bracers bought with the pointer", Game.owns("bracers"))
		m.shop("ottilie")
		await _wait(0.5)
		Game.state.coins = 10
		m.shop("ottilie")
		await _wait(0.5)
		var row := _button(Rules.GOODS.gingerbread.name)
		await _point(row)
		_tell("a click on a row only opens it", Game.count("gingerbread") == 0)
		await _wait(0.3)
		await _point(_button(Rules.GOODS.gingerbread.name))
		_tell("a second click buys it: %d" % Game.count("gingerbread"), Game.count("gingerbread") == 1 and Game.state.coins == 10 - Rules.asks("gingerbread"))
		# Buying, selling and playing are pages of their own
		Game.add_goods("hare", 3)
		Game.add_goods("perch", 2)
		var had: int = Game.state.coins
		await _point(main.menu.find_children("Shield1", "Button", true, false).filter(func(b: Node) -> bool: return not b.is_queued_for_deletion())[-1])
		await _wait(0.5)
		_tell("the page for selling has nothing to buy", m._counter == "sell" and _button(Rules.GOODS.ale.name) == null and _button(Rules.GOODS.hare.name) != null)
		await _point(_button(Rules.GOODS.hare.name))
		await _wait(0.3)
		if args.has("shots"):
			get_viewport().get_texture().get_image().save_jpg(args.shots + "selling.jpg", 0.9)
		await _point(_button("Sell all 3"))
		await _wait(0.5)
		_tell("three hares at once: %d coins more, still the same page" % (Game.state.coins - had), Game.count("hare") == 0 and Game.state.coins == had + 3 * Rules.fetches("hare") and m._counter == "sell")
		for q: Array in [[KEY_D, "play"], [KEY_D, "buy"], [KEY_A, "play"], [KEY_A, "sell"], [KEY_A, "buy"]]:
			for down: bool in [true, false]:
				var e := InputEventKey.new()
				e.physical_keycode = q[0]
				e.keycode = q[0]
				e.pressed = down
				Input.parse_input_event(e)
				await _wait(0.15)
			_tell("%s turns to %s" % [OS.get_keycode_string(q[0]), q[1]], m._counter == q[1])
			if q[1] == "play" and args.has("shots"):
				await _wait(0.4)
				get_viewport().get_texture().get_image().save_jpg(args.shots + "playing.jpg", 0.9)
		Game.state = kept
		await _sections()
		m.shop("ottilie")
		await _wait(0.3)

	## Every part of the bag and of the quest book, clicked one after another: each row is in one of them, and in the right one.
	func _sections() -> void:
		var m := main.menu
		var kept: Dictionary = Game.state.duplicate(true)
		for id: String in Rules.GOODS:
			if Rules.GOODS[id].kind in Rules.KEPT:
				if not Game.owns(id):
					Game.state.gear.append(id)
			elif Rules.GOODS[id].kind != "service":
				Game.state.goods[id] = 2
		Game.state.names = [0, 3]
		Game.set_flag("cross0")
		var rows := func() -> Array:
			return m.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.has_meta("stays") and b.focus_mode != Control.FOCUS_NONE and b.is_visible_in_tree() and not b.is_queued_for_deletion()).map(func(b: Button) -> String: return b.text)
		var home := {"weapon": 1, "body": 1, "arms": 1, "tool": 1, "ammo": 1, "edge": 1, "now": 1, "trim": 1, "food": 2, "drink": 2, "herb": 3, "leaf": 3, "pipe": 3, "smoke": 3, "meat": 4, "fish": 4, "pelt": 4}
		for page: int in [3, 2]:
			m.journal(page)
			await _wait(0.6)
			var n := m.find_children("Shield*", "Button", true, false).size()
			var everything: Array = rows.call()
			var parts := []
			for i in range(1, n):
				await _point(m.find_children("Shield%d" % i, "Button", true, false).filter(func(b: Node) -> bool: return not b.is_queued_for_deletion())[-1])
				await _wait(0.4)
				parts.append(rows.call())
				if args.has("shots"):
					get_viewport().get_texture().get_image().save_jpg(args.shots + "part_%d_%d.jpg" % [page, i], 0.9)
			var together := []
			for q: Array in parts:
				together.append_array(q)
			var lost := everything.filter(func(w: String) -> bool: return not w in together)
			_tell("%s: %d rows, in the parts %s; missing %s" % [["", "", "quests", "inventory"][page], everything.size(), parts.map(func(q: Array) -> int: return q.size()), Towns.ascii(str(lost))], everything.size() > 3 and lost.is_empty() and together.size() == everything.size())
			if page == 3:
				var wrong := Rules.GOODS.keys().filter(func(id: String) -> bool:
					var g: Dictionary = Rules.GOODS[id]
					return id != "axe" and g.kind != "service" and not g.name in parts[home.get(g.kind, 1) - 1])
				_tell("every good lies where one looks for it %s" % [wrong], wrong.is_empty())
			await _point(m.find_children("Shield0", "Button", true, false).filter(func(b: Node) -> bool: return not b.is_queued_for_deletion())[-1])
			await _wait(0.3)
		Game.state = kept

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		await _wait(3.0)
		p = main.player
		p.control = true
		Game.settings.difficulty = 1
		var m := main.menu
		# The purse
		Game.state.coins = 80
		_tell("what costs too much is not sold", not Game.buy("plate") and Game.state.coins == 80 and not Game.owns("plate"))
		_tell("eighty coins are bracers, and then no jack", Game.buy("bracers") and not Game.buy("jack") and Game.state.coins == 80 - Rules.asks("bracers"))
		Game.state.coins = 2000
		for id: String in ["estoc", "mace", "hammer", "jack", "buff", "plate", "vambraces"]:
			Game.buy(id)
		_tell("nobody buys the same coat twice", not Game.buy("buff") and Game.state.coins == 2000 - ["estoc", "mace", "hammer", "jack", "buff", "plate", "vambraces"].reduce(func(sum: int, id: String) -> int: return sum + Rules.asks(id), 0))
		Game.state.ore = 7
		var had: int = Game.state.coins
		Game.sell_ore(5)
		_tell("silver becomes coins", Game.state.ore == 2 and Game.state.coins == had + 10)
		had = Game.state.coins
		for n in 200:
			p.felled(false)
		_tell("two hundred of the fallen carry a few coins: %d" % (Game.state.coins - had), Game.state.coins - had > 45 and Game.state.coins - had < 135)
		# For the road
		var blank := Fog.share()
		Game.state.coins = Rules.asks("map") + Rules.asks("horseshoe")
		_tell("the drovers' map uncovers every village", Game.buy("map") and Fog.share() > blank and Waysides.bells.all(func(q: Array) -> bool: return Fog.seen(q[1], q[3])))
		_tell("horseshoes, bought once", Game.buy("horseshoe") and Game.owns("horseshoe") and Game.state.coins == 0)
		# Armor
		var sore := func() -> float:
			p.hp = p.max_hp
			p._iframes = 0.0
			p.enter("move")
			var f := _foe("runner", 0, 3)
			p.take(f, 40.0, {"anim": "light_1"})
			var lost := p.max_hp - p.hp
			f.queue_free()
			p.enter("move")
			return lost
		var bare: float = sore.call()
		for id: String in ["jack", "buff", "plate"]:
			Game.wear(id)
			p.refresh()
			var worn: float = sore.call()
			_tell("%s: a blow of %.0f becomes %.0f" % [id, bare, worn], is_equal_approx(worn, bare * (1.0 - Rules.GOODS[id].gives.guard)))
			_tell("%s is on him, moved by his own bones" % id, not p.person._armor.is_empty() and p.person._armor.all(func(q: MeshInstance3D) -> bool: return q.skin != null and q.get_node(q.skeleton) == p.person.skeleton))
			for pose: Array in [["idle", 0.6], ["jog_f", 0.25], ["heavy", 0.42], ["roll", 0.3]]:
				p.set_physics_process(false)
				p.person.play(pose[0], 0.0)
				await _wait(pose[1])
				await _look("%s_%s" % [id, pose[0]])
			p.set_physics_process(true)
		Game.wear("plate")
		Game.wear("vambraces")
		p.refresh()
		_tell("what is taken off is off", Game.state.body == "" and p.person._armor.size() > 0)
		Game.wear("vambraces")
		# Weapons
		var axe := p.power()
		for id: String in ["estoc", "mace", "hammer"]:
			Game.wear(id)
			p.refresh()
			p.enter("move")
			var f := _foe("brute", 0, 1.9)
			p.facing = PI
			p.press_key("light")
			var hit := await _until(func() -> bool: return f.hp < 900.0, 2.5)
			_tell("%s: it lands, %.0f damage a blow beside %.0f" % [id, p.power(), axe], hit and is_equal_approx(p.power(), axe * Rules.GOODS[id].dmg))
			await _look(id)
			f.queue_free()
			await _until(func() -> bool: return p.state == "move", 2.5)
		p.press_key("parry")
		await _wait(0.2)
		Game.wear("axe")
		p.refresh()
		# Food and drink
		for id: String in ["ham", "bread", "ale", "wine", "schnapps", "schnapps", "root", "whetstone", "candle"]:
			Game.state.goods[id] = Game.count(id) + 1
		var full := p.max_hp
		p.consume("ham")
		_tell("ham gives 30 health", p.max_hp == full + 30.0 and Game.count("ham") == 0)
		p.consume("bread")
		_tell("a second meal takes the place of the first", p.max_hp == full + 10.0)
		p.consume("whetstone")
		_tell("a fresh edge bites deeper", is_equal_approx(p.power(), axe * 1.08))
		p.consume("ale")
		_tell("one ale leaves him steady", Game.tipsy() == 0.0)
		p.consume("wine")
		_tell("a second drink does not", Game.tipsy() > 0.2)
		p.consume("schnapps")
		_tell("after the third there is no fourth", not p.consume("schnapps") and Game.count("schnapps") == 1)
		_tell("he hits harder and is hit harder", is_equal_approx(p.power(), axe * 1.20) and is_equal_approx(sore.call(), bare * 1.1))
		await _wait(1.0)
		await RenderingServer.frame_post_draw
		if args.has("shots"):
			get_viewport().get_texture().get_image().save_jpg(args.shots + "tipsy.jpg", 0.85)
		p.consume("root")
		_tell("bitter root clears the head", Game.tipsy() == 0.0)
		p.small = true
		_tell("a child is served nothing", not p.consume("candle") and Game.count("candle") == 1)
		p.small = false
		for k: String in Game.state.meal:
			Game.state.meal[k][1] = 0.05
		await _wait(0.5)
		_tell("everything wears off", Game.state.meal.is_empty() and p.max_hp == full and is_equal_approx(p.power(), axe))
		# The skills of the merchant and the wayfarer
		Game.state.skills = ["m1", "m2", "m3", "m4", "m5", "m6", "s6", "y2", "y4"]
		_tell("a haggler pays a tenth less", Rules.asks("plate") == 306 and Rules.pays() == 3)
		Game.state.xp = 0
		Game.add_xp(20)
		_tell("open ears learn more", Game.state.xp == 23)
		Game.wear("plate")
		_tell("armor made to measure", is_equal_approx(Game.boon("guard"), 0.225))
		p.wrath = 0.0
		p.rest()
		_tell("a bell wakes his wrath", p.wrath == 50.0)
		Game.state.skills = []
		# The save
		var kept: Dictionary = JSON.parse_string(JSON.stringify(Game.state))
		Game.save_path = "user://trade_test.json"
		Game.save()
		var back := Game._read_save()
		_tell("what he owns is saved", back.get("body", "") == "plate" and back.gear.size() == Game.state.gear.size() and back.coins == Game.state.coins)
		for k: String in ["coins", "goods", "gear", "weapon", "body", "arms", "meal", "drunk"]:
			kept.erase(k)
		var f := FileAccess.open(Game.save_path, FileAccess.WRITE)
		f.store_string(JSON.stringify(kept))
		f.close()
		back = Game._read_save()
		_tell("an older save has a purse and an axe", back.get("coins", 0) == 12 and back.weapon == "axe" and back.gear == ["axe"])
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Game.save_path))
		Game.save_path = Game.SAVE
		# The shops
		Game.state.gear = ["axe", "jack"]
		Game.state.body = "jack"
		Game.state.coins = 280
		p.refresh()
		for who: String in Rules.SHOPS:
			m.shop(who)
			await _wait(1.0)
			_tell("%s is open" % who, m.open == "shop" and get_tree().paused)
			if args.has("shots"):
				for i in 3:
					await RenderingServer.frame_post_draw
					get_viewport().get_texture().get_image().save_jpg("%sshop_%s_%d.jpg" % [args.shots, who, i], 0.9)
					var e := InputEventAction.new()
					e.action = "ui_down"
					e.pressed = true
					Input.parse_input_event(e)
					await _wait(0.5)
		await _click_and_buy(m)
		m.shop("korbinian")
		await _wait(0.3)
		m._buy("buff")
		m._put_on("buff")
		_tell("bought over the counter and worn at once", Game.state.coins == 280 - Rules.asks("buff") and Game.state.body == "buff" and m.open == "shop")
		# What is done for him on the spot
		Game.state.coins = 100
		p.hp = 20.0
		m.shop("ottilie")
		await _wait(0.3)
		var rumour := Waysides.rumour(m._here())
		m._entry["shop_ottilie"] = "round"
		m._buy("round")
		await _wait(0.5)
		_tell("a round for the table: %s" % m._came[1], Fog.seen(rumour[0], rumour[1]) and Waysides.rumour(m._here()) != rumour and Game.count("round") == 0)
		if args.has("shots"):
			get_viewport().get_texture().get_image().save_jpg(args.shots + "round.jpg", 0.9)
		m._entry["shop_ottilie"] = "bath"
		m._buy("bath")
		_tell("a bath: %.0f of %.0f" % [p.hp, p.max_hp], p.hp == p.max_hp and Homestead.rested())
		var xp: int = Game.state.xp + Game.state.level * 10000
		m._buy("lesson")
		_tell("an hour with the sword-master", Game.state.xp + Game.state.level * 10000 > xp)
		m._buy("bread", 5)
		_tell("five loaves at once, %d coins left" % Game.state.coins, Game.count("bread") >= 5 and Game.state.coins == 100 - Rules.asks("round") - Rules.asks("bath") - Rules.asks("lesson") - 5 * Rules.asks("bread"))
		m.journal(3)
		await _wait(1.0)
		if args.has("shots"):
			get_viewport().get_texture().get_image().save_jpg(args.shots + "pockets.jpg", 0.9)
		m.close()
		_tell("and the night goes on", not get_tree().paused)
		if args.has("shots") and main.story.here("peddler"):
			var a: Vector3 = main.story.cast["peddler"].global_position
			var lens := Camera3D.new()
			main.add_child(lens)
			lens.fov = 50
			for i in 3:
				lens.look_at_from_position(a + [Vector3(0.6, 1.7, -4.2), Vector3(3.6, 1.8, -3.0), Vector3(-0.25, 1.6, -1.2)][i], a + Vector3(0, 1.0 if i < 2 else 1.5, 0))
				lens.make_current()
				await _wait(0.8)
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_jpg("%speddler_%d.jpg" % [args.shots, i], 0.9)
		Game.leave()


## The large land: there, in one piece, and quick enough. --mission=6 --abroad [--shots=dir/]
class Abroad extends Duel:
	func _shot(name_: String) -> void:
		if args.has("shots"):
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg(args.shots + name_ + ".jpg", 0.9)

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		await _wait(3.0)
		p = main.player
		p.control = true
		p.immortal = true
		var land: Valley = main.valley
		var t: Terrain = land.terrain
		var seam := 0.0
		for i in 2000:
			var a := randf_range(-767, 767)
			var side := randi() % 4
			var q := Vector2(a, 768) if side == 0 else (Vector2(a, -768) if side == 1 else (Vector2(768, a) if side == 2 else Vector2(-768, a)))
			seam = maxf(seam, absf(t.height(q.x * 1.00001, q.y * 1.00001) - t.height(q.x * 0.99999, q.y * 0.99999)))
		_tell("no step where the valley ends: %.3f m" % seam, seam < 0.12)
		var steep := 0.0
		var rough := 0
		for l: Array in land.wide.plan.roads:
			for i in range(1, l.size()):
				var a := Vector2(l[i - 1][0], l[i - 1][1])
				var b := Vector2(l[i][0], l[i][1])
				var s := absf(t.height(a.x, a.y) - t.height(b.x, b.y)) / maxf(a.distance_to(b), 1.0)
				steep = maxf(steep, s)
				rough += int(s > 0.32)
		_tell("every road can be walked: %d steep pieces, steepest %.2f" % [rough, steep], rough < 12)
		var t0 := Time.get_ticks_usec()
		t.patch(Vector2i(2048, 4096), 65)
		print("ABROAD one square of ground %.1f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
		t0 = Time.get_ticks_usec()
		land.wide._grow(Vector2i(8, 15))
		print("ABROAD one square of forest %.1f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
		main.wilds.set_process(false)
		var list: Array = land.wide.plan.places
		var pick := range(list.size()) if not args.has("few") else [0, 1, 7, 10]
		if args.has("place"):
			pick = Array(args.place.split(",")).map(func(n: String) -> int: return int(n))
		for i: int in pick:
			var at: Array = list[i]
			p.global_position = t.ground(Vector3(at[7][0] + 4.0, 0, at[7][1])) + Vector3.UP * 0.3
			p.yaw = atan2(-(at[1] - p.global_position.x), -(at[3] - p.global_position.z))
			p.pitch = -0.05
			p.enter("move")
			await _wait(0.4)
			var fell := absf(p.global_position.y - t.ground(p.global_position).y)
			await _wait(2.6)
			var worst := 0.0
			var sum := 0.0
			for f in 60:
				await get_tree().process_frame
				var d := get_process_delta_time()
				sum += d
				worst = maxf(worst, d)
			_tell("%s: stands on the ground (%.2f m), %d squares of forest, %.0f frames a second, longest %.0f ms" % [at[0], fell, land.wide._wood.size(), 60.0 / sum, worst * 1000.0], fell < 0.5 and p.is_on_floor() and land.wide._homes.has(i))
			await _shot("p%02d" % i)
		# Along the road, as fast as a horse
		var way: Array = land.wide.plan.roads[4]
		var gone := 0.0
		var late := 0
		var frames := 0
		var slow := 0
		var worst := 0.0
		for i in range(1, way.size()):
			var a := t.ground(Vector3(way[i - 1][0], 0, way[i - 1][1]))
			var b := t.ground(Vector3(way[i][0], 0, way[i][1]))
			var l := a.distance_to(b)
			var u := 0.0
			while u < 1.0:
				var d := get_physics_process_delta_time()
				u += 15.0 * d / l
				p.global_position = a.lerp(b, minf(u, 1.0)) + Vector3.UP * 0.2
				p.yaw = lerp_angle(p.yaw, atan2(-(b.x - a.x), -(b.z - a.z)), 0.05)
				await get_tree().process_frame
				frames += 1
				var took := get_process_delta_time()
				slow += int(took > 0.034)
				worst = maxf(worst, took)
				late += int(not land.wide._ground.has(Wide.square(p.global_position, Wide.GROUND)) and not Wide._inner(Wide.square(p.global_position, Wide.GROUND), Wide.GROUND))
			gone += l
			if gone > 420.0:
				break
		_tell("%.0f m at a gallop: the ground is always there, %d of %d frames slow, longest %.0f ms" % [gone, slow, frames, worst * 1000.0], late == 0)
		await _shot("road")
		p.global_position = t.ground(Vector3(-1450, 0, 6200)) + Vector3.UP * 0.3
		await _wait(2.0)
		_tell("the ice of the far lake carries him", t.on_ice(p.global_position) and p.is_on_floor() and p.surface() == "step_ice")
		p.pitch = 0.0
		await _shot("lake")
		p.global_position = t.ground(Vector3(0, 0, 290)) + Vector3.UP * 0.3
		await _wait(1.5)
		_tell("and home again everything outside is gone from memory: %d squares of ground" % land.wide._ground.size(), land.wide._ground.size() < 60)
		print("ABROAD memory: %.0f MB graphics, %.0f MB main" % [Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1e6, OS.get_static_memory_usage() / 1e6])
		Game.leave()


## The people outside the valley, their tasks and the mare: --mission=6 --folk [--shots=dir/]
## A city by day and by night: people in the streets, stalls, greetings and answers, everyone in their own bed, the axe on his back.
class Towns extends Folks:
	func _view(name_: String, from: Vector3, to: Vector3, fov := 60.0) -> void:
		if not args.has("shots"):
			return
		main.hud.offset = Vector2(9999, 0)
		lens.fov = fov
		lens.look_at_from_position(from, to)
		lens.make_current()
		await _wait(0.35)
		await _shot(name_)
		main.hud.offset = Vector2.ZERO
		p.cam.make_current()

	## So far back from the fire, seen from the middle of the square.
	func _from(mid: Vector3, row: Array, far: float, up: float) -> Vector3:
		var d := (mid - Vector3(row[1], mid.y, row[3])) * Vector3(1, 0, 1)
		return (d.normalized() if d.length() > 1.0 else Vector3.BACK) * far + Vector3.UP * up

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(lens)
		await _wait(3.0)
		p = main.player
		p.control = true
		p.immortal = true
		main.wilds._patrol = 1e9
		main.wilds._cry = 1e9
		p.quarry._next = 1e9
		Game.state.hour = 10.0 if args.get("part", "") != "bed" else 22.3
		var town: Town = main.wilds.town
		var story := main.story
		var i := int(args.get("place", "1"))
		var row: Array = main.valley.wide.plan.places[i]
		if args.get("part", "") == "home":
			await _kaltental()
			Game.leave()
			return
		var mid := main.valley.terrain.ground(main.wilds.folk._hearth(i))
		town._quiet = 1e9
		_to(mid + Vector3(5, 0, 7))
		await _until(func() -> bool: return town._place == i, 10.0)
		await _wait(9.0 if args.get("part", "") != "bed" else 1.0)
		var out := func() -> Array: return town.all.filter(func(r: Dictionary) -> bool: return r.a != null)
		var here: Array = out.call()
		_tell("%s: %d live here, %d in the street round him" % [ascii(row[0]), town.all.size(), here.size()], here.size() >= mini(8, town.all.size() / 2) or args.get("part", "") == "bed")
		var off := here.filter(func(r: Dictionary) -> bool: return r.want != "bed" and absf(r.a.global_position.y - main.valley.terrain.height(r.a.global_position.x, r.a.global_position.z)) > 0.12)
		for r: Dictionary in off:
			print("DUEL off the ground: %s at %s, %.2f, wants %s, pose %s" % [r.key, r.a.global_position, r.a.global_position.y - main.valley.terrain.height(r.a.global_position.x, r.a.global_position.z), r.want, r.spot])
		_tell("all of them on the ground", off.is_empty())
		if args.get("part", "") == "bed":
			await _indoors(row)
			Game.leave()
			return
		if args.get("part", "") == "night":
			await _night(i, row, mid)
			Game.leave()
			return
		var was := here.map(func(r: Dictionary) -> Vector3: return r.a.global_position)
		var sum := 0.0
		var worst := 0.0
		for f in 240:
			await get_tree().process_frame
			sum += get_process_delta_time()
			worst = maxf(worst, get_process_delta_time())
		var went := 0
		for k in here.size():
			went += int(here[k].a != null and is_instance_valid(here[k].a) and here[k].a.global_position.distance_to(was[k]) > 0.8)
		await _wait(6.0)
		for k in here.size():
			went += int(here[k].a != null and is_instance_valid(here[k].a) and here[k].a.global_position.distance_to(was[k]) > 3.0)
		_tell("%d walk about; %.0f frames a second, longest %.0f ms" % [went, 240.0 / sum, worst * 1000.0], went >= (3 if row[5] == "city" else 0) and 240.0 / sum > 45.0)
		var beds := {}
		var none := 0
		for r: Dictionary in town.all:
			none += int(r.house < 0 or beds.has([r.house, r.bed]))
			beds[[r.house, r.bed]] = true
		if none > 0:
			for h: Array in row[6]:
				if Town.HOUSES.has(h[0]):
					print("DUEL house %s: door %s, clear %s" % [h[0], town.door_of(h), town._clear(town.door_of(h))])
			print("DUEL lodged: ", town.all.map(func(r: Dictionary) -> String: return "%s/%s" % [r.house, r.get("bed", "-")]))
		_tell("everyone has a bed of their own, %d without" % none, none == 0)
		var keeps: Array = town.all.filter(func(r: Dictionary) -> bool: return r.shop.begins_with("st_"))
		_tell("%d stalls sell something, %d of their keepers stand there" % [keeps.size(), keeps.filter(func(r: Dictionary) -> bool: return r.a != null).size()], row[5] != "city" or keeps.size() >= 4 and keeps.all(func(r: Dictionary) -> bool: return r.a != null))
		await _view("day_wide", mid + _from(mid, row, 9.0, 5.0), mid + _from(mid, row, -30.0, 0.5))
		await _view("day_street", mid + _from(mid, row, 2.0, 1.7) + Vector3(2, 0, 0), mid + _from(mid, row, -20.0, 1.4))
		for r: Dictionary in keeps:
			if r.a:
				var f := Vector3(sin(r.a.facing), 0, cos(r.a.facing))
				await _view("shop_" + r.key, r.a.global_position + f * 4.2 + f.cross(Vector3.UP) * 1.3 + Vector3.UP * 1.75, r.a.global_position + Vector3.UP * 1.15, 50)
		await _view("above", mid + Vector3(60, 55, 80), mid, 60)
		if args.get("part", "") == "stand":
			await _stand()
			Game.leave()
			return
		if args.get("part", "") == "roofs":
			await _roofs()
			Game.leave()
			return
		if args.get("part", "") == "tour":
			await _tour()
			Game.leave()
			return
		if args.get("part", "") == "sit":
			await _sit_about()
			Game.leave()
			return
		await _sitters()
		if args.get("part", "") == "fort":
			await _tents(row)
			Game.leave()
			return
		# A greeting, and an answer with the right button held
		var one: Dictionary = here.filter(func(r: Dictionary) -> bool: return r.a != null and r.job == "about" and main.wilds.folk.asks(r.key).is_empty())[0]
		p.stowed = true
		p.refresh()
		town._quiet = 0.0
		town._met.clear()
		for r: Dictionary in town.all:
			town._declined[r.key] = 1 << 40
			if r != one:
				town._met[r.key] = 1 << 40
		_to(one.a.global_position + Vector3(sin(one.a.facing), 0, cos(one.a.facing)) * 1.9)
		var greeted := await _until(func() -> bool: return not story.offer.is_empty(), 6.0)
		_tell("%s says good day and waits for a word" % one.name, greeted)
		if greeted:
			await _wait(0.5)
			await _shot("offer")
			Input.action_press("heavy")
			await _wait(0.4)
			await _shot("answers")
			var state := p.state
			Input.action_press("ability_1")
			await _wait(0.1)
			Input.action_release("ability_1")
			Input.action_release("heavy")
			await _wait(0.2)
			_tell("answered by key, without a blow: %s, %s, %s" % [state, p.state, story.offer.keys()], story.offer.is_empty() and state == "move" and p.state == "move")
		await _wait(1.0)
		# A quest giver comes up to him
		var asks: Array = town.all.filter(func(r: Dictionary) -> bool: return r.a != null and not main.wilds.folk.asks(r.key).is_empty() and not Folk.STAY.has(r.key))
		if not asks.is_empty():
			var q: Dictionary = asks[0]
			town._declined.clear()
			for r: Dictionary in asks.slice(1):
				town._declined[r.key] = 1 << 40
			town._quiet = 0.0
			_to(q.a.global_position + Vector3(sin(q.a.facing), 0, cos(q.a.facing)) * 7.0)
			var hailed := await _until(func() -> bool: return story.offer.get("a") == q.a, 14.0)
			_tell("%s comes over and asks for help" % q.name, hailed)
			await _shot("hail")
			Game.autoplay = 0
			await _until(func() -> bool: return main.hud.in_cinema(), 6.0)
			await _wait(1.0)
			await _shot("hail_scene")
			await _until(func() -> bool:
				main.story._skip = true
				return Folk.step_of(main.wilds.folk.TASKS.filter(func(t: Dictionary) -> bool: return t.who == q.key)[0].id) == 0, 15.0)
			_tell("the task is taken on by an answer", Folk.open().size() == 1)
			Game.autoplay = -1
		await _wait(0.5)
		# The axe on his back
		p.refresh()
		await _wait(0.6)
		await _view("stowed", p.global_position - p.forward() * 2.2 + Vector3.UP * 1.6 + p.forward().cross(Vector3.UP) * 0.7, p.global_position + Vector3.UP * 1.2, 45)
		await _view("stowed_side", p.global_position + p.forward().cross(Vector3.UP) * 2.2 + Vector3.UP * 1.5, p.global_position + Vector3.UP * 1.2, 45)
		_tell("the axe hangs on his back", p.weapon == null and is_instance_valid(p._slung))
		p.press_key("light")
		await _wait(0.3)
		_tell("no blow while it hangs there", p.weapon == null and p.stowed and p.state == "move")
		p.stow(false)
		p.press_key("light")
		await _until(func() -> bool: return p.state == "attack", 1.5)
		_tell("a blow once it is in his hand", p.weapon != null and not p.stowed and p.state == "attack")
		await _wait(1.2)
		p.stow(true)
		if args.has("shots"):
			Engine.time_scale = 0.05
			for q in 6:
				await _wait(2.4)
				await _view("stow_%d" % q, p.global_position + (p.forward() * (1.9 if q < 3 else -1.9)) + p.forward().cross(Vector3.UP) * 1.5 + Vector3.UP * 1.7, p.global_position + Vector3.UP * 1.3, 45)
			Engine.time_scale = 1.0
		await _wait(0.8)
		_tell("stowed by key", p.stowed and p.state == "move")
		if args.get("part", "") != "day":
			await _night(i, row, mid)
		Game.leave()

	## The sky of the hour at once, not in the forty seconds it takes itself.
	func _hour(h: float) -> void:
		Game.state.hour = h
		main.story._sky = main.story.weather()
		main.story.air.set_mood(main.story._sky, 0.0)

	func _night(i: int, row: Array, mid: Vector3) -> void:
		var town: Town = main.wilds.town
		var story := main.story
		var out := func() -> Array: return town.all.filter(func(r: Dictionary) -> bool: return r.a != null)
		town._quiet = 1e9
		_hour(18.6)
		_to(mid + Vector3(5, 0, 7))
		await _wait(8.0)
		await _view("eve_wide", mid + _from(mid, row, 9.0, 5.0), mid + _from(mid, row, -30.0, 0.5))
		await _view("eve_street", mid + _from(mid, row, 2.0, 1.7) + Vector3(2, 0, 0), mid + _from(mid, row, -20.0, 1.4))
		await _shot("eve_hud")
		var late: int = out.call().size()
		_hour(22.3)
		await _wait(5.0)
		await _view("night_walk", mid + _from(mid, row, 9.0, 5.0), mid + _from(mid, row, -30.0, 0.5))
		await _until(func() -> bool: return out.call().size() <= 3, 100.0)
		var left: Array = out.call().filter(func(r: Dictionary) -> bool: return r.job != "watch")
		for r: Dictionary in left:
			print("LATE %s at %s, %.1f m from the door, %d corners to go, goal %s, want %s" % [r.key, r.a.global_position.snapped(Vector3.ONE * 0.1), r.a.flat_to_point(r.door), r.way.size(), r.a._goal != Vector3.INF, r.want])
		_tell("%d were out at dusk, %d are still on their way home at night" % [late, left.size()], left.size() <= 5 and left.all(func(r: Dictionary) -> bool: return r.want == "bed"))
		for r: Dictionary in left:
			print("TOWN still out: ", r.key, " ", r.want, " way ", r.way.size(), " to door ", r.a.flat_to_point(r.door))
		await _view("night_street", mid + _from(mid, row, 2.0, 1.7) + Vector3(2, 0, 0), mid + _from(mid, row, -20.0, 1.4))
		await _indoors(row)
		var before: float = Game.state.hour
		await town.sleep_until(7.0)
		_tell("slept until %.1f" % Town.hour(), absf(Town.hour() - 7.0) < 0.3 and Game.state.hour > before)
		await _wait(3.0)
		await _shot("morning")

	## Nobody's way leads through a house, and nobody walks on one. In every place with people, or --stops=1,8.
	func _roofs() -> void:
		var town: Town = main.wilds.town
		var bad := 0
		var was := 0
		var ways := 0
		var high := []
		for i in main.wilds.folk.places().size():
			if args.has("stops") and not str(i) in args.stops.split(","):
				continue
			_to(main.valley.terrain.ground(main.wilds.folk._hearth(i)) + Vector3(3, 0, 3))
			await _wait(4.0)
			var ends: Array = town._haunts + town._fires
			for r: Dictionary in town.all:
				if r.house >= 0 and Town.HOUSES.has(town._rows[r.house][0]):
					ends.append([r.door])
			if ends.size() < 2:
				continue
			var here := 0
			for k in 160:
				var a: Vector3 = ends[(k * 7) % ends.size()][0]
				var b: Vector3 = ends[(k * 13 + 5) % ends.size()][0]
				ways += 1
				var at := a
				for q: Vector3 in town._route(a, b, Vector2(0.5, 0.5)):
					var h := town._walls.filter(func(h: Array) -> bool: return Town.through(h, Vector2(at.x, at.z), Vector2(q.x, q.z), 0.0))
					here += h.size()
					if not h.is_empty() and here < 6:
						print("ROOF %d: %s on the way %s to %s; ends clear: %s %s" % [i, h[0], at.snapped(Vector3.ONE * 0.1), q.snapped(Vector3.ONE * 0.1), town._clear(a), town._clear(b)])
					at = q
				was += town._walls.filter(func(h: Array) -> bool: return Town.through(h, Vector2(a.x, a.z), Vector2(b.x, b.z), 0.0)).size()
			bad += here
			var t0 := Time.get_ticks_msec()
			while Time.get_ticks_msec() - t0 < 5000:
				for r: Dictionary in town.all:
					if r.a and is_instance_valid(r.a) and not r.has("cover"):
						var up: float = r.a.global_position.y - main.valley.terrain.ground(r.a.global_position).y
						if up > 1.0 and not r.key in high:
							high.append(r.key)
							print("ROOF %s in place %d, %.1f m up at %s" % [r.key, i, up, r.a.global_position])
				await get_tree().physics_frame
			print("ROOF place %d: %d of 160 ways through a house" % [i, here])
		_tell("%d ways: %d walls on the straight line, %d on the way they take" % [ways, was, bad], bad == 0)
		_tell("nobody walks on a roof: %s" % [high], high.is_empty())

	## A door is neither in the snow nor above the air: what one steps on before each house near him, against its sill.
	func _doors(i: int, bad: Array) -> int:
		var n := 0
		var space := p.get_world_3d().direct_space_state
		var most := []
		for m: MeshInstance3D in main.valley.wide.find_children("*", "MeshInstance3D", true, false):
			var kind: String = String(m.get_meta("house", ""))
			if kind == "" or m.global_position.distance_to(p.global_position) > 150.0:
				continue
			n += 1
			var size: Array = Town.HOUSES[kind]
			var f := m.global_transform * Vector3(Valley.door_x(size[1]), 0, size[0] + 1.7)
			var up: float = main.valley.terrain.height(f.x, f.z) - m.global_position.y
			var q := PhysicsRayQueryParameters3D.create(f + Vector3.UP * 1.5, f + Vector3.DOWN * 4.0, 1)
			var hit := space.intersect_ray(q)
			most.append([-up if up < 0.0 else m.get_child_count() * 0.0, m])
			if up > 0.25 or hit.is_empty() or hit.position.y < m.global_position.y - 0.45:
				bad.append([i, kind, m.global_position.snapped(Vector3.ONE * 0.1), snappedf(up, 0.01)])
		most.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		if args.has("shots") and not most.is_empty():
			var m: MeshInstance3D = most[0][1]
			steep.append([i, snappedf(most[0][0], 0.1)])
			var x := Valley.door_x(Town.HOUSES[String(m.get_meta("house"))][1])
			var z: float = Town.HOUSES[String(m.get_meta("house"))][0]
			await _view("steps_%d" % i, m.global_transform * Vector3(x + 4.5, 2.6, z + 7.0), m.global_transform * Vector3(x, 0.2, z), 55)
		return n

	var steep := []

	## Where everybody stands, in every place, in the morning, at noon and by the evening fire: feet on what is under them, nobody in a wall or in somebody else.
	func _stand() -> void:
		var bad := {}
		var n := 0
		var doors := 0
		var shut := []
		main.wilds.ways._next = 1e9
		var stops: Array = range(main.wilds.folk.places().size()) + [-1]
		for i: int in stops:
			if args.has("stops") and not str(i) in args.stops.split(","):
				continue
			_to(Vector3(12, 0, 8) if i < 0 else main.wilds.folk._hearth(i) + Vector3(3, 0, 3))
			await _wait(2.0)
			doors += await _doors(i, shut)
			for h: float in [9.0, 12.4, 19.0]:
				Game.state.hour = h
				await _wait(6.0)
				var space := p.get_world_3d().direct_space_state
				var here: Array = get_tree().get_nodes_in_group("actors").filter(func(a: Actor) -> bool: return a.is_visible_in_tree() and a.global_position.distance_to(p.global_position) < 110.0 and a.global_position.y > -50.0)
				n += here.size()
				for a: Actor in here:
					var at := a.global_position
					var what := []
					var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.7, at + Vector3.DOWN * 2.0, 1)
					var hit := space.intersect_ray(q)
					if hit.is_empty():
						what.append("nothing under the feet")
					elif absf(at.y - hit.position.y) > 0.12:
						what.append("%.2f m off %s" % [at.y - hit.position.y, hit.collider.name])
					var s := CapsuleShape3D.new()
					s.radius = 0.16
					s.height = 0.9
					var c := PhysicsShapeQueryParameters3D.new()
					c.shape = s
					c.transform.origin = at + Vector3.UP * 1.05
					c.collision_mask = 1
					for o: Dictionary in space.intersect_shape(c, 4):
						what.append("in %s of %s" % [o.collider.name, o.collider.get_parent().name])
					for b: Actor in here:
						if b.get_instance_id() > a.get_instance_id() and at.distance_to(b.global_position) < 0.42:
							what.append("in %s, %.2f m" % [b.name, at.distance_to(b.global_position)])
					if not what.is_empty():
						var key := "%s in %d at %.0f" % [a.name, i, h]
						bad[key] = what
						print("STAND %s %s [%s] %s goal %s" % [key, at.snapped(Vector3.ONE * 0.1), a.rest, what, a._goal != Vector3.INF])
						if args.has("shots") and bad.size() < 25:
							var f := Vector3(sin(a.facing), 0, cos(a.facing))
							await _view("stand_%s_%d_%.0f" % [a.name.validate_filename(), i, h], at + f * 2.6 + f.cross(Vector3.UP) * 1.2 + Vector3.UP * 1.9, at + Vector3.UP * 0.9, 55)
			print("STAND place %d done" % i)
		_tell("the highest steps: %s" % [steep.slice(0, 3)], true)
		_tell("%d people looked at, %d of them not where a body can be" % [n, bad.size()], bad.is_empty())
		_tell("%d doors, not to be used: %s" % [doors, shut], shut.is_empty() and doors > 0)

	## Pictures of what stands beside the roads and of the places, for the eye. --at=0,3 takes the first and the fourth of each kind.
	func _tour() -> void:
		main.wilds.ways._next = 1e9
		var list: Array = Waysides.steads()
		var kinds := {}
		for q: Array in list:
			kinds.get_or_add(q[5], []).append(q)
		var far := float(args.get("far", "13"))
		if args.has("hour"):
			Game.state.hour = float(args.hour)
		for kind: String in kinds:
			if args.has("kind") and not kind in args.kind.split(","):
				continue
			for n: String in String(args.get("at", "0")).split(","):
				var q: Array = kinds[kind][int(n) % kinds[kind].size()]
				var look: float = q[7]
				var c: Vector3 = main.valley.terrain.ground(Vector3(q[1], 0, q[3]))
				var out := Vector3(sin(look), 0, cos(look))
				var from: Vector3 = main.valley.terrain.ground(c + out * far + out.cross(Vector3.UP) * far * 0.45)
				_to(main.valley.terrain.ground(c + out * 20.0))
				p.visible = false
				await _wait(3.2)
				await _view("tour_%s_%s" % [kind, n], from + Vector3.UP * 2.0, c + Vector3.UP * (1.0 + far * 0.08), 58)
				p.visible = true
		if not args.has("stops"):
			return
		# And down the streets of every place, from the fire outwards
		var all: Array = main.wilds.folk.places()
		for i in all.size():
			if not str(i) in args.stops.split(","):
				continue
			var c: Vector3 = main.valley.terrain.ground(main.wilds.folk._hearth(i))
			_to(c + Vector3(3, 0, 3))
			p.visible = false
			await _wait(4.0)
			for k in 2:
				var a := k * PI + 0.6
				var from: Vector3 = main.valley.terrain.ground(c + Vector3(sin(a), 0, cos(a)) * 24.0)
				await _view("place_%d_%d" % [i, k], from + Vector3.UP * 5.0, c + Vector3.UP * 1.0, 62)
			p.visible = true

	## The others who sit: in Kaltental, at a travellers' fire, and the children in the lair.
	func _sit_about() -> void:
		var s := main.story
		var man: Actor = s.cast.man_2
		var shot := func(a: Actor, name_: String) -> void:
			var f := Vector3(sin(a.facing), 0, cos(a.facing))
			await _view(name_, a.global_position + f.cross(Vector3.UP) * 2.0 + f * 0.5 + Vector3.UP * 0.9, a.global_position + Vector3.UP * 0.55, 45)
		_to(man.global_position + Vector3(0, 0, 4))
		await _wait(1.0)
		await shot.call(man, "sit_anton")
		var row: Array = Waysides.steads().filter(func(q: Array) -> bool: return q[5] == "fire")[0]
		_to(main.valley.terrain.ground(Vector3(row[8][0] + 4.0, 0, row[8][1] + 4.0)))
		await _until(func() -> bool: return get_tree().get_nodes_in_group("actors").any(func(a: Node3D) -> bool: return a is Actor and a.rest == "sit" and a.global_position.distance_to(p.global_position) < 14.0), 20.0)
		await _wait(1.0)
		for a: Node3D in get_tree().get_nodes_in_group("actors"):
			if a is Actor and a.rest == "sit" and a.global_position.distance_to(p.global_position) < 14.0:
				await shot.call(a, "sit_road")
		await s.into("lair", 0, -100, PI)
		var kid := s.actor("child_3", s.in_room("lair", 1.9, -103.0), -2.4, "sit")
		await _wait(1.0)
		await shot.call(kid, "sit_leni")
		s.dismiss("child_3", true)

	## Whoever sits has something under them.
	func _sitters() -> void:
		var town: Town = main.wilds.town
		var n := 0
		var air := []
		for w: Array in town._fires + town.all.map(func(r: Dictionary) -> Array: return r.post):
			if w.is_empty() or w[2] != "sit":
				continue
			n += 1
			if not town._wares.any(func(s: Node3D) -> bool: return s.is_in_group("seats") and s.global_position.distance_to(w[0]) < 0.5):
				air.append(w[0])
		_tell("%d places to sit, each with a seat" % n, air.is_empty())
		var twice := []
		for r: Dictionary in town.all:
			for o: Dictionary in town.all:
				if r.n < o.n and r.way.is_empty() and o.way.is_empty() and is_instance_valid(r.a) and is_instance_valid(o.a) and r.a.visible and o.a.visible and r.a.global_position.distance_to(o.a.global_position) < 0.35:
					twice.append([r.name, o.name])
		_tell("nobody stands in another %s" % ascii(str(twice)), twice.is_empty())
		var a := Actor.make(main.story.main, "sitter", town._fires.filter(func(w: Array) -> bool: return w[2] == "sit")[0][0], 0.0, "sit", "farmer_a") if town._fires.any(func(w: Array) -> bool: return w[2] == "sit") else null
		if a:
			var w: Array = town._fires.filter(func(q: Array) -> bool: return q[2] == "sit")[0]
			a.put(w[0], w[1], "sit")
			await _wait(1.0)
			# Whoever has the place already is not in the picture
			for r: Dictionary in town.all:
				if is_instance_valid(r.a) and r.a.global_position.distance_to(w[0]) < 0.7:
					r.a.visible = false
			var f := Vector3(sin(w[1]), 0, cos(w[1]))
			var s := Vector3(f.z, 0, -f.x)
			print("  hips %s from the feet, in the sitter's own directions" % [Basis(Vector3.UP, w[1]).inverse() * (a.person.bone_position("pelvis") - a.global_position)])
			await _view("sit_side", w[0] + s * 2.2 + Vector3.UP * 0.9, w[0] + Vector3.UP * 0.6, 45)
			await _view("sit_front", w[0] + f * 1.9 + s * 1.2 + Vector3.UP * 1.3, w[0] + Vector3.UP * 0.6, 45)
			a.queue_free()

	## A fort: at night the soldiers lie in their open tents.
	func _tents(row: Array) -> void:
		var town: Town = main.wilds.town
		_hour(22.8)
		var lie := func() -> Array: return town.all.filter(func(r: Dictionary) -> bool: return r.has("cover"))
		await _until(func() -> bool: return lie.call().size() == town.all.size(), 45.0)
		var in_: Array = lie.call()
		_tell("%d of %d lie in their tents" % [in_.size(), town.all.size()], in_.size() == town.all.size())
		for r: Dictionary in in_.slice(0, 2):
			var b: Array = town._rows[r.house]
			var at: Vector3 = main.valley.terrain.ground(Vector3(b[1], 0, b[2]))
			await _view("tent_" + r.key, at + Vector3(0.5, 1.7, 2.7).rotated(Vector3.UP, b[3]), at + Vector3.UP * 0.2)
			var hips: Vector3 = r.a.person.bone_position("pelvis")
			var head: Vector3 = r.a.person.bone_position("head")
			_tell("%s: hips %.2f m over the ground, head %.2f" % [r.name, hips.y - at.y, head.y - at.y], absf(hips.y - at.y - 0.28) < 0.25 and absf(head.y - hips.y) < 0.3)
		_hour(8.0)
		await _wait(6.0)
		_tell("up in the morning", lie.call().is_empty() and town.all.all(func(r: Dictionary) -> bool: return r.a == null or r.a.is_physics_processing()))

	## The village of the story: to bed at ten, up at six, and awake at once when a scene begins.
	func _kaltental() -> void:
		var story: Story = main.story
		_to(Vector3(2, 0, 318))
		_hour(20.0)
		await _wait(3.0)
		var who := story._homes.keys().filter(func(w: String) -> bool: return story.here(w))
		var up := func() -> int: return who.filter(func(w: String) -> bool: return story.here(w) and story.cast[w].visible).size()
		_tell("%d of Kaltental's %d are about at eight" % [up.call(), who.size()], up.call() == who.size() and who.size() >= 8)
		_hour(22.2)
		await _wait(12.0)
		await _shot("home_walk")
		await _until(func() -> bool: return up.call() == 0, 45.0)
		_tell("%d are still about after ten" % up.call(), up.call() == 0)
		await _shot("home_night")
		# Behind Lena's door, and the innkeeper's
		var town: Town = main.wilds.town
		await _until(func() -> bool: return town._place == Town.KALTENTAL, 5.0)
		for k: int in [4, 1]:
			var o := await _go_into(k)
			var there := town._lodged.filter(func(r: Dictionary) -> bool: return r.house == k and r.has("cover"))
			_tell("%d of Kaltental lie in bed here" % there.size(), there.size() == Story.LODGING.values().filter(func(h: int) -> bool: return h == k).size())
			var h: MeshInstance3D = o.node
			for r: Dictionary in there.filter(func(q: Dictionary) -> bool: return Folk.PEOPLE.has(q.key)):
				var own: Actor = story.cast[r.key]
				var by: Vector3 = Rooms.beside(o.kind, r.bed)
				Game.autoplay = 0
				p.global_position = h.global_transform * (by + Vector3(0.6, 0.1, 0))
				await _view("home_in_%d" % k, h.global_transform * (by + Vector3(1.6, 1.7, -1.0)), h.global_transform * (Rooms.bed(o.kind, r.bed)[0] + Vector3.UP * 0.6))
				var on: Actor = r.a
				var middle := on.global_position
				_tell("the key wakes %s" % r.name, String(r.spot.get("words", "")).begins_with("Wake"))
				r.spot.what.call()
				await _wait(0.5)
				while main.hud.in_cinema() or not story.offer.is_empty():
					story._skip = true
					await get_tree().process_frame
				var far := 0.0
				for t in 16:
					await _wait(0.5)
					far = maxf(far, on.flat_to_point(middle) if is_instance_valid(on) and on.visible else 99.0)
				_tell("%s, woken and spoken to, stays in the room: %.1f m at most" % [r.name, far], far < 4.6)
				_tell("and the village still has its own %s" % r.name, story.cast[r.key] == own and own != on)
				await _shot("woken_" + r.key)
			Game.autoplay = -1
			_to(Town.door_of(town._rows[k]))
			await _wait(0.6)
		story.cine(true, true)
		_tell("a scene finds all of them awake", up.call() == who.size())
		story.uncine()
		await _wait(8.0)
		_hour(6.2)
		await _wait(2.0)
		_tell("and in the morning they are up again: %d" % up.call(), up.call() == who.size() and story._abed.is_empty())
		await _wait(6.0)
		await _shot("home_morning")
		town._met.clear()
		town._quiet = 0.0
		var one: Actor = story.cast.man_1
		await _until(func() -> bool:
			_to(one.global_position + Vector3(0, 0, 1.8))
			return not story.offer.is_empty(), 12.0)
		_tell("a neighbour greets him", story.offer.get("a") == one)

	## Behind a door, where most of them sleep.
	func _indoors(row: Array) -> void:
		var town: Town = main.wilds.town
		var story := main.story
		var n := {}
		for r: Dictionary in town.all:
			if r.a == null and town.plan(r)[0] == "bed":
				n[r.house] = n.get(r.house, 0) + 1
		var full: int = n.keys().reduce(func(a: int, b: int) -> int: return b if n[b] > n[a] else a)
		var o := await _go_into(full)
		var h: MeshInstance3D = o.node
		await _shot("in")
		_tell("no film of the town while he is in a house", not main.hud.in_cinema())
		var there := town.all.filter(func(r: Dictionary) -> bool: return r.house == full and (r.has("cover") or r.has("woken") or r.want == "bed" and r.has("room")))
		_tell("%d lie in bed behind the door or are on their way to it, of %d" % [there.size(), n[full]], there.size() == n[full])
		# Who came home behind him goes round him and up to bed
		var t0 := Time.get_ticks_msec()
		await _until(func() -> bool: return there.all(func(r: Dictionary) -> bool: return r.has("cover")), 30.0)
		_tell("and all of them get there, after %.0f s" % ((Time.get_ticks_msec() - t0) / 1000.0), there.all(func(r: Dictionary) -> bool: return r.has("cover")))
		for r: Dictionary in there:
			var b := Rooms.bed(o.kind, r.bed)
			var back := h.global_transform.affine_inverse()
			var hips: Vector3 = back * r.a.person.bone_position("pelvis") - b[0]
			var head: Vector3 = back * r.a.person.bone_position("head") - b[0]
			_tell("%s lies in it: hips %.2f m beside the middle, %.2f high, head %.2f" % [r.name, Vector2(hips.x, hips.z).length(), hips.y, head.y], Vector2(hips.x, hips.z).length() < 0.25 and (head.z < hips.z) == (b[1] == 0.0) and absf(head.y - 0.8) < 0.3)
			await _view("bed_%d" % r.bed, h.global_transform * (b[0] + Vector3(0.7, 1.6, -1.0 if b[1] != 0.0 else 1.0)), h.global_transform * (b[0] + Vector3.UP * 0.6), 60)
		_to(Town.door_of(row[6][full]))
		await _wait(1.0)
		_tell("outside again", Rooms.it.within == null)

	## Stands him in the hall of a house, and waits until it is furnished and peopled.
	func _go_into(k: int) -> Dictionary:
		var town: Town = main.wilds.town
		var b: Array = town._rows[k]
		_to(Town.door_of(b))
		if not await _until(func() -> bool: return not Rooms.it.found(b[1], b[2]).is_empty(), 12.0):
			_tell("%s %d is furnished" % [b[0], k], false)
			return {}
		# Nobody goes in while the town is being shown to him
		await _wait(1.0)
		await _until(func() -> bool: return not main.hud.in_cinema(), 12.0)
		var o := Rooms.it.found(b[1], b[2])
		p.global_position = o.node.global_transform * (Rooms.way(o.kind, Vector3.ZERO)[1] + Vector3.UP * 0.1)
		p.velocity = Vector3.ZERO
		await _wait(1.5)
		_tell("%s %d: he stands on its floor, under its roof" % [b[0], k], Rooms.it.within == o.node and absf((o.node.global_transform.affine_inverse() * p.global_position).y - Rooms.GROUND) < 0.12)
		return o

	static func ascii(s: String) -> String:
		return s.to_ascii_buffer().get_string_from_ascii()


class Folks extends Abroad:
	var lens := Camera3D.new()

	func _portrait(who: String) -> void:
		if not args.has("shots"):
			return
		var a: Actor = main.wilds.folk._here[who]
		var head: Vector3 = a.person.skeleton.global_transform * a.person.skeleton.get_bone_global_pose(a.person.skeleton.find_bone("head")).origin
		var f := Vector3(sin(a.facing), 0, cos(a.facing))
		lens.fov = 30
		lens.look_at_from_position(head + f.rotated(Vector3.UP, 0.35) * 1.5 + Vector3.UP * 0.02, head + Vector3.DOWN * 0.10)
		lens.make_current()
		main.hud.offset = Vector2(9999, 0)
		await _wait(0.15)
		await _shot("f_" + who)
		if Folk.WORK.has(who):
			var at: Vector3 = main.wilds.folk._stands[who].get_child(0).global_position
			lens.fov = 50
			lens.look_at_from_position(at + f * 2.3 + Vector3.UP * 1.9, at + Vector3.UP * 0.75)
			await _wait(0.15)
			await _shot("w_" + who)
		main.hud.offset = Vector2.ZERO
		p.cam.make_current()

	func _rooms_and_woods() -> void:
		var v: Valley = main.valley
		_to(Valley.HOME + Vector3(0, 0, 14))
		await _wait(3.0)
		main.hud.offset = Vector2(9999, 0)
		lens.fov = 65
		lens.make_current()
		var views := [[Vector3(-0.2, 1.7, 0.4), Vector3(3.2, 0.7, -0.6)], [Vector3(1.0, 1.6, 0.6), Vector3(-4.0, 0.8, 0.2)], [Vector3(1.0, 1.6, 1.0), Vector3(0.6, 0.7, -3.2)], [Vector3(2.0, 1.45, -0.2), Vector3(3.1, 0.75, 0.0)]]
		for i in views.size():
			lens.look_at_from_position(Valley.HOME + views[i][0], Valley.HOME + views[i][1])
			await _wait(0.3)
			await _shot("room_%d" % i)
		for i in 4:
			for m: Node in v.get_children():
				if not m is MultiMeshInstance3D or m.multimesh.mesh != v._stones[Valley.LITTER + i][0]:
					continue
				var at: Vector3 = m.global_transform * m.multimesh.get_instance_transform(0).origin
				_to(at + Vector3(4.5, 0, 9.0))
				await _wait(2.0)
				lens.look_at_from_position(v.terrain.ground(at + Vector3(0.5, 0, 2.6)) + Vector3.UP * 1.5, at + Vector3.UP * 0.3)
				await _wait(0.3)
				await _shot("wood_%d" % i)
				break
		main.hud.offset = Vector2.ZERO
		p.cam.make_current()

	func _to(at: Vector3) -> void:
		p.global_position = main.valley.terrain.ground(at) + Vector3.UP * 0.2
		p.enter("move")

	func _speak(who: String) -> void:
		var folk: Folk = main.wilds.folk
		# They may be on their way to their place still
		_to(folk._here[who].global_position + Vector3(1.4, 0, 1.0))
		await _wait(0.2)
		folk._talk(who)
		await _wait(0.1)
		while main.hud.in_cinema():
			main.story._skip = true
			await get_tree().process_frame
		await _wait(0.2)
		await _until(func() -> bool: return main.story.offer.is_empty(), 3.0)
		if get_tree().paused:
			main.menu.close()
		await _wait(0.1)

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(lens)
		await _wait(3.0)
		p = main.player
		p.control = true
		p.immortal = true
		main.wilds._patrol = 1e9
		main.wilds._cry = 1e9
		p.quarry._next = 1e9
		var folk: Folk = main.wilds.folk
		# At an hour when they are all about, and nobody runs up to him while he has business elsewhere
		Game.autoplay = 0
		Game.state.hour = 9.0
		main.wilds.town._quiet = 1e9
		var met := 0
		var busy := 0
		for who: String in Folk.PEOPLE:
			_to(folk.home(who) + Vector3(2.4, 0, 2.4))
			if not await _until(func() -> bool: return folk._here.has(who), 20.0):
				_tell("%s is at home" % who, false)
				continue
			await _wait(0.5)
			if Folk.WORK.has(who):
				busy += int(await _until(func() -> bool: return folk._stands.has(who), 10.0))
			var a: Actor = folk._here[who]
			var off := absf(a.global_position.y - main.valley.terrain.height(a.global_position.x, a.global_position.z))
			met += int(off < 0.1)
			await _portrait(who)
		_tell("%d of %d people stand in their villages" % [met, Folk.PEOPLE.size()], met == Folk.PEOPLE.size())
		if args.has("shots"):
			await _rooms_and_woods()
		_tell("%d of %d places of work are set up" % [busy, Folk.WORK.size()], busy == Folk.WORK.size())
		var silent := []
		for q: Dictionary in Folk.TASKS:
			for l: Array in [q.hail] + q.ask + (q.steps + (Folk.OTHER[q.id].steps if Folk.OTHER.has(q.id) else [])).reduce(func(all: Array, s: Dictionary) -> Array: return all + s.get("say", []), []) + [q.late] + (Folk.OTHER[q.id].say + [Folk.OTHER[q.id].late] if Folk.OTHER.has(q.id) else []) + Country.FIRST.values() + [Country.CARTERS[0][1], Country.CARTERS[0][2], Country.CARTERS[1][1], Country.CARTERS[1][2]]:
				if not main.story._index.has(main.story._id(l[0], l[1])):
					silent.append(l[1])
		_tell("every line has its voice, %d missing" % silent.size(), silent.is_empty())
		# Every task from the asking to the reward
		var done := 0
		# Those with two ways are played twice
		var rows: Array = []
		for q: Dictionary in Folk.TASKS:
			if not args.has("task") or args.task == q.id:
				if not args.has("other"):
					rows.append([q, 0])
				if Folk.OTHER.has(q.id):
					rows.append([q, 1])
		for row: Array in rows:
			var q: Dictionary = row[0]
			Game.state.tasks.erase(q.id)
			Game.state.paths.erase(q.id)
			Game.autoplay = row[1]
			Game.state.track = "task:" + q.id
			_to(folk.home(q.who) + Vector3(1.6, 0, 1.6))
			await _until(func() -> bool: return folk._here.has(q.who), 20.0)
			await _speak(q.who)
			if Folk.step_of(q.id) != 0:
				_tell("%s: asked" % q.id, false)
				continue
			var coins: int = Game.state.coins
			var ok := true
			var steps := Folk.steps(q)
			ok = int(Game.state.paths.get(q.id, 0)) == row[1]
			for n in steps.size() if ok else 0:
				var s: Dictionary = steps[n]
				ok = Track.aim(main.story)[0].distance_to(folk.target(q)) < 2.0 or not s.has("at")
				var at := folk.target(q)
				if s.has("foes"):
					_to(at + Vector3(95, 0, 0) if n % 2 else at + Vector3(0, 0, 95))
					ok = await _until(func() -> bool: return main.wilds._live.has("task_" + q.id), 15.0)
					if ok:
						for f: Foe in main.wilds._live["task_" + q.id]:
							f._die(null)
				elif s.has("do"):
					_to(at + Vector3(0, 0, 1.7))
					p.yaw = 0.0
					ok = await _until(func() -> bool: return main.story._spot.get("task", "") == q.id, 8.0)
					if args.has("shots"):
						await _wait(0.6)
						await _shot("t_" + q.id)
					main.story.use_spot()
				else:
					if s.has("bring"):
						if s.bring == "ore":
							Game.state.ore += s.n
						else:
							Game.state.goods[{"meat": "venison", "fish": "char", "pelt": "hide", "food": "bread", "drink": "ale", "herb": "resin"}[s.bring]] = s.n
					var who: String = s.get("to", q.who)
					_to(folk.home(who) + Vector3(1.6, 0, 1.6))
					ok = await _until(func() -> bool: return folk._here.has(who), 20.0)
					await _speak(who)
				ok = ok and await _until(func() -> bool: return Folk.step_of(q.id) in [n + 1, -1], 8.0)
				if not ok:
					_tell("%s, way %d: step %d" % [q.id, row[1], n], false)
					break
			if ok:
				done += 1
				if Track.aim(main.story)[2] != "story":
					_tell("%s: the compass goes back to the story" % q.id, false)
				if Folk.step_of(q.id) != -1 or Game.state.coins < coins + q.pay:
					_tell("%s: finished and paid" % q.id, false)
		var all := rows.size()
		Game.autoplay = 0
		_tell("%d of %d tasks can be played from the asking to the reward" % [done, all], done == all)
		await _ride()
		Game.leave()

	func _ride() -> void:
		var way: Array = main.valley.wide.plan.roads[4]
		_to(Vector3(way[20][0], 0, way[20][1]))
		await _wait(2.5)
		var mare: Mare = main.mare
		p.facing = atan2(way[24][0] - way[20][0], way[24][1] - way[20][1])
		p.yaw = p.facing + PI
		_tell("he may whistle for the mare", Mare.may(p))
		mare.call_to()
		var came := await _until(func() -> bool: return not mare._coming, 14.0)
		_tell("she comes to him: %.1f m away" % mare.global_position.distance_to(p.global_position), came and mare.global_position.distance_to(p.global_position) < 3.6)
		if args.has("shots"):
			for q: Array in [["mare_side", 3.6, 1.45, 1.1], ["mare_face", 3.2, 0.35, 1.7]]:
				var c := mare.global_position + Vector3.UP * 1.25
				lens.fov = 40
				lens.look_at_from_position(c + Vector3(sin(mare.rotation.y + q[2]), 0.05, cos(mare.rotation.y + q[2])) * q[1] + Vector3.UP * (q[3] - 1.1), c)
				lens.make_current()
				await _wait(0.2)
				await _shot(q[0])
			p.cam.make_current()
		mare.mount()
		await _wait(0.6)
		_tell("he sits on her", p.state == "ride" and p.person.position.y > 0.8)
		var i := 22
		var fast := 0.0
		var sunk := 0.0
		var from := p.global_position
		var secs := 0.0
		p.bot = {"sprint": true, "move": Vector2(0, -1)}
		while secs < 22.0 and i < way.size() - 1:
			var d := Vector2(way[i][0] - p.global_position.x, way[i][1] - p.global_position.z)
			if d.length() < 9.0:
				i += 1
				continue
			p.yaw = lerp_angle(p.yaw, atan2(d.x, d.y) + PI, 0.12)
			await get_tree().physics_frame
			secs += get_physics_process_delta_time()
			fast = maxf(fast, mare._speed)
			sunk = maxf(sunk, absf(p.global_position.y - main.valley.terrain.height(p.global_position.x, p.global_position.z)))
			if args.has("shots") and absf(secs - 6.0) < 0.01:
				await _shot("ride_back")
			if args.has("shots") and absf(secs - 9.0) < 0.01:
				var c := p.global_position + Vector3.UP * 1.5
				lens.fov = 45
				lens.look_at_from_position(c + mare.global_basis.x * 5.2 + mare.global_basis.z * 2.5, c)
				lens.make_current()
				await _shot("ride_side")
				p.cam.make_current()
		_tell("a gallop along the road: %.0f m in %.0f s, up to %.1f m/s, never more than %.2f m from the ground" % [from.distance_to(p.global_position), secs, fast, sunk], from.distance_to(p.global_position) > 180.0 and fast > 12.5 and sunk < 0.7)
		p.bot = {"move": Vector2.ZERO}
		await _until(func() -> bool: return mare._speed < 0.1, 5.0)
		p.press_key("dodge")
		await _wait(0.5)
		_tell("and he gets off beside her", p.state != "ride" and p.mount == null and p.person.position.y == 0.0 and mare.visible and mare.global_position.distance_to(p.global_position) > 0.6)


## Everything between the villages, one after the other: --mission=6 --ways [--part=camp,wagon,trail,wolf,lake,rink,butts,ride,road] [--shots=dir/]
## The map, his marks, the compass, the skill tree and the small things of the country: --mission=6 --explore [--part=axe,help,map,land,people,drive,saddle,scenes,house,enter,horse,rock,stable,pipe,finish,film] [--stops] [--shots=dir/]
class Explorer extends Chase:
	func _to(at: Vector3) -> void:
		p.global_position = main.valley.terrain.ground(at) + Vector3.UP * 0.2
		p.enter("move")

	func _click(c: Chart, at: Vector2, button: MouseButton) -> void:
		var e := InputEventMouseButton.new()
		e.button_index = button
		e.pressed = true
		e.position = at
		c._gui_input(e)

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(lens)
		await _wait(3.0)
		p = main.player
		p.control = true
		p.immortal = true
		main.wilds._patrol = 1e9
		main.wilds._cry = 1e9
		p.quarry._next = 1e9
		Game.state.hour = 13.0
		var part: String = args.get("part", "axe,help,map,land")
		if part.contains("axe"):
			await _axe()
		if part.contains("people"):
			await _people()
		if part.contains("drive"):
			await _drive()
		if part.contains("march"):
			await _march()
		if part.contains("gaze"):
			await _gaze()
		if part.contains("trample"):
			await _run_over()
		if part.contains("saddle"):
			await _saddle()
		if part.contains("smooth"):
			await _smooth()
		if part.contains("tired"):
			await _tired()
		if part.contains("sextons"):
			await _sextons()
		if part.contains("scenes"):
			await _scenes()
		if part.contains("enter"):
			await _enter()
		if part.contains("house"):
			await _house()
		if part.contains("help"):
			await _help()
		if part.contains("map"):
			await _map()
		if part == "atlas":
			# Beside the clouds the snow must still look like land
			for q: Array in [["clouds_far", 0.12], ["clouds", 0.4]]:
				var c := await _chart()
				c.zoom(q[1] / c._scale, c.size / 2.0)
				await _wait(0.8)
				await _shot("atlas_" + q[0])
				main.menu.close()
				await _wait(0.3)
			# The small map with a cloud in its corner: they lift before he sees one there, so they are put back for the picture
			Game.settings.small_map = true
			await _wait(0.6)
			var gone := Fog.gone.duplicate()
			Fog.gone.fill(0)
			await get_tree().process_frame
			await _shot("atlas_mini_cloud")
			Fog.gone = gone
			print("  the hour %.1f, sky %s" % [Town.hour(), main.story.air.current])
			Game.settings.small_map = false
			# The whole sheet, as if he had been everywhere
			Fog.reveal(0.0, 0.0, 40000.0)
			_tell("no square that no cloud ever covered", is_equal_approx(Fog.share(), 1.0))
			_to(main.valley.terrain.ground(Vector3(-12, 0, 330)))
			await _wait(9.0)
			Game.settings.small_map = true
			await _wait(0.6)
			await _shot("atlas_mini")
			Game.settings.small_map = false
			for q: Array in [["all", 0.04], ["country", 0.12], ["villages", 0.3], ["valley", 0.75], ["near", 1.6]]:
				var c := await _chart()
				c.zoom(q[1] / c._scale, c.size / 2.0)
				await _wait(0.8)
				await _shot("atlas_" + q[0])
				main.menu.close()
				await _wait(0.3)
			print("atlas done")
			Game.leave()
			return
		if part.contains("land"):
			await _land()
		if part.contains("trip"):
			await _trip()
		if part.contains("mishap"):
			await _mishaps()
		if part.contains("hours"):
			await _hours()
		if part.contains("sides"):
			await _sides()
		if part.contains("stable"):
			await _stable()
		if part.contains("finish"):
			await _finish()
		if part.contains("legs"):
			await _legs()
		if part.contains("reel"):
			await _reel()
		if part.contains("deeds"):
			await _hands()
		if part.contains("kills"):
			await _kills()
		if part.contains("pipe"):
			await _pipe()
		if part.contains("stroll"):
			await _stroll()
		if part.contains("film"):
			await _film()
		if part.contains("crash"):
			await _crash()
		if part.contains("call"):
			await _called()
		if part.contains("ride"):
			await _ride()
		if part.contains("ghosts"):
			await _ghosts()
		if part.contains("herds"):
			await _herds()
		if part.contains("views"):
			await _views()
		if part.contains("ways"):
			await _ways()
		if part.contains("nooks"):
			await _nooks()
		if part.contains("crowd"):
			await _crowd()
		if part.contains("rock"):
			await _rock()
		if part.contains("horse"):
			await _horse()
		print("DUEL done")
		Game.leave()

	func _journey() -> Journey:
		return main.menu.find_children("*", "Journey", true, false)[0] if main.menu.open == "journey" else null

	## The figure walks over the map to another bell, faster when he wants, and by wagon.
	func _trip() -> void:
		var bells: Array = main.valley.land.shrines
		var row := func(n: String) -> int: return range(bells.size()).filter(func(i: int) -> bool: return bells[i][0] == n)[0]
		Fog.read("")
		Fog._recalled = true
		Journey.fate = "none"
		_to(Vector3(bells[row.call("Unterau")][1] + 3.0, 0, bells[row.call("Unterau")][3]))
		await _wait(2.0)
		var hour: float = Game.state.hour
		var to: int = row.call("Föhrenbad")
		main.wilds.arrive(to)
		await _until(func() -> bool: return _journey() != null, 5.0)
		var j := _journey()
		await _wait(0.5)
		var frames := Engine.get_process_frames()
		var began := Time.get_ticks_usec()
		await _until(func() -> bool: return j._at > j._long * 0.45, 20.0)
		print("  a picture of the journey every %.1f ms" % ((Time.get_ticks_usec() - began) / 1000.0 / (Engine.get_process_frames() - frames)))
		await _shot("trip_foot")
		var off := (j._stand.position + j._stand.size / 2.0).distance_to(j._chart.spot(j._point(j._at).x, j._point(j._at).y))
		_tell("the figure stands on its road: %.1f km, %.1f points off" % [j._long / 1000.0, off], off < 1.0)
		_tell("the clouds have parted behind it, not before it", Fog.seen(j._point(j._at * 0.6).x, j._point(j._at * 0.6).y) and range(int(j._at) + 900, int(j._long), 100).any(func(d: int) -> bool: return not Fog.seen(j._point(d).x, j._point(d).y)))
		var long := j._long
		await _until(func() -> bool: return main.menu.open == "" and p.control, 25.0)
		await _wait(0.8)
		_tell("he stands at the bell of %s" % Towns.ascii(bells[to][0]), p.global_position.distance_to(Vector3(bells[to][1], p.global_position.y, bells[to][3])) < 6.0 and not get_tree().paused and not get_tree().root.disable_3d)
		_tell("it took %.1f hours" % (Game.state.hour - hour), absf(Game.state.hour - hour - (long / Journey.PACE.foot if main.wilds.time_is_his() else 0.0)) < 0.25)
		await _shot("trip_there")
		# In a hurry
		began = Time.get_ticks_msec()
		main.wilds.arrive(row.call("Hohenwart"))
		await _until(func() -> bool: return _journey() != null, 5.0)
		await _wait(0.5)
		var press := InputEventAction.new()
		press.action = "interact"
		press.pressed = true
		Input.parse_input_event(press)
		await _until(func() -> bool: return main.menu.open == "" and p.control, 25.0)
		_tell("in a hurry it takes %.1f s" % ((Time.get_ticks_msec() - began) / 1000.0), Time.get_ticks_msec() - began < 6500)
		# By wagon, at night
		Game.state.hour = 20.0
		Game.state.coins = 200
		_to(main.wilds.carter.where(6) + Vector3(3, 0, 0))
		await _wait(1.0)
		main.wilds.carter.ride(5)
		await _until(func() -> bool: return _journey() != null, 5.0)
		j = _journey()
		await _until(func() -> bool: return j._at > j._long * 0.4, 20.0)
		await _shot("trip_wagon")
		await _until(func() -> bool: return main.menu.open == "" and p.control, 25.0)
		_tell("and the wagon takes him to Föhrenbad", p.global_position.distance_to(main.wilds.carter.where(5)) < 12.0)

	## Everything that can stop him, and going on afterwards.
	func _mishaps() -> void:
		var bells: Array = main.valley.land.shrines
		var a: Array = bells.filter(func(q: Array) -> bool: return q[0] == "Unterau")[0]
		var to: int = range(bells.size()).filter(func(i: int) -> bool: return bells[i][0] == "Salzbrück")[0]
		Game.state.coins = 60
		Game.state.goods = {"venison": 2}
		for id: String in Journey.MISHAPS:
			if args.has("only") and not id in args.only.split(","):
				continue
			for k in Journey.MISHAPS[id][4].size():
				Journey.fate = id
				_to(Vector3(a[1] + 3.0, 0, a[3]))
				p.hp = p.max_hp
				await _wait(0.3)
				var was := [Game.state.hour, Game.state.coins, p.hp]
				var by: String = Journey.MISHAPS[id][0]
				main.wilds.travel({"at": Vector3(bells[to][1] + 2.6, 0, bells[to][3] + 2.6), "face": 0.0, "name": "Salzbrück", "by": by if by != "" else "foot", "fare": 9})
				await _until(func() -> bool: return _journey() != null and _journey()._halted, 15.0)
				var j := _journey()
				if j == null or j._panel == null:
					_tell("%s stops him" % id, false)
					continue
				await _wait(0.5)
				if k == 0:
					await _shot("mishap_" + id)
				var what: String = Journey.MISHAPS[id][4][k][2]
				Journey.fate = "none"
				j._choose(what)
				await _wait(0.4)
				if k == 1:
					await _shot("mishap_%s_%s" % [id, what])
				var on: Array = main.menu.find_children("*", "Button", true, false)
				if not on.is_empty() and is_instance_valid(j) and j._halted:
					(on[0] as Button).pressed.emit()
				await _until(func() -> bool: return main.menu.open == "" and p.control, 25.0)
				await _wait(0.5)
				var foes := get_tree().get_nodes_in_group("fighters").filter(func(f: Node) -> bool: return f is Foe and f.team != 0 and f.alive())
				var there := p.global_position.distance_to(Vector3(bells[to][1], p.global_position.y, bells[to][3])) < 8.0
				print("  %s, %s: %+.1f h, %+d coins, %+.0f hp, %s" % [id, what, Game.state.hour - was[0], Game.state.coins - was[1], p.hp - was[2], "arrived" if there else "%d foes" % foes.size()])
				_tell("%s, %s ends well" % [id, what], there and foes.is_empty() or not there and foes.size() >= 2 and not main.wilds.onward.is_empty())
				if not there:
					await _wait(1.2)
					if id == "robbers" and k == 0:
						await _shot("mishap_fight")
					for f: Foe in foes:
						f._die(p)
					await _until(func() -> bool: return not main.story.offer.is_empty(), 14.0)
					_tell("then he is asked whether he goes on", not main.story.offer.is_empty())
					await _wait(0.9)
					await _shot("mishap_go_on")
					main.story._worded.emit(0)
					await _until(func() -> bool: return _journey() != null, 5.0)
					await _until(func() -> bool: return main.menu.open == "" and p.control, 25.0)
					await _wait(0.5)
					_tell("and comes there in the end", p.global_position.distance_to(Vector3(bells[to][1], p.global_position.y, bells[to][3])) < 8.0)

	## Letting the hours go by: in the open, and among people.
	func _hours() -> void:
		Game.state.hour = 13.0
		var road: Array = main.valley.wide.plan.roads[2]
		for q: Array in [["open", Vector3(road[40][0], 0, road[40][1])], ["town", Vector3(main.valley.wide.plan.places[1][1], 0, main.valley.wide.plan.places[1][3] + 12.0)]]:
			_to(q[1])
			await _wait(4.0)
			Game.state.hour = 11.0
			main.story.sky_now(0.1)
			p.hp = p.max_hp * 0.5
			_tell("%s: he may wait" % q[0], main.wilds.may_wait())
			main.menu.pass_time()
			await _wait(0.5)
			await _shot("hours_page_" + q[0])
			var from: float = Game.state.hour
			var clock: Clock = main.menu._root.get_child(0)
			_tell("nothing on the page but the clock", main.menu._root.get_child_count() == 1 and main.menu._root.find_children("*", "Button", true, false).is_empty())
			await _tap(KEY_A)
			_tell("the hand does not go back before now", is_equal_approx(clock._goal, from))
			Input.action_press("right")
			await _until(func() -> bool: return clock._goal >= 16.0, 4.0)
			Input.action_release("right")
			while clock._goal > 16.0:
				await _tap(KEY_A)
			await _tap(KEY_D)
			await _tap(KEY_D)
			await _wait(0.4)
			await _shot("hours_set_" + q[0])
			var at: Vector2 = clock.get_global_transform_with_canvas() * (clock._middle() + Clock._to(22.0) * 200.0)
			await _point_at(at)
			_tell("the mouse turns it too: %.1f" % clock._goal, is_equal_approx(clock._goal, 22.0))
			while clock._goal > 17.0:
				await _tap(KEY_A)
			await _tap(KEY_E)
			await _wait(0.9 if q[0] == "open" else 1.3)
			await _shot("hours_" + q[0])
			await _until(func() -> bool: return p.control and p.state == "move", 14.0)
			_tell("%s: from %.1f to %.1f, hp %.0f of %.0f" % [q[0], from, Game.state.hour, p.hp, p.max_hp], absf(fposmod(Game.state.hour, 24.0) - 17.0) < 0.2 and p.hp < p.max_hp * 0.85)
			_tell("the sky is that of the hour: %s" % main.story.air.current, main.story.air.current == main.story.weather())
			await _wait(1.0)
			await _shot("hours_after_" + q[0])
		var f := Foe.spawn(main, "runner", p.global_position + Vector3(4, 0.2, 4))
		f.wake()
		await _wait(0.2)
		_tell("not while somebody is after him", not main.wilds.may_wait())
		f._die(null)

	## The west and the east: every new place from above and from its road, with its people, its wagon and its bell.
	func _sides() -> void:
		var places: Array = main.valley.wide.plan.places
		var first := int(args.get("from", 17))
		for i in range(first, mini(int(args.get("to", places.size())), places.size())):
			var q: Array = places[i]
			var at := Vector3(q[1], 0, q[3])
			_to(Vector3(q[7][0] + 2.0, 0, q[7][1] + 2.0))
			await _wait(5.0)
			var g := main.valley.terrain
			var y := g.height(at.x, at.z)
			_tell("%d %s (%s): %d people, %.1f m off its height" % [i, Towns.ascii(q[0]), q[5], main.wilds.town.all.size(), absf(y - q[2])], (main.wilds.town.all.size() > 1 or not Town.MANY.has(q[5])) and absf(y - q[2]) < 3.0)
			var off := 0.0
			for b: Array in q[6]:
				if Town.HOUSES.has(b[0]):
					var up := 0.0
					for e: Vector2 in [Vector2(4, 4), Vector2(-4, 4), Vector2(4, -4), Vector2(-4, -4)]:
						up = maxf(up, absf(g.height(b[1] + e.x, b[2] + e.y) - g.height(b[1], b[2])))
					off = maxf(off, up)
			if off > 1.6:
				print("  a house on a slope of %.1f m" % off)
			await _view(Vector3(q[1] + q[4] * 0.9, y + 48.0, q[3] + q[4] * 1.35), Vector3(q[1], y, q[3]), "side_%02d" % i, 58)
			if Carter.STOPS.has(i):
				_to(main.wilds.carter.where(i) + Vector3(4, 0, 4))
				_tell("  its wagon", await _until(func() -> bool: return main.wilds.carter._at == i, 4.0))

	## Fifteen seconds of going for a walk, seen as the player sees it: --part=stroll [--road=3 or --street=0 --leg=40 --hour=10.5 --jog=8]; for --write-movie.
	func _stroll() -> void:
		Game.state.hour = float(args.get("hour", 10.5))
		if not Dog.ours():
			Game.state.finds.append(Dog.KEY)
		p.quarry._next = 1e9
		var road: Array = main.valley.wide.plan.roads[int(args.get("road", 3))]
		if args.has("street"):
			road = []
			for part: Array in main.valley.wide.plan.places[int(args.street)][8]:
				road.append_array(part)
		var k := int(args.get("leg", 40))
		_to(Vector3(road[k][0], 0, road[k][1]))
		k += 1
		var way := func(i: int) -> Vector2: return Vector2(road[i][0] - p.global_position.x, road[i][1] - p.global_position.z)
		p.yaw = way.call(k).angle_to(Vector2(0, 1)) + PI
		p.facing = p.yaw + PI
		p.pitch = -0.10
		await _wait(5.0)
		main.dog.global_position = main.valley.terrain.ground(p.global_position - p.forward() * 1.2 + p.forward().cross(Vector3.UP) * -1.4)
		main.dog._dir = p.forward()
		main.dog._look = 60.0
		main.dog.visible = true
		await _wait(1.0)
		print("FILM ", Engine.get_frames_drawn())
		var secs := 0.0
		while secs < 16.0 and k < road.size() - 1:
			var d: Vector2 = way.call(k)
			if d.length() < 3.5:
				k += 1
				continue
			# He looks about him while he goes; the way stays the way
			var about := 0.75 * sin(clampf((secs - 5.0) / 6.0, 0.0, 1.0) * TAU) + 0.35 * smoothstep(0.0, 2.0, secs) * smoothstep(5.0, 3.0, secs)
			var to := atan2(d.x, d.y) + PI
			p.yaw = lerp_angle(p.yaw, to + about, 0.05)
			p.pitch = lerpf(p.pitch, -0.10 + 0.05 * sin(secs * 0.7), 0.05)
			var m := Vector2(0, -1).rotated(angle_difference(to, p.yaw))
			p.bot = {"on": true, "sprint": secs > float(args.get("jog", 8)), "move": m * (0.55 if secs < 1.0 else 1.0)}
			if args.has("shots") and int(secs * 60.0) % 180 == 60:
				await _shot("stroll_%02d" % int(secs))
			await get_tree().physics_frame
			secs += get_physics_process_delta_time()
		print("DUEL strolled %.0f s, dog %.1f m off" % [secs, main.dog.global_position.distance_to(p.global_position)])
		p.bot = {"on": true, "move": Vector2.ZERO}

	## No horse, the dealers, one bought, and all the coats.
	func _stable() -> void:
		var y: Stable = main.wilds.stable
		var mare: Mare = main.mare
		Game.state.stable = []
		Game.state.steed = ""
		Game.state.coins = 1000
		_tell("nobody comes without a horse of his own", not Stable.owned())
		for i: int in (Stable.YARDS.keys() if args.has("all") else [Town.KALTENTAL, 8]):
			var f := Vector3(sin(Stable.YARDS[i][2]), 0, cos(Stable.YARDS[i][2]))
			_to(y.where(i) + f * 4.0)
			await _until(func() -> bool: return y._at == i, 6.0)
			await _wait(2.0)
			_tell("dealer %d with %d horses" % [i, y._tied.size()], y._at == i and is_instance_valid(y._man) and y._tied.size() == 4)
			await _view(y.where(i) + f * 9.5 + f.cross(Vector3.UP) * 3.0 + Vector3.UP * 2.6, y.where(i) + Vector3.UP * 0.9, "yard_%d" % i, 58)
			if i == Town.KALTENTAL:
				var at := y.where(i)
				await _view(at + f * 3.6 + f.cross(Vector3.UP) * -7.0 + Vector3.UP * 1.9, at - f * 1.5 + Vector3.UP * 1.2, "yard_near", 50)
		p.cam.make_current()
		for id: String in ["bless", "wolke", "elster", "rabe"]:
			main.menu._entry["horses"] = id
			main.menu.horses(true)
			await _wait(1.2)
			await _shot("page_" + id)
		main.menu.close()
		var had: int = Game.state.coins
		_tell("he buys Elster", Stable.buy("elster") and Stable.owned() and Game.state.coins == had - Stable.price("elster"))
		y.bring_out()
		await _wait(1.0)
		_tell("she is led out, and gone from the rail", mare.visible and mare.horse.name == "Elster" and mare.global_position.distance_to(y.where(y._at)) < 9.0)
		var c := mare.global_position + Vector3.UP * 1.2
		await _view(c + Basis(Vector3.UP, mare.rotation.y + 0.9).z * 4.2 + Vector3.UP * 0.5, c, "bought", 45)
		p.cam.make_current()
		_tell("a poor man gets none", not Stable.buy("elster"))

	## The smuggler after dark, and a pipe of what he sells.
	func _pipe() -> void:
		var q: Smuggler = main.wilds.smuggler
		var nook := q.where(Town.KALTENTAL)
		_to(nook + Vector3(3, 0, 2))
		await _wait(1.5)
		_tell("by day nobody is there", q._at < 0)
		Game.state.hour = 21.5
		await _until(func() -> bool: return q._at == Town.KALTENTAL, 5.0)
		await _wait(2.0)
		_tell("after dark he is", is_instance_valid(q._man))
		var f := Vector3(sin(Smuggler.NOOKS[Town.KALTENTAL][2]), 0, cos(Smuggler.NOOKS[Town.KALTENTAL][2]))
		await _view(nook + f * 3.2 + Vector3.UP * 1.7, nook + Vector3.UP * 1.3, "smuggler", 45)
		p.cam.make_current()
		Game.state.coins = 200
		main.menu.shop("smuggler")
		await _wait(0.8)
		await _shot("smuggler_page")
		main.menu.close()
		_tell("without a pipe nothing is smoked", not Game.smoke("tobacco"))
		for id: String in ["pipe", "tobacco", "sage", "witchleaf", "juniper"]:
			_tell("bought: " + id, Game.buy(id))
		Game.state.hour = 12.0
		_to(Vector3(-20, 0, 300))
		await _wait(2.5)
		_tell("he lights a pipe of witchleaf", p.smoke("witchleaf") and Game.boon("dmg") > 0.1 and Game.count("witchleaf") == 0)
		p.control = false
		for k in 4:
			await _wait([1.3, 1.7, 1.0, 1.4][k])
			var at := p.global_position + Vector3.UP * 1.55
			await _view(at + Basis(Vector3.UP, p.facing + 0.9).z * 1.15, at, "smoke_%d" % k, 40)
		p.cam.make_current()
		p.control = true
		await _wait(5.0)
		await _shot("smoke_hud")

	## Each finisher on a man and on somebody bigger, to be recorded with --write-movie: from the side as it is, or with --game as the player sees it.
	func _hands() -> void:
		var story: Director = main.story
		main.wilds.town._quiet = 1e9
		p.quarry._next = 1e9
		p.quarry._wolves = 1e9
		Game.state.camps = range(20)
		Game.state.gear.append_array(["pipe", "hook"])
		Game.state.goods["tobacco"] = 5
		var stead := func(kind: String) -> Vector3:
			var s: Array = Waysides.steads().filter(func(q: Array) -> bool: return q[5] == kind)[0]
			return Vector3(s[1], 0, s[3])
		for what: String in String(args.get("only", "juniper,mugwort,xrose,resin,logs,cache,pray,warm,fish,silver,skin,smoke")).split(","):
			Game.state.hour = {"smoke": 16.0, "pray": 15.0, "warm": 16.5}.get(what, 12.0)
			var near := Vector3(-430, 0, 84)
			var words := ""
			var herb := ["juniper", "mugwort", "xrose", "resin"].find(what)
			if herb >= 0:
				var h: Array = Herbs.all().filter(func(q: Array) -> bool: return int(q[2]) == herb)[int(args.get("nth", "1"))]
				near = Vector3(h[0], 0, h[1])
				words = Herbs.KINDS[herb][1]
			elif Country.KINDS.has(what):
				var q: Array = Country.all().filter(func(c: Array) -> bool: return c[2] == what)[int(args.get("nth", "1"))]
				near = Vector3(q[0], 0, q[1])
				words = Country.KINDS[what][2]
			elif what in ["pray", "warm"]:
				near = stead.call("chapel" if what == "pray" else "fire")
				words = "Pray" if what == "pray" else "Warm yourself"
			elif what == "fish":
				near = Vector3(Waysides.HOLES[8][0], 0, Waysides.HOLES[8][1])
				words = "Fish through the ice"
			elif what == "chest":
				near = main.wilds.ways.at(Waysides.steads().filter(func(q: Array) -> bool: return q[5] == "burnt")[1][1], Waysides.steads().filter(func(q: Array) -> bool: return q[5] == "burnt")[1][3])
				words = "Open the chest"
			elif what == "silver":
				words = "Break out the silver"
				near = story.spots.filter(func(s: Dictionary) -> bool: return s.words == words)[0].at
			p.hp = p.max_hp * 0.6 if what == "warm" else p.max_hp
			_to(near + Vector3(4, 0, 4))
			await _wait(6.0)
			var spot := {}
			for s: Dictionary in story.spots:
				var q: Vector3 = s.at.global_position if s.at is Node3D else s.at
				if s.words == words and Vector2(q.x - near.x, q.z - near.z).length() < 12.0:
					spot = s
			var at := near
			if spot:
				at = spot.at.global_position if spot.at is Node3D else spot.at
			_to(at + Vector3(0.9, 0, 0.9))
			p.facing = atan2(at.x - p.global_position.x, at.z - p.global_position.z)
			p.yaw = p.facing + PI
			await _wait(1.0)
			var from := Engine.get_process_frames()
			if what == "smoke":
				p.smoke("tobacco")
			elif what == "skin":
				var b: Beast = p.quarry.settle(["stag"], main.valley.terrain.ground(p.global_position + p.forward() * 3.0))[0]
				p.quarry.struck(b.heart() + Vector3.UP * 2.0, b.heart() - Vector3.UP * 0.2, 9999.0)
				await _wait(1.6)
				from = Engine.get_process_frames()
				p.quarry._skin(b)
			elif spot.is_empty():
				print("REEL nothing to do for ", what)
				continue
			else:
				spot.what.call()
			await _wait(0.3)
			var filmed: bool = await _until(func() -> bool: return story.moments.acting, 6.0)
			if args.has("break"):
				# In the middle of it the key is pressed, or somebody hits him
				await _wait(0.7)
				var doing := p.state
				var foe: Foe
				if args["break"] == "skip":
					var key := InputEventAction.new()
					key.action = "skip"
					key.pressed = true
					Input.parse_input_event(key)
				else:
					foe = Foe.spawn(main, "reaver", main.valley.terrain.ground(p.global_position - p.forward() * 1.8))
					foe.terrain = main.valley.terrain
					story.adopt(foe)
					foe.awake = true
					p.take(foe, 10.0, {"anim": "light_1"})
				await _wait(0.4)
				_tell("%s broken off by %s: picture back %s, bars gone %s, foes held %s; he was %s and is %s" % [what, args["break"], p.cam.current, not story.hud.in_cinema(), Foe.film, doing, p.state],
					p.cam.current and not story.hud.in_cinema() and not Foe.film and not story.moments.acting)
				if foe:
					foe.queue_free()
				await _until(func() -> bool: return p.state == "move" and p.control, 9.0)
				_tell("%s: afterwards he is free, the axe %s" % [what, "stowed" if p.stowed else "in his hand"], p.state == "move" and p.control or what == "fish")
				continue
			await _until(func() -> bool: return not story.moments.acting and not story.moments._on, 20.0)
			_tell("%s is filmed, and he is free again" % what, filmed and (p.control or what == "fish"))
			await _wait(0.7)
			print("REEL %s %d %d" % [what, from, Engine.get_process_frames()])
			for a: Node in main.find_children("*", "Angling", true, false):
				a.given_up = true
				a.done.emit("")
			await _wait(1.0)

	## Every finisher from the side, or with --game as it is filmed; prints the frames for --write-movie.
	func _kills() -> void:
		var story: Director = main.story
		var land: Terrain = main.valley.terrain
		var o := land.ground(Vector3(-430, 0, 84))
		main.wilds.town._quiet = 1e9
		Game.state.camps = range(20)
		Game.state.hour = 13.0
		p.stowed = false
		p.refresh()
		_to(o)
		await _wait(7.0)
		var side := Camera3D.new()
		add_child(side)
		for kind: String in String(args.get("kinds", "reaver")).split(","):
			for i in Rules.KILLS.size():
				if args.has("only") and not str(i) in String(args.only).split(","):
					continue
				_to(o)
				p.enter("move")
				p.facing = 0.0
				p.yaw = PI
				p.hp = p.max_hp
				var f := Foe.spawn(main, kind, land.ground(o + Vector3(0, 0, 1.9 + float(args.get("off", "0")))))
				f.terrain = land
				f.facing = PI
				story.adopt(f)
				var quiet := args.has("quiet")
				if quiet:
					# Somebody who stands with his back to him and has heard nothing
					f.facing = 0.0
					f.awake = false
					f.enter("move")
				else:
					p.lock = f
					f._break()
				if not args.has("game"):
					await _wait(0.3)
					var mid := (p.global_position + f.global_position) / 2.0
					side.fov = 42
					side.look_at_from_position(mid + Vector3(-4.6, 1.5, 0), mid + Vector3.UP * 0.95)
					side.make_current()
				await _wait(0.9)
				var from := Engine.get_process_frames()
				p.next_finisher = i
				if quiet:
					p._execute(f)
				else:
					p.press_key("light")
				await _wait(0.2)
				await _until(func() -> bool: return p.state != "execute", 9.0)
				await _wait(0.8)
				_tell("%s %d: %s, state %s, hp %.0f; he is free: %s" % [kind, i, "lies" if f.state == "dead" else "lives", f.state, f.hp, p.state], p.state == "move" and p.control)
				print("REEL %s_%d %d %d" % [kind, i, from, Engine.get_process_frames()])
				if is_instance_valid(f):
					f.queue_free()
				p.lock = null
				await _wait(0.3)
		p.cam.make_current()

	## The short scenes one after another where they belong, to be recorded with --write-movie; prints the frames at which each begins and ends.
	func _reel() -> void:
		var story: Director = main.story
		var land: Terrain = main.valley.terrain
		var only := String(args.get("only", "veil,cross,horse,axe,view,brute,habergeiss,krampus,saint,sky")).split(",")
		main.wilds.town._quiet = 1e9
		Game.state.camps = range(20)
		var mare: Mare = main.mare
		for what: String in only:
			Game.state.hour = {"axe": 15.0, "view": 14.0, "brute": 15.5, "habergeiss": 15.8, "krampus": 20.0, "saint": 21.0, "sky": 23.0}.get(what, 12.0)
			story.offer = {}
			p.hp = p.max_hp
			var at := Vector3(-430, 0, 84)
			var face := 0.0
			match what:
				"veil":
					at = Vector3(Falls.AT.x, 0, Falls.AT.y) + Vector3(Falls.WAY.x, 0, Falls.WAY.y) * 78.0
					face = atan2(-Falls.WAY.x, -Falls.WAY.y)
				"cross":
					var c: Array = Lore.CROSSES[2]
					at = Vector3(c[2], 0, c[3]) + Basis(Vector3.UP, c[4]).z * 2.2
					face = c[4] + PI
				"horse":
					at = Vector3(-30, 0, 352)
				"axe":
					at = Vector3(23.5, 0, 321)
					face = -1.3
				"view":
					for q: Array in Country.all():
						if q[2] == "view":
							at = Vector3(q[0], 0, q[1])
							face = atan2(-at.x, -at.z)
							break
			p.stowed = what in ["veil", "cross", "horse", "view", "sky"]
			p.refresh()
			_to(at)
			p.facing = face
			p.yaw = face + PI
			p.pitch = -0.06
			await _wait(7.0)
			_to(at)
			p.facing = face
			p.yaw = face + PI
			await _wait(1.0)
			var from := Engine.get_process_frames()
			match what:
				"veil":
					Game.state.known.erase(Falls.KEY)
					p.bot = {"move": Vector2(0, -1)}
					await _until(func() -> bool: return story.moments._on, 6.0)
					p.bot = {"move": Vector2.ZERO}
				"cross":
					main.wilds._read(2)
				"horse":
					mare.visible = true
					mare._coming = false
					mare.global_position = land.ground(at + p.forward() * 2.6)
					mare.rotation.y = p.facing + PI / 2.0
					mare.body.stand()
					story.moment("man", mare, ["Vroni", "She is yours", 3.0, Look.BRASS, "horseshoe"])
				"axe":
					story.moment("deed", null, [Rules.AXES[3].name, "The axe is reforged", 4.0, Look.BRASS, "axe_4", Rules.AXES[3].text])
				"view":
					story.moment("view", null, ["A clear view", "", 4.0, Look.BONE, "peak", "7 places more on the map"])
				"sky":
					var night: Array = Nights.ALL[4]
					story.moment("sky", null, [night[0], night[1], 8.0, Look.FROST, "nights", night[2] + "\n" + night[3]])
				"brute":
					Game.state.flags.erase("sight_brute")
					story.moments._last_sight = -99.0
					var f := Foe.spawn(main, "brute", land.ground(p.global_position + p.forward() * 11.0))
					f.terrain = land
					story.adopt(f)
					p.lock = f
					f.wake()
					await _until(func() -> bool: return story.moments._on, 6.0)
				_:
					var f := story.boss(what, land.ground(p.global_position + p.forward() * 3.4))
					var says: Array = {"krampus": ["krampus", "You fight like a man who wants to lose."], "saint": ["saint", "Kneel, child. It is so much quicker when they kneel."]}.get(what, [])
					if says:
						f.phase_changed.connect(func(_n: int) -> void: story.bark(says[0], says[1]))
					p.lock = f
					await _wait(0.8)
					p.press_key("light")
					await _wait(0.45)
					f.hp = f.max_hp * float(f._turns[0]) + 1.0
					f.state = "stagger"
					f._stun = 0.3
					f.take(p, 6.0, 0.0, {"heavy": true})
			await _wait(0.8)
			await _until(func() -> bool: return not story.moments._on and not story._turning and not main.hud.in_cinema(), 25.0)
			if what == "horse":
				await _wait(0.5)
				mare.get_on()
				await _wait(3.2)
			await _wait(0.9)
			print("REEL %s %d %d" % [what, from, Engine.get_process_frames()])
			for f: Foe in story.alive_foes():
				f.queue_free()
			main.hud.boss = null
			p.lock = null
			if p.state == "ride":
				mare.leave()
			p.enter("move")

	## To a finisher and to somebody some steps away he runs on his own legs; and what is strong takes half a minute to come back.
	func _legs() -> void:
		Game.state.hour = 12.0
		_to(Vector3(-20, 0, 300))
		await _wait(2.0)
		for how: String in ["finisher", "blow"]:
			for far: float in [2.4, 3.4, 4.2]:
				p.hp = p.max_hp
				p.enter("move")
				var foe: Foe = main.story.foe("reaver", main.valley.terrain.ground(p.global_position + p.forward() * far), false)
				foe.awake = true
				await _wait(0.4)
				foe._break()
				p.lock = foe
				await _wait(0.2)
				foe.global_position = main.valley.terrain.ground(p.global_position + p.forward() * far)
				await _wait(0.1)
				var from := p.flat_to(foe)
				if how == "finisher":
					p._execute(foe)
				else:
					p._reach_for({"anim": "light_1", "reach": 2.6, "arc": 110, "dmg": 5.0, "wind": 0.2, "rec": 0.2, "lunge": 1.2, "post": 5.0})
				var glides := {}
				var ran := 0.0
				for i in 50:
					var was := p.global_position
					await get_tree().physics_frame
					var v := (p.global_position - was) * Vector3(1, 0, 1) * Engine.physics_ticks_per_second
					var legs: bool = ["walk", "jog", "sprint", "run"].any(func(q: String) -> bool: return p.person.current.begins_with(q))
					if v.length() > 1.5 and legs:
						ran += v.length() / Engine.physics_ticks_per_second
					elif v.length() > 3.2 and p.state in ["execute", "close"]:
						glides["%s %.1f m/s" % [p.person.current, v.length()]] = true
				_tell("%s from %.1f m: he runs %.1f m, and glides nowhere: %s" % [how, from, ran, glides.keys()], glides.is_empty() and (from < 2.9 or ran > 0.6))
				await _until(func() -> bool: return p.state == "move", 5.0)
				if is_instance_valid(foe):
					foe.queue_free()
				p.lock = null
				await _wait(0.3)
		Game.state.abilities = Rules.ABILITY_ORDER.slice(0, 3)
		p.immortal = true
		var mark: Foe = main.story.foe("reaver", main.valley.terrain.ground(p.global_position + p.forward() * 5.0), false)
		await _wait(0.4)
		for i in 3:
			var id: String = Rules.ABILITY_ORDER[i]
			p.lock = mark
			p.wrath = 100.0
			p.enter("move")
			p._ability(i)
			var left := p.wrath
			await _until(func() -> bool: return p.state == "move", 4.0)
			p.wrath = 100.0
			p._ability(i)
			_tell("%s: once (%d left), and not again at once: %.0f s to go" % [id, left, p.tired.get(id, 0.0)], left < 100.0 and p.wrath == 100.0 and p.tired.get(id, 0.0) > 20.0)
		Engine.time_scale = 8.0
		await _until(func() -> bool: return p.tired.is_empty(), 40.0)
		Engine.time_scale = 1.0
		_tell("after half a minute they are ready again", p.tired.is_empty())
		mark.queue_free()
		p.immortal = false

	## Every finisher on somebody who is broken open, and one who falls to the last blow.
	func _finish() -> void:
		Game.state.hour = 12.0
		_to(Vector3(-20, 0, 300))
		await _wait(2.0)
		for i in Rules.KILLS.size() + 1:
			p.hp = p.max_hp
			p.control = false
			var foe: Foe = main.story.foe("reaver", main.valley.terrain.ground(p.global_position + p.forward() * 1.9), false)
			foe.awake = true
			await _wait(0.5)
			var broken := i < Rules.KILLS.size()
			if broken:
				foe._break()
				await _wait(0.5)
			else:
				foe.hp = 1.0
				foe.enter("move")
				foe.global_position = main.valley.terrain.ground(p.global_position + p.forward() * 2.2)
			p.cam.make_current()
			if broken:
				p.next_finisher = i
			else:
				p.control = true
				_tell("a blow that kills the last one becomes a finisher: he is %s, %.1f m away, aimed at %s, player %s" % [foe.state, p.flat_to(foe), p._aim() == foe, p.state], p._doomed(1.0) == foe)
			p._execute(foe)
			var k := 0
			while p.state == "execute" and k < 9:
				await _wait(0.26)
				if k in [1, 3, 5]:
					await _shot("fin_%d_%d" % [i, k])
				k += 1
			await _until(func() -> bool: return p.state != "execute", 3.0)
			_tell("finisher %d: dead, and he is free again" % i, not foe.alive() and p.state == "move")
			await _wait(0.8)
			foe.queue_free()
			await _wait(0.2)

	## What a ball at this place, so high over the ground, runs into.
	func _meets(at: Vector3, high: float, wide: float) -> String:
		var ball := SphereShape3D.new()
		ball.radius = wide
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = ball
		q.collision_mask = 1
		q.exclude = [p.get_rid()]
		q.transform.origin = Vector3(at.x, main.valley.terrain.height(at.x, at.z) + high, at.z)
		for hit: Dictionary in main.get_world_3d().direct_space_state.intersect_shape(q, 4):
			var n: Node = hit.collider
			if not n is StaticBody3D or main.valley.terrain.is_ancestor_of(n):
				continue
			var called := String(n.name)
			while n and n != main.valley and (called.begins_with("@") or called.begins_with("Static") or called.contains("_col")):
				n = n.get_parent()
				called = String(n.name) if n else "?"
			if called == "?" or n == main.valley:
				# Nameless: what it looks like, then
				var body: Node = hit.collider
				var looks := body.get_parent().find_children("*", "MeshInstance3D", true, false)
				called = "%s (%s, %s, at %s, %s big)" % [body.get_path().get_concatenated_names().right(60), looks[0].mesh.resource_path.get_file() if looks else "no mesh", body.get_child(0).get("shape"), body.get_child(hit.shape if body.get_child_count() > hit.shape else 0).global_position.snappedf(0.1), body.get_parent().get_aabb().size.snappedf(0.1) if body.get_parent() is MeshInstance3D else "?"]
			return called
		return ""

	## At a gallop against houses, and what the horse does without him: she must never be inside anything.
	func _crash() -> void:
		var mare: Mare = main.mare
		Game.state.hour = 12.0
		p.immortal = false
		var rows: Array = []
		for b: Array in main.valley.land.buildings:
			if b[0] in ["house_a", "house_b", "house_c", "house_d", "manor", "inn"]:
				rows.append(b)
		var done := 0
		for b: Array in rows:
			for side: float in ([1.571] if args.has("sides") else [0.0, 1.571]):
				if done >= 14 or args.has("half") and done >= 7:
					break
				var f := Basis(Vector3.UP, b[4] + side).z
				var mid := Vector3(b[1], 0, b[3])
				var from := mid + f * 26.0
				var free := true
				# As far as the wall, or she rightly stops before something low that stands in the yard
				var wall: float = Town.HOUSES[b[0]][0] if side == 0.0 else Town.HOUSES[b[0]][1] / 2.0
				for k in 60:
					var r := wall + 1.0 + k * 0.5
					if r < 26.5 and _meets(mid + f * r, 1.2, 0.7) != "":
						free = false
				if not free:
					continue
				done += 1
				p.hp = p.max_hp
				_to(from)
				await _wait(0.4)
				mare.visible = true
				mare._coming = false
				mare._speed = 0.0
				mare.global_position = main.valley.terrain.ground(from)
				mare.rotation.y = atan2(-f.x, -f.z)
				mare.body.stand()
				mare.mount()
				p.facing = mare.rotation.y
				p.yaw = p.facing + PI
				mare._speed = 9.0
				p.bot = {"sprint": done % 3 != 0, "move": Vector2(0, -1)}
				var beam: StaticBody3D = null
				# Every other time he is swept down some way before the house, as under a gateway
				if done % 2 == 0:
					beam = StaticBody3D.new()
					var hull := CollisionShape3D.new()
					hull.shape = BoxShape3D.new()
					hull.shape.size = Vector3(8, 0.3, 0.3)
					beam.add_child(hull)
					main.add_child(beam)
					beam.global_position = main.valley.terrain.ground(mid + f * 13.0) + Vector3.UP * 2.35
					beam.rotation.y = p.facing
				var off := await _until(func() -> bool: return p.state == "down", 5.0)
				if not off:
					var ahead := mare.global_position + mare.global_basis.z * 1.6
					_tell("she stands %.1f m from the middle at %s, before her %s, at his head %s, he is %s" % [p.global_position.distance_to(mid), mare.global_position, _meets(ahead, 1.15, 0.4), _meets(ahead, 2.35, 0.3), p.state], true)
				p.bot = {"move": Vector2.ZERO}
				var inside := {}
				var way := 0.0
				var was := mare.global_position
				for i in 150:
					await get_tree().physics_frame
					way += was.distance_to(mare.global_position)
					was = mare.global_position
					for k: float in [-0.7, 0.0, 0.7, 1.2]:
						var hit := _meets(mare.global_position + mare.global_basis.z * k, 1.15, 0.2)
						if hit != "":
							inside[hit] = inside.get(hit, 0) + 1
				_tell("%s from %.1f, %s: thrown %s, the horse went on %.1f m, inside something: %s" % [b[0], side, "a beam" if beam else "the wall", off, way, inside], off and inside.is_empty())
				if beam:
					beam.queue_free()
				await _wait(0.6)
		p.immortal = true

	## Called from the other side of a house she comes round it.
	func _called() -> void:
		var mare: Mare = main.mare
		var rows: Array = main.valley.land.buildings.filter(func(b: Array) -> bool: return b[0] in ["house_a", "house_b", "house_c", "house_d", "manor", "inn"])
		var clean := 0
		var bad := {}
		for b: Array in rows.slice(0, 8):
			var f := Basis(Vector3.UP, b[4]).z
			_to(Vector3(b[1], 0, b[3]) + f * 9.0)
			p.bot = {"move": Vector2.ZERO}
			await _until(func() -> bool: return p.state == "move", 3.0)
			mare.visible = true
			mare.global_position = main.valley.terrain.ground(Vector3(b[1], 0, b[3]) - f * 9.5)
			mare.rotation.y = atan2(f.x, f.z)
			await _wait(1.2)
			mare._coming = true
			var there := false
			for i in 480:
				await get_tree().physics_frame
				var hit := _meets(mare.global_position + mare.global_basis.z * 1.0, 1.15, 0.2)
				if hit != "":
					bad[hit] = bad.get(hit, 0) + 1
				if not mare._coming:
					there = true
					break
			clean += int(there)
		_tell("called round a house she comes %d of 8 times, inside something: %s" % [clean, bad], clean == 8 and bad.is_empty())

	## Down the middle of every road and street, as wide as a rider, in the valley and in every place beyond it.
	func _ways() -> void:
		var found := {}
		var metres := 0
		var look := func(l: Array, mid: Vector2, r: float) -> int:
			var n := 0
			for i in l.size() - 1:
				var a := Vector2(l[i][0], l[i][1])
				var b := Vector2(l[i + 1][0], l[i + 1][1])
				for k in maxi(int(a.distance_to(b)), 1):
					var q := a.move_toward(b, k)
					if q.distance_to(mid) > r:
						continue
					# A camp is a place with a fire in the middle, and no road through it
					if main.valley.land.camps.any(func(c: Array) -> bool: return Vector2(c[1], c[3]).distance_to(q) < 6.0) or q.distance_to(Vector2(0, 306)) < 5.0:
						continue
					n += 1
					for high: float in [1.1, 2.2]:
						var hit := _meets(Vector3(q.x, 0, q.y), high, 0.8)
						# The fire in the square and the gate of a fort stand there on purpose
						if hit != "" and not hit.begins_with("modular_fort") and not hit.begins_with("stone_fire_pit"):
							found["%s near %d, %d" % [hit, roundi(q.x / 4.0) * 4, roundi(q.y / 4.0) * 4]] = true
			return n
		_to(Vector3(0, 0, 330))
		await _wait(2.0)
		for l: Array in main.valley.land.paths:
			metres += look.call(l, Vector2.ZERO, 768.0)
		_tell("the valley: %d m, in the way: %s" % [metres, found.keys()], found.is_empty())
		for i: int in main.valley.wide.plan.places.size():
			var place: Array = main.valley.wide.plan.places[i]
			found.clear()
			metres = 0
			_to(Vector3(place[1], 0, place[3]))
			await _wait(2.2)
			var all: Array = main.valley.wide.plan.roads.duplicate()
			var own: Array = place[8] if place.size() > 8 else []
			all.append_array(own.slice(0, -2) if place[5] == "city" else own)
			for l: Array in all:
				metres += look.call(l, Vector2(place[1], place[3]), place[4] + 25.0)
			_tell("%s: %d m, in the way: %s" % [place[0], metres, found.keys()], found.is_empty())

	## Whoever moves by itself, looked at in every step: is its middle inside something solid?
	func _haunt(secs: float, tally: Dictionary, who: Callable) -> void:
		var was := {}
		var t := 0.0
		while t < secs:
			await get_tree().physics_frame
			t += get_physics_process_delta_time()
			for n: Node3D in who.call():
				if not is_instance_valid(n) or not n.visible or n.global_position.distance_to(p.global_position) > 70.0:
					continue
				var id := n.get_instance_id()
				var by: float = was[id].distance_to(n.global_position) if was.has(id) else 0.0
				was[id] = n.global_position
				if by < 0.004 or by > 1.0:
					continue
				var kind: String = n.kind if n is Beast else ("dog" if n is Dog else ("horse" if n is Mare else "somebody"))
				if not tally.has(kind):
					tally[kind] = {"steps": 0, "inside": 0, "what": {}}
				tally[kind].steps += 1
				var up: float = 1.05 if n is Actor or n is Mare else maxf(n.data.tall * 0.65, 0.25)
				var hit := _meets(n.global_position, up, 0.10)
				if hit != "":
					tally[kind].inside += 1
					var at := "%s %d,%d" % [hit, roundi(n.global_position.x), roundi(n.global_position.z)]
					tally[kind].what[at] = tally[kind].what.get(at, 0) + 1

	func _say_tally(name_: String, tally: Dictionary) -> void:
		for kind: String in tally:
			var q: Dictionary = tally[kind]
			var worst: Array = q.what.keys()
			worst.sort_custom(func(a: String, b: String) -> bool: return q.what[a] > q.what[b])
			_tell("%s: %s in something in %d of %d steps %s" % [name_, kind, q.inside, q.steps, worst.slice(0, 5)], q.inside == 0)

	## People and the dog, while he runs through the place, at noon and when they go home.
	func _ghosts() -> void:
		Game.state.finds.append(Dog.KEY)
		for i: int in ([1000, 0, 1, 8] if not args.has("place") else [int(args.place)]):
			var mid := Vector3(0, 0, 306) if i == 1000 else Vector3(main.valley.wide.plan.places[i][1], 0, main.valley.wide.plan.places[i][3])
			for hour: float in [12.0, 21.2]:
				var tally := {}
				Game.state.hour = hour
				_to(mid + Vector3(6, 0, 6))
				await _wait(3.0)
				p.bot = {"sprint": false, "move": Vector2(0, -1)}
				var turn := create_tween().set_loops()
				turn.tween_property(p, "yaw", TAU, 9.0).from(0.0)
				await _haunt(12.0, tally, func() -> Array: return get_tree().get_nodes_in_group("actors") + [main.dog])
				turn.kill()
				p.bot = {"move": Vector2.ZERO}
				_say_tally("%d at %d" % [i, int(hour)], tally)

	## At a gallop along the roads, through the places and over the country: does anything stop her or throw him where the way is free?
	func _ride() -> void:
		var mare: Mare = main.mare
		Game.state.hour = 12.0
		var ways: Array = main.valley.land.paths if not args.has("far") else main.valley.wide.plan.roads
		var only: Array = Array(String(args.get("far", args.get("near", "0,1,2,3,4,5"))).split(",")).map(func(q: String) -> int: return int(q))
		Engine.time_scale = 2.0
		Engine.physics_ticks_per_second = 120
		for w: int in only:
			if w >= ways.size() or ways[w].size() < 6:
				continue
			var l: Array = ways[w]
			var here := Vector3(l[0][0], 0, l[0][1])
			p.hp = p.max_hp
			_to(here)
			await _wait(1.5)
			mare.visible = true
			mare._coming = false
			mare.global_position = main.valley.terrain.ground(here)
			mare.rotation.y = atan2(l[2][0] - l[0][0], l[2][1] - l[0][1])
			mare.body.stand()
			mare.mount()
			var i := 1
			var t := 0.0
			var slow := 0.0
			var stops := []
			var falls := []
			var scenes := {}
			var gone := 0.0
			var was := p.global_position
			while i < l.size() and t < 60.0:
				await get_tree().physics_frame
				# A scene on the way is no hindrance
				if main.hud.in_cinema():
					scenes["%d, %d" % [int(was.x), int(was.z)]] = true
					slow = -2.0
					continue
				var dt := get_physics_process_delta_time()
				t += dt
				gone += was.distance_to(p.global_position)
				was = p.global_position
				mare.wind = 1.0
				mare.blown = false
				var d := Vector2(l[i][0] - p.global_position.x, l[i][1] - p.global_position.z)
				if d.length() < 8.0:
					i += 1
					continue
				var off := absf(angle_difference(p.facing, atan2(d.x, d.y)))
				p.yaw = atan2(d.x, d.y) + PI
				p.bot = {"sprint": off < 0.5, "move": Vector2(0, -1)}
				if p.state != "ride":
					falls.append("%d, %d (%s)" % [int(was.x), int(was.z), _meets(was + p.forward() * 1.3, 1.6, 0.7)])
					await _until(func() -> bool: return p.state == "move", 5.0)
					i += 1
					mare._coming = false
					mare.global_position = main.valley.terrain.ground(Vector3(l[mini(i, l.size() - 1)][0], 0, l[mini(i, l.size() - 1)][1]))
					mare.mount()
				slow = slow + dt if mare._speed < 1.0 and t > 1.5 else 0.0
				if slow > 0.8:
					stops.append("%d, %d (%s; free for %.1f m, %s, blown %s)" % [int(was.x), int(was.z), _meets(was + p.forward() * 1.3, 1.15, 0.6), mare._room(p.facing, 6.0), "at a wall" if p.is_on_wall() else p.state, mare.blown])
					i += 2
					slow = -2.0
					mare.global_position = main.valley.terrain.ground(Vector3(l[mini(i, l.size() - 1)][0], 0, l[mini(i, l.size() - 1)][1]))
					p.global_position = mare.global_position
			p.bot = {"move": Vector2.ZERO}
			_tell("way %d: %.0f m in %.0f s, stopped at %s, thrown at %s, scenes at %s" % [w, gone, t, stops, falls, scenes.keys()], stops.is_empty() and falls.is_empty())
			if p.state == "ride":
				p._free()
			await _wait(0.5)
		Engine.time_scale = 1.0

	## Every kind of game put to flight in a wood and beside a farm.
	func _herds() -> void:
		Game.state.hour = 12.0
		p.quarry._next = 1e9
		for q: Array in [["wood", Vector3(-150, 0, 150)], ["wood_2", Vector3(300, 0, -250)], ["village", Vector3(0, 0, 330)]]:
			var tally := {}
			_to(q[1])
			await _wait(2.5)
			for go in 4:
				for b: Beast in p.quarry.beasts.duplicate():
					b.queue_free()
				p.quarry.beasts.clear()
				var a := go * 1.57
				p.quarry.settle([["hind", "hind", "stag"], ["hare"], ["fox"], ["wolf", "wolf"]][go], p.global_position + Vector3(sin(a), 0, cos(a)) * 9.0)
				await get_tree().physics_frame
				for b: Beast in p.quarry.beasts:
					if not b is Wolf:
						b._bolt_off()
				var at := p.quarry.beasts.map(func(b: Beast) -> Vector3: return b.global_position)
				await _haunt(4.0, tally, func() -> Array: return p.quarry.beasts)
				print("HERD %s %d: %s" % [q[0], go, p.quarry.beasts.map(func(b: Beast) -> String: return "%s %s went %.1f" % [b.kind, b.state, b.global_position.distance_to(at[p.quarry.beasts.find(b)])])])
			_say_tally(q[0], tally)

	## The places from which things were moved off the road.
	func _views() -> void:
		Game.state.hour = 12.0
		for q: Array in [["house_c", 6, 292, 22, 272], ["house_b", -8, 294, -26, 274], ["east", 24, 299, 60, 306], ["house_d", -40, 279, -64, 262], ["bell_0", 12, 498, 22, 512], ["bell_mine", -322, -84, -334, -93], ["bell_east", 464, 202, 476, 208], ["bell_steps", -326, 396, -338, 406]]:
			_to(Vector3(q[1], 0, q[2]))
			p.visible = false
			await _wait(1.6)
			await _view(main.valley.terrain.ground(Vector3(q[1], 0, q[2])) + Vector3.UP * 3.2, main.valley.terrain.ground(Vector3(q[3], 0, q[4])) + Vector3.UP * 1.6, "clear_" + q[0], 62)
		for i: int in [1, 8]:
			var s: Array = main.valley.wide.plan.places[i][6].filter(func(b: Array) -> bool: return String(b[0]) == "well")[0]
			_to(Vector3(s[1], 0, s[2]))
			await _wait(2.5)
			await _view(main.valley.terrain.ground(Vector3(s[1] + 13.0, 0, s[2] + 13.0)) + Vector3.UP * 11.0, main.valley.terrain.ground(Vector3(s[1], 0, s[2])), "clear_market_%d" % i, 70)
		p.visible = true

	## Every place where the smuggler waits, by night.
	func _nooks() -> void:
		Game.state.hour = 22.0
		for i: int in Smuggler.NOOKS:
			var at := main.wilds.smuggler.where(i)
			var face: float = Smuggler.NOOKS[i][2]
			var f := Vector3(sin(face), 0, cos(face))
			_to(at + f * 5.0)
			await _until(func() -> bool: return main.wilds.smuggler._at == i, 6.0)
			await _wait(1.8)
			p.visible = false
			var man: Actor = main.wilds.smuggler._man
			_tell("smuggler %d stands %.2f m over the ground" % [i, man.global_position.y - main.valley.terrain.height(at.x, at.z)], absf(man.global_position.y - main.valley.terrain.height(at.x, at.z)) < 0.1)
			await _view(at + f * 4.4 + f.cross(Vector3.UP) * 1.6 + Vector3.UP * 1.8, at + Vector3.UP * 1.0, "nook_%d" % i, 58)
			await _view(at - f * 5.0 + f.cross(Vector3.UP) * 3.0 + Vector3.UP * 5.0, at + f * 1.0, "nook_back_%d" % i, 62)
			p.visible = true

	## One is finished while three others are awake round him.
	func _crowd() -> void:
		Game.state.hour = 12.0
		_to(Vector3(-20, 0, 300))
		await _wait(1.5)
		p.immortal = false
		for go in 3:
			p.hp = p.max_hp
			var all: Array = []
			for k in 4:
				var foe: Foe = main.story.foe("reaver", main.valley.terrain.ground(p.global_position + p.forward().rotated(Vector3.UP, [0.0, 0.9, -0.9, 2.6][k]) * [2.0, 3.6, 3.6, 4.0][k]), false)
				foe.awake = true
				all.append(foe)
			await _wait(1.2)
			all[0]._break()
			await _wait(0.2)
			var had := p.hp
			p.cam.make_current()
			p._execute(all[0])
			var near := INF
			var k := 0
			while p.state == "execute" and k < 14:
				await _wait(0.2)
				for o: Foe in all.slice(1):
					near = minf(near, minf(o.flat_to(p), o.flat_to(all[0])))
				if k in [2, 5]:
					await _shot("crowd_%d_%d" % [go, k])
				k += 1
			_tell("in a crowd: dead %s, no blow taken (%.0f of %.0f), the others no nearer than %.2f m, he is %s" % [not all[0].alive(), p.hp, had, near, p.state], not all[0].alive() and p.hp >= had and near > 0.55 and p.state != "execute")
			for o: Foe in all:
				o.queue_free()
			await _wait(0.4)
		p.immortal = true

	## A film of him smoking: run it with --write-movie x.avi --fixed-fps 30. FILM is printed with the frames where it begins and ends.
	func _film() -> void:
		Game.state.hour = 15.5
		Game.state.gear.append("pipe")
		Game.state.goods["tobacco"] = 1
		_to(Vector3(-20, 0, 300))
		main.hud.offset = Vector2(9999, 0)
		await _wait(6.0)
		p.control = false
		p.facing = 0.6
		var from := Engine.get_process_frames()
		p.smoke("tobacco")
		var clock := 0.0
		lens.fov = 38
		lens.make_current()
		while clock < 9.6:
			clock += get_process_delta_time()
			var at := p.global_position + Vector3.UP * lerpf(1.45, 1.47, smoothstep(0.0, 6.0, clock))
			lens.look_at_from_position(at + Basis(Vector3.UP, p.facing + lerpf(0.45, 1.25, clock / 9.6)).z * lerpf(1.55, 1.25, smoothstep(0.0, 7.0, clock)) + Vector3.UP * 0.05, at + p.forward() * 0.10)
			await get_tree().process_frame
		print("FILM %d %d" % [from, Engine.get_process_frames()])
		main.hud.offset = Vector2.ZERO
		p.control = true

	## Walls of rock beside the roads, from near by and from afar.
	func _rock() -> void:
		var land: Terrain = main.valley.terrain
		var n := 0
		for r: int in [4, 2, 7, 12, 16]:
			var way: Array = main.valley.wide.plan.roads[r]
			var best := []
			for i in range(4, way.size() - 4, 3):
				for a in 12:
					for far: float in [45.0, 90.0]:
						var at := Vector2(way[i][0] + cos(a * TAU / 12.0) * far, way[i][1] + sin(a * TAU / 12.0) * far)
						var steep := Vector2(land.height(at.x + 4, at.y) - land.height(at.x - 4, at.y), land.height(at.x, at.y + 4) - land.height(at.x, at.y - 4)).length() / 8.0
						if best.is_empty() or steep > best[0]:
							best = [steep, at, way[i]]
			_to(Vector3(best[2][0], 0, best[2][1]))
			main.hud.visible = false
			await _wait(2.0)
			var eye := p.global_position + Vector3.UP * 2.2
			lens.fov = 55
			lens.look_at_from_position(eye, Vector3(best[1].x, land.height(best[1].x, best[1].y), best[1].y))
			lens.make_current()
			await _wait(0.3)
			await _shot("rock_%d" % n)
			n += 1
		main.hud.visible = true

	## Up from either side, seen from both; then a cut to the right and one to the left, with a light and a heavy hand, standing and at a canter.
	func _saddle() -> void:
		var mare: Mare = main.mare
		var o := main.valley.terrain.ground(Vector3(main.valley.wide.sites[0][1], 0, main.valley.wide.sites[0][3]))
		p.immortal = true
		for side: float in [1.0, -1.0]:
			_to(o + Vector3(side * 1.7, 0, 1.4))
			await _wait(3.0)
			mare.visible = true
			mare._coming = false
			mare.global_position = main.valley.terrain.ground(o)
			mare.rotation.y = 0.0
			mare.body.stand()
			await _wait(0.5)
			mare.get_on()
			_tell("on foot to her side", p.state == "walk" and await _until(func() -> bool: return p.state == "ride", 6.0))
			var c := mare.global_position + Vector3.UP * 1.25
			lens.fov = 45
			var n := 0
			while p.person.seat().k < 1.0 and n < 40:
				lens.look_at_from_position(c + Vector3(side * 3.4, 0.5, 2.0 if n % 2 == 0 else -2.4), c)
				lens.make_current()
				await _shot("on_%s_%02d" % ["left" if side > 0.0 else "right", n])
				n += 1
				await _wait(0.12)
			await _wait(0.7)
			await _shot("on_%s_sits" % ["left" if side > 0.0 else "right"])
			for key: String in ["light", "heavy"]:
				for at: float in [-1.0, 1.0]:
					var f := Foe.spawn(main, "reaver", main.valley.terrain.ground(mare.global_position + Vector3(at * 1.7, 0, 0.7)))
					f.terrain = main.valley.terrain
					f.set_physics_process(false)
					var had := f.hp
					c = mare.global_position + Vector3.UP * 1.5
					p.press_key(key)
					for k in 9:
						lens.look_at_from_position(c + Vector3(at * 2.6, 0.4, 3.4), c)
						lens.make_current()
						if side > 0.0:
							await _shot("cut_%s_%s_%d" % [key, "left" if at > 0.0 else "right", k])
						await _wait(0.09)
					await _wait(1.0)
					_tell("%s to the %s: %.0f of %.0f left" % [key, "left" if at > 0.0 else "right", f.hp, had], f.hp < had and p.state == "ride")
					f.queue_free()
					await _wait(0.1)
			p.cam.make_current()
			var hp := p.hp
			p.immortal = false
			p.take(null, 5.0, {"at": p.global_position + Vector3(2, 0, 0)})
			_tell("a cut does not throw him: %.0f of %.0f" % [p.hp, hp], p.state == "ride" and p.hp < hp)
			p.immortal = true
			await _wait(8.0)
			_tell("the axe goes back over his shoulder", p.stowed)
			p.press_key("parry")
			await _wait(0.6)
			_tell("and off again", p.state != "ride" and p.mount == null)

	## At a gallop along a straight piece of road, over an enemy and then over a man.
	func _run_over() -> void:
		var mare: Mare = main.mare
		var t := main.valley.terrain
		var way: Array = main.valley.wide.plan.roads[4]
		var best := [9.0, 10]
		for k in range(10, way.size() - 12):
			var most := 0.0
			for m in range(k, k + 10):
				var a := Vector2(way[m + 1][0] - way[m][0], way[m + 1][1] - way[m][1])
				most = maxf(most, absf(a.angle_to(Vector2(way[k + 1][0] - way[k][0], way[k + 1][1] - way[k][1]))))
			if most < best[0]:
				best = [most, k]
		var from := Vector3(way[best[1]][0], 0, way[best[1]][1])
		var on := (Vector3(way[best[1] + 8][0], 0, way[best[1] + 8][1]) - from).normalized()
		p.immortal = true
		_to(from)
		await _wait(5.0)
		mare.visible = true
		mare._coming = false
		mare.global_position = t.ground(from)
		mare.rotation.y = atan2(on.x, on.z)
		mare.mount()
		await _wait(0.5)
		_tell("in the saddle", p.state == "ride")
		p.yaw = atan2(-on.x, -on.z)
		var g := Foe.spawn(main, "reaver", t.ground(from + on * 24.0))
		g.terrain = t
		g.set_physics_process(false)
		var full := g.hp
		p.bot = {"sprint": true, "move": Vector2(0, -1)}
		await _until(func() -> bool: return g.hp < full, 8.0)
		_tell("she runs him down: %.0f of %.0f, she still goes %.1f m/s" % [g.hp, full, mare._speed], g.hp < full and p.state == "ride" and mare._speed > 5.0)
		await _shot("run_down")
		g.queue_free()
		var man := Actor.make(main, "man_1", t.ground(p.global_position + p.forward() * 18.0), PI)
		_tell("a man goes down before her", await _until(func() -> bool: return man.down(), 6.0) and p.state == "ride")
		await _wait(0.4)
		await _shot("man_down")
		_tell("and gets up again", await _until(func() -> bool: return not man.down(), 8.0) and man.visible)

	## What he sees on his way, by day: from the paths of Kaltental and the roads outside, along them and to one side. --paths=4,5 --roads=2,9 --hour=11
	func _gaze() -> void:
		Game.state.hour = float(args.get("hour", "11"))
		main.story.sky_now(0.1)
		main.wilds.town._quiet = 1e9
		main.wilds._patrol = 1e9
		main.hud.visible = false
		var ways := []
		for i: String in String(args.get("paths", "4,5,7,8,10,12,16")).split(",", false):
			ways.append(["path" + i, main.valley.land.paths[int(i)]])
		for i: String in String(args.get("roads", "2,9,20")).split(",", false):
			ways.append(["road" + i, main.valley.wide.plan.roads[int(i)]])
		for q: Array in ways:
			for k: float in [0.3, 0.65]:
				var n := clampi(int(q[1].size() * k), 0, q[1].size() - 2)
				_to(Vector3(q[1][n][0], 0, q[1][n][1]))
				p.yaw = atan2(-(q[1][n + 1][0] - q[1][n][0]), -(q[1][n + 1][1] - q[1][n][1]))
				p.facing = p.yaw + PI
				await _wait(3.5)
				await _shot("gaze_%s_%d_along" % [q[0], int(k * 100)])
				p.yaw += PI * 0.5
				await _wait(0.6)
				await _shot("gaze_%s_%d_aside" % [q[0], int(k * 100)])

	## How even the pictures come: at a gallop along a road into a town, through it, and turning round on the spot. Every slow picture with what was going on.
	func _smooth() -> void:
		Engine.max_fps = 0
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		Game.settings.quality = int(args.get("graphics", "3"))
		main.air.apply_quality()
		Game.settings_changed.emit()
		p.immortal = true
		Game.state.hour = 11.0
		var t: Terrain = main.valley.terrain
		var way: Array = main.valley.wide.plan.roads[int(args.get("road", "4"))]
		var eye := get_viewport().get_viewport_rid()
		RenderingServer.viewport_set_measure_render_time(eye, true)
		if args.has("who"):
			main.add_child(Sleuth.new())
		_to(t.ground(Vector3(way[0][0], 0, way[0][1])))
		await _wait(6.0)
		var pipes := func() -> int: return int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW) + Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SURFACE) + Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_MESH))
		for turn: String in ["first ride", "second ride", "on the spot"]:
			var took: Array[float] = []
			var slow := []
			var secs := 0.0
			var i := 1
			var u := 0.0
			var was: int = pipes.call()
			var last := Time.get_ticks_usec()
			while secs < 22.0 and i < way.size():
				await get_tree().process_frame
				var now := Time.get_ticks_usec()
				var ms := (now - last) / 1000.0
				last = now
				secs += ms / 1000.0
				took.append(ms)
				var built: int = pipes.call()
				var here := {"x": roundi(p.global_position.x), "z": roundi(p.global_position.z), "draw cpu": snappedf(RenderingServer.viewport_get_measured_render_time_cpu(eye), 0.1), "card": snappedf(RenderingServer.viewport_get_measured_render_time_gpu(eye), 0.1), "setup": snappedf(RenderingServer.get_frame_setup_time_cpu(), 0.1), "nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT), "bodies": Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS), "card memory": roundi(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1e6)}
				if ms > 25.0:
					slow.append("%.1f s: %.0f ms (%.0f steps, %.0f drawing beside it, %d pipelines) %s" % [secs, ms, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, built - was, here])
				was = built
				if turn == "on the spot":
					p.yaw += ms * 0.002
					continue
				var a := t.ground(Vector3(way[i - 1][0], 0, way[i - 1][1]))
				var b := t.ground(Vector3(way[i][0], 0, way[i][1]))
				u += 15.0 * minf(ms, 50.0) / 1000.0 / maxf(a.distance_to(b), 0.1)
				p.global_position = a.lerp(b, minf(u, 1.0)) + Vector3.UP * 0.2
				p.yaw = lerp_angle(p.yaw, atan2(-(b.x - a.x), -(b.z - a.z)), 0.05)
				if u >= 1.0:
					u = 0.0
					i += 1
			took.sort()
			var n := took.size()
			print("SMOOTH %s: %d pictures, half of them in %.1f ms, 95 of 100 in %.1f, 99 in %.1f, longest %.0f; %d took more than 25 ms" % [turn, n, took[n / 2], took[int(n * 0.95)], took[int(n * 0.99)], took[-1], slow.size()])
			for s: String in slow.slice(0, 25):
				print("SMOOTH   " + s)
			if turn == "first ride":
				_to(t.ground(Vector3(way[0][0], 0, way[0][1])))
				await _wait(4.0)

	## Getting off and on again does not make a tired horse fresh; a night's rest does.
	func _tired() -> void:
		var mare: Mare = main.mare
		var o := main.valley.terrain.ground(Vector3(main.valley.wide.sites[0][1], 0, main.valley.wide.sites[0][3]))
		p.immortal = true
		_to(o)
		await _wait(3.0)
		mare.visible = true
		mare._coming = false
		mare.global_position = main.valley.terrain.ground(o)
		mare.body.stand()
		mare.mount()
		mare.wind = 0.0
		mare.blown = true
		await _wait(0.5)
		p.press_key("parry")
		await _wait(1.5)
		_tell("he is off her", p.state != "ride")
		mare.get_on()
		await _until(func() -> bool: return p.state == "ride" and p.person.seat().k >= 1.0, 8.0)
		_tell("on again, and she is still blown: %.2f of her wind" % mare.wind, p.state == "ride" and mare.blown and mare.wind < 0.4)
		Game.state.hour += 2.0
		await _wait(0.2)
		_tell("two hours later she is rested: %.2f" % mare.wind, not mare.blown and mare.wind >= 1.0)
		p.press_key("parry")
		await _wait(0.6)

	## In the procession: from five metres behind he catches up by walking, standing on the bell costs nothing, and the pause stops them all.
	func _march() -> void:
		var story: Director = main.story
		var line: Array = Director.stages().march.line
		_to(Vector3(line[0][0], 0, line[0][1]))
		await _wait(4.0)
		var began := Time.get_ticks_msec()
		story.march(line.slice(0, 3), ["percht_ringer", "percht_reaver", "percht_runner", "percht_shield"], [])
		await _until(func() -> bool: return story.quiet and main.hud.goal != Vector3.INF, 5.0)
		await _wait(1.0)
		var late := main.hud.goal as Vector3
		await _until(func() -> bool: return p.flat_to_point(main.hud.goal) > 5.0, 20.0)
		main.hud.doubt = 0.0
		var most := 0.0
		var near := INF
		var paused := false
		while story.quiet and Time.get_ticks_msec() - began < 150000:
			await get_tree().physics_frame
			var off := (main.hud.goal - p.global_position) * Vector3(1, 0, 1)
			if story.quiet and off.length() < 500.0:
				p.yaw = atan2(off.x, off.z) + PI
				p.bot = {"move": Vector2(0, -1) if off.length() > 0.8 and not story.still else Vector2.ZERO}
				near = minf(near, off.length())
				most = maxf(most, main.hud.doubt)
			if near < 1.0 and not paused:
				paused = true
				late = main.hud.goal
				main.menu.pause()
				await _wait(3.0)
				_tell("in the pause the column stands", late.distance_to(main.hud.goal) < 0.2)
				main.menu.close()
		p.bot = {"move": Vector2.ZERO}
		_tell("he catches up, to %.1f m; doubt at most %.2f; %.0f s in all" % [near, most, (Time.get_ticks_msec() - began) / 1000.0], near < 1.0 and most < 0.25 and not story.quiet)

	## The two brothers at once, for 75 seconds: what cannot be parried comes one at a time, with a pause, and yet it comes.
	func _sextons() -> void:
		_to(Vector3(30, 0, 520))
		await _wait(2.0)
		var two: Array[Foe] = []
		for i in 2:
			var f := Foe.spawn(main, "sexton_%d" % (i + 1), main.valley.terrain.ground(p.global_position + p.forward() * 8.0 + p.global_basis.x * (i * 6.0 - 3.0)))
			f.terrain = main.valley.terrain
			f.arena = p.global_position
			f.arena_r = 16.0
			f.wake()
			two.append(f)
		var last := {}
		var hard := []
		var kinds := {}
		var plain := 0
		var from := Foe._seconds()
		while Foe._seconds() - from < 75.0:
			await get_tree().physics_frame
			var now := Foe._seconds()
			p.bot = {"move": Vector2(0, 1) if fmod(now, 9.0) < 2.5 else Vector2.ZERO}
			for f in two:
				var on: Variant = f.move if f.state == "attack" else null
				if on != null and (not last.has(f) or last[f] != on):
					var what: String = on.get("special", on.anim)
					if on.get("hard", false):
						hard.append(now)
						kinds[what] = kinds.get(what, []) + [snappedf(now - from, 0.1)]
					else:
						plain += 1
				last[f] = on
		p.bot = {}
		var least := INF
		for i in range(1, hard.size()):
			least = minf(least, hard[i] - hard[i - 1])
		print("  in 75 seconds: %d that can be parried; the others at %s" % [plain, kinds])
		_tell("unparryable blows of the two: %d, at least %.1f s apart" % [hard.size(), least], hard.size() >= 3 and least >= Rules.PAUSES.hard - 0.1 and plain > hard.size())
		_tell("one charge in %d s" % Rules.PAUSES.charge, range(1, kinds.get("charge", []).size()).all(func(i: int) -> bool: return kinds.charge[i] - kinds.charge[i - 1] >= Rules.PAUSES.charge - 0.2))
		for f in two:
			f.queue_free()

	## Every kind of short scene; each ends by itself, gives him back his hands and the camera, and can be cut short.
	func _scenes() -> void:
		var story: Director = main.story
		var m := story.moments
		var o := main.valley.terrain.ground(Vector3(-12, 0, 330))
		_to(o)
		await _wait(6.0)
		Game.set_flag("town0")
		# Nobody calls out to him meanwhile
		main.wilds.town._quiet = 1e9
		story.offer = {}
		for how: String in ["place", "thing", "man", "deed", "sky", "view"]:
			await _until(func() -> bool: return not m._on, 12.0)
			var at: Variant = {"place": o + Vector3(30, 0, -40), "thing": o + p.forward() * 1.3, "man": main.dog, "deed": null, "sky": null, "view": null}[how]
			if how == "man":
				main.dog.visible = true
				main.dog.global_position = main.valley.terrain.ground(p.global_position + p.forward() * 1.8)
			var began := Time.get_ticks_msec()
			story.moment(how, at, ["A test", how, 3.0, Look.BRASS])
			await _wait(1.0)
			_tell("%s: on" % how, main.hud.in_cinema() and not p.control)
			await _shot("scene_%s_0" % how)
			await _wait(1.6)
			await _shot("scene_%s_1" % how)
			var over := await _until(func() -> bool: return not m._on, 12.0)
			_tell("%s: over after %.1f s" % [how, (Time.get_ticks_msec() - began) / 1000.0], over and p.control and not main.hud.in_cinema() and p.cam.current and not Foe.film)
		# Not in a fight; and somebody new is shown once
		Game.state.flags.erase("sight_brute")
		_to(Vector3(30, 0, 520))
		await _wait(2.0)
		m._last_sight = -99.0
		var f := Foe.spawn(main, "brute", main.valley.terrain.ground(p.global_position + p.forward() * 8.0))
		f.terrain = main.valley.terrain
		p.yaw = p.facing + PI
		f.wake()
		p.lock = f
		_tell("a face nobody has met before", await _until(func() -> bool: return m._on, 5.0))
		if not m._on:
			print("DUEL he: %s, %s, %.1f m off, awake %s, seen %s, player %s, dark %s" % [f.state, f.visible, f.flat_to(p), f.awake, p.cam.is_position_in_frustum(f.center()), p.state, main.hud.dark()])
		for i in 4:
			await _wait(0.35)
			await _shot("scene_sight_%d" % i)
		_tell("and the fight goes on", await _until(func() -> bool: return not m._on and p.control and p.cam.current, 5.0))
		story.moment("deed", null, ["Only words", "", 2.0])
		await _wait(0.5)
		_tell("no scene in a fight", not main.hud.in_cinema())
		await _wait(6.0)
		_tell("nor after it, so late", not main.hud.in_cinema())
		# Half a minute's rest
		f._spend("leap")
		var one: bool = f._rested("leap")
		Foe._ours["leap"] = Foe._seconds() - Rules.PAUSE - 0.1
		_tell("a leap comes back after half a minute, not before", not one and f._rested("leap"))
		var before := Game.clock
		get_tree().paused = true
		await get_tree().create_timer(0.7, true, false, true).timeout
		var stood := Game.clock == before
		get_tree().paused = false
		await _wait(0.3)
		_tell("rests do not run out while the game is paused", stood and Game.clock > before)
		f.queue_free()

	## The mare: every gait from the side, whether a hoof that carries stays where it is, his seat, a leap, and a beam at the height of his head.
	func _horse() -> void:
		var way: Array = main.valley.wide.plan.roads[4]
		var mare: Mare = main.mare
		var here := Vector3(way[20][0], 0, way[20][1])
		_to(here)
		await _wait(2.0)
		var dir := Vector3(way[24][0] - way[20][0], 0, way[24][1] - way[20][1])
		mare.visible = true
		mare.global_position = main.valley.terrain.ground(here + Vector3(2, 0, 2))
		mare.rotation.y = atan2(dir.x, dir.z)
		mare.body.stand()
		await _wait(7.0)
		for q: Array in [["stand_side", 4.2, 1.45, 0.2, 1.05], ["stand_front", 3.6, 0.45, 0.35, 1.2], ["stand_back", 3.8, 2.6, 0.4, 1.1], ["stand_face", 1.7, 0.75, 0.35, 1.75]]:
			var f := Basis(Vector3.UP, mare.rotation.y).z
			var c: Vector3 = mare.global_position + Vector3.UP * q[4] + (f * 1.0 if q[0] == "stand_face" else Vector3.ZERO)
			lens.fov = 40
			lens.look_at_from_position(c + Basis(Vector3.UP, mare.rotation.y + q[2]).z * q[1] + Vector3.UP * q[3], c)
			lens.make_current()
			await _wait(0.2)
			await _shot(q[0])
		mare.mount()
		await _wait(0.9)
		for q: Array in [["seat_side", 2.6, 1.5, 0.1], ["seat_front", 2.8, 0.5, 0.2], ["seat_back", 2.8, 2.7, 0.3]]:
			var c := p.global_position + Vector3.UP * 1.45
			lens.look_at_from_position(c + Basis(Vector3.UP, mare.rotation.y + q[2]).z * q[1] + Vector3.UP * q[3], c)
			await _shot(q[0])
		var i := 22
		for q: Array in [["walk", 0.4, false, 3.0], ["trot", 1.0, false, 3.0], ["canter", 1.0, true, 2.0], ["gallop", 1.0, true, 5.0]]:
			mare.blown = q[0] == "canter"
			mare.wind = 0.05 if mare.blown else 1.0
			p.bot = {"sprint": q[2], "move": Vector2(0, -q[1])}
			var secs := 0.0
			var slip := 0.0
			var worst := 0.0
			var n := 0
			var was := {}
			var shots := 0
			while secs < q[3] + 0.5:
				var d := Vector2(way[i][0] - p.global_position.x, way[i][1] - p.global_position.z)
				if d.length() < 9.0:
					i += 1
				p.yaw = lerp_angle(p.yaw, atan2(d.x, d.y) + PI, 0.12)
				await get_tree().physics_frame
				var dt := get_physics_process_delta_time()
				secs += dt
				var b := mare.body
				for k in 4:
					var l: Dictionary = b._legs[k]
					var toe: Vector3 = b.global_transform * (b._at[l.names[4]] + b._r[l.names[4]] * l.off)
					if l.down and was.has(k) and secs > q[3] * 0.5:
						var v: float = ((toe - was[k]) * Vector3(1, 0, 1)).length() / dt
						slip += v
						worst = maxf(worst, v)
						n += 1
					was.erase(k)
					if l.down:
						was[k] = toe
				if secs > q[3] and shots < 4 and args.has("shots"):
					var c := p.global_position + Vector3.UP * 1.25
					lens.look_at_from_position(c + mare.global_basis.x * 4.6 + mare.global_basis.z * 0.4 + Vector3.UP * 0.15, c)
					await _shot("%s_%d" % [q[0], shots])
					shots += 1
			_tell("%s: %.1f m/s, a hoof that carries slips %.2f m/s, at worst %.2f" % [q[0], mare._speed, slip / maxf(n, 1.0), worst], slip / maxf(n, 1.0) < mare._speed * 0.06)
		p.press_key("dodge")
		var top := 0.0
		for f in 45:
			await get_tree().physics_frame
			top = maxf(top, p.global_position.y - main.valley.terrain.height(p.global_position.x, p.global_position.z))
			if f == 16:
				var c := p.global_position + Vector3.UP * 1.0
				lens.look_at_from_position(c + mare.global_basis.x * 5.4 + Vector3.UP * 0.15, c)
				await _shot("leap")
		_tell("she leaps %.2f m high and he stays on" % top, top > 0.7 and p.state == "ride")
		var beam := StaticBody3D.new()
		var hull := CollisionShape3D.new()
		hull.shape = BoxShape3D.new()
		hull.shape.size = Vector3(8, 0.3, 0.3)
		beam.add_child(hull)
		main.add_child(beam)
		var at := p.global_position + p.forward() * 14.0
		beam.global_position = main.valley.terrain.ground(at) + Vector3.UP * 2.35
		beam.rotation.y = p.facing
		var hp := p.hp
		var off := await _until(func() -> bool: return p.state == "down", 4.0)
		_tell("a beam at the height of his head throws him: %.0f of %.0f health left" % [p.hp, hp], off and p.hp < hp and p.mount == null)
		for f in 4:
			var c := p.global_position + Vector3.UP * 0.7
			lens.look_at_from_position(c + Basis(Vector3.UP, p.facing).x * 4.5 + Vector3.UP * 0.5, c)
			await _shot("fall_%d" % f)
			await _wait(0.12 if f < 2 else 0.5)
		p.bot = {"move": Vector2.ZERO}
		await _wait(2.5)
		_tell("he gets up again, and she waits", p.state == "move" and absf(p.person.position.y) < 0.01 and mare.visible and mare._speed < 0.1)
		beam.queue_free()
		var hunt := Hunt.make(main.story, ["sexton", "soldier", "percht_ringer"])
		hunt.watch(p.global_position + Basis(Vector3.UP, p.facing).x * 9.0, 4.0, 0.0, PI)
		await _wait(0.6)
		var c := p.global_position + Vector3.UP * 1.6
		lens.look_at_from_position(c, c + Basis(Vector3.UP, p.facing).x * 9.0 - Vector3.UP * 0.3)
		await _shot("hunt_watch")
		var ahead := p.forward()
		var by := p.global_position + ahead.cross(Vector3.UP) * -7.0
		hunt.ride(by, ahead, range(3), 2.6, func() -> bool: return true, 0.0, 30.0)
		await _until(func() -> bool: return hunt.riders[1].node.global_position.distance_to(by) < 2.5, 6.0)
		var there: Vector3 = hunt.riders[1].node.global_position + Vector3.UP * 1.3
		lens.look_at_from_position(there + ahead.cross(Vector3.UP) * 6.0 + ahead * 2.0, there)
		await _shot("hunt_ride")
		await _until(func() -> bool: return not hunt.riding, 8.0)
		hunt.leave()
		p.cam.make_current()

	## Somebody in every village needs help, says so, and can be found.
	func _help() -> void:
		var folk: Folk = main.wilds.folk
		var town: Town = main.wilds.town
		for i: int in range(main.valley.wide.plan.places.size()) + [Town.KALTENTAL]:
			var n := Folk.TASKS.filter(func(q: Dictionary) -> bool: return Folk.PEOPLE[q.who][0] == i).size()
			var kind: String = main.valley.wide.plan.places[i][5] if i != Town.KALTENTAL else "village"
			if kind in ["city", "village", "hamlet", "mine", "abbey", "fort"]:
				_tell("%s: %d tasks%s" % [Towns.ascii(main.valley.wide.plan.places[i][0]) if i != Town.KALTENTAL else "Kaltental", n, " and a board" if i in Jobs.PLACES else ""], n >= (1 if i == 10 else 2) or i in Jobs.PLACES)
		var land: Terrain = main.valley.terrain
		for q: Dictionary in Folk.TASKS:
			for s: Dictionary in q.steps + (Folk.OTHER[q.id].steps if Folk.OTHER.has(q.id) else []):
				if s.has("at"):
					var at := folk.place(s.at)
					var steep := 0.0
					for k in 8:
						steep = maxf(steep, absf(land.height(at.x + cos(k * TAU / 8.0) * 4.0, at.z + sin(k * TAU / 8.0) * 4.0) - at.y))
					if steep > 1.4:
						_tell("%s: %.1f m up or down within 4 m" % [q.id, steep], false)
		for who: String in ["man_1", "theres", "ruf", "balthes"]:
			town._quiet = 0.0
			Game.autoplay = 0
			var id: String = folk.asks(who).id
			var c := folk.home(who)
			_to(c + Vector3(16, 0, 16))
			await _until(func() -> bool: return folk._here.has(who), 20.0)
			await _until(func() -> bool: return main.hud.marks.any(func(m: Array) -> bool: return m[0] == "ask"), 8.0)
			_tell("%s: named on arrival, on the compass" % who, "lead_" + who in Game.state.known and main.hud.marks.any(func(m: Array) -> bool: return m[0] == "ask"))
			await _shot("ask_" + who)
			var a: Actor = folk._here[who]
			for go in 40:
				if Folk.step_of(id) >= 0:
					break
				# Others who speak first have to be let finish, as in the street
				_to(a.global_position + Vector3(sin(a.facing), 0, cos(a.facing)) * 2.2)
				await _wait(0.8)
				while main.hud.in_cinema():
					await _shot("asks_" + who)
					main.story._skip = true
					await _wait(0.4)
			_tell("%s: asks, and it is in the book" % who, Folk.step_of(id) == 0)
			_tell("%s: nobody is left under a borrowed voice" % who, main.story.called.is_empty() and (not main.story.here("woman_1") or main.story.cast["woman_1"] != folk._here.get("theres")))
		Game.autoplay = -1

	func _chart() -> Chart:
		main.menu.journal(0)
		await _wait(0.6)
		return main.menu.find_children("*", "Chart", true, false).filter(func(c: Node) -> bool: return not c.is_queued_for_deletion())[-1]

	func _words(n: Node) -> String:
		return " ".join(n.find_children("*", "Label", true, false).filter(func(l: Label) -> bool: return l.is_visible_in_tree()).map(func(l: Label) -> String: return l.text))

	func _tap(code: Key) -> void:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.keycode = code
		e.pressed = true
		Input.parse_input_event(e)
		await _wait(0.1)
		e = e.duplicate()
		e.pressed = false
		Input.parse_input_event(e)
		# Two frames without it, or the next press would count as the same one, held
		await get_tree().process_frame
		await get_tree().process_frame

	## Skips what is being said until he can answer.
	func _answers() -> bool:
		return await _until(func() -> bool:
			main.story._skip = true
			return main.hud._replies != null, 12.0)

	## Somebody with a task, asked about themselves, and taken at their word: they stay where they are, and nothing answers for him.
	func _people() -> void:
		var folk: Folk = main.wilds.folk
		var town: Town = main.wilds.town
		var story := main.story
		town._quiet = 1e9
		Game.state.hour = 9.0
		for who: String in ["kunz", "man_1"]:
			_to(folk.home(who) + Vector3(1.6, 0, 1.6))
			_tell("%s is there" % who, await _until(func() -> bool: return folk.body(who) != null and (who != "man_1" or folk._here.has(who)), 20.0))
			var a: Actor = folk.body(who)
			if who == "man_1":
				# He goes about his errands, and the mark goes with him
				Game.state.track = "talk:man_1"
				var from := a.global_position
				var off := 0.0
				for i in 60:
					await _wait(0.5)
					if i > 2:
						off = maxf(off, main.hud.lead.distance_to(a.global_position))
				_tell("the mark walks along: he went %.1f m, it was never more than %.1f m off" % [a.global_position.distance_to(from), off], off < 0.6 and a.global_position.distance_to(from) > 3.0)
				_to(a.global_position + Vector3(4.0, 0, 5.0))
				p.yaw = atan2(-4.0, -5.0) + PI
				await _wait(1.0)
				await _shot("mark_over_him")
				Game.state.track = ""
				_to(a.global_position + Vector3(1.4, 0, 1.0))
			else:
				_tell("a sign over him", main.hud.marks.any(func(m: Array) -> bool: return m[1] is Actor and m[1] == a) or await _until(func() -> bool: return main.hud.marks.any(func(m: Array) -> bool: return m[1] is Actor and m[1] == a), 3.0))
			folk._talk(who)
			_tell("%s: he can answer" % who, await _answers())
			await _wait(0.6)
			await _shot("talk_" + who)
			var rows: int = main.hud._replies.find_children("*", "Button", true, false).size()
			# The first question about them comes after what he can say to the task
			await _tap(KEY_1 + (2 if Folk.OTHER.has(folk.asks(who).id) else 1))
			await _wait(0.6)
			await _shot("asked_" + who)
			_tell("%s: a question of %d, and back again" % [who, rows], await _answers() and Game.state.known.any(func(k: String) -> bool: return k.begins_with(who + "_")))
			# Spoken to a second time in the middle of it, he does not begin again
			folk._talk(who)
			await _wait(28.0 if who == "man_1" else 1.0)
			_tell("%s: one list, and no second beginning" % who, main.hud.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text in ["Not today", "Goodbye"] and b.is_visible_in_tree()).size() == 1)
			_tell("%s: nothing answers for him, and he is still there" % who, main.hud._replies != null and is_instance_valid(a) and a.visible and p.flat_to(a) < 4.0)
			await _tap(KEY_1)
			_tell("%s: the task is his" % who, await _until(func() -> bool:
				story._skip = true
				return Folk.open().any(func(q: Dictionary) -> bool: return q.who == who), 8.0))
			await _wait(0.8)
			_tell("%s: the list is gone" % who, main.hud._replies == null and Game.mouse_held and not main.hud.find_children("*", "Button", true, false).any(func(b: Button) -> bool: return b.text == "Not today" and b.is_visible_in_tree()))
			_tell("%s: and is still there" % who, is_instance_valid(a) and a.visible and not main.hud.in_cinema() and p.control)
		var one: Array = town.all + town._kin
		_to(folk.home("rosa") + Vector3(0, 0, 9))
		await _until(func() -> bool: return town.all.any(func(r: Dictionary) -> bool: return r.a != null and not Folk.PEOPLE.has(r.key)), 20.0)
		one = town.all.filter(func(r: Dictionary) -> bool: return r.a != null and not Folk.PEOPLE.has(r.key))
		if not one.is_empty():
			_to(one[0].a.global_position + Vector3(1.3, 0, 1.0))
			town._talk(one[0])
			_tell("a passer-by has something to say", await _answers())
			await _wait(0.5)
			await _shot("talk_passer")
			await _tap(KEY_ESCAPE)
			_tell("and Escape is goodbye", await _until(func() -> bool:
				story._skip = true
				return not main.hud.in_cinema(), 8.0) and not get_tree().paused)

	## Whoever comes for him comes before his eyes, out of the snow or with a leap, and only then fights.
	func _enter() -> void:
		var story := main.story
		main.wilds.town._quiet = 1e9
		Game.state.hour = 12.0
		var lake: Array = main.valley.terrain.lakes[0]
		for q: Array in [["snow", Vector3(30, 0, 520), ["runner", "reaver", "brute", "marksman"]], ["men", Vector3(30, 0, 520), ["guard", "robber"]], ["ice", Vector3(lake[0], 0, lake[1]), ["runner", "reaver"]]]:
			_to(q[1])
			p.yaw = PI * 0.75
			await _wait(4.0)
			var them := []
			for k: String in q[2]:
				# Asked for behind his back
				them.append(story.foe(k, p.global_position - p.cam.global_basis.z * Vector3(-1, 0, -1) * 16.0))
			_tell("%s: nobody was seen to come into being, at %s m" % [q[0], them.map(func(f: Foe) -> float: return snappedf(f.flat_to(p), 0.1))], them.all(func(f: Foe) -> bool: return not Paths.seen(f.global_position)))
			for i in 9:
				await _wait(0.5)
				await _shot("enter_%s_%d" % [q[0], i])
			_tell("%s: all are there and fight, at %s m" % [q[0], them.map(func(f: Foe) -> float: return snappedf(f.flat_to(p), 0.1))], them.all(func(f: Foe) -> bool: return f.visible and f.awake and f.collision_layer == 4 and f.flat_to(p) < (20.0 if f.data.get("ranged", false) or f.kind == "marksman" else 14.0)))
			for f: Foe in them:
				f.queue_free()
			await _wait(0.5)
		_to(Vector3(30, 0, 520))
		await _wait(3.0)
		main.wilds._live.erase("patrol")
		main.wilds._patrol = 0.0
		_tell("a patrol comes", await _until(func() -> bool: return main.wilds._live.has("patrol"), 30.0))
		for f: Foe in main.wilds._live.get("patrol", []):
			_tell("%.0f m away, %s" % [f.flat_to(p), f.state], f.flat_to(p) < 40.0)
		await _wait(1.6)
		await _shot("enter_patrol")
		main.wilds._patrol = 1e9

	## By wagon from the square to the first village, and home again.
	func _drive() -> void:
		var c: Carter = main.wilds.carter
		var at := Carter.STOPS[Town.KALTENTAL] as Array
		for i: int in ([Town.KALTENTAL] if args.get("stops", "") == "" else (Carter.STOPS.keys() if args.stops == "all" else Array(args.stops.split(",")).map(func(q: String) -> int: return int(q)))):
			if i == Carter.HOME:
				continue
			at = Carter.STOPS[i]
			var f := Vector3(sin(at[2]), 0, cos(at[2]))
			var s := f.cross(Vector3.UP) * float(at[3])
			_to(c.where(i) + s * 5.0 + f * 1.0)
			var there := await _until(func() -> bool: return c._at == i, 6.0)
			await _wait(1.6)
			_tell("a wagon at %s" % Carter.title(i, main.wilds), there and is_instance_valid(c._man))
			await _view(c.where(i) + s * 7.5 + f * 4.5 + Vector3.UP * 2.3, c.where(i) + f * 1.6 + Vector3.UP * 0.9, "stop_%d" % i, 50)
		Game.state.coins = 100
		_to(c.where(Town.KALTENTAL) + Vector3(3, 0, 0))
		await _until(func() -> bool: return c._at == Town.KALTENTAL, 6.0)
		main.menu.wagon()
		await _wait(0.6)
		await _shot("wagon_page")
		main.menu.close()
		var cost := Carter.price(c.far(0))
		Journey.fate = "none"
		await c.ride(0)
		await _wait(1.0)
		_tell("in Unterau for %d coins: %.1f m from the wagon" % [cost, p.global_position.distance_to(c.where(0))], Game.state.coins == 100 - cost and p.global_position.distance_to(c.where(0)) < 6.0 and p.control)
		await _shot("arrived")
		await c.ride(Carter.HOME)
		await _wait(1.0)
		_tell("and home: %.0f m from the door" % p.global_position.distance_to(Valley.HOME), p.global_position.distance_to(Valley.HOME) < 45.0)

	## What the house is good for, all of it built.
	func _house() -> void:
		var h := Valley.HOME
		Game.state.home = {}
		Game.state.coins = 700
		_to(h + Homestead.PLACE)
		await _wait(1.5)
		_tell("he can see to it: %s" % main.story._spot.get("words", ""), main.story._spot.get("words", "") == "See to the house")
		for id: String in Homestead.WORKS:
			Homestead.build(id)
		_tell("all of it built, %d coins left" % Game.state.coins, Game.state.coins == 700 - Homestead.WORKS.values().reduce(func(sum: int, q: Array) -> int: return sum + int(q[1]), 0))
		Homestead.slept()
		Homestead.slept()
		_tell("lying down again at once is no second night", is_equal_approx(Game.state.home.days, 1.0))
		Game.state.home["slept"] = Game.state.time - Homestead.WAKE
		Homestead.slept()
		_tell("two nights: %s" % Homestead.ready_(), Homestead.ready_() == {"bread": 4, "ham": 1, "bolt": 4, "tea": 2, "coins": 4})
		_tell("rested", Homestead.rested())
		await _wait(3.0)
		Game.add_goods("hare", 2)
		main.menu.home()
		await _wait(0.6)
		await _shot("home_page")
		main.menu.close()
		Homestead.take()
		_tell("taken: %d coins, %d bolts" % [Game.state.coins, Game.count("bolt")], Game.state.coins == 700 - Homestead.WORKS.values().reduce(func(sum: int, q: Array) -> int: return sum + int(q[1]), 0) + 4 and Homestead.ready_().is_empty())
		await _view(h + Vector3(-2.0, 2.1, -2.6), h + Vector3(-4.2, 0.7, -0.4), "home_west", 72)
		await _view(h + Vector3(3.9, 2.1, -1.2), h + Vector3(2.5, 0.3, -3.0), "home_east", 72)
		await _view(h + Vector3(-9.5, 2.4, -3.5), h + Vector3(-5.0, 0.8, 0.6), "home_bench", 50)
		await _view(h + Vector3(10.5, 2.6, -4.0), h + Vector3(5.6, 0.8, 0.6), "home_yard", 50)
		main.menu.journal(0)
		await _wait(1.0)
		await _shot("home_map")
		main.menu.close()

	## The axe on his back is no weapon.
	func _axe() -> void:
		await _until(func() -> bool: return p.state == "move", 20.0)
		var wrath := p.wrath
		p.stow(true)
		_tell("the axe goes onto his back", await _until(func() -> bool: return p.stowed, 10.0))
		for a: String in ["light", "heavy", "parry", "ability_1"]:
			p.press_key(a)
			await _wait(0.25)
			_tell("stowed: %s does nothing" % a, p.stowed and p.state == "move" and p.wrath <= wrath)
		await _shot("stowed_tip")
		p.stow(false)
		await _wait(0.8)
		p.press_key("light")
		await _wait(0.15)
		_tell("drawn: he strikes", p.state == "attack")
		await _wait(1.0)

	func _map() -> void:
		# An empty sheet, and what walking does to it
		Fog.read("")
		Fog._recalled = true
		var far: Array = main.valley.wide.plan.places[1]
		_tell("nothing is on the empty sheet", not Fog.seen(far[1], far[3]) and Waysides.signs().all(func(q: Array) -> bool: return q.size() < 6 or not Fog.seen(q[0], q[1])))
		var road: Array = main.valley.wide.plan.roads[2]
		_to(Vector3(road[30][0], 0, road[30][1]))
		await _until(func() -> bool: return Fog.share() > 0.0, 12.0)
		var one := Waysides.signs().size()
		_tell("where he stands is on the map, %.2f %% of all" % (Fog.share() * 100.0), Fog.seen(p.global_position.x, p.global_position.z) and not Fog.seen(p.global_position.x + 6000.0, p.global_position.z))
		var here := Vector2(p.global_position.x, p.global_position.z)
		_tell("no cloud is left that he stands under", range(Fog.clouds.size()).all(func(i: int) -> bool: return Fog.gone[i] == 1 or ((Fog.clouds[i] - here) / Fog.OVAL).length() >= 1.0))
		_tell("what was under it alone is all gone", range(Fog.clouds.size()).all(func(i: int) -> bool: return (Fog.gone[i] == 1) == Fog.seen(clampf(Fog.clouds[i].x, -15300, 15300), clampf(Fog.clouds[i].y, -15300, 15300))))
		var c := await _chart()
		c.zoom(0.45, c.size / 2.0)
		await _wait(0.3)
		await _shot("map_new")
		main.menu.close()
		for i in range(30, road.size() - 2, 8):
			_to(Vector3(road[i][0], 0, road[i][1]))
			await _wait(0.4)
		_tell("a walk along a road draws it: %d signs, then %d" % [one, Waysides.signs().size()], Waysides.signs().size() > one + 8)
		var kept := Fog.text()
		var share := Fog.share()
		Fog.read(kept)
		_tell("it survives a save, in %d letters" % kept.length(), is_equal_approx(Fog.share(), share))
		Fog.read("no such thing")
		_tell("a damaged one is an empty sheet", Fog.share() == 0.0)
		Fog.read(kept)
		# Every bell in the list and the last sign can be reached, by wheel and by key
		var rung: Array = Game.state.shrines.duplicate()
		Game.state.shrines = range(main.valley.land.shrines.size())
		c = await _chart()
		var sc: ScrollContainer = main.menu.find_children("*", "ScrollContainer", true, false).filter(func(q: Node) -> bool: return not q.is_queued_for_deletion())[-1]
		var tall := sc.get_v_scroll_bar().max_value
		_tell("the panel stays on the screen: down to %d of %d" % [sc.get_global_rect().end.y, main.menu.get_viewport().get_visible_rect().size.y], sc.get_global_rect().end.y < main.menu.get_viewport().get_visible_rect().size.y)
		var at := sc.get_global_transform_with_canvas() * (sc.size / 2.0)
		for i in 60:
			var e := InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_WHEEL_DOWN
			e.pressed = true
			e.position = main.menu.get_viewport().get_final_transform() * at
			e.global_position = e.position
			Input.parse_input_event(e)
			await get_tree().process_frame
		_tell("the wheel brings it to its end: %d of %d" % [sc.scroll_vertical + sc.size.y, tall], sc.scroll_vertical + sc.size.y > tall - 2.0)
		await _shot("map_scrolled")
		Game.state.shrines = rung
		main.menu.close()
		# His own mark
		c = await _chart()
		c.zoom(0.5, c.size / 2.0)
		_click(c, c.size * Vector2(0.62, 0.36), MOUSE_BUTTON_RIGHT)
		_click(c, c.size * Vector2(0.30, 0.55), MOUSE_BUTTON_RIGHT)
		_tell("two marks", Game.state.marks.size() == 2)
		_click(c, c.size * Vector2(0.30, 0.55), MOUSE_BUTTON_RIGHT)
		_tell("one taken away again", Game.state.marks.size() == 1)
		Game.state.track = "mark"
		main.menu.close()
		await _wait(0.6)
		_tell("the compass follows it: %s" % [main.hud.aim], main.hud.aim[2] == "flag" and main.hud.lead != Vector3.INF)
		c = await _chart()
		c.zoom(0.5, c.size / 2.0)
		await _wait(0.3)
		await _shot("map_mark")
		main.menu.close()
		await _wait(0.5)
		await _shot("compass_mark")
		# A long way is told in stretches
		Game.state.track = ""
		_to(Vector3(road[4][0], 0, road[4][1]))
		main.hud.objective("Go to Karfels", main.valley.terrain.ground(Vector3(2687, 0, -4650)))
		await _wait(0.8)
		var ends := []
		var all := []
		for i in 30:
			var l := main.hud.lead
			ends.append(p.global_position.distance_to(l))
			all.append(main.hud._rest)
			if i == 0:
				await _shot("compass_way")
			_to(l)
			await _wait(0.7)
			if l.distance_to(main.hud.goal) < 5.0:
				break
		var falls := range(1, all.size()).all(func(i: int) -> bool: return all[i] < all[i - 1])
		_tell("Karfels comes nearer in %d stretches of %d m at most, the rest always less: %s" % [ends.size(), int(ends.max()), falls], ends.size() > 6 and ends.max() < 620.0 and falls and p.global_position.distance_to(main.hud.goal) < 40.0)
		# Nothing of what is still to come
		Game.state.skills = ["b1"]
		Game.state.points = 1
		for t in 3:
			main.menu._tree = t
			main.menu._entry.erase("skills")
			main.menu.journal(1)
			await _wait(0.5)
			var told := []
			for b: Button in main.menu.find_children("*", "Button", true, false):
				if b.is_visible_in_tree():
					b.grab_focus()
					await get_tree().process_frame
					for id: String in Rules.SKILLS:
						if not Game.has(id) and not Rules.can_learn(id) and _words(main.menu).contains(Rules.SKILLS[id][2]):
							told.append(id)
			_tell("tree %d gives nothing away: %s" % [t, told], told.is_empty())
		main.menu._tree = 0
		main.menu._entry["skills"] = "b3"
		main.menu.journal(1)
		await _wait(0.5)
		await _shot("skills_hidden")
		main.menu.close()
		# The book
		Game.state.tasks["mill"] = 0
		Game.state.known.append("lead_rosa")
		main.menu._entry["quests"] = "t_mill"
		main.menu.journal(2)
		await _wait(0.5)
		await _shot("book_follow")
		var b := _button("Let the compass follow this")
		_tell("a task can be followed", b != null)
		if b:
			await _point(b)
			_tell("and is", Game.state.track == "task:mill")
		await _shot("book_followed")
		main.menu.close()
		await _wait(0.6)
		_tell("the compass leads to the mill", main.hud.aim[2] == "quests" and main.hud._follow.get_child_count() == 1)
		await _shot("compass_task")
		Game.state.track = "talk:rosa"
		await _wait(0.6)
		_tell("or to somebody he has heard of: %s" % main.hud.aim[1], main.hud.aim[2] == "subtitles")
		main.menu._entry["quests"] = "l_rosa"
		main.menu.journal(2)
		await _wait(0.5)
		b = _button("Follow nothing")
		_tell("whatever is followed can be let go", b != null)
		if b:
			await _point(b)
		await _shot("book_nothing")
		main.menu.close()
		await _wait(0.6)
		_tell("then nothing is followed: no goal, no task, no words", Game.state.track == "none" and main.hud.lead == Vector3.INF and main.hud._follow.get_child_count() == 0 and not main.hud._objective.visible)
		await _shot("compass_nothing")
		main.story.chasing = true
		_tell("but a chase still shows the way", Track.aim(main.story)[0] == main.hud.goal)
		main.story.chasing = false
		Game.state.track = ""
		await _wait(0.6)
		_tell("and the story comes back when he wants it", main.hud._objective.visible)

	func _land() -> void:
		var ways: Waysides = main.wilds.ways
		var list := Country.all()
		_tell("%d things in the country" % list.size(), list.size() > 800)
		var off := 0
		for q: Array in list:
			if main.valley.wide.near_place(q[0], q[1]):
				off += 1
		_tell("%d of them inside a village" % off, off == 0)
		for kind: String in Country.KINDS:
			if args.has("kind") and args.kind != kind:
				continue
			var i := range(list.size()).filter(func(k: int) -> bool: return list[k][2] == kind)[2] as int
			var q: Array = list[i]
			var f := Vector3(sin(q[3]), 0, cos(q[3]))
			var at := ways.at(q[0], q[1])
			_to(at + f * (100.0 if kind == "robbers" else 70.0))
			await _until(func() -> bool: return ways._up.has("land%d" % i), 4.0)
			await _wait(1.4)
			var side := f.rotated(Vector3.UP, 0.7)
			var up: bool = ways._up.has("land%d" % i)
			if up and args.has("shots"):
				_to(at + f * 14.0)
				await _wait(0.6)
				var back := 9.0 if kind in ["robbers", "cart"] else (4.6 if kind in ["lantern", "sign", "feeder", "view", "logs", "well"] else 3.0)
				await _view(ways.at(at.x + side.x * back, at.z + side.z * back) + Vector3.UP * (1.7 if back > 4.0 else 1.3), at + Vector3.UP * (1.1 if back > 4.0 else 0.3), "land_" + kind, 52)
			if not up:
				_tell("%s stands" % kind, false)
				continue
			if kind == "robbers":
				_to(at + f * 40.0)
				var there := await _until(func() -> bool: return ways.wilds._live.has("gang%d" % i), 6.0)
				_tell("%d robbers" % ways.wilds._live.get("gang%d" % i, []).size(), there)
				await _wait(0.8)
				await _view(ways.at(at.x + side.x * 10.0, at.z + side.z * 10.0) + Vector3.UP * 2.0, at + Vector3.UP * 0.8, "land_robbers2", 52)
				for g: Variant in ways.wilds._live.get("gang%d" % i, []):
					g._die(null)
				await _until(func() -> bool: return ways.found("gone%d" % i), 8.0)
			var words: String = Country.KINDS[kind][2]
			var mine: Array = ways._up["land%d" % i].spots
			var there: Vector3 = mine[0].at.global_position if mine[0].at is Node3D else mine[0].at
			_to(there + (f * 0.9 if kind != "well" else f * 0.3))
			var offered := await _until(func() -> bool: return main.story._spot.get("words", "") == words, 5.0)
			var before := [Game.state.xp + Game.state.level * 1000, Game.state.known.size(), Fog.share()]
			if offered:
				main.story.use_spot()
			await _wait(5.0 if kind in ["logs", "cart"] else 2.6)
			var good: bool = Game.state.xp + Game.state.level * 1000 > before[0] if kind != "sign" else Game.state.known.size() > before[1]
			_tell("%s: offered %s, done %s" % [kind, offered, good], offered and good and (kind == "sign" or ways.found("land%d" % i)))
			await _view(ways.at(at.x + side.x * 4.6, at.z + side.z * 4.6) + Vector3.UP * 1.7, at + Vector3.UP * 0.8, "land_%s_done" % kind, 52)
			if kind == "view":
				_tell("a height shows %.2f %% more" % ((Fog.share() - before[2]) * 100.0), Fog.share() > before[2] + 0.004)


## The clerk's sheets: --mission=6 --sheets [--draw] [--shots=dir/]. They turn up in chests, and between the stones lies what they promise.
## --draw takes the pictures that tools/make_sheets.py turns into drawings.
class Drawn extends Towns:
	func _ready() -> void:
		add_child(lens)
		await _wait(2.0)
		p = main.player
		p.control = true
		p.immortal = true
		main.wilds._patrol = 1e9
		main.wilds._cry = 1e9
		p.quarry._next = 1e9
		Game.state.hour = 11.0
		main.story.air.set_mood("day", 0.1)
		var ways: Waysides = main.wilds.ways
		ways._next = 1e9
		var ground := main.valley.terrain
		if args.has("draw"):
			var marks := {}
			for i in Sheets.ALL.size():
				Game.state.finds.append("sheet%d" % i)
				var v := Sheets.view(i)
				var from: Vector3 = ground.ground(v[0]) + Vector3.UP * v[0].y
				var to: Vector3 = ground.ground(v[1]) + Vector3.UP * v[1].y
				_to(ground.ground(v[0]) - (to - from).normalized() * 3.0)
				p.visible = false
				await _wait(4.0)
				var q := Sheets.where(i)
				lens.fov = 52
				await _view("raw_%d" % i, from, to, 52)
				lens.fov = 52
				lens.look_at_from_position(from, to)
				lens.make_current()
				await _wait(0.1)
				marks[i] = [lens.unproject_position(ground.ground(Vector3(q.x, 0, q.y))).x / get_viewport().get_visible_rect().size.x, lens.unproject_position(ground.ground(Vector3(q.x, 0, q.y))).y / get_viewport().get_visible_rect().size.y]
				p.visible = true
			var f := FileAccess.open(String(args.shots) + "marks.json", FileAccess.WRITE)
			f.store_string(JSON.stringify(marks))
			f.close()
			Game.leave()
			return
		var room := []
		for i in Sheets.ALL.size():
			var q := Sheets.where(i)
			var s: Array = Waysides.steads()[Sheets.ALL[i][0]]
			for t: Array in s[6]:
				if Vector2(t[1] - q.x, t[2] - q.y).length() < 1.5:
					room.append("%d: %s" % [i, t[0]])
		_tell("every place to dig is free: %s" % [room], room.is_empty())
		for k in Sheets.AFTER[-1]:
			Sheets.search(ways)
		await _until(func() -> bool: return not main.story._barking, 15.0)
		_tell("%d chests hold all sheets" % Sheets.AFTER[-1], range(Sheets.ALL.size()).all(Sheets.have))
		for i in Sheets.ALL.size():
			_to(ground.ground(Vector3(Sheets.where(i).x + 1.0, 0, Sheets.where(i).y)))
			await _wait(2.2)
			var words: String = main.story._spot.get("words", "")
			if i > 0 and i < Sheets.ALL.size() - 1:
				_tell("sheet %d: %s, %d stones" % [i + 1, words, ways._up["dig%d" % i].root.get_child_count()], words.begins_with("Dig"))
				Game.state.finds.append("dug%d" % i)
				continue
			var coins: int = Game.state.coins
			var points: int = Game.state.points
			if args.has("shots"):
				await _shot("dig_before_%d" % i)
			main.story.use_spot()
			await _wait(1.4)
			await _shot("digging_%d" % i)
			var got := await _until(func() -> bool: return Game.state.coins > coins, 6.0)
			await _wait(0.6)
			await _shot("dug_%d" % i)
			_tell("sheet %d dug up: %d coins, %d points" % [i + 1, Game.state.coins - coins, Game.state.points - points], got and Sheets.dug(i) and p.control and (i == 0 or Game.state.points > points))
		Game.state.finds.erase("dug3")
		main.menu._entry["quests"] = "sheet3"
		main.menu.journal(Menu.TABS.find("Quests"))
		await _wait(0.6)
		await _shot("sheet_page")
		_tell("the drawing is in the book", not main.menu._root.find_children("*", "TextureRect", true, false).is_empty())
		main.menu.close()
		Game.leave()


## Bare hands: --mission=6 --bout [--at=1] [--shots=dir/]. A ring is free and flat, a fighter who thinks wins, one who only covers loses, the count, and everything put back.
## The six who are wanted: found, beaten, heard, and handed over or let go: --wanted [--at=0]
class Outlaws extends Towns:
	func _ready() -> void:
		add_child(lens)
		await _wait(4.0)
		p = main.player
		p.control = true
		p.immortal = true
		main.wilds._patrol = 1e9
		main.wilds._cry = 1e9
		main.wilds.ways._next = 1e9
		p.quarry._next = 1e9
		Game.state.hour = 11.0
		var folk: Folk = main.wilds.folk
		var story := main.story
		for i: int in range(Wanted.ALL.size()) if not args.has("at") else [int(args.at)]:
			var w: Dictionary = Wanted.ALL[i]
			var q := Wanted.at_board(folk, w.board)
			_tell("%s hangs at %s" % [w.name, ascii(folk.places()[w.board][0])], not q.is_empty())
			if q.is_empty():
				continue
			Jobs.take(folk, q)
			var kept: Dictionary = JSON.parse_string(JSON.stringify({"job": Game.state.job, "step": 0}))
			_tell("kept in a save", Jobs.sound(kept.job, kept.step).get("wanted", -1) == i)
			var there := folk.place(q.steps[0].at)
			_to(there + Vector3(40, 0, 0))
			if not await _until(func() -> bool: return main.wilds._live.has("task_job"), 15.0):
				_tell("they are there", false)
				continue
			var gang: Array = main.wilds._live["task_job"].duplicate()
			var f: Foe = gang[0]
			await _wait(1.0)
			_to(f.global_position + Vector3(5, 0, 2))
			await _until(func() -> bool: return f.awake, 6.0)
			await _wait(1.2)
			p.visible = false
			await _view("wanted_%d" % i, f.global_position + f.forward() * 3.0 + Vector3.UP * 1.6, f.global_position + Vector3.UP * 1.0, 50)
			p.visible = true
			for o: Foe in gang.slice(1):
				o._die(p)
			f.take(p, 5000.0, 0.0, {})
			_tell("beaten, and on his knees: %s" % f.state, f.state == "held" and Folk.step_of("job") == 0)
			_to(f.global_position + f.forward() * 2.0)
			p.facing = f.facing + PI
			_tell("waits for a word", await _until(func() -> bool: return story.offer.get("a") == f, 12.0))
			await _wait(1.2)
			await _shot("wanted_word_%d" % i)
			p.visible = false
			await _view("wanted_knees_%d" % i, f.global_position + f.forward() * 2.6 + Vector3.UP * 1.3, f.global_position + Vector3.UP * 0.7, 50)
			p.visible = true
			var free := i % 2 == 1
			var key := "ability_%d" % (2 if free else 1)
			Input.action_press("heavy")
			await _wait(0.4)
			Input.action_press(key)
			await _wait(0.15)
			Input.action_release(key)
			Input.action_release("heavy")
			_tell("the work goes on", await _until(func() -> bool: return Folk.step_of("job") == 1, 6.0))
			var from := f.global_position
			await _wait(3.0)
			if free:
				# With the camp behind him, from every side: he goes, and round what stands there
				var went := f.global_position.distance_to(from)
				var far := []
				for k in 12:
					var way := Vector3.RIGHT.rotated(Vector3.UP, k * TAU / 12.0)
					var at := main.valley.terrain.ground(there + way * 3.4)
					if not Paths.open(at):
						continue
					f.global_position = at
					f.velocity = Vector3.ZERO
					_to(there + way * 6.0)
					var trace := []
					for n in 12:
						await _wait(0.4)
						trace.append((f.global_position - at).snapped(Vector3.ONE * 0.1))
						if n == 5 and f.global_position.distance_to(at) > 3.0:
							break
					if trace.size() > 6:
						print("WALK from side %d: %s" % [k, trace])
					far.append(snappedf(f.global_position.distance_to(at), 0.1))
				_tell("round what stands behind him, from every side: %s m" % [far], far.size() > 3 and far.min() > 3.0)
				f.global_position = from + Vector3(went, 0, 0)
			_tell("%s: %.1f m" % ["let go" if free else "still there", f.global_position.distance_to(from)], (f.global_position.distance_to(from) > 2.5) == free and Waysides.found("freed%d" % i) == free)
			var coins: int = Game.state.coins
			var pay: int = Game.state.job.pay
			Jobs.hand_in(folk)
			_tell("paid %d" % pay, Game.state.coins >= coins + pay and pay == (w.price / 4 if free else w.price) and Wanted.at_board(folk, w.board).is_empty())
		get_tree().quit()


## What he does with his hands, each with its own movement: a vein, a chest, a bell, a fire.
class Works extends Towns:
	func _ready() -> void:
		add_child(lens)
		await _wait(4.0)
		p = main.player
		p.control = true
		p.immortal = true
		main.wilds._patrol = 1e9
		main.wilds._cry = 1e9
		p.quarry._next = 1e9
		Game.state.hour = 11.0
		for i in main.valley.land.camps.size():
			Game.state.camps.append(i)
		var seam: Array = Waysides.SEAMS[5]
		await _one("vein", "Break out", Vector3(seam[0], 0, seam[1]), Vector3(1.4, 0, 0), 5)
		_tell("the silver is his", 1005 in Game.state.chests)
		var left: Vector3 = main.valley.terrain.ground(Vector3(seam[0], 0, seam[1]))
		await _view("vein_after", left + Vector3(1.2, 1.3, 1.6), left, 45)
		var w: Array = Waysides.WAGONS[0]
		var side := Vector3(cos(w[2]), 0, -sin(w[2]))
		await _one("chest", "Look through", Vector3(w[0], 0, w[1]) + side * 2.6, side * 1.15, 4)
		var b: Array = main.valley.land.shrines[0]
		await _one("bell", "Rest at the bell", Vector3(b[1], 0, b[3]), Vector3(0, 0, 2.6), 4)
		for i in Waysides.steads().size():
			var s: Array = Waysides.steads()[i]
			if s[5] == "fire":
				p.hp = 20.0
				var at := Vector3(s[8][0], 0, s[8][1])
				await _one("warm", "Warm yourself", at, (at - Vector3(s[1], 0, s[3])).normalized() * 0.1, 4)
				var way := Vector3(s[1], 0, s[3]) - p.global_position
				_tell("facing the fire", absf(angle_difference(p.facing, atan2(way.x, way.z))) < 0.2)
				break
		print("DUEL done")
		get_tree().quit()

	func _one(name_: String, words: String, at: Vector3, off: Vector3, n: int) -> void:
		_to(at + off)
		p.facing = atan2(-off.x, -off.z)
		p.yaw = p.facing + PI
		var there: bool = await _until(func() -> bool: return String(main.story._spot.get("words", "")).begins_with(words), 8.0)
		_tell("%s: %s" % [name_, main.story._spot.get("words", "nothing")], there)
		if not there:
			return
		await _wait(1.0)
		var g: Vector3 = main.valley.terrain.ground(at + off * 0.5)
		var out := off.normalized().cross(Vector3.UP)
		main.hud.offset = Vector2(9999, 0)
		lens.fov = 48
		lens.look_at_from_position(g + out * (-3.0 if name_ == "warm" else 3.4) + Vector3.UP * 1.5 + off.normalized() * 0.5, g + Vector3.UP * 0.9)
		lens.make_current()
		main.story.use_spot()
		var moves := {}
		for k in n:
			for q in 24:
				await get_tree().physics_frame
				moves[p.person.current] = true
			await _shot("%s_%d" % [name_, k])
		main.hud.offset = Vector2.ZERO
		p.cam.make_current()
		_tell("%s with %s" % [name_, moves.keys()], await _until(func() -> bool: return p.state == "move" and p.control, 6.0))


## Herbs gathered in the snow, and the house smoked with them on one of the twelve nights, on his own feet.
class Smoking extends Towns:
	func _ready() -> void:
		add_child(lens)
		await _wait(4.0)
		p = main.player
		p.control = true
		p.immortal = true
		main.wilds._patrol = 1e9
		main.wilds._cry = 1e9
		p.quarry._next = 1e9
		Game.state.hour = 11.0
		var story := main.story
		for i: int in ([0, 1, 2, 3] if args.has("home") else [0, 1, 2, 3, 28, 29, 30, 31]):
			var h: Array = Herbs.all()[i]
			var kind: Array = Herbs.KINDS[int(h[2])]
			var at: Vector3 = main.valley.terrain.ground(Vector3(h[0], 0, h[1]))
			_to(at + Vector3(1.0, 0, 0.9))
			var had := Game.count(kind[0])
			var there: bool = await _until(func() -> bool: return story._spot.get("words", "") == kind[1], 9.0)
			await _wait(1.0)
			p.visible = false
			await _view("herb_%d" % i, at + Vector3(0.75, 0.75, 0.95), at + Vector3.UP * (0.35 if h[2] < 2 else 0.18), 58)
			p.visible = true
			story.use_spot()
			await _wait(1.6)
			_tell("%s at %.0f %.0f" % [kind[0], h[0], h[1]], there and Game.count(kind[0]) == had + 2 and Waysides.found("herb%d" % i))
		_tell("a woman buys them", Rules.fetches("xrose") > 0 and "herb" in Rules.SHOPS.hanne.takes)
		var had_resin := Game.count("resin")
		var home := Valley.HOME
		p.global_position = home + Vector3(1.6, 0.1, 0.4)
		_tell("not by day", await _until(func() -> bool: return story._spot.get("words", "") in ["Look at the smoking pan", "Lie down by the stove"], 5.0) and Nights.now() < 0)
		Game.state.hour = 22.0
		p.global_position = home + Smudge.PAN + Vector3(-0.1, 0.1, -0.7)
		_tell("the pan waits", await _until(func() -> bool: return story._spot.get("words", "") == "Put the herbs on the coals", 6.0))
		if story._spot.get("words", "") != "Put the herbs on the coals":
			print("DUEL offered ", story._spot.get("words", "nothing"), " night ", Nights.now(), " smoked ", Smudge.smoked(), " missing ", Smudge.missing(), " offer ", story.offer, " busy ", story.busy, " spots ", story.spots.filter(func(q: Dictionary) -> bool: return "pan" in q.words or "coals" in q.words).map(func(q: Dictionary) -> Array: return [q.words, q.at, q.on.call()]), p.global_position)
		p.visible = false
		await _view("smudge_rest", home + Smudge.PAN + Vector3(-0.9, 0.9, -1.0), home + Smudge.PAN, 50)
		p.visible = true
		story.use_spot()
		var s: Smudge = main.valley._rooms_near.get_children().filter(func(n: Node) -> bool: return n is Smudge)[0]
		_tell("it burns in his hand", await _until(func() -> bool: return s._lit and p.state == "move", 4.0) and p.bears)
		for i: int in [2, 3, 1, 0]:
			await _go(home + Smudge.PLACES[i][0])
			var ok: bool = await _until(func() -> bool: return story._spot.get("words", "") == Smudge.PLACES[i][2], 3.0)
			if i == 1:
				var f := p.global_position
				await _view("smudge_carry", home + Vector3(-0.2, 1.5, -0.3), f + Vector3.UP * 1.15, 55)
			story.use_spot()
			await _wait(1.3)
			var side := p.forward().cross(Vector3.UP)
			await _view("smudge_%d" % i, p.global_position - p.forward() * 0.6 + side * (1.6 if i in [1, 2] else -1.6) + Vector3.UP * 1.6, p.global_position + p.forward() * 0.6 + Vector3.UP * 1.0, 65)
			_tell(Smudge.PLACES[i][2], ok and await _until(func() -> bool: return s._done[i] and p.state == "move", 4.0))
		await _go(home + Smudge.PAN + Vector3(-0.1, 0, -0.75))
		_tell("back to the stove", await _until(func() -> bool: return story._spot.get("words", "") == "Set the pan down", 4.0))
		story.use_spot()
		_tell("smoked, and it does him good", await _until(func() -> bool: return Smudge.nights() == 1, 4.0) and Smudge.smoked() and Game.boon("guard") >= 0.06 and Game.count("resin") == had_resin - 1 and not p.bears)
		await _wait(1.5)
		main.menu.journal(2)
		await _wait(0.6)
		await _point(_button("The smoking nights"))
		await _wait(0.4)
		await _shot("smudge_book")
		main.menu.close() if main.menu.has_method("close") else null
		print("DUEL done")
		get_tree().quit()

	## On his own feet, by the key.
	func _go(goal: Vector3) -> void:
		var till := Time.get_ticks_msec() + 9000
		Input.action_press("forward")
		while Vector2(goal.x - p.global_position.x, goal.z - p.global_position.z).length() > 0.45 and Time.get_ticks_msec() < till:
			p.yaw = atan2(-(goal.x - p.global_position.x), -(goal.z - p.global_position.z))
			await get_tree().physics_frame
		Input.action_release("forward")
		await _wait(0.2)


## Meat and fish over a fire by the road: taken off too soon, at the right moment and too late.
class Roasting extends Towns:
	func _ready() -> void:
		add_child(lens)
		await _wait(4.0)
		p = main.player
		p.control = true
		p.immortal = true
		main.wilds._patrol = 1e9
		main.wilds._cry = 1e9
		p.quarry._next = 1e9
		Game.state.hour = 15.0
		var s: Array = Waysides.steads().filter(func(q: Array) -> bool: return q[5] == "fire")[0]
		var f := Vector3(s[1], 0, s[3])
		_to(f + Vector3(sin(s[7] + 2.4), 0, cos(s[7] + 2.4)) * 1.75)
		p.hp = p.max_hp
		await _wait(2.0)
		_tell("nothing to roast, nothing offered", not String(main.story._spot.get("words", "")).begins_with("Roast"))
		for q: Array in [["venison", 0.35, "raw"], ["venison", 0.90, "brown"], ["char", 0.90, "fish"], ["hare", 9.0, "burnt"]]:
			Game.state.goods = {q[0]: 1}
			var there: bool = await _until(func() -> bool: return String(main.story._spot.get("words", "")).begins_with("Roast"), 6.0)
			main.story.use_spot()
			await _wait(0.3)
			var r: Array = p.get_parent().get_children().filter(func(n: Node) -> bool: return n is Roast)
			if not there or r.is_empty():
				_tell("%s: a stick over the fire" % q[2], false)
				continue
			var stick: Roast = r[0]
			var near := 9.0
			var shots := [0.2, 0.55, 0.85, 1.2] if q[2] == "burnt" or q[2] == "brown" else [q[1] * 0.9]
			var made: String = Rules.GOODS[q[0]].cooks
			while is_instance_valid(stick) and stick.done < q[1]:
				await get_tree().process_frame
				if not is_instance_valid(stick):
					break
				near = minf(near, stick._turn.global_position.distance_to(main.valley.terrain.ground(f) + Vector3.UP * 0.62))
				if not shots.is_empty() and stick.done > shots[0]:
					var name_ := "roast_%s_%d" % [q[2], int(shots.pop_front() * 100)]
					await _shot(name_)
					var at := stick._turn.global_position
					var side := p.forward().cross(Vector3.UP)
					await _view(name_ + "_near", at - side * 0.7 - p.forward() * 0.55 + Vector3.UP * 0.3, at, 40)
			for down: bool in [true, false]:
				var e := InputEventAction.new()
				e.action = "interact"
				e.pressed = down
				Input.parse_input_event(e)
				await _wait(0.1)
			await _wait(0.5)
			var want: Array = {"raw": [1, 0], "brown": [0, 2], "fish": [0, 2], "burnt": [0, 0]}[q[2]]
			_tell("%s: %d left, %d made, %.2f m from the flames" % [q[2], Game.count(q[0]), Game.count(made), near], [Game.count(q[0]), Game.count(made)] == want and near < 0.8 and p.control and p.state == "move" and not p.bears)
		print("DUEL done")
		get_tree().quit()


## A hind, a fox and a wolf lose their hides under the knife, a hare is taken whole.
class Flaying extends Chase:
	func _ready() -> void:
		add_child(lens)
		await _wait(4.0)
		p = main.player
		p.control = true
		p.immortal = true
		main.wilds._patrol = 1e9
		main.wilds._cry = 1e9
		Game.state.hour = 13.0
		var c := Vector3(112, 0, -444)
		for q: Array in [["hind", 1.0], ["hind", -1.0], ["fox", 1.0], ["wolf", 1.0], ["hare", 1.0]]:
			p.global_position = main.valley.terrain.ground(c) + Vector3.UP * 0.2
			p.facing = 0.0
			Game.state.goods = {}
			await _wait(0.5)
			var b := _herd([q[0]], 3.0)
			p.quarry.struck(b.heart() + Vector3.UP * 2.0, b.heart() - Vector3.UP * 0.2, 9999.0)
			await _wait(1.6)
			var t := b.trunk()
			var out := ((t - b.global_position) * Vector3(1, 0, 1)).normalized() * float(q[1])
			p.global_position = main.valley.terrain.ground(t + out * 1.0) + Vector3.UP * 0.1
			var there: bool = await _until(func() -> bool: return main.story._spot.get("words", "") == b.data.words, 5.0)
			var name_ := "flay_%s%d" % [q[0], int(q[1])]
			main.story.use_spot()
			if q[0] == "hare":
				_tell("hare: taken whole", there and await _until(func() -> bool: return Game.count("hare") == 1 and not is_instance_valid(b), 3.0))
				continue
			var near := 9.0
			var seen := 0
			var till := Time.get_ticks_msec() + 7000
			while not b.skinned and Time.get_ticks_msec() < till:
				await get_tree().process_frame
				if b.flayed > 0.1:
					near = minf(near, p.person.bone_position("hand_r").distance_to(t))
				if b.flayed > [0.4, 0.8, 9.0][seen]:
					seen += 1
					var f := p.global_position
					await _view(t + (f - t).rotated(Vector3.UP, 1.25).normalized() * (1.5 + b.data.tall) + Vector3.UP * 1.1, t.lerp(f, 0.4) + Vector3.UP * 0.3, name_ + "_%d" % seen, 52)
			await _wait(1.0)
			# The first of a kind has a short scene of its own
			await _until(func() -> bool: return not main.story.moments._on and not main.story.moments.acting, 6.0)
			_tell("%s: hide off, his hand %.2f m from the body" % [q[0], near], there and b.skinned and absf(b.global_basis.y.y) < 0.5 and Game.state.goods.size() > 0 and near < 0.75 and p.state == "move" and p.control and is_instance_valid(p.weapon) and p.weapon.visible)
			await _view(t + Vector3(1.5, 1.5, 1.5), t, name_ + "_end", 48)
			_tell("%s: once only" % q[0], main.story._spot.get("words", "") != b.data.words)
		print("DUEL done")
		get_tree().quit()


## The tree for the house: cut, dragged home, set up and hung with eight things: --yule
class Tannenbaum extends Towns:
	func _ready() -> void:
		add_child(lens)
		await _wait(4.0)
		p = main.player
		p.control = true
		p.immortal = true
		main.wilds._patrol = 1e9
		main.wilds._cry = 1e9
		p.quarry._next = 1e9
		Game.state.hour = 11.0
		var story := main.story
		var there := Vector3(Yule.FIR.x, 0, Yule.FIR.y)
		_to(there + Vector3(-1.5, 0, 0.6))
		_tell("the fir can be cut", await _until(func() -> bool: return story._spot.get("words", "") == "Cut the young fir", 10.0))
		var g: Vector3 = main.valley.terrain.ground(there)
		p.visible = false
		await _view("yule_wood", g + Vector3(-3.4, 1.7, 2.6), g + Vector3.UP * 1.0, 60)
		p.visible = true
		if args.has("swing"):
			p.enter("cast")
			p.person.play("fell", 0.05, 1.0)
			for i in 64:
				await get_tree().physics_frame
				p.t = 0.0
				var tip: Vector3 = p.weapon.global_transform * Vector3(0, p.weapon.get_meta("top", 0.45), 0.0) - p.global_position
				print("SWING %.2f ahead %.2f side %.2f high %.2f" % [p.person.player.current_animation_position, tip.dot(p.forward()), tip.dot(p.forward().cross(Vector3.UP)), tip.y])
			get_tree().quit()
			return
		story.use_spot()
		var y: Yule = main.valley._rooms_near.get_children().filter(func(n: Node) -> bool: return n is Yule)[0]
		var side_on := g + (p.global_position - g).normalized().cross(Vector3.UP) * 2.7 - (g - p.global_position).normalized() * 0.5
		if args.has("shots"):
			main.hud.offset = Vector2(9999, 0)
			lens.fov = 52
			lens.look_at_from_position(side_on + Vector3.UP * 1.2, g - (g - p.global_position).normalized() * 0.4 + Vector3.UP * 0.75)
			lens.make_current()
			for k in 9:
				if k < 5:
					var marks := y.get_child_count()
					await _until(func() -> bool: return y.get_child_count() > marks, 3.0)
					await _wait(0.10)
				else:
					await _wait(0.42)
				await _shot("yule_chop_%d" % k)
				if k == 2:
					lens.fov = 20
				elif k == 3:
					lens.fov = 52
			main.hud.offset = Vector2.ZERO
			p.cam.make_current()
		_tell("felled", await _until(func() -> bool: return y._drags, 9.0) and p.control)
		var here := p.global_position
		p.global_position = here + (here - g).normalized() * 18.0
		await _wait(0.3)
		_tell("too far off, he lets go and it stays lying", not y._drags and y._lies and not p.hauls)
		p.global_position = here
		await _wait(0.5)
		story.use_spot()
		await _wait(0.3)
		_tell("takes up the rope again", y._drags and p.hauls)
		var door := Valley.HOME + Vector3(0, 0.1, -5.0)
		for goal: Vector3 in [door, Valley.HOME + Vector3(0, 0.1, -1.2), Valley.HOME + Vector3(0.7, 0.1, 1.3), Valley.HOME + Vector3(3.0, 0.1, 1.55)]:
			var from := p.global_position
			var seen := {}
			var shown := false
			var till := Time.get_ticks_msec() + 45000
			Input.action_press("forward")
			while Vector2(goal.x - p.global_position.x, goal.z - p.global_position.z).length() > 0.7 and Time.get_ticks_msec() < till:
				p.yaw = atan2(-(goal.x - p.global_position.x), -(goal.z - p.global_position.z))
				await get_tree().physics_frame
				seen[p.person.current] = seen.get(p.person.current, 0) + 1
				if goal == door and not shown and p.global_position.distance_to(from) > 12.0:
					shown = true
					var side := p.forward().cross(Vector3.UP)
					for k in 4:
						var at := p.global_position - p.forward() * 1.0
						await _view("yule_drag_%d" % k, at + side * (3.0 if k % 2 == 0 else -3.0) + Vector3.UP * 1.3, at + Vector3.UP * 0.7, 55)
			Input.action_release("forward")
			_tell("walked %.0f m on his own feet: %s" % [p.global_position.distance_to(from), seen], seen.get("walk_f", 0) > 0.8 * seen.values().reduce(func(x: int, z: int) -> int: return x + z))
		_tell("home, and still in his hand", y._drags)
		_tell("there is a corner for it", await _until(func() -> bool: return story._spot.get("words", "") == "Set the tree up", 5.0))
		story.use_spot()
		_tell("it stands", await _until(func() -> bool: return Waysides.found("fir"), 3.0))
		var c := Valley.HOME + Yule.CORNER
		await _wait(1.5)
		p.visible = false
		await _view("yule_bare", c + Vector3(-2.6, 1.55, -2.2), c + Vector3.UP * 1.15, 62)
		p.visible = true
		Game.state.coins = 500
		for id: String in Yule.TRIMS:
			_tell("%s from %s" % [id, Yule.seller(id)], Yule.seller(id) != "" and Game.buy(id) and not Game.buy(id))
		_tell("something to hang", await _until(func() -> bool: return story._spot.get("words", "") == "Hang what you have brought", 5.0))
		var points: int = Game.state.points
		story.use_spot()
		await _wait(1.5)
		_tell("all eight hang, and a point for it", Yule.count() == 8 and Game.state.points == points + 1 and not Game.buy("beads"))
		p.visible = false
		await _view("yule_full", c + Vector3(-2.6, 1.55, -2.2), c + Vector3.UP * 1.15, 62)
		await _view("yule_near", c + Vector3(-1.0, 1.5, -0.95), c + Vector3.UP * 1.35, 55)
		await _view("yule_floor", c + Vector3(-1.6, 1.5, -1.2), c + Vector3(-0.75, 0.1, 0.0), 50)
		await _view("yule_top", c + Vector3(-1.1, 1.9, -1.0), c + Vector3.UP * 2.25, 45)
		p.visible = true
		main.menu.journal(2)
		await _wait(0.6)
		await _point(_button("A tree for the house"))
		await _wait(0.4)
		await _shot("yule_book")
		get_tree().quit()


## Everything he has done, on the walls of his house: --deeds
class Walls extends Towns:
	func _ready() -> void:
		add_child(lens)
		await _wait(4.0)
		p = main.player
		p.control = true
		p.immortal = true
		main.wilds._patrol = 1e9
		p.quarry._next = 1e9
		var h := Valley.HOME
		_tell("nothing hangs there at the start", Deeds.done().is_empty())
		Game.state.finds.append_array(["trail0", "trail1", "trail2", "trail3"])
		for q: Array in [["butts", Waysides.BUTTS], ["bout", Waysides.BOUTS], ["rink", Waysides.RINKS], ["ride", Waysides.RIDES], ["run", Waysides.RUNS]]:
			for i in q[1].size():
				Game.state.finds.append("%s%d" % [q[0], i])
		for q: Array in Wilds.HUNTS:
			Game.state.hunts.append(q[0])
		for i in Wanted.ALL.size():
			Game.state.finds.append("wanted%d" % i)
		Game.state.records["nights"] = 12
		_to(h + Vector3(0.6, 0.1, -0.6))
		await _wait(7.0)
		var d: Deeds = main.valley._rooms_near.find_children("*", "Node3D", false, false).filter(func(n: Node) -> bool: return n is Deeds)[0]
		_tell("hung: %s, %d of them with words" % [Deeds.done(), d._spots.size()], Deeds.done().size() == 12 and d._spots.size() == Deeds.WORDS.size())
		var space := p.get_world_3d().direct_space_state
		for q: Array in [[Vector3.LEFT, "west"], [Vector3.RIGHT, "east"], [Vector3.FORWARD, "north"], [Vector3.BACK, "south"]]:
			for s: float in [-2.4, 0.0, 2.4]:
				var from: Vector3 = h + Vector3.UP * 2.0 + (q[0] as Vector3).cross(Vector3.UP) * s
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + q[0] * 9.0, 1))
				if hit.is_empty():
					print("WALL %s %.1f open" % [q[1], s])
			p.visible = false
			await _view("wall_%s" % q[1], h + Vector3.UP * 1.7 - q[0] * 2.6, h + Vector3.UP * 1.45 + q[0] * 4.0, 78)
			p.visible = true
		p.visible = false
		for q: Array in [["antlers", Vector3(2.0, 1.75, 0.0), Vector3(4.3, 1.75, 0.0)], ["masks", Vector3(1.9, 1.7, -2.0), Vector3(4.3, 1.62, -2.0)], ["partition", Vector3(0.9, 1.6, 0.4), Vector3(-1.1, 1.55, 0.4)], ["grimm", Vector3(-1.9, 1.6, -0.6), Vector3(-1.95, 1.4, -3.3)], ["shoe", Vector3(1.2, 1.5, -0.6), Vector3(1.2, 1.3, -3.3)], ["cups", Vector3(0.5, 1.6, 2.4), Vector3(-0.8, 1.3, 2.45)], ["notices", Vector3(-2.6, 1.6, 0.1), Vector3(-1.1, 1.5, 0.1)], ["yard", Vector3(1.2, 1.6, -8.5), Vector3(2.4, 0.6, -4.4)]]:
			await _view("deed_%s" % q[0], h + q[1], h + q[2], 62)
		p.visible = true
		get_tree().quit()


## The houses from within: --indoors [--part=ground,walk,rooms,people]
class Indoors extends Towns:
	static var kept := Vector3.INF

	func _part(name_: String) -> bool:
		return not args.has("part") or name_ in args.part.split(",")

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(lens)
		await _wait(3.0)
		p = main.player
		p.control = true
		p.immortal = true
		main.wilds._patrol = 1e9
		main.wilds._cry = 1e9
		p.quarry._next = 1e9
		main.wilds.town._quiet = 1e9
		for name_: String in ["ground", "walk", "people", "far", "shelter", "blows", "seep", "save"]:
			if _part(name_):
				await call("_do_" + name_)
		Game.leave()

	## A house of every kind near the middle of a city, as its place among the rows.
	func _kinds(town: Town) -> Dictionary:
		var out := {}
		for k in town._rows.size():
			var kind: String = town._rows[k][0]
			if Rooms.HIGH.has(kind) and not out.has(kind) and (town._clear(Town.door_of(town._rows[k])) or kind == "inn"):
				out[kind] = k
		return out

	## He runs towards a place in a house, or walks.
	func _run_to(h: Node3D, to: Vector3, most := 5.0) -> bool:
		var at := h.global_transform * to
		var ok := await _until(func() -> bool:
			var d := at - p.global_position
			p.yaw = atan2(-d.x, -d.z)
			p.bot = {"sprint": false, "move": Vector2(0, -1)}
			return Vector2(d.x, d.z).length() < 0.35, most)
		p.bot = {"move": Vector2.ZERO}
		return ok

	## In by the door on his own feet, up the stairs, to a bed, and out again, with a picture of every room.
	func _do_walk() -> void:
		var town: Town = main.wilds.town
		var i := int(args.get("place", "1"))
		_hour(float(args.get("hour", "18")))
		_to(main.valley.terrain.ground(main.wilds.folk._hearth(i)) + Vector3(5, 0, 7))
		await _until(func() -> bool: return town._place == i, 10.0)
		var kinds := _kinds(town)
		for kind: String in kinds:
			if args.has("kind") and not kind in args.kind.split(","):
				continue
			var b: Array = town._rows[kinds[kind]]
			_to(Town.door_of(b))
			var t0 := Time.get_ticks_msec()
			_tell("%s is furnished" % kind, await _until(func() -> bool: return not Rooms.it.found(b[1], b[2]).is_empty(), 12.0))
			var o := Rooms.it.found(b[1], b[2])
			if o.is_empty():
				continue
			print("ROOMS %s after %d ms" % [kind, Time.get_ticks_msec() - t0])
			var h: MeshInstance3D = o.node
			var s := Rooms.half(kind)
			var x := Valley.door_x(s.x * 2.0)
			var T := h.global_transform
			var leaf: MeshInstance3D = h.get_node("leaf")
			p.global_position = main.valley.terrain.ground(T * Vector3(x, 0, s.y + 5.0)) + Vector3.UP * 0.6
			await _wait(1.6)
			_tell("%s: the door is shut while nobody is at it" % kind, leaf.get_meta("ajar") == 0.0)
			p.visible = false
			await _view(kind + "_front", T * Vector3(x + 1.0, 2.6, s.y + 7.5), T * Vector3(0, 2.6, 0), 66)
			await _view(kind + "_window", T * Vector3(-s.x * 0.5, 1.9, s.y + 1.7), T * Vector3(-s.x * 0.3, 1.5, 0), 62)
			p.visible = true
			p.cam.make_current()
			var stair := Rooms.way(kind, Rooms.beside(kind, 0))
			var went := await _run_to(h, stair[0])
			_tell("%s: the door swings open" % kind, went and await _until(func() -> bool: return leaf.get_meta("ajar") > 0.9, 1.5))
			await _shot(kind + "_door")
			_tell("%s: he walks in" % kind, await _run_to(h, stair[1]) and await _until(func() -> bool: return Rooms.it.within == h, 1.0))
			await _shot(kind + "_hall")
			_tell("%s: it shuts behind him" % kind, await _until(func() -> bool: return leaf.get_meta("ajar") == 0.0, 4.0))
			p.visible = false
			await _view(kind + "_a", T * Vector3(s.x - 0.5, 2.3, s.y - 0.5), T * Vector3(-s.x * 0.5, 0.9, -s.y * 0.4), 78)
			await _view(kind + "_b", T * Vector3(-s.x + 0.5, 2.3, s.y - 0.5), T * Vector3(s.x * 0.5, 0.9, -s.y * 0.5), 78)
			await _view(kind + "_out", T * Vector3(x * 0.3, 2.0, -0.2), T * Vector3(-s.x * 0.45, 1.6, s.y), 70)
			p.visible = true
			p.cam.make_current()
			var all_there := true
			for q: Vector3 in stair.slice(2):
				if not await _run_to(h, q):
					all_there = false
					print("ROOMS %s stuck before %s at %s" % [kind, q, T.affine_inverse() * p.global_position])
					break
			var y := (T.affine_inverse() * p.global_position).y
			_tell("%s: up to the bed on his own feet, at %.2f m" % [kind, y], all_there and absf(y - Rooms.level(kind, Rooms.floors(kind) - 1)) < 0.15)
			if Rooms.floors(kind) == 2:
				await _shot(kind + "_up")
				p.visible = false
				var f := Rooms.level(kind, 1)
				await _view(kind + "_c", T * Vector3(s.x - 0.5, f + 2.0, -s.y + 0.5), T * Vector3(-s.x * 0.4, f + 0.6, s.y * 0.5), 78)
				await _view(kind + "_d", T * Vector3(-s.x + 0.5, f + 2.0, s.y - 0.4), T * Vector3(s.x * 0.2, f + 0.4, -s.y), 78)
				p.visible = true
				p.cam.make_current()
			var back := stair.duplicate()
			back.reverse()
			var home := true
			for q: Vector3 in back.slice(1):
				home = home and await _run_to(h, q)
			_tell("%s: and out again" % kind, home and await _until(func() -> bool: return Rooms.it.within == null, 1.0))

	## People go home through their doors in the evening, lie down, and come out again in the morning.
	func _do_people() -> void:
		var town: Town = main.wilds.town
		var i := int(args.get("place", "0"))
		_hour(20.0)
		_to(main.valley.terrain.ground(main.wilds.folk._hearth(i)) + Vector3(5, 0, 7))
		await _until(func() -> bool: return town._place == i, 10.0)
		var n := {}
		for r: Dictionary in town.all:
			if r.house >= 0 and town._rows[r.house][0] != "tent":
				n[r.house] = n.get(r.house, 0) + 1
		var full: int = n.keys().reduce(func(a: int, b: int) -> int: return b if n[b] > n[a] or n[b] == n[a] and Rooms.floors(town._rows[b][0]) > Rooms.floors(town._rows[a][0]) else a)
		var those := town.all.filter(func(r: Dictionary) -> bool: return r.house == full)
		for r: Dictionary in those:
			r.job = "home"
		_to(Town.door_of(town._rows[full]))
		await _wait(6.0)
		var o := await _go_into(full)
		var h: MeshInstance3D = o.node
		await _until(func() -> bool: return those.all(func(r: Dictionary) -> bool: return r.has("room")), 30.0)
		for r: Dictionary in those:
			if not r.has("room"):
				print("ROOMS %s not in: actor %s want %s way %d at %s" % [r.key, r.a != null, r.want, r.way.size(), Rooms.it.within.global_transform.affine_inverse() * r.a.global_position if r.a else Vector3.ZERO])
		_tell("%d of %d are up and at home, the others on their way" % [those.filter(func(r: Dictionary) -> bool: return r.has("room")).size(), those.size()], those.all(func(r: Dictionary) -> bool: return r.has("room") or not r.way.is_empty()))
		await _wait(1.0)
		await _shot("home_up")
		var low := func(r: Dictionary) -> float: return (h.global_transform.affine_inverse() * r.a.global_position).y
		for r: Dictionary in those:
			r.off = 0.0
		_hour(21.1)
		await _wait(4.0)
		await _shot("home_to_bed")
		_tell("all of them climb to their beds and lie down", await _until(func() -> bool: return those.all(func(r: Dictionary) -> bool: return r.has("cover")), 25.0))
		var b: Array = Rooms.bed(o.kind, those[0].bed)
		await _view("home_bed", h.global_transform * (b[0] + Vector3(1.5, 1.7, -1.4 if b[1] != 0.0 else 1.4)), h.global_transform * (b[0] + Vector3.UP * 0.6), 66)
		p.cam.make_current()
		for r: Dictionary in those:
			r.job = "about"
		_hour(7.0)
		await _wait(5.0)
		await _shot("home_morning")
		_tell("in the morning they go out by the door", await _until(func() -> bool: return those.all(func(r: Dictionary) -> bool: return not r.has("room") and (r.a == null or r.a.global_position.distance_to(h.global_position) > Rooms.half(o.kind).y)), 40.0))
		for r: Dictionary in those:
			if r.a:
				print("ROOMS ", ascii(r.name), " now ", h.global_transform.affine_inverse() * r.a.global_position, " wants ", r.want)
		await _shot("home_gone")

	## What it costs to have them furnished.
	func _do_far() -> void:
		var town: Town = main.wilds.town
		_hour(18.0)
		_to(main.valley.terrain.ground(main.wilds.folk._hearth(1)) + Vector3(5, 0, 7))
		await _until(func() -> bool: return town._place == 1, 10.0)
		var k: int = _kinds(town)["house_a"]
		_to(Town.door_of(town._rows[k]))
		p.yaw = town._rows[k][3]
		await _wait(6.0)
		RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
		for on: bool in [true, false, true]:
			Rooms.it.set_process(on)
			if not on:
				for id: int in Rooms.it.open.keys():
					Rooms.it._strip(id)
			await _wait(4.0)
			var ms := 0.0
			for t in 90:
				await get_tree().process_frame
				ms += RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())
			print("ROOMS furnished %s: %d open, %.2f ms a picture on the card, %d draw calls, %.0f MB" % [on, Rooms.it.open.size(), ms / 90.0, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0])

	## While he is under somebody's roof nothing breaks out of the snow, no horse comes to his whistle, the wolves give up and the dog waits by the door.
	func _do_shelter() -> void:
		var town: Town = main.wilds.town
		_hour(11.0)
		Game.state.finds.append(Dog.KEY)
		_to(main.valley.terrain.ground(main.wilds.folk._hearth(0)) + Vector3(5, 0, 7))
		await _until(func() -> bool: return town._place == 0, 10.0)
		var k: int = _kinds(town).house_a
		_to(Town.door_of(town._rows[k]))
		await _until(func() -> bool: return main.dog.visible, 8.0)
		await _wait(3.0)
		_tell("outside he may whistle", Mare.may(p))
		var o := await _go_into(k)
		var h: MeshInstance3D = o.node
		main.wilds._patrol = 0.0
		p.quarry._next = 0.0
		var pack: Array = p.quarry.settle(["wolf", "wolf"], main.valley.terrain.ground(h.global_transform * Vector3(0, 0, 14.0)))
		for w: Wolf in pack:
			w.state = "ring"
		await _wait(9.0)
		var d := Dog._flat(main.dog.global_position - p.global_position)
		var q: Vector3 = h.global_transform.affine_inverse() * main.dog.global_position
		var s := Rooms.half("house_a")
		_tell("inside he may not", Rooms.sheltered() and not Mare.may(p))
		_tell("no patrol came", not main.wilds._live.has("patrol"))
		_tell("the wolves gave up", pack.size() > 0 and pack.all(func(w: Variant) -> bool: return not is_instance_valid(w) or w.state == "flee" or w.state == "look" and w.global_position.distance_to(p.global_position) > 40.0))
		_tell("the dog waits outside, %.1f m off at %s, sits %.1f" % [d.length(), q, main.dog._sat], main.dog.visible and (absf(q.x) > s.x or absf(q.z) > s.y) and q.length() < 9.0 and main.dog._sat > 0.9)
		await _view("shelter_dog", main.dog.global_position + h.global_basis.z * 3.0 + Vector3.UP * 1.5, main.dog.global_position + Vector3.UP * 0.4, 60)
		await _view("shelter_beams", h.global_transform * Vector3(0, Rooms.level("house_a", 1) + 1.7, 0), h.global_transform * Vector3(-s.x, Rooms.level("house_a", 1) + 2.0, -s.y), 80)
		p.cam.make_current()

	## No blow goes through the wall of a house, and an open door stops none.
	func _do_blows() -> void:
		var town: Town = main.wilds.town
		_hour(11.0)
		_to(main.valley.terrain.ground(main.wilds.folk._hearth(0)) + Vector3(5, 0, 7))
		await _until(func() -> bool: return town._place == 0, 10.0)
		var o := await _go_into(_kinds(town).house_a)
		var T: Transform3D = o.node.global_transform
		var s := Rooms.half("house_a")
		var x := Valley.door_x(s.x * 2.0)
		var f := Foe.spawn(main.story.main, "runner", T * Vector3(-s.x * 0.5, 0.2, s.y + 0.6), 0.0)
		f.terrain = main.valley.terrain
		f.set_physics_process(false)
		p.immortal = true
		for q: Array in [["wall", -s.x * 0.5, true], ["door", x, false]]:
			f.global_position = T * Vector3(q[1], 0.5, s.y + 0.6)
			p.global_position = T * Vector3(q[1], Rooms.GROUND + 0.05, s.y - 0.7)
			await _wait(1.2)
			var gap := p.flat_to(f)
			_tell("%s: %.1f m between them, the way is %s" % [q[0], gap, "shut" if p.walled(f) else "open"], gap < 2.2 and p.walled(f) == q[2] and f.walled(p) == q[2])
		f.global_position = main.valley.terrain.ground(T * Vector3(-s.x * 0.5, 0, s.y + 3.0)) + Vector3.UP * 0.2
		p.global_position = T * Vector3(-1.0, Rooms.GROUND + 0.1, -s.y + 1.4)
		f.set_physics_process(true)
		await _wait(1.0)
		f.awake = true
		var hp := p.hp
		await _wait(5.0)
		_tell("it does not reach him through the wall", f.awake and p.hp == hp)
		_tell("and gives him up", await _until(func() -> bool: return not f.awake, 9.0))
		await _wait(3.0)
		_tell("nor does it start again", not f.awake)
		f.queue_free()

	## The snow beside a wall, with the lamps behind it as they are, without them, and without soft shadows: no light comes through.
	func _do_seep() -> void:
		var town: Town = main.wilds.town
		_hour(11.0)
		_to(main.valley.terrain.ground(main.wilds.folk._hearth(0)) + Vector3(5, 0, 7))
		await _until(func() -> bool: return town._place == 0, 10.0)
		var o := await _go_into(_kinds(town).house_a)
		var h: MeshInstance3D = o.node
		var spot := h.global_transform * Vector3(3.8, 0.2, 4.2)
		var eye := h.global_transform * Vector3(4.6, 1.8, 7.6)
		for hour: float in [11.0, 22.5]:
			_hour(hour)
			await _wait(3.0)
			for how: String in ["as", "none"]:
				for q: Array in o.lamps:
					q[0].light_cull_mask = 0 if how == "none" else 0xFFFFF
				await _wait(0.4)
				await _view("seep_%d_%s" % [hour, how], eye, spot, 60)
		p.cam.make_current()

	## Saved beside the bed on the upper floor, and there again when the game is loaded.
	func _do_save() -> void:
		if kept == Vector3.INF:
			var town: Town = main.wilds.town
			_to(main.valley.terrain.ground(main.wilds.folk._hearth(0)) + Vector3(5, 0, 7))
			await _until(func() -> bool: return town._place == 0, 10.0)
			var k: int = _kinds(town).house_a
			_to(Town.door_of(town._rows[k]))
			await _wait(4.0)
			var o := await _go_into(k)
			p.global_position = o.node.global_transform * (Rooms.beside("house_a", 0) + Vector3.UP * 0.2)
			await _wait(1.5)
			kept = p.global_position
			Game.state.pos = [kept.x, kept.y, kept.z]
			main._rebuild()
			await _wait(1000.0)
		await _wait(4.0)
		_tell("loaded upstairs: %.2f m from where it was saved, %.2f m lower" % [p.global_position.distance_to(kept), kept.y - p.global_position.y], p.global_position.distance_to(kept) < 0.5 and Rooms.it.within != null)

	## No house stands so that the hillside comes up through its floor.
	func _do_ground() -> void:
		var land := main.valley.terrain
		var rows := []
		for b: Array in main.valley.land.buildings:
			if Town.HOUSES.has(b[0]) and b[0] != "tent":
				rows.append(["K", b[0], b[1], b[3], b[4], b[2] if b[0] != "farm" else Valley.HOME.y - 0.5])
		for q: Array in main.valley.wide.plan.places:
			for b: Array in q[6]:
				if Town.HOUSES.has(b[0]) and b[0] != "tent":
					rows.append([ascii(q[0]), b[0], b[1], b[2], b[3], NAN])
		var bad := 0
		var most := -9.0
		for r: Array in rows:
			var size: Array = Town.HOUSES[r[1]]
			var t := Transform3D(Basis(Vector3.UP, r[4]), Vector3(r[2], 0, r[3]))
			var y: float = r[5]
			if is_nan(y):
				y = land.height(r[2], r[3])
				for s: float in [-1.0, 0.0, 1.0]:
					var o := t * Vector3(Valley.door_x(size[1]) + s, 0, size[0] + 1.7)
					y = maxf(y, land.height(o.x, o.z) - 0.05)
				for x: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
					for z: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
						var o := t * Vector3(x * size[1] / 2.0, 0, z * size[0])
						y = maxf(y, land.height(o.x, o.z) - Rooms.GROUND + 0.10)
			var high := -INF
			for i in 13:
				for k in 13:
					var o := t * Vector3((i / 6.0 - 1.0) * size[1] / 2.0, 0, (k / 6.0 - 1.0) * size[0])
					high = maxf(high, land.height(o.x, o.z) - y - 0.5)
			most = maxf(most, high)
			if high > -0.03:
				bad += 1
				print("GROUND %s %s at %.0f, %.0f: %.2f m above the floor" % [r[0], r[1], r[2], r[3], high])
		_tell("%d houses, %d with ground over the floor, at most %.2f m" % [rows.size(), bad, most], bad == 0)


## Every kind of weather over one village, by day and by night: --weather
## Light, mirrors and what grows: pictures by hour and place, and what each of them costs.
class Sheen extends Towns:
	var _out := []

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(lens)
		await _wait(3.0)
		p = main.player
		p.control = true
		p.immortal = true
		main.wilds._patrol = 1e9
		main.wilds._cry = 1e9
		main.wilds.town._quiet = 1e9
		var land: Terrain = main.valley.terrain
		var mid := Vector3(330, 0, 20)
		# The first dry ground west and south of the middle of the lake
		var shore := func(way: Vector3) -> Vector3:
			for i in range(30, 260):
				if land.height(mid.x + way.x * i, mid.z + way.z * i) > 0.35:
					return land.ground(mid + way * i)
			return mid
		var a: Vector3 = shore.call(Vector3(-1, 0, 0.1).normalized())
		var b: Vector3 = shore.call(Vector3(0.2, 0, 1).normalized())
		var part: String = args.get("part", "ice,woods,walls,cost")
		if args.has("ultra"):
			Game.settings.quality = 3
			main.air.apply_quality()
			Game.settings_changed.emit()
		if args.has("level"):
			Game.settings.quality = int(args.level)
			main.air.apply_quality()
			Game.settings_changed.emit()
		# What he himself sees in many places, at one setting of the graphics
		if part == "tour":
			for i: int in Array(args.get("place", "1,3,4,6,9,10,13,15").split(",")).map(func(n: String) -> int: return int(n)):
				var c := main.valley.terrain.ground(main.wilds.folk._hearth(i))
				for h: float in Array(args.get("hours", "12,18.2,23.5").split(",")).map(func(n: String) -> float: return float(n)):
					_hour(h)
					var off := Vector3(9, 0, 15).rotated(Vector3.UP, i * 1.3 + h)
					_to(c + off)
					p.yaw = atan2(off.x, off.z)
					p.pitch = -0.08
					p.facing = p.yaw + PI
					await _wait(4.0 if h < 13.0 else 2.4)
					await _shot("tour%d_%d_%d" % [i, h, Game.settings.quality])
			Game.leave()
			return
		if args.has("blind"):
			for m: Node in main.find_children("*", "Mirror", false, false):
				m.queue_free()
		if part == "stay":
			_hour(23.0)
			_to(a)
			await _view("stay", a + Vector3(6, 1.7, 0), mid + Vector3(0, 3, 0), 62)
			lens.make_current()
			await _wait(8.0)
			OS.execute("powershell", ["-NoProfile", "-Command", "(Get-Process -Id %d).PrivateMemorySize64 / 1MB" % OS.get_process_id()], _out)
			print("SHEEN %s%s: %s MB in the whole process, %d MB on the card" % ["ultra" if args.has("ultra") else "high", " without a mirror" if args.has("blind") else "", str(_out[0]).strip_edges(), Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
			Game.leave()
			return
		for h: Array in [[7.4, "morning"], [12.0, "noon"], [23.0, "night"]]:
			_hour(h[0])
			main.air.current = ""
			main.air.set_mood(Atmosphere.at_hour(h[0]) if part != "cost" else "night", 0.0)
			if "ice" in part:
				_to(a)
				await _wait(3.0)
				await _view("ice_a_" + h[1], a + Vector3(6, 1.7, 0), mid + Vector3(0, 3, 0), 62)
				await _view("ice_b_" + h[1], mid + Vector3(-30, 1.4, 0), b + Vector3(0, 6, 0), 55)
			if "woods" in part:
				var road := Waysides.road(0)
				var w: Vector3 = land.ground(Vector3(road[60][0] + 14.0, 0, road[60][1] + 9.0))
				_to(w)
				await _wait(3.0)
				var sun: Vector3 = main.air._dir * Vector3(1, 0, 1)
				await _view("woods_" + h[1], w + Vector3.UP * 1.8, w + sun.normalized() * 20.0 + Vector3.UP * 4.5, 65)
				await _view("open_" + h[1], w + Vector3.UP * 1.8, w - sun.normalized() * 20.0 + Vector3.UP * 0.5, 65)
			if "walls" in part and h[1] != "noon":
				var row: Array = main.valley.wide.plan.places[1][6].filter(func(r: Array) -> bool: return r[0] == "house_b")[0]
				var d := Town.door_of(row)
				_to(d)
				await _wait(6.0)
				var out := Vector3(sin(row[3]), 0, cos(row[3]))
				await _view("wall_" + h[1], d + out * 1.0 + out.cross(Vector3.UP) * 3.0 + Vector3.UP * 1.5, d - out * 1.4 + Vector3.UP * 1.0, 60)
				await _view("beam_" + h[1], d + out * 9.0 + Vector3.UP * 1.8, d - out + Vector3.UP * 1.8, 60)
		if "cost" in part:
			_hour(23.0)
			_to(a)
			lens.fov = 62
			lens.look_at_from_position(a + Vector3(6, 1.7, 0), mid + Vector3(0, 3, 0))
			lens.make_current()
			await _wait(3.0)
			var glass: Mirror = main.find_children("*", "Mirror", false, false)[0]
			var growth: Growth = main.find_children("*", "Growth", false, false)[0]
			RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
			RenderingServer.viewport_set_measure_render_time(glass._view.get_viewport_rid(), true)
			for what: String in ["all", "no grass", "no lights", "no mist", "no mirror", "all"]:
				growth._grass.visible = what != "no grass"
				growth._stray.amount_ratio = 0.0 if what == "no lights" else 1.0
				growth._mist.visible = what != "no mist"
				glass.set_process(what != "no mirror")
				glass._view.render_target_update_mode = SubViewport.UPDATE_DISABLED if what == "no mirror" else SubViewport.UPDATE_ALWAYS
				await _wait(1.5)
				var t := 0.0
				var u := 0.0
				for i in 60:
					await get_tree().process_frame
					t += RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()) / 60.0
					u += RenderingServer.viewport_get_measured_render_time_gpu(glass._view.get_viewport_rid()) / 60.0
				print("SHEEN %s: %.2f ms and %.2f ms for the mirror, %d draw calls, %d MB" % [what, t, u if what != "no mirror" else 0.0, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
		Game.leave()


class Skies extends Towns:
	func _ready() -> void:
		add_child(lens)
		await _wait(5.0)
		p = main.player
		p.control = true
		p.immortal = true
		main.wilds._patrol = 1e9
		p.quarry._next = 1e9
		main.wilds.ways._next = 1e9
		var road := Waysides.road(0)
		var c: Vector3 = main.valley.terrain.ground(Vector3(road[60][0], 0, road[60][1]))
		_to(c)
		await _wait(6.0)
		for k: String in Atmosphere.TURNS:
			_tell("%s: every sky it asks for is there" % k, Atmosphere.TURNS[k].values().all(func(m: String) -> bool: return Atmosphere.MOODS.has(m) and m in Atmosphere.BY_HOUR))
		for q: Array in [[24.0, 7.6], [24.0, 11.0], [24.0, 21.0], [48.0, 8.0], [48.0, 11.5], [120.0, 7.6], [120.0, 21.5]]:
			main.story._looked = -1
			Game.state.hour = q[0] + q[1]
			await _wait(0.4)
			var want := Atmosphere.at_hour(Game.state.hour)
			main.story.air.current = ""
			main.story.air.set_mood(want, 0.0)
			await _wait(2.6)
			print("WEATHER day %d %.1f h: %s, %s" % [q[0] / 24.0, q[1], Atmosphere.today(), main.story.air.current])
			var said: bool = main.hud._gains.get_children().any(func(l: Node) -> bool: return Atmosphere.SAID.get(Atmosphere.today(), "-") in str(l.get("text")))
			_tell("%s at %.1f, said in the morning %s" % [want, q[1], said], main.story.air.current == want and (said or q[1] > 10.0))
			if q[1] < 10.0:
				await _shot("sky_said_%s" % want)
			await _view("sky_%s_%d" % [want, q[1]], c + Vector3.UP * 2.6, main.valley.terrain.ground(Vector3(road[64][0], 0, road[64][1])) + Vector3.UP * 14.0, 70)
		get_tree().quit()


## Down every sledge run once: --sledge [--at=run]
class Slope extends Towns:
	func _ready() -> void:
		add_child(lens)
		await _wait(5.0)
		p = main.player
		p.control = true
		p.immortal = true
		main.wilds._patrol = 1e9
		p.quarry._next = 1e9
		var W: Waysides = main.wilds.ways
		W._next = 1e9
		Game.state.hour = 11.0
		for i in Waysides.RUNS.size():
			if args.has("at") and i != int(args.at):
				continue
			var o := Waysides._start(i)
			_to(W.at(o.x, o.z))
			await _wait(4.0)
			if args.has("shots"):
				await _shot("run%d_post" % i)
			W._begin(Contest.Run.new(), i)
			await _wait(0.8)
			var c: Contest.Run = W.contest
			var s := c.sledge
			var g := s.global_transform.affine_inverse()
			for b: String in ["pelvis", "hand_l", "hand_r", "foot_l", "foot_r", "ball_l", "head"]:
				print("SLEDGE %s %s" % [b, (g * p.person.bone_position(b)).snapped(Vector3.ONE * 0.01)])
			if args.has("shots"):
				for v: Array in [["side", Vector3(2.4, 0.9, 0.3)], ["front", Vector3(0.9, 1.0, 2.6)], ["back", Vector3(-1.2, 1.5, -2.0)]]:
					await _look_at(s, v[1], "run%d_%s" % [i, v[0]])
			var t0 := Time.get_ticks_msec()
			if not args.has("shots"):
				Engine.time_scale = 3.0
			var fast := 0.0
			var off := 0.0
			var shot := 0
			var road: Array = c.way_of
			var k := 1
			while is_instance_valid(c) and W.contest == c and Time.get_ticks_msec() - t0 < 110000:
				await get_tree().physics_frame
				if not is_instance_valid(c) or W.contest != c:
					break
				var q := p.global_position
				while k < road.size() - 1 and Vector2(road[k][0] - q.x, road[k][1] - q.z).length() < 7.0 + s._speed * 0.45:
					k += 1
				var d := atan2(road[k][0] - q.x, road[k][1] - q.z)
				var bend := angle_difference(p.facing, d)
				var far := mini(k + 2, road.size() - 1)
				var next := absf(angle_difference(d, atan2(road[far][0] - road[k][0], road[far][1] - road[k][1]))) if far > k else 0.0
				var slow: bool = s._speed > lerpf(24.0, 7.0, clampf(maxf(next, absf(bend)), 0.0, 1.0))
				p.bot = {"on": true, "move": Vector2(clampf(-bend * 3.0, -0.9, 0.9), 0.44 if slow else -0.44)}
				fast = maxf(fast, s._speed)
				off = maxf(off, 1.0 - main.valley.terrain.ways(q.x, q.z).r)
				if args.has("shots") and Time.get_ticks_msec() - t0 > 9000 + shot * 9000 and shot < 2:
					shot += 1
					await _shot("run%d_way%d" % [i, shot])
					await _look_at(s, Vector3(2.6, 1.0, 1.6), "run%d_fast%d" % [i, shot])
			p.bot = {}
			Engine.time_scale = 1.0
			var best := Waysides.best("run%d" % i)
			_tell("%s: %s for %.0f m, gold %s, fastest %.0f km/h, %d knocks, %s" % [Waysides.RUNS[i][0], Contest.time(best), c.long if is_instance_valid(c) else 700.0, Contest.time(7.0 * Waysides.RUNS[i][4]), fast * 3.6, s.knocks, "won" if Waysides.found("run%d" % i) else "not won"], best > 0.0)
			if p.state == "ride":
				p._free()
			await _wait(0.6)
			_tell("on his feet again beside it", p.state == "move" and p.mount == null and absf(p.person.position.y) < 0.05)
		get_tree().quit()

	func _look_at(s: Node3D, from: Vector3, file: String) -> void:
		var f := Transform3D(Basis(Vector3.UP, s.rotation.y), s.global_position)
		lens.global_position = f * from
		lens.look_at(s.global_position + Vector3.UP * 0.55)
		lens.fov = 45
		lens.make_current()
		for i in 3:
			await get_tree().process_frame
		await _shot(file)
		p.cam.make_current()


class Ring extends Towns:
	func _fight(wit: bool) -> Bout:
		var ways: Waysides = main.wilds.ways
		var i := int(args.get("at", "0"))
		ways._begin(Bout.new(), i)
		await _wait(0.2)
		var c: Bout = ways.contest
		var seen := {}
		var t0 := Time.get_ticks_msec()
		while is_instance_valid(c) and ways.contest == c and Time.get_ticks_msec() - t0 < 100000:
			p.bot = {"move": Vector2.ZERO}
			if c.state == "count" and c.me.st == "down":
				if wit and randf() < 0.3:
					p.bot["tap_light"] = true
			elif c.state == "fight" and not wit:
				p.bot["parry"] = false
			elif c.state == "fight":
				var d := c.me.at.distance_to(c.foe.at)
				_turned = maxf(_turned, maxf(absf(angle_difference(p.person.global_rotation.y, atan2(c.foe.at.x - c.me.at.x, c.foe.at.z - c.me.at.z))), absf(angle_difference(c.foe.person.global_rotation.y, atan2(c.me.at.x - c.foe.at.x, c.me.at.z - c.foe.at.z)))))
				var comes: bool = c.foe.st in ["jab", "cross", "haymaker"] and c.foe.lands >= 0.0
				if comes and c.foe.lands - c.foe.t < 0.16 and randf() < 0.75:
					p.bot["parry"] = true
				elif c.me.st == "cover":
					p.bot["parry"] = comes
				elif not comes:
					p.bot["move"] = Vector2(0, -1) if d > 1.15 else Vector2.ZERO
					if d < 1.25 and c.me.wind > 25.0:
						p.bot["tap_" + ("heavy" if c.foe.st == "open" and c.foe.t < 0.3 else "light")] = true
			for q: String in [c.foe.st, c.me.st]:
				if not seen.has(q) and q != "on":
					seen[q] = true
					if args.has("shots"):
						await _wait(0.1)
						await _shot("bout_%s_%s" % ["won" if wit else "lost", q])
			_far = maxf(_far, maxf((c.me.at - c.here).length(), (c.foe.at - c.here).length()))
			_near = minf(_near, c.me.at.distance_to(c.foe.at))
			await get_tree().physics_frame
		p.bot = {}
		print("BOUT lasted %.0f s, seen %s" % [(Time.get_ticks_msec() - t0) / 1000.0, seen.keys()])
		return c

	var _far := 0.0
	var _near := 9.0
	var _turned := 0.0

	func _ready() -> void:
		add_child(lens)
		await _wait(5.0)
		p = main.player
		p.control = true
		p.immortal = true
		main.wilds._patrol = 1e9
		p.quarry._next = 1e9
		main.wilds.ways._next = 1e9
		Game.state.hour = 11.0
		Game.state.coins = 40
		var W: Waysides = main.wilds.ways
		for i in Waysides.BOUTS.size():
			if args.has("at") and i != int(args.at):
				continue
			var b: Array = Waysides.BOUTS[i]
			var here := W.at(b[0], b[1])
			var spot := W.at(b[0] + sin(b[2]) * 4.7, b[1] + cos(b[2]) * 4.7)
			_to(spot)
			await _wait(7.0)
			var low := INF
			var high := -INF
			for k in 24:
				for r: float in [1.5, 3.7]:
					var y := W.at(b[0] + sin(k * TAU / 24.0) * r, b[1] + cos(k * TAU / 24.0) * r).y
					low = minf(low, y)
					high = maxf(high, y)
			var hit := []
			var space := p.get_world_3d().direct_space_state
			for k in 24:
				for r: float in [0.8, 2.0, 3.2, 5.0]:
					var o := W.at(b[0] + sin(k * TAU / 24.0) * r, b[1] + cos(k * TAU / 24.0) * r)
					var q := PhysicsRayQueryParameters3D.create(o + Vector3.UP * 6.0, o + Vector3.UP * 0.35)
					var h := space.intersect_ray(q)
					if h and not h.collider is Player and not h.collider.get_parent() == W._up["bout%d" % i].root:
						hit.append(h.collider.name)
			_tell("ring %d: %.2f m of slope, nothing stands in it: %s" % [i, high - low, hit], high - low < 0.9 and hit.is_empty())
			_tell("one may climb in", main.story.spots.any(func(s: Dictionary) -> bool: return "bare hands" in s.words and s.at.distance_to(p.global_position) < 2.4))
			await _view("bout_ring_%d" % i, here + Vector3(sin(b[2] + 0.5), 0, cos(b[2] + 0.5)) * 8.5 + Vector3.UP * 3.2, here + Vector3.UP * 0.7, 58)
		if not args.has("at"):
			args["at"] = "3"
		p.cam.make_current()
		var had: int = Game.state.coins
		p.stowed = false
		p.refresh()
		await _fight(true)
		_tell("a fighter who thinks wins: %d coins more" % (Game.state.coins - had), Waysides.found("bout" + args.at) and Game.state.coins > had)
		_tell("in the ring, never one in the other: %.2f m out, %.2f m apart" % [_far, _near], _far <= Bout.R and _near > 0.85)
		_tell("they look at each other: %.0f degrees off at worst" % rad_to_deg(_turned), _turned < 0.9)
		await _wait(0.5)
		_tell("afterwards he has the axe in his hand, his camera and his legs", p.weapon != null and p.control and p.state == "move" and p.cam.current and p.global_position.distance_to(W.at(Waysides.BOUTS[int(args.at)][0], Waysides.BOUTS[int(args.at)][1])) > 4.0)
		had = Game.state.coins
		await _wait(2.0)
		await _fight(false)
		_tell("one who only stands there is counted out and loses the stake: %d" % (Game.state.coins - had), Game.state.coins == had - Contest.STAKE and p.alive())
		Game.leave()


## What memory and card are used for: --mission=6 --memory [--graphics=3] [--at=x,z,turn;x,z,turn] [--hour=9] [--off=ssil,fog,...] [--each=moon,msaa2,...] [--walk=x,z;x,z] [--cave] [--shots=dir/].
## Goes to each place, stands, and prints what the engine knows, the private bytes of the whole process and the milliseconds of the card.
class Load extends Towns:
	func _card() -> float:
		var rid := get_viewport().get_viewport_rid()
		RenderingServer.viewport_set_measure_render_time(rid, true)
		var ms := 0.0
		for i in 60:
			await get_tree().process_frame
			ms += RenderingServer.viewport_get_measured_render_time_gpu(rid) / 60.0
		return ms

	func _less(what: String) -> void:
		var env: Environment = main.air.env
		match what:
			"ssao": env.ssao_enabled = false
			"ssil": env.ssil_enabled = false
			"fog": env.volumetric_fog_enabled = false
			"fog96": RenderingServer.environment_set_volumetric_fog_volume_size(96, 80)
			"msaa": get_viewport().msaa_3d = Viewport.MSAA_DISABLED
			"msaa2": get_viewport().msaa_3d = Viewport.MSAA_2X
			"smaa": get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
			"moon": RenderingServer.directional_shadow_atlas_set_size(4096, true)
			"as51":
				RenderingServer.directional_shadow_atlas_set_size(8192, true)
				get_viewport().msaa_3d = Viewport.MSAA_4X
			"soft":
				main.air._moon.light_angular_distance = 0.0
				main.air._moon.shadow_blur = 1.6
			"lod": get_viewport().mesh_lod_threshold = 1.6
			"glow": env.glow_enabled = false
			"mirror":
				for m: Node in main.find_children("*", "Mirror", false, false):
					m.queue_free()

	func _say(what: String) -> void:
		var out := []
		OS.execute("powershell", ["-NoProfile", "-Command", "$p = Get-Process -Id %d; '{0:n0} private, {1:n0} working' -f ($p.PrivateMemorySize64 / 1MB), ($p.WorkingSet64 / 1MB)" % OS.get_process_id()], out)
		await _wait(0.5)
		var ms := await _card()
		var m := func(k: int) -> float: return Performance.get_monitor(k)
		print("MEMORY %-22s %s MB; engine %4.0f, card %4.0f (textures %4.0f, meshes %4.0f); %.2f ms on the card, %d draws; nodes %d, pipelines %d mesh %d surface %d draw %d special" % [what, str(out[0]).strip_edges(), OS.get_static_memory_usage() / 1e6,
			m.call(Performance.RENDER_VIDEO_MEM_USED) / 1e6, m.call(Performance.RENDER_TEXTURE_MEM_USED) / 1e6, m.call(Performance.RENDER_BUFFER_MEM_USED) / 1e6, ms, m.call(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), m.call(Performance.OBJECT_NODE_COUNT),
			m.call(Performance.PIPELINE_COMPILATIONS_MESH), m.call(Performance.PIPELINE_COMPILATIONS_SURFACE), m.call(Performance.PIPELINE_COMPILATIONS_DRAW), m.call(Performance.PIPELINE_COMPILATIONS_SPECIALIZATION)])

	func _ready() -> void:
		Game.settings.quality = int(args.get("graphics", "2"))
		main.air.apply_quality()
		Game.settings_changed.emit()
		var env: Environment = main.air.env
		for what: String in args.get("off", "").split(",", false):
			_less(what)
		await _wait(3.0)
		p = main.player
		p.control = true
		p.immortal = true
		main.wilds._patrol = 1e9
		main.wilds._cry = 1e9
		Game.state.hour = float(args.get("hour", 9.0))
		await _say("start")
		var land: Terrain = main.valley.terrain
		var most := 0
		var n := 0
		for q: String in args.get("at", "3366,353,0").split(";"):
			var v := q.split_floats(",")
			_to(land.ground(Vector3(v[0], 0, v[1])))
			p.yaw = v[2]
			p.pitch = -0.08
			await _wait(6.0)
			for i in 8:
				p.yaw = v[2] + i * TAU / 8.0
				await _wait(0.15)
				most = maxi(most, get_tree().root.find_children("*", "ReflectionProbe", true, false).size())
			p.yaw = v[2]
			await _wait(0.4)
			await _say(q)
			if args.has("shots"):
				await _shot("m%d" % n)
			# What each effect costs here: all of them, then without it, then all again
			for what: String in args.get("each", "").split(",", false):
				Game.state.hour = float(args.get("hour", 9.0))
				_less(what)
				await _wait(1.5)
				var less := await _card()
				if args.has("shots"):
					await _shot("m%d_%s" % [n, what])
				main.air.apply_quality()
				await _wait(1.5)
				var full := await _card()
				print("MEMORY without %-7s %5.2f ms, with it %5.2f: it costs %5.2f" % [what, less, full, full - less])
			n += 1
		# Through a place at a run, along --walk=x,z;x,z: houses are furnished before and behind him
		var way := Array(args.get("walk", "").split(";", false)).map(func(t: String) -> Vector2: return Vector2(t.split_floats(",")[0], t.split_floats(",")[1]))
		for i in way.size() - 1:
			var steps := int(way[i].distance_to(way[i + 1]) / 0.8)
			for k in steps:
				var q: Vector2 = way[i].lerp(way[i + 1], k / float(steps))
				p.global_position = land.ground(Vector3(q.x, 0, q.y))
				p.yaw = sin(k * 0.12) * 2.4 + atan2(way[i].x - way[i + 1].x, way[i].y - way[i + 1].y)
				await _wait(0.1)
				var now := Rooms.it.open.size()
				var probes := get_tree().root.find_children("*", "ReflectionProbe", true, false).size()
				if probes > most:
					most = probes
					print("MEMORY %d probes in %d houses at %.0f, %.0f" % [most, now, q.x, q.y])
		if not way.is_empty():
			await _say("after the walk")
		print("MEMORY at most %d probes at once, room for %d" % [most, ProjectSettings.get_setting("rendering/reflections/reflection_atlas/reflection_count")])
		if args.has("cave"):
			main.air.set_mood("cave", 0.0)
			await _wait(4.0)
			await _say("mood of a cave")
			env.ssr_enabled = true
			await _wait(8.0)
			await _say("and screen reflections")
		Game.leave()


## What is under everyone who sits: --mission=6 --seats [--part=towns,rooms,story] [--places=0,8] [--shots=dir/].
class Seats extends Towns:
	var _shapes := {}
	var _worst := 0
	var _all := 0

	## How far the seat is below the hips, straight down; INF when there is none before the ground.
	func _under(a: Actor) -> float:
		var hips := a.person.bone_position("pelvis")
		var best := INF
		for m: MeshInstance3D in get_tree().root.find_children("*", "MeshInstance3D", true, false):
			if m.mesh == null or m.skin != null or not m.is_visible_in_tree() or a.is_ancestor_of(m):
				continue
			var box: AABB = m.global_transform * m.mesh.get_aabb()
			box = box.grow(0.07)
			if hips.x < box.position.x or hips.x > box.end.x or hips.z < box.position.z or hips.z > box.end.z or box.position.y > hips.y:
				continue
			if not _shapes.has(m.mesh):
				_shapes[m.mesh] = m.mesh.generate_triangle_mesh()
			var t: TriangleMesh = _shapes[m.mesh]
			if t == null:
				continue
			var inv := m.global_transform.affine_inverse()
			# A body is wider than a line
			for off: Vector3 in [Vector3.ZERO, Vector3(0.07, 0, 0), Vector3(-0.07, 0, 0), Vector3(0, 0, 0.07), Vector3(0, 0, -0.07)]:
				var hit := t.intersect_segment(inv * (hips + off + Vector3.UP * 0.05), inv * (hips + off + Vector3.DOWN * 0.34))
				if not hit.is_empty():
					best = minf(best, hips.y - (m.global_transform * (hit.position as Vector3)).y)
		return best

	func _check(where: String, shot := "") -> void:
		for a: Node in get_tree().get_nodes_in_group("actors"):
			if not a is Actor or not a.visible or not a.person.current.begins_with("sit") or a.global_position.distance_to(p.global_position) > 90.0:
				continue
			_all += 1
			var gap := _under(a)
			var good := gap > 0.0 and gap < 0.24
			_worst += int(not good)
			print("SEAT %s: %s, %s, size %.2f: %s" % ["ok" if good else "FAIL", where, ascii(a.who), a.person.skeleton.motion_scale * a.person.scale.y, "%.3f m to the seat" % gap if gap < INF else "NOTHING UNDER"])
			if shot != "" and (not good or args.has("every")):
				var f := Vector3(sin(a.facing), 0, cos(a.facing))
				p.visible = false
				await _view("%s_%s" % [shot, ascii(a.who)], a.global_position + f.cross(Vector3.UP) * (0.7 if shot == "hall" else 1.9) - f * (1.3 if shot == "hall" else -0.5) + Vector3.UP * 0.75, a.global_position - f * 0.1 + Vector3.UP * 0.5, 50)
				p.visible = true

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(lens)
		await _wait(2.0)
		p = main.player
		p.control = true
		p.immortal = true
		main.wilds._patrol = 1e9
		main.wilds._cry = 1e9
		p.quarry._next = 1e9
		var part: String = args.get("part", "towns,rooms,story")
		var town: Town = main.wilds.town
		if part.contains("towns"):
			await _towns(town)
		if part.contains("poses"):
			await _poses()
		if part.contains("rooms"):
			await _homes_in(town)
		if part.contains("story"):
			await _scenes()
		print("SEATS %d looked at, %d without a seat" % [_all, _worst])
		Game.leave()

	func _towns(town: Town) -> void:
		var places: Array = main.wilds.folk.places()
		var which: Array = Array(args.places.split(",")).map(func(s: String) -> int: return int(s)) if args.has("places") else range(places.size())
		for i: int in which:
			if not Town.MANY.has(places[i][5]):
				continue
			_hour(18.6)
			town._quiet = 1e9
			_to(main.valley.terrain.ground(main.wilds.folk._hearth(i)) + Vector3(2.4, 0, 2.6))
			await _until(func() -> bool: return town._place == i, 5.0)
			await _wait(2.2)
			await _check("place %d, evening" % i, "eve%d" % i)
			# Spoken to from the side, and called away and back again
			var sat: Array = get_tree().get_nodes_in_group("actors").filter(func(a: Node) -> bool: return a is Actor and a.rest == "sit")
			for a: Actor in sat:
				a.watch = p
				a.act("talk")
			if sat.size() > 0:
				await _wait(0.9)
				await _check("place %d, spoken to" % i, "said%d" % i)
			for a: Actor in sat:
				if is_instance_valid(a):
					a.watch = null
					a.walk(a.global_position + Vector3(1.6, 0, 0.4), 2.4)
			if sat.size() > 0:
				await _wait(1.0)
				await _check("place %d, called over" % i, "call%d" % i)
			_hour(12.3)
			await _wait(0.6)
			town._leave()
			await _wait(1.6)
			await _check("place %d, noon" % i, "noon%d" % i)

	## The other poses that people take up when nobody speaks with them, each from the side and the front.
	func _poses() -> void:
		var c: Vector3 = main.valley.terrain.ground(Vector3(6, 0, 316))
		_hour(11.0)
		_to(c + Vector3(0, 0, 9))
		await _wait(1.0)
		p.visible = false
		var k := 0
		for pose: String in ["lean", "kneel_work", "crouch", "pray", "arms_folded", "talk"]:
			var a := Actor.make(main.story.main, "pose", main.valley.terrain.ground(c + Vector3(k * 1.5 - 4.0, 0, 0)), 0.0, pose, ["farmer_a", "wife_b", "farmer_b", "granny", "burgher", "woman_1"][k])
			a.set_physics_process(false)
			k += 1
		await _wait(0.8)
		await _view("poses_front", c + Vector3(0, 1.3, 6.2), c + Vector3(0, 0.8, 0), 60)
		for i in 3:
			await _view("poses_%d" % i, c + Vector3(i * 3.0 - 4.8, 1.2, 2.6), c + Vector3(i * 3.0 - 3.2, 0.85, 0), 52)
		p.visible = true

	func _homes_in(town: Town) -> void:
		_hour(8.0)
		_to(main.valley.terrain.ground(main.wilds.folk._hearth(1)) + Vector3(3, 0, 5))
		await _until(func() -> bool: return town._place == 1, 5.0)
		await _wait(1.0)
		var k := 0
		var full := {}
		for r: Dictionary in town.all:
			r.job = "home" if r.post.is_empty() and r.house >= 0 else r.job
			if r.job == "home":
				full[r.house] = full.get(r.house, 0) + 1
		var most: Array = full.keys()
		most.sort_custom(func(a: int, b: int) -> bool: return full[a] > full[b])
		for house: int in most.slice(0, 2):
			var o := await _go_into(house)
			await _check("room of %d" % full[house], "room%d" % k)
			for a: Node in get_tree().get_nodes_in_group("actors"):
				if a is Actor and a.rest == "sit":
					a.look(p.global_position)
			await _wait(0.8)
			await _check("room, spoken to", "roomsaid%d" % k)
			k += 1
			_to(Town.door_of(town._rows[house]))
			await _wait(1.0)

	func _scenes() -> void:
		var s := main.story as Story
		if args.get("part", "") == "story_hall":
			await _hall(s)
			return
		_hour(10.0)
		_to(Vector3(0, 0, 306))
		await _wait(1.5)
		await _check("Kaltental", "home")
		if s.here("man_2"):
			(s.cast.man_2 as Actor).watch = p
			await _wait(0.8)
			await _check("Kaltental, spoken to", "homesaid")
			(s.cast.man_2 as Actor).watch = null
			s._shelter(true)
			await _wait(0.5)
			s._shelter(false)
			await _wait(9.0)
			await _check("Kaltental, back again", "homeback")
		for row: Array in Waysides.steads().filter(func(q: Array) -> bool: return q[5] == "fire").slice(0, 3):
			_to(main.valley.terrain.ground(Vector3(row[8][0] + 4.0, 0, row[8][1] + 4.0)))
			await _wait(3.0)
			await _check("travellers' fire", "road%d" % int(row[1]))
		await s.into("lair", 0, -100, PI)
		s.actor("child_3", s.in_room("lair", 1.9, -103.0), -2.4, "sit")
		s.actor("child_1", s.in_room("lair", -1.6, -104.2), 1.0, "sit")
		await _wait(0.8)
		await _check("lair", "lair")
		(s.cast.child_3 as Actor).look(p.global_position)
		await _wait(0.8)
		await _check("lair, spoken to", "lairsaid")
		await _hall(s)

	func _hall(s: Story) -> void:
		await s.into("hall", 0, 0, PI)
		(s as Saga)._table()
		await _wait(0.8)
		p.global_position = Director.ROOMS.hall + Vector3(0, 0.2, -42)
		await _wait(0.5)
		await _check("abbey table", "hall")


## The twelve nights: --mission=6 --nights [--shots=dir/]. Each comes in its turn, holds its rule, and is kept at midnight.
class Twelve extends Towns:
	func _ready() -> void:
		add_child(lens)
		await _wait(5.0)
		p = main.player
		p.control = true
		p.immortal = true
		main.wilds._patrol = 1e9
		main.wilds._cry = 1e9
		p.quarry._next = 1e9
		Game.state.finds.append(Dog.KEY)
		Game.state.hour = 12.0
		_to(Vector3(-1500, 0, 80))
		await _wait(3.0)
		_tell("by day there is none", Nights.now() == -1)
		var points: int = Game.state.points
		var level: int = Game.state.level
		for i in 12:
			Game.state.hour = 24.0 * i + 21.2
			await _wait(1.2)
			var n := Nights.now()
			if i == 0:
				_tell("the first is announced", main.get_node("nights")._told == 0)
				await _shot("night_first")
			var right := false
			match i:
				0, 1, 2, 4, 5, 6, 8, 9, 11:
					right = true
				3:
					main.wilds._patrol = 0.5
					await _wait(1.5)
					right = is_equal_approx(main.wilds._patrol, 0.5)
					main.wilds._patrol = 1e9
				7:
					right = Rules.fetches("hide") > Rules.GOODS.hide.sells and main.wilds.town.plan({"off": 0.0, "job": "about", "post": [], "n": 3, "key": "x", "shop": ""})[0] != "bed"
				10:
					var xp: int = Game.state.xp
					var lv: int = Game.state.level
					Game.add_xp(10)
					right = Game.state.level > lv or Game.state.xp - xp >= 15
			Game.state.hour = 24.0 * i + 23.99
			var kept := await _until(func() -> bool: return Nights.kept() == i + 1, 6.0)
			var same := Nights.now() == n
			if i == 0:
				_tell("the dog is near: %s, %.0f m" % [main.dog.visible, main.dog.global_position.distance_to(p.global_position)], main.dog.visible)
				await _wait(4.5)
				_tell("the dog speaks", await _until(func() -> bool: return main.story._barking, 8.0))
				await _wait(1.0)
				await _shot("night_voice")
			Game.state.hour = 24.0 * (i + 1) + 7.0
			await _wait(0.7)
			_tell("%s: its turn, its rule, kept at midnight, over in the morning" % Nights.ALL[i][0], n == i and right and kept and same and Nights.now() == -1)
		_tell("twelve kept: %d skill points" % (Game.state.points - points - (Game.state.level - level)), Game.state.points - points - (Game.state.level - level) == 2)
		main.menu._entry["quests"] = "nights"
		main.menu.journal(Menu.TABS.find("Quests"))
		await _wait(0.6)
		await _shot("nights_page")
		# With everything known, no page is longer than the book
		for i in 12:
			Waysides.know("camp%d" % i)
		for i in Sheets.ALL.size():
			Game.state.finds.append("sheet%d" % i)
		Game.set_flag("board")
		main.menu.journal(Menu.TABS.find("Quests"))
		await _wait(0.5)
		var long := []
		var rows: Array = main.menu._root.find_children("*", "Button", true, false).filter(func(b: Node) -> bool: return b.has_meta("stays"))
		var tall := 0.0
		for k in rows.size():
			rows[k].grab_focus()
			await get_tree().process_frame
			await get_tree().process_frame
			var foot := 0.0
			for l: Control in main.menu._root.find_children("*", "Label", true, false):
				if l.is_visible_in_tree() and l.get_global_rect().position.x > rows[k].get_global_rect().end.x:
					foot = maxf(foot, l.get_global_rect().end.y)
			tall = maxf(tall, foot)
			if foot > 1080.0 - 40.0:
				long.append(rows[k].text)
			if rows[k].text in ["Bell shrines", "Singers in the evening", "Percht camps", "A tree for the house"]:
				await _shot("page_" + rows[k].text.get_slice(" ", 0))
		_tell("%d pages of the quest book fit the screen, the longest ends at %.0f: %s" % [rows.size(), tall, long], rows.size() > 15 and long.is_empty())
		main.menu.close()
		Game.leave()


## The waterfall: --mission=6 --veil [--night] [--still] [--film] --shots=dir/. Seen from everywhere, waded through, and what lies behind it. --still: only pictures.
class Veil extends Towns:
	func _ready() -> void:
		add_child(lens)
		await _wait(2.0)
		p = main.player
		p.control = true
		p.immortal = true
		p.quarry._next = 1e9
		main.wilds._patrol = 1e9
		main.wilds._cry = 1e9
		Game.state.hour = 22.0 if args.has("night") else float(args.get("hour", 12.5))
		main.story.air.set_mood("night" if args.has("night") else "day", 0.1)
		var land: Terrain = main.valley.terrain
		var on := func(t: float, s: float, up: float) -> Vector3:
			var q := Falls.at(t, s)
			return land.ground(q) + Vector3.UP * up
		_to(on.call(40.0, 2.0, 0.0))
		await _wait(3.0)
		_tell("he has heard of it", Falls.KEY in Game.state.known)
		p.visible = false
		for q: Array in [["lake", on.call(150, 24, 3.0), Falls.at(0, 0, 32), 50], ["mouth", on.call(43, 2, 1.7), Falls.at(0, 0, 14), 70], ["pool", on.call(19.5, -6, 1.7), Falls.at(3, 0, 2.6), 65], ["bed", on.call(16, 7.5, 1.7), Falls.at(11, 1, 0.2), 50],
			["brook", on.call(31, -3, 1.7), Falls.at(24, 0, 0.4), 60], ["behind", on.call(1.6, 4.4, 1.5), Falls.at(4.5, -4, 2.2), 75], ["ledge", on.call(-7, 6.4, 2.2), Falls.at(-13, 0, 46), 75], ["edge", on.call(-22, 5, 1.8), Falls.at(-14, 0, 68), 65],
			["ice", on.call(7, 9.5, 1.7), Falls.at(-1, 6, 8), 60], ["chest", on.call(4.4, 1.2, 1.5), Falls.at(1.9, -1.2, 1.3), 60]]:
			await _view(q[0], q[1], q[2], q[3])
		# What it costs the graphics card, seen from the pool
		var rid := get_viewport().get_viewport_rid()
		RenderingServer.viewport_set_measure_render_time(rid, true)
		lens.look_at_from_position(on.call(19.5, -6, 1.7), Falls.at(3, 0, 2.6))
		lens.make_current()
		for there: bool in [true, false, true, false]:
			main.wilds.falls.process_mode = Node.PROCESS_MODE_DISABLED
			main.wilds.falls.visible = there
			await _wait(1.0)
			var ms := 0.0
			for i in 60:
				await get_tree().process_frame
				ms += RenderingServer.viewport_get_measured_render_time_gpu(rid) / 60.0
			print("DUEL card: %.2f ms %s" % [ms, "with the water" if there else "without"])
		main.wilds.falls.process_mode = Node.PROCESS_MODE_INHERIT
		p.cam.make_current()
		p.visible = true
		if args.has("still"):
			Game.leave()
			return
		if args.has("film"):
			main.hud.offset = Vector2(9999, 0)
			p.visible = false
			lens.fov = 62
			lens.make_current()
			print("FILM ", Engine.get_frames_drawn())
			var from: Array = [on.call(52, 0, 1.9), on.call(36, -3, 1.7), on.call(21, -5.5, 1.5), on.call(12, -9.4, 1.9), on.call(4, -7.6, 1.7)]
			var to: Array = [Falls.at(0, 0, 26), Falls.at(0, 0, 14), Falls.at(6, 0, 2.5), Falls.at(6, 2, 0.8), Falls.at(4, 3, 2.6)]
			var secs := 0.0
			while secs < 15.0:
				var k := secs / 15.0 * 3.999
				var i := int(k)
				var f := k - i
				var mid := func(a: Array) -> Vector3: return (a[i] as Vector3).cubic_interpolate(a[i + 1], a[maxi(i - 1, 0)], a[mini(i + 2, 4)], f)
				lens.look_at_from_position(mid.call(from), mid.call(to))
				await get_tree().process_frame
				secs += get_process_delta_time()
			Game.leave()
			return
		# Up from the lake along the bank, through the pool, behind the water
		var deep := 0.0
		var wet := 0
		var stuck := 0
		for q: Vector2 in [Vector2(48, -3), Vector2(36, -3.5), Vector2(24, -4.5), Vector2(12, 0), Vector2(6, 7.5), Vector2(2.2, 3.4), Vector2(2.4, 0.6)]:
			var to := Falls.at(q.x, q.y)
			var left := 9.0
			while left > 0.0 and Vector2(to.x - p.global_position.x, to.z - p.global_position.z).length() > 0.9:
				var d := Vector2(to.x - p.global_position.x, to.z - p.global_position.z)
				p.yaw = lerp_angle(p.yaw, atan2(d.x, d.y) + PI, 0.2)
				p.bot = {"on": true, "sprint": false, "move": Vector2(0, -1)}
				await get_tree().physics_frame
				left -= get_physics_process_delta_time()
				deep = maxf(deep, land.depth(p.global_position))
				wet += int(p.surface() == "step_water")
			if left <= 0.0:
				stuck += 1
				print("STUCK before %s at %s" % [q, Falls.along(p.global_position)])
			if q == Vector2(12, 0):
				await _shot("wade")
		p.bot = {"on": true, "move": Vector2.ZERO}
		_tell("he can walk in, through the pool and behind the water", stuck == 0)
		_tell("the pool is waded: %.2f m deep at most, %d steps in water" % [deep, wet], deep > 0.4 and deep < 1.3 and wet > 60)
		_to(land.ground(Falls.at(Falls.CHEST.x + 1.3, Falls.CHEST.y + 0.4)))
		await _wait(0.8)
		await _shot("inside")
		_tell("the chest can be opened: %s" % main.story._spot.get("words", "nothing"), main.story._spot.get("words", "") == "Open the chest")
		var coins: int = Game.state.coins
		main.story.use_spot()
		await _wait(1.6)
		await _shot("opened")
		_tell("found: %d coins" % (Game.state.coins - coins), Waysides.found(Falls.KEY) and Game.state.coins > coins)
		Game.leave()


## The dog's body by itself, in every pose and coat: --mission=6 --kennel [--poses] [--coats] --shots=dir/.
class Kennel extends Towns:
	func _ready() -> void:
		add_child(lens)
		await _wait(2.0)
		p = main.player
		p.control = true
		p.immortal = true
		p.quarry._next = 1e9
		Game.state.hour = 11.0
		main.story.air.set_mood("day", 0.1)
		var g: Vector3 = main.valley.terrain.ground(Dog.grave() + Vector3(8, 0, 6))
		_to(g + Vector3(0, 0, -9))
		p.visible = false
		await _wait(2.0)
		var b := Paws.bred(main.dog.footing)
		main.add_child(b)
		b.global_position = g
		b.set_process(false)
		if args.has("poses"):
			for q: Array in [["stand", 0.0, 0, 0, 0], ["sit", 0.0, 1, 0, 0], ["sitwag", 0.0, 1, 0, 1], ["nose", 0.0, 0, 1, 0], ["wag", 0.0, 0, 0, 1], ["walk", 1.2, 0, 0, 0], ["trot", 3.0, 0, 0, 0], ["canter", 5.6, 0, 0, 0], ["gallop", 9.0, 0, 0, 0]]:
				b.sit = q[2]
				b.graze = q[3]
				b.wag = q[4]
				b.heed = Vector3.INF
				b.speed = q[1]
				b.global_position = g
				b.stand()
				var worst := 0.0
				for i in 150:
					b.global_position += Vector3(0, 0, q[1] / 60.0)
					b.global_position.y = main.valley.terrain.height(b.global_position.x, b.global_position.z)
					b.go(1.0 / 60.0)
					for l in b._legs.filter(func(o: Dictionary) -> bool: return o.down and i > 40):
						worst = maxf(worst, (b._at[l.names[4]] as Vector3 + (b._r[l.names[4]] as Basis) * (l.off as Vector3)).distance_to(b.global_transform.affine_inverse() * (l.at as Vector3)))
				print("DUEL %s: paws %.3f m from where they belong at worst" % [q[0], worst])
				for i in (4 if q[1] > 0.0 else 2):
					for n in (8 if q[1] > 0.0 else 1):
						b.global_position += Vector3(0, 0, q[1] / 60.0)
						b.go(1.0 / 60.0)
					var c: Vector3 = b.global_position + Vector3.UP * 0.42
					await _view("%s_%d" % [q[0], i], c + (Vector3(2.6, 0.25, 0.1) if q[1] > 0.0 or i == 0 else Vector3(1.0, 0.35, 2.1)), c, 36)
			b.speed = 0.0
			b.stand()
			b.pant = 1.0
			for i in 100:
				b.go(1.0 / 60.0)
		b.global_position = g
		b.stand()
		b.sit = 0.0
		b.graze = 0.0
		b.wag = 0.0
		for i in (Paws.COATS.size() if args.has("coats") else 1):
			b.dress(i)
			var f: Vector3 = b.point("head", Vector3(0, 0.71, 0.55))
			b.heed = f + Vector3(0.5, 0.2, 2.0)
			for n in 60:
				b.go(1.0 / 60.0)
			f = b.point("head", Vector3(0, 0.71, 0.55))
			await _view("coat_%d" % i, g + Vector3(1.75, 0.75, 1.35), g + Vector3(0, 0.40, 0), 36)
			await _view("card_%d" % i, g + Vector3(1.35, 0.70, 1.55), g + Vector3(0, 0.43, 0.05), 42)
			await _view("face_%d" % i, f + Vector3(0.36, 0.10, 0.62), f, 30)
		print("DUEL done")
		Game.leave()


## The dog: --mission=6 --dog [--shots=dir/]. He sits by the grave, takes meat, comes along, leads, warns, keeps out of a fight, waits at home.
class Hound extends Towns:
	func _ready() -> void:
		add_child(lens)
		await _wait(2.0)
		p = main.player
		p.control = true
		p.immortal = true
		main.wilds._patrol = 1e9
		main.wilds._cry = 1e9
		p.quarry._next = 1e9
		Game.state.hour = 10.0
		main.story.air.set_mood("day", 0.1)
		Game.state.finds.erase(Dog.KEY)
		var dog: Dog = main.dog
		var g := main.valley.terrain.ground(Dog.grave())
		_to(g + Vector3(6, 0, 6))
		await _wait(3.0)
		_tell("he sits by the grave: %.1f m from it" % dog.global_position.distance_to(g), dog.visible and dog.global_position.distance_to(g) < 2.5 and dog._sat > 0.9)
		p.visible = false
		var c := dog.global_position + Vector3.UP * 0.45
		for q: Array in [["dog_sits", 2.6, -1.5], ["dog_sits_face", 2.0, -0.5]]:
			await _view(q[0], c + dog._dir.rotated(Vector3.UP, q[2]) * q[1] + Vector3.UP * 0.35, c, 40)
		p.visible = true
		Game.state.goods.erase("venison")
		Game.state.goods["hare"] = 1
		_to(dog.global_position + Vector3(1.3, 0, 1.0))
		await _wait(1.0)
		_tell("he is offered meat: %s" % main.story._spot.get("words", "nothing"), main.story._spot.get("words", "").begins_with("Share"))
		main.story.use_spot()
		await _wait(2.5)
		_tell("he takes it and comes along", Dog.ours() and Game.state.goods.get("hare", 0) == 0)
		# At heel, over 60 metres
		var road: Array = main.valley.wide.plan.roads[3]
		var k := 40
		_to(Vector3(road[k][0], 0, road[k][1]))
		await _wait(3.0)
		var far := 0.0
		var sum := 0.0
		var n := 0
		var secs := 0.0
		dog._tired = {}
		p.bot = {"on": true, "sprint": false, "move": Vector2(0, -1)}
		while secs < 14.0 and k < road.size() - 1:
			var d := Vector2(road[k][0] - p.global_position.x, road[k][1] - p.global_position.z)
			if d.length() < 5.0:
				k += 1
				continue
			p.yaw = lerp_angle(p.yaw, atan2(d.x, d.y) + PI, 0.15)
			await get_tree().physics_frame
			secs += get_physics_process_delta_time()
			if secs > 4.0 and dog._heading == Vector3.INF:
				var gap := Dog._flat(dog.global_position - p.global_position).length()
				far = maxf(far, gap)
				sum += gap
				n += 1
			if absf(secs - 9.0) < 0.01 and args.has("shots"):
				await _shot("dog_heel")
		p.bot = {"on": true, "move": Vector2.ZERO}
		_tell("at heel: %.1f m on average, %.1f at most" % [sum / maxf(n, 1), far], n > 100 and sum / n < 3.5 and far < 9.0)
		var low := absf(dog.global_position.y - main.valley.terrain.height(dog.global_position.x, dog.global_position.z))
		_tell("the body is where he is: %.2f" % dog.body.global_position.distance_to(dog.global_position), dog.body.global_position.distance_to(dog.global_position) < 0.05)
		_tell("on the ground: %.2f" % low, low < 0.05)
		# He leads to a wagon that lies 45 metres off
		for i in Waysides.WAGONS.size():
			Game.state.finds.erase("wagon%d" % i)
		var w := main.valley.terrain.ground(Vector3(Waysides.WAGONS[0][0], 0, Waysides.WAGONS[0][1]))
		_to(w + Vector3(28, 0, 26))
		dog._tired = {}
		var leads := await _until(func() -> bool: return dog._goal_key == "wagon0" and dog._heading != Vector3.INF, 12.0)
		_tell("he has the scent: %s" % dog._goal_key, leads)
		if leads:
			var before := dog.global_position.distance_to(w)
			await _wait(6.0)
			await _shot("dog_leads")
			_tell("and runs ahead: %.0f m closer, %.0f m from him" % [before - dog.global_position.distance_to(w), dog.global_position.distance_to(p.global_position)], before - dog.global_position.distance_to(w) > 6.0 and dog.global_position.distance_to(p.global_position) < 24.0)
			_to(w + Vector3(3, 0, 3))
			await _wait(4.0)
			_tell("and stands by it: %.1f m" % dog.global_position.distance_to(w), dog.global_position.distance_to(w) < 6.0)
			Game.state.finds.append("wagon0")
			_tell("found: he comes back to heel", await _until(func() -> bool: return dog._heading == Vector3.INF or dog._goal_key != "wagon0", 3.0))
		# Danger
		var foe: Foe = main.wilds._spawn("dogtest", ["runner"], p.global_position + p.forward() * 30.0, 0.5)[0]
		dog._warned = 0.0
		_tell("he growls before anybody else knows", await _until(func() -> bool: return dog._warned > 0.0, 3.0) and not foe.awake)
		foe.awake = true
		foe.global_position = p.global_position + p.forward() * 3.0
		await _wait(7.0)
		_tell("he keeps out of the fight: %.0f m" % dog.global_position.distance_to(p.global_position), dog.global_position.distance_to(p.global_position) > 7.0 and foe.hp == foe.max_hp)
		main.wilds._leave("dogtest")
		await _wait(1.0)
		_tell("and is back afterwards", await _until(func() -> bool: return dog.global_position.distance_to(p.global_position) < 4.0, 9.0))
		await _wait(8.0)
		p.visible = false
		c = dog.global_position + Vector3.UP * 0.45
		await _view("dog_side", c + dog._dir.rotated(Vector3.UP, -1.4) * 2.6 + Vector3.UP * 0.35, c, 40)
		p.visible = true
		# At home
		dog.send(true)
		_to(Valley.HOME + Dog.DOOR + Vector3(0, 0, -5))
		await _wait(2.5)
		_tell("sent home he sits there: %.1f m from his place" % Dog._flat(dog.global_position - Valley.HOME - Dog.DOOR).length(), dog.visible and Dog._flat(dog.global_position - Valley.HOME - Dog.DOOR).length() < 1.0)
		p.visible = false
		c = dog.global_position + Vector3.UP * 0.6
		await _view("dog_home", c + Vector3(2.5, 1.2, -5.0), c + Vector3.UP * 0.5, 55)
		p.visible = true
		# Another coat, chosen with the pointer
		main.menu._entry["quests"] = "dog"
		main.menu.journal(Menu.TABS.find("Quests"))
		await _wait(0.6)
		for b: Button in main.menu._root.find_children("*", "Button", true, false):
			if b.text.strip_edges() == Paws.COATS[3][0]:
				for down: bool in [true, false]:
					var e := InputEventMouseButton.new()
					e.button_index = MOUSE_BUTTON_LEFT
					e.pressed = down
					e.position = b.get_viewport().get_screen_transform() * (b.get_global_transform_with_canvas() * (b.size / 2))
					e.global_position = e.position
					Input.parse_input_event(e)
					await _wait(0.1)
				break
		await _wait(0.6)
		await _shot("dog_page")
		_tell("he wears the coat that was clicked: %d" % Dog.coat(), Dog.coat() == 3 and dog.body.coat == 3)
		main.menu.close()
		await _wait(0.5)
		dog.send(false)
		_tell("and comes when he is called", await _until(func() -> bool: return dog.visible and dog.global_position.distance_to(p.global_position) < 5.0, 12.0))
		Game.leave()


## The notice boards: they stand free, each has work on it, and each kind of work is taken, done and paid with the pointer.
class Notices extends Towns:
	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(lens)
		await _wait(3.0)
		p = main.player
		p.control = true
		p.immortal = true
		main.wilds._patrol = 1e9
		main.wilds._cry = 1e9
		main.wilds.ways._next = 1e9
		p.quarry._next = 1e9
		Game.state.hour = 10.0
		var folk: Folk = main.wilds.folk
		var town: Town = main.wilds.town
		var m := main.menu
		town._quiet = 1e9
		var tight := []
		var poor := []
		var raids := 0
		for i: int in Jobs.PLACES:
			var at := Jobs.where(folk, i)
			var gap := INF
			for b: Array in folk.places()[i][6]:
				if b[0] != "fire":
					gap = minf(gap, Vector2(b[1] - at.x, b[2] - at.z).length() - (Town.HOUSES[b[0]][0] if Town.HOUSES.has(b[0]) else 0.6))
			if gap < 1.2:
				tight.append("%d: %.1f" % [i, gap])
			for day in 6:
				Game.state.hour = 10.0 + day * 24.0
				var list := Jobs.offers(folk, i)
				raids += int(list.size() == 3)
				for q: Dictionary in list:
					if q.pay < 10 or q.pay > 120 or q.get("time", 60.0) > 1400.0:
						poor.append([i, q.name, q.pay, q.get("time", 0)])
				if list != Jobs.offers(folk, i):
					poor.append([i, "not the same twice"])
		Game.state.hour = 10.0
		_tell("somebody is wanted on six boards", Wanted.ALL.all(func(w: Dictionary) -> bool: return not Wanted.at_board(folk, w.board).is_empty()))
		_tell("%d boards stand free %s" % [Jobs.PLACES.size(), tight], tight.is_empty())
		_tell("work on every board, a road to clear on %d of 66 %s" % [raids, ascii(str(poor))], poor.is_empty() and raids > 50)
		for i: int in Jobs.PLACES if args.has("all") else [0]:
			_to(main.valley.terrain.ground(folk._hearth(i)) + Vector3(3, 0, 3))
			await _until(func() -> bool: return town._place == i, 10.0)
			await _wait(3.0)
			var at := Jobs.where(folk, i)
			var out := (main.valley.terrain.ground(folk._hearth(i)) - at).normalized()
			p.visible = false
			await _view("board_%d" % i, at + out * 3.4 + out.cross(Vector3.UP) * 1.4 + Vector3.UP * 1.6, at + Vector3.UP * 1.3, 48)
			p.visible = true
		var i: int = 0
		var board := Jobs.where(folk, 0)
		var before := folk._hearth(0) - board
		before.y = 0.0
		var stand := board + before.normalized() * 1.2
		_to(stand)
		_tell("the board can be read", await _until(func() -> bool: return main.story._spot.get("words", "") == "Read the notices", 10.0))
		# A road to clear
		main.story.use_spot()
		await _wait(0.6)
		_tell("it opens", m.open == "board")
		await _shot("notices")
		await _point(_button(Wanted.ALL[0].name))
		await _wait(0.4)
		await _shot("notices_wanted")
		var pick := func(k: int) -> void:
			await _point(_button(Jobs.offers(folk, i)[k].name))
			var b := _button("Take this work")
			if b:
				await _point(b)
		var raid: Dictionary = Jobs.offers(folk, i)[0]
		await pick.call(0)
		await _wait(0.4)
		_tell("taken on: %s" % raid.name, Game.state.job.get("name", "") == raid.name and m.open == "" and Folk.step_of("job") == 0)
		_tell("it is on the compass", folk.marks().any(func(q: Array) -> bool: return (q[1].global_position if q[1] is Node3D else q[1]).distance_to(folk.place(raid.steps[0].at)) < 1.0))
		m.journal(2)
		await _wait(0.5)
		var row := _button(raid.name)
		_tell("and in the book", row != null)
		if row:
			await _point(row)
		await _shot("notices_book")
		m.close()
		var kept: Dictionary = JSON.parse_string(JSON.stringify({"job": Game.state.job, "step": 0}))
		var again := Jobs.sound(kept.job, kept.step)
		_tell("it survives a save", again.get("name", "") == raid.name and again.steps[0].at[0] is int and folk.place(again.steps[0].at).distance_to(folk.place(raid.steps[0].at)) < 0.1)
		_tell("a damaged one does not", Jobs.sound({"name": 3}, 0.0).is_empty() and Jobs.sound(kept.job.merged({"steps": [{"next": "x"}]}, true), 0.0).is_empty() and Jobs.sound({}, null).is_empty())
		_to(folk.place(raid.steps[0].at) + Vector3(60, 0, 0))
		_tell("they are there", await _until(func() -> bool: return main.wilds._live.has("task_job"), 12.0))
		await _wait(2.5)
		p.visible = false
		var there := folk.place(raid.steps[0].at)
		await _view("notices_raid", there + Vector3(7, 2.0, 7), there + Vector3.UP * 2.0, 60)
		p.visible = true
		for f: Variant in main.wilds._live.get("task_job", []):
			f.hurt(1e5)
		_tell("done: back to the board", await _until(func() -> bool: return Folk.step_of("job") == 1, 12.0))
		_to(stand)
		await _until(func() -> bool: return main.story._spot.get("words", "") == "Read the notices", 12.0)
		var coins: int = Game.state.coins
		m.board(i)
		await _wait(0.5)
		var pay := _button("Collect")
		_tell("the pay is ready", pay != null and not pay.disabled)
		if pay:
			await _point(pay)
		_tell("paid: %d coins" % (Game.state.coins - coins), Game.state.coins >= coins + raid.pay and Game.state.job.is_empty() and Jobs.done() == 1)
		await _shot("notices_paid")
		# Something to bring; giving it up needs a click on the button itself
		m.board(i)
		await _wait(0.4)
		var want: Dictionary = Jobs.offers(folk, i)[2]
		await pick.call(2)
		m.board(i)
		await _wait(0.4)
		await _point(_button(want.name))
		await _wait(0.2)
		await _point(_button(want.name))
		_tell("a second click on the row does not throw it away", not Game.state.job.is_empty())
		var kind: String = want.steps[0].bring
		if kind == "ore":
			Game.state.ore += want.steps[0].n
		else:
			Game.add_goods(Jobs.WANTS[kind][0], want.steps[0].n)
		coins = Game.state.coins
		m.board(i)
		await _wait(0.4)
		await _point(_button("Collect"))
		_tell("%s handed over and paid" % kind, Game.state.coins >= coins + want.pay and Folk.carried(kind) == 0 or kind == "ore" and Game.state.coins >= coins + want.pay)
		# A parcel, late
		var parcel: Dictionary = Jobs.offers(folk, i)[1]
		m.board(i)
		await _wait(0.4)
		await pick.call(1)
		_tell("a parcel for board %d, %d minutes" % [parcel.steps[0].board, parcel.time / 60.0], Jobs.left(Game.state.job) > 60.0 and not Jobs.due(i) and Jobs.due(parcel.steps[0].board))
		Game.state.time += 3000.0
		_tell("late it brings half", Jobs.pay(Game.state.job) == ceili(parcel.pay / 2.0))
		m.board(i)
		await _wait(0.4)
		await _point(_button("Give it up"))
		_tell("given up", Game.state.job.is_empty() and Folk.step_of("job") == -2)
		m.close()
		# A picture, by the keys
		var press := func(code: int, secs := 0.0) -> void:
			for down: bool in [true, false]:
				var e: InputEvent = InputEventKey.new() if code > 0 else InputEventMouseButton.new()
				if code > 0:
					e.physical_keycode = code
				else:
					e.button_index = -code
				e.pressed = down
				Input.parse_input_event(e)
				await _wait(maxf(secs, 0.1) if down else 0.1)
		p.yaw = 0.4
		await _wait(0.5)
		# The film about the pay comes first
		await _until(func() -> bool: return not main.hud.in_cinema() and p.control, 12.0)
		var eye := main.get_viewport().get_camera_3d()
		await press.call(KEY_P)
		_tell("P opens the camera, and the world stands still%s" % ("" if m.open == "photo" else ": %s, paused %s, cinema %s, control %s, state %s" % [m.open, get_tree().paused, main.hud.in_cinema(), p.control, p.state]), m.open == "photo" and get_tree().paused and not main.hud.visible)
		if m.open == "photo":
			var lens_: Camera3D = main.get_viewport().get_camera_3d()
			var was := lens_.global_position
			await press.call(KEY_A, 0.8)
			await press.call(KEY_SPACE, 0.3)
			_tell("it flies: %.1f m" % was.distance_to(lens_.global_position), was.distance_to(lens_.global_position) > 1.5)
			await press.call(KEY_1, 0.8)
			await _shot("photo_words")
			await press.call(-MOUSE_BUTTON_LEFT)
			await _wait(0.8)
			var file: String = m._camera.last
			var pic := Image.load_from_file(file) if FileAccess.file_exists(file) else null
			_tell("a picture is kept: %s" % file.get_file(), pic != null and pic.get_width() >= 640 and pic.get_size() == get_viewport().get_texture().get_image().get_size())
			if pic and args.has("shots"):
				pic.save_jpg(args.shots + "photo_kept.jpg", 0.9)
			if pic:
				DirAccess.remove_absolute(file)
			await press.call(KEY_ESCAPE)
		_tell("and back to the game", m.open == "" and main.get_viewport().get_camera_3d() == eye and main.hud.visible and not get_tree().paused)
		# The singers
		Game.state.hour = 18.2
		_to(stand + before.normalized() * 1.5)
		var sung := func() -> bool: return Waysides.found("carol0")
		_tell("they sing in the evening, and he hears a verse", await _until(sung, 70.0))
		await _wait(0.5)
		var mid: Vector3 = town._choir.mid
		var out := (main.valley.terrain.ground(folk._hearth(i)) - mid).normalized()
		p.visible = false
		await _view("carol", mid + out * 4.2 + Vector3.UP * 1.7, mid + Vector3.UP * 1.2, 50)
		await _view("carol_side", mid + out * 3.0 + out.cross(Vector3.UP) * 6.0 + Vector3.UP * 2.0, mid + Vector3.UP * 1.0, 50)
		p.visible = true
		# His own stove
		Game.state.hour = 20.0
		Game.state.mission = 5
		p.hp = 10.0
		_to(Valley.HOME + Vector3(1.4, 0, 0.2))
		p.global_position = Valley.HOME + Vector3(1.4, 0.2, 0.0)
		_tell("a place by the stove", await _until(func() -> bool: return main.story._spot.get("words", "") == "Lie down by the stove", 8.0))
		await _wait(3.0)
		main.story.use_spot()
		await _wait(0.5)
		await _shot("stove")
		main.story._worded.emit(0)
		_tell("slept until morning", await _until(func() -> bool: return absf(Town.hour() - 7.0) < 0.2 and p.control and p.hp > 50.0, 8.0))
		Game.leave()


class Outing extends Chase:
	var ways: Waysides

	func _to(x: float, z: float, look: Vector2) -> void:
		p.global_position = main.valley.terrain.ground(Vector3(x, 0, z)) + Vector3.UP * 0.2
		p.velocity = Vector3.ZERO
		p.enter("move")
		p.yaw = atan2(-(look.x - x), -(look.y - z))
		p.facing = p.yaw + PI
		p.pitch = -0.1

	## Uses what is offered here, if it is called that.
	func _use(words: String) -> bool:
		if not await _until(func() -> bool: return String(main.story._spot.get("words", "")).begins_with(words), 3.0):
			print("DUEL offered instead: ", main.story._spot.get("words", "nothing"))
			return false
		main.story.use_spot()
		await _wait(0.2)
		return true

	func _part(name_: String) -> bool:
		return not args.has("part") or name_ in args.part.split(",")

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		await _wait(3.0)
		p = main.player
		p.control = true
		p.immortal = true
		main.add_child(lens)
		ways = main.wilds.ways
		ways._next = 1e9
		p.quarry._next = 1e9
		p.quarry._wolves = 1e9
		Game.state.coins = 500
		Game.state.gear.append("hook")
		main.story.air.set_mood("day", 0.1)
		for name_: String in ["camp", "wagon", "trail", "wolf", "lake", "rink", "butts", "ride", "road"]:
			if _part(name_):
				await call("_do_" + name_)
				ways._next = 1e9
		Game.leave()

	func _do_camp() -> void:
		for i: int in ([int(args.at)] if args.has("at") else [0, 1, 5, 9, 11] if args.has("shots") else [1]):
			var c: Array = Waysides.CAMPS[i]
			# Nobody appears where he is looking, so he comes with his back to it
			_to(c[1] + 22.0, c[2] + 22.0, Vector2(c[1] + 44.0, c[2] + 44.0))
			var live := "far%d" % i
			p.hushed = false
			_tell("%s is manned: %s" % [c[0], ", ".join(c[3])], await _until(func() -> bool: return main.wilds._live.has(live), 9.0) and main.wilds._live[live].size() == c[3].size())
			for f: Foe in main.wilds._live.get(live, []):
				f.set_physics_process(false)
			await _wait(1.5)
			var mid := main.valley.terrain.ground(Vector3(c[1], 0, c[2]))
			await _view(mid + Vector3(13, 5.5, 13), mid + Vector3.UP * 1.2, "camp%d" % i, 55.0)
			if i == 1:
				_tell("it is on the map", Waysides.signs().any(func(s: Array) -> bool: return s[4] == c[0] and not s[3]))
				var points: int = Game.state.points
				for f: Foe in main.wilds._live.get(live, []).duplicate():
					f.set_physics_process(true)
					f.take(p, 9999.0, 10.0, {})
				_tell("cleared, and its chief was worth a point", await _until(func() -> bool: return Waysides.found("camp1"), 4.0) and Game.state.points == points + 1)
				await _wait(0.5)
				var a: float = c[4] - 0.5
				_to(mid.x + sin(a) * 4.3, mid.z + cos(a) * 4.3, Vector2(mid.x + sin(a) * 6.0, mid.z + cos(a) * 6.0))
				var had: int = Game.state.ore
				_tell("its chest can be opened, once", await _use("Open the chest") and Game.state.ore > had and Waysides.found("chest1"))
				await _wait(2.5)
				_tell("and not again", main.story._spot.is_empty())

	func _do_wagon() -> void:
		for i: int in ([int(args.at)] if args.has("at") else [0, 4, 8] if args.has("shots") else [0]):
			var w: Array = Waysides.WAGONS[i]
			var side := Vector2(cos(w[2]), -sin(w[2]))
			var at := Vector2(w[0], w[1])
			_to(at.x + side.x * 4.0, at.y + side.y * 4.0, at)
			await _wait(1.6)
			var mid := main.valley.terrain.ground(Vector3(at.x, 0, at.y))
			p.global_position -= Vector3(side.x, 0, side.y) * 9.0
			await _view(mid + Vector3(side.x * 6.0 + 2.0, 2.4, side.y * 6.0 + 2.0), mid + Vector3.UP * 0.8, "wagon%d" % i, 50.0)
			p.global_position += Vector3(side.x, 0, side.y) * 9.0
			_tell("the baggage and a letter", await _use("Look through") and Waysides.found("wagon%d" % i))
		var s: Array = Waysides.SEAMS[5]
		_to(s[0] + 1.4, s[1], Vector2(s[0], s[1]))
		var had: int = Game.state.ore
		_tell("silver in the rock, once", await _use("Break out") and await _until(func() -> bool: return 1005 in Game.state.chests, 6.0) and Game.state.ore == had + 2 and 1005 in Game.state.chests)
		await _wait(2.0)

	func _do_trail() -> void:
		for i in Waysides.TRAILS.size():
			if not args.has("shots") and i != 1:
				continue
			var q: Array = Waysides.TRAILS[i]
			var good := true
			for s in 3:
				var a: Array = q[1][s]
				var b: Array = q[1][s + 1]
				_to(a[0], a[1], Vector2(b[0], b[1]))
				p.pitch = -0.35
				await _wait(1.6)
				if s == 0:
					await _view(p.global_position + p.forward() * -1.0 + Vector3.UP * 2.2, p.global_position + p.forward() * 5.0, "trail%d" % i, 60.0)
				good = await _use("Look at the tracks") and good
				await _wait(0.8)
			_tell("%s: three signs read, %d prints lie in the snow" % [q[0], ways._prints.size()], good and ways._read[i] == 4 and ways._prints.size() > 20)
			var d: Array = q[1][3]
			var e: Array = q[1][4]
			_to(d[0], d[1], Vector2(d[0] * 2.0 - e[0], d[1] * 2.0 - e[1]))
			var there := func() -> bool: return p.quarry.beasts.any(func(o: Beast) -> bool: return o.kind == q[0])
			_tell("and it stands at the end of them", await _until(there, 5.0))
			for o: Beast in p.quarry.beasts.duplicate():
				if o.kind == q[0]:
					o.wound(9999.0)
					await _wait(1.0)
					p.global_position = o.global_position + Vector3(0.9, 0.3, -0.9)
					await _wait(0.5)
					await p.quarry._skin(o)
			_tell("its name is struck off", await _until(func() -> bool: return Waysides.found("trail%d" % i), 3.0))
			for o: Beast in p.quarry.beasts.duplicate():
				p.quarry._gone(o)
			await _wait(1.5)

	func _do_wolf() -> void:
		_to(-113, 2030, Vector2(-113, 2100))
		await _wait(2.5)
		p.immortal = false
		p.hp = p.max_hp
		var pack: Array = p.quarry.settle(["wolf", "wolf", "wolf"], p.global_position + p.forward() * 22.0)
		_tell("a pack of three", pack.size() == 3)
		var sprang := 0
		var at_once := 0
		var last := {}
		var taken := false
		for i in 60 * 16:
			await get_tree().physics_frame
			var now := pack.filter(func(o: Variant) -> bool: return is_instance_valid(o) and o.state == "spring").size()
			at_once = maxi(at_once, now)
			for o: Beast in pack:
				if o.state == "spring" and last.get(o, "") != "spring":
					sprang += 1
				last[o] = o.state
			if at_once and not taken and args.has("shots"):
				taken = true
				await _view(p.global_position + p.forward() * -3.5 + Vector3(1.5, 2.2, 0), pack[0].global_position.lerp(p.global_position, 0.5) + Vector3.UP * 0.5, "wolf_spring", 65.0)
			if i == 300:
				await _view(p.global_position + p.forward() * 11.0 + Vector3.UP * 2.0, p.global_position + Vector3.UP * 0.8, "wolf_ring", 60.0)
			if p.hp < p.max_hp * 0.35:
				p.hp = p.max_hp
		_tell("they come in one at a time: %d springs in 16 s, never more than %d together" % [sprang, at_once], sprang >= 2 and at_once == 1)
		_tell("and they do bite: %d of %d health left" % [p.hp, p.max_hp], p.hp < p.max_hp)
		_tell("he counts as fighting", p.fighting())
		pack[0].wound(999.0)
		pack[1].wound(999.0)
		await _wait(0.6)
		_tell("with two of them dead the third one runs", pack[2].state == "flee")
		p.immortal = true
		p.hp = p.max_hp
		for o: Beast in p.quarry.beasts.duplicate():
			p.quarry._gone(o)

	func _do_lake() -> void:
		var h: Array = Waysides.HOLES[8]
		var ice := main.valley.terrain
		_tell("every hole is in the ice", Waysides.HOLES.all(func(q: Array) -> bool: return ice.on_ice(ice.ground(Vector3(q[0], 0, q[1])) + Vector3.UP * 0.05)))
		_to(h[0] + 0.6, h[1] + 1.2, Vector2(h[0], h[1]))
		await _wait(2.0)
		_tell("a hole on the Karfels tarn", await _use("Fish through"))
		var a: Array = main.find_children("*", "Angling", true, false)
		_tell("in its own water: %s" % (str(a[0].water) if a else "none"), a.size() == 1 and a[0].water == 3)
		await _shot("lake_hole")
		if a:
			a[0].done.emit("")
		await _wait(1.0)
		p.bot = {}
		var seen := {}
		for w in 6:
			for i in 1500:
				var f := Angling.draw_fish(-1.0, w)
				seen.get_or_add(f, {})[w] = true
				if w > 0 and not Angling.WATERS[w].has(f):
					seen["wrong"] = f
		_tell("every kind can be caught somewhere, and none where it does not live: %d kinds" % seen.size(), seen.size() == Angling.FISH.size() and not seen.has("wrong"))
		var heavy := 0.0
		var sum := 0.0
		for i in 3000:
			var kg := Angling.weigh("pike")
			heavy = maxf(heavy, kg)
			sum += kg / 3000.0
		_tell("pike weigh %.1f kg on the average, at most %.1f" % [sum, heavy], sum < 7.0 and heavy > 14.0 and heavy <= 17.0)
		Game.state.records = {}
		main.wilds._weigh("huchen", 3)
		_tell("the first one goes into the book", Waysides.best("fish_huchen") >= 6.0)

	func _do_rink() -> void:
		var won := 0
		for i: int in ([int(args.at)] if args.has("at") else [2] if args.has("shots") else [1]):
			var r: Array = Waysides.RINKS[i]
			var dir := Vector2(sin(r[2]), cos(r[2]))
			_to(r[0] - dir.x * 1.0, r[1] - dir.y * 1.0, Vector2(r[0], r[1]) + dir * 10.0)
			await _wait(2.2)
			await _view(main.valley.terrain.ground(Vector3(r[0], 0, r[1])) + Vector3(-dir.x * 5.0 + 2.0, 2.6, -dir.y * 5.0 + 2.0), main.valley.terrain.ground(Vector3(r[0] + dir.x * 8.0, 0, r[1] + dir.y * 8.0)), "rink%d" % i, 55.0)
			var coins: int = Game.state.coins
			_tell("ice-stock is offered", await _use("Play at ice-stock"))
			if ways.contest == null:
				continue
			var c: Contest.Stock = ways.contest
			p.bot = {"on": true, "light": false}
			Engine.time_scale = 3.0
			var tm := 0.0
			var shots := 0
			var score := []
			while is_instance_valid(c) and not c._left and tm < 260.0:
				await get_tree().physics_frame
				tm += get_physics_process_delta_time()
				if not is_instance_valid(c):
					break
				score = c.score.duplicate()
				if c.state == "aim" and c._t > 0.5:
					# As somebody who has a good eye: straight at the block, a little short
					var to: Vector2 = c.things[0].p - Vector2(0, 0.95)
					c.aim = atan2(to.x, to.y)
					p.bot["light"] = true
				elif c.state == "charge":
					var to: Vector2 = c.things[0].p - Vector2(0, 0.95)
					var want := inverse_lerp(Contest.Stock.SLOW, Contest.Stock.FAST, Contest.Stock.pace(to.length() - 0.2))
					if c.power >= want and c._rise > 0.0:
						p.bot["light"] = false
						if shots == 0:
							await _shot("rink%d_aim" % i)
						shots += 1
				elif c.state == "run" and c._t > 2.0 and c._t < 2.05 and shots == 2:
					await _shot("rink%d_run" % i)
				elif c.state == "count" and c._t > 2.0 and c._t < 2.05:
					await _shot("rink%d_count" % i)
			p.bot = {}
			Engine.time_scale = 1.0
			await _wait(1.0)
			won += int(Waysides.found("rink%d" % i))
			_tell("a game of two rounds in %.0f s, %s, coins %d to %d" % [tm, str(score), coins, Game.state.coins], shots == 6 and ways.contest == null and p.control and p.state == "move")
		print("DUEL rinks won: ", won)
		var q := [{"who": 0, "p": Vector2(0, 22), "out": false}, {"who": 1, "p": Vector2(0, 21.5), "out": false}, {"who": 1, "p": Vector2(0.8, 22), "out": false}, {"who": 2, "p": Vector2(0, 23), "out": false}, {"who": 1, "p": Vector2(0, 22.1), "out": true}]
		_tell("points: three, and two for the second", Contest.Stock.points(q) == [5, 0])

	func _do_butts() -> void:
		for i: int in ([int(args.at)] if args.has("at") else [0, 1, 2] if args.has("shots") else [0]):
			var b: Array = Waysides.BUTTS[i]
			var dir := Vector2(sin(b[2]), cos(b[2]))
			_to(b[0] - dir.x * 0.5, b[1] - dir.y * 0.5, Vector2(b[0], b[1]) + dir * 40.0)
			p.pitch = 0.0
			await _wait(2.5)
			await _shot("butts%d" % i)
			var bolts := Game.count("bolt")
			_tell("a match is offered", await _use("Shoot at the butts"))
			if ways.contest == null:
				continue
			var c: Contest.Match = ways.contest
			var q := Contest.Match.stand(i, 2)
			var at: Vector3 = ways.at(q.x, q.y) + Vector3.UP * (Contest.Match.HIGH + 0.74)
			for s in 5:
				p.bot = {"aim": true, "on": true}
				await _wait(0.9)
				await _face(at)
				await _until(func() -> bool: return p.spanning() <= 0.0, 4.0)
				await _face(at)
				if s == 0:
					await _shot("butts%d_aim" % i)
				p._shoot()
				await _wait(1.3)
				if s == 0:
					await _shot("butts%d_hit" % i)
			p.bot = {}
			var sum := c.sum
			await _wait(3.4)
			_tell("five bolts at the far board: %d rings" % sum, sum > 60 and ways.contest == null)
			_tell("his own bolts are his own, the lent crossbow is given back", Game.count("bolt") == bolts and not Game.owns("crossbow"))
			if args.has("shots"):
				for f in 3:
					var g := Contest.Match.stand(i, f)
					var o: Vector3 = ways.at(g.x, g.y) + Vector3.UP * 1.3
					await _view(o - Vector3(dir.x, -0.1, dir.y) * 2.4, o, "butts%d_board%d" % [i, f], 45.0)

	func _do_ride() -> void:
		for i: int in ([int(args.at)] if args.has("at") else [0, 2] if args.has("shots") else [0]):
			var o := Waysides._post(i)
			_to(o.x, o.z, Vector2(o.x + 5.0, o.z))
			await _wait(2.5)
			await _view(p.global_position + Vector3(4.5, 1.9, 3.5), p.global_position + Vector3.UP * 1.2, "ride%d" % i, 55.0)
			var ok := await _use("Ride:")
			_tell("%s is offered" % Waysides.RIDES[i][0], ok)
			if not ok or ways.contest == null:
				continue
			var c: Contest.Ride = ways.contest
			var tm := 0.0
			p.bot = {"on": true, "sprint": true, "move": Vector2(0, -1)}
			Engine.time_scale = 2.0
			var way: Array = Waysides.road(Waysides.RIDES[i][1])
			var k: int = Waysides.RIDES[i][2]
			while is_instance_valid(c) and not c._left and tm < 170.0:
				await get_tree().physics_frame
				tm += get_physics_process_delta_time()
				var d := Vector2(way[k][0] - p.global_position.x, way[k][1] - p.global_position.z)
				if d.length() < 9.0 and k < way.size() - 1:
					k += 1
				p.yaw = lerp_angle(p.yaw, atan2(d.x, d.y) + PI, 0.12)
				if not is_instance_valid(c):
					break
				if absf(tm - 16.0) < 0.018:
					await _shot("ride%d_on" % i)
				if i > 0 and tm > 17.0:
					break
			p.bot = {}
			Engine.time_scale = 1.0
			if i == 0:
				_tell("to the last torches in %s, allowed for gold %s, for bronze %s" % [Contest.time(c.clock) if is_instance_valid(c) else Contest.time(Waysides.best("ride0")), Contest.time(Contest.Ride.allowed(1343.0, 0)), Contest.time(Contest.Ride.allowed(1343.0, 2))], Waysides.best("ride0") > 0.0)
			else:
				c.finish()
			await _wait(0.6)
			_tell("and over", ways.contest == null)
			if p.state == "ride":
				p.press_key("dodge")
				await _wait(0.8)
			if p.state == "ride":
				p._free()
				await _wait(0.8)

	func _do_road() -> void:
		var way: Array = Waysides.road(4)
		_to(way[60][0], way[60][1], Vector2(way[64][0], way[64][1]))
		await _wait(2.5)
		var spoke := 0
		for k: int in [0, 1, 2]:
			ways._next = 0.0
			ways._met = {}
			for q in Waysides.WANDERERS.size():
				if q != k:
					ways._met["w%d" % q] = true
			_to(way[60][0], way[60][1], Vector2(way[64][0], way[64][1]))
			p.yaw += PI
			p.flasks = 2
			var came := await _until(func() -> bool: return ways._who != null, 9.0)
			p.yaw += PI
			if not came:
				_tell("somebody is on the road", false)
				continue
			Game.state.goods["bread"] = 1
			Game.state.goods["ale"] = 1
			p.flasks = 2
			var met := await _until(func() -> bool: return ways._who.watch == p, 30.0 if k == 0 else 1.0)
			if not met:
				p.global_position = ways._who.global_position + ways._who.global_basis.z * 4.0 + Vector3.UP * 0.2
				met = await _until(func() -> bool: return is_instance_valid(ways._who) and ways._who.watch == p, 3.0)
			p.global_position = ways._who.global_position + ways._who.global_basis.z * 1.7 + Vector3.UP * 0.2
			await _wait(0.8)
			await _view(ways._who.global_position + ways._who.global_basis.z * 3.0 + ways._who.global_basis.x * 1.6 + Vector3.UP * 1.6, ways._who.global_position + Vector3.UP * 1.1, "road%d" % k, 45.0)
			var known: int = Game.state.known.size()
			var good := await _use("Give")
			spoke += int(good and Game.state.known.size() == known + 2)
			ways._gone()
			await _wait(0.5)
		_tell("%d of 3 on the road were helped and told of a place" % spoke, spoke == 3)


## Hunting and fishing, from the shop to the fire: --mission=6 --chase [--shots=dir/]
class Chase extends Duel:
	var lens := Camera3D.new()

	func _view(from: Vector3, to: Vector3, name_: String, wide := 40.0) -> void:
		if not args.has("shots"):
			return
		lens.fov = wide
		lens.look_at_from_position(from, to)
		lens.make_current()
		main.hud.offset = Vector2(9999, 0)
		await _wait(0.12)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg(args.shots + name_ + ".jpg", 0.9)
		main.hud.offset = Vector2.ZERO
		p.cam.make_current()

	func _shot(name_: String) -> void:
		if args.has("shots"):
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg(args.shots + name_ + ".jpg", 0.9)

	func _herd(kinds: Array, far: float) -> Beast:
		var q := p.quarry
		for b: Beast in q.beasts.duplicate():
			q._gone(b)
		var h := q.settle(kinds, p.global_position + p.forward() * far)
		q._next = 1e9
		return h[0]

	## The same flight many times over: whoever is chased gets away, whatever stands behind him.
	func _flights(c: Vector3) -> void:
		var short := []
		for i in 24:
			p.global_position = c + Vector3.UP * 0.2
			p.facing = i * TAU / 24.0
			await _wait(0.1)
			var b := _herd(["hind", "hind"], 12.0)
			b._bolt_off()
			b.herd[-1]._bolt_off()
			var was := b.global_position.distance_to(p.global_position)
			var trace := []
			for n in 10:
				await _wait(0.15)
				trace.append((b.global_position - p.global_position).snapped(Vector3.ONE * 0.1))
			if b.global_position.distance_to(p.global_position) < was + 5.0:
				short.append(i)
				print("FLIGHT %d from %.0f m: %s" % [i, was, trace])
		_tell("they get away in every direction, but for %s" % [short], short.is_empty())

	func _face(at: Vector3) -> void:
		for i in 12:
			var d := at - p.cam.global_position
			p.yaw = atan2(-d.x, -d.z)
			p.pitch = atan2(d.y, Vector2(d.x, d.z).length())
			await get_tree().physics_frame

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		await _wait(3.0)
		p = main.player
		p.control = true
		p.immortal = true
		main.add_child(lens)
		Game.state.coins = 300
		p.quarry._next = 1e9
		_tell("no crossbow, no aiming", not p.can_aim())
		_tell("bought: crossbow, bolts, hook", Game.buy("crossbow") and Game.buy("bolt") and Game.buy("hook") and not Game.buy("hook") and Game.count("bolt") == 6)
		# A clearing without anyone in it
		for f in get_tree().get_nodes_in_group("fighters"):
			if f is Foe:
				f.queue_free()
		var land := main.valley
		var c: Vector3 = main.wilds._holes_at[1].lerp(Vector3(330, 0.03, 20), 0.25)
		if args.has("flights"):
			await _flights(c)
			# The horse stands on the ice, too, and not on the bottom of the lake
			var m := main.mare
			m.dress()
			m.visible = true
			m.global_position = land.terrain.ground(c)
			_tell("the bottom lies %.2f m under the ice, the hooves %.2f m over it" % [m.global_position.y - land.terrain.height(c.x, c.z), m.body.ground.call(c.x, c.z) - m.global_position.y], absf(m.body.ground.call(c.x, c.z) - m.global_position.y) < 0.01)
			await _wait(1.0)
			await _view(m.global_position + Vector3(3.6, 1.3, 1.0), m.global_position + Vector3.UP * 0.8, "mare_ice", 50.0)
			_tell("done", true)
			get_tree().quit()
			return
		p.global_position = c + Vector3.UP * 0.2
		p.facing = 0.0
		p.yaw = PI
		await _wait(1.0)
		await _wait(5.0)
		# Ears
		var b := _herd(["hind", "hind", "stag"], 20.0)
		await _wait(3.0)
		_tell("a man who stands still at 20 m frightens nobody", b.state == "graze" and b.fear < 0.1)
		for k: String in (Array(args.looks.split(",")) if args.get("looks", "") is String and args.looks.length() > 1 else ["wolf", "grimm", "embers", "hubertus", "widow"]) if args.has("looks") else ["hind", "stag", "fox", "hare"]:
			b = _herd([k], 9.0)
			b.set_physics_process(false)
			b._speed = 0.0
			b._graze = 0.0
			b.global_basis = Basis(Vector3.UP, PI / 2)
			b._dir = -b.global_basis.z
			b._step(0.001)
			var at := b.global_position
			var s: float = b.data.tall
			await _view(at + Vector3(-1.2, 1.05, -2.3) * maxf(s, 0.3), at + Vector3.UP * s * 0.95, k + "_stand", 50.0)
			await _view(at + Vector3(-1.75, 1.6, -0.75) * maxf(s, 0.2), at + Vector3(-0.75, 1.55, 0) * s, k + "_face", 34.0)
			if k in ["wolf", "grimm", "fox", "embers"]:
				# The head: from the side, from half in front, from in front
				var o: Vector3 = b._skin.global_transform * Vector3(0, b.data.look.eye.y - 0.015, -b.data.look.eye.z - 0.03)
				var g: float = b.data.get("grow", 1.0)
				for q: Array in [["side", Vector3(1, 0.05, 0)], ["half", Vector3(0.75, 0.15, -0.8)], ["front", Vector3(0.05, 0.05, -1)]]:
					await _view(o + b._skin.global_basis.orthonormalized() * (q[1] as Vector3).normalized() * 0.75 * g, o, "%s_%s" % [k, q[0]], 24.0)
			b._graze = 1.0
			b._step(0.001)
			await _view(at + Vector3(-0.6, 0.9, -2.6) * maxf(s, 0.3), at + Vector3.UP * s * 0.7, k + "_graze", 50.0)
			if k != "hare":
				b._graze = 0.0
				b._pace = 2.0
				b._speed = 0.0
				for q: float in [0.6, 3.6]:
					b._beat = q
					b._say("beat", q)
					b._say("pace", 2.0)
					b._say("graze", 0.0)
					await _view(at + Vector3(0.1, 0.9, -2.7) * maxf(s, 0.3), at + Vector3.UP * s * 0.8, "%s_run_%d" % [k, int(q)], 50.0)
		if args.has("looks"):
			Game.leave()
			return
		# The marksman's musket lies along his line of sight, too
		var foe := _foe("marksman", 0, 6, true)
		foe._retire = 0.0
		# Only while he aims: walking, he carries it across his body
		var level := []
		for q in 200:
			if level.size() == 8:
				break
			await _wait(0.05)
			if foe.person.current in ["shoot_idle", "shoot"]:
				level.append(foe.weapon.global_basis.y.normalized().dot(foe.forward()))
		_tell("a musket points at somebody, not at the sky", level.size() == 8 and level.min() > 0.9)
		await _view(foe.global_position + Vector3(1.8, 1.5, -1.6), foe.global_position + Vector3.UP * 1.3, "marksman", 50.0)
		foe.queue_free()
		await _until(func() -> bool: return p.state == "move", 3.0)
		await _wait(0.6)
		# What the sight lies on is what the bolt meets, whichever way the animal stands
		var quiver_full: int = Game.count("bolt")
		var felled := []
		p.bot = {"aim": true}
		for i in 8:
			b = _herd(["hind"], 15.0)
			b.set_physics_process(false)
			b.global_basis = Basis(Vector3.UP, p.yaw + i * TAU / 8.0)
			p._span = 0.0
			await _wait(0.3)
			await _face(b.heart())
			p.press_key("light")
			await _wait(0.6)
			felled.append(not b.alive())
			Game.state.goods["bolt"] = quiver_full
		_tell("aimed bolts fell %d of 8 hinds, however they stand %s" % [felled.count(true), felled], felled.count(false) == 0)
		Game.state.goods["bolt"] = quiver_full
		p.bot = {}
		p._span = 0.0
		await _wait(0.6)
		# The crossbow
		b = _herd(["hind"], 15.0)
		p.bot = {"aim": true}
		await _wait(0.7)
		_tell("he stands and aims, the axe is put away", p.state == "aim" and p._bow.visible and not p.weapon.visible)
		b.set_physics_process(false)
		await _face(b.heart())
		await _shot("aim")
		await _view(p.global_position + Vector3(1.5, 1.5, 1.6), p.global_position + Vector3(0, 1.3, 0.2), "bowman", 45.0)
		p.press_key("light")
		await _wait(0.8)
		_tell("one bolt fells what has not noticed him", not b.alive() and Game.count("bolt") == 5)
		b.set_physics_process(true)
		await _shot("spanning")
		await _wait(1.2)
		await _view(b.global_position + Vector3(1.6, 1.3, -2.2), b.global_position + Vector3.UP * 0.2, "fallen", 48.0)
		p.press_key("light")
		await _wait(0.1)
		_tell("the bow must be spanned first", Game.count("bolt") == 5 or p.spanning() > 0.9)
		p.bot = {}
		await _wait(0.4)
		_tell("and the axe is back in his hand", p.state == "move" and p.weapon.visible and not p._bow.visible)
		p.global_position = b.global_position + Vector3(0.9, 0.3, -0.9)
		await _wait(0.4)
		_tell("it can be skinned", main.story._spot.get("words", "") == "Skin the deer")
		var bolts := Game.count("bolt")
		await p.quarry._skin(b)
		await _wait(0.2)
		_tell("a hide, two pieces of meat, and the bolt back", Game.count("hide") == 1 and Game.count("venison") == 2 and Game.count("bolt") == bolts + 1)
		p.enter("move")
		# The thrown axe
		p.global_position = c + Vector3.UP * 0.2
		p.facing = 0.0
		await _wait(0.4)
		b = _herd(["stag"], 11.0)
		b.set_physics_process(false)
		await _face(b.heart())
		p.strike(Rules.HURL)
		await _wait(1.6)
		_tell("the thrown axe brings down a stag", not b.alive() and p.weapon.visible)
		# Flight
		b = _herd(["hind", "hind"], 16.0)
		p.bot = {"sprint": true, "move": Vector2(0, 1)}
		var other: Beast = b.herd[-1]
		for i in 240:
			p._pace = p.forward() * 7.0
			p.velocity = p.forward() * 7.0
			await get_tree().physics_frame
			if b.state == "flee":
				break
		_tell("whoever runs at them sees them run, all of them", b.state == "flee" and other.state == "flee")
		p.bot = {}
		var was := b.global_position.distance_to(p.global_position)
		await _wait(1.5)
		_tell("and they are faster: %.0f m, then %.0f m" % [was, b.global_position.distance_to(p.global_position)], b.global_position.distance_to(p.global_position) > was + 5.0)
		await _view(b.global_position + b.global_basis.x * 6.0 + Vector3.UP * 1.5, b.global_position + Vector3.UP * 0.8, "flight", 50.0)
		# The fight with a fish, by somebody who lets go in time and by somebody who does not
		var landed := []
		var broke := 0
		for f: String in Angling.FISH:
			var n := 0
			for wise: bool in [true, false]:
				for i in 20:
					var deep: float = Angling.FISH[f].deep
					var full := deep
					var strain := 0.3
					var pull := 0.0
					var reel := true
					var tm := randf() * 10.0
					for s in 60 * 90:
						tm += 1.0 / 60.0
						var run := smoothstep(0.15, 0.75, sin(tm * 1.35 + sin(tm * 0.53) * 1.7) * 0.5 + 0.5)
						pull = lerpf(pull, Angling.FISH[f].pull * (0.22 + 0.78 * run) * (1.0 if deep > 2.0 else 0.8), 0.095)
						if wise:
							reel = strain < (0.72 if reel else 0.25)
						var now := Angling.fight(deep, strain, pull, reel, 1.0 / 60.0)
						deep = minf(now[0], full + 4.0)
						strain = maxf(now[1], 0.0)
						if deep <= 0.0 or strain >= 1.0:
							break
					if wise:
						n += int(deep <= 0.0)
					else:
						broke += int(strain >= 1.0)
			landed.append(n)
		_tell("who lets go in time lands %s of 20 of each fish" % [landed], landed.all(func(n: int) -> bool: return n >= 18))
		_tell("who only pulls breaks the line %d times of %d" % [broke, 20 * Angling.FISH.size()], broke > 10 * Angling.FISH.size())
		var kinds := {}
		for i in 400:
			var f := Angling.draw_fish()
			kinds[f] = kinds.get(f, 0) + 1
		_tell("what bites: %s" % [kinds], kinds.get("char", 0) > kinds.get("pike", 0) and kinds.get("waller", 0) < 20)
		# On the ice
		var w := main.wilds
		_tell("six holes in the ice", w._holes_at.size() == 6 and w._holes_at.all(func(h: Vector3) -> bool: return land.terrain.height(h.x, h.z) < -0.2))
		p.global_position = w._holes_at[1] + Vector3(1.4, 0.3, 0.2)
		await _wait(1.2)
		_tell("the prompt at the hole", main.story._spot.get("words", "") == "Fish through the ice")
		await _view(w._holes_at[1] + Vector3(0.9, 1.3, 0.9), w._holes_at[1], "hole", 45.0)
		var fish := func() -> int:
			var n := 0
			for f: String in Angling.FISH:
				n += Game.count(f)
			return n
		p.bot = {"light": false}
		w._fish(w._holes_at[1])
		var end := Time.get_ticks_msec() + 70000
		Engine.time_scale = 3.0
		var seen := false
		while Time.get_ticks_msec() < end and fish.call() == 0:
			var a: Angling = main.find_children("*", "Angling", true, false)[0] if not main.find_children("*", "Angling", true, false).is_empty() else null
			if a:
				p.bot["light"] = a.state == "bite" or a.state == "fight" and a.strain < (0.7 if p.bot["light"] else 0.3)
				if a.state == "fight" and a.deep < a._full * 0.6 and not seen:
					seen = true
					Engine.time_scale = 1.0
					await _wait(0.3)
					await _shot("fishing")
					await _view(p.global_position + Vector3(1.9, 1.2, 1.9), p.global_position + Vector3(0, 0.6, 0), "angler", 45.0)
					Engine.time_scale = 3.0
			await get_tree().process_frame
		Engine.time_scale = 1.0
		_tell("a fish is landed", fish.call() > 0)
		var e := InputEventAction.new()
		e.action = "dodge"
		e.pressed = true
		await _wait(0.8)
		Input.parse_input_event(e)
		await _wait(1.0)
		p.bot = {}
		_tell("he gets up again", p.control and p.state == "move" and not w._angling)
		# Fire and market
		_tell("no fire on the ice", not w.by_fire())
		Game.state.shrines = [0]
		var s: Array = land.land.shrines[0]
		p.global_position = land.terrain.ground(Vector3(s[1] + 2.5, 0, s[3] + 2.5)) + Vector3.UP * 0.2
		await _wait(0.5)
		_tell("a rung bell has one", w.by_fire())
		Game.cook("venison")
		_tell("raw meat becomes a meal, and the meal can be eaten", Game.count("venison") == 1 and Game.count("roast") == 1 and p.consume("roast") and Game.boon("hp") >= 35.0)
		var had: int = Game.state.coins
		Game.sell("hide")
		_tell("a hide becomes coins", Game.state.coins == had + Rules.fetches("hide") and Game.count("hide") == 0)
		Game.state.goods = {"venison": 2, "pike": 1, "fox": 1, "antlers": 1, "bolt": 4}
		for who: String in ["ottilie", "peddler"]:
			main.menu.shop(who)
			await _wait(0.6)
			await _shot("sell_" + who)
		main.menu.journal(3)
		await _wait(0.6)
		await _shot("bags")
		main.menu.close()
		_tell("and the night goes on", not get_tree().paused)
		Game.leave()


## The games for coins: their rules, their fairness, and one of each played to the end: --mission=6 --table [--shots=dir/]
class Table extends Duel:
	var t: Tavern

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		await _wait(3.0)
		p = main.player
		_rules()
		_odds()
		_morris()
		Game.state.coins = 500
		for g: String in Tavern.GAMES:
			await _play(g)
		_tell("and the night goes on", not get_tree().paused)
		Game.leave()

	func _rules() -> void:
		var good := true
		for q: Array in [[[1], 100], [[5], 50], [[2], 0], [[1, 1, 1], 1000], [[4, 4, 4], 400], [[4, 4, 4, 4], 800], [[2, 2, 2, 5], 250], [[1, 2, 3, 4, 5], 500], [[2, 3, 4, 5, 6], 750], [[1, 2, 3, 4, 5, 6], 1500], [[1, 2, 3, 4, 5, 5], 550], [[1, 5, 3], 0], [[6, 6, 6, 6, 6, 6], 4800], [[], 0]]:
			if Tavern.SixBones.worth(q[0]) != q[1]:
				good = false
				print("worth of ", q[0], " is ", Tavern.SixBones.worth(q[0]), ", not ", q[1])
		_tell("every throw is worth what the rules say", good)
		var full := {}
		var fall := func(n: int) -> int: return Tavern.House.fall(n, full)
		_tell("an empty room takes a coin, a full one gives it", fall.call(9) == -1 and fall.call(9) == 1 and full[9] == 0)
		_tell("four has no room", fall.call(4) == 0)
		_tell("the wedding only takes", fall.call(7) == -1 and fall.call(7) == -1 and full[7] == 2)
		_tell("the pig leaves the wedding its coins, the king does not", fall.call(5) == -1 and fall.call(2) == 1 and full[7] == 2 and fall.call(12) == 2 and full[7] == 0)

	## Both sides think alike here, so whoever begins should win about half the games.
	func _odds() -> void:
		var won := 0
		var turns := 0
		for i in 60:
			var have := [0, 0]
			var s := 0
			while have.max() < Tavern.SixBones.GOAL:
				var turn := 0
				var n := 6
				while true:
					var c := Tavern.SixBones.choose(range(n).map(func(_i: int) -> int: return randi_range(1, 6)), turn, have[s])
					if c.is_empty():
						turn = 0
						break
					turn += c[1]
					n -= c[0].size()
					if n == 0:
						n = 6
					if not c[2]:
						break
				have[s] += turn
				s = 1 - s
				turns += 1
			won += int(have[0] >= Tavern.SixBones.GOAL)
		_tell("Six Bones is fair: whoever begins wins %d of 60, in %.1f turns each" % [won, turns / 120.0], won > 18 and won < 50)

	func _morris() -> void:
		var M := Tavern.Mill
		var b := []
		b.resize(24)
		b.fill(0)
		_tell("nine men's morris: 24 places to begin with, 16 lines", M.moves(b, 1, 9).size() == 24 and M.rows.size() == 16 and M.near.all(func(n: Array) -> bool: return n.size() in [2, 3, 4]))
		b[0] = 1
		b[1] = 1
		b[10] = 2
		b[13] = 2
		var l := M.moves(b, 1, 7).filter(func(m: Array) -> bool: return m[1] == 2)
		_tell("three in a row take one of the others", l.size() == 2 and l.all(func(m: Array) -> bool: return m[2] in [10, 13]))
		_tell("the other side stops a mill", M.think(b, 2, [7, 7])[1] == 2)
		# Against somebody who moves without looking, and never one move outside the rules
		var won := 0
		var slow := 0
		for g in 3:
			b.fill(0)
			var hands := [9, 9]
			var s := 1
			for i in 160:
				var all := M.moves(b, s, hands[s - 1])
				if hands[s - 1] == 0 and b.count(s) < 3 or all.is_empty():
					won += int(s == 1)
					break
				var at := Time.get_ticks_msec()
				var m: Array = all.pick_random() if s == 1 else M.think(b, 2, hands)
				slow = maxi(slow, Time.get_ticks_msec() - at)
				if not m in all:
					_tell("a move outside the rules: %s" % [m], false)
				b = M.apply(b, m, s)
				hands[s - 1] = maxi(hands[s - 1] - 1, 0)
				s = 3 - s
			await get_tree().process_frame
		_tell("the other side beats a careless player %d times of 3; its longest thought took %d ms" % [won, slow], won >= 2 and slow < 700)

	func _shot(file: String) -> void:
		if args.has("shots"):
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg(args.shots + file + ".jpg", 0.9)

	## Answers whatever the table asks, as a hurried guest would, until the money has moved.
	func _play(game: String) -> void:
		var m := main.menu
		var who: String = {"mill": "korbinian"}.get(game, "ottilie")
		m.shop(who)
		await _wait(0.4)
		m.table(game, who)
		await _wait(1.0)
		await _shot(game + "_0")
		t = m.find_children("*", "Tavern", true, false)[0]
		var before: int = Game.state.coins + t.purse()
		_tell("%s: a table, a view and a price" % game, m.open == "table" and not _buttons(t.side).is_empty())
		Engine.time_scale = 6.0
		# The rules, by the key and by the button, and out of them again without leaving the table
		var foot := _button("How to play")
		_tell("%s: a button for the rules" % game, foot != null)
		t.help()
		await _wait(0.4)
		await _shot(game + "_help")
		_tell("%s: the rules fit on the page" % game, t._help.get_combined_minimum_size().y <= t.size.y + 1.0 and t._help.is_ancestor_of(t.get_viewport().gui_get_focus_owner()))
		var esc := InputEventAction.new()
		esc.action = "ui_cancel"
		esc.pressed = true
		Input.parse_input_event(esc)
		await _wait(0.3)
		_tell("%s: back at the table" % game, t._help == null and m.open == "table" and t.get_viewport().gui_get_focus_owner() != null)
		var n := 0
		var begun := false
		var end := Time.get_ticks_msec() + 45000
		while Time.get_ticks_msec() < end:
			await _wait(0.02)
			if not is_instance_valid(t):
				break
			if begun and t.stake == 0 and game != "house" or game == "house" and n > 24:
				break
			var spots := _buttons(t._over)
			var b := _buttons(t.side)
			if not spots.is_empty() and (b.is_empty() or b[0].disabled or b[0].text == "Another piece"):
				spots.pick_random().pressed.emit()
			elif not b.is_empty() and not b[0].disabled:
				b[mini(1, b.size() - 1) if game == "bones" and begun and randf() < 0.5 else 0].pressed.emit()
				begun = true
			else:
				continue
			n += 1
			if n in [4, 13, 22]:
				Engine.time_scale = 1.0
				await _wait(1.4)
				await _shot("%s_%d" % [game, n])
				Engine.time_scale = 6.0
		Engine.time_scale = 1.0
		_tell("%s: played to the end in %d answers" % [game, n], Time.get_ticks_msec() < end)
		await _wait(0.5)
		await _shot(game + "_end")
		var lies := 0
		if game == "house":
			for r: int in t.rooms:
				lies += t.rooms[r].size() * 1
		_tell("%s: no coin is made and none is lost (%d, %d)" % [game, before, Game.state.coins + t.purse() + lies], before == Game.state.coins + t.purse() + lies)
		m.close()
		await _wait(0.4)

	func _buttons(c: Control) -> Array:
		return c.get_children().filter(func(q: Node) -> bool: return q is Button)


## Every technique, struck once at someone it is made for: --mission=6 --duel [--shots=dir/]
class Duel extends Node:
	var main: Main
	var args: Dictionary
	var p: Player

	func _button(words: String) -> Button:
		for b: Button in main.menu.find_children("*", "Button", true, false):
			if b.is_visible_in_tree() and b.text.contains(words):
				return b
		return null

	## With the pointer, as a player does: over the rows to the button, not straight to it.
	func _point(b: Button, click := true) -> void:
		await _point_at(b.get_global_transform_with_canvas() * (b.size / 2.0), click)

	func _point_at(to: Vector2, click := true) -> void:
		var k := get_viewport().get_screen_transform()
		var from := _pointer
		for i in range(1, 13):
			var e := InputEventMouseMotion.new()
			e.position = k * from.lerp(to, i / 12.0)
			e.global_position = e.position
			Input.parse_input_event(e)
			await get_tree().process_frame
		_pointer = to
		if not click:
			return
		for down: bool in [true, false]:
			var e := InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_LEFT
			e.pressed = down
			e.position = k * to
			e.global_position = e.position
			Input.parse_input_event(e)
			await get_tree().process_frame
			await get_tree().process_frame
		await _wait(0.25)

	var _pointer := Vector2(400, 300)

	func _tell(what: String, good: bool) -> void:
		print("DUEL %s: %s" % ["ok" if good else "FAIL", what])

	func _wait(sec: float) -> void:
		await get_tree().create_timer(sec, true, false, true).timeout

	func _until(f: Callable, sec := 2.0) -> bool:
		var left := sec
		while left > 0.0 and not f.call():
			left -= get_process_delta_time()
			await get_tree().process_frame
		return f.call()

	## From the side, so that the pose shows.
	func _look(name_: String) -> void:
		if args.has("shots"):
			var side := p.forward().cross(Vector3.UP)
			var lens := Camera3D.new()
			main.add_child(lens)
			lens.fov = 45
			lens.look_at_from_position(p.global_position + side * 4.6 + p.forward() * 0.9 + Vector3.UP * 1.7, p.global_position + p.forward() * 0.9 + Vector3.UP * 1.0)
			lens.make_current()
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg(args.shots + name_ + ".jpg", 0.85)
			p.cam.make_current()
			lens.queue_free()

	func _foe(kind: String, x: float, z: float, free := false) -> Foe:
		var f := Foe.spawn(main, kind, main.valley.terrain.ground(p.global_position + Vector3(x, 0, -z)) + Vector3.UP * 0.1, 0.0)
		main.story.adopt(f)
		f.max_hp = 900.0
		f.hp = 900.0
		f.awake = true
		f.target = p
		# Stands ready and does not strike
		f._retire = 1e6
		f.set_physics_process(free)
		return f

	func _over(foes: Array) -> void:
		await _until(func() -> bool: return p.state == "move" and not p._thrown, 3.0)
		for f: Foe in foes:
			if is_instance_valid(f):
				f.queue_free()
		p.lock = null
		p.stamina = p.max_stamina()
		p._riposte = 0.0
		await _wait(0.3)

	func _chain(n: int) -> void:
		for i in n:
			p.press_key("light")
			await _until(func() -> bool: return p.state == "attack" and p.move.get("chain", 0) == i + 1)
			await _until(func() -> bool: return p.t > p._hit[1])
		p.press_key("heavy")
		await _until(func() -> bool: return p.state == "attack" and not p.move.has("chain"))

	func _ready() -> void:
		await _wait(2.5)
		p = main.player
		main.story.busy = true
		p.global_position = main.story.g(-414, 130) + Vector3.UP * 0.2
		p.control = true
		p.immortal = true
		p.yaw = 0.0
		p.facing = PI
		await _wait(4.0)
		var f := _foe("shield", 0, 1.9)
		p.lock = f
		await _chain(1)
		_tell("one blow and a heavy one is the hook", p.move == Rules.FINISHERS[0] or p.move.get("open", false))
		await _until(func() -> bool: return f._open > 0.0)
		await _look("hook")
		_tell("it tears the shield aside", f._open > 0.0 and f.state == "stagger")
		await _over([f])
		var ring := [_foe("runner", 0, 1.8), _foe("runner", 1.6, -0.8), _foe("runner", -1.6, -0.8)]
		p.lock = ring[0]
		await _chain(2)
		await _until(func() -> bool: return p.t > p._hit[0])
		await _look("reap")
		await _until(func() -> bool: return p.t > p._hit[1] + 0.06)
		_tell("two and a heavy one throw down all round", ring.all(func(o: Foe) -> bool: return o.state in ["down", "broken"]))
		await _over(ring)
		f = _foe("brute", 0, 2.2)
		p.lock = f
		await _chain(3)
		var was := f.posture
		await _until(func() -> bool: return p.t > p._hit[0])
		await _look("split")
		await _until(func() -> bool: return p.t > p._hit[1])
		_tell("three and a heavy one split a brute's guard, %d of %d" % [f.posture - was, f.max_posture], f.posture - was > 40.0 or f.state == "broken")
		await _over([f])
		f = _foe("reaver", 0, 4.0)
		p.lock = f
		p.bot = {"on": true, "move": Vector2(0, -1)}
		p.press_key("dodge")
		await _until(func() -> bool: return p.state == "roll")
		await _wait(0.3)
		p.press_key("light")
		await _until(func() -> bool: return p.state == "attack")
		_tell("out of a roll comes the rising cut", p.move.anim == "thrust")
		await _until(func() -> bool: return p.t > p._hit[1])
		await _look("cut")
		_tell("and it arrives", f.hp < 900.0 or f._caught > 0)
		p.bot = {}
		await _over([f])
		# Away from him, to either side and past him: a parry out of the dodge faces him and turns the blow
		for way: Vector2 in [Vector2(0, 1), Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1)]:
			f = _foe("reaver", 0, 2.6)
			p.lock = f
			p.bot = {"on": true, "move": way}
			p.press_key("dodge")
			await _until(func() -> bool: return p.state == "roll")
			await _until(func() -> bool: return p.t > 0.3)
			var turned := absf(angle_difference(p.facing, atan2(f.global_position.x - p.global_position.x, f.global_position.z - p.global_position.z)))
			p.press_key("parry")
			await _until(func() -> bool: return p.state == "parry", 0.6)
			p._iframes = 0.0
			var d := f.global_position - p.global_position
			var off := absf(angle_difference(p.facing, atan2(d.x, d.z)))
			var got_ := p.take(f, 20.0, {})
			await _wait(0.2)
			var body := absf(angle_difference(p.person.rotation.y, atan2(d.x, d.z)))
			_tell("dodge %s, then parry: from %.0f to %.0f degrees off him, the body %.0f, %s" % [way, rad_to_deg(turned), rad_to_deg(off), rad_to_deg(body), got_], off < 0.05 and body < 0.35 and got_ == "parried")
			await _look("dodge_parry")
			p.bot = {}
			await _over([f])
		f = _foe("reaver", 0, 2.0)
		p.lock = f
		p.bot = {"on": true, "parry": true}
		p.press_key("parry")
		await _until(func() -> bool: return p.state == "guard")
		await _wait(0.3)
		await _look("guard")
		var hp := p.hp
		var got := p.take(f, 20.0, {})
		_tell("behind the axe a blow costs breath, not blood", got == "blocked" and p.hp > hp - 5.0 and p.stamina < p.max_stamina())
		_tell("but a red one goes through", p.take(f, 20.0, {"hard": true}) == "hit")
		p.bot = {}
		await _over([f])
		f = _foe("reaver", 0, 1.9)
		p.lock = f
		f.strike(f.data.moves[2])
		p.bot = {"on": true, "parry": true}
		p.press_key("parry")
		await _until(func() -> bool: return p.state == "guard")
		p.press_key("light")
		await _until(func() -> bool: return f.state == "stagger")
		await _look("shove")
		_tell("a shove stops the blow", f.state == "stagger")
		p.bot = {}
		await _over([f])
		f = _foe("marksman", 1.0, 11.0)
		p.lock = f
		f._begin(f.data.moves[0])
		p.bot = {"on": true, "parry": true}
		p.press_key("parry")
		await _until(func() -> bool: return p.state == "guard")
		p.press_key("heavy")
		await _until(func() -> bool: return p._thrown)
		await _wait(0.12)
		await _look("hurl")
		await _until(func() -> bool: return f.hp < 900.0)
		_tell("a thrown axe finds the marksman and spoils his aim", f.hp < 900.0 and f.state == "stagger")
		p.bot = {}
		await _until(func() -> bool: return not p._thrown)
		_tell("and comes back to the hand", not p._thrown and p.weapon.visible)
		await _over([f])
		f = _foe("reaver", 0, 7.5)
		p.lock = f
		p.bot = {"on": true, "move": Vector2(0, -1), "sprint": true}
		await _wait(0.45)
		p.press_key("heavy")
		await _until(func() -> bool: return p.state == "attack")
		p.bot = {}
		_tell("at a run the heavy blow is a leap", p.move.anim == "leap")
		await _until(func() -> bool: return p.t > p._hit[0] - 0.3)
		await _look("leap")
		await _until(func() -> bool: return p.t > p._hit[1])
		_tell("and it lands", f.hp < 900.0)
		await _over([f])
		# What the skill tree unlocks
		Game.state.skills.append_array(["b7", "b8", "b9", "w7", "r7", "w9"])
		ring = [_foe("runner", 0, 1.9), _foe("reaver", 1.7, -0.8), _foe("reaver", -1.7, -0.8)]
		p.lock = ring[0]
		# Someone broken open would be executed instead
		for o: Foe in ring:
			o.max_posture = 900.0
		await _chain(4)
		_tell("four and a heavy one is the mill", p.move.has("again"))
		await _until(func() -> bool: return p.move.get("knock", false))
		await _until(func() -> bool: return p.t > p._hit[0])
		await _look("mill")
		await _until(func() -> bool: return p.t > p._hit[1] + 0.06)
		_tell("it goes round twice and throws them down", ring.all(func(o: Foe) -> bool: return o.state in ["down", "broken"]))
		await _over(ring)
		ring = [_foe("runner", 0, 1.9), _foe("runner", 0, -1.7)]
		p.lock = ring[0]
		p._riposte = 1.0
		p.press_key("heavy")
		await _until(func() -> bool: return p.state == "attack")
		await _until(func() -> bool: return p.t > p._hit[1] + 0.06)
		await _look("answer")
		_tell("a heavy answer to a parry throws down all round: %s" % [ring.map(func(o: Foe) -> String: return "%s %.1f m" % [o.state, p.flat_to(o)])], ring.all(func(o: Foe) -> bool: return o.state in ["down", "broken"]))
		await _over(ring)
		ring = [_foe("reaver", 0, 8.0), _foe("reaver", 4.0, 11.0)]
		p.lock = ring[0]
		p.bot = {"on": true, "parry": true}
		p.press_key("parry")
		await _until(func() -> bool: return p.state == "guard")
		p.press_key("heavy")
		await _until(func() -> bool: return ring[0].hp < 900.0)
		_tell("cold iron freezes whoever it hits", ring[0].frozen > 0.0)
		await _until(func() -> bool: return ring[1].hp < 900.0)
		_tell("and the axe leaps on to a second", ring[1].hp < 900.0)
		p.bot = {}
		await _over(ring)
		f = _foe("reaver", 0, 6.0)
		p.lock = f
		p.bot = {"on": true, "move": Vector2(0, -1), "sprint": true}
		await _wait(0.45)
		p.press_key("parry")
		await _until(func() -> bool: return p.state == "attack")
		p.bot = {}
		await _until(func() -> bool: return f.state in ["down", "broken"], 1.0)
		await _look("ram")
		_tell("at a run the shoulder throws him down, %.1f m off, %s after %s" % [p.flat_to(f), f.state, p.move.anim], f.state in ["down", "broken"])
		await _over([f])
		# Light blows alone against someone who can guard
		f = _foe("gravekeeper", 0, 2.0, true)
		p.lock = f
		var held := 0
		for i in 14:
			p.press_key("light")
			var c := f._caught
			await _wait(0.45)
			held += 1 if f._caught > c else 0
			if f._queue == 0 or f.state == "attack":
				held += 1
				break
		_tell("the same quick blows over and over are caught", held > 0)
		await _over([f])
		var slipped := false
		for i in 5:
			f = _foe("runner", 0, 2.2, true)
			p.lock = f
			p.bot = {"on": true, "heavy": true}
			p.press_key("heavy")
			await _until(func() -> bool: return f.state == "evade", 1.0)
			slipped = slipped or f.state == "evade"
			if f.state == "evade":
				await _wait(0.12)
				await _look("evade")
			p.bot = {}
			await _over([f])
			if slipped:
				break
		_tell("a runner rolls out from under a charged blow", slipped)
		get_tree().quit()


## The same fights at any difficulty, played by the bot: how long they last and what they cost. --mission=9 --brawl --level=1
class Brawl extends Node:
	var main: Main
	var args: Dictionary
	const FIGHTS := [["runner", "runner", "runner"], ["reaver", "reaver", "runner"], ["shield", "marksman", "runner"], ["gravekeeper", "gravekeeper"], ["brute", "runner", "runner"], ["shield", "reaver", "reaver", "runner", "ringer", "marksman"], ["carver"], ["reiss"]]

	func _ready() -> void:
		await get_tree().create_timer(4.0).timeout
		var p := main.player
		main.story.busy = true
		p.control = true
		var bot := Bot.new()
		bot.p = p
		add_child(bot)
		var at := main.story.g(-414, 130) + Vector3.UP * 0.2
		var rounds := int(args.get("rounds", "2"))
		for list: Array in FIGHTS:
			var fell := 0
			var time := 0.0
			var lost := 0.0
			var drunk := 0
			var caught := 0
			# How they press him: blows begun, the time between them, how many strike at once, and how many begin out of his sight
			var blows := 0
			var at_once := 0
			var blind := 0
			var quiet := 0.0
			for n in rounds:
				if not p.alive():
					p.hp = p.max_hp
					p.enter("move")
				p.rest()
				p.wrath = 0.0
				p.global_position = at
				var foes := []
				for i in list.size():
					var a := PI + (i - (list.size() - 1) / 2.0) * 0.5
					var f := Foe.spawn(main, list[i], main.valley.terrain.ground(at + Vector3(sin(a), 0, cos(a)) * 11.0) + Vector3.UP * 0.1, a + PI)
					foes.append(f)
					f.wake()
				var full := p.full_flasks()
				var was := p.hp
				var t := 0.0
				var busy := {}
				while p.alive() and t < 90.0 and foes.any(func(f: Variant) -> bool: return is_instance_valid(f) and f.alive()):
					await get_tree().physics_frame
					t += get_physics_process_delta_time()
					lost += maxf(was - p.hp, 0.0)
					was = p.hp
					var now := 0
					for f: Variant in foes:
						var hits: bool = is_instance_valid(f) and f.alive() and f.state == "attack" and f.target == p
						now += int(hits)
						if hits and not busy.get(f, false):
							blows += 1
							blind += int(not Foe._on_screen(f))
						busy[f] = hits
					at_once = maxi(at_once, now)
					if now == 0:
						quiet += get_physics_process_delta_time()
				time += t
				drunk += full - p.flasks
				fell += 0 if p.alive() else 1
				for f: Variant in foes:
					if is_instance_valid(f):
						caught += f._caught
						f.queue_free()
				await get_tree().create_timer(0.5).timeout
			print("BRAWL level %d %s: %.0f s, lost %.0f of %.0f, flasks %.1f, fell %d of %d" % [Game.settings.difficulty, " ".join(list), time / rounds, lost / rounds, p.max_hp, float(drunk) / rounds, fell, rounds])
			print("BRAWL level %d %s: a blow every %.1f s, %d at once, %d of %d from out of sight, nobody striking %.0f%% of the time" % [Game.settings.difficulty, " ".join(list), time / maxi(blows, 1), at_once, blind, blows, 100.0 * quiet / maxf(time, 0.1)])
		print("BRAWL level %d bot %s" % [Game.settings.difficulty, bot.stats])
		get_tree().quit()


## Does everything lie on the ground? --rest [--part=still,loose] [--old] [--at=site]
## still: every thing of every place and farm is set down and measured against the land; loose: goes there and lets things fall.
class Rest extends Towns:
	## What has a footing of its own under it, or stands in the ground.
	const DEEP := ["torch", "fire"]
	var _low := {}

	## The undermost points of a mesh, a few hundred of them, and how high it is above its zero.
	func _feet(mesh: Mesh) -> PackedVector3Array:
		if not _low.has(mesh):
			var v := mesh.get_faces()
			var box := mesh.get_aabb()
			var cells := {}
			for q in v:
				var c := Vector2i(((q.x - box.position.x) / box.size.x * 6.0) as int, ((q.z - box.position.z) / box.size.z * 6.0) as int)
				if not cells.has(c) or cells[c].y > q.y:
					cells[c] = q
			_low[mesh] = PackedVector3Array(cells.values())
		return _low[mesh]

	## How far the thing is off the ground at its nearest point, how far its undermost edge hangs at the worst side, and how much of its height is under the snow.
	func _measure(n: Node3D) -> Array:
		var land := main.valley.terrain
		var near := INF
		var edge := -INF
		var base := INF
		var top := -INF
		var mid := 0.0
		var count := 0
		for m: MeshInstance3D in ([n] if n is MeshInstance3D else []) + n.find_children("*", "MeshInstance3D", true, false):
			var box := m.mesh.get_aabb()
			for q in _feet(m.mesh):
				var p := m.global_transform * q
				var y := land.height(p.x, p.z)
				near = minf(near, p.y - y)
				if q.y < box.position.y + minf(box.size.y * 0.1, 0.12):
					edge = maxf(edge, p.y - y)
				mid += y
				count += 1
			var all := m.global_transform * box
			base = minf(base, all.position.y)
			top = maxf(top, all.end.y)
		return [near, edge, clampf((mid / maxi(count, 1) - base) / maxf(top - base, 0.01), 0.0, 2.0)]

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(lens)
		await _wait(3.0)
		p = main.player
		p.control = true
		p.immortal = true
		main.wilds._patrol = 1e9
		main.wilds._cry = 1e9
		main.wilds.ways._next = 1e9
		p.quarry._next = 1e9
		p.quarry._wolves = 1e9
		Game.state.hour = 11.0
		var parts: String = args.get("part", "still,loose")
		if "still" in parts:
			await _still()
		if "loose" in parts:
			await _fall()
		if "sweep" in parts:
			await _sweep()
		if "here" in parts:
			await _wait(9.0)
			for b in Loose.all:
				print("REST here: %s fell %.2f, still %s, put back %d, at %s" % [b.get_child(1).name, b._home.origin.y - b.global_position.y, b.sleeping or b.freeze, b._tries, b.global_position])
			await _view("here", p.global_position + Vector3(0, 2.4, 3.0), p.global_position + Vector3(0, 0.8, -4.0))
		if "old" in parts:
			await _journey_of_old()
		if "rooms" in parts:
			await _cellars()
		if "shove" in parts:
			await _shove()
		if "break" in parts:
			await _break_things()
		if "turns" in parts:
			await _boss_turns()
		Game.leave()

	func _still() -> void:
		var wide: Wide = main.valley.wide
		var by := {}
		var t := Time.get_ticks_msec()
		for i in wide.sites.size():
			var root := Node3D.new()
			main.add_child(root)
			for b: Array in wide.sites[i][6]:
				if b[0] in DEEP or Loose.KINDS.has(b[0]):
					continue
				var before := root.get_child_count()
				wide._put(b, root)
				var q := _measure(root.get_child(before))
				var r: Array = by.get_or_add(b[0], [0, 0, 0, 0, -INF, "", 0.0, ""])
				r[0] += 1
				r[1] += int(q[0] > 0.03)
				r[2] += int(q[1] > 0.15)
				r[3] += int(q[2] > 0.6)
				if q[1] > r[4]:
					r[4] = q[1]
					r[5] = "%d (%.0f, %.0f)" % [i, b[1], b[2]]
				if q[2] > r[6]:
					r[6] = q[2]
					r[7] = "%d (%.0f, %.0f)" % [i, b[1], b[2]]
			root.free()
			if Time.get_ticks_msec() - t > 30:
				await get_tree().process_frame
				t = Time.get_ticks_msec()
		for k: String in by:
			var r: Array = by[k]
			print("REST %-22s %4d: %d in the air, %d with an edge > 15 cm up (worst %.2f at %s), %d over 60%% under (worst %.2f at %s)" % [k, r[0], r[1], r[2], r[4], r[5], r[3], r[6], r[7]])

	func _fall() -> void:
		var wide: Wide = main.valley.wide
		var sites: Array = [int(args.at)] if args.has("at") else [0, 6, 3, 14, 30, 36, 60, 140, 300, 700]
		for i: int in sites:
			var q: Array = wide.sites[i]
			_to(main.valley.terrain.ground(Vector3(q[1] + 4.0, 0, q[3] + 4.0)))
			await _wait(7.0)
			var n := 0
			var up := 0
			var tipped := 0
			var awake := 0
			var back := 0
			var far := 0.0
			for b in Loose.all:
				if b.global_position.distance_to(p.global_position) > Loose.NEAR - 5.0:
					continue
				n += 1
				awake += int(not b.sleeping and not b.freeze)
				back += int(b._tries > 0)
				tipped += int(b.global_basis.y.y < 0.8)
				far = maxf(far, b.global_position.distance_to(b._home.origin))
				var s: CollisionShape3D = b.get_child(0)
				var half: float = s.shape.height / 2.0 if s.shape is CylinderShape3D else s.shape.size.y / 2.0
				var from := s.global_position
				var hit := main.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 4.0, 1, [b.get_rid()]))
				var gap: float = INF if hit.is_empty() else from.y - hit.position.y - half
				if gap > 0.12 and b.global_basis.y.y > 0.8:
					up += 1
					print("REST in the air: %s %.2f at site %d %s, %.2f over the ground, home %s, tries %d, still %s" % [b.get_child(1).name, gap, i, b.global_position, b.global_position.y - main.valley.terrain.ground(b.global_position).y, b._home.origin, b._tries, b.sleeping or b.freeze])
			_tell("site %d: %d loose, %d in the air, %d tipped, %d put back, %d still awake, moved %.2f at most" % [i, n, up, tipped, back, awake, far], up == 0)
			if args.has("shots"):
				var c := main.valley.terrain.ground(Vector3(q[1], 0, q[3]))
				await _view("rest%d" % i, c + Vector3(26, 13, 26), c + Vector3.UP * 1.5)
				if args.has("high"):
					await _view("high%d" % i, c + Vector3(62, 52, 62), c, 62.0)
					var way := main.valley.terrain.ground(p.global_position)
					await _view("eye%d" % i, way + Vector3(0, 1.75, 0), c + Vector3(0, 2.5, 0) + (c - way) * 2.0, 70.0)

	## Goes to places of every sort and looks at everything that is drawn there: what touches belongs together, and every such heap must touch the ground.
	func _sweep() -> void:
		var spots := {}
		var land: Dictionary = main.valley.land
		if args.get("of", "valley") == "valley":
			for q: Array in [[0, 306], [-10, 330], [20, 296], [40, 600], [66, 588], [0, 250], [0, 180], [-40, 420]]:
				spots["valley %d %d" % q] = Vector2(q[0], q[1])
			if args.has("only"):
				spots = {"only": Vector2(float(args.only.split(",")[0]), float(args.only.split(",")[1]))}
				land = {"camps": [], "shrines": []}
			for i in mini(land.camps.size(), 6):
				spots["valley camp %d" % i] = Vector2(land.camps[i][1], land.camps[i][3])
			for i in land.shrines.size():
				spots["bell %d" % i] = Vector2(land.shrines[i][1], land.shrines[i][3])
		elif args.of == "sites":
			var by := {}
			var wide: Wide = main.valley.wide
			for i in range(0, wide.sites.size(), 7):
				var kind: String = wide.sites[i][5]
				if by.get(kind, 0) < 1 and (hash(kind) % 2 == 0) == args.has("half"):
					by[kind] = by.get(kind, 0) + 1
					spots["%s %d" % [kind, i]] = Vector2(wide.sites[i][1], wide.sites[i][3])
		else:
			var rows: Array = JSON.parse_string(FileAccess.get_file_as_string("res://assets/land/country.json"))
			var by := {}
			for q: Array in rows:
				if by.get(q[2], 0) < 2:
					by[q[2]] = by.get(q[2], 0) + 1
					spots["country %s %d" % [q[2], by[q[2]]]] = Vector2(q[0], q[1])
			if args.has("half"):
				spots.clear()
			for i: int in [0, 3, 14, 20]:
				spots["camp %d" % i] = Vector2(Waysides.CAMPS[i][1], Waysides.CAMPS[i][2])
			for i: int in Stable.YARDS:
				if spots.size() < 20:
					spots["stable %d" % i] = Vector2(Stable.YARDS[i][0], Stable.YARDS[i][1])
			for i: int in [5, 21, 30]:
				spots["carter %d" % i] = Vector2(Carter.STOPS[i][0], Carter.STOPS[i][1])
		var seen := {}
		for k: String in spots:
			_to(main.valley.terrain.ground(Vector3(spots[k].x + 3.0, 0, spots[k].y + 3.0)))
			await _wait(2.6)
			var old := seen.size()
			_hanging(k, seen)
			if seen.size() > old:
				var last: Vector3 = seen.values()[-1]
				await _view("hang%d" % seen.size(), last + Vector3(3.2, 1.6, 3.2), last)
		_tell("%d places looked at, %d things in the air" % [spots.size(), seen.size()], seen.is_empty())

	func _hanging(where: String, seen: Dictionary) -> void:
		var land := main.valley.terrain
		var boxes: Array[AABB] = []
		var who: Array[MeshInstance3D] = []
		var stack: Array[Node] = [main]
		while not stack.is_empty():
			var n: Node = stack.pop_back()
			if n is Person or n is Fighter or n is Actor or n is Fire or n is Terrain or n is Beast or n is Steed or n is Skeleton3D or n is Camera3D or n is CanvasLayer or n is GPUParticles3D or n.name == "leaf" or n is Node3D and not n.visible:
				continue
			stack.append_array(n.get_children())
			var m := n as MeshInstance3D
			if m and m.mesh and m.get_aabb().size.length() < 60.0 and m.global_position.distance_to(p.global_position) < 48.0:
				boxes.append(m.global_transform * m.mesh.get_aabb())
				who.append(m)
		var held := []
		for i in boxes.size():
			var b := boxes[i]
			var gap := INF
			for x: float in [0.0, 0.5, 1.0]:
				for z: float in [0.0, 0.5, 1.0]:
					gap = minf(gap, b.position.y - land.ground(Vector3(b.position.x + b.size.x * x, 0, b.position.z + b.size.z * z)).y)
			held.append(gap < 0.05)
		var more := true
		while more:
			more = false
			for i in boxes.size():
				if not held[i]:
					for j in boxes.size():
						if held[j] and boxes[i].grow(0.04).intersects(boxes[j]):
							held[i] = true
							more = true
							break
		for i in boxes.size():
			var at := boxes[i].get_center()
			var key := "%.0f %.0f %.0f" % [at.x, at.y, at.z]
			if not held[i] and not seen.has(key):
				seen[key] = at
				print("REST hangs: %s: %s size %s at %s, %.2f over the ground" % [where, main.get_path_to(who[i]), boxes[i].size, at, boxes[i].position.y - land.ground(at).y])

	## Every boss is brought to his change by a blow: the scene comes, he says his line, and the fight goes on. The second time it is short.
	func _boss_turns() -> void:
		var story: Director = main.story
		var o := main.valley.terrain.ground(Vector3(main.valley.wide.sites[0][1], 0, main.valley.wide.sites[0][3]))
		var only: Array = args.kinds.split(",") if args.has("kinds") else Director.TURNS.keys()
		var says := {"krampus": ["krampus", "You fight like a man who wants to lose."], "saint": ["saint", "Kneel, child. It is so much quicker when they kneel."], "yourself": ["soldier", "You know all of these. I taught you every one."],
			"korbinian_masked": ["matthias", "Korbinian! You made this axe! You know this axe!"], "voss_masked": ["voss", "Do you know what a hungry village sounds like? It does not sound like anything!"]}
		for kind: String in only:
			for again in 2:
				_to(o)
				await _wait(1.0)
				var f := story.boss(kind, main.valley.terrain.ground(o + Vector3(0, 0, -3.0)))
				if says.has(kind):
					f.phase_changed.connect(func(_n: int) -> void: story.bark(says[kind][0], says[kind][1]))
				p.lock = f
				await _wait(1.0)
				var at: float = f._turns[0]
				f.hp = f.max_hp * at + 1.0
				f.posture = 0.0
				f.state = "stagger"
				f._stun = 0.2
				f.take(p, 6.0, 0.0, {"heavy": true})
				_tell("%s changes at %.2f of his life" % [kind, at], f.phase >= 1 and story._turning)
				var began := Time.get_ticks_msec()
				await _wait(1.6)
				_tell("%s: the scene is on" % kind, main.hud.in_cinema() and Foe.film)
				if again == 0:
					await _shot("turn_%s_0" % kind)
				var had := p.hp
				var loose := false
				while story._turning and Time.get_ticks_msec() - began < 30000:
					await get_tree().process_frame
					if not loose and again == 0 and f.has_node("Turned"):
						loose = true
						await _wait(0.12)
						await _shot("turn_%s_1" % kind)
						await _wait(1.6)
						await _shot("turn_%s_2" % kind)
				_tell("%s: over after %.1f s, he fights again, %.1f m off; %s, locked %s, %.0f of %.0f, speed %.2f" % [kind, (Time.get_ticks_msec() - began) / 1000.0, p.flat_to(f), p.state, p.lock == f, p.hp, had, Engine.time_scale], not main.hud.in_cinema() and not Foe.film and p.control and p.state == "move" and p.lock == f and p.hp >= had and Engine.time_scale == 1.0)
				await _wait(2.5)
				_tell("%s moves on by himself: %s" % [kind, f.state], f.alive() and (f.state != "move" or f.person.current != "broken"))
				main.hud.boss = null
				f.queue_free()
				await _wait(0.4)
		# One the story spares: the finisher is the end of it, whatever still hits him
		_to(o)
		var last := story.boss("beak_mother", main.valley.terrain.ground(o + Vector3(0, 0, -2.4)))
		last.spare = true
		last.phase = 9
		await _wait(0.5)
		last.hp = 1.0
		last.take(p, 50.0, 0.0, {})
		_tell("spared, she is broken: %s, %.0f" % [last.state, last.hp], last.state == "broken" and last.hp == 1.0)
		p.press_key("light")
		await _until(func() -> bool: return last.state == "held", 8.0)
		_tell("the finisher ends it: %s" % last.state, last.state == "held")
		last.take(p, 50.0, 500.0, {"heavy": true})
		last.burn(50.0)
		last.stagger(0.5)
		_tell("late blows and fire change nothing: %s, %.0f" % [last.state, last.hp], last.state == "held" and last.hp == 1.0)
		last.queue_free()

	## Each kind is struck, as often as it stands it, by the real key; a fence as well, and once by a club from above.
	func _break_things() -> void:
		var o := main.valley.terrain.ground(Vector3(main.valley.wide.sites[0][1], 0, main.valley.wide.sites[0][3]))
		_to(o)
		await _wait(4.0)
		if p.stowed:
			p.stow(false)
			await _wait(1.8)
		var root := Node3D.new()
		main.add_child(root)
		var spot := Vector3.INF
		for k in 200:
			var q := main.valley.terrain.ground(o + Vector3(sin(k * 2.4), 0, cos(k * 2.4)) * (4.0 + k * 0.25))
			var near := PhysicsShapeQueryParameters3D.new()
			near.shape = SphereShape3D.new()
			near.shape.radius = 3.0
			near.transform.origin = q + Vector3.UP * 3.6
			if absf(main.valley.terrain.height(q.x + 3, q.z) - main.valley.terrain.height(q.x - 3, q.z)) < 0.8 and main.get_world_3d().direct_space_state.intersect_shape(near).is_empty():
				spot = q
				break
		for kind: String in ["wine_barrel_01", "wooden_crate_01", "wooden_bucket_01", "wicker_basket_01", "jug_01", "WoodenChair_01", "fence", "spikes"]:
			var had := Wreck.all.size()
			var thing: Node3D
			if kind in ["fence", "spikes"]:
				main.valley.build([kind, spot.x, spot.y, spot.z, 0.0], root)
				thing = root.get_child(-1)
			else:
				main.valley.place(kind, spot, 0.3, 1.0, -1, 0.3, true, root)
				thing = Loose.all[-1]
			await _wait(1.2)
			var blows := 0
			while is_instance_valid(thing) and blows < 6:
				var at := thing.global_position
				_to(main.valley.terrain.ground(at + Vector3(0, 0, 1.35)))
				p.facing = PI
				p.yaw = 0.0
				await _wait(0.4)
				p.press_key("light")
				blows += 1
				for k in 60:
					await get_tree().physics_frame
					if not is_instance_valid(thing):
						break
			await _wait(0.12)
			_tell("%s breaks after %d blows" % [kind, blows], not is_instance_valid(thing) and Wreck.all.size() > had)
			await _view("break_%s_0" % kind, spot + Vector3(2.4, 1.7, 2.2), spot + Vector3(0, 0.4, 0))
			await _wait(1.0)
			if Wreck.all.size() > had:
				var w: Wreck = Wreck.all[-1]
				while not w._still:
					await _wait(0.3)
				var worst := -INF
				var least := INF
				for b: Node3D in w.get_children():
					var over: float = b.global_position.y - main.valley.terrain.ground(b.global_position).y
					worst = maxf(worst, over)
					least = minf(least, over)
				_tell("%s: %d pieces lie between %.2f and %.2f over the ground" % [kind, w.get_child_count(), least, worst], least > -0.15 and worst < 0.75)
				await _view("break_%s_1" % kind, w.global_position + Vector3(2.0, 1.8, 2.0), w.global_position + Vector3(0, 0.1, 0))
				w._leave()
				await _wait(3.3)
				_tell("%s: gone again" % kind, not is_instance_valid(w))
		main.valley.place("wine_barrel_01", spot, 0.3, 1.0, -1, 0.3, true, root)
		var last: Loose = Loose.all[-1]
		await _wait(1.0)
		Loose.burst(p, spot + Vector3(1, 0, 0), 2.5)
		await _wait(0.2)
		_tell("a club from above breaks a barrel at once", not is_instance_valid(last))

	## Walks into a crate, then strikes at one.
	func _shove() -> void:
		var q: Array = main.valley.wide.sites[0]
		_to(main.valley.terrain.ground(Vector3(q[1], 0, q[3])))
		await _wait(5.0)
		var near := Loose.all.filter(func(b: Loose) -> bool: return b.global_position.distance_to(p.global_position) < 45.0 and b.mass > 20.0)
		for go in 2:
			var b: Loose = near[go]
			var o := b.global_position
			var side := Vector3.INF
			for k in 12:
				var d := Vector3(sin(k * TAU / 12), 0, cos(k * TAU / 12))
				var hit := main.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(o + d * 2.6 + Vector3.UP * 0.6, o - d * 2.0 + Vector3.UP * 0.6, 1, [b.get_rid()]))
				if hit.is_empty():
					side = d
					break
			if side == Vector3.INF:
				continue
			_to(main.valley.terrain.ground(o + side * (2.2 if go == 0 else 1.25)))
			p.facing = atan2(-side.x, -side.z)
			p.yaw = p.facing + PI
			await _wait(0.6)
			if go == 0:
				p.bot = {"on": true, "move": Vector2(0, -1)}
				for k in 7:
					await _wait(0.3)
					print("REST walk %d: %s, control %s, %.2f away, ahead %.2f, it moved %.2f" % [k, p.state, p.control, p.flat_to(b), p.forward().dot((b.global_position - p.global_position).normalized()), b.global_position.distance_to(o)])
				p.bot = {}
			else:
				if p.stowed:
					p.stow(false)
					await _wait(1.8)
				p.press_key("light")
				for k in 40:
					await get_tree().physics_frame
					if k % 8 == 0:
						print("REST blow %d: %s, stowed %s, held %s, %.2f away, ahead %.2f, frozen %s" % [k, p.state, p.stowed, p.weapon != null, p.flat_to(b), p.forward().dot((o - p.global_position).normalized()), b.freeze])
				p.bot = {}
			await _wait(2.5)
			var far := b.global_position.distance_to(o)
			_tell("%s a thing of %d kg: it moved %.2f m and lies %.2f over the ground" % ["walking into" if go == 0 else "striking", b.mass, far, b.global_position.y - main.valley.terrain.height(b.global_position.x, b.global_position.z)], far > 0.1 and far < 6.0)
			await _view("shove%d" % go, o + side * 4.0 + Vector3(1, 2.2, 1), o + Vector3.UP * 0.4)

	## Every room of the story: what is loose there falls onto its floor and stays.
	func _cellars() -> void:
		lens.make_current()
		for room: String in Director.ROOMS:
			var before := Loose.all.duplicate()
			main.story._build(room)
			await _wait(0.6)
			var mine := Loose.all.filter(func(b: Loose) -> bool: return not b in before)
			for one: Variant in mine:
				if not is_instance_valid(one):
					continue
				var b: Loose = one
				if not b._fallen:
					lens.look_at_from_position(b.global_position + Vector3(1.6, 1.7, 1.6), b.global_position)
					await _wait(1.2)
			await _wait(2.0)
			var bad := 0
			# A stave that found no floor is gone
			mine = mine.filter(func(b: Variant) -> bool: return is_instance_valid(b) and not b.is_queued_for_deletion())
			for b: Loose in mine:
				var s: CollisionShape3D = b.get_child(0)
				var half: float = s.shape.height / 2.0 if s.shape is CylinderShape3D else s.shape.size.y / 2.0
				var hit := main.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(s.global_position, s.global_position + Vector3.DOWN * 4.0, 1, [b.get_rid()]))
				var gap: float = 9.0 if hit.is_empty() else s.global_position.y - hit.position.y - half
				if gap > 0.12 and b.global_basis.y.y > 0.8 or b._tries > 0:
					bad += 1
					print("REST room %s: %s %.2f up, put back %d, moved %.2f" % [room, b.get_child(1).name, gap, b._tries, b.global_position.distance_to(b._home.origin)])
			_tell("room %s: %d loose, %d not on the floor" % [room, mine.size(), bad], bad == 0)
		p.cam.make_current()

	## The journey that lies on this machine, only read: what he had seen is still seen, and he stands where he stood.
	func _journey_of_old() -> void:
		var old: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("user://rauhnacht.json"))
		var was := Marshalls.base64_to_raw(old.seen).decompress(Fog.NARROW * Fog.SIZE.y, FileAccess.COMPRESSION_DEFLATE)
		Fog.read(old.seen)
		var lost := 0
		var known := 0
		for i in was.size():
			if was[i] > 120:
				known += 1
				lost += int(not Fog.seen((i % Fog.NARROW - Fog.NARROW / 2 + 0.5) * Fog.CELL, (i / Fog.NARROW - Fog.SIZE.y / 2 + 0.5) * Fog.CELL))
		_tell("an older map: %d squares were known, %d are lost" % [known, lost], known > 0 and lost == 0)
		var at := Vector3(old.pos[0], old.pos[1], old.pos[2])
		_tell("he stood at %.2f, the ground there is at %.2f" % [at.y, main.valley.terrain.height(at.x, at.z)], absf(at.y - main.valley.terrain.height(at.x, at.z)) < 0.6)
		p.global_position = at + Vector3.UP * 0.2
		p.enter("move")
		await _wait(6.0)
		_tell("he still stands there: %.2f m away" % p.global_position.distance_to(at), p.global_position.distance_to(at) < 1.0)
		main.menu.journal()
		await _wait(1.2)
		await _shot("old_map")
