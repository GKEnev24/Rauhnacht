class_name Fog
## What he has seen of the country. The map shows only that; clouds lie over the rest.
## A sheet of squares, 64 metres each: 0 is unseen, 255 seen. Game.state.seen holds it as text.

const CELL := 64.0
const CLOUDS := preload("res://assets/land/clouds.png")
const SIZE := Vector2i(480, 480)
## So wide was the sheet before the country grew to the west and the east; older journeys bring one of that size.
const NARROW := 160
## How far he sees as he walks, from the foot of a bell he has rung, and from a height.
const WALK := 300.0
const BELL := 950.0
const HEIGHT := 1250.0

static var _img: Image
static var _tex: ImageTexture
static var _last := Vector2.INF
static var _recalled := false


static func _sheet() -> Image:
	if _img == null:
		read(Game.state.seen)
	return _img


static func picture() -> Texture2D:
	_sheet()
	if _tex == null:
		_tex = ImageTexture.create_from_image(_img)
	return _tex


## Anything that is no such text is an empty sheet.
static func read(text: String) -> void:
	var bytes := PackedByteArray()
	if text != "":
		bytes = Marshalls.base64_to_raw(text).decompress(SIZE.x * SIZE.y, FileAccess.COMPRESSION_DEFLATE)
	_img = Image.create(SIZE.x, SIZE.y, false, Image.FORMAT_L8)
	if bytes.size() == SIZE.x * SIZE.y:
		_img.set_data(SIZE.x, SIZE.y, false, Image.FORMAT_L8, bytes)
	elif bytes.size() == NARROW * SIZE.y:
		_img.blit_rect(Image.create_from_data(NARROW, SIZE.y, false, Image.FORMAT_L8, bytes), Rect2i(0, 0, NARROW, SIZE.y), Vector2i((SIZE.x - NARROW) / 2, 0))
	_tex = null
	_last = Vector2.INF
	_recalled = text != ""


static func text() -> String:
	return Marshalls.raw_to_base64(_sheet().get_data().compress(FileAccess.COMPRESSION_DEFLATE))


static func seen(x: float, z: float) -> bool:
	var c := Vector2i(floori(x / CELL) + SIZE.x / 2, floori(z / CELL) + SIZE.y / 2)
	return Rect2i(Vector2i.ZERO, SIZE).has_point(c) and _sheet().get_pixelv(c).r > 0.45


## The part of the country he knows, 0 to 1.
static func share() -> float:
	return 1.0 - _sheet().get_data().count(0) / float(SIZE.x * SIZE.y)


static func reveal(x: float, z: float, r: float) -> void:
	var s := _sheet()
	var mid := Vector2(x, z) / CELL + Vector2(SIZE) / 2.0
	var k := r / CELL
	for j in range(maxi(floori(mid.y - k), 0), mini(ceili(mid.y + k), SIZE.y)):
		for i in range(maxi(floori(mid.x - k), 0), mini(ceili(mid.x + k), SIZE.x)):
			var v := clampf((k - mid.distance_to(Vector2(i + 0.5, j + 0.5))) / 1.6, 0.0, 1.0)
			if v > s.get_pixel(i, j).r:
				s.set_pixel(i, j, Color(v, v, v))
	if _tex:
		_tex.update(s)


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
		reveal(0.0, 0.0, 1150.0)
	for i: int in Game.state.shrines:
		reveal(Waysides.bells[i][1], Waysides.bells[i][3], BELL)
	for q: Array in Waysides.signs(true):
		reveal(q[0], q[1], WALK)
