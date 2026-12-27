class_name Paws
extends Steed
## A dog's body: a scanned dog on the joints that came with it, and the way he goes. The feet follow the same rule as a horse's: a paw
## that carries stays where it was set down. He also sits, puts his nose to the ground, wags, pants, looks at people and barks.

## Name, and what the book says of it. The order is that of dog.gdshaderinc.
const COATS := [["Shepherd", "Tan, with a black saddle and a black mask"], ["Black", "Black all over, and a little grey round the mouth"], ["Wolf-grey", "Every hair light and dark by turns"], ["Mountain dog", "Black, rust and white, as they are bred beyond the lake"], ["White", "White, so that a herdsman can tell him from a wolf"], ["Red", "Red as a fox, with a dark muzzle"], ["Brindle", "Striped, brown and black"], ["Pied", "Liver on white, and freckles"]]
const DOG_FALLS := [[0.0, 0.50, 0.22, 0.72], [0.0, 0.50, 0.50, 1.00], [0.0, 0.26, 0.28, 0.58], [0.0, 0.12, 0.56, 0.44]]
const DOG_GAITS := [[0.58, 0.42, 0.33, 0.055, 0.95], [0.37, 0.62, 0.22, 0.080, 1.15], [0.23, 0.85, 0.20, 0.110, 1.35], [0.15, 1.00, 0.19, 0.130, 1.60]]
const MARROW := ["neck_1", "neck_2", "neck_3", "head"]

## 1 sits.
var sit := 0.0
var wag := 0.0
## 1 out of breath: the jaw goes, and the flanks.
var pant := 0.0
## 1 ears back, 0 upright.
var shy := 0.0
## What he looks at while he stands or sits, in the world, or INF.
var heed := Vector3.INF
var coat := -1

static var _kennel: PackedScene
var _near: MeshInstance3D
var _far: MeshInstance3D
var _home: Array[Vector3] = []
var _gaze := Vector2.ZERO
var _snap := 0.0


static func bred(ground_: Callable, coat_ := 0) -> Paws:
	var s := Paws.new()
	s.ground = ground_
	s.bridled = false
	s.size = 0.42
	s.toe = 0.040
	s.falls = DOG_FALLS
	s.gaits = DOG_GAITS
	s.paces = [1.5, 2.1, 4.0, 5.0, 6.4, 7.8]
	if _kennel == null:
		_kennel = load("res://assets/animals/dog.glb")
	var body: Node3D = _kennel.instantiate()
	s.add_child(body)
	s.sk = body.find_children("*", "Skeleton3D", true, false)[0]
	for m: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		m.layers = 2
		m.extra_cull_margin = 0.6
		s.meshes.append(m)
		if String(m.name).begins_with("fur"):
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if m.name == "fur_near":
				s._near = m
			else:
				s._far = m
	s._bones()
	for l in s._legs:
		s._home.append(l.toe)
	s.dress(coat_)
	s._breath = Fx.breath()
	s._breath.amount = 14
	s._breath.scale = Vector3.ONE * 0.55
	s.add_child(s._breath)
	return s


## Another coat on the same dog.
func dress(coat_: int) -> void:
	if coat == coat_:
		return
	coat = coat_
	var look := {"coat": coat, "paint_c": load("res://assets/animals/dog_c.png"), "paint_n": load("res://assets/animals/dog_n.png")}
	var hair := Mats.shader("dog_hair", look)
	for m in meshes:
		m.material_override = hair if m in [_near, _far] else Mats.shader("dog_eye" if m.name == "eyes" else "dog_hide", look)


func bark() -> void:
	_snap = 1.0


## Hairs cost something: fewer of them, further off.
func thin(far: float) -> void:
	_near.visible = far < 11.0
	_far.visible = far < 45.0


func _breathe(dt: float, here: Transform3D, _round: float) -> void:
	_lung += dt * lerpf(0.32, 2.4, pant)
	_breath.global_transform = Transform3D(here.basis * (_r.head as Basis) * Basis(Vector3.RIGHT, 0.5), point("head", Vector3(0, 0.640, 0.690)))
	_breath.emitting = Person.icy and visible and fposmod(_lung, 1.0) < 0.42


func go(dt: float) -> void:
	_snap = move_toward(_snap, 0.0, dt * 4.5)
	pant = move_toward(pant, smoothstep(2.0, 5.5, speed), dt * (0.30 if speed > 2.0 else 0.06))
	var to := Vector2.ZERO
	if heed != Vector3.INF and speed < 0.6:
		var d := global_transform.affine_inverse() * heed - Vector3(0, lerpf(0.72, 0.80, sit), 0.45)
		to = Vector2(clampf(atan2(d.x, maxf(d.z, 0.05)), -1.15, 1.15), clampf(atan2(d.y, Vector2(d.x, d.z).length()), -0.5, 0.6)) * (1.0 - graze)
	_gaze = _gaze.lerp(to, 1.0 - exp(-4.0 * minf(dt, 0.05)))
	# To sit down he brings the hind feet under him
	for i in 2:
		_legs[i].toe = _home[i] + Vector3(0.030 * signf(_home[i].x), 0, 0.285) * smoothstep(0.15, 0.75, sit)
	super(dt)


func _body(moving: float, _here: Transform3D) -> void:
	var trot := clampf(1.0 - absf(gait - 1.0), 0.0, 1.0) * moving
	var walk := clampf(1.0 - gait, 0.0, 1.0) * moving
	var run := smoothstep(1.0, 2.0, gait) * moving
	var full := smoothstep(2.0, 3.0, gait) * moving
	var rest := 1.0 - moving
	var on := TAU * beat
	var down := smoothstep(0.0, 1.0, sit)
	var y := -0.020 * trot * cos(2.0 * (on - TAU * 0.21)) - 0.005 * walk * cos(2.0 * (on - 0.9)) - lerpf(0.030, 0.040, full) * run * cos(on - TAU * 0.40)
	y -= 0.012 * walk + 0.020 * trot + 0.035 * run + 0.055 * graze * (1.0 - down)
	var rock := lerpf(0.085, 0.105, full) * run * cos(on - 0.5) + 0.012 * walk * cos(2.0 * on)
	# At a gallop the back folds and stretches, more than a horse's ever does
	var tuck := (0.32 * full + 0.14 * run) * cos(on + 0.75)
	var puff := sin(TAU * _lung) * lerpf(0.006, 0.014, pant) * rest
	# He goes down round the shoulders, which stay above the fore feet
	var pivot := Vector3(0, 0.520, 0.275)
	var root: Transform3D = _rest.root
	var sway := 0.030 * walk * sin(on) + 0.012 * trot * sin(on)
	_r.root = Basis(Vector3.BACK, _roll * 1.4 + sway * 0.6) * _nod(-_pitch * (1.0 - 0.5 * down) - rock - 0.82 * down + 0.16 * graze * (1.0 - down) + puff * 0.4)
	_at.root = pivot + (_r.root as Basis) * (root.origin - pivot) + Vector3(0, _down + y + 0.030 * down, 0.020 * down)
	var lean := clampf(turning * 0.12, -0.30, 0.30)
	var hips := sin(_t * 13.0) * 0.07 * wag * rest * (1.0 - down * 0.6)
	_bend("pelvis", "root", _nod(-tuck * 1.1 - 0.12 * down) * Basis(Vector3.UP, -lean * 0.8 + sway * 1.4 + hips))
	_bend("loin", "root", _nod(tuck * 0.5 + 0.08 * down) * Basis(Vector3.UP, lean * 0.5 - sway * 0.6 - hips * 0.5))
	_bend("chest", "loin", _nod(tuck * 0.35 + 0.14 * down + 0.22 * graze * (1.0 - down)) * Basis(Vector3.UP, lean * 0.7 - sway * 0.6))
	# The head: low and level at a trot, reaching out at a gallop, up when he sits and looks at somebody
	var nod := 0.045 * walk * sin(2.0 * on + 0.6) + 0.020 * trot * cos(2.0 * on) + 0.11 * run * cos(on + 0.25)
	var low := 0.22 * walk + 0.40 * trot + 0.55 * run + 0.10 * full + sin(_t * 0.7) * 0.03 * rest + 0.10 * wag * rest * (1.0 - down)
	var idle := sin(_t * 0.23) * 0.7 * smoothstep(0.45, 0.9, sin(_t * 0.31)) * rest * (1.0 - graze) * float(heed == Vector3.INF)
	var turn := _gaze.x + idle + lean * 1.3
	var toss := sin(PI * _snap)
	var up := "chest"
	for i in 4:
		var n: String = MARROW[i]
		var a: float = (nod + low) * [0.45, 0.35, 0.25, -0.85][i] + graze * [0.46, 0.42, 0.36, -0.90][i] * (1.0 - 0.5 * down) + _pitch * [0.15, 0.15, 0.15, 0.4][i]
		a += down * [0.16, 0.20, 0.20, 0.26][i] - _gaze.y * [0.15, 0.2, 0.25, 0.4][i] - toss * [0.05, 0.08, 0.08, 0.14][i]
		# Nose to the ground he sniffs, and the head swings over the track
		var swing := graze * (0.10 * sin(_t * 1.7) + 0.05 * sin(_t * 4.1))
		if i == 3:
			a += graze * 0.04 * sin(_t * 9.0)
		_bend(n, up, Basis(Vector3.UP, turn * [0.22, 0.24, 0.26, 0.28][i] + swing) * _nod(a) * Basis(Vector3.BACK, (0.10 * sin(_t * 0.19) * rest * smoothstep(0.6, 0.9, sin(_t * 0.27)) if i == 3 else 0.0)))
		up = n
	_bend("jaw", "head", _nod(lerpf(-0.10, 0.02 + 0.055 * sin(TAU * _lung), pant) + 0.42 * toss))
	for q: String in ["l", "r"]:
		var s := 1.0 if q == "l" else -1.0
		var flick := maxf(sin(_t * 1.9 + s * 1.3) - 0.94, 0.0) * 12.0 * (1.0 - run)
		var back := clampf(shy + 0.55 * run + 0.35 * wag, 0.0, 1.0)
		_bend("ear_" + q, "head", Basis(Vector3.UP, s * (0.30 * back + flick * 0.35)) * _nod(-0.75 * back - 0.10 * flick) * Basis(Vector3.BACK, -s * 0.22 * back))
	# The tail: hangs when he stands, level when he runs, along the ground when he sits
	var beat_ := _t * lerpf(9.0, 13.5, wag)
	up = "pelvis"
	for i in 4:
		var n := "tail_%d" % (i + 1)
		var a: float = -[0.42, 0.10, 0.05, 0.10][i] * rest * (1.0 - down) * (1.0 - wag) + [0.22, 0.10, 0.10, 0.05][i] * trot + [0.45, 0.22, 0.10, 0.0][i] * run + [0.34, 0.12, 0.14, 0.12][i] * wag * (1.0 - down)
		a += 0.09 * run * sin(on - i * 0.8) - 0.30 * shy * float(i == 0) * (1.0 - down) + down * [0.98, 0.42, -0.16, -0.20][i]
		_bend(n, up, Basis(Vector3.UP, sin(beat_ - i * 0.75) * wag * [0.42, 0.34, 0.30, 0.24][i] * lerpf(1.0, 0.75, down) + sway * 0.8 + 0.10 * sin(_t * 0.8 - i * 0.6) * rest * (1.0 - wag)) * _nod(a))
		up = n


## Sitting, the hind feet lie flat to the hock and the knees point forward beside him.
func _crouch(l: Dictionary, angles: Array, to: Vector2) -> void:
	var k := smoothstep(0.10, 0.95, sit)
	if l.fore or k <= 0.0:
		return
	var long: Array = l.long
	var foot: float = lerpf(angles[2], 1.50, k)
	var hock: Vector2 = to - Vector2(cos(foot), sin(foot)) * float(long[2])
	var r := clampf(hock.length(), absf(long[0] - long[1]) + 0.01, long[0] + long[1] - 0.001)
	var bend := acos(clampf((long[0] * long[0] + r * r - long[1] * long[1]) / (2.0 * long[0] * r), -1.0, 1.0))
	angles[0] = atan2(hock.y, hock.x) + bend
	var knee: Vector2 = Vector2(cos(angles[0]), sin(angles[0])) * float(long[0])
	angles[1] = atan2(hock.y - knee.y, hock.x - knee.x)
	angles[2] = foot
