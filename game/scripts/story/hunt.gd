class_name Hunt
extends Node3D
## The Wild Hunt: dead riders on half-seen horses. They stand and watch, or ride somebody down.

const PACE := 17.0
const FAR := 70.0

var story: Director
## Each: node, horse, man, beat, home [place, facing], fade
var riders: Array[Dictionary] = []
var riding := false
## Where the ground is; under a roof the story says so.
var ground := Callable()
static var _mesh: Mesh


static func make(story_: Director, models: Array) -> Hunt:
	var h := Hunt.new()
	h.story = story_
	h.ground = story_.g
	story_.main.add_child(h)
	if _mesh == null:
		var scene: Node = load("res://assets/animals/animals.glb").instantiate()
		_mesh = (scene.find_child("horse", true, false) as MeshInstance3D).mesh
		scene.free()
	var hide := Mats.shader("horse")
	for i in models.size():
		var n := Node3D.new()
		h.add_child(n)
		var horse := MeshInstance3D.new()
		horse.mesh = _mesh
		horse.material_override = hide
		horse.rotation.y = PI
		horse.extra_cull_margin = 1.0
		n.add_child(horse)
		var man := Person.create(models[i])
		man.position = Vector3(0, 0.93, -0.02)
		n.add_child(man)
		man.loop("sit", 0.0)
		n.visible = false
		h.riders.append({"node": n, "horse": horse, "man": man, "beat": randf() * TAU, "home": [], "fade": 1.0, "still": 0.0})
	return h


## They sit their horses in a ring and look on.
func watch(c: Vector3, r: float, from := 0.0, spread := TAU) -> void:
	for i in riders.size():
		var a := from + spread * (i + 0.5) / riders.size()
		var p: Vector3 = ground.call(c.x + sin(a) * r, c.z + cos(a) * r)
		riders[i].home = [p, atan2(c.x - p.x, c.z - p.z)]
		_put(riders[i], p, riders[i].home[1], 0.0)
		riders[i].fade = 0.0


func _put(r: Dictionary, p: Vector3, face: float, moving: float) -> void:
	r.node.visible = true
	r.node.global_position = p
	r.node.rotation.y = face
	r.horse.set_instance_shader_parameter("moving", moving)


func _process(dt: float) -> void:
	for r: Dictionary in riders:
		if not r.node.visible:
			continue
		r.beat = fmod(r.beat + dt * (17.5 if riding and r.still <= 0.0 else 0.9), TAU * 40.0)
		r.horse.set_instance_shader_parameter("beat", r.beat)
		r.horse.set_instance_shader_parameter("fade", r.fade)
		r.man.visible = r.fade < 0.5


## They ride through a place and are gone again. Whoever stands in their way and is not safe is ridden down.
## who: the numbers of those that ride; wide: metres between them.
func ride(through: Vector3, dir: Vector3, who: Array, wide: float, safe: Callable, dmg: float, reach := FAR) -> void:
	riding = true
	dir = (dir * Vector3(1, 0, 1)).normalized()
	var side := Vector3(dir.z, 0, -dir.x)
	var face := atan2(dir.x, dir.z)
	var lanes := []
	for i in who.size():
		lanes.append([(i - (who.size() - 1) * 0.5) * wide, -absf(i - (who.size() - 1) * 0.5) * 2.4 - randf() * 2.0, randf() * TAU, false])
	for i in riders.size():
		riders[i].still = 0.0 if i in who else 1.0
	var s := -reach
	var kick := 0.0
	Sound.play("gallop", 3.0)
	while s < reach + 8.0:
		await get_tree().physics_frame
		var dt := get_physics_process_delta_time()
		s += PACE * dt
		kick -= dt
		var p := story.player.global_position
		story.player.shake(clampf(0.34 - absf(s) * 0.016, 0.0, 0.3))
		for i in who.size():
			var r: Dictionary = riders[who[i]]
			var l: Array = lanes[i]
			var along: float = s + l[1]
			var at: Vector3 = through + dir * along + side * (l[0] + sin(along * 0.09 + l[2]) * 0.7)
			r.fade = clampf(maxf((-along - reach + 16.0) / 12.0, (along - reach + 16.0) / 12.0), 0.0, 1.0)
			_put(r, ground.call(at.x, at.z), face, 1.0)
			r.man.position.y = 0.93 + 0.07 * sin(r.beat + 2.0)
			if kick <= 0.0 and r.fade < 0.6:
				Fx.snow(story.player, r.node.global_position + Vector3.UP * 0.2, 14, 1.2)
			var to: Vector3 = (p - r.node.global_position) * Vector3(1, 0, 1)
			if not l[3] and absf(to.dot(dir)) < 1.4 and absf(to.dot(side)) < maxf(wide * 0.5, 1.25):
				l[3] = true
				if not safe.call():
					var got := story.player.take(null, dmg, {"hard": true, "knock": true})
					if got != "dodged" and got != "miss":
						story.player.push = dir * 7.0
					# One of them is enough
					for o: Array in lanes:
						o[3] = true
		if kick <= 0.0:
			kick = 0.14
	for i: int in who:
		var r: Dictionary = riders[i]
		r.man.position.y = 0.93
		r.node.visible = false
		if not r.home.is_empty():
			_put(r, r.home[0], r.home[1], 0.0)
			r.fade = 0.0
	riding = false


func leave() -> void:
	for r: Dictionary in riders:
		if r.node.visible:
			Fx.snow(story.player, r.node.global_position + Vector3.UP, 60, 2.0)
	queue_free()
