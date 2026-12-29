class_name Paths
extends Node3D
## Where one can walk: a map of the ground round the player, felt out with rays a little each frame, in the valley and in every room.
## When he moves on, what is known of it moves with him and only the new strip is felt out: at a gallop he would outrun it otherwise.
## Everyone who moves on their own asks it the way. It also knows which places the player cannot see.

const CELL := 0.75
const SIDE := 97
const HALF := 48
const STEP := 0.62
## Microseconds of a picture that it may take; more while there is no map at all.
const MAY := 900
const MAY_AT_FIRST := 3500

static var it: Paths

var player: Player
var _map: AStarGrid2D
var _y := PackedFloat32Array()
var _at := Vector2i.ZERO
var _level := 0.0
var _next: AStarGrid2D
var _ny := PackedFloat32Array()
var _nat := Vector2i.ZERO
var _open: Array[Vector2i] = []
var _head := 0
## The next row to be taken over from the map there is; SIDE when that is done or there is nothing to take.
var _row := SIDE
var _age := 0.0
var _body := CapsuleShape3D.new()


func _ready() -> void:
	it = self
	_body.radius = 0.40
	_body.height = 1.25


func _exit_tree() -> void:
	if it == self:
		it = null


static func _cell(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / CELL), floori(p.z / CELL))


func _physics_process(dt: float) -> void:
	if player == null or not player.is_inside_tree():
		return
	_age += dt
	var p := player.global_position
	if _next == null:
		var off := _cell(p) - _at
		var lost := _map == null or absf(p.y - _level) > 25.0 or maxi(absi(off.x), absi(off.y)) > 30
		if lost:
			_map = null
		var moved := maxi(absi(off.x), absi(off.y)) > 14
		# Now and then everything anew, for doors and what has been broken; not while he is on his way
		if lost or moved or _age > 5.0:
			_begin(p, moved and not lost)
	if _next:
		var till := Time.get_ticks_usec() + (MAY if _map else MAY_AT_FIRST)
		_take_over(till)
		if _row >= SIDE:
			_feel(till)


func _begin(p: Vector3, keep: bool) -> void:
	var from := p + Vector3.UP * 0.8
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 5.0, 1))
	if hit.is_empty():
		return
	if not keep:
		_age = 0.0
	_row = 0 if keep else SIDE
	_nat = _cell(p)
	_next = AStarGrid2D.new()
	_next.region = Rect2i(_nat - Vector2i(HALF, HALF), Vector2i(SIDE, SIDE))
	_next.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_next.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_next.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_next.update()
	_next.fill_solid_region(_next.region, true)
	_ny = PackedFloat32Array()
	_ny.resize(SIDE * SIDE)
	_ny.fill(INF)
	_open = [_nat]
	_head = 0
	_ny[_i(_nat, _nat)] = hit.position.y


static func _i(c: Vector2i, mid: Vector2i) -> int:
	return (c.y - mid.y + HALF) * SIDE + c.x - mid.x + HALF


## What both maps have in common, row by row. From the old one's edge it goes on.
func _take_over(till: int) -> void:
	var off := _nat - _at
	while _row < SIDE and Time.get_ticks_usec() < till:
		var z := _row + off.y
		if z >= 0 and z < SIDE:
			for x in range(maxi(0, -off.x), mini(SIDE, SIDE - off.x)):
				var y := _y[z * SIDE + x + off.x]
				var c := _nat + Vector2i(x - HALF, _row - HALF)
				if y == INF or not is_finite(y) and c == _nat:
					continue
				_ny[_row * SIDE + x] = y
				if is_finite(y):
					_next.set_point_solid(c, false)
					if z == 0 or z == SIDE - 1 or x + off.x == 0 or x + off.x == SIDE - 1:
						_open.append(c)
		_row += 1


func _feel(till: int) -> void:
	var space := get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.new()
	ray.collision_mask = 1
	var fit := PhysicsShapeQueryParameters3D.new()
	fit.shape = _body
	fit.collision_mask = 1
	while _head < _open.size() and Time.get_ticks_usec() < till:
		var c := _open[_head]
		_head += 1
		var y := _ny[_i(c, _nat)]
		for d: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
			var q := c + d
			if maxi(absi(q.x - _nat.x), absi(q.y - _nat.y)) > HALF or _ny[_i(q, _nat)] != INF:
				continue
			var at := Vector3((q.x + 0.5) * CELL, y, (q.y + 0.5) * CELL)
			ray.from = at + Vector3.UP * 1.0
			ray.to = at + Vector3.DOWN * 1.2
			var hit := space.intersect_ray(ray)
			if hit.is_empty() or absf(hit.position.y - y) > STEP or hit.normal.y < 0.6:
				continue
			fit.transform = Transform3D(Basis.IDENTITY, hit.position + Vector3.UP * 1.12)
			_ny[_i(q, _nat)] = hit.position.y
			if space.intersect_shape(fit, 1).is_empty() and not _walled(space, ray, hit.position):
				_next.set_point_solid(q, false)
				_open.append(q)
			else:
				_ny[_i(q, _nat)] = NAN
	if _head >= _open.size():
		_next.set_point_solid(_nat, false)
		_map = _next
		_y = _ny
		_at = _nat
		_level = _y[_i(_at, _at)]
		_next = null


## Walls are thinner than a square and hollow to a body standing astride them; crossed rays find them.
func _walled(space: PhysicsDirectSpaceState3D, ray: PhysicsRayQueryParameters3D, p: Vector3) -> bool:
	for h: float in [0.75, 1.35]:
		for d: Vector3 in [Vector3(0.46, h, 0), Vector3(0, h, 0.46), Vector3(0.33, h, 0.33), Vector3(0.33, h, -0.33)]:
			ray.from = p + d
			ray.to = p + d * Vector3(-1, 1, -1)
			if not space.intersect_ray(ray).is_empty():
				return true
	return false


func _free(c: Vector2i) -> bool:
	return _map.is_in_boundsv(c) and not _map.is_point_solid(c)


## The nearest walkable square, or one far away if there is none.
func _near(c: Vector2i, r := 3) -> Vector2i:
	if _free(c):
		return c
	var best := Vector2i(1 << 20, 0)
	for x in range(-r, r + 1):
		for y in range(-r, r + 1):
			var q := c + Vector2i(x, y)
			if _free(q) and (q - c).length_squared() < (best - c).length_squared():
				best = q
	return best


func _place(c: Vector2i) -> Vector3:
	return Vector3((c.x + 0.5) * CELL, _y[_i(c, _at)], (c.y + 0.5) * CELL)


## Nothing in the way between two squares.
func _clear(a: Vector2i, b: Vector2i) -> bool:
	var n := maxi(absi(b.x - a.x), absi(b.y - a.y)) * 2
	for i in range(1, n):
		if not _free(Vector2i((Vector2(a) + Vector2(0.5, 0.5)).lerp(Vector2(b) + Vector2(0.5, 0.5), float(i) / n).floor())):
			return false
	return true


## The next point to walk to on the way from one place to another. Where the map does not reach, the straight way.
static func toward(from: Vector3, to: Vector3) -> Vector3:
	if it == null or it._map == null or absf(from.y - it._level) > 25.0:
		return to
	var a := it._near(_cell(from))
	var b := it._near(_cell(to), 4)
	if not it._free(a) or not it._free(b) or it._clear(a, b):
		return to
	var way := it._map.get_id_path(a, b, true)
	if way.size() < 2:
		return to
	var k := 1
	while k + 1 < way.size() and k < 40 and it._clear(a, way[k + 1]):
		k += 1
	return it._place(way[k])


## True when one can walk from here to there.
static func reaches(from: Vector3, to: Vector3) -> bool:
	if it == null or it._map == null:
		return true
	var a := it._near(_cell(from))
	var b := it._near(_cell(to), 2)
	if not it._map.is_in_boundsv(a) or not it._map.is_in_boundsv(b):
		return not it._map.is_in_boundsv(_cell(from)) or not it._map.is_in_boundsv(_cell(to))
	return absf(it._y[_i(b, it._at)] - to.y) < 1.6 and (it._clear(a, b) or not it._map.get_id_path(a, b).is_empty())


## How many metres of this way are free, up to reach, for something so wide with its chest so high over the ground.
static func free_ahead(who: Node3D, way: Vector3, reach: float, wide: float, up: float, land: Terrain, skip: Array[RID] = []) -> float:
	var ball := SphereShape3D.new()
	ball.radius = wide
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = ball
	q.collision_mask = 1
	q.exclude = skip
	var from := who.global_position
	var to := from + way * reach
	to.y = maxf(from.y - reach * 0.6, land.ground(to).y) + up
	from.y = maxf(from.y, land.ground(from).y) + up
	q.transform.origin = from
	var space := who.get_world_3d().direct_space_state
	# Already in something: nothing would ever let it out again
	if not space.intersect_shape(q, 1).is_empty():
		return reach
	q.motion = to - from
	return space.cast_motion(q)[0] * reach


## The way nearest to the wanted one on which it does not run into anything.
static func past(who: Node3D, way: Vector3, reach: float, wide: float, up: float, land: Terrain, skip: Array[RID] = []) -> Vector3:
	for off: float in [0.0, 0.4, -0.4, 0.8, -0.8, 1.2, -1.2, 1.7, -1.7, 2.3, -2.3, PI]:
		var other := way.rotated(Vector3.UP, off)
		if free_ahead(who, other, reach, wide, up, land, skip) >= reach:
			return other
	return -way


## Room to stand here.
static func open(p: Vector3) -> bool:
	return it == null or it._map == null or it._free(_cell(p))


## Would the player see someone appear here?
static func seen(p: Vector3, far := 85.0) -> bool:
	if it == null or not it.is_inside_tree():
		return false
	var cam := it.get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_to(p) > far:
		return false
	var space := it.get_world_3d().direct_space_state
	for h: float in [0.4, 1.7]:
		var q := p + Vector3.UP * h
		# A margin round the picture: the camera turns quickly
		var l := cam.global_transform.affine_inverse() * q
		if l.z > 1.5 or absf(l.x) > (absf(l.z) + 2.0) * 1.55 or absf(l.y) > absf(l.z) + 3.0:
			continue
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(cam.global_position, q, 1)).is_empty():
			return true
	return false


## A walkable place out of sight near a point, or INF. Tries the far side of things and the ground behind the camera.
static func hidden(near: Vector3, least: float, most: float) -> Vector3:
	if it == null or it._map == null:
		return Vector3.INF
	var home := it._near(_cell(it.player.global_position))
	if not it._map.is_in_boundsv(home):
		return Vector3.INF
	for i in 48:
		var a := randf() * TAU
		var p := near + Vector3(sin(a), 0, cos(a)) * randf_range(least, most)
		var c := _cell(p)
		if not it._free(c):
			continue
		var at := it._place(c)
		if at.distance_to(it.player.global_position) < minf(least, 9.0) or seen(at):
			continue
		if not it._map.get_id_path(c, home).is_empty():
			return at
	return Vector3.INF
