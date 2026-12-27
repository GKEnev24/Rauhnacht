class_name Beast
extends Node3D
## One wild animal: it feeds, listens, runs, and can be shot. Quarry decides where there are any.

## speed: at a run. ears: from how far it notices a man who runs. gives: what is left of it. The rest says how fur.gdshader draws it.
const KINDS := {
	"hind": {"mesh": "hind", "hp": 34.0, "speed": 10.5, "walk": 0.8, "ears": 34.0, "stride": 3.4, "tall": 0.95, "long": 0.55, "wide": 0.27, "words": "Skin the deer", "xp": 25, "gives": {"hide": 1, "venison": 2}},
	"stag": {"mesh": "stag", "hp": 52.0, "speed": 10.5, "walk": 0.8, "ears": 38.0, "stride": 3.8, "tall": 1.07, "long": 0.62, "wide": 0.31, "words": "Skin the stag", "xp": 45, "gives": {"hide": 1, "venison": 3, "antlers": 1},
		"look": {"back": Color(0.27, 0.19, 0.13), "belly": Color(0.33, 0.27, 0.21), "size": 1.12, "hair": 0.027, "neck": Vector4(1.23, 0.47, 0.38, 0), "legs": Vector4(1.03, 0.36, 0.56, 0), "eye": Vector3(0.065, 1.761, 0.879)}},
	"fox": {"mesh": "fox", "hp": 14.0, "speed": 8.0, "walk": 1.1, "ears": 30.0, "stride": 1.5, "tall": 0.33, "long": 0.26, "wide": 0.15, "words": "Skin the fox", "xp": 25, "gives": {"fox": 1},
		"look": {"back": Color(0.46, 0.19, 0.065), "belly": Color(0.50, 0.40, 0.30), "patch": Color(0.72, 0.68, 0.62), "socks": Color(0.05, 0.04, 0.035), "size": 0.36, "hair": 0.026, "fox": 1.0, "neck": Vector4(0.38, 0.14, 0.17, 0), "legs": Vector4(0.33, 0.165, 0.245, 0), "eye": Vector3(0.0395, 0.493, 0.336), "skull": 0.88}},
	"hare": {"mesh": "hare", "hp": 6.0, "speed": 8.8, "walk": 0.0, "ears": 14.0, "stride": 3.0, "tall": 0.18, "long": 0.14, "wide": 0.13, "words": "Take the hare", "xp": 10, "gives": {"hare": 1}},
	"wolf": {"mesh": "wolf", "hp": 46.0, "speed": 8.6, "walk": 1.2, "ears": 60.0, "stride": 2.9, "tall": 0.60, "long": 0.42, "wide": 0.22, "grow": 1.65, "words": "Skin the wolf", "xp": 30, "gives": {"wolf": 1},
		"look": {"back": Color(0.250, 0.232, 0.212), "belly": Color(0.47, 0.44, 0.40), "patch": Color(0.60, 0.575, 0.54), "socks": Color(0.36, 0.325, 0.28), "size": 0.435, "hair": 0.021, "strand": 0.62, "fox": 1.0, "neck": Vector4(0.455, 0.14, 0.17, 0), "legs": Vector4(0.40, 0.160, 0.250, 0), "eye": Vector3(0.046, 0.528, 0.370), "wolfish": 1.0}},
	"dog": {"mesh": "dog", "hp": 100.0, "speed": 9.0, "walk": 1.2, "ears": 0.0, "stride": 2.5, "tall": 0.52, "long": 0.36, "wide": 0.17, "words": "", "xp": 0, "gives": {}},
	# Four that hunters talk about. Each has been seen, and each leaves tracks that somebody patient can follow
	"hubertus": {"mesh": "stag", "legend": true, "hp": 84.0, "speed": 11.0, "walk": 0.8, "ears": 40.0, "stride": 3.8, "tall": 1.17, "long": 0.68, "wide": 0.34, "grow": 1.10, "name": "The Stag of Saint Hubert", "words": "Kneel by the white stag", "xp": 220, "gives": {"hide": 2, "venison": 4, "crown": 1},
		"look": {"back": Color(0.62, 0.59, 0.54), "belly": Color(0.70, 0.67, 0.62), "patch": Color(0.78, 0.76, 0.72), "socks": Color(0.42, 0.38, 0.33), "size": 1.12, "hair": 0.031, "neck": Vector4(1.23, 0.47, 0.38, 0), "legs": Vector4(1.03, 0.36, 0.56, 0), "eye": Vector3(0.065, 1.761, 0.879)}},
	"embers": {"mesh": "fox", "legend": true, "hp": 20.0, "speed": 9.0, "walk": 1.1, "ears": 32.0, "stride": 1.7, "tall": 0.36, "long": 0.29, "wide": 0.16, "grow": 1.12, "name": "The Charcoal Fox", "words": "Skin the black fox", "xp": 160, "gives": {"blackfox": 1},
		"look": {"back": Color(0.042, 0.040, 0.044), "belly": Color(0.060, 0.056, 0.058), "patch": Color(0.21, 0.205, 0.21), "socks": Color(0.02, 0.018, 0.018), "size": 0.36, "hair": 0.029, "fox": 1.0, "neck": Vector4(0.38, 0.14, 0.17, 0), "legs": Vector4(0.33, 0.165, 0.245, 0), "eye": Vector3(0.0395, 0.493, 0.336), "skull": 0.88}},
	"widow": {"mesh": "hind", "legend": true, "hp": 60.0, "speed": 11.5, "walk": 0.7, "ears": 42.0, "stride": 3.5, "tall": 1.0, "long": 0.58, "wide": 0.29, "grow": 1.06, "name": "The Grey Widow", "words": "Skin the old hind", "xp": 160, "gives": {"hide": 3, "venison": 3},
		"look": {"back": Color(0.215, 0.205, 0.200), "belly": Color(0.34, 0.33, 0.32), "patch": Color(0.55, 0.53, 0.50), "hair": 0.028}},
	"grimm": {"mesh": "wolf", "legend": true, "hp": 130.0, "speed": 9.2, "walk": 1.2, "ears": 60.0, "stride": 3.2, "tall": 0.72, "long": 0.50, "wide": 0.27, "grow": 2.0, "name": "Old Grimm", "words": "Skin Old Grimm", "xp": 260, "gives": {"wolf": 2, "fang": 1},
		"look": {"back": Color(0.105, 0.098, 0.096), "belly": Color(0.27, 0.255, 0.24), "patch": Color(0.42, 0.40, 0.38), "socks": Color(0.16, 0.145, 0.13), "size": 0.435, "hair": 0.024, "strand": 0.52, "fox": 1.0, "neck": Vector4(0.455, 0.14, 0.17, 0), "legs": Vector4(0.40, 0.160, 0.250, 0), "eye": Vector3(0.046, 0.528, 0.370), "wolfish": 1.0}},
}
const COATS := {"hind": "fur_hind", "stag": "fur_stag", "fox": "fur_fox", "wolf": "fur_wolf"}
const LAYERS := 14
static var _shapes := {}
static var _coats := {}

var kind := ""
var data := {}
var player: Player
var valley: Valley
var herd: Array = []
var hp := 1.0
var state := "graze"
## How frightened it is: at 0.4 it looks up, at 1 it runs.
var fear := 0.0
var bolts := 0
## How far the hide has come off.
var flayed := 0.0
var skinned := false
var _t := 0.0
var _beat := 0.0
var _pace := 0.0
var _graze := 0.0
var _speed := 0.0
var _dir := Vector3.FORWARD
var _wait := 2.0
var _fallen := 0.0
var _side := 1.0
var _drip := 0.0
var _skin: MeshInstance3D
var _fur: MultiMeshInstance3D


## The bare meshes of all animals, by name.
static func shapes() -> Dictionary:
	if _shapes.is_empty():
		var scene: Node = load("res://assets/animals/animals.glb").instantiate()
		for m: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			_shapes[String(m.name)] = m.mesh
		scene.free()
	return _shapes


static func make(kind_: String) -> Beast:
	var b: Beast = Wolf.new() if KINDS[kind_].mesh == "wolf" else Beast.new()
	b.kind = kind_
	b.data = KINDS[kind_]
	b.hp = b.data.hp
	return b


func _ready() -> void:
	_side = 1.0 if randf() < 0.5 else -1.0
	_wait = randf_range(1.0, 5.0)
	_t = randf() * 10.0
	_embody()


func _embody() -> void:
	_skin = MeshInstance3D.new()
	_skin.mesh = shapes()[data.mesh]
	_skin.layers = 2
	add_child(_skin)
	if kind == "hare":
		if not _coats.has(kind):
			var white := Mats.shader("beast_hare", {"coat": Color(0.46, 0.45, 0.45), "sheen": Color.BLACK, "fur": 1.0})
			_coats[kind] = [white, white, _skin.mesh]
	if not _coats.has(kind):
		var look: Dictionary = data.get("look", {})
		var coat := Mats.shader(COATS[data.mesh], look)
		var horn := Mats.shader("fur_antler", look.merged({"horn": 1.0}, true))
		var bare := ArrayMesh.new()
		bare.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _skin.mesh.surface_get_arrays(0))
		_coats[kind] = [coat, horn, bare]
	var c: Array = _coats[kind]
	_skin.set_surface_override_material(0, c[0])
	if _skin.mesh.get_surface_count() > 1:
		_skin.set_surface_override_material(1, c[1])
	_fur = MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = c[2]
	mm.instance_count = LAYERS
	for i in LAYERS:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
	_fur.multimesh = mm
	_fur.material_override = c[0]
	_fur.layers = 2
	_fur.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_fur)
	_fur.set_instance_shader_parameter("first", 1.0)
	for m: Node3D in [_skin, _fur]:
		m.scale = Vector3.ONE * data.get("grow", 1.0)
	_say("snow", 0.35)


func _say(what: String, v: float) -> void:
	for m: GeometryInstance3D in [_skin, _fur]:
		if m:
			m.set_instance_shader_parameter(what, v)


func flay(k: float) -> void:
	flayed = k
	_say("flayed", k)


## The middle of the body, also when it lies on its side.
func trunk() -> Vector3:
	return global_position + global_basis.y.normalized() * data.tall * 0.8


func alive() -> bool:
	return hp > 0.0


func heart() -> Vector3:
	return global_position + Vector3.UP * data.tall + -global_basis.z * data.long * 0.35


## Does something that flies from a to b meet it, and where? The body is a rounded bar from hip to chest.
func met(a: Vector3, b: Vector3, room := 0.0) -> bool:
	if not alive():
		return false
	var fore: Vector3 = -global_basis.z * data.long
	var mid: Vector3 = global_position + Vector3.UP * data.tall
	var q := Geometry3D.get_closest_points_between_segments(a, b, mid - fore, mid + fore)
	return q[0].distance_to(q[1]) < data.wide + room


func wound(dmg: float) -> void:
	if not alive():
		return
	hp -= dmg
	Fx.blood(get_parent(), heart(), -_dir, 0.7)
	if hp <= 0.0:
		state = "dead"
		_t = 0.0
		Sound.play_at("roll", self, 0.0, 0.7)
	else:
		_bolt_off()
	for o: Beast in herd:
		if o != self and is_instance_valid(o) and o.alive():
			o._bolt_off()


func _bolt_off() -> void:
	if state == "flee" or not alive():
		return
	state = "flee"
	_t = 0.0
	fear = 1.0
	var d := (global_position - player.global_position) * Vector3(1, 0, 1)
	_dir = d.normalized().rotated(Vector3.UP, randf_range(-0.5, 0.5))


## How much of him it notices from here, each second.
func _alarm() -> float:
	var d := (player.global_position - global_position) * Vector3(1, 0, 1)
	var v := Vector2(player.velocity.x, player.velocity.z).length()
	# Standing still he is a tree; bent low he is nearly one
	var loud := 0.22 if v < 0.4 else (0.30 if v < Player.SOFT + 0.2 else (0.72 if v < Player.JOG + 0.4 else 1.0))
	var far: float = data.ears * loud * (0.67 if Game.has("h1") else 1.0) * (0.5 if Nights.on(8) else 1.0)
	# Snow swallows steps, and in the mist nothing sees far
	far *= {"snow": 0.85, "mist": 0.70 if Atmosphere.at_hour(Game.state.hour) == "mist" else 1.0}.get(Atmosphere.today(), 1.0)
	if d.normalized().dot(-global_basis.z) < 0.2 and state == "graze":
		far *= 0.72
	if d.length() > far:
		return -0.22
	return 0.35 + 1.9 * (1.0 - d.length() / far)


func _physics_process(dt: float) -> void:
	_t += dt
	var gap := global_position.distance_to(player.global_position)
	if state == "dead":
		_die(dt)
		return
	fear = clampf(fear + _alarm() * dt, 0.0, 1.0)
	if state != "flee" and fear >= 1.0:
		_bolt_off()
		for o: Beast in herd:
			if is_instance_valid(o):
				o._bolt_off()
	var want := 0.0
	match state:
		"graze":
			_wait -= dt
			if fear > 0.4:
				state = "look"
				_t = 0.0
			elif _wait < 0.0 and data.walk > 0.0:
				# A few steps to the next tuft
				want = data.walk
				if _wait < -3.5:
					_wait = randf_range(4.0, 11.0)
					_dir = _dir.rotated(Vector3.UP, randf_range(-1.0, 1.0))
		"look":
			var d := (player.global_position - global_position) * Vector3(1, 0, 1)
			if fear > 0.6 and kind != "hare":
				_dir = _dir.slerp(d.normalized(), 1.0 - exp(-1.5 * dt)).normalized() if _dir.dot(d.normalized()) > -0.95 else _dir.rotated(Vector3.UP, dt)
			if fear < 0.05 and _t > 3.0:
				state = "graze"
		"flee":
			want = data.speed * (1.0 if hp >= data.hp else 0.62)
			var d := (global_position - player.global_position) * Vector3(1, 0, 1)
			var way := d.normalized().rotated(Vector3.UP, sin(_t * 1.9) * 0.9 if kind == "hare" else sin(_t * 0.7 + _side) * 0.35)
			for turn: float in [0.0, 0.5, -0.5, 1.0, -1.0]:
				if Paths.open(global_position + way.rotated(Vector3.UP, turn) * (1.6 + data.long * 2.0)):
					way = way.rotated(Vector3.UP, turn)
					break
			_dir = _dir.slerp(way, 1.0 - exp(-4.0 * dt)).normalized() if _dir.dot(way) > -0.95 else way
			if gap > 62.0 and _t > 5.0 and kind != "hare":
				state = "look"
				_t = 0.0
				fear = 0.5
			if hp < data.hp:
				_drip -= dt
				if _drip < 0.0:
					_drip = randf_range(0.35, 0.8)
					Fx.stain(get_parent(), global_position, randf_range(0.12, 0.3))
	_speed = move_toward(_speed, want, (14.0 if want > _speed else 9.0) * dt)
	_graze = move_toward(_graze, 1.0 if state == "graze" and _speed < 0.1 and fposmod(_t, 13.0) < 9.0 else 0.0, dt * (0.7 if state == "graze" else 3.0))
	_step(dt)


## Round trunks and walls, and never into them.
func _mind(dt: float) -> void:
	var wide: float = data.wide * 0.7
	var up: float = maxf(data.tall * 0.72, wide + 0.12)
	var nose: float = data.long + 0.25
	var way := Paths.past(self, _dir, nose + _speed * 0.4, wide, up, valley.terrain)
	if way != _dir:
		_dir = _dir.slerp(way, 1.0 - exp(-14.0 * dt)).normalized() if _dir.dot(way) > -0.95 else way
	if Paths.free_ahead(self, _dir, nose + _speed * dt, wide, up, valley.terrain) < nose + _speed * dt:
		_speed = 0.0


func _step(dt: float) -> void:
	var before := _beat
	if _speed > 0.01:
		_mind(dt)
	if kind == "hare":
		_hop(dt)
	else:
		var run := smoothstep(2.0, 5.0, _speed)
		_pace = move_toward(_pace, clampf(_speed / 0.8, 0.0, 1.0) + run, dt * 3.0)
		_beat += dt * _speed / data.stride * lerpf(3.1, 1.0, run) * TAU
		var to := global_position + _dir * _speed * dt
		if _speed > 0.01 and not Paths.open(to + _dir * 0.8) and state == "graze":
			_dir = _dir.rotated(Vector3.UP, 1.4)
			to = global_position
		var here := valley.terrain.ground(to)
		global_position = here
		var ahead := valley.terrain.ground(to + _dir * 0.7) - valley.terrain.ground(to - _dir * 0.7)
		global_basis = global_basis.slerp(Basis.looking_at(ahead.normalized(), Vector3.UP), 1.0 - exp(-7.0 * dt)).orthonormalized()
		_say("beat", _beat)
		_say("pace", _pace)
		_say("graze", _graze)
	_track(before)
	if _fur:
		var eye := get_viewport().get_camera_3d()
		var far := eye.global_position.distance_to(global_position) if eye else 0.0
		var n := LAYERS if far < 9.0 else (9 if far < 20.0 else (5 if far < 40.0 else 2))
		if _fur.multimesh.visible_instance_count != n:
			_fur.multimesh.visible_instance_count = n
			_fur.set_instance_shader_parameter("layers", float(n))


## What its feet leave in the snow.
func _track(before: float) -> void:
	if _speed > 0.3 and int(before / PI) != int(_beat / PI):
		var side: Vector3 = _dir.cross(Vector3.UP) * data.wide * 0.45 * (1.0 if int(_beat / PI) % 2 else -1.0)
		valley.terrain.press(global_position + side, 0.05 + 0.03 * data.tall, 0.8, _dir, 1.5)
		if _speed > 4.0:
			Fx.kick(get_parent(), global_position, _dir)


## Bites, stalks and circles: what a wolf does about a man.
func hunts() -> bool:
	return false


## A hare goes in bounds, and lies in its form when it does not.
func _hop(dt: float) -> void:
	if _speed < 0.5:
		_say("moving", 0.0)
		global_position = valley.terrain.ground(global_position)
		return
	var hop := _beat / TAU
	_beat += dt * 2.9 * TAU
	var k := fposmod(_beat / TAU, 1.0)
	var to := global_position + _dir * _speed * dt
	var here := valley.terrain.ground(to)
	global_position = here + Vector3.UP * (sin(k * PI) * 0.24 + 0.02)
	var ahead := (valley.terrain.ground(to + _dir * 0.4) - here).normalized()
	global_basis = Basis.looking_at((ahead + Vector3.UP * cos(k * PI) * 0.28).normalized(), Vector3.UP)
	_say("moving", 1.0)
	_say("beat", _beat)
	if int(hop) != int(_beat / TAU):
		Fx.kick(get_parent(), here, _dir)


## The legs give way, and it comes down on its side.
func _die(dt: float) -> void:
	if _fallen >= 1.0:
		return
	_speed = move_toward(_speed, 0.0, 12.0 * dt)
	_pace = move_toward(_pace, 0.0, dt * 2.0)
	_graze = move_toward(_graze, 0.35, dt)
	_fallen = minf(_fallen + dt * 1.7, 1.0)
	var k := _fallen * _fallen * (3.0 - 2.0 * _fallen)
	var at := valley.terrain.ground(global_position + _dir * _speed * dt)
	global_position = at + Vector3.UP * data.wide * 0.62 * k
	var ahead := (valley.terrain.ground(at + _dir * 0.7) - valley.terrain.ground(at - _dir * 0.7)).normalized()
	global_basis = Basis.looking_at(ahead, Vector3.UP) * Basis(Vector3.BACK, _side * 1.5 * k)
	_say("pace", _pace)
	_say("graze", _graze)
	if _fallen >= 1.0:
		Fx.snow(get_parent(), global_position, 14, 0.6)
		Fx.stain(get_parent(), at, 0.8 * data.tall + 0.2)
