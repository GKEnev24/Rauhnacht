extends SceneTree
## How far each move carries the hips away from where the game thinks the body stands. godot --headless --path game -s tests/drift.gd
func _init() -> void:
	var p := Person.create("matthias")
	root.add_child(p)
	var sk := p.skeleton
	var b := sk.find_bone("pelvis")
	for n in Person.library().get_animation_list():
		var a := Person.library().get_animation(n)
		var tr := a.find_track(NodePath("Skeleton3D:pelvis"), Animation.TYPE_POSITION_3D)
		if tr < 0:
			continue
		var par := sk.get_bone_parent(b)
		var g := sk.get_bone_global_rest(par) if par >= 0 else Transform3D.IDENTITY
		var out := ""
		var most := 0.0
		for i in 9:
			var q := g * a.position_track_interpolate(tr, a.length * i / 8.0)
			most = maxf(most, Vector2(q.x, q.z).length())
			out += " (%.2f %.2f %.2f)" % [q.x, q.y, q.z]
		if most > 0.3:
			print("%-12s %.2fs %.2f %s" % [n, a.length, most, out])
	quit()
