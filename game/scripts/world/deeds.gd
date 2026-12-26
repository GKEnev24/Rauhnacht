class_name Deeds
extends Node3D
## What he brings home. Everything that hangs in Matthias's house has been earned somewhere in the country: nothing is there at the
## start, and he has something to say about each of them.

## key: [what it says at the prompt, what he says]
const WORDS := {
	"antlers": ["Look at the antlers", ["matthias", "He stood there and let me come. I still do not know which of us was hunting."]],
	"fox": ["Look at the black pelt", ["matthias", "The charcoal burners said she was burnt. She was only clever."]],
	"grimm": ["Look at Old Grimm", ["matthias", "Forty winters of stories, and he was grey about the mouth. So am I."]],
	"masks": ["Look at the masks", ["matthias", "There was a man behind every one of these. I keep them so that somebody remembers it."]],
	"target": ["Look at the target", ["matthias", "Liesl counts the holes. She says there should be fewer of them."]],
	"cups": ["Look at the cups", ["matthias", "Four men, four cups, and I can still feel my jaw when it snows."]],
	"candles": ["Look at the candles", ["matthias", "One for every night that I stayed awake. Marta would have said, go to bed."]],
	"notices": ["Look at the notices", ["matthias", "I took them down myself. Some of them I should have read more slowly."]],
	"shoe": ["Look at the horseshoe", ["matthias", "It hangs with the open end up, or the luck runs out. Korbinian is strict about that."]],
}

var story: Director
var _was := ""
var _t := 0.0
var _spots := []


static func all(kind: String, list: Array) -> bool:
	return Waysides.count(kind) >= list.size()


## What there is to show, in one line: when it changes, the walls are hung again.
static func done() -> Array:
	var out := []
	for q: Array in [["antlers", "trail0"], ["fox", "trail1"], ["hind", "trail2"], ["grimm", "trail3"]]:
		if Waysides.found(q[1]):
			out.append(q[0])
	if Game.state.hunts.size() > 0:
		out.append("masks%d" % Game.state.hunts.size())
	for q: Array in [["target", "butts", Waysides.BUTTS], ["cups", "bout", Waysides.BOUTS], ["stock", "rink", Waysides.RINKS], ["shoe", "ride", Waysides.RIDES], ["sledge", "run", Waysides.RUNS]]:
		if all(q[1], q[2]):
			out.append(q[0])
	if Waysides.count("wanted") > 0:
		out.append("notices%d" % Waysides.count("wanted"))
	if Nights.kept() > 0:
		out.append("candles%d" % mini(Nights.kept(), Nights.ALL.size()))
	return out


func _process(dt: float) -> void:
	_t -= dt
	if _t > 0.0:
		return
	_t = 1.5
	story = get_tree().get_first_node_in_group("director")
	var now := " ".join(PackedStringArray(done()))
	if story == null or now == _was:
		return
	_was = now
	_clear()
	for c in get_children():
		c.queue_free()
	for id: String in done():
		var key := id.rstrip("0123456789")
		call("_" + key, int(id.trim_prefix(key)))


func _exit_tree() -> void:
	_clear()


func _clear() -> void:
	if story:
		for s: Dictionary in _spots:
			story.spots.erase(s)
	_spots.clear()


## A place on a wall: a node whose z looks into the room, where a line from the middle of it meets the plaster.
func _wall(from: Vector3, dir: Vector3) -> Node3D:
	var n := Node3D.new()
	add_child(n)
	var o := Valley.HOME + from
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(o, o + dir * 6.0, 1))
	n.global_transform = Transform3D(Basis(Vector3.UP, atan2(-dir.x, -dir.z)), hit.position if not hit.is_empty() else o + dir)
	return n


func _say(key: String, at: Vector3) -> void:
	_spots.append(story.spot(Vector3(at.x, Valley.HOME.y, at.z), WORDS[key][0], func() -> void:
		if not story._barking:
			story.bark(WORDS[key][1][0], WORDS[key][1][1]), 1.7, func() -> bool: return not story.busy and story.offer.is_empty()))


func _antlers(_n: int) -> void:
	var w := _wall(Vector3(2.6, 1.55, 0.05), Vector3.RIGHT)
	Contest._part(w, Contest._drum(0.17, 0.035, 0.155, 32), "plank_old", Vector3(0, 0, 0.018), Vector3(PI / 2.0, 0, 0)).scale = Vector3(0.85, 1.0, 1.25)
	var stag: Mesh = Beast.shapes().stag
	for i in stag.get_surface_count():
		if stag.surface_get_material(i).resource_name == "horn":
			var m := MeshInstance3D.new()
			var only := ArrayMesh.new()
			only.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, stag.surface_get_arrays(i))
			m.mesh = only
			m.material_override = Mats.surface("horn")
			# They stood on his brow and leaned back: here the brow is the board, and the tips look into the room
			var turn := Basis(Vector3.RIGHT, 0.42) * Basis(Vector3.UP, PI)
			m.transform = Transform3D(turn.scaled(Vector3.ONE * 0.86), Vector3(0, 0.02, 0.06) - turn * Vector3(0, 1.80, -0.72) * 0.86)
			w.add_child(m)
	_say("antlers", w.global_position + w.global_basis.z * 1.5)


## A pelt nailed up by its corners. In the colour of whoever wore it.
func _pelt(parent: Node3D, size: Vector2, back: Vector3, belly: Vector3, flat := false) -> void:
	var m := MeshInstance3D.new()
	m.mesh = Mats.building_mesh("hide")
	m.material_override = Mats.shader("pelt", {"back": back, "belly": belly, "seed": size.x * 7.0})
	m.scale = Vector3(size.x / 1.93, 1.0, size.y / 1.44)
	if not flat:
		m.basis = Basis(Vector3.RIGHT, PI / 2.0) * Basis(Vector3.UP, PI / 2.0) * m.basis
	parent.add_child(m)
	if not flat:
		for q: Vector2 in [Vector2(0, 0.46), Vector2(0, -0.45), Vector2(0.43, 0.03), Vector2(-0.43, 0.03)]:
			Contest._part(parent, Contest._drum(0.008, 0.05, -1.0, 8), "iron", Vector3(q.x * size.y, q.y * size.x, 0.02), Vector3(PI / 2.0, 0, 0))


func _fox(_n: int) -> void:
	var w := _wall(Vector3(0.4, 1.62, 0.12), Vector3.LEFT)
	_pelt(w, Vector2(0.95, 0.50), Vector3(0.020, 0.019, 0.023), Vector3(0.075, 0.072, 0.080))
	_say("fox", w.global_position + w.global_basis.z * 0.9)


func _hind(_n: int) -> void:
	var n := Node3D.new()
	add_child(n)
	n.global_position = Valley.HOME + Vector3(-2.7, 0.004, -0.6)
	n.rotation.y = 0.5
	_pelt(n, Vector2(1.7, 1.15), Vector3(0.27, 0.25, 0.235), Vector3(0.52, 0.49, 0.45), true)


func _grimm(_n: int) -> void:
	var w := _wall(Vector3(-1.95, 1.55, -1.5), Vector3.FORWARD)
	_pelt(w, Vector2(1.65, 1.10), Vector3(0.105, 0.098, 0.094), Vector3(0.29, 0.265, 0.24))
	_say("grimm", w.global_position + w.global_basis.z * 1.0)


func _masks(n: int) -> void:
	var mid := Vector3.ZERO
	for i in mini(n, 4):
		var w := _wall(Vector3(2.6, 1.98 - 0.62 * (i / 2), -2.72 + 0.56 * (i % 2)), Vector3.RIGHT)
		var m := Mats.mask(["percht_reaver", "percht_runner", "percht_ringer", "percht_brute"][i])
		w.add_child(m)
		var box: AABB = (m.get_child(0) as MeshInstance3D).mesh.get_aabb()
		var k := 0.46 / maxf(box.size.x, box.size.y) if box.size.y > 0.46 else 1.0
		m.scale = Vector3.ONE * k
		m.position = Vector3(0, 0, box.size.z * 0.5 * k + 0.005)
		mid += w.global_position / mini(n, 4)
		if i == 0:
			mid = w.global_position
	_say("masks", mid + Vector3.LEFT * 1.1)


func _target(_n: int) -> void:
	var w := _wall(Vector3(1.62, 1.68, -1.5), Vector3.FORWARD)
	var face := MeshInstance3D.new()
	face.mesh = Contest._drum(0.27, 0.05, -1.0, 40)
	face.material_override = Mats.shader("butt", {"albedo_tex": Mats.tex("plank_old"), "normal_tex": Mats.tex("plank_old", "n"), "radius": 0.25, "seed": 3.0})
	face.position = Vector3(0, 0, 0.026)
	face.rotation.x = PI / 2.0
	w.add_child(face)
	_say("target", w.global_position + w.global_basis.z * 1.0)


func _cups(_n: int) -> void:
	var valley: Valley = story.valley
	valley._put_on("brass_goblets", Valley.HOME + Vector3(-0.80, 0, 2.45), 0.8, 1.75, valley._rooms_near)
	valley._tops.clear()
	_say("cups", Valley.HOME + Vector3(0.1, 0, 2.3))


func _stock(_n: int) -> void:
	var s := Contest.stock(true)
	add_child(s)
	s.global_position = Valley.HOME + Vector3(1.78, 0.002, -2.98)
	s.rotation.y = 0.6


func _shoe(_n: int) -> void:
	var w := _wall(Vector3(0.0, 2.24, -1.5), Vector3.FORWARD)
	# Open at the top, with a nail through each arm
	var arc: Array = []
	for i in 13:
		var a := deg_to_rad(-235.0 + i * 290.0 / 12.0)
		arc.append(Vector2(cos(a) * 0.060, sin(a) * 0.072))
	var m := Contest._part(w, Sledge.bent(0.0, arc, 0.012, 0.022), "iron", Vector3(0, 0, 0.012))
	m.rotation.y = PI / 2.0
	_say("shoe", w.global_position + w.global_basis.z * 1.0)


## The notices he has taken down, on the back of the post by the bed.
func _notices(n: int) -> void:
	var w := _wall(Vector3(-2.3, 1.55, 0.10), Vector3.RIGHT)
	for i in mini(n, Wanted.ALL.size()):
		var sheet := Contest._part(w, Mats.block(Vector3(0.20, 0.27, 0.003)), "linen_in", Vector3((i % 2 - 0.5) * 0.25, 0.30 - (i / 2) * 0.31, 0.004), Vector3(0, 0, sin(i * 2.7) * 0.07))
		var l := Label3D.new()
		l.text = "Gesucht\n\n%s\n\n%d Kreuzer" % [["Caspar Rohm", "Rote Vroni", "Der lahme\nGori", "Der falsche\nPfaff", "Der Schinder", "Wachtmeister\nWolf"][i], Wanted.ALL[i].price]
		l.font = load("res://assets/fonts/UnifrakturCook.ttf")
		l.font_size = 40
		l.pixel_size = 0.00070
		l.line_spacing = -8.0
		l.modulate = Color(0.13, 0.09, 0.06)
		l.outline_size = 0
		l.shaded = true
		l.double_sided = false
		l.position.z = 0.003
		sheet.add_child(l)
	_say("notices", w.global_position + w.global_basis.z * 0.8)


## The twelve nights: a shelf, and a candle for each that he has kept. Two of them give light, the others only burn.
func _candles(n: int) -> void:
	var w := _wall(Vector3(2.6, 1.42, -1.22), Vector3.RIGHT)
	Contest._part(w, Mats.block(Vector3(1.30, 0.032, 0.16)), "plank_old", Vector3(0, 0, 0.08))
	for s: float in [-0.48, 0.48]:
		Contest._part(w, Mats.block(Vector3(0.035, 0.13, 0.11)), "beam", Vector3(s, -0.08, 0.055))
	for i in n:
		var high := 0.09 + 0.07 * absf(sin(i * 2.7 + 0.4))
		var at := Vector3(-0.583 + i * 0.106, 0.016, 0.08 + 0.018 * sin(i * 1.9))
		Contest._part(w, Contest._drum(0.017, high, 0.0155, 14), "wax", at + Vector3.UP * high / 2.0)
		Fire.make(w, at + Vector3.UP * (high + 0.004), 0.05, 0.7 if i % 6 == 2 else 0.0, 3.5)
	_say("candles", w.global_position + w.global_basis.z * 1.2)


## The sledge is too long for the room and stands by the wall outside.
func _sledge(_n: int) -> void:
	var s := Node3D.new()
	add_child(s)
	Sledge.build(s)
	s.global_position = story.valley.terrain.ground(Valley.HOME + Vector3(2.7, 0, -4.5)) + Vector3.UP * Sledge.LIFT
	s.rotation.y = PI / 2.0 + 0.06
