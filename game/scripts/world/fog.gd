class_name Fog
## What he has seen of the country. Clouds lie over the rest of the map, side by side and over each other. As soon as he gets under
## one, all of it is gone, not only the part where he walked.
## Game.state.seen holds a sheet of squares, 64 metres each, 255 where no cloud is left. From the days when the map was drawn step by
## step it may have any shape: every cloud that touches something he had seen then is gone as well.

const CELL := 64.0
const SIZE := Vector2i(480, 480)
## So wide was the sheet before the country grew to the west and the east; older journeys bring one of that size.
const NARROW := 160
## How far beside him a cloud may begin and still lift: as he walks, from the foot of a bell he has rung, and from a height.
const WALK := 60.0
const BELL := 350.0
const HEIGHT := 700.0
## The clouds: how many to the south and to the east, how far apart, and half the width and the height of the oval that each one covers.
const DOWN := 31
const ACROSS := 17
const APART := Vector2(1920, 1024)
const OVAL := Vector2(1280, 800)

## Where they hang, row by row from the north, and which are gone.
static var clouds := PackedVector2Array()
static var gone := PackedByteArray()
## How many clouds still lie over each square
static var _over := PackedByteArray()
static var _seen := PackedByteArray()
static var _last := Vector2.INF
static var _recalled := false


static func _ready_made() -> void:
	if _seen.is_empty():
		read(Game.state.seen)


## Squares under a cloud, or within r metres of it: for each row its number, the first one and the one after the last.
static func _under(i: int) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	var mid := clouds[i] / CELL + Vector2(SIZE) / 2.0
	var half := OVAL / CELL
	for j in range(maxi(ceili(mid.y - half.y - 0.5), 0), mini(floori(mid.y + half.y - 0.5) + 1, SIZE.y)):
		var v := (j + 0.5 - mid.y) / half.y
		var w := sqrt(maxf(1.0 - v * v, 0.0)) * half.x
		var a := maxi(ceili(mid.x - w - 0.5), 0)
		var b := mini(floori(mid.x + w - 0.5) + 1, SIZE.x)
		if b > a:
			out.append(Vector3i(j * SIZE.x, a, b))
	return out


## Anything that is no such text is an empty sheet.
static func read(text: String) -> void:
	if clouds.is_empty():
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		for j in DOWN:
			for i in ACROSS:
				clouds.append((Vector2(i + (0.25 if j % 2 else -0.25), j) - Vector2(ACROSS - 1, DOWN - 1) / 2.0) * APART + Vector2(rng.randf_range(-110, 110), rng.randf_range(-70, 70)))
	var many := SIZE.x * SIZE.y
	var old := PackedByteArray()
	if text != "":
		old = Marshalls.base64_to_raw(text).decompress(many, FileAccess.COMPRESSION_DEFLATE)
	if old.size() == NARROW * SIZE.y:
		var wide := Image.create(SIZE.x, SIZE.y, false, Image.FORMAT_L8)
		wide.blit_rect(Image.create_from_data(NARROW, SIZE.y, false, Image.FORMAT_L8, old), Rect2i(0, 0, NARROW, SIZE.y), Vector2i((SIZE.x - NARROW) / 2, 0))
		old = wide.get_data()
	_seen = PackedByteArray()
	_seen.resize(many)
	_over = _seen.duplicate()
	gone = PackedByteArray()
	gone.resize(clouds.size())
	var lift := []
	for i in clouds.size():
		var known := false
		for q in _under(i):
			for k in range(q.x + q.y, q.x + q.z):
				_over[k] += 1
			if not known and old.size() == many:
				for k in range(q.x + q.y, q.x + q.z):
					if old[k] > 114:
						known = true
						break
		if known:
			lift.append(i)
	for i: int in lift:
		_lift(i)
	Cloudcover.looked = PackedByteArray()
	_last = Vector2.INF
	_recalled = text != ""


static func _lift(i: int) -> void:
	gone[i] = 1
	for q in _under(i):
		for k in range(q.x + q.y, q.x + q.z):
			_over[k] -= 1
			if _over[k] == 0:
				_seen[k] = 255


static func text() -> String:
	_ready_made()
	return Marshalls.raw_to_base64(_seen.compress(FileAccess.COMPRESSION_DEFLATE))


static func seen(x: float, z: float) -> bool:
	_ready_made()
	var c := Vector2i(floori(x / CELL) + SIZE.x / 2, floori(z / CELL) + SIZE.y / 2)
	return Rect2i(Vector2i.ZERO, SIZE).has_point(c) and _seen[c.y * SIZE.x + c.x] > 0


## The part of the country he knows, 0 to 1.
static func share() -> float:
	_ready_made()
	return _seen.count(255) / float(SIZE.x * SIZE.y)


## Lifts every cloud that begins within r metres of a place.
static func reveal(x: float, z: float, r: float) -> void:
	_ready_made()
	var half := OVAL + Vector2(r, r)
	for i in clouds.size():
		if gone[i] == 0 and ((clouds[i] - Vector2(x, z)) / half).length_squared() < 1.0:
			_lift(i)


## The map that the peddler sells: every village, and nothing between them.
static func charted() -> void:
	for q: Array in Waysides.bells:
		reveal(q[1], q[3], WALK)


static func walk(p: Vector3) -> void:
	var here := Vector2(p.x, p.z)
	if _last.distance_to(here) > 24.0:
		_last = here
		reveal(p.x, p.z, WALK)


## A journey from before the map was drawn step by step: what he must have seen comes back.
static func recall() -> void:
	if _recalled:
		return
	_recalled = true
	if Game.state.mission > 1:
		reveal(0.0, 0.0, BELL)
	for i: int in Game.state.shrines:
		reveal(Waysides.bells[i][1], Waysides.bells[i][3], BELL)
	for q: Array in Waysides.signs(true):
		reveal(q[0], q[1], WALK)
