extends Node
## Save, damage and continue. Needs its own data folder, so set APPDATA to a throwaway directory first:
## APPDATA=<tmp> godot --path game res://tests/save.tscn


func _check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		get_tree().quit(1)
		set_meta("bad", true)


func _ready() -> void:
	if OS.get_environment("APPDATA").find("throwaway") < 0:
		print("FAIL refusing to run against the player's real save; APPDATA must contain 'throwaway'")
		get_tree().quit(1)
		return
	_check(not Game.has_save(), "no save on a first run")
	Game.state.step = Story.Step.QUESTS
	Game.state.lamps = ["home"] + Story.VILLAGE_LAMPS
	Game.state.stars = [2, 5]
	Game.state.bells = [1]
	Game.set_flag("met_osric")
	Game.state.pos = [8.0, 1.0, 14.0]
	var want := Game.state.duplicate(true)
	Game.save()
	Game.new_game()
	_check(Game.load_save() and JSON.stringify(Game.state) == JSON.stringify(want), "state survives a round trip")
	var good := FileAccess.get_file_as_string(Game.SAVE)
	for bad: String in ["", "{", "[]", '{"step": "x"}', good.substr(0, good.length() / 2)]:
		FileAccess.open(Game.SAVE, FileAccess.WRITE).store_string(bad)
		_check(not Game.has_save(), "damaged save is ignored: " + bad.left(12))
	FileAccess.open(Game.SAVE, FileAccess.WRITE).store_string(good)
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	while not main.menu.visible:
		await get_tree().process_frame
	main.menu.resume_save.emit()
	await get_tree().create_timer(5.0).timeout
	var p: Player = main.player
	_check(Game.state.step == Story.Step.QUESTS and p.controls, "continue puts the player back in control")
	_check(Vector2(p.position.x - 8.0, p.position.z - 14.0).length() < 1.5, "at the saved place %s" % p.position)
	_check(main.world.lamps.baker.lit and not main.world.lamps.lake.lit, "with the same lamps lit")
	for q in 4:
		Game.set_setting("quality", q)
		await get_tree().create_timer(2.5).timeout
		print("quality %d: %d fps" % [q, Engine.get_frames_per_second()])
	var e := InputEventAction.new()
	e.action = "pause"
	e.pressed = true
	Input.parse_input_event(e)
	await get_tree().create_timer(0.3, true).timeout
	_check(get_tree().paused and main.menu.visible, "pause stops the game and opens the menu")
	get_viewport().get_texture().get_image().save_jpg("user://pause.jpg", 0.9)
	main.menu.closed.emit()
	_check(not get_tree().paused, "and closing it resumes")
	if not has_meta("bad"):
		print("PASS")
		get_tree().quit()
