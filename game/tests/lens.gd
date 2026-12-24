extends Node3D
## Development only. Runs the hero through every building with the camera swinging and checks that the lens never leaves the room. lens.tscn (headless)
func _ready() -> void:
	for kind: String in ["mine", "lair", "nave", "burrow", "salt", "crypt", "city", "hall"]:
		var b := Mats.building(kind, 0.0)
		add_child(b)
		Mats.solid(b)
		for i in 3:
			await get_tree().physics_frame
		var p := Player.new()
		add_child(p)
		p.add_to_group("player")
		p.set_physics_process(false)
		var space := get_world_3d().direct_space_state
		var spots := 0
		var bad := 0
		var short := 0
		var worst := Vector3.ZERO
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		for x in range(-40, 41, 2):
			for z in range(-150, 21, 2):
				var top := Vector3(x + rng.randf(), 1.8, z + rng.randf())
				var body := PhysicsShapeQueryParameters3D.new()
				var cap := CapsuleShape3D.new()
				cap.radius = 0.36
				cap.height = 1.75
				body.shape = cap
				body.collision_mask = 1
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(top, top + Vector3.DOWN * 8, 1))
				if hit.is_empty():
					continue
				body.transform.origin = hit.position + Vector3.UP * 0.95
				if not space.intersect_shape(body, 1).is_empty():
					continue
				spots += 1
				p.global_position = hit.position
				p._cam_at = hit.position + Vector3(rng.randf_range(-0.4, 0.4), 1.52, rng.randf_range(-0.4, 0.4))
				p._cam_dist = 3.9
				for k in 12:
					p.yaw = k * TAU / 12.0
					p.pitch = rng.randf_range(-0.7, 0.4)
					p._camera(0.016)
					var head := p.global_position + Vector3.UP * 1.52
					var q := PhysicsRayQueryParameters3D.create(head, p.cam.global_position, 1)
					q.hit_back_faces = true
					# Straight to the pivot, then the shoulder, then the lens, as the camera itself goes
					var lens := PhysicsShapeQueryParameters3D.new()
					var dot := SphereShape3D.new()
					dot.radius = 0.1
					lens.shape = dot
					lens.collision_mask = 1
					lens.transform.origin = p.cam.global_position
					if not space.intersect_shape(lens, 1).is_empty() or not space.intersect_ray(q).is_empty() and space.intersect_ray(PhysicsRayQueryParameters3D.create(p.cam.global_position, p.cam.global_position + Vector3.DOWN * 12, 1)).is_empty():
						bad += 1
						worst = p.global_position
					if p._cam_dist < 0.75:
						short += 1
		print("LENS %s: %d spots, %d views, %d in a wall, %d very close %s" % [kind, spots, spots * 12, bad, short, worst if bad else ""])
		p.free()
		b.free()
	get_tree().quit()
