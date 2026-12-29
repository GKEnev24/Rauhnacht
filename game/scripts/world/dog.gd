class_name Dog
extends Beast
## Packan, who sat by a child's grave. Whoever shares his meat with him has him for company from then on: he walks at heel, leads to
## what lies unfound beside the way, and growls before anybody else has noticed anything. He does not fight, and nobody harms him.

## The plague field on the road to Wolfsgrund, where Ursula lies: her place among the steads.
const GRAVE := 15
const KEY := "dog"
## Metres: how far his nose reaches, how far ahead he runs, how far from a fight he stays.
const NOSE := 75.0
const LEASH := 20.0
const AWAY := 15.0
const WONDER := [["matthias", "You are waiting for somebody who is not coming back. I know how that is."], ["matthias", "He is nothing but ribs. Meat would do more for him than words."]]

var story: Director
var body: Paws
var ways: Waysides
var _heading := Vector3.INF
var _goal_key := ""
## What he has led to in vain, or was called away from: key -> when he may think of it again.
var _tired := {}
var _look := 0.0
var _sat := 0.0
var _wag := 0.0
var _said := 0
var _warned := 0.0
var _still := 0.0
var _out := false


static func create(s: Director, p: Player, v: Valley, w: Waysides) -> Dog:
	var d := Dog.new()
	d.kind = "dog"
	d.data = KINDS.dog
	# He finds his own way and does not shy from walls as grazing animals do
	d.state = "heel"
	d.hp = d.data.hp
	d.story = s
	d.player = p
	d.valley = v
	d.ways = w
	d.visible = false
	return d


func _ready() -> void:
	super()
	story.spot(self, "Pat the dog", _pat, 1.9, func() -> bool: return ours() and visible and _speed < 0.4 and Mare.may(player))
	story.spot(self, "Share your meat with the dog", _share, 2.6, func() -> bool: return not ours() and visible and _meat() != "" and Mare.may(player))
	story.spot(self, "Look at the dog", _wonder, 2.6, func() -> bool: return not ours() and visible and _meat() == "" and Mare.may(player))


func _embody() -> void:
	body = Paws.bred(footing, coat())
	body.top_level = true
	add_child(body)
	body.trod.connect(func(at: Vector3, force: float) -> void:
		valley.terrain.press(at, 0.062, 0.60, _dir, 1.25)
		if force > 0.8 and _speed > 4.0:
			Fx.kick(get_parent(), at, _dir))


## How high he stands: a dog sinks in less deep than a man, so on snow that nobody has trodden he goes a little above the ground beneath it.
func footing(x: float, z: float) -> float:
	var land := valley.terrain
	var g := land.ground(Vector3(x, 0, z))
	return g.y if land.on_ice(g) else g.y + 0.050 * (1.0 - smoothstep(0.12, 0.5, land.ways(x, z).r))


static func coat() -> int:
	return clampi(int(Game.state.dog_coat), 0, Paws.COATS.size() - 1)


## Another coat, one of Paws.COATS.
func dress(i: int) -> void:
	Game.state.dog_coat = i
	body.dress(i)
	ways.wilds.save()


## His paws leave the prints, each where it comes down.
func _track(_before: float) -> void:
	pass


## The body goes by itself; it only has to know where to and how fast.
func _step(dt: float) -> void:
	var from := global_position
	var was := _dir
	super(dt)
	var yaw := atan2(-global_basis.z.x, -global_basis.z.z)
	if _set or from.distance_to(global_position) > 1.5:
		_set = false
		body.stand()
	body.global_transform = Transform3D(Basis(Vector3.UP, yaw), global_position)
	body.speed = Dog._flat(global_position - from).length() / dt if dt > 0.0 else 0.0
	body.turning = lerpf(body.turning, _flat(was).signed_angle_to(_flat(_dir), Vector3.UP) / maxf(dt, 0.001), 1.0 - exp(-8.0 * dt))
	body.sit = _sat
	body.graze = smoothstep(0.0, 1.0, _graze)
	body.wag = move_toward(body.wag, _wag if _wag > 0.05 else 0.0, dt * 2.5)
	body.shy = move_toward(body.shy, 1.0 if _danger != Vector3.INF and player.fighting() else 0.0, dt * 3.0)
	var near := _flat(player.global_position - global_position).length() < 6.0
	body.heed = _danger if _danger != Vector3.INF and ours() else (player.global_position + Vector3.UP * 1.6 if near else Vector3.INF)
	var eye := get_viewport().get_camera_3d()
	body.thin(eye.global_position.distance_to(global_position) if eye else 0.0)
	body.go(dt)


var _set := true


static func ours() -> bool:
	return Waysides.found(KEY)


static func grave() -> Vector3:
	var s: Array = Waysides.steads()[GRAVE]
	return Vector3(s[8][0], 0, s[8][1])


## Nothing that flies ever hits him.
func met(_a: Vector3, _b: Vector3, _room := 0.0) -> bool:
	return false


## The poorest meat he carries, or "".
func _meat() -> String:
	for id: String in ["hare", "venison"]:
		if Game.state.goods.get(id, 0) > 0:
			return id
	return ""


func _wonder() -> void:
	_faced()
	var line: Array = WONDER[_said % 2]
	story.bark(line[0], line[1])
	_said += 1


func _share() -> void:
	var id := _meat()
	if id == "":
		return
	Game.add_goods(id, -1)
	player.act("kneel_work", 1.8, Vector3.INF, 1.2)
	_bark("whine", -6.0)
	Game.state.finds.append(KEY)
	Game.add_xp(60)
	_wag = 1.0
	ways.wilds.save()
	story.moment("man", self, ["Packan", "The dog goes with you", 6.0, Look.BRASS, "paw", "The name is burnt into his collar. He eats, and looks at the cross, and gets up."])
	story.bark("matthias", "Come on, then. She will not mind. She was not afraid of you.")


func _pat() -> void:
	_faced()
	player.enter("cast")
	player.person.play("pickup", 0.2, 0.8)
	_wag = 1.0
	_still = 2.0
	_bark("whine", -12.0)


func _faced() -> void:
	player.facing = atan2(global_position.x - player.global_position.x, global_position.z - player.global_position.z)


func _bark(what: String, db: float) -> void:
	Sound.play_at(what, self, db, randf_range(0.95, 1.06), 90.0)
	if what != "whine":
		body.bark()


## Sent home, or called from there.
static func at_home() -> bool:
	return Game.flag("dog_home")


func send(home: bool) -> void:
	if home:
		Game.set_flag("dog_home")
	else:
		Game.state.flags.erase("dog_home")
	_heading = Vector3.INF
	# From the door he comes on his own feet
	if home:
		visible = false
		_out = false
	ways.wilds.save()


## May he be about at all?
func _may() -> bool:
	return Game.state.mission >= 1 and story.inside == "" and player.global_position.y > -50.0 and not story.hud.in_cinema() \
			and not (player.small or player.unarmed or player.run_only or player.hushed or story.chasing or story.quiet) and ways.contest == null


## Where he sits when he is not at heel.
func _place() -> Vector3:
	return grave() + Vector3(1.3, 0, 0.9) if not ours() else Valley.HOME + DOOR


## Beside the door of the house, outside.
const DOOR := Vector3(-1.6, 0, -4.6)


func _physics_process(dt: float) -> void:
	_t += dt
	_look -= dt
	_warned -= dt
	_wag = move_toward(_wag, 0.0, dt * 0.25)
	if not _may():
		visible = false
		_out = false
		return
	if not ours() or at_home():
		_wait_there(dt)
		return
	var gap := _flat(player.global_position - global_position).length()
	if not visible or gap > 70.0:
		if not Rooms.sheltered():
			_come_back()
		return
	if Rooms.sheltered():
		_wait_outside(dt)
		return
	_halted = 0.0
	_heel(dt, gap)


## Seconds without getting any nearer to the door.
var _halted := 0.0
var _nearest := INF


## He does not come into people's houses: beside the steps he sits and waits, or as near to them as there is room.
func _wait_outside(dt: float) -> void:
	var h: MeshInstance3D = Rooms.it.within
	var half := Rooms.half(h.get_meta("kind"))
	var door := Valley.door_x(half.x * 2.0)
	var at := h.global_transform * Vector3(door + 1.9, 0.0, half.y + 2.3)
	if not Paths.open(at):
		at = h.global_transform * Vector3(door - 1.9, 0.0, half.y + 2.3)
	var far := _flat(at - global_position).length()
	_heading = Vector3.INF
	if _halted == 0.0 or far < _nearest - 0.1:
		_nearest = far
		_halted = 0.0
	_halted += dt
	var there := far <= 0.5 or _halted > 1.5
	_walk(at, 0.0 if there else clampf(far * 1.8, 1.1, 5.0), dt)
	if there:
		_turn(_flat(h.global_basis.z), dt, 2.0)
	_pose(1.0 if there else 0.0, 0.0, dt)
	_step(dt)


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)


## By the grave, or by the door.
func _wait_there(dt: float) -> void:
	var at := valley.terrain.ground(_place())
	visible = _flat(at - player.global_position).length() < 180.0
	if not visible:
		_out = false
		return
	if not _out:
		_out = true
		global_position = at
		_dir = Vector3(-0.8, 0, -0.55).normalized() if not ours() else Vector3.FORWARD
		global_basis = Basis.looking_at(_dir, Vector3.UP)
		_sat = 1.0
	_speed = 0.0
	var near := _flat(at - player.global_position).length() < 7.0
	if near and ours():
		_wag = maxf(_wag, 0.6)
	_pose(1.0, 0.25 if not ours() and not near else 0.0, dt)
	_step(dt)


## Comes from behind, where nobody was looking.
func _come_back() -> void:
	if _look > 0.0:
		return
	_look = 0.5
	_tries += 1
	var from := Paths.hidden(player.global_position, 7.0, 30.0 + 5.0 * _tries)
	if from == Vector3.INF and _tries > 8:
		# Open ground all round: from behind the camera
		var cam := get_viewport().get_camera_3d()
		from = player.global_position + _flat(cam.global_position - player.global_position).normalized() * 16.0
	if from == Vector3.INF or valley.terrain.ground(from).y < 0.3:
		return
	_tries = 0
	global_position = valley.terrain.ground(from)
	_dir = _flat(player.global_position - global_position).normalized()
	global_basis = Basis.looking_at(_dir, Vector3.UP)
	_heading = Vector3.INF
	_sat = 0.0
	_out = true
	visible = true


var _tries := 0
var _danger := Vector3.INF
var _seen := 0.0


## The nearest who means harm, awake or not.
func _scent(dt: float) -> Vector3:
	_seen -= dt
	if _seen > 0.0:
		return _danger
	_seen = 0.2
	_danger = Vector3.INF
	var best := 48.0
	for f: Node in get_tree().get_nodes_in_group("fighters") + player.quarry.beasts.filter(func(b: Beast) -> bool: return b is Wolf):
		if (f is Foe or f is Wolf) and f.alive():
			var d: float = f.global_position.distance_to(player.global_position)
			if d < best:
				best = d
				_danger = f.global_position
	return _danger


func _heel(dt: float, gap: float) -> void:
	var danger := _scent(dt)
	var pace := Vector2(player.velocity.x, player.velocity.z).length()
	if danger != Vector3.INF:
		_heading = Vector3.INF
		_beware(danger, gap, dt)
		return
	if player.state == "ride" or gap > 32.0:
		_heading = Vector3.INF
	elif _look <= 0.0:
		_look = 1.0
		_sniff()
	if _heading != Vector3.INF:
		_lead(gap, dt)
		return
	# At heel: a little behind him and to his left; when he stands, near him and out of his way
	var to := player.global_position - player.forward() * 0.9 + player.forward().cross(Vector3.UP) * -1.35 if pace > 0.6 else player.global_position
	var far := _flat(to - global_position).length()
	var want := 0.0
	_still -= dt
	if _still <= 0.0:
		if pace > 0.6:
			want = clampf(pace + (far - 0.4) * 1.6, 0.0, 15.0 if player.state == "ride" else 9.5) if far > 0.35 else pace * 0.8
		elif far > 2.4:
			want = clampf((far - 1.6) * 1.8, 1.1, 8.0)
	_walk(to, want, dt)
	# Nobody walks through him
	if gap < 0.75 and pace > 0.3:
		var off := _flat(global_position - player.global_position)
		var aside := off.normalized() if off.length() > 0.05 else player.forward().cross(Vector3.UP)
		if Paths.open(global_position + aside * 0.4):
			global_position += aside * (0.75 - gap) * minf(dt * 12.0, 1.0)
	_idle = _idle + dt if _speed < 0.1 else 0.0
	if _idle > 0.4 and gap < 4.0:
		var d := _flat(player.global_position - global_position).normalized()
		_turn(d, dt, 2.0)
	# He sits down when it takes longer, and now and then puts his nose to the ground
	_pose(1.0 if _idle > 6.0 else 0.0, 1.0 if _idle < 5.0 and _idle > 2.2 and fposmod(_t, 9.0) < 4.0 else 0.0, dt)
	_step(dt)


var _idle := 0.0


func _turn(to: Vector3, dt: float, k: float) -> void:
	if to.length() > 0.5:
		_dir = _dir.slerp(to, 1.0 - exp(-k * dt)).normalized() if _dir.dot(to) > -0.95 else _dir.rotated(Vector3.UP, dt * k)


func _walk(to: Vector3, want: float, dt: float) -> void:
	if want > 0.05:
		var way := _flat(Paths.toward(global_position, to) - global_position)
		if way.length() < 0.3:
			way = _flat(to - global_position)
		if way.length() > 0.15:
			_turn(way.normalized(), dt, 7.0)
			# He slows down for a sharp turn
			want *= clampf(0.35 + _dir.dot(way.normalized()), 0.25, 1.0)
	_speed = move_toward(_speed, want, (13.0 if want > _speed else 16.0) * dt)


## sit: 1 sits. down: 1 nose to the ground.
func _pose(sit: float, down: float, dt: float) -> void:
	_sat = move_toward(_sat, sit if _speed < 0.2 else 0.0, dt * (1.4 if sit > 0.5 else 3.5))
	_graze = move_toward(_graze, down, dt * 2.2)


## Keeps out of it, but says what he thinks.
func _beware(danger: Vector3, gap: float, dt: float) -> void:
	var fighting := player.fighting()
	if _warned <= 0.0:
		_warned = 14.0 if fighting else 24.0
		_bark("bark" if fighting else "snarl", -4.0 if fighting else -5.0)
		if not fighting and not Game.flag("dog_warned"):
			Game.set_flag("dog_warned")
			story.hud.gain("The dog has noticed somebody", Look.BONE, "paw")
	var from := _flat(global_position - danger)
	var away := _flat(player.global_position - danger).normalized()
	var to := player.global_position + away * (AWAY if fighting else 1.6)
	var far := _flat(to - global_position).length()
	var want := 0.0
	if fighting and from.length() < AWAY * 0.8 or far > (5.0 if fighting else 2.6):
		want = clampf(far * 1.5, 1.5, 8.5)
	_walk(to, want, dt)
	if _speed < 0.2:
		_turn(-from.normalized(), dt, 5.0)
	_wag = 0.0
	_pose(0.0, 0.22, dt)
	_step(dt)


## Everything near that nobody has found yet: [key, where].
func _unfound() -> Array:
	var p := player.global_position
	var out := []
	var add := func(key: String, x: float, z: float) -> void:
		if Vector2(x - p.x, z - p.z).length() < NOSE and _tired.get(key, 0) < Time.get_ticks_msec():
			out.append([key, Vector3(x, 0, z)])
	for i in Lore.NAMES.size():
		if not i in Game.state.names:
			add.call("name%d" % i, Lore.NAMES[i][2], Lore.NAMES[i][3])
	for i in Lore.CROSSES.size():
		if not Game.flag("cross%d" % i):
			add.call("cross%d" % i, Lore.CROSSES[i][2], Lore.CROSSES[i][3])
	for i in valley.land.camps.size():
		if i in Game.state.camps and not i in Game.state.chests:
			add.call("chest%d" % i, valley.land.camps[i][1] + 4.0, valley.land.camps[i][3] + 3.0)
	for i in Waysides.WAGONS.size():
		if not Waysides.found("wagon%d" % i):
			add.call("wagon%d" % i, Waysides.WAGONS[i][0], Waysides.WAGONS[i][1])
	for i in Waysides.SEAMS.size():
		if not 1000 + i in Game.state.chests:
			add.call("seam%d" % i, Waysides.SEAMS[i][0], Waysides.SEAMS[i][1])
	for i in Waysides.TRAILS.size():
		if not Waysides.found("trail%d" % i) and ways._read.get(i, 0) == 0:
			add.call("trail%d" % i, Waysides.TRAILS[i][1][0][0], Waysides.TRAILS[i][1][0][1])
	# With the drawing in his pocket Matthias finds the place himself; the dog only knows where to scratch
	for i in Sheets.ALL.size():
		var q := Sheets.where(i)
		if Sheets.have(i) and not Sheets.dug(i) and Vector2(q.x - p.x, q.y - p.z).length() < 16.0:
			add.call("dig%d" % i, q.x, q.y)
	for i in Waysides.steads().size():
		var s: Array = Waysides.steads()[i]
		if absf(s[1] - p.x) < NOSE + 20.0 and not Waysides.found("stead%d" % i) and not s[5] in ["farm", "cottage", "wood", "fire"]:
			add.call("stead%d" % i, s[8][0], s[8][1])
	return out


## Leaves whatever he has found, and stays near for a while.
func come() -> void:
	_heading = Vector3.INF
	_look = 25.0


## Has he the scent of something?
func _sniff() -> void:
	var all := _unfound()
	if _heading != Vector3.INF:
		if not all.any(func(q: Array) -> bool: return q[0] == _goal_key):
			_heading = Vector3.INF
			_wag = 1.0
		return
	var best := INF
	for q: Array in all:
		var d := _flat(q[1] - player.global_position).length()
		if d < best and d > 4.0 and Paths.reaches(global_position, valley.terrain.ground(q[1])):
			best = d
			_heading = valley.terrain.ground(q[1])
			_goal_key = q[0]
	if _heading != Vector3.INF:
		_lost = 0.0
		_call = 7.0
		_bark("bark", -3.0)
		_wag = 1.0
		if not Game.flag("dog_leads"):
			Game.set_flag("dog_leads")
			story.hud.gain("The dog has the scent of something", Look.BONE, "paw")


var _lost := 0.0
var _call := 0.0


## Runs ahead, waits, looks round, and calls when nobody comes.
func _lead(gap: float, dt: float) -> void:
	var left := _flat(_heading - global_position).length()
	_lost += dt
	_call -= dt
	if _lost > 45.0:
		# He does not care. Another day
		_tired[_goal_key] = Time.get_ticks_msec() + 300000
		_heading = Vector3.INF
		return
	var want := 0.0
	if left > 2.0 and gap < LEASH:
		want = clampf(left * 1.4, 1.5, 7.0) * clampf((LEASH - gap) / 6.0, 0.3, 1.0)
	_walk(_heading, want, dt)
	if _speed < 0.2 and left > 2.0:
		_turn(_flat(player.global_position - global_position).normalized(), dt, 4.0)
	if _call <= 0.0 and gap > 9.0:
		_call = randf_range(8.0, 12.0)
		_bark("bark", -4.0)
	_wag = maxf(_wag, 0.7)
	_pose(0.0, 1.0 if left <= 2.0 else (0.55 if _speed > 0.5 and _speed < 3.0 else 0.0), dt)
	_step(dt)
