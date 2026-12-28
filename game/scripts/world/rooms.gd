class_name Rooms
extends Node3D
## The houses from within. Every house is hollow, with the floors one sees from the street; its door swings open for whoever comes to
## it. What stands in the rooms is there only while somebody is near: then the painted glow leaves the windows, and one looks through them.
## Town says who lives there. Places in a house are written as [x, floor, z], seen from its middle with the door towards +z.

## How high the walls of the lower floor are, how high all walls are, and how high the roof is on top of them; as in tools/blender/buildings.py.
const HIGH := {"house_a": [2.6, 5.0, 2.6], "house_b": [2.5, 2.5, 2.7], "house_c": [2.7, 5.2, 3.0], "house_d": [2.6, 4.9, 2.9], "inn": [3.0, 5.7, 3.6], "manor": [3.6, 7.0, 4.2], "farm": [2.7, 2.7, 3.2]}
## Where a wall divides the upper floor, and how far back the doorway in it is.
const WALL := {"inn": 0.0, "manor": 0.9}
const GROUND := 0.50
const STAIR := 1.0
## How many houses are furnished at once, by quality; one more may linger. Each has two probes, and the engine crashes when more are in the picture
## than reflection_count in project.godot has room for.
const MOST: Array[int] = [2, 3, 3, 4]
const NEAR := 22.0
const GONE := 34.0
const THINGS: Array[String] = ["scandinavian_masonry_heater", "WoodenTable_01", "painted_wooden_bench", "GothicCommode_01", "wooden_bookshelf_worn", "wooden_barrels_01", "wine_barrel_01", "spinning_wheel_01", "wooden_stool_01",
	"wooden_bowl_01", "jug_01", "wooden_candlestick", "brass_pot_01", "wooden_cutting_board", "wicker_basket_01", "wooden_bucket_01", "wooden_crate_01", "book_encyclopedia_set_01"]

static var it: Rooms

## The furnished houses, by the number of their node: {node, kind, root, jobs, ready, age, lamps}
var open := {}
var air: Atmosphere
var valley: Valley
var player: Player
## The house the player is in, or null.
var within: MeshInstance3D
var _t := 0.0
var _close: Array = []


func _ready() -> void:
	it = self


func _exit_tree() -> void:
	if it == self:
		it = null
		RenderingServer.global_shader_parameter_set("hearths", 1.0)


# ---- Where things are ----

static func half(kind: String) -> Vector2:
	return Vector2(Town.HOUSES[kind][1] / 2.0, Town.HOUSES[kind][0])


static func floors(kind: String) -> int:
	return 2 if HIGH[kind][1] > HIGH[kind][0] else 1


## The height of a floor: 0 below, 1 above.
static func level(kind: String, f: int) -> float:
	return GROUND + (HIGH[kind][0] + 0.03 if f else 0.0)


## From where to where the stairs go.
static func climb(kind: String) -> Vector2:
	var x := -half(kind).x + 1.17
	return Vector2(x, x + (HIGH[kind][0] + 0.03) * 1.15)


static func put(kind: String, x: float, f: int, z: float) -> Vector3:
	return Vector3(x, level(kind, f), z)


## Four beds: [where, turned by]. Upstairs their heads are at the front wall, otherwise at the back.
static func bed(kind: String, i: int) -> Array:
	var h := half(kind)
	if floors(kind) == 2:
		return [put(kind, [-h.x + 0.80, -h.x + 2.25, h.x - 2.25, h.x - 0.80][i], 1, h.y - 1.20), PI]
	if kind == "farm":
		return [put(kind, [3.80, 2.55, -3.80, -2.75][i], 0, -h.y + 1.20), 0.0]
	return [put(kind, -h.x + 0.72 + i * 1.02, 0, -h.y + 1.20), 0.0]


## Where somebody stands who has just got up.
static func beside(kind: String, i: int) -> Vector3:
	var b := bed(kind, i)
	return b[0] + Vector3(0, 0, 1.45 if b[1] == 0.0 else -1.45)


## Where the stove is, behind it the stack of the chimney.
static func stove(kind: String) -> Vector3:
	var h := half(kind)
	return put(kind, -1.35, 0, -h.y + 0.62) if kind == "farm" else put(kind, h.x * 0.45 + 0.10, 0, -h.y * 0.35 + 0.80)


static func table(kind: String) -> Vector3:
	var h := half(kind)
	return put(kind, -h.x + 1.62, 0, h.y - 1.75)


## Where those are who are up: [where, facing, pose]. Two sit at the table with their faces to the room.
static func spots(kind: String) -> Array:
	var t := table(kind)
	var s := stove(kind)
	var h := half(kind)
	return [[t + Vector3(1.12, 0, -0.50), 1.75, "sit"], [t + Vector3(1.12, 0, 0.55), 1.35, "sit"], [s + Vector3(-1.05, 0, 1.15), 0.6, "arms_folded"], [Vector3(h.x - 0.95, GROUND, h.y - 2.35), -1.2, "idle"]]


## The way from the street to a place within, corner by corner.
static func way(kind: String, to: Vector3) -> Array:
	var h := half(kind)
	var x := Valley.door_x(h.x * 2.0)
	var out := [Vector3(x, 0.44, h.y + 1.0), put(kind, x, 0, h.y - 1.6)]
	if to.y > GROUND + 1.0:
		var c := climb(kind)
		var z := -h.y + 0.17 + (STAIR - 0.1) / 2.0
		out.append_array([put(kind, c.x - 0.55, 0, z + 0.9), put(kind, c.x - 0.45, 0, z), put(kind, c.y + 0.45, 1, z), put(kind, c.y + 0.6, 1, z + 1.3)])
		if WALL.has(kind) and to.x > WALL[kind]:
			for s: float in [-0.7, 0.7]:
				out.append(put(kind, WALL[kind] + s, 1, -h.y + 2.21))
	elif kind == "farm" and to.x > 1.2 and to.z < 0.2:
		out.append_array([put(kind, 2.2, 0, 1.0), put(kind, 2.6, 0, -0.4)])
	out.append(to)
	return out


## The house around a place, or null.
func at(p: Vector3) -> MeshInstance3D:
	for h: Variant in _close:
		if is_instance_valid(h):
			var q: Vector3 = (h as Node3D).global_transform.affine_inverse() * p
			var s := half(h.get_meta("kind"))
			var t: Array = HIGH[h.get_meta("kind")]
			if absf(q.x) < s.x and absf(q.z) < s.y and q.y > 0.2 and q.y < GROUND + t[1] + (1.0 - absf(q.z) / s.y) * t[2]:
				return h
	return null


static func under_roof(p: Vector3) -> bool:
	return it != null and it.at(p) != null


## Whether Matthias himself is in a house: then nothing lies in wait for him, comes to his whistle or snows on him.
static func sheltered() -> bool:
	return it != null and it.within != null and is_instance_valid(it.within)


## What is known of the furnished house at that place, or {}.
func found(x: float, z: float) -> Dictionary:
	for o: Dictionary in open.values():
		if o.ready and is_instance_valid(o.node) and Vector2(o.node.global_position.x - x, o.node.global_position.z - z).length() < 0.3:
			return o
	return {}


# ---- Doors ----

## Every house gets its door when it is built.
static func hang(h: MeshInstance3D, kind: String) -> void:
	h.add_to_group("houses")
	h.set_meta("kind", kind)
	var d := Mats.building("leaf", 0.0)
	d.name = "leaf"
	d.position = Vector3(Valley.door_x(half(kind).x * 2.0) + 0.52, GROUND + 0.005, half(kind).y - 0.13)
	d.visibility_range_end = 160.0
	h.add_child(d)
	Mats.solid(d)
	d.set_meta("ajar", 0.0)
	d.set_meta("wait", 0.0)


func _doors() -> void:
	var who: Array = get_tree().get_nodes_in_group("actors") + get_tree().get_nodes_in_group("fighters") + get_tree().get_nodes_in_group("player")
	who = who.filter(func(n: Node3D) -> bool: return is_instance_valid(n) and n.visible and n.global_position.distance_to(player.global_position) < 45.0 and not (n == player and player.state == "ride"))
	for h: Variant in _close:
		if not is_instance_valid(h):
			continue
		var d: MeshInstance3D = h.get_node("leaf")
		var s := half(h.get_meta("kind"))
		var x := Valley.door_x(s.x * 2.0)
		var back: Transform3D = h.global_transform.affine_inverse()
		for n: Node3D in who:
			var q := back * n.global_position
			if absf(q.x - x) < 0.85 and q.z > s.y - 1.4 and q.z < s.y + 1.75 and q.y > -0.6 and q.y < 2.0:
				if d.get_meta("wait") <= 0.0 and d.get_meta("ajar") < 0.1:
					Sound.play_at("door", d, -8.0 if n == player else -13.0, 1.0, 18.0)
				d.set_meta("wait", 0.9)
				break


func _swing(dt: float) -> void:
	for h: Variant in _close:
		if not is_instance_valid(h):
			continue
		var d: MeshInstance3D = h.get_node("leaf")
		var wait: float = d.get_meta("wait")
		var ajar: float = d.get_meta("ajar")
		d.set_meta("wait", wait - dt)
		var to := move_toward(ajar, 1.0 if wait > 0.0 else 0.0, dt * (2.8 if wait > 0.0 else 1.5))
		if to == ajar:
			continue
		if to == 0.0:
			Sound.play_at("door", d, -17.0, 0.75, 14.0)
		d.set_meta("ajar", to)
		d.rotation.y = -1.62 * smoothstep(0.0, 1.0, to)
		(d.find_children("*", "CollisionShape3D", true, false)[0] as CollisionShape3D).disabled = to > 0.0


# ---- Coming near and going away ----

func _process(dt: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	_swing(dt)
	# A few pieces of furniture in every picture, so that nothing halts when a street comes near
	for o: Dictionary in open.values():
		if not o.jobs.is_empty() and is_instance_valid(o.node):
			for i in mini(o.jobs.size(), 6 if within == o.node else 2):
				(o.jobs.pop_front() as Callable).call()
			if o.jobs.is_empty():
				_unveil(o)
			break
	_t -= dt
	if _t > 0.0:
		return
	_t = 0.12
	var p := player.global_position
	# From afar the painted windows show what one finds behind them: candles in the evening, the stove at night, little by day
	var hour := Town.hour() if Game.state.hour >= 0.0 else 18.0
	var glow := 0.5 if hour >= 21.6 or hour < 6.0 else (1.0 if hour >= 15.5 or hour < 8.5 else 0.15)
	_glow = glow if _glow < 0.0 else move_toward(_glow, glow, 0.02)
	RenderingServer.global_shader_parameter_set("hearths", _glow)
	var near := []
	_close = []
	for h: Node3D in get_tree().get_nodes_in_group("houses"):
		var d := h.global_position.distance_to(p)
		if d < 60.0:
			var q := (h.global_transform.affine_inverse() * p).abs()
			var s := half(h.get_meta("kind"))
			near.append([Vector2(maxf(q.x - s.x, 0.0), maxf(q.z - s.y, 0.0)).length(), h])
			_close.append(h)
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	within = at(p)
	_doors()
	var most: int = MOST[Game.settings.quality]
	var rank := {}
	for i in near.size():
		rank[near[i][1].get_instance_id()] = [i, near[i][0]]
	for id: int in open.keys():
		var o: Dictionary = open[id]
		if not is_instance_valid(o.node) or not rank.has(id) or rank[id][1] > GONE or rank[id][0] > most:
			_strip(id)
		else:
			o.age += 0.12
			_light(o)
	for q: Array in near.slice(0, most):
		var h: MeshInstance3D = q[1]
		if q[0] < NEAR and not open.has(h.get_instance_id()) and h.global_position.distance_to(Valley.HOME) > 4.0:
			if q[0] < 1.0 or Mats.expect(THINGS):
				_furnish(h)
	if near.is_empty() and _here:
		_here = false
		Mats.forget(THINGS)
	air.roofs(_close.filter(func(h: Node3D) -> bool: return h.global_position.distance_to(p) < 30.0), within != null)


var _here := false
var _glow := -1.0


func _strip(id: int) -> void:
	var o: Dictionary = open[id]
	open.erase(id)
	if is_instance_valid(o.root):
		o.root.queue_free()
	if is_instance_valid(o.node):
		_glaze(o.node, false)
		for c: Node in o.node.get_children():
			if c is OccluderInstance3D:
				c.visible = true


## Panes one can look through, or painted ones.
func _glaze(h: MeshInstance3D, clear: bool) -> void:
	for i in h.mesh.get_surface_count():
		var n: String = h.mesh.surface_get_material(i).resource_name
		if n in ["glass", "glass_lit"]:
			h.set_surface_override_material(i, Mats.surface(n.replace("glass", "pane") if clear else n, 0.9))
	if clear:
		h.set_instance_shader_parameter("clear", 0.0)


## All is in its place: now the windows may show it.
func _unveil(o: Dictionary) -> void:
	o.ready = true
	_glaze(o.node, true)
	var h: MeshInstance3D = o.node
	h.create_tween().tween_method(func(k: float) -> void: h.set_instance_shader_parameter("clear", k), 0.0, 1.0, 1.2)


func _furnish(h: MeshInstance3D) -> void:
	_here = true
	var kind: String = h.get_meta("kind")
	var root := Node3D.new()
	h.add_child(root)
	var o := {"node": h, "kind": kind, "root": root, "jobs": [], "ready": false, "age": 0.0, "lamps": [], "n": hash(Vector2i(h.global_position.x, h.global_position.z))}
	open[h.get_instance_id()] = o
	for c: Node in h.get_children():
		if c is OccluderInstance3D:
			c.visible = false
	# What one walks on and against comes at once
	var fast := Mats.building(kind + "_in", 0.0)
	root.add_child(fast)
	Mats.solid(fast)
	if floors(kind) == 2:
		root.add_child(Mats.building(kind + "_steps", 0.0))
		_slope(root, kind)
	for q: Array in _list(kind, o.n):
		o.jobs.append(func() -> void: _stand(root, q))
	for i in 4 if kind == "inn" else 2:
		var b := bed(kind, i)
		o.jobs.append(func() -> void: valley.bed(root, b[0], b[1]))
	for s: Array in spots(kind).slice(0, 2):
		o.jobs.append(func() -> void:
			var q: Vector3 = s[0] + Town.SEAT.rotated(Vector3.UP, s[1])
			Town.seat(root, h.global_transform * q, h.global_rotation.y + s[1]))
	o.jobs.append(func() -> void: _lamps(o))


## [thing, where, turned by, size, solid]
static func _list(kind: String, n: int) -> Array:
	var h := half(kind)
	var s := stove(kind)
	var t := table(kind)
	var size := 1.12 if kind == "house_b" else 1.36
	var top := t.y + 0.55 * size
	var on := func(x: float, z: float) -> Vector3: return Vector3(t.x + x, top, t.z + z)
	var out := [["scandinavian_masonry_heater", s, 0.0, 0.92, true], ["WoodenTable_01", t, PI / 2.0, size, true], ["painted_wooden_bench", t + Vector3(-0.80, 0, 0), PI / 2.0, 1.2, true],
		["wooden_bowl_01", on.call(0.18, -0.50), 0.3, 1.0, false], ["wooden_bowl_01", on.call(0.18, 0.52), 1.3, 1.0, false], ["jug_01", on.call(-0.12, 0.22), 1.0, 1.0, false],
		["wooden_candlestick", on.call(0.0, 0.0), 0.0, 1.0, false], ["wooden_cutting_board", on.call(-0.20, -0.36), 0.8, 1.0, false],
		["wooden_bookshelf_worn", put(kind, h.x - 0.80, 0, -h.y + 0.42), 0.0, 0.84, true], ["GothicCommode_01", put(kind, h.x - 0.46, 0, h.y - 3.1 if kind != "house_b" else -0.1), -PI / 2.0, 0.80, true],
		["wicker_basket_01", s + Vector3(-0.85, 0, 0.30), 0.4, 1.0, false], ["wooden_bucket_01", s + Vector3(0.75, 0, 0.62), 0.7, 1.0, false], ["hide", s + Vector3(-0.1, 0, 1.75), 0.2, 1.0, false]]
	if floors(kind) == 2:
		var c := climb(kind)
		var z := -h.y + 0.62
		out.append_array([["wooden_barrels_01", put(kind, c.y - 0.45, 0, z), 0.3, 1.0, true], ["wine_barrel_01", put(kind, c.y - 1.30, 0, z), 1.1, 0.9, true],
			["GothicCommode_01", put(kind, h.x - 0.46, 1, -h.y * 0.30), -PI / 2.0, 0.80, true], ["wooden_candlestick", put(kind, h.x - 0.46, 1, -h.y * 0.30) + Vector3(0, 0.97, 0.2), 0.0, 1.0, false],
			["brass_pot_01", put(kind, h.x - 0.46, 1, -h.y * 0.30) + Vector3(0, 0.97, -0.2), 0.0, 0.8, false],
			["wooden_crate_01", put(kind, -h.x + 0.62, 1, -h.y + 0.75), 0.1, 1.2, true], ["hide", put(kind, -h.x + 1.55, 1, -0.1), 1.2, 1.0, false]])
		if n % 2 == 0:
			out.append(["spinning_wheel_01", put(kind, h.x - 0.8, 1, h.y * 0.12), 0.6, 1.0, true])
	else:
		out.append([["wine_barrel_01", "spinning_wheel_01"][n % 2], put(kind, h.x - 0.62, 0, 0.75 if kind == "house_b" else 0.6), 0.8, 0.9, true])
	if kind == "inn":
		for q: Vector2 in [Vector2(h.x - 1.7, h.y - 2.3), Vector2(-2.1, h.y - 1.75), Vector2(h.x - 1.7, -0.6)]:
			var a := put(kind, q.x, 0, q.y)
			out.append_array([["WoodenTable_01", a, PI / 2.0, 1.36, true], ["wooden_stool_01", a + Vector3(-0.72, 0, 0.45), 0.4, 1.12, true], ["wooden_stool_01", a + Vector3(-0.74, 0, -0.42), 1.9, 1.12, true],
				["wooden_stool_01", a + Vector3(0.74, 0, 0.1), 2.6, 1.12, true], ["wooden_candlestick", a + Vector3(0.05, 0.75, 0.1), 0.0, 1.0, false], ["jug_01", a + Vector3(-0.1, 0.75, -0.4), 0.0, 1.0, false]])
		for i in 3:
			out.append(["wine_barrel_01", put(kind, 0.3 + i * 0.85, 0, -h.y + 0.62), i * 1.3, 1.0, true])
	if kind == "manor":
		out.append_array([["WoodenTable_01", put(kind, 4.6, 0, h.y - 2.4), 0.0, 1.5, true], ["painted_wooden_bench", put(kind, 4.6, 0, h.y - 1.5), PI, 1.4, true], ["wooden_bookshelf_worn", put(kind, h.x - 0.42, 1, 0.9), -PI / 2.0, 0.95, true],
			["book_encyclopedia_set_01", put(kind, 4.4, 0, h.y - 2.4) + Vector3(0, 0.83, 0), 0.3, 0.8, false]])
	return out


static func _stand(root: Node3D, q: Array) -> void:
	if not is_instance_valid(root):
		return
	var n: Node3D = Mats.building("hide", 0.0) if q[0] == "hide" else Mats.prop(q[0], 0.0)
	n.position = q[1]
	n.rotation.y = q[2]
	n.scale = Vector3.ONE * q[3]
	root.add_child(n)
	for m: MeshInstance3D in ([n] if n is MeshInstance3D else []) + n.find_children("*", "MeshInstance3D", true, false):
		m.visibility_range_end = 32.0
		if q[4]:
			Mats.solid(m)
		else:
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## One walks up a slope that runs along the middle of the steps.
static func _slope(root: Node3D, kind: String) -> void:
	var c := climb(kind)
	var up: float = HIGH[kind][0] + 0.03
	var z := -half(kind).y + 0.17 + (STAIR - 0.1) / 2.0
	var a := Vector2(c.x - 0.115, GROUND)
	var b := Vector2(c.y - 0.115, GROUND + up)
	var body := StaticBody3D.new()
	body.collision_mask = 0
	root.add_child(body)
	for q: Array in [[a, b], [b, b + Vector2(0.135, 0.0)]]:
		var along: Vector2 = q[1] - q[0]
		var s := CollisionShape3D.new()
		s.shape = BoxShape3D.new()
		s.shape.size = Vector3(along.length(), 0.12, STAIR)
		s.rotation.z = along.angle()
		var mid: Vector2 = (q[0] + q[1]) / 2.0 + Vector2(along.y, -along.x).normalized() * 0.06
		s.position = Vector3(mid.x, mid.y, z)
		body.add_child(s)


# ---- Light ----

func _lamps(o: Dictionary) -> void:
	var kind: String = o.kind
	var h := half(kind)
	# [where, brightness, reach, whether it burns while they sleep]
	var list := [[stove(kind) + Vector3(-0.1, 1.0, 1.05), 2.6, maxf(h.x, h.y) + 4.0, true], [table(kind) + Vector3(0.1, 1.25, 0), 0.9, 4.5, false]]
	if floors(kind) == 2:
		list.append([put(kind, 0.0 if not WALL.has(kind) else WALL[kind] - 2.0, 1, h.y * 0.25) + Vector3.UP * 1.9, 3.0, h.x + 4.0, false])
	if WALL.has(kind):
		list.append([put(kind, h.x - 1.6, 1, h.y * 0.2) + Vector3.UP * 1.9, 2.6, 8.0, false])
		list.append([put(kind, h.x - 1.7, 0, h.y - 2.3) + Vector3.UP * 1.35, 1.2, 6.0, false])
	for q: Array in list:
		var l := OmniLight3D.new()
		l.light_color = Color("ff9448") if q[3] else Color("ffb268")
		l.omni_range = q[2]
		l.light_size = 0.2
		l.light_specular = 0.15
		l.light_volumetric_fog_energy = 1.6
		l.light_energy = 0.0
		l.shadow_enabled = true
		# The cheaper kind bends long walls; from the stove, which reaches furthest, light came through at their foot
		l.omni_shadow_mode = OmniLight3D.SHADOW_CUBE if q[3] else OmniLight3D.SHADOW_DUAL_PARABOLOID
		l.distance_fade_enabled = true
		l.distance_fade_begin = 26.0
		l.distance_fade_shadow = 13.0
		l.distance_fade_length = 6.0
		l.position = q[0]
		o.root.add_child(l)
		o.lamps.append([l, q[1], q[3]])
	# Under the roof the light of the sky does not count. A box up to the eaves and a narrow one under the ridge: neither comes through the roof
	var t: Array = HIGH[kind]
	o["probes"] = []
	for b: Array in [[t[1], 0.0, h.y * 2.0 - 0.3], [t[2] * 0.45, t[1], h.y]]:
		var probe := ReflectionProbe.new()
		probe.size = Vector3(h.x * 2.0 - 0.3, b[0], b[2])
		probe.position = Vector3(0, GROUND - 0.1 + b[1] + b[0] / 2.0, 0)
		probe.blend_distance = 0.08
		probe.interior = true
		probe.box_projection = true
		probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
		probe.ambient_color_energy = 1.0
		o.root.add_child(probe)
		o.probes.append(probe)
	_light(o, true)


## Candles burn in the evening, until the house goes to bed; the stove never goes out. By day it is the windows that light a room.
func _light(o: Dictionary, at_once := false) -> void:
	if o.lamps.is_empty():
		return
	var h := Town.hour()
	var night: bool = h >= 21.6 or h < 6.0
	var dark: bool = h >= 15.5 or h < 8.5
	for q: Array in o.lamps:
		var l: OmniLight3D = q[0]
		var e: float = q[1] * ((0.75 if night else 1.0) if q[2] else (0.0 if night else (1.0 if dark else 0.8)))
		if not q[2]:
			l.light_color = Color("ffb268") if dark else Color("dfe6f0")
		l.light_energy = e if at_once else lerpf(l.light_energy, e, 0.1)
		l.visible = l.light_energy > 0.02
	for probe: ReflectionProbe in o.probes:
		probe.ambient_color = Color(0.26, 0.18, 0.13).lerp(Color(0.72, 0.72, 0.74), 0.0 if dark else 1.0) * (0.55 if night else 1.0)
