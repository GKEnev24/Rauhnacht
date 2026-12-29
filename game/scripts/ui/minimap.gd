class_name Minimap
extends Control
## A round piece of his own map in the corner of the screen: it turns with his eye, so that what lies ahead is always up.

const R := 104.0
## Metres from the middle to the rim, on foot and in the saddle.
const WIDE := [115.0, 210.0]

var hud: Hud
var _holder := Control.new()
var _paper := TextureRect.new()
var _heart := TextureRect.new()
var _signs := Control.new()
var _reach := 115.0
var _t := 0.0
var _way := PackedVector2Array()
## What stands about: [x, z, size, icon, colour]
var _all: Array = []
var _houses: Array = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2.ONE * R * 2.0
	add_child(_holder)
	for q: Array in [[_paper, "wide_map", {"span": Chart.LAND / Chart.VALLEY, "seen": Fog.picture(), "clouds": Fog.CLOUDS, "veiled": 1.0}], [_heart, "map", {"laid": 1.0, "seen": Fog.picture(), "clouds": Fog.CLOUDS, "veiled": 1.0, "part": Chart.HEART}]]:
		q[0].texture = load("res://assets/land/%s.jpg" % q[1])
		q[0].expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		q[0].stretch_mode = TextureRect.STRETCH_SCALE
		q[0].material = Mats.shader("map", q[2])
		_holder.add_child(q[0])
	add_child(Look.fill(_signs))
	_signs.draw.connect(_draw_signs)
	for c: Control in [_holder, _paper, _heart, _signs]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE


## Off under the earth and wherever the country does not go on outside.
func _shown() -> bool:
	var p := hud.player
	return Game.settings.small_map and p and is_instance_valid(p) and p.global_position.y > -50.0 and not p.run_only and Game.state.mission >= 0


func _process(dt: float) -> void:
	visible = _shown() and hud._vitals > 0.01
	if not visible:
		return
	modulate.a = hud._vitals * 0.94
	position = Vector2(40.0, get_viewport_rect().size.y - 176.0 - R * 2.0)
	var p := hud.player
	_reach = lerpf(_reach, WIDE[1] if p.mount else WIDE[0], 1.0 - exp(-2.0 * dt))
	_t -= dt
	if _t <= 0.0:
		_t = 1.5
		_gather()
	var k := R / _reach
	var here := Vector2(p.global_position.x, p.global_position.z)
	_holder.position = Vector2.ONE * R
	_holder.rotation = p.yaw
	_paper.size = Chart.LAND * k
	_paper.position = -(here + Chart.LAND / 2.0) * k
	_heart.size = Vector2.ONE * Chart.VALLEY * k
	_heart.position = -(here + Vector2.ONE * Chart.VALLEY / 2.0) * k
	var middle := global_position + Vector2.ONE * R
	for c: TextureRect in [_paper, _heart]:
		(c.material as ShaderMaterial).set_shader_parameter("disc", Vector3(middle.x, middle.y, R))
	_signs.queue_redraw()


## Everything that has a seal on the big map and lies near enough; looked up now and then, not with every picture.
func _gather() -> void:
	var story: Director = get_tree().get_first_node_in_group("director")
	var p := hud.player
	if story == null or story.valley == null:
		return
	_all.clear()
	_houses.clear()
	var here := Vector2(p.global_position.x, p.global_position.z)
	var add := func(x: float, z: float, r: float, id: String, wax: Color) -> void:
		if here.distance_to(Vector2(x, z)) < WIDE[1] + 60.0:
			_all.append([x, z, r, id, wax])
	var v: Valley = story.valley
	for q: Array in v.wide.sites:
		if here.distance_to(Vector2(q[1], q[3])) < 520.0:
			for b: Array in q[6]:
				if Chart.HOUSES.has(b[0]) and Fog.seen(b[1], b[2]):
					_houses.append(b)
	for i in v.land.camps.size():
		var q: Array = v.land.camps[i]
		if Fog.seen(q[1], q[3]):
			add.call(q[1], q[3], 8.0, "camp", Chart.CLEARED if i in Game.state.camps else Chart.CAMP)
	for i: int in Game.state.shrines:
		add.call(v.land.shrines[i][1], v.land.shrines[i][3], 9.0, "bell", Chart.BELL)
	for q: Array in Waysides.signs():
		add.call(q[0], q[1], 7.5, q[2], Chart.CLEARED if q[3] else Chart.PLACE)
	for i: int in Carter.STOPS:
		if i != Carter.HOME and Fog.seen(Carter.STOPS[i][0], Carter.STOPS[i][1]):
			add.call(Carter.STOPS[i][0], Carter.STOPS[i][1], 8.0, "wheel", Chart.PLACE)
	for i: int in Stable.YARDS:
		if Fog.seen(Stable.YARDS[i][0], Stable.YARDS[i][1]):
			add.call(Stable.YARDS[i][0], Stable.YARDS[i][1], 8.0, "horseshoe", Chart.PLACE)
	add.call(Valley.HOME.x, Valley.HOME.z, 9.0, "house", Chart.HOME)
	var aim: Array = hud.aim
	_way = PackedVector2Array()
	if not aim.is_empty() and aim[0] != Vector3.INF and aim[0].y > -50.0:
		_way = Track.way(story, p.global_position, aim[0])


## Where a place lies on the round, before the rim cuts it off.
func _spot(x: float, z: float) -> Vector2:
	var p := hud.player
	return Vector2.ONE * R + (Vector2(x - p.global_position.x, z - p.global_position.z) * R / _reach).rotated(p.yaw)


func _seal(x: float, z: float, r: float, id: String, wax: Color, hold := false) -> void:
	var at := _spot(x, z) - Vector2.ONE * R
	if at.length() > R - r - 2.0:
		if not hold:
			return
		at = at.normalized() * (R - 4.0)
	Chart.seal(_signs, at + Vector2.ONE * R, r, id, wax)


func _draw_signs() -> void:
	var c := Vector2.ONE * R
	var p := hud.player
	var k := R / _reach
	for b: Array in _houses:
		var at := _spot(b[1], b[2])
		if at.distance_to(c) < R - 7.0:
			var wide: float = maxf(Chart.HOUSES[b[0]] * k, 3.0)
			_signs.draw_set_transform(at, p.yaw - float(b[3]))
			var roof := Chart.roof_of(b[0], wide)
			_signs.draw_rect(roof.grow(1.0), Chart.INK)
			_signs.draw_rect(roof, Chart.ROOF.get(b[0], Color("b4452f")))
	_signs.draw_set_transform(Vector2.ZERO)
	# The way he is on, dashed; only what lies inside the round
	for i in _way.size() - 1:
		var a := _spot(_way[i].x, _way[i].y)
		var b := _spot(_way[i + 1].x, _way[i + 1].y)
		var cut := Geometry2D.segment_intersects_circle(a, b, c, R - 5.0)
		var back := Geometry2D.segment_intersects_circle(b, a, c, R - 5.0)
		if a.distance_to(c) > R - 5.0:
			if cut < 0.0:
				continue
			a = a.lerp(b, cut)
		if b.distance_to(c) > R - 5.0:
			if back < 0.0:
				continue
			b = _spot(_way[i + 1].x, _way[i + 1].y).lerp(_spot(_way[i].x, _way[i].y), back)
		_signs.draw_dashed_line(a, b, Color(Look.BLOOD, 0.9), 3.0, 7.0, true, true)
	for q: Array in _all:
		_seal(q[0], q[1], q[2], q[3], q[4])
	for m: Array in Game.state.marks:
		_seal(m[0], m[1], 8.0, "flag", Chart.MARK)
	for m: Array in hud.marks:
		if m[0] == "ask" and (typeof(m[1]) != TYPE_OBJECT or is_instance_valid(m[1])):
			var v: Vector3 = m[1].global_position if m[1] is Node3D else m[1]
			_seal(v.x, v.z, 8.5, "subtitles", Chart.TASK)
	for f: Node in get_tree().get_nodes_in_group("fighters"):
		var foe := f as Foe
		if foe and foe.team != 0 and foe.awake and foe.alive() and foe.visible:
			var at := _spot(foe.global_position.x, foe.global_position.z)
			if at.distance_to(c) < R - 8.0:
				_signs.draw_circle(at, 5.0, Chart.INK, true, -1, true)
				_signs.draw_circle(at, 3.6, Color("d0261a"), true, -1, true)
	if p.mount == null and get_tree().current_scene is Node3D:
		var mare: Variant = get_tree().current_scene.get("mare")
		if mare and mare.visible:
			_seal(mare.global_position.x, mare.global_position.z, 7.5, "horseshoe", Chart.PLACE)
	if hud.goal != Vector3.INF and hud.goal.y > -50.0:
		_seal(hud.goal.x, hud.goal.z, 9.5, "story", Look.BLOOD, hud._followed == "" and not hud._roams)
	if not hud.aim.is_empty() and hud.aim[0] != Vector3.INF and hud._followed != "" and hud.aim[0].y > -50.0:
		_seal(hud.aim[0].x, hud.aim[0].z, 10.0, hud.aim[2], hud.aim[3], true)
	Chart.you(_signs, c, PI + angle_difference(p.yaw + PI, p.facing))
	# The rim, and where north is
	_signs.draw_arc(c, R - 1.0, 0, TAU, 96, Color(0.03, 0.025, 0.02, 0.95), 5.0, true)
	_signs.draw_arc(c, R - 3.6, 0, TAU, 96, Color(Look.BRASS, 0.75), 1.4, true)
	var n := c + Vector2.UP.rotated(p.yaw) * (R - 1.0)
	_signs.draw_circle(n, 10.5, Color(0.03, 0.025, 0.02), true, -1, true)
	var f := Look.font("caps")
	_signs.draw_string(f, n + Vector2(-10, 6), "N", HORIZONTAL_ALIGNMENT_CENTER, 20, 17, Look.BONE)
