class_name Cloudcover
extends Control
## The clouds that still lie over a map (world/fog.gd), painted one by one. One that is gone since this map was last looked at parts
## before his eyes. Whoever shows the map says with lay() what part of the country it is.

const SHEET := preload("res://assets/land/clouds.png")
## The oval that a cloud covers is so much of its picture (CORE in tools/make_clouds.py).
const CORE := 0.82
const PARTING := 1.3

## Which were gone when he last closed the great map; empty: there is nothing to compare with.
static var looked := PackedByteArray()

## Keeps in mind what it showed, for the next time.
var minds := false
var _middle := Vector2.ZERO
var _scale := 0.0
var _origin := Vector2.ZERO
var _reach := Vector2.ZERO
var _shown := PackedByteArray()
## Those that are just parting: number, and how far they are, 0 to 1
var _parting := {}


func _init(minds_ := false) -> void:
	minds = minds_
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	material = Mats.shader("clouds")


func _ready() -> void:
	Fog._ready_made()
	_shown = (looked if minds and not looked.is_empty() else Fog.gone).duplicate()
	draw.connect(_paint)


## middle: the place in the country that lies at origin; scale: units of the screen to a metre; reach: how far the view goes from there.
func lay(middle: Vector2, scale_: float, origin: Vector2, reach: Vector2) -> void:
	if middle == _middle and scale_ == _scale and origin == _origin:
		return
	_middle = middle
	_scale = scale_
	_origin = origin
	_reach = reach
	(material as ShaderMaterial).set_shader_parameter("metre", _scale)
	queue_redraw()


func _process(dt: float) -> void:
	if _shown != Fog.gone:
		for i in _shown.size():
			if Fog.gone[i] > _shown[i]:
				_parting[i] = 0.0
		_shown = Fog.gone.duplicate()
		queue_redraw()
	if minds:
		looked = _shown
	if _parting.is_empty():
		return
	for i: int in _parting.keys():
		_parting[i] += dt / PARTING
		if _parting[i] >= 1.0:
			_parting.erase(i)
	queue_redraw()


## Next to known land they are pale, behind that grey, and dark in the depth.
func _light(i: int) -> float:
	var row := i / Fog.ACROSS
	var col := i % Fog.ACROSS
	var best := 0.0
	for j in range(maxi(row - 2, 0), mini(row + 3, Fog.DOWN)):
		for k in range(maxi(col - 1, 0), mini(col + 2, Fog.ACROSS)):
			if Fog.gone[j * Fog.ACROSS + k]:
				best = maxf(best, 1.0 if absi(j - row) < 2 else 0.45)
	return best


func _paint() -> void:
	if _scale <= 0.0:
		return
	var whole := Fog.OVAL * 2.0 / CORE * _scale
	var one := Vector2(SHEET.get_size()) / Vector2(3, 2)
	var lying := []
	for i in Fog.clouds.size():
		var t: float = _parting.get(i, -1.0)
		if Fog.gone[i] and t < 0.0:
			continue
		var at := (Fog.clouds[i] - _middle) * _scale
		if absf(at.x) > _reach.x + whole.x * 0.6 or absf(at.y) > _reach.y + whole.y * 0.6:
			continue
		lying.append([i, _origin + at, maxf(t, 0.0), _light(i) if t < 0.0 else 1.0])
	# The shade they cast on the land, then they themselves, the southern ones before the northern ones
	for shade: bool in [true, false]:
		for q: Array in lying:
			if shade and q[3] < 1.0:
				continue
			var big: Vector2 = whole * (1.0 + 0.22 * q[2])
			var corner: Vector2 = q[1] - big / 2.0 + (Vector2(55, 75) * _scale if shade else Vector2(0, -260.0 * _scale * q[2] * q[2]))
			var kind: int = (q[0] * 7) % 3 + (3 if q[3] >= 1.0 else 0)
			if q[0] % 2:
				big.x = -big.x
			draw_texture_rect_region(SHEET, Rect2(corner, big), Rect2(Vector2(kind % 3, kind / 3) * one, one), Color(q[3], fmod(q[0] * 0.381, 1.0), 0.0 if shade else 1.0, (1.0 - smoothstep(0.0, 1.0, q[2])) * (0.34 if shade else 1.0)))
