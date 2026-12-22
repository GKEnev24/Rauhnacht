extends Node3D
## Development only. Feels out the ground round every house and prints whether the map leaks inside. leak.tscn
func _ready() -> void:
	var floor_ := StaticBody3D.new()
	var s := CollisionShape3D.new()
	s.shape = WorldBoundaryShape3D.new()
	floor_.add_child(s)
	add_child(floor_)
	var paths := Paths.new()
	add_child(paths)
	var who := Player.new()
	paths.set_physics_process(false)
	for kind: String in ["house_a", "house_b", "house_c", "house_d", "manor", "inn", "church", "barn", "chapel"]:
		if Mats.building(kind) == null:
			continue
		for turn: float in [0.0, PI / 2.0]:
			var b := Mats.building(kind, 0.0)
			b.rotation.y = turn
			add_child(b)
			Mats.solid(b)
			for i in 3:
				await get_tree().physics_frame
			paths._map = null
			paths._begin(Vector3(16, 0, 16))
			while paths._next:
				paths._feel(4000)
			var rows := []
			for z in range(-9, 10):
				var row := ""
				for x in range(-9, 10):
					row += "." if paths._free(Vector2i(x, z)) else "#"
				rows.append(row)
			print(kind, " ", turn, "\n", "\n".join(rows))
			b.free()
	who.free()
	get_tree().quit()
