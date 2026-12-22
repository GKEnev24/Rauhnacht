extends Node3D
## Development only. Someone lying down has to stay down while others make them rest again. lie.tscn (headless)
func _ready() -> void:
	var a := Actor.make(self, "jost", Vector3.ZERO)
	await get_tree().process_frame
	a.rest = "knockdown"
	a.person.play("knockdown", 0.0)
	a.person.player.seek(a.person.length("knockdown") - 0.02, true)
	a.person.player.pause()
	var top := 0.0
	for i in 150:
		if i % 30 == 0:
			a.person.loop(a.rest, 0.35)
		await get_tree().process_frame
		if i > 2:
			top = maxf(top, a.person.bone_position("head").y)
	print("LIE highest head %.2f m: %s" % [top, "ok" if top < 0.6 else "STANDS UP"])
	get_tree().quit()
