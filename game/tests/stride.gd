extends SceneTree
## How fast each walk really covers ground, and when in it the soles land. godot --headless --path game -s tests/stride.gd
func _init() -> void:
	var p := Person.create("matthias")
	root.add_child(p)
	var sk := p.skeleton
	for n: String in ["walk_f", "walk_b", "walk_l", "walk_r", "jog_f", "jog_b", "jog_l", "jog_r", "sprint", "shamble", "prowl", "guard_walk", "charge", "walk_old", "carry", "lurk"]:
		var a := Person.library().get_animation(n)
		var out := "%-10s %.2fs" % [n, a.length]
		for f: String in ["foot_l", "foot_r"]:
			var pos: Array[Vector3] = []
			for i in 61:
				pos.append(_at(sk, a, sk.find_bone(f), a.length * i / 60.0))
			var low := 1e9
			for q in pos:
				low = minf(low, q.y)
			var v := Vector3.ZERO
			var k := 0
			var down := -1
			for i in 60:
				if pos[i].y < low + 0.035 and pos[i + 1].y < low + 0.035:
					v += (pos[i + 1] - pos[i]) / (a.length / 60.0)
					k += 1
					if pos[posmod(i - 1, 60)].y >= low + 0.035:
						down = i
			v /= maxi(k, 1)
			out += "   %s v %.2f %.2f on %d/60 lands %.2f" % [f, v.x, v.z, k, down / 60.0]
		print(out)
	quit()

func _at(sk: Skeleton3D, a: Animation, bone: int, t: float) -> Vector3:
	var x := Transform3D.IDENTITY
	var b := bone
	while b >= 0:
		var r := sk.get_bone_rest(b)
		var path := NodePath("Skeleton3D:" + sk.get_bone_name(b))
		var tr := a.find_track(path, Animation.TYPE_ROTATION_3D)
		var tp := a.find_track(path, Animation.TYPE_POSITION_3D)
		if tr >= 0:
			r.basis = Basis(a.rotation_track_interpolate(tr, t))
		if tp >= 0:
			r.origin = a.position_track_interpolate(tp, t)
		x = r * x
		b = sk.get_bone_parent(b)
	return x.origin
