class_name Loose
extends RigidBody3D
## A thing with a weight of its own: a barrel, a crate, a bucket. It is set down a little above the ground, falls and comes to rest
## as it likes; whoever walks into it pushes it, and a blow sends it flying or breaks it.
##
## Only what is near is awake. Further off the ground under it is not solid, so there it is held where it last lay.

## What is loose, how heavy it is, and whether it is round.
const KINDS := {
	"wine_barrel_01": [70.0, true], "wooden_barrels_01": [70.0, true], "wooden_crate_01": [35.0, false], "wooden_crate_02": [45.0, false],
	"wooden_bucket_01": [6.0, true], "wooden_bucket_02": [6.0, true], "wicker_basket_01": [4.0, true], "wicker_basket_02": [4.0, true],
	"jug_01": [3.0, true], "WoodenChair_01": [7.0, false], "wooden_stool_01": [5.0, true],
}
## What it is made of, and how many blows it stands.
const MADE := {
	"wine_barrel_01": ["cask", 3], "wooden_barrels_01": ["cask", 3], "wooden_crate_01": ["crate", 2], "wooden_crate_02": ["crate", 2], "wooden_bucket_01": ["bucket", 1], "wooden_bucket_02": ["bucket", 1],
	"wicker_basket_01": ["wicker", 1], "wicker_basket_02": ["wicker", 1], "jug_01": ["jug", 1], "WoodenChair_01": ["seat", 1], "wooden_stool_01": ["seat", 1], "stave": ["stave", 1],
	"fence": ["fence", 2], "spikes": ["spikes", 3],
}
const NEAR := 55.0
const FAR := 85.0
## How far above the ground it begins.
const DROP := 0.2

static var all: Array[Loose] = []

## Where it was put, and where it last lay still.
var _home: Transform3D
var _lay: Transform3D
var _fallen := false
var _tries := 0
var _kind := ""
var _box := AABB()


## Gives a thing that stands in the world already its weight. It must be upright. A set of things falls one by one.
## With land, each piece begins on the ground that is under itself, and not under the middle of them all.
static func make(thing: Node3D, kind: String, land: Terrain = null) -> void:
	var parts := thing.find_children("*", "MeshInstance3D", true, false)
	if kind == "wooden_barrels_01":
		for m: MeshInstance3D in parts:
			var whole := m.mesh.get_aabb().size.y > 0.6
			_body(m, [m], kind if whole else "stave", 70.0 if whole else 2.0, whole, land)
	else:
		_body(thing, parts, kind, KINDS[kind][0], KINDS[kind][1], land)


static func _body(thing: Node3D, parts: Array, kind: String, heavy: float, round_: bool, land: Terrain) -> void:
	var b := Loose.new()
	var at := thing.global_transform
	var box := AABB()
	for m: MeshInstance3D in parts:
		var part := (at.affine_inverse() * m.global_transform) * m.mesh.get_aabb()
		box = box.merge(part) if box.has_volume() else part
	var size := box.size * at.basis.get_scale()
	var s := CollisionShape3D.new()
	if round_:
		s.shape = CylinderShape3D.new()
		s.shape.height = size.y
		s.shape.radius = (size.x + size.z) / 4.0
	else:
		s.shape = BoxShape3D.new()
		s.shape.size = size
	s.position = box.get_center() * at.basis.get_scale()
	b.add_child(s)
	b._kind = kind
	b._box = AABB(box.position * at.basis.get_scale(), size)
	b.mass = heavy
	b.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	b.center_of_mass = s.position + Vector3.DOWN * size.y * 0.12
	b.physics_material_override = PhysicsMaterial.new()
	b.physics_material_override.friction = 1.0
	b.linear_damp = 0.4
	b.angular_damp = 2.5
	b.collision_layer = 1
	b.collision_mask = 1
	b.continuous_cd = true
	b.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	b.freeze = true
	# Beside the thing it is made of, never under a holder with a size of its own
	var home := thing.get_parent()
	while home is Node3D and not (home.global_basis.get_scale() - Vector3.ONE).is_zero_approx():
		home = home.get_parent()
	home.add_child(b)
	b.global_transform = Transform3D(at.basis.orthonormalized(), at.origin)
	thing.reparent(b)
	if land:
		# On the highest ground under it: what begins in a slope would fall through the world
		var y := -INF
		for x: float in [-0.5, 0.0, 0.5]:
			for z: float in [-0.5, 0.0, 0.5]:
				y = maxf(y, land.ground(b.global_transform * (s.position + Vector3(x * size.x, 0, z * size.z))).y)
		b.global_position.y = y - (s.position.y - size.y / 2.0) + 0.01
	b._home = b.global_transform
	b._lay = b._home
	all.append(b)


func _exit_tree() -> void:
	all.erase(self)


## Wakes what has come near and has solid ground under it, and holds what is left behind.
static func tend(eye: Vector3) -> void:
	for b in all:
		var d := b.global_position.distance_to(eye)
		if b.freeze:
			if d >= NEAR or b._tries >= 3:
				continue
			if b._grounded():
				b._wake()
			elif b.mass < 3.0 and b.global_position.y < -100.0:
				# A stave that lies inside the wall of a cave
				b.queue_free()
		elif b._lost():
			b._put_back()
		elif d > FAR:
			b.global_transform = b._lay
			b.freeze = true
		elif b.sleeping:
			b._lay = b.global_transform


func _grounded() -> bool:
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 1.0, global_position + Vector3.DOWN * 3.0, 1, [get_rid()])
	return not get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _wake() -> void:
	if not _fallen:
		global_position.y += DROP
		_fallen = true
	freeze = false


## Fallen through the world, or rolled off down the mountain before anybody touched it.
func _lost() -> bool:
	return global_position.y < _home.origin.y - 25.0 or not has_meta("struck") and global_position.distance_to(_home.origin) > 2.0


## Back to where it was put; after the third time it stays there.
func _put_back() -> void:
	freeze = true
	_tries += 1
	global_transform = _home
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	_lay = _home
	_fallen = false
	if _tries >= 3 and mass < 3.0:
		queue_free()


## A push of so many metres a second for something of forty kilos; heavy things go less far.
func shove(way: Vector3, at: Vector3) -> void:
	if freeze:
		return
	set_meta("struck", true)
	apply_impulse(way * minf(mass, 40.0), at - global_position)


## A blow sends flying what stands before him, however low it is, and breaks it if it has had enough. Says whether it met anything.
static func strike(who: Fighter, reach: float) -> bool:
	var ahead := who.forward()
	var met := false
	var n := 3 if who.size > 1.2 else (2 if who.move.get("heavy", false) else 1)
	for b: Loose in all.duplicate():
		var off := b.global_position - who.global_position
		var flat := Vector3(off.x, 0, off.z)
		if flat.length() < reach and absf(off.y) < 1.4 and flat.normalized().dot(ahead) > 0.5 and not b.freeze:
			b.shove(ahead * 3.6 + Vector3.UP * 1.3, b.global_position + b.global_basis * b.center_of_mass + Vector3.UP * 0.2)
			wear(b, n, ahead * 2.6)
			met = true
	# A fence or a row of stakes is as long as it is: he meets it wherever he stands
	for m: MeshInstance3D in who.get_tree().get_nodes_in_group("frail"):
		if m.global_position.distance_to(who.global_position) < 3.0 + reach and [0.25, 0.5, 0.8].any(func(k: float) -> bool: return _on(m, who.global_position + ahead * reach * k, 0.45)):
			wear(m, n, ahead * 2.6)
			met = true
	return met


## Everything breakable round a place: where a giant's club comes down.
static func burst(who: Node3D, at: Vector3, r: float) -> void:
	for b: Loose in all.duplicate():
		if not b.freeze and b.global_position.distance_to(at) < r:
			wear(b, 3, (b.global_position - at).normalized() * 3.0)
	for m: MeshInstance3D in who.get_tree().get_nodes_in_group("frail"):
		if m.global_position.distance_to(at) < r + 2.5 and _on(m, at, r):
			wear(m, 3, (m.global_position - at).normalized() * 3.0)


## Whether a place is within so much of a thing's own box, seen from above.
static func _on(m: MeshInstance3D, at: Vector3, more: float) -> bool:
	var p := m.global_transform.affine_inverse() * at
	var box := m.mesh.get_aabb().grow(more)
	return p.x > box.position.x and p.x < box.end.x and p.z > box.position.z and p.z < box.end.z and absf(p.y) < 2.0


## So many blows more for a loose thing, or for a fence that stands in the world. way: where it is driven.
static func wear(thing: Node3D, n: int, way: Vector3) -> void:
	if thing.is_queued_for_deletion() or thing.has_meta("kept"):
		return
	var loose := thing as Loose
	var made: Array = MADE[loose._kind if loose else thing.get_meta("made")]
	var had: int = thing.get_meta("worn", 0) + n
	thing.set_meta("worn", had)
	var box: AABB = loose._box if loose else (thing as MeshInstance3D).mesh.get_aabb()
	var mid := thing.global_transform * box.get_center()
	if made[0] != "jug":
		Fx.chips(thing, mid, way + Vector3.UP)
	if had < made[1]:
		Sound.play_at("clack", thing, -4.0, 0.7)
		return
	var root := thing.get_tree().current_scene
	Wreck.of(root, made[0], thing.global_transform, box, way)
	var light: bool = made[0] in ["jug", "wicker", "stave", "bucket", "seat"]
	Sound.play_at("shatter" if made[0] == "jug" else "smash", Wreck.all[-1], -7.0 if light else -1.0, randf_range(1.15, 1.3) if light else randf_range(0.88, 1.05))
	if made[0] in ["fence", "spikes"]:
		Fx.snow(Wreck.all[-1], mid, 18, 0.7)
	# What leaned on it or stood on it falls
	for b in all:
		if b != thing and not b.freeze and b.global_position.distance_to(mid) < 2.5:
			b.sleeping = false
	thing.queue_free()
