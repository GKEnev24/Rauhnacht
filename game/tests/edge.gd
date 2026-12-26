extends Node
## Runs out of the valley on every side and prints how far that goes.
func _ready() -> void:
	var main: Main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	while main.story == null or main.story.player == null:
		await get_tree().process_frame
	await get_tree().create_timer(2.0).timeout
	for side: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		main.story.stage(main.valley.terrain.ground(side * 738.0) + Vector3.UP * 0.5, 0.0)
		for i in 90:
			await get_tree().physics_frame
			main.player.velocity = side * 9.0 + Vector3.UP * main.player.velocity.y
			main.player.move_and_slide()
		print("EDGE ", side, " ends at ", main.player.global_position.round(), " ground ", roundf(main.valley.terrain.ground(main.player.global_position).y))
	Game.leave()
