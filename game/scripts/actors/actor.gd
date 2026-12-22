class_name Actor
extends Node3D
## Someone in a scene: stands, turns, walks where told, talks.

signal arrived

var person: Person
var who := ""
var rest := "idle"
var facing := 0.0
var watch: Node3D
var _goal := Vector3.INF
var _speed := 1.5
var _once := 0.0


static func make(parent: Node, name_: String, at: Vector3, face := 0.0, anim := "idle", model := "") -> Actor:
	var a := Actor.new()
	a.who = name_
	a.rest = anim
	a.facing = face
	a.person = Person.create(model if model != "" else name_)
	a.add_child(a.person)
	parent.add_child(a)
	a.global_position = at
	a.rotation.y = face
	a.person.loop(anim, 0.0)
	a.person.player.seek(randf() * 1.5)
	return a


func walk(p: Vector3, speed := 1.45) -> void:
	_goal = p
	_speed = speed


## A gesture, then back to resting.
func act(anim: String, speed := 1.0) -> void:
	person.play(anim, 0.2, speed)
	_once = person.length(anim) / speed - 0.2


func look(p: Vector3) -> void:
	var d := p - global_position
	if Vector2(d.x, d.z).length() > 0.05:
		facing = atan2(d.x, d.z)


func _physics_process(dt: float) -> void:
	if _goal != Vector3.INF:
		var d := (_goal - global_position) * Vector3(1, 0, 1)
		if d.length() < 0.15:
			_goal = Vector3.INF
			person.loop(rest, 0.3)
			arrived.emit()
		else:
			facing = rotate_toward(facing, atan2(d.x, d.z), 7.0 * dt)
			global_position += d.normalized() * minf(_speed * dt, d.length())
			person.loop("sprint" if _speed > 5.0 else ("jog_f" if _speed > 2.5 else "walk_f"), 0.25, clampf(_speed / (1.45 if _speed <= 2.5 else 4.6), 0.7, 1.3) / maxf(person.skeleton.motion_scale, 0.7))
			_drop()
	elif _once > 0.0:
		_once -= dt
		if _once <= 0.0:
			person.loop(rest, 0.3)
	if watch and is_instance_valid(watch) and _goal == Vector3.INF:
		look(watch.global_position)
	rotation.y = rotate_toward(rotation.y, facing, 5.0 * dt) if absf(angle_difference(rotation.y, facing)) > 0.01 else facing


func _drop() -> void:
	var from := global_position + Vector3.UP * 1.2
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 4.0, 1))
	if not hit.is_empty():
		global_position.y = lerpf(global_position.y, hit.position.y, 0.3)
