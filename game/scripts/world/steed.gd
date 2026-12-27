class_name Steed
extends Node3D
## A horse's body: bones, hide, hair, harness, and the way it goes. She looks along +z.
## Nothing is recorded. A hoof that carries stays where it was set down in the world, so it cannot slide, whatever the body does; the
## joints of the leg follow from there. Which hoof carries when is what makes a walk, a trot, a canter or a gallop.

## A hoof has come down: where, and how hard.
signal trod(at: Vector3, force: float)

## In the order of the legs below: when in the round each comes down.
const FALLS := [[0.0, 0.50, 0.22, 0.72], [0.0, 0.50, 0.50, 1.00], [0.0, 0.30, 0.30, 0.60], [0.0, 0.13, 0.36, 0.52]]
## Of each gait: how much of the round a hoof carries; metres of a round, and more of them with speed; how high a hoof is lifted; how far
## the knee folds.
const GAITS := [[0.60, 1.00, 0.42, 0.10, 0.85], [0.37, 1.50, 0.26, 0.17, 1.25], [0.29, 1.80, 0.21, 0.24, 1.55], [0.18, 2.00, 0.27, 0.32, 1.85]]
const LEGS := [["thigh_l", "gaskin_l", "hock_l", "hpast_l", "hhoof_l"], ["thigh_r", "gaskin_r", "hock_r", "hpast_r", "hhoof_r"], ["arm_l", "fore_l", "shin_l", "past_l", "hoof_l"], ["arm_r", "fore_r", "shin_r", "past_r", "hoof_r"]]
## Where the rider belongs, on the horse at rest: his hips, the tread of the stirrup on the left, the ring of the bit on the left, his hand.
const HIPS := Vector3(0, 1.710, 0.000)
const TREAD := Vector3(0.379, 0.850, 0.038)
const BIT := Vector3(0.080, 1.590, 1.350)
const HAND := Vector3(0.075, 1.855, 0.33)
## The painted textures of each piece: colour, then shadow and roughness, then relief.
const PAINT := {"hide": "hide", "cloth": "hide", "saddle": "saddle", "straps": "straps"}
const NECK := ["neck_1", "neck_2", "neck_3", "neck_4", "head"]

## The height of the ground at (x, z).
var ground: Callable
## Metres a second she goes forward; the owner moves the node itself.
var speed := 0.0
## Which way she bends, radians a second.
var turning := 0.0
## Head down to the ground, 0 to 1.
var graze := 0.0
## Off the ground: a leap. rise: metres a second upwards.
var air := false
var rise := 0.0
## 0 standing or walking, 1 trot, 2 canter, 3 gallop, and everything between.
var gait := 0.0
var beat := 0.0
var bridled := true
## Where the hands hold the reins, left and right, seen from her; without a rider they lie on the pommel.
var held: Array = []

static var _scene: PackedScene
static var _paint := {}
## Smaller animals go by the same rule on tables of their own (paws.gd). size: their legs beside a horse's; toe: how far the tip of the
## foot lies before its last joint; paces: the speeds between which they change from each gait to the next.
var size := 1.0
var toe := 0.078
var falls := FALLS
var gaits := GAITS
var paces := [2.1, 2.9, 5.4, 6.8, 9.0, 11.0]
var sk: Skeleton3D
var meshes: Array[MeshInstance3D] = []
var _id := {}
var _rest := {}
var _at := {}
var _r := {}
var _legs: Array[Dictionary] = []
var _pitch := 0.0
var _down := 0.0
var _roll := 0.0
var _leap := 0.0
var _t := randf() * 50.0
var _reins: MeshInstance3D
var _new := true
var _breath: GPUParticles3D
var _lung := 0.0


## Goes by herself: tied to a rail, or in a picture.
var alone := false


## ghost: one of the Wild Hunt's, half smoke and without harness. look: her colours, or none for the bay.
static func make(ground_: Callable, ghost := false, look := {}) -> Steed:
	var s := Steed.new()
	s.ground = ground_
	s.bridled = not ghost
	if _scene == null:
		_scene = load("res://assets/animals/steed.glb")
	var body: Node3D = _scene.instantiate()
	s.add_child(body)
	s.sk = body.find_children("*", "Skeleton3D", true, false)[0]
	for m: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		var n := String(m.name)
		if ghost and n == "tack":
			m.queue_free()
			continue
		m.layers = 2
		m.extra_cull_margin = 1.2
		s.meshes.append(m)
		if ghost:
			m.material_override = Mats.shader("horse", {"part": 0 if n == "hide" else 1})
		elif n != "hair":
			for i in m.mesh.get_surface_count():
				var what := m.mesh.surface_get_material(i).resource_name
				if what == "eyes":
					m.set_surface_override_material(i, Mats.shader("mare_eye"))
				elif what != "hide":
					m.set_surface_override_material(i, Mats.shader("mare_tack", {"part": 2}.merged(_painted(what))))
	s._bones()
	if not ghost:
		s.wear(look)
		s._reins = MeshInstance3D.new()
		s._reins.mesh = ImmediateMesh.new()
		s._reins.material_override = Mats.shader("mare_tack", {"part": 3})
		s._reins.layers = 2
		s.add_child(s._reins)
		s._breath = Fx.breath()
		s.add_child(s._breath)
	return s


func _bones() -> void:
	for b in sk.get_bone_count():
		var n := sk.get_bone_name(b)
		_id[n] = b
		_rest[n] = sk.get_bone_global_rest(b)
		_at[n] = _rest[n].origin
		_r[n] = Basis.IDENTITY
	for i in 4:
		_legs.append(_measure(i))


static func _painted(what: String) -> Dictionary:
	if not _paint.has(what):
		var file := "res://assets/animals/steed_" + String(PAINT[what])
		_paint[what] = {"paint_c": load(file + "_c.jpg"), "paint_orm": load(file + "_orm.png"), "paint_n": load(file + "_n.png")}
	return _paint[what]


## Lengths and angles of a leg as it stands: angles from straight down, forward positive.
func _measure(i: int) -> Dictionary:
	var names: Array = LEGS[i]
	var long := []
	var turn := []
	for k in 4:
		var d: Vector3 = _rest[names[k + 1]].origin - _rest[names[k]].origin
		long.append(Vector2(d.y, d.z).length())
		turn.append(atan2(d.z, -d.y))
	var hoof: Vector3 = _rest[names[4]].origin
	var tip := Vector3(hoof.x, 0.0, hoof.z + toe)
	return {"fore": i >= 2, "names": names, "long": long, "turn": turn, "toe": tip, "off": tip - hoof, "down": true, "s": 0.0, "from": tip, "at": Vector3.ZERO, "lift": 0.0, "tip": 0.0, "ago": 1.0}


## Set down somewhere else: all four feet under her at once.
func stand() -> void:
	_new = true


func _place(p: Vector3) -> Vector3:
	return Vector3(p.x, ground.call(p.x, p.z), p.z)


func _mix(column: int, g: float) -> float:
	var i := mini(int(g), 2)
	return lerpf(gaits[i][column], gaits[i + 1][column], g - i)


func go(dt: float) -> void:
	dt = minf(dt, 0.05)
	_t += dt
	var want := smoothstep(paces[0], paces[1], speed) + smoothstep(paces[2], paces[3], speed) + smoothstep(paces[4], paces[5], speed)
	gait = move_toward(gait, want, dt * 2.4)
	var moving := smoothstep(0.05, 1.2, speed)
	var duty := _mix(0, gait)
	var round_ := _mix(1, gait) + _mix(2, gait) * speed
	var step := dt * speed / round_
	beat = fposmod(beat + step, 1.0)
	var here := global_transform
	var inv := here.affine_inverse()
	_ground_lie(dt, here)
	_feet(dt, here, inv, duty, round_, step)
	_body(moving, here)
	for l in _legs:
		_leg(l, inv)
	_write()
	if _reins:
		_draw_reins()
	if _breath:
		_breathe(dt, here, round_)


func _breathe(dt: float, here: Transform3D, round_: float) -> void:
	_lung += dt * (0.28 if speed < 2.0 else speed / round_ if gait > 1.5 else 0.7)
	_breath.global_transform = Transform3D(here.basis * (_r.head as Basis) * Basis(Vector3.RIGHT, 0.7), point("head", Vector3(0, 1.600, 1.46)))
	_breath.emitting = Person.icy and fposmod(_lung, 1.0) < 0.40


## How the ground lies under her: she stands along it, and her feet reach the rest.
func _ground_lie(dt: float, here: Transform3D) -> void:
	var f := here.basis.z * 0.62 * size
	var a: float = ground.call(here.origin.x + f.x, here.origin.z + f.z)
	var b: float = ground.call(here.origin.x - f.x, here.origin.z - f.z)
	var k := 1.0 if _new else 1.0 - exp(-11.0 * dt)
	_leap = move_toward(_leap, 1.0 if air else 0.0, dt * (6.0 if air else 3.5))
	_pitch = lerpf(_pitch, clampf(rise * 0.075, -0.30, 0.34) if air else clampf(atan2(a - b, 1.24 * size), -0.6, 0.6) * 0.88, k)
	_down = lerpf(_down, 0.0 if air else clampf(minf((a + b) * 0.5, minf(a, b) + 0.14 * size) - here.origin.y, -0.6, 0.6), k)
	_roll = lerpf(_roll, clampf(-turning * speed * 0.012, -0.20, 0.20), 1.0 - exp(-5.0 * dt))


func _feet(dt: float, here: Transform3D, inv: Transform3D, duty: float, round_: float, step: float) -> void:
	var travel := minf(duty * round_, 1.06 * size)
	var still := speed < 0.12
	var busy := false
	for l in _legs:
		busy = busy or not l.down
	for i in 4:
		var l := _legs[i]
		var mark: Vector3 = l.toe
		if _new:
			l.down = true
			l.at = _place(here * mark)
			l.ago = 1.0
		l.ago = minf(l.ago + dt * 5.0, 1.0)
		var phase := fposmod(beat - _fall(i), 1.0)
		if l.down:
			var p: Vector3 = inv * (l.at as Vector3)
			var go_ := false
			if air:
				go_ = true
			elif still:
				go_ = not busy and Vector2(p.x - mark.x, p.z - mark.z).length() > 0.07 * size
			else:
				go_ = phase > duty and (1.0 - phase) > 0.25 * (1.0 - duty)
			if go_ or absf(p.z - mark.z) > 0.92 * size or absf(p.x - mark.x) > 0.42 * size:
				l.down = false
				l.s = 0.0
				l.from = p
				busy = true
			# The heel comes up before the toe leaves
			var late := 0.0 if still else smoothstep(0.62, 1.0, phase / duty) * float(phase <= duty)
			l.tip = lerpf(l.tip, late * lerpf(0.35, 0.75, gait / 3.0), 1.0 - exp(-30.0 * dt))
			l.lift = 0.0
			continue
		if air:
			var to: Vector3 = mark + (Vector3(0, 0.50, 0.20) if l.fore else Vector3(0, 0.34, -0.30 + 0.45 * smoothstep(1.0, -2.0, rise)))
			var now: Vector3 = inv * (l.at as Vector3)
			l.at = here * now.lerp(to, 1.0 - exp(-10.0 * dt))
			l.tip = lerpf(l.tip, 1.1 if l.fore else 0.7, 1.0 - exp(-9.0 * dt))
			l.lift = 1.0
			l.s = 0.5
			l.from = (inv * (l.at as Vector3)) * Vector3(1, 0, 1)
			continue
		var ds: float = dt / 0.34 if still else (step * (1.0 - l.s) / maxf(1.0 - phase, 0.02) if phase > duty else dt / 0.10)
		l.s = minf(l.s + maxf(ds, dt * 0.6), 1.0)
		var s: float = l.s
		var land := mark + Vector3(0, 0, 0.0 if still else travel * 0.5 + (0.11 if l.fore else 0.05) * size)
		var from: Vector3 = l.from
		var way := smoothstep(0.0, 1.0, s) * 0.75 + s * 0.25
		var p := here * Vector3(lerpf(from.x, land.x, way), 0.0, lerpf(from.z, land.z, way))
		var high := (0.05 * size if still else _mix(3, gait) * (1.0 if l.fore else 0.8)) * sin(PI * pow(s, 0.85))
		l.at = _place(p) + Vector3.UP * high
		l.lift = sin(PI * pow(s, 0.80))
		# Off with the toe pointing down and back, down flat with the heel a little first
		var tip := lerpf(0.35, 0.75, gait / 3.0) * (1.0 - smoothstep(0.0, 0.3, s)) + lerpf(0.55, 1.55, gait / 3.0) * sin(PI * clampf(s / 0.72, 0.0, 1.0)) - 0.12 * smoothstep(0.75, 0.95, s) * (1.0 - smoothstep(0.96, 1.0, s))
		l.tip = tip * (0.4 if still else 1.0)
		if s >= 1.0:
			l.down = true
			l.at = _place(l.at)
			l.tip = 0.0
			l.ago = 0.0
			if not still or gait > 0.0:
				trod.emit(l.at, clampf(0.35 + gait * 0.25, 0.0, 1.0))
	_new = false


func _fall(i: int) -> float:
	var g := mini(int(gait), 2)
	return lerpf(falls[g][i], falls[g + 1][i], gait - g)


## Turns a bone, on top of what the bone before it did.
func _bend(n: String, parent: String, b: Basis) -> void:
	_r[n] = (_r[parent] as Basis) * b
	_at[n] = _at[parent] + (_r[parent] as Basis) * ((_rest[n] as Transform3D).origin - (_rest[parent] as Transform3D).origin)


static func _nod(a: float) -> Basis:
	return Basis(Vector3.RIGHT, a)


func _body(moving: float, here: Transform3D) -> void:
	var trot := clampf(1.0 - absf(gait - 1.0), 0.0, 1.0) * moving
	var walk := clampf(1.0 - gait, 0.0, 1.0) * moving
	var run := smoothstep(1.0, 2.0, gait) * moving
	var full := smoothstep(2.0, 3.0, gait) * moving
	var on := TAU * beat
	# Lowest where the most legs carry
	var y := -0.045 * trot * cos(2.0 * (on - TAU * 0.185)) - 0.010 * walk * cos(2.0 * (on - 0.9)) - lerpf(0.060, 0.050, full) * run * cos(on - TAU * 0.42)
	y -= 0.025 * walk + 0.030 * trot + lerpf(0.045, 0.070, full) * run
	y += sin(_t * 1.5) * 0.004 * (1.0 - moving)
	y *= 1.0 - _leap
	var rock := (lerpf(0.075, 0.060, full) * run * cos(on - 0.5) + 0.012 * walk * cos(2.0 * on)) * (1.0 - _leap)
	var tuck := (0.15 * full + 0.07 * run) * cos(on + 0.75) * (1.0 - _leap)
	var pivot := Vector3(0, 1.25, 0.0)
	var root: Transform3D = _rest.root
	var sway := 0.018 * walk * sin(on) + 0.010 * trot * sin(on)
	_r.root = Basis(Vector3.BACK, _roll + sway) * _nod(-_pitch - rock)
	_at.root = pivot * (1.0) + (_r.root as Basis) * (root.origin - pivot) + Vector3(0, _down + y, 0)
	var lean := clampf(turning * 0.10, -0.16, 0.16)
	_bend("pelvis", "root", _nod(-tuck) * Basis(Vector3.UP, -lean * 0.5 + 0.030 * walk * sin(on)))
	_bend("loin", "root", _nod(tuck * 0.25) * Basis(Vector3.UP, lean * 0.3))
	_bend("chest", "loin", _nod(tuck * 0.15) * Basis(Vector3.UP, lean * 0.5))
	# The head balances the rest: it nods with the walk, is carried still at a trot, and reaches out at a gallop
	var nod := 0.050 * walk * sin(2.0 * on + 0.6) + 0.018 * trot * cos(2.0 * on) + 0.085 * run * cos(on + 0.25)
	var low := 0.10 * walk + 0.05 * trot + 0.15 * run + 0.10 * full - 0.10 * _leap + sin(_t * 0.6) * 0.03 * (1.0 - moving)
	var side := lean * 1.1 + (sin(_t * 0.23) * 0.5 * smoothstep(0.55, 0.95, sin(_t * 0.31)) * (1.0 - moving) * (1.0 - graze))
	var up := "chest"
	for i in 5:
		var n: String = NECK[i]
		var a: float = (nod + low) * [0.45, 0.25, 0.20, 0.10, -0.55][i] + graze * [0.52, 0.42, 0.40, 0.34, -0.42][i] + _pitch * [0.12, 0.12, 0.12, 0.12, 0.3][i]
		if i == 4:
			a += graze * 0.05 * sin(_t * 5.0) - 0.10 * run
		_bend(n, up, Basis(Vector3.UP, side * 0.24) * _nod(a))
		up = n
	_bend("jaw", "head", _nod(0.05 * graze * maxf(sin(_t * 7.0), 0.0)))
	for q: String in ["l", "r"]:
		var s := 1.0 if q == "l" else -1.0
		var flick := maxf(sin(_t * 1.7 + s * 1.3) - 0.93, 0.0) * 9.0 * (1.0 - run)
		_bend("ear_" + q, "head", Basis(Vector3.UP, s * (0.15 + flick * 0.8)) * _nod(-0.45 * run - 0.12 * flick))
	var swish := (sin(_t * 2.1) * 0.16 * smoothstep(0.2, 0.9, sin(_t * 0.37)) + 0.05 * sin(on) * moving)
	up = "pelvis"
	for i in 5:
		var n := "tail_%d" % (i + 1)
		var a: float = ([0.42, 0.30, 0.16, 0.05, -0.08][i] * (run * 0.8 + full * 0.35)) + trot * [0.16, 0.10, 0.02, 0.0, 0.0][i] + 0.07 * run * sin(on * 1.0 - i * 0.8) - _pitch * 0.12
		_bend(n, up, Basis(Vector3.BACK, swish * (0.4 + i * 0.25)) * _nod(a))
		up = n


## The joints of one leg between the body and where its toe is.
func _leg(l: Dictionary, inv: Transform3D) -> void:
	var names: Array = l.names
	var mark: Vector3 = inv * (l.at as Vector3)
	var home: Vector3 = l.toe
	var top: Vector3
	if l.fore:
		# The shoulder blade glides on the ribs and gives the leg half of its reach
		var blade: String = "blade_" + (names[0] as String).right(1)
		_bend(blade, "chest", _nod(-clampf((mark.z - home.z) * 0.34 / size + l.lift * 0.05, -0.24, 0.30)))
		top = _at[blade] + (_r[blade] as Basis) * ((_rest[names[0]] as Transform3D).origin - (_rest[blade] as Transform3D).origin)
	else:
		top = _at.pelvis + (_r.pelvis as Basis) * ((_rest[names[0]] as Transform3D).origin - (_rest.pelvis as Transform3D).origin)
	var turn: Array = l.turn
	var long: Array = l.long
	var tip: float = l.tip - (_pitch * (1.0 - l.lift))
	var press: float = (1.0 - l.lift) * sin(clampf(l.ago, 0.0, 1.0) * PI) * 0.10 + (0.16 * clampf(gait, 0.0, 1.5) / 1.5 * smoothstep(0.35 * size, 0.0, absf(mark.z - home.z)) if l.down else 0.0)
	var hoof := mark - _nod(tip) * (l.off as Vector3)
	var past: float = turn[3] + press - l.tip * 0.85
	var fetlock: Vector3 = hoof - Vector3(0, -cos(past), sin(past)) * float(long[3])
	var d: Vector3 = fetlock - top
	var need := d.length()
	var fold: float = l.lift * (_mix(4, gait) * minf(speed * 0.6, 1.0) if not air else 1.7) * (0.62 if l.fore else 0.22)
	var a := -0.62
	var b := 2.1
	for n in 11:
		var m: float = (a + b) * 0.5
		if _reach(l, m, fold).length() > need:
			a = m
		else:
			b = m
	var f := (a + b) * 0.5
	var angles := _angles(l, f, fold)
	var have := _reach(l, f, fold)
	var across := Vector2(d.x, d.y)
	var spin := atan2(d.z, across.length()) - atan2(have.y, have.x)
	var lat := Basis(Vector3.BACK, atan2(d.x, -d.y))
	for k in 3:
		angles[k] += spin
	_crouch(l, angles, Vector2(across.length(), d.z))
	var p := top
	for k in 3:
		var o: float = angles[k]
		_at[names[k]] = p
		_r[names[k]] = lat * _nod(-(o - turn[k]))
		p += lat * Vector3(0, -cos(o), sin(o)) * long[k]
	_at[names[3]] = p
	_r[names[3]] = _nod(-(past - turn[3]))
	_at[names[4]] = p + Vector3(0, -cos(past), sin(past)) * long[3]
	_r[names[4]] = _nod(tip)


## A last word on the angles of a leg, whose end is to: (down, forward) from its top.
func _crouch(_l: Dictionary, _angles: Array, _to: Vector2) -> void:
	pass


## f: how far the joints that work together are bent; fold: what the knee does beyond that while the hoof is in the air.
func _angles(l: Dictionary, f: float, fold: float) -> Array:
	var t: Array = l.turn
	if l.fore:
		var low: float = t[1] + 0.5 * f
		return [t[0] - 0.5 * f, low, low + (t[2] - t[1]) - fold - maxf(f - 0.12, 0.0) * 0.9]
	return [t[0] + 0.45 * f, t[1] - 0.52 * f, t[2] + 0.48 * f + fold * 0.3]


## From the top of the leg to the fetlock: (down, forward).
func _reach(l: Dictionary, f: float, fold: float) -> Vector2:
	var a := _angles(l, f, fold)
	var r := Vector2.ZERO
	for k in 3:
		r += Vector2(cos(a[k]), sin(a[k])) * l.long[k]
	return r


func _write() -> void:
	for n: String in _id:
		var b: int = _id[n]
		var up := sk.get_bone_parent(b)
		var g := Transform3D((_r[n] as Basis) * (_rest[n] as Transform3D).basis, _at[n])
		if up >= 0:
			var m := sk.get_bone_name(up)
			g = Transform3D((_r[m] as Basis) * (_rest[m] as Transform3D).basis, _at[m]).affine_inverse() * g
		sk.set_bone_pose(b, g)


## Where a point of the horse at rest is now, in the world.
func point(bone: String, p: Vector3) -> Vector3:
	return global_transform * ((_at[bone] as Vector3) + (_r[bone] as Basis) * (p - (_rest[bone] as Transform3D).origin))


## How the saddle lies.
func lie() -> Basis:
	return global_basis.orthonormalized() * (_r.chest as Basis)


func _process(dt: float) -> void:
	if alone:
		go(dt)


## The colours of another horse on the same bones.
func wear(look: Dictionary) -> void:
	for m in meshes:
		var n := String(m.name)
		if n == "hide":
			m.set_surface_override_material(0, Mats.shader("mare_hide", {"part": 0}.merged(_painted("hide")).merged(look)))
		elif n == "hair":
			m.material_override = Mats.shader("mare_hair", {"part": 1}.merged(look))


func paint(what: String, value: float) -> void:
	for m in meshes:
		m.set_instance_shader_parameter(what, value)


func _draw_reins() -> void:
	var im: ImmediateMesh = _reins.mesh
	im.clear_surfaces()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var inv := global_transform.affine_inverse()
	for i in 2:
		var s := 1.0 if i == 0 else -1.0
		var a := inv * point("head", BIT * Vector3(s, 1, 1))
		var b: Vector3 = held[i] if held.size() == 2 else inv * point("chest", Vector3(0.05 * s, 1.690, 0.40))
		var slack := 0.05 if held.size() == 2 else 0.16
		var out: Array[Vector3] = []
		for n in 13:
			var t := n / 12.0
			var bow := sin(PI * t)
			# Round the neck, not through it
			out.append(a.lerp(b, t) + Vector3(s * bow * (0.105 if held.size() == 2 else 0.150), -bow * slack, 0))
		for n in 12:
			var up := Vector3(0, 0.011, 0)
			var q: Array[Vector3] = [out[n] + up, out[n + 1] + up, out[n + 1] - up, out[n] - up]
			for k: int in [0, 1, 2, 0, 2, 3]:
				im.surface_set_normal(Vector3(s, 0, 0))
				im.surface_set_color(Color(0.5, 0, 0, 1))
				im.surface_set_uv2(Vector2(q[k].z, 1.0 - q[k].y))
				im.surface_add_vertex(q[k])
	im.surface_end()
