extends Node3D
## Development only. Measures the open floor of every boss room. rooms.tscn
func _ready() -> void:
	for q: Array in [["mine", -14, -108, -1], ["lair", 0, -62, 3], ["nave", 0, -4, 3], ["burrow", 4, -82, 3], ["salt", -10, -92, 3], ["crypt", 0, -100, -3], ["city", 0, -138, 3], ["hall", 0, -70, 3]]:
		var b := Mats.building(q[0], 0.0)
		add_child(b)
		Mats.solid(b)
		await get_tree().physics_frame
		await get_tree().physics_frame
		await get_tree().physics_frame
		var s := get_world_3d().direct_space_state
		var c := Vector3(q[1], q[3], q[2])
		var h := s.intersect_ray(PhysicsRayQueryParameters3D.create(c, c + Vector3.DOWN * 30, 1))
		if h.is_empty():
			print(q, " no floor"); b.free(); continue
		var f: Vector3 = h.position
		var out := []
		for i in 24:
			var d := Vector3(sin(i * TAU / 24), 0, cos(i * TAU / 24))
			var r := s.intersect_ray(PhysicsRayQueryParameters3D.create(f + Vector3.UP, f + Vector3.UP + d * 45, 1))
			out.append(45 if r.is_empty() else roundi(f.distance_to(r.position)))
		var ys := []
		for i in 12:
			var p := f + Vector3(sin(i * TAU / 12), 0, cos(i * TAU / 12)) * 10.0 + Vector3.UP * 2
			var r := s.intersect_ray(PhysicsRayQueryParameters3D.create(p, p + Vector3.DOWN * 9, 1))
			ys.append(null if r.is_empty() else snappedf(r.position.y - f.y, 0.1))
		print(q[0], " floor ", f, " walls ", out, " heights at 10m ", ys)
		b.free()
	get_tree().quit()
