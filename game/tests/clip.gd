extends Node3D
## Development only. Lists what stands inside something else in the valley: props and buildings by their edges, trees by trunk and crown. clip.tscn
func _ready() -> void:
	var v := Valley.new()
	add_child(v)
	for i in 4:
		await get_tree().physics_frame
	var s := get_world_3d().direct_space_state
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var seen := {}
	for m: MeshInstance3D in v.find_children("*", "MeshInstance3D", true, false):
		var own: Array[RID] = []
		for b: Node in m.get_children():
			if b is StaticBody3D:
				own.append(b.get_rid())
		if own.is_empty() and not m.mesh is ArrayMesh or m.get_parent() is Terrain or m == v.ice:
			continue
		var f := m.mesh.get_faces()
		if f.is_empty():
			continue
		own.append(v.terrain.find_children("*", "StaticBody3D", true, false)[0].get_rid())
		var hits := {}
		for k in 900:
			var t := rng.randi() % (f.size() / 3) * 3
			var a := m.global_transform * f[t + k % 3]
			var b := m.global_transform * f[t + (k + 1) % 3]
			if a.distance_to(b) < 0.02:
				continue
			var q := PhysicsRayQueryParameters3D.create(a, b, 1, own)
			q.hit_back_faces = true
			var h := s.intersect_ray(q)
			if not h.is_empty() and _top(h.collider) != _top(m):
				hits.get_or_add(_name(h.collider), []).append(h.position)
		for o: String in hits:
			if hits[o].size() < 6:
				continue
			var key := [_name(m), o]
			key.sort()
			var at: Vector3 = hits[o][0]
			var id := "%s x %s %d %d" % [key[0], key[1], roundi(at.x / 4), roundi(at.z / 4)]
			if not seen.has(id):
				seen[id] = true
				print("CLIP %4d  %s  x  %s  at (%.1f, %.1f, %.1f)" % [hits[o].size(), _name(m), o, at.x, at.y, at.z])
	# Trees against walls and roofs
	var d := FileAccess.get_file_as_bytes("res://assets/land/trees.bin").to_float32_array()
	var c := CylinderShape3D.new()
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = c
	q.collision_mask = 1
	for i in range(0, d.size(), 6):
		for part: Array in [[0.35, 0.3, 2.5], [1.5, 3.5, 7.0]]:
			c.radius = part[0] * d[i + 4]
			c.height = part[2] - part[1]
			q.transform.origin = Vector3(d[i], d[i + 1] + (part[1] + part[2]) / 2.0, d[i + 2])
			for h: Dictionary in s.intersect_shape(q, 6):
				var n := _name(h.collider)
				if n != "" and n != "Valley" and n != "Terrain":
					print("TREE %s %d in %s at (%.1f, %.1f, %.1f)" % ["trunk" if part[1] < 1.0 else "crown", int(d[i + 5]), n, d[i], d[i + 1], d[i + 2]])
	print("CLIP done")
	get_tree().quit()


## The thing in the valley a part belongs to.
func _top(n: Node) -> Node:
	while n.get_parent() and not n.get_parent() is Valley:
		n = n.get_parent()
	return n


func _name(n: Node) -> String:
	if n is StaticBody3D and n.get_parent() is Valley:
		return "Valley"
	n = _top(n)
	var parts: Array = [n] if n is MeshInstance3D else n.find_children("*", "MeshInstance3D", true, false)
	if n is Terrain or parts.is_empty():
		return "Terrain"
	var m: Mesh = parts[0].mesh
	for b: String in Mats._scenes["_b"]:
		if Mats._scenes["_b"][b] == m:
			return b
	return "%s/%s" % [String(n.name).rstrip("0123456789").trim_prefix("@"), parts[0].name]
