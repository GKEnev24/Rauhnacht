class_name Main
extends Node3D
## Puts the valley, the player, the story and the screens together. A death or a return to the title rebuilds the scene.

static var mode := "title"
## Deaths in a row at one place in the story.
static var falls := 0
static var _fell_at := ""

var valley := Valley.new()
var air := Atmosphere.new()
var hud: Hud
var menu := Menu.new()
var player: Player
var story: Story
var mare: Mare
var dog: Dog
var wilds: Wilds
var _spin := 0.0
var _cam: Camera3D
var _leaving := false


func _ready() -> void:
	if OS.get_cmdline_user_args().has("--flow"):
		var f := Tests.Flow.new()
		f.main = self
		add_child.call_deferred(f)
	get_tree().paused = false
	Engine.time_scale = 1.0
	Fighter.tempo = 1.0
	var args := {}
	for s in OS.get_cmdline_user_args():
		args[s.get_slice("=", 0).trim_prefix("--")] = s.get_slice("=", 1)
	if args.has("mission") and mode == "title":
		Game.new_game()
		Tests.prepare(args)
		mode = "play"
	add_child(valley)
	add_child(air)
	add_child(menu)
	menu.valley = valley
	menu.start.connect(_start)
	menu.retry.connect(_retry)
	menu.to_title.connect(_title)
	if mode == "play" and not Menu.veil.is_empty():
		menu.loading()
	if mode == "title":
		air.set_mood("title", 0.0)
		_cam = Camera3D.new()
		_cam.fov = 46
		_cam.far = 8000
		add_child(_cam)
		_cam.make_current()
		Sound.music("title", 2.0)
		menu.title()
		_stage_title()
		_turn(0.0)
		if args.has("ui"):
			var u := Tests.Screens.new()
			u.main = self
			u.args = args
			add_child(u)
		return
	player = Player.new()
	player.terrain = valley.terrain
	valley.wide.player = player
	var glass := Mirror.new()
	glass.air = air
	add_child(glass)
	var growth := Growth.new()
	growth.air = air
	add_child(growth)
	var rooms := Rooms.new()
	rooms.player = player
	rooms.valley = valley
	rooms.air = air
	add_child(rooms)
	player.add_to_group("player")
	add_child(player)
	var paths := Paths.new()
	paths.player = player
	add_child(paths)
	hud = Hud.new()
	add_child(hud)
	hud.watch(player)
	hud._black.color.a = 1.0
	menu.player = player
	story = Saga.new()
	story.main = self
	story.valley = valley
	story.air = air
	story.player = player
	player.began.connect(story.moments.deed)
	story.hud = hud
	add_child(story)
	menu.story = story
	menu.travel.connect(func(i: int) -> void: wilds.arrive(i))
	player.died.connect(_died)
	var life := Life.new()
	life.story = story
	life.player = player
	life.valley = valley
	add_child(life)
	var quarry := Quarry.new()
	quarry.story = story
	quarry.player = player
	quarry.valley = valley
	add_child(quarry)
	player.quarry = quarry
	wilds = Wilds.new()
	wilds.story = story
	wilds.player = player
	wilds.valley = valley
	add_child(wilds)
	mare = Mare.new()
	mare.player = player
	mare.valley = valley
	mare.visible = false
	mare.hint.connect(_ride_hint)
	add_child(mare)
	var nights := Nights.new()
	nights.story = story
	add_child(nights)
	nights.name = "nights"
	story.spot(mare, "Ride the mare", mare.get_on, 2.4, func() -> bool: return Stable.owned() and mare.visible and not mare.ridden and not mare._coming and Mare.may(player))
	dog = Dog.create(story, player, valley, wilds.ways)
	add_child(dog)
	player.rest()
	Fx.warm.call_deferred(player)
	Mats.expect(Mats.ROAD)
	Game.hold_mouse(true)
	await get_tree().physics_frame
	await get_tree().physics_frame
	await _place()
	if args.has("ui"):
		var u := Tests.Screens.new()
		u.main = self
		u.args = args
		add_child(u)
	if args.has("wild"):
		var w := Tests.Wild.new()
		w.main = self
		w.args = args
		add_child(w)
	if args.has("rescue"):
		var r := Tests.Rescue.new()
		r.main = self
		r.args = args
		add_child(r)
	if args.has("sheets"):
		var r := Tests.Drawn.new()
		r.main = self
		r.args = args
		add_child(r)
	if args.has("memory"):
		var r := Tests.Load.new()
		r.main = self
		r.args = args
		add_child(r)
	if args.has("rest"):
		var r := Tests.Rest.new()
		r.main = self
		r.args = args
		add_child(r)
	if args.has("wanted"):
		var r := Tests.Outlaws.new()
		r.main = self
		r.args = args
		add_child(r)
	if args.has("works"):
		var r := Tests.Works.new()
		r.main = self
		r.args = args
		add_child(r)
	if args.has("smudge"):
		var r := Tests.Smoking.new()
		r.main = self
		r.args = args
		add_child(r)
	if args.has("roast"):
		var r := Tests.Roasting.new()
		r.main = self
		r.args = args
		add_child(r)
	if args.has("explore"):
		var r := Tests.Explorer.new()
		r.main = self
		r.args = args
		add_child(r)
	if args.has("flay"):
		var r := Tests.Flaying.new()
		r.main = self
		r.args = args
		add_child(r)
	if args.has("yule"):
		var r := Tests.Tannenbaum.new()
		r.main = self
		r.args = args
		add_child(r)
	if args.has("deeds"):
		var r := Tests.Walls.new()
		r.main = self
		r.args = args
		add_child(r)
	if args.has("weather"):
		var r := Tests.Skies.new()
		r.main = self
		r.args = args
		add_child(r)
	if args.has("sledge"):
		var r := Tests.Slope.new()
		r.main = self
		r.args = args
		add_child(r)
	if args.has("bout"):
		var r := Tests.Ring.new()
		r.main = self
		r.args = args
		add_child(r)
	if args.has("nights"):
		var r := Tests.Twelve.new()
		r.main = self
		r.args = args
		add_child(r)
	if args.has("sheen"):
		var r := Tests.Sheen.new()
		r.main = self
		r.args = args
		add_child(r)
	if args.has("indoors"):
		var r := Tests.Indoors.new()
		r.main = self
		r.args = args
		add_child(r)
	if args.has("seats"):
		var r := Tests.Seats.new()
		r.main = self
		r.args = args
		add_child(r)
	if args.has("veil"):
		var r := Tests.Veil.new()
		r.main = self
		r.args = args
		add_child(r)
	if args.has("kennel"):
		var r := Tests.Kennel.new()
		r.main = self
		r.args = args
		add_child(r)
	if args.has("dog"):
		var r := Tests.Hound.new()
		r.main = self
		r.args = args
		add_child(r)
	if args.has("notices"):
		var r := Tests.Notices.new()
		r.main = self
		r.args = args
		add_child(r)
	if args.has("steps"):
		var r := Tests.Steps.new()
		r.main = self
		add_child(r)
	if args.has("pen"):
		var r := Tests.Pen.new()
		r.main = self
		add_child(r)
	if args.has("wedge"):
		var r := Tests.Wedge.new()
		r.main = self
		r.args = args
		add_child(r)
	if args.has("brawl"):
		var n := Tests.Brawl.new()
		n.main = self
		n.args = args
		add_child(n)
	if args.has("trade"):
		var n := Tests.Trade.new()
		n.main = self
		n.args = args
		add_child(n)
	if args.has("folk"):
		var n := Tests.Folks.new()
		n.main = self
		n.args = args
		add_child(n)
	if args.has("town"):
		var n := Tests.Towns.new()
		n.main = self
		n.args = args
		add_child(n)
	if args.has("abroad"):
		var n := Tests.Abroad.new()
		n.main = self
		n.args = args
		add_child(n)
	if args.has("chase"):
		var n := Tests.Chase.new()
		n.main = self
		n.args = args
		add_child(n)
	if args.has("ways"):
		var n := Tests.Outing.new()
		n.main = self
		n.args = args
		add_child(n)
	if args.has("table"):
		var n := Tests.Table.new()
		n.main = self
		n.args = args
		add_child(n)
	if args.has("duel"):
		var n := Tests.Duel.new()
		n.main = self
		n.args = args
		add_child(n)
	if args.has("soft"):
		var r := Tests.Soft.new()
		r.main = self
		r.args = args
		add_child(r)
	if args.has("again"):
		var r := Tests.Again.new()
		r.main = self
		r.args = args
		add_child(r)
	if args.has("hands"):
		var n := Tests.Hands.new()
		n.main = self
		n.args = args
		add_child(n)
	if args.has("bot"):
		var b: Node = Tests.Runner.new()
		b.main = self
		b.args = args
		add_child(b)
	var opening: bool = Game.state.mission == 0 and Game.state.step == 0 or Game.state.mission == 1 and Game.state.step == 0
	if not opening:
		air.set_mood(story.weather() if story.inside == "" else air.current, 0.0)
		hud.fade(0.0, 1.2)
	menu.unveil()
	if not args.has("ui"):
		story.run()


## Puts the player where the save says.
func _place() -> void:
	var p: Variant = Game.state.pos
	# Until version 5.1 all houses shared one room under the ground
	if Game.state.inside == "lodge":
		Game.state.inside = ""
		p = null
	if p == null:
		story.stage(story.g(41, 586), 0.0)
		return
	var at := Vector3(p[0], p[1], p[2])
	if Game.state.inside != "":
		await story.into(Game.state.inside, 0, 0, PI, 3.0)
		story.stage(at + Vector3.UP * 0.2, PI)
	else:
		at.y = maxf(at.y, valley.terrain.ground(at).y)
		story.stage(at + Vector3.UP * 0.1, 0.0)


## The story waits inside long scenes. It must be gone before the scene is rebuilt, or it would play on unseen and spoil the save.
func _rebuild() -> void:
	if _leaving:
		return
	_leaving = true
	# Two pictures, so that the loading screen is seen before the work begins
	Menu.veil = {"name": "", "part": "", "tip": ""}
	if mode == "play" and Game.state.mission < Saga.MISSIONS.size():
		var m: Array = Saga.MISSIONS[Game.state.mission]
		Menu.veil = {"name": m[0], "part": m[1], "tip": Lore.DEATHS[randi() % Lore.DEATHS.size()]}
	menu.loading()
	get_tree().paused = true
	for i in 2:
		await get_tree().process_frame
	if story:
		story.free()
		wilds.free()
		for f in get_tree().get_nodes_in_group("fighters"):
			f.free()
		player = null
		story = null
		hud.free()
		hud = null
	get_tree().paused = false
	get_tree().reload_current_scene()


func _start(fresh: bool) -> void:
	Director.seen.clear()
	if fresh:
		Game.new_game()
	elif not Game.load_save():
		return
	mode = "play"
	_rebuild()


func _retry() -> void:
	Game.reload()
	mode = "play"
	_rebuild()


func _title() -> void:
	mode = "title"
	_rebuild()


func finish() -> void:
	Sound.music("title", 2.0)
	menu.credits(true)


func _died(_f: Fighter) -> void:
	Game.state.deaths += 1
	var here := "%d.%d" % [Game.state.mission, Game.state.step]
	falls = falls + 1 if here == _fell_at else 1
	_fell_at = here
	if Game._kept:
		Game._kept.deaths = Game.state.deaths
	hud.boss = null
	Sound.music("", 1.0)
	await get_tree().create_timer(2.4, true, false, true).timeout
	if Game.sandbox and (OS.get_cmdline_user_args().has("--bot") or OS.get_cmdline_user_args().has("--brawl")):
		return
	menu.death(falls >= 2 and Game.settings.difficulty > 0)


func _unhandled_input(e: InputEvent) -> void:
	if mode == "title" or menu.open != "" or player == null or not player.alive():
		return
	if e.is_action_pressed("pause"):
		menu.pause()
	elif not hud.in_cinema() and not story.chasing and player.control:
		for i in Menu.TABS.size():
			if e.is_action_pressed(Menu.TABS[i].to_lower()):
				menu.journal(i)
				return
		if e.is_action_pressed("wait") and wilds and wilds.may_wait():
			get_viewport().set_input_as_handled()
			menu.pass_time()
			return
		if e.is_action_pressed("photo"):
			get_viewport().set_input_as_handled()
			menu.photo()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and mode == "play" and not Game.sandbox and menu.open == "" and player and player.alive() and player.control:
		menu.pause()


## The title: the hunter stands before the burning square, and something with horns stands beyond the fire.
func _stage_title() -> void:
	var c := valley.terrain.ground(Vector3(2, 0, 303))
	var man := Actor.make(self, "matthias", valley.terrain.ground(c + Vector3(-4.0, 0, 10.5)), PI - 0.37, "stance")
	man.person.hold(Mats.weapon("axe_3"), "r")
	var beast := Actor.make(self, "krampus", valley.terrain.ground(c + Vector3(3.6, 0, -9.0)), 0.0, "boss_idle")
	beast.person.hold(Mats.weapon("chain_flail"), "r")
	beast.watch = man


func _turn(dt: float) -> void:
	_spin += dt * 0.05
	var c := valley.terrain.ground(Vector3(2, 0, 303))
	_cam.global_position = c + Vector3(-3.0 + sin(_spin) * 0.35, 1.35, 14.5 + cos(_spin * 0.8) * 0.4)
	# The words stand on the right: man, fire and beast share the rest
	_cam.look_at(c + Vector3(0.5, 2.6, -5.2))


func _process(dt: float) -> void:
	if _cam:
		_turn(dt)
	elif hud:
		hud.visible = menu.open == ""


## What the keys do in the saddle, each told once.
func _ride_hint(action: String, words: String) -> void:
	if not Game.flag("rode_" + action):
		Game.set_flag("rode_" + action)
		story.hud.tip(action, words, 9.0)
