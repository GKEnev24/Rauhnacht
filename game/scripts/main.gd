extends Node3D
## Entry point: builds the valley behind a loading screen, then hands over to the menu and the story.

var world := World.new()
var player := Player.new()
var hud := Hud.new()
var menu := Menu.new()
var story := Story.new()
var playing := false
var _bar := ProgressBar.new()


func _ready() -> void:
	add_child(hud)
	add_child(menu)
	_loading()
	await get_tree().process_frame
	world.progress.connect(func(r: float) -> void: _bar.value = r)
	add_child(world)
	await world.build()
	player.world = world
	add_child(player)
	add_child(story)
	story.setup(world, player, hud)
	hud.player = player
	story.finished.connect(func() -> void: get_tree().reload_current_scene())
	menu.new_game.connect(_play.bind(true))
	menu.resume_save.connect(_play.bind(false))
	menu.closed.connect(_resume)
	_title()


func _loading() -> void:
	hud.black()
	_bar.max_value = 1.0
	_bar.show_percentage = false
	_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_bar.custom_minimum_size = Vector2(360, 4)
	_bar.position -= Vector2(180, 0)
	var back := StyleBoxFlat.new()
	back.bg_color = Color(1, 1, 1, 0.08)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Look.GOLD
	_bar.add_theme_stylebox_override("background", back)
	_bar.add_theme_stylebox_override("fill", fill)
	hud.add_child(_bar)


## The title plays over the valley as it should be: every lamp lit.
func _title() -> void:
	Game.state = Game.NEW_GAME.duplicate(true)
	Game.state.lamps = world.lamps.keys()
	Game.state.step = Story.Step.FEAST
	story.restore()
	for f: Figure in story.people.values():
		f.visible = false
	world.show_feast(false)
	story.hud.show_objective(false)
	player.place(Vector3(0, 60, 100), 0.0)
	player.set_physics_process(false)
	player.visible = false
	world.atmosphere.set_mood("feast", 0.0)
	Sound.music("music_title", 2.0)
	_bar.queue_free()
	menu.open(true)
	hud.fade_in(2.0)
	while not playing:
		await story.shot(Vector3(-3.0, 2.6, 25), Vector3(-7.5, 6.0, 0), Vector3(-1.0, 5.2, 32), Vector3(-8, 6.5, 0), 45.0, 52.0)
		if playing:
			break
		await story.shot(Vector3(-1.0, 5.2, 32), Vector3(-8, 6.5, 0), Vector3(-3.0, 2.6, 25), Vector3(-7.5, 6.0, 0), 45.0, 52.0)


func _play(fresh: bool) -> void:
	if playing:
		return
	playing = true
	menu.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await hud.fade_out(1.0)
	player.visible = true
	player.set_physics_process(true)
	if fresh or not Game.load_save():
		story.start_new()
	else:
		story.resume()


func _resume() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if playing and not menu.visible and not hud.busy and player.controls and event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		get_tree().paused = true
		menu.open(false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and playing and not Game.sandbox and player.controls and not menu.visible:
		get_tree().paused = true
		menu.open(false)
