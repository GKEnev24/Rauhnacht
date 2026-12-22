class_name Story
extends Node3D
## Runs the plot. Game.state.step is the single source of truth for progress; restore() can rebuild
## the world for any step, which is how both new games and saved games start.

signal finished

enum Step { NONE, LETTER, HOME, VILLAGE, MARTA, QUESTS, BELLS, CLIMB, ANSELM, BEACON, FEAST, DONE }

const VILLAGE_LAMPS := ["south", "baker", "toys", "smith", "square"]
const TUNE := [1, 2, 3, 2, 1, 0]
const TUNE_BEATS := [0.0, 1.0, 2.0, 3.0, 5.0, 6.0]
const BELL_NAMES := ["Ring the lowest bell", "Ring the second bell", "Ring the third bell", "Ring the highest bell"]

var world: World
var player: Player
var hud: Hud
var text: Dictionary
var people := {}
var juniper: Figure
var hush: Hush
var cam := Camera3D.new()

var _wisps := {}
var _uses := {}
var _ring := 0
var _ringing := false
var _misses := 0
var _bell_glow: Array[OmniLight3D] = []
var _cam_tween: Tween
var _busy := false
var _region := ""
var _chat := {}


func setup(w: World, p: Player, h: Hud) -> void:
	world = w
	player = p
	hud = h
	text = JSON.parse_string(FileAccess.get_file_as_string("res://scripts/story/story.json"))
	cam.fov = 45.0
	cam.far = 700.0
	add_child(cam)
	for n: String in ["marta", "osric", "bram", "pip", "ines", "tomas", "anselm"]:
		_person(n)
	juniper = Figure.make("juniper", self)
	hush = Hush.make(self)
	hud.speaking.connect(_on_speaking)
	player.flame_out.connect(_on_flame_out)
	player.fell_through_ice.connect(_on_ice)
	_interactions()
	for group: String in world.layout.wisps:
		_wisps[group] = []
		for s: Array in world.layout.wisps[group]:
			_wisps[group].append(Wisp.make(self, world.terrain.on_ground(s[0], s[1]), player))
	set_process(false)


func _person(n: String) -> void:
	var f := Figure.make(n, self)
	f.face_target = player
	people[n] = f
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.6
	cs.shape = cap
	cs.position.y = 0.8
	body.add_child(cs)
	f.add_child(body)
	_uses[n] = Interactable.make(f, "Talk to " + n.capitalize(), 2.3, _talk.bind(n), Vector3(0, 0.6, 0))


func _interactions() -> void:
	_uses.letter = Interactable.make(world.letter, "Read the letter", 2.2, _read_letter)
	for l: Lamp in world.lamps.values():
		l.kindled.connect(_on_lamp)
	for i in world.braziers.size():
		world.braziers[i].kindled.connect(_on_brazier.bind(i))
	for i in world.paper_stars.size():
		Interactable.make(world.paper_stars[i], "Unfold the paper star", 1.7, _take_star.bind(i))
	for i in world.sleigh_bells.size():
		Interactable.make(world.sleigh_bells[i], "Pick up the harness bell", 1.8, _take_bell.bind(i))
	_uses.juniper = Interactable.make(juniper, "Approach the reindeer", 3.0, _meet_juniper, Vector3(0, 0.8, 0))
	_uses.music_box = Interactable.make(world.music_box, "Wind the music box", 2.0, _take_music_box)
	for i in 4:
		var b := world.bells[i]
		_uses["bell_%d" % i] = Interactable.make(b, BELL_NAMES[i], 1.35, _ring_bell.bind(i), Vector3(0, -2.1, 0.9))
		var o := OmniLight3D.new()
		o.light_color = Color("ffcf7a")
		o.omni_range = 3.4
		o.light_energy = 0.0
		o.position = Vector3(0, -0.5, 1.1)
		b.add_child(o)
		_bell_glow.append(o)
	_uses.listen = Interactable.make(world.bells[1].get_parent(), "Listen to the music box", 1.7, _listen, Vector3(0, 0.6, 3.6))
	_uses.table = Interactable.make(world.feast, "Sit down to supper", 3.4, _supper, Vector3(-0.5, 0.6, 1.2))


# --- starting, saving, restoring -----------------------------------------------------------------


func start_new() -> void:
	Game.new_game()
	restore()
	hud.black()
	await hud.narrate(text.prologue)
	Game.state.step = Step.LETTER
	_place_at_start()
	hud.letterbox(true)
	var c := world.spot("cottage")
	hud.fade_in(2.5)
	await shot(c + Vector3(17, 9, 14), c + Vector3(0, 2.5, 0), c + Vector3(9.5, 3.2, 6.5), c + Vector3(1.5, 1.5, -1.0), 7.5)
	hud.chapter("Chapter one", "Twelve Lamps")
	await release()
	_go(Step.LETTER)


func resume() -> void:
	restore()
	if Game.state.step == Step.FEAST:
		_begin_feast()
		return
	var p: Variant = Game.state.pos
	if p != null:
		var at := Vector3(p[0], p[1], p[2])
		player.place(at, 0.0)
		player.yaw = atan2(at.x, at.z) if at.length() > 4.0 else 0.0
	else:
		_place_at_start()
	hud.fade_in(1.6)
	await release()
	_go(Game.state.step)


func _place_at_start() -> void:
	var s := world.spot("start")
	var to := world.spot("lantern") - s
	player.place(s, atan2(to.x, to.z))


## Put the whole valley into the state described by Game.state.
func restore() -> void:
	var st: Dictionary = Game.state
	var step: int = st.step
	player.controls = false
	player.flame = 1.0
	player.give_lantern(step > Step.LETTER)
	world.hung_lantern.visible = step <= Step.LETTER
	for id: String in world.lamps:
		world.lamps[id].set_lit(st.lamps.has(id), false)
	for b in world.braziers:
		b.set_lit(st.lamps.has(b.id), false)
	for i in world.paper_stars.size():
		world.paper_stars[i].visible = not st.stars.has(i)
	for i in world.sleigh_bells.size():
		world.sleigh_bells[i].visible = not st.bells.has(i)
	world.light_village(step >= Step.MARTA, false)
	world.light_tree(step >= Step.FEAST)
	world.light_beacon(step >= Step.FEAST, false)
	world.open_gate(step >= Step.CLIMB, false)
	world.show_feast(step >= Step.FEAST)
	world.empty_candle.douse()
	world.music_box.visible = not Game.flag("music")
	hush._set_dissolve(1.0)
	Assets.set_param(hush, "warm", 0.0)
	for n: String in people:
		var f: Figure = people[n]
		f.position = world.spot(n)
		f.home_yaw = world.spot_yaw(n)
		f.rotation.y = f.home_yaw
		f.visible = step >= Step.MARTA
		f.face_target = player
		f.play("shiver" if n == "anselm" else "idle")
	people.bram.visible = true
	people.anselm.visible = step >= Step.CLIMB
	_place_juniper()
	_refresh()


func _place_juniper() -> void:
	var s := world.spot("osric") + Vector3(-2.6, 0, -0.6) if Game.flag("hammer") else world.spot("juniper")
	juniper.position = world.terrain.on_ground(s.x, s.z)
	juniper.rotation.y = 0.9 if Game.flag("hammer") else world.spot_yaw("juniper")
	juniper.play("graze" if not Game.flag("hammer") else "idle")


func _go(step: int) -> void:
	Game.state.step = step
	player.controls = true
	hud.show_objective(true)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	set_process(true)
	_refresh()
	_save()


func _save() -> void:
	var p := player.safe_position
	Game.state.pos = [p.x, p.y, p.z]
	Game.save()


## Which things can be used, and what the objective says, follow from the state alone.
func _refresh() -> void:
	var step: int = Game.state.step
	_uses.letter.enabled = step == Step.LETTER
	for n: String in people:
		_uses[n].enabled = people[n].visible and step < Step.FEAST
	_uses.juniper.enabled = step == Step.QUESTS and not Game.flag("hammer")
	_uses.music_box.enabled = step == Step.QUESTS and not Game.flag("music") and Game.flag("met_bram")
	for i in 4:
		_uses["bell_%d" % i].enabled = step == Step.BELLS and not _ringing
	_uses.listen.enabled = step == Step.BELLS and not _ringing
	_uses.table.enabled = step == Step.FEAST
	for l: Lamp in world.lamps.values():
		l.use.enabled = not l.lit and step >= Step.HOME
	for b in world.braziers:
		b.use.enabled = not b.lit and step >= Step.CLIMB
	for i in world.sleigh_bells.size():
		(world.sleigh_bells[i].get_child(-1) as Interactable).enabled = step == Step.QUESTS and Game.flag("met_osric")
	match step:
		Step.LETTER: hud.objective("The cottage", "Read the letter by the lantern")
		Step.HOME: hud.objective("Twelve lamps", "Light the lamp at the garden path")
		Step.VILLAGE: hud.objective("Twelve lamps", "Light the lamps around the square   %d / 5" % _village_count())
		Step.MARTA: hud.objective("Twelve lamps", "Talk to Marta the baker")
		Step.QUESTS: hud.objective("Tune and hammer", _quest_text())
		Step.BELLS: hud.objective("The Carol", "Ring the Carol on the chapel bells")
		Step.CLIMB: hud.objective("The climb", "Follow the mountain road to the Star Tower")
		Step.ANSELM: hud.objective("The climb", "Find Grandpa at the foot of the tower")
		Step.BEACON: hud.objective("The twelfth lamp", "Carry the lantern to the top of the tower")
		Step.FEAST: hud.objective("Christmas Eve", "Join everyone at the table")
		_: hud.objective("", "")


func _village_count() -> int:
	return VILLAGE_LAMPS.filter(func(l: String) -> bool: return Game.state.lamps.has(l)).size()


func _quest_text() -> String:
	var out := PackedStringArray()
	if not Game.flag("hammer"):
		if not Game.flag("met_osric"):
			out.append("Ask Osric about the hammer, by the toy shop")
		elif Game.state.bells.size() < 3:
			out.append("Follow the jingling in the forest   %d / 3" % Game.state.bells.size())
		else:
			out.append("Find Juniper in the forest clearing")
	if not Game.flag("music"):
		out.append("Ask Bram about the tune, at the lake" if not Game.flag("met_bram") else "Cross the ice to the island")
	return "\n".join(out)


## Where the marker points.
func _goal() -> Variant:
	var up := Vector3.UP * 2.0
	match int(Game.state.step):
		Step.LETTER: return world.letter.global_position + Vector3.UP
		Step.HOME: return world.lamps.home.position + Vector3.UP * 3.4
		Step.VILLAGE:
			return _nearest(VILLAGE_LAMPS.filter(func(l: String) -> bool: return not world.lamps[l].lit).map(func(l: String) -> Vector3: return world.lamps[l].position + Vector3.UP * 3.4))
		Step.MARTA: return people.marta.position + up
		Step.QUESTS:
			var g := []
			if not Game.flag("hammer"):
				if not Game.flag("met_osric"):
					g.append(people.osric.position + up)
				elif Game.state.bells.size() >= 3:
					g.append(juniper.position + up)
				else:
					# The jingling is the real guide; the marker only shows the way into the trees.
					if player.position.x > -60.0:
						g.append(world.terrain.on_ground(-70, -4) + up)
			if not Game.flag("music"):
				g.append((world.music_box.position if Game.flag("met_bram") else people.bram.position) + up)
			return _nearest(g)
		Step.BELLS: return world.bells[1].global_position + Vector3.UP * 0.9
		Step.CLIMB, Step.ANSELM: return people.anselm.position + up
		Step.BEACON: return world.beacon.global_position + Vector3.UP
		Step.FEAST: return world.feast.position + up
	return null


func _nearest(points: Array) -> Variant:
	var best: Variant = null
	var bd := 1e9
	for p: Vector3 in points:
		var d := p.distance_to(player.position)
		if d < bd:
			bd = d
			best = p
	return best


# --- every frame: place-dependent mood, music, danger ------------------------------------------------


func _process(_delta: float) -> void:
	var step: int = Game.state.step
	var p := player.position
	var region := world.region(p)
	var mood := {"village": "storm" if step < Step.MARTA else "village", "forest": "forest", "lake": "lake", "mountain": "summit" if p.y > 44.0 else "blizzard"}[region] as String
	var track := {"village": "music_village" if step < Step.MARTA else "music_village_light", "forest": "music_forest", "lake": "music_lake", "mountain": "music_mountain" if p.y < 44.0 else "music_hush"}[region] as String
	player.cold = {"village": 0.006, "forest": 0.007, "lake": 0.007, "mountain": 0.024 if p.y < 44.0 else 0.010}[region]
	if step == Step.FEAST:
		mood = "feast"
		track = "music_title"
		player.cold = 0.0
	if step == Step.LETTER:
		track = "music_title"
	if not _busy:
		world.atmosphere.set_mood(mood, 5.0)
		Sound.music(track, 3.5, -8.0 if track == "music_village_light" else -5.0)
	if region != _region:
		_region = region
	_set_wisps("village", step == Step.VILLAGE)
	_set_wisps("forest", step >= Step.QUESTS and step < Step.FEAST and not Game.flag("hammer"))
	_set_wisps("mountain", step == Step.CLIMB)
	hud.marker = _goal()
	if _busy or not player.controls:
		return
	if step == Step.VILLAGE and not Game.flag("saw_wisp") and _wisps.village.any(func(w: Wisp) -> bool: return w.visible and w.global_position.distance_to(p) < 8.0):
		Game.set_flag("saw_wisp")
		await scene(text.first_wisp)
		hud.toast("Press  %s  to flare the lantern and scatter the wisps" % hud.key("flare"), 7.0)
	elif step == Step.CLIMB and p.distance_to(people.anselm.position) < 16.0:
		_go(Step.ANSELM)
	elif step == Step.BEACON and p.y > world.tower.position.y + 8.6:
		_confront()


func _set_wisps(group: String, on: bool) -> void:
	for w: Wisp in _wisps[group]:
		w.active = on


# --- staging -------------------------------------------------------------------------------------------


func _on_speaking(who: String) -> void:
	player.figure.talking = who == "Wren"
	for n: String in people:
		people[n].talk(n == who.to_lower())


func _begin() -> void:
	_busy = true
	player.controls = false
	player.velocity = Vector3.ZERO
	hud.show_objective(false)


func _end() -> void:
	_busy = false
	hud.show_objective(true)
	player.camera.make_current()
	player.controls = true


## A stretch of dialogue. With a partner, the camera cuts to a two-shot of the pair.
func scene(lines: Array, partner: Node3D = null) -> void:
	_begin()
	if partner:
		_two_shot(partner)
	await hud.say(lines)
	if partner:
		hud.letterbox(false)
	_end()


func _two_shot(partner: Node3D) -> void:
	var a := player.global_position
	var b := partner.global_position
	var flat := (b - a) * Vector3(1, 0, 1)
	if flat.length() < 1.15:
		a = b - (flat.normalized() if flat.length() > 0.05 else Vector3.BACK) * 1.25
		player.global_position = Vector3(a.x, player.global_position.y, a.z)
	player.figure.rotation.y = atan2(flat.x, flat.z)
	partner.rotation.y = atan2(-flat.x, -flat.z)
	var mid := (a + b) / 2.0 + Vector3.UP * 1.18
	var across := flat.normalized().cross(Vector3.UP)
	var space := get_world_3d().direct_space_state
	var best := mid
	var score := -1.0
	for side: float in [1.0, -1.0]:
		for back: float in [0.35, -0.35, 0.8]:
			var dir := (across * side - flat.normalized() * back + Vector3.UP * 0.10).normalized()
			var q := PhysicsRayQueryParameters3D.create(mid, mid + dir * 4.4, 1)
			var hit := space.intersect_ray(q)
			var d := 4.4 if hit.is_empty() else mid.distance_to(hit.position) - 0.3
			if d > score + 0.2:
				score = d
				best = mid + dir * minf(d, 4.1)
	hud.letterbox(true)
	_frame(best, mid + Vector3.DOWN * 0.16, 41.0)


## Hold a fixed frame, cancelling any move still in progress.
func _frame(from: Vector3, at: Vector3, fov := 42.0) -> void:
	if _cam_tween:
		_cam_tween.kill()
	cam.fov = fov
	_set_cam(from, at)
	cam.make_current()


func _set_cam(from: Vector3, at: Vector3) -> void:
	cam.look_at_from_position(from, at, Vector3.UP)


## Cut to a camera move and wait for it to finish.
func shot(from: Vector3, look: Vector3, to: Vector3, look_to: Vector3, seconds: float, fov := 45.0) -> void:
	if _cam_tween:
		_cam_tween.kill()
	cam.fov = fov
	_set_cam(from, look)
	cam.make_current()
	_cam_tween = create_tween()
	_cam_tween.tween_method(func(t: float) -> void: _set_cam(from.lerp(to, t), look.lerp(look_to, t)), 0.0, 1.0, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await _cam_tween.finished


func release() -> void:
	if _cam_tween:
		_cam_tween.kill()
	hud.letterbox(false)
	player.camera.make_current()


# --- chapter one -------------------------------------------------------------------------------------------


func _read_letter(_p: Player) -> void:
	_begin()
	await hud.page(text.letter)
	await hud.say(text.after_letter)
	world.hung_lantern.visible = false
	world.letter.visible = false
	Sound.play("lamp_light", -4.0)
	player.give_lantern(true)
	player.flame = 1.0
	_end()
	_go(Step.HOME)
	hud.toast("The lantern burns down in the cold. Stand near a lit lamp to feed it.", 6.0)


func _on_lamp(l: Lamp) -> void:
	Game.state.lamps.append(l.id)
	_save()
	match l.id:
		"home":
			await get_tree().create_timer(1.0).timeout
			await scene(text.home_lit)
			_go(Step.VILLAGE)
		"forest_1", "forest_2", "lake", "mount_1", "mount_2":
			hud.toast("%s of the twelve lamps are lit" % ["No", "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine", "Ten", "Eleven"][Game.state.lamps.filter(func(x: String) -> bool: return world.lamps.has(x)).size()])
		_:
			_refresh()
	if Game.state.step == Step.VILLAGE and _village_count() == 5:
		_village_awake()


func _village_awake() -> void:
	_begin()
	await get_tree().create_timer(1.2).timeout
	hud.letterbox(true)
	Game.state.step = Step.MARTA
	world.light_village(true)
	world.atmosphere.set_mood("village", 5.0)
	Sound.music("music_village_light", 3.0, -8.0)
	for n: String in ["marta", "osric", "pip", "ines", "tomas"]:
		people[n].visible = true
	await shot(Vector3(-4, 4.6, 27), Vector3(-6, 3.6, 0), Vector3(1, 3.4, 24), Vector3(5, 3.6, 0), 7.0, 55.0)
	await hud.say(text.village_lit)
	release()
	_end()
	_go(Step.MARTA)


# --- people --------------------------------------------------------------------------------------------------


func _talk(_p: Player, n: String) -> void:
	var step: int = Game.state.step
	var who: Figure = people[n]
	match n:
		"marta":
			if step == Step.MARTA:
				await scene(text.marta_intro, who)
				_go(Step.QUESTS)
				hud.chapter("Chapter two", "Tune and Hammer")
			else:
				await scene(text.marta_wait if step == Step.QUESTS else (text.marta_ready if step == Step.BELLS else text.marta_climb), who)
		"osric":
			if step < Step.QUESTS:
				await scene([["Osric", "Light! In my own window! Go and see Marta, child, she's been asking for you."]], who)
			elif not Game.flag("met_osric"):
				await scene(text.osric_intro, who)
				Game.set_flag("met_osric")
			elif not Game.flag("hammer"):
				await scene(text.osric_wait, who)
			elif not Game.flag("osric_done"):
				Game.set_flag("osric_done")
				await scene(text.osric_done, who)
			else:
				await scene(text.osric_after, who)
		"bram":
			if step < Step.QUESTS:
				await scene([["Bram", "Dark night to be out, small one. Get some lamps lit before you come wandering down to my lake."]], who)
			elif not Game.flag("met_bram"):
				await scene(text.bram_intro, who)
				Game.set_flag("met_bram")
			elif not Game.flag("music"):
				await scene(text.bram_wait, who)
			elif not Game.flag("bram_done"):
				Game.set_flag("bram_done")
				await scene(text.bram_done, who)
			else:
				await scene(text.bram_after, who)
		"anselm":
			if step == Step.ANSELM:
				await _reunion()
			else:
				await scene(text.anselm_wait, who)
		_:
			var i: int = _chat.get(n, 0)
			_chat[n] = i + 1
			await scene(text[n][i % text[n].size()], who)
	if Game.state.step < Step.FEAST:
		_refresh()
		_save()


# --- chapter two: the forest ------------------------------------------------------------------------------------


func _take_bell(_p: Player, i: int) -> void:
	world.sleigh_bells[i].visible = false
	Game.state.bells.append(i)
	Sound.play("jingle", 2.0)
	await scene(text["bell_%d" % Game.state.bells.size()])
	_refresh()
	_save()


func _meet_juniper(_p: Player) -> void:
	if Game.state.bells.size() < 3:
		juniper.play("idle")
		await scene(text.juniper_scared)
		return
	_begin()
	hud.letterbox(true)
	juniper.play("walk")
	Sound.play("jingle", 2.0)
	var to := player.position + (juniper.position - player.position).normalized() * 1.75
	juniper.rotation.y = atan2(player.position.x - juniper.position.x, player.position.z - juniper.position.z)
	_two_shot(juniper)
	var t := create_tween()
	t.tween_property(juniper, "position", world.terrain.on_ground(to.x, to.z), 1.8)
	t.tween_callback(juniper.play.bind("idle"))
	t.tween_callback(Sound.play.bind("snort"))
	await hud.say(text.juniper)
	Game.set_flag("hammer")
	# She trots off home along the path.
	juniper.play("run")
	Sound.play("jingle", 0.0)
	var away := world.terrain.on_ground(juniper.position.x + 14.0, juniper.position.z + 2.0)
	juniper.rotation.y = atan2(away.x - juniper.position.x, away.z - juniper.position.z)
	await create_tween().tween_property(juniper, "position", away, 2.4).finished
	_place_juniper()
	release()
	_end()
	await _maybe_ready()


# --- chapter two: the lake -----------------------------------------------------------------------------------------


func _take_music_box(_p: Player) -> void:
	_begin()
	hud.letterbox(true)
	var m := world.music_box.global_position
	await hud.say(text.music_box)
	Sound.music("", 1.0)
	Sound.play("musicbox_motif", 3.0)
	world.atmosphere.set_mood("feast", 7.0)
	await shot(m + Vector3(-1.6, 0.8, 1.8), m + Vector3(0, 0.1, 0), m + Vector3(-3.4, 1.7, 4.2), m + Vector3(0, 0.7, 0), 7.5, 40.0)
	await hud.say(text.music_box_after)
	Game.set_flag("music")
	world.music_box.visible = false
	release()
	_end()
	await _maybe_ready()


func _maybe_ready() -> void:
	if Game.flag("hammer") and Game.flag("music"):
		await scene(text.have_both)
		_go(Step.BELLS)
	else:
		_refresh()
		_save()


# --- chapter three: the bells ------------------------------------------------------------------------------------------


func _listen(_p: Player) -> void:
	_ringing = true
	_ring = 0
	_refresh()
	if not Game.flag("listened"):
		Game.set_flag("listened")
		await scene(text.bells_listen)
	Sound.play("musicbox_motif", 2.0)
	var t := 0.0
	for i in TUNE.size():
		await get_tree().create_timer(TUNE_BEATS[i] * 0.62 - t).timeout
		t = TUNE_BEATS[i] * 0.62
		_flash(TUNE[i])
	await get_tree().create_timer(1.6).timeout
	_ringing = false
	_refresh()


func _flash(i: int, energy := 4.0) -> void:
	var t := create_tween()
	t.tween_property(_bell_glow[i], "light_energy", energy, 0.05)
	t.tween_property(_bell_glow[i], "light_energy", 0.0, 0.75)


func _ring_bell(_p: Player, i: int) -> void:
	player.flare_pose()
	Sound.play_at("bell_%d" % i, world.bells[i], 4.0, 1.0, 90.0)
	_flash(i, 5.5)
	var b := world.bells[i]
	var t := create_tween()
	for k in 7:
		t.tween_property(b, "rotation:x", 0.42 * pow(0.68, k) * (1 if k % 2 == 0 else -1), 0.27).set_trans(Tween.TRANS_SINE)
	t.tween_property(b, "rotation:x", 0.0, 0.3)
	if i == TUNE[_ring]:
		_ring += 1
		if _ring == TUNE.size():
			_ringing = true
			_refresh()
			_gate_opens()
	else:
		var started := _ring > 0
		_ring = 1 if i == TUNE[0] else 0
		if started:
			_misses += 1
			_ringing = true
			_refresh()
			await get_tree().create_timer(0.8).timeout
			_ring = 0
			await scene(text.bells_wrong)
			_ringing = false
			_refresh()
			if _misses >= 2:
				hud.toast("Stand back and listen to the music box again. Each bell lights up as its note plays.", 6.0)


func _gate_opens() -> void:
	_begin()
	await get_tree().create_timer(1.6).timeout
	hud.letterbox(true)
	Sound.music("", 1.5)
	Sound.play("hush_rise", -2.0)
	var g := world.spot("gate")
	get_tree().create_timer(2.6).timeout.connect(world.open_gate.bind(true))  # we see the storm first, then watch it go
	await shot(g + Vector3(3, 4.5, 21), g + Vector3(0, 4, 0), g + Vector3(1, 3.5, 13), g + Vector3(-2, 6.5, -14), 7.0, 55.0)
	await hud.say(text.bells_done)
	_ringing = false
	people.anselm.visible = true
	release()
	_end()
	_go(Step.CLIMB)
	hud.chapter("Chapter three", "The Climb")
	hud.toast("The mountain wind eats the flame quickly. Move from fire to fire.", 6.5)


func _on_brazier(l: Lamp, i: int) -> void:
	Game.state.lamps.append(l.id)
	await get_tree().create_timer(0.9).timeout
	if Game.state.notes.has(i) or _busy:
		_save()
		return
	Game.state.notes.append(i)
	_begin()
	if Game.state.notes.size() == 1:
		await hud.say([["Wren", "There's a page here, tucked under the coals box. It's Grandpa's writing."]])
	await hud.page(text.pages[i])
	_end()
	_save()


# --- chapter four: the summit ----------------------------------------------------------------------------------------------


func _reunion() -> void:
	var a: Figure = people.anselm
	a.play("idle", 0.8)
	await scene(text.anselm, a)
	hud.chapter("Chapter four", "The Twelfth Lamp")
	_go(Step.BEACON)


func _confront() -> void:
	_begin()
	_save()
	await hud.fade_out(0.7)
	hud.letterbox(true)
	var o := world.tower.global_position
	player.place(o + Vector3(-1.9, 9.2, 4.5), PI / 2)
	hush.global_position = o + Vector3(2.4, 9.2, 4.1)
	hush.rotation.y = -PI / 2 + 0.62
	hush.scale = Vector3.ONE * 0.92
	world.atmosphere.set_mood("hush", 1.0)
	Sound.music("music_hush", 2.0, -3.0)
	Sound.play("hush_rise")
	hush.fade_to(0.08, 4.0)
	hud.fade_in(1.2)
	await shot(o + Vector3(-5.2, 10.9, 9.2), o + Vector3(-0.4, 10.3, 4.2), o + Vector3(-3.4, 10.7, 10.2), o + Vector3(0.3, 10.8, 4.0), 5.0, 42.0)
	await hud.say(text.hush_1)
	var pick := await hud.choose(text.hush_choice)
	Game.state.ending = ["banish", "name"][pick]
	if pick == 0:
		await hud.say([text.hush_banish[0]])
		player.flare_pose()
		Sound.play("flare")
		player.burst()
		await get_tree().create_timer(0.35).timeout
		Sound.play("wisp_fade", 3.0, 0.6)
		await hush.fade_to(1.0, 1.6)
		await hud.say([text.hush_banish[1]])
	else:
		await hud.say(text.hush_name_1)
		if Game.state.stars.size() == 10:
			await hud.say(text.hush_name_stars)
		_frame(o + Vector3(-1.5, 10.5, 7.4), o + Vector3(1.7, 11.3, 4.1), 46.0)
		await hud.say(text.hush_name_2)
		Sound.music("", 2.0)
		Sound.play("great_light", -4.0)
		hush.warm(3.0)
		_frame(o + Vector3(-3.4, 10.7, 10.2), o + Vector3(0.3, 10.8, 4.0))
		await hud.say([text.hush_name_3[0]])
		var t := create_tween().set_parallel()
		t.tween_property(hush, "global_position", player.global_position + Vector3(0.6, 0.7, 0.3), 2.2).set_trans(Tween.TRANS_SINE)
		t.tween_property(hush, "scale", Vector3.ONE * 0.12, 2.2).set_trans(Tween.TRANS_SINE)
		await t.finished
		player.burst()
		hush.fade_to(1.0, 0.4)
		await hud.say([text.hush_name_3[1]])
	await _beacon_lights()


func _beacon_lights() -> void:
	var o := world.tower.global_position
	Sound.play("great_light")
	world.light_beacon(true)
	world.atmosphere.set_mood("feast", 5.0)
	Sound.music("music_finale", 1.0, -2.0)
	await shot(o + Vector3(-3.4, 10.7, 10.2), o + Vector3(0, 10.8, 1.0), o + Vector3(-9, 15, 24), o + Vector3(0, 15, 0), 6.0, 50.0)
	if Game.state.ending == "banish":
		await hud.say([text.hush_banish[2]])
	# The light runs down the mountain and the great tree answers.
	world.light_tree(true, 3.5)
	await shot(Vector3(0, 9, 50), Vector3(0, 26, -60), Vector3(-1.5, 5.0, 29), Vector3(0, 9.5, -8), 9.0, 58.0)
	await hud.fade_out(1.8)
	_begin_feast()


# --- epilogue: the empty chair ------------------------------------------------------------------------------------------------


func _begin_feast() -> void:
	_busy = false
	Game.state.step = Step.FEAST
	for l: Lamp in world.lamps.values():
		if not Game.state.lamps.has(l.id):
			Game.state.lamps.append(l.id)
	restore()
	world.atmosphere.set_mood("feast", 0.0)
	var t := world.feast.position
	# North side faces the camera; the chair at +0.5 stays empty.
	var seats := {"marta": Vector2(-2.5, -1), "osric": Vector2(-1.5, -1), "anselm": Vector2(-0.5, -1), "pip": Vector2(1.5, -1), "bram": Vector2(2.5, -1), "ines": Vector2(-2.5, 1), "tomas": Vector2(2.5, 1)}
	for n: String in seats:
		var s: Vector2 = seats[n]
		var f: Figure = people[n]
		f.position = t + Vector3(s.x, 0, s.y * 0.80)
		f.home_yaw = 0.0 if s.y < 0 else PI
		f.rotation.y = f.home_yaw
		f.play("sit", 0.0)
	juniper.position = world.terrain.on_ground(5.6, 8.4)
	juniper.rotation.y = -1.1
	player.place(world.terrain.on_ground(1.4, 25.0), PI)
	hud.letterbox(false)
	hud.fade_in(2.0)
	hud.chapter("Epilogue", "The Empty Chair")
	player.camera.make_current()
	_go(Step.FEAST)


func _supper(_p: Player) -> void:
	_begin()
	var name_end: bool = Game.state.ending == "name"
	var t := world.feast.position
	hud.letterbox(true)
	await hud.fade_out(0.5)
	player.give_lantern(false)
	player.place(t + Vector3(-0.5, 0, 0.80), PI)
	player.sit()
	_frame(t + Vector3(2.9, 2.5, 4.6), t + Vector3(-0.2, 0.80, -0.4))
	Sound.music("music_title", 2.0)
	await hud.fade_in(0.8)
	var lines: Array = text.feast_name if name_end else text.feast_banish
	await hud.say(lines)
	var c := world.empty_candle.global_position
	_frame(c + Vector3(0.62, 0.40, 1.35), c + Vector3(0, 0.06, -0.2))
	await get_tree().create_timer(0.8).timeout
	Sound.play("lamp_light", 0.0)
	world.empty_candle.ignite()
	if name_end:
		# For anyone watching closely, the chair is not quite empty.
		hush.scale = Vector3.ONE * 0.36
		hush.global_position = t + Vector3(0.5, 0.42, -0.80)
		hush.rotation.y = 0.0
		Assets.set_param(hush, "warm", 1.0)
		hush.fade_to(0.52, 5.0)
	await shot(c + Vector3(0.62, 0.40, 1.35), c + Vector3(0, 0.06, -0.2), c + Vector3(0.45, 0.62, 2.4), c + Vector3(0, 0.12, -0.5), 6.0, 42.0)
	Sound.music("music_finale", 1.5, -2.0)
	for n: String in ["pip", "ines", "tomas"]:
		people[n].play("cheer", 0.5)
	var ending: Array = text.end_name if name_end else text.end_banish
	hud.narrate(ending, 6.5)
	await shot(t + Vector3(-1.2, 2.1, 5.4), t + Vector3(0, 1.3, 0), t + Vector3(-3.5, 6.0, 19), Vector3(0, 6, 0), 12.0, 50.0)
	await shot(Vector3(-24, 15, 34), Vector3(0, 6, -6), Vector3(14, 30, 62), Vector3(0, 16, -40), 14.0, 52.0)
	await hud.fade_out(2.5)
	Game.state.step = Step.DONE
	Game.save()
	var found: int = Game.state.stars.size()
	await hud.narrate([
		"A Light for Hollowpine",
		"Paper stars found:  %d of 10%s" % [found, "" if found < 10 else "\nElin would be impossible to live with."],
		"There is another way to end a silence." if not name_end else "For everyone whose chair is empty this year.",
		"A game by GKEnev24\n\nMade with Claude, Godot Engine and Blender.\nEvery model, texture, sound and song was made for this story.",
		"Merry Christmas."], 5.0)
	finished.emit()


# --- collecting and failing ---------------------------------------------------------------------------------------------------


func _take_star(_p: Player, i: int) -> void:
	world.paper_stars[i].visible = false
	Game.state.stars.append(i)
	Sound.play("pickup_star")
	hud.toast("%s\n\nPaper star  %d / 10" % [text.stars[i], Game.state.stars.size()], 6.5)
	_save()
	if Game.state.stars.size() == 10:
		await get_tree().create_timer(3.0).timeout
		if player.controls and not _busy:
			await scene(text.stars_all)


func _on_flame_out() -> void:
	if not _busy:
		_setback(text.flame_out)


func _on_ice() -> void:
	if not _busy:
		_setback(text.ice_fall, world.spot("bram") + Vector3(1.2, 0, -1.4))


## Failing costs a little time and nothing else.
func _setback(lines: Array, at: Variant = null) -> void:
	_begin()
	await hud.fade_out(0.5)
	await hud.narrate(lines, 3.4)
	player.flame = 1.0
	var p: Vector3 = at if at != null else player.safe_position
	player.place(world.terrain.on_ground(p.x, p.z) if at != null else p, player.figure.rotation.y)
	_end()
	hud.fade_in(0.8)
