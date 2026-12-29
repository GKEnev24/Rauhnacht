class_name Roast
extends Node3D
## Something on a stick over an open fire. There is no dial for it: it reddens, browns and blackens, and he takes it off when he thinks fit.
## Too soon and it is still raw, brown gives a second helping, black goes to the dog.

## From raw to just right, in seconds; from there it is not far to black.
const LONG := {"meat": 11.0, "fish": 8.0}
const RAW := 0.60
const BROWN := 0.80
const BLACK := 1.06

var player: Player
var story: Director
var id := ""
var fire := Vector3.ZERO
var done := 0.0
var _stuff: ShaderMaterial
var _stick := Node3D.new()
var _turn := Node3D.new()
var _t := 0.0
var _hiss := 0.0


## The next thing in his bag that wants a fire, or "".
static func next() -> String:
	for g: String in Rules.GOODS:
		if Rules.GOODS[g].has("cooks") and Game.count(g) > 0:
			return g
	return ""


static func offer(story_: Director, at: Vector3, on: Callable) -> Dictionary:
	return story_.spot(at, "Roast something over the fire", func() -> void:
		var r := Roast.new()
		r.story = story_
		r.player = story_.player
		r.id = next()
		r.fire = at
		story_.player.get_parent().add_child(r)
		r.cook(), 2.3, func() -> bool: return on.call() and next() != "" and not story_.player.unarmed and not story_.player.fighting() and not story_.player.bears and not story_.player.hauls)


func cook() -> void:
	var p := player
	_make()
	p.control = false
	p.facing = atan2(fire.x - p.global_position.x, fire.z - p.global_position.z)
	p.yaw = p.facing + PI - 1.35
	p.pitch = -0.22
	p.enter("cast")
	p.person.loop("crouch", 0.3)
	p.bears = true
	p.nearby = 1.7
	story.hud.prompt("interact", "Take it off the fire")
	var over := false
	while not over:
		await get_tree().process_frame
		if get_tree().paused:
			continue
		var dt := get_process_delta_time()
		if p.state != "cast" or p.fighting():
			break
		p.t = 0.0
		_t += dt
		_turn_it(dt)
		if _t > 0.8:
			done += dt / LONG[Rules.GOODS[id].kind] * BROWN * (0.85 + 0.3 * sin(_t * 0.9) ** 2)
			over = Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("light") or p.bot.get("light", false) or done > 1.35
	story.hud.prompt("", "")
	p.bears = false
	p.nearby = 0.0
	p.control = true
	if p.state == "cast":
		p.enter("move")
	if over:
		_judge()
	queue_free()


func _judge() -> void:
	var made: String = Rules.GOODS[id].cooks
	if done < RAW:
		story.hud.gain("Still raw inside. Back into the bag with it", Look.DIM, id)
	elif done < BLACK:
		Game.cook(id)
		if done >= BROWN:
			Game.add_goods(made, 1)
			Game.add_xp(8)
			story.hud.gain("Brown and crisp. Enough for two meals", Look.BRASS, made)
			Game.state.records["roasts"] = int(Game.state.records.get("roasts", 0)) + 1
	else:
		Game.state.goods[id] = Game.count(id) - 1
		story.hud.gain("Burnt black", Color("c9583a"), "ember")
		Sound.play("deny", -14.0)
	Sound.play_at("snip", player, -12.0, 0.8)
	story.main.wilds.save()


func _turn_it(dt: float) -> void:
	var p := player
	p.person.offers(Vector3(0.0, -0.20 + 0.012 * sin(_t * 1.3), 0.38))
	var hand := p.person.hauling_hand()
	# On his side of the flames, where the embers are and where he can see it
	var over := fire - p.forward() * 0.66 + Vector3.UP * (0.56 + 0.02 * sin(_t * 1.1))
	var way := (over - hand).normalized()
	_stick.global_transform = Transform3D(Basis.looking_at(-way, Vector3.UP), hand)
	# The piece hangs over the flames however far off he sits
	var far := clampf(hand.distance_to(over), 0.5, 1.25)
	_turn.position.z = far
	# A joint goes round and round, a fish shows one side and then the other
	_turn.rotation.z = sin(_t * 0.8) * 0.6 if Rules.GOODS[id].kind == "fish" else _t * 0.9
	var rod := _stick.get_child(0) as Node3D
	rod.scale.y = far + 0.24
	rod.position.z = (far + 0.24) * 0.5 - 0.12
	_stuff.set_shader_parameter("done", done)
	_hiss -= dt
	if _hiss < 0.0 and done > 0.15:
		_hiss = 1.7
		Sound.play_at("sizzle", self, lerpf(-16.0, -4.0, minf(done, 1.0)), randf_range(0.92, 1.08))
		if done > 0.75:
			Fx.sear(self, _turn.global_position + Vector3.UP * 0.08, done > BLACK)
	global_position = _turn.global_position


# ---- How it looks ----

func _make() -> void:
	add_child(_stick)
	_stick.top_level = true
	Contest._part(_stick, Contest._drum(0.0085, 1.0, 0.0060, 8), "bark", Vector3.ZERO, Vector3(PI / 2, 0, 0))
	_stick.add_child(_turn)
	var fish: bool = Rules.GOODS[id].kind == "fish"
	_stuff = Mats.shader("roast", {"skin": 1.0 if fish else 0.0})
	if fish:
		_stuff.set_shader_parameter("raw", {"char": Color("7a4a3a"), "eel": Color("3a3a2c"), "perch": Color("5f6a3c"), "burbot": Color("5a4a30")}.get(id, Color("75808a")))
		_stuff.set_shader_parameter("fat", Color("c8ccc8"))
	var m := MeshInstance3D.new()
	m.mesh = _fish() if fish else _joint(0.75 if id == "hare" else 1.0)
	m.material_override = _stuff
	_turn.add_child(m)
	if not fish:
		Contest._part(_turn, Contest._drum(0.011, 0.12, 0.013, 10), "bone", Vector3(0.01, 0, -0.15), Vector3(PI / 2, 0, 0.1))
		Contest._part(_turn, Yule._ball(0.018), "bone", Vector3(0.01, 0, -0.21))


## A body along Z out of rings: rows of [z, half width, half height, how far it is lifted].
static func _loft(rows: Array, n := 18) -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in rows.size() - 1:
		for k in n:
			var ring := func(r: Array, j: int) -> Vector3:
				var a := j * TAU / n
				return Vector3(sin(a) * r[1], cos(a) * r[2] + r[3], r[0])
			var a: Vector3 = ring.call(rows[i], k)
			var b: Vector3 = ring.call(rows[i], k + 1)
			var c: Vector3 = ring.call(rows[i + 1], k)
			var d: Vector3 = ring.call(rows[i + 1], k + 1)
			for v: Vector3 in [a, b, c, b, d, c]:
				st.set_smooth_group(0)
				st.add_vertex(v)
	return st


static func _joint(size: float) -> Mesh:
	var rows := []
	for q: Array in [[-0.115, 0.002, 0.002, 0.0], [-0.11, 0.018, 0.018, 0.0], [-0.08, 0.026, 0.028, 0.0], [-0.04, 0.043, 0.047, 0.003], [0.0, 0.060, 0.064, 0.006], [0.04, 0.069, 0.070, 0.006], [0.08, 0.061, 0.063, 0.002], [0.11, 0.040, 0.042, -0.002], [0.128, 0.016, 0.018, -0.003], [0.131, 0.001, 0.001, -0.003]]:
		rows.append([q[0] * size, q[1] * size, q[2] * size, q[3] * size])
	var st := _loft(rows)
	st.index()
	st.generate_normals()
	return st.commit()


static func _fish() -> Mesh:
	var rows := []
	for q: Array in [[-0.17, 0.001, 0.045, 0.0], [-0.155, 0.003, 0.034, 0.0], [-0.13, 0.006, 0.012, 0.0], [-0.09, 0.013, 0.022, 0.0], [-0.03, 0.022, 0.038, 0.0], [0.03, 0.026, 0.044, 0.0], [0.08, 0.025, 0.039, 0.0], [0.115, 0.020, 0.029, 0.0], [0.145, 0.011, 0.015, -0.002], [0.155, 0.001, 0.002, -0.003]]:
		rows.append(q)
	var st := _loft(rows)
	# Fins on the back and under the belly
	for q: Array in [[0.04, -0.03, 0.040, 0.068], [-0.05, -0.085, -0.028, -0.052]]:
		for v: Vector3 in [Vector3(0, q[2], q[0]), Vector3(0, q[3], (q[0] + q[1]) * 0.5 - 0.01), Vector3(0, q[2] * 0.8, q[1]), Vector3(0.002, q[2], q[0]), Vector3(0.002, q[2] * 0.8, q[1]), Vector3(0.002, q[3], (q[0] + q[1]) * 0.5 - 0.01)]:
			st.add_vertex(v)
	st.index()
	st.generate_normals()
	return st.commit()
