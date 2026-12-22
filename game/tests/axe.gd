extends Node3D
## Development only: does the edge of the axe lead the swing? Prints, for each attack, how far the blade is turned from its path.
func _ready() -> void:
	for who: String in ["matthias", "percht_reaver"]:
		var p := Person.create(who)
		add_child(p)
		var axe := Mats.weapon("axe_3")
		p.hold(axe, "r", 0.2, p.skeleton.motion_scale)
		var grip := axe.basis
		for anim: String in ["light_1", "light_2", "light_3", "light_4", "heavy", "dash_attack", "riposte", "execute", "sweep", "backhand", "slam"]:
			var hit: Array = Person.moves[anim].hit
			axe.basis = grip * Basis(Vector3.UP, deg_to_rad(Fighter.TWIST.get(anim, 0.0)))
			var line := "%s %s" % [who, anim]
			for k in 3:
				var at := lerpf(hit[0], hit[1], k / 2.0)
				var seen: Array[Transform3D] = []
				for q: float in [-0.017, 0.017]:
					p.play(anim, 0.0)
					p.player.seek(maxf(at + q, 0.0), true)
					p.skeleton.force_update_all_bone_transforms()
					await get_tree().process_frame
					seen.append(axe.global_transform)
				var v := (seen[1] * Vector3(0, 0.35, 0) - seen[0] * Vector3(0, 0.35, 0)) / 0.034
				var b := seen[1].basis.orthonormalized()
				v -= b.y * v.dot(b.y)
				line += "  %.1fm/s %4.0f deg" % [v.length(), rad_to_deg(atan2(v.dot(b.x), v.dot(b.z)))]
			print(line)
	get_tree().quit()
