class_name Player
extends Fighter
## Matthias: movement, camera, the axe, parries, abilities, flasks.

signal broke_enemy(f: Fighter)
signal fell
## A power or a flask was asked for that is not there to give.
signal refused(action: String)
## Asked for an enemy to lock on to when there is none.
signal sought

const WALK := 1.5
const JOG := 4.6
## Slower than this his steps are not heard.
const SOFT := 2.3
const RUN := 6.9
## On an open road with nothing to fear he settles into a longer stride.
const STRIDE := 8.6
## Metres a second gained or lost in a second: a heavy man in a fur coat takes a step or two to get going, and one to stop.
const START := 26.0
const SPURT := 13.0
const STOP := 38.0

var stamina := 100.0
var wrath := 0.0
## Where the last blow came from.
var struck := Vector3.INF
var flasks := 3
var lock: Fighter
var cam := Camera3D.new()
var yaw := PI
var pitch := -0.16
var control := true
var unarmed := false
## The axe hangs on his back. There is no blow and no parry until he has taken it in hand again.
var stowed := false
var _reaching := false
var _slung: Node3D
## Somebody waits for a word from him: the button of the heavy blow and the keys of the powers belong to the answer.
var answering := false
var ember := 0.0
var hour := 0.0
var terrain: Terrain
var mercy := true
## Set by tests: a bot supplies these instead of the devices.
var bot: Dictionary = {}
var immortal := false
var run_only := false
## Walking among the Perchten: no running, no fighting.
var hushed := false
## How long what he does with his hands takes.
var _task := 0.75
## Pulls a load behind him: at a walk, bent forward, one arm back.
var hauls := false:
	set(on):
		hauls = on
		person.haul(on)
## Carries something before him that must not be spilled: at a walk, upright.
var bears := false:
	set(on):
		bears = on
		person.haul(on)
## A child, for as long as the story is hers.
var small := false
var _combo := 0
var _buffer := ""
var _buffer_t := 0.0
var _rest := 0.0
var _parry_t := -1.0
var _riposte := 0.0
var _iframes := 0.0
var _charge := 0.0
var _dir := Vector3.ZERO
var _victim: Fighter
## The finisher he used last, and how far the camera goes round to the side for one.
var _finished := -1
## Tests choose one with this.
var next_finisher := -1
var _swing := 0.0
var _side := 0.0
var _between := 0.0
var _shake := 0.0
## How he really moves over the ground, which follows what is asked of him with some delay.
var _pace := Vector3.ZERO
var _lean := Vector2.ZERO
var _was_facing := 0.0
## Where the camera and the mark sit on whoever is locked on to.
var focus := Vector3.ZERO
var _focus_on: Fighter
var _cam_dist := 3.7
## The camera comes down to him and stays this near while he sits at something; 0 for never mind.
var nearby := 0.0
var _cam_at := Vector3.ZERO
## The shoulder the camera looks over: 1 is the right one. It changes where a post or a wall leaves no room behind that shoulder.
var _over := 1.0
var _over_to := 1.0
## Those who are left out of the picture because they stand between the lens and him.
var _aside: Array[Person] = []
var _drank := false
var _sprint := false
var _flame: Node3D
var _chain: MeshInstance3D
var _stop := 0.0
var _eye := SphereShape3D.new()
var _rest_combo := 0
var _quiet := 0.0
var _danger := false
## How long he has been running undisturbed.
var _stride := 0.0
## A short tap on the key keeps him running until he stops.
var _latched := false
var _run_key := 0.0
## Time as a whole, when a moment is drawn out.
var _drag := 1.0
var _drags := 0
var _slipped := false
var _flung := 0.0
var _flick_wait := 0.0
var _stick_over := false
var _look_to := Vector3.INF
var _look_t := 0.0
var _felled := 0
var _peace := 0.0
## The axe is in the air.
var _thrown := false
## The animals of the valley, which a throw or a bolt can meet.
var mount: Mare
var _drop := 0.0
var quarry: Quarry
var _bow: Node3D
## Seconds until the crossbow is spanned again.
var _span := 0.0


func _ready() -> void:
	team = 0
	setup("matthias")
	collision_layer = 2
	collision_mask = 1 | 4
	refresh()
	hp = max_hp
	stamina = max_stamina()
	cam.fov = 62
	_eye.radius = 0.24
	cam.far = 8000
	cam.near = 0.08
	cam.top_level = true
	add_child(cam)
	cam.make_current()
	_cam_at = global_position + Vector3.UP * 1.5


## The story is played by somebody else for a while. A child carries nothing, strikes nobody, and sees the world from lower down.
func become(who: String) -> void:
	if person.who == who:
		return
	small = who != "matthias"
	ember = 0.0
	_timers(0.0)
	weapon = null
	_bow = null
	trail.tip = null
	person.queue_free()
	for c in get_children():
		if c is CollisionShape3D:
			c.queue_free()
	embody(who)
	unarmed = small
	refresh()
	enter("move")
	person.loop("idle", 0.0)


## Re-reads health, flasks and the axe after an upgrade, a skill or a rest.
func refresh() -> void:
	max_hp = (150.0 if Game.has("r1") else 120.0) + Game.boon("hp")
	hp = minf(hp, max_hp)
	max_posture = 100.0
	if not small:
		person.armor([Game.state.body, Game.state.arms].filter(func(id: String) -> bool: return id != ""))
	if not unarmed:
		arm("" if stowed else in_hand(), 0.2)
	else:
		arm("")
	_sling()


func pace() -> float:
	return _pace.length()


## Hangs the axe on his back, or takes it down again: the hand goes over the shoulder, and he may walk on meanwhile.
func stow(on: bool) -> void:
	if on == stowed or _reaching or unarmed or small or _thrown or state != "move":
		return
	_reaching = true
	person.over_shoulder()
	await get_tree().create_timer(Person.Shoulder.THERE, false).timeout
	_reaching = false
	# A blow or a fall in the meantime has settled the matter
	if not is_inside_tree() or not alive() or state != "move" or unarmed or on == stowed:
		return
	var was := weapon.global_transform if weapon else Transform3D.IDENTITY
	stowed = on
	refresh()
	Sound.play_at("clack", self, -14.0, 0.7)
	if on and is_instance_valid(_slung):
		# It slides out of the hand into its loop
		var axe := _slung.get_child(0) as Node3D
		var home_ := axe.transform
		var from := _slung.global_transform.affine_inverse() * was
		var slide := axe.create_tween()
		slide.tween_method(func(k: float) -> void: axe.transform = from.interpolate_with(home_, k), 0.0, 1.0, 0.2)


func _sling() -> void:
	if is_instance_valid(_slung):
		_slung.queue_free()
	_slung = null
	if not stowed or unarmed or small:
		return
	var grip := person.skeleton.get_node_or_null("Grip_r")
	if grip:
		person.skeleton.remove_child(grip)
		grip.queue_free()
	var k := person.skeleton.motion_scale
	var b := person.skeleton.find_bone("spine_03")
	var rest_ := person.skeleton.get_bone_global_rest(b)
	# Across the back from the right shoulder to the left hip, the head up and the edge outward
	var on_back := Transform3D(Basis(Vector3.RIGHT, -0.17) * Basis(Vector3.BACK, SLUNG_TILT) * Basis(Vector3.UP, SLUNG_TURN), rest_.origin + SLUNG_AT)
	_slung = person.attach(Fighter.blade(in_hand()), "spine_03", rest_.affine_inverse() * on_back.scaled_local(Vector3.ONE * k))


const SLUNG_TILT := 0.62
const SLUNG_TURN := -PI / 2
const SLUNG_AT := Vector3(0.02, 0.0, -0.19)


## What the night leaves on him: snow that gathers and is shaken off, blood that dries. And where he looks.
func _wear(dt: float, pace: float) -> void:
	var open_ := global_position.y > -50.0 and Person.icy and not Rooms.sheltered()
	person.settled = clampf(person.settled + dt * (0.008 * (1.0 if open_ else -4.0) - (0.25 if state in ["roll", "knockdown"] else 0.0) - (0.01 if pace > 6.0 else 0.0)), 0.0, 1.0)
	person.gore = maxf(person.gore - dt * 0.002, 0.0)
	if is_instance_valid(lock):
		person.gaze = lock
		return
	person.gaze = Actor.speaker if is_instance_valid(Actor.speaker) else null
	if person.gaze == null:
		for a: Node3D in get_tree().get_nodes_in_group("actors"):
			if a.visible and flat_to(a) < 4.5:
				person.gaze = a


func rest() -> void:
	person.gore = 0.0
	if Game.has("y4"):
		wrath = maxf(wrath, 50.0)
	hp = max_hp
	stamina = max_stamina()
	flasks = full_flasks()
	mercy = true
	burning = 0.0
	posture = 0.0


## The weapon he carries.
func in_hand() -> String:
	return Rules.AXES[Game.state.axe - 1].mesh if Game.state.weapon == "axe" else Rules.GOODS[Game.state.weapon].mesh


## Eats, drinks or uses one of what he carries.
func consume(id: String) -> bool:
	if small or not Game.use_up(id):
		return false
	var g: Dictionary = Rules.GOODS[id]
	if g.has("fill"):
		flasks = full_flasks()
	wrath = minf(wrath + g.get("wrath", 0.0), 100.0)
	refresh()
	hp = minf(hp + g.get("gives", {}).get("hp", 0.0), max_hp)
	return true


## The pipe, while he goes on walking. A blow or a leap puts it away again.
func smoke(id: String) -> bool:
	if state != "move" or small or fighting() or not Game.smoke(id):
		return false
	person.puff(true)
	refresh()
	Sound.play_at("ignite", self, -16.0, 1.6)
	return true


func full_flasks() -> int:
	return Game.state.flasks + (1 if Game.has("r3") else 0)


func max_stamina() -> float:
	return (125.0 if Game.has("r2") else 100.0) + Game.boon("breath")


func power() -> float:
	return Rules.AXES[Game.state.axe - 1].dmg * (1.4 if ember > 0.0 else 1.0) * Rules.GOODS[Game.state.weapon].get("dmg", 1.0) * (1.0 + Game.boon("dmg"))


func gain_wrath(n: float) -> void:
	wrath = minf(wrath + n * ((1.4 if Game.has("w1") else 1.0) + Game.boon("wrath")), 100.0)


func shake(n: float) -> void:
	if not Game.settings.shake:
		return
	_shake = maxf(_shake, n)
	var pads := Input.get_connected_joypads()
	if Game.gamepad and not pads.is_empty():
		Input.start_joy_vibration(pads[0], clampf(n * 1.2, 0.1, 0.8), clampf(n * n * 1.6, 0.0, 1.0), 0.10 + minf(n, 1.0) * 0.25)


## Freezes the action for a blink when a blow lands.
func hitstop(sec: float) -> void:
	if _stop <= 0.0:
		_stop = sec
		Engine.time_scale = 0.05
		await get_tree().create_timer(sec, true, false, true).timeout
		_stop = 0.0
		Engine.time_scale = _drag


## Draws a moment out, then lets time run on.
func slowly(k: float, sec: float) -> void:
	_drags += 1
	var mine := _drags
	for step: Array in [[k, sec], [lerpf(k, 1.0, 0.35), 0.06], [lerpf(k, 1.0, 0.7), 0.06], [1.0, 0.0]]:
		_drag = step[0]
		if _stop <= 0.0:
			Engine.time_scale = _drag
		if step[1] > 0.0:
			await get_tree().create_timer(step[1], true, false, true).timeout
		if mine != _drags:
			return


## An enemy fell by his hand. The last of several, and every great one, falls slowly.
func felled(great: bool) -> void:
	_felled += 1
	Game.add_coins(roundi((12 if great else maxi(randi_range(-2, 2), 0)) * (1.5 if Game.has("m2") else 1.0) * (1.5 if Nights.on(2) else (2.0 if Nights.on(4) else 1.0))))
	if Game.has("s1") and randf() < 0.2:
		Game.add_ore(1)
	if Game.has("s4") and flasks < full_flasks() and randf() < 0.15:
		flasks += 1
		Game.gained.emit("flask", 1)
	if great:
		slowly(0.25, 0.8)
	elif _felled >= 2 and not _fighting():
		slowly(0.35, 0.4)


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var k: float = 0.0022 * Game.settings.sensitivity * (0.55 if state == "aim" else 1.0)
		yaw -= e.relative.x * k
		pitch = clampf(pitch - e.relative.y * k * (-1.0 if Game.settings.invert_y else 1.0), -1.15, 0.75)
		if e.relative.length() > 4.0:
			_look_t = 0.0
		_flick(e.relative.x)
	if not control:
		return
	for a: String in ["light", "heavy", "dodge", "parry", "heal", "ability_1", "ability_2", "ability_3", "ability_4"]:
		if e.is_action_pressed(a):
			press_key(a)
	if e.is_action_pressed("lock"):
		toggle_lock()
	if e.is_action_pressed("stow"):
		stow(not stowed)


func press_key(a: String) -> void:
	if answering and (a == "heavy" or a.begins_with("ability") and held("heavy")):
		return
	_buffer = a
	_buffer_t = 0.32


func toggle_lock() -> void:
	if lock:
		lock = null
		return
	lock = pick_target(24.0, 1.1)
	if lock == null and not _fighting():
		sought.emit()


## Turns his eyes to a place far off.
func look_toward(p: Vector3) -> void:
	_look_to = p
	_look_t = 0.9


## A quick sideways throw of the mouse goes over to the next enemy on that side.
func _flick(by: float) -> void:
	if not is_instance_valid(lock) or _flick_wait > 0.0:
		return
	_flung += by
	if absf(_flung) > 130.0:
		change_lock(signf(_flung))
		_flung = 0.0
		_flick_wait = 0.35


## To the nearest enemy right (1) or left (-1) of the one he watches.
func change_lock(side: float) -> void:
	if not is_instance_valid(lock):
		return
	var now := lock.global_position - global_position
	var best: Fighter = null
	var score := 1e9
	for o: Node in get_tree().get_nodes_in_group("fighters"):
		var f := o as Fighter
		if f == lock or f.team == team or not f.alive() or not f.visible or flat_to(f) > 24.0:
			continue
		var d := f.global_position - global_position
		var a := -side * angle_difference(atan2(now.x, now.z), atan2(d.x, d.z))
		if a > 0.02 and a < 1.9 and a + d.length() * 0.03 < score:
			score = a + d.length() * 0.03
			best = f
	if best:
		lock = best
		Sound.play("ui_move", -12.0)


func pick_target(reach: float, half_angle: float) -> Fighter:
	var best: Fighter = null
	var score := 1e9
	var look := -cam.global_basis.z
	for o: Node in get_tree().get_nodes_in_group("fighters"):
		var f := o as Fighter
		if f.team == team or not f.alive() or not f.visible:
			continue
		var d := f.global_position - global_position
		var a := absf(angle_difference(atan2(look.x, look.z), atan2(d.x, d.z)))
		if d.length() < reach and a < half_angle:
			var s := d.length() + a * 7.0
			if s < score:
				score = s
				best = f
	return best


func held(a: String) -> bool:
	return bot.get(a, false) if not bot.is_empty() else Input.is_action_pressed(a)


func wish() -> Vector3:
	var v: Vector2 = bot.get("move", Vector2.ZERO) if not bot.is_empty() else Input.get_vector("left", "right", "forward", "back")
	var b := Basis(Vector3.UP, yaw)
	# A drunk man does not walk where he looks
	return (b * Vector3(v.x, 0, v.y)).limit_length(1.0).rotated(Vector3.UP, sin(Time.get_ticks_msec() * 0.0011) * 0.42 * Game.tipsy())


func _physics_process(dt: float) -> void:
	_buffer_t -= dt
	if _buffer_t <= 0.0:
		_buffer = ""
	_iframes = maxf(_iframes - dt, 0.0)
	_riposte = maxf(_riposte - dt, 0.0)
	_rest += dt
	_quiet += dt
	_flung = move_toward(_flung, 0.0, dt * 600.0)
	_flick_wait = maxf(_flick_wait - dt, 0.0)
	_peace = 0.0 if _fighting() else _peace + dt
	if _peace > 4.0:
		_felled = 0
	_run(dt)
	if _rest > 0.35 and state != "roll":
		stamina = minf(stamina + dt * (16.0 if state == "guard" else 55.0) * (1.0 + Game.boon("wind")), max_stamina())
	# Out of danger, wounds close by themselves
	if _quiet > 5.0 and alive() and hp < max_hp:
		if _quiet > 6.0:
			_quiet = 5.0
			_danger = _fighting()
		if not _danger:
			hp = minf(hp + dt * 9.0 * (1.0 + Game.boon("heal")), max_hp)
	_timers(dt)
	if control:
		var gone := Game.digest(dt)
		if gone != "":
			refresh()
			Game.gained.emit("worn off", Rules.GOODS.keys().find(gone))
	if lock and (not is_instance_valid(lock) or not lock.alive() or flat_to(lock) > 30.0):
		lock = pick_target(14.0, 2.2) if is_instance_valid(lock) and not lock.alive() else null
	t += dt if not state in ["attack"] else 0.0
	if mount and (state != "ride" or global_position.y < -50.0):
		_off()
	var want := Vector3.ZERO
	var w := wish() if control else Vector3.ZERO
	match state:
		"move":
			want = _move(w, dt)
			_act(w)
			if state == "move" and can_aim() and held("aim"):
				enter("aim")
		"ride":
			want = mount.carry(w, held("sprint") or _latched, dt)
			if _buffer == "dodge" and mount.leap():
				_buffer = ""
			elif _buffer in ["dodge", "light", "heavy", "parry"]:
				_free()
			elif mount.body and _bumped():
				_swept()
		"attack":
			if t < _hit[0] and _aim():
				turn_to(_aim().global_position, 9.0, dt)
			elif t < _hit[0] and w.length() > 0.3:
				facing = rotate_toward(facing, atan2(w.x, w.z), 6.0 * dt)
			var over := strike_step(dt, _aim())
			if _buffer == "dodge" and t < _hit[0] - 0.06:
				_act(w)
			elif t > _hit[1] + 0.06 and _buffer in ["light", "heavy", "dodge", "parry"] and (_buffer != "light" or t > _hit[1] + move.rec * 0.40):
				_act(w)
			elif over:
				_combo = 0
				_free()
		"charge":
			_charge += dt
			if _aim():
				turn_to(_aim().global_position, 7.0, dt)
			if not held("heavy") or _charge > 1.6:
				_release()
		"roll":
			var k := 1.0 - smoothstep(0.30, 0.72, t)
			want = _dir * 8.6 * k * (1.0 if t > 0.04 else 0.6)
			_pace = want.limit_length(JOG)
			if t > 0.66:
				_free()
			elif t > 0.48 and _buffer != "" or _slipped and t > 0.32 and _buffer == "light":
				_act(w)
		"parry":
			_parry_t -= dt
			if t > 0.40 and _parry_t <= 0.0 and held("parry") and control:
				enter("guard")
			elif t > 0.52:
				_free()
		"guard":
			if _aim():
				turn_to(_aim().global_position, 8.0, dt)
			want = _creep(w, dt)
			if _buffer != "":
				_act(w)
			elif not held("parry") or not control:
				_free()
		"aim":
			facing = rotate_toward(facing, yaw + PI, 12.0 * dt)
			if _span <= 0.0 or person.current != "reload":
				person.loop("shoot_idle", 0.18)
			if _buffer == "light" and _span <= 0.0:
				_buffer = ""
				_shoot()
			elif _buffer == "dodge":
				_act(w)
			elif _buffer in ["light", "heavy"]:
				_buffer = "" # no blow of the axe that was never meant
			if state == "aim" and (not held("aim") or not can_aim()):
				_free()
		"hit":
			if t > 0.36 or t > 0.16 and _buffer == "dodge":
				_free()
		"down":
			if t > 0.6 and person.current != "getup":
				person.play("getup", 0.15, 1.5)
				_iframes = 1.4
			if t > 1.35:
				_free()
		"drink":
			# He goes on walking while he drinks
			_sprint = false
			want = _walk(w, w.length() * WALK * 1.15, dt)
			if t > 0.62 and not _drank:
				_drank = true
				hp = minf(hp + max_hp * 0.55, max_hp)
				Sound.play("heal", -4.0)
				Fx.glow(self, center(), Color(1.0, 0.55, 0.3), 2.0, 0.6, 4.0)
			if t > 1.1:
				_free()
		"cast":
			if t > _task:
				_free()
		"execute":
			if _victim and is_instance_valid(_victim):
				turn_to(_victim.global_position, 14.0, dt)
			if t > _task:
				_free()
	if not state in ["move", "drink", "roll", "guard", "ride"]:
		# What he had in the way of speed runs out, it does not end
		_pace = _pace.move_toward(Vector3.ZERO, STOP * 1.3 * dt)
		if state in ["attack", "parry", "charge", "cast"]:
			want += _pace * 0.7
	_show_bow()
	_span = maxf(_span - dt, 0.0)
	settle(dt, want)
	_hips = lerp_angle(_hips, _sidle, 1.0 - exp(-14.0 * dt))
	_sidle = 0.0
	person.rotation.y = facing + _hips
	if state == "ride":
		person.grounded = false
		person.position.y = lerpf(person.position.y, mount.seat + mount.bob(), 1.0 - exp(-14.0 * dt))
	else:
		_fall(dt)
	_bend(dt)
	_wear(dt, want.length())
	# Never leave the player under the ground
	if terrain and global_position.y > -50.0 and global_position.y < terrain.height(global_position.x, global_position.z) - 2.5:
		global_position = terrain.ground(global_position) + Vector3.UP * 0.3
		velocity = Vector3.ZERO
	footsteps(dt, Vector2(velocity.x, velocity.z).length() if state in ["move", "drink"] else 0.0, terrain)
	_camera(dt)


# ---- The crossbow ----

## Up into the saddle. Any other state than this one takes him down again.
func ride(m: Mare) -> void:
	lock = null
	mount = m
	_pace = Vector3.ZERO
	enter("ride")
	person.loop("sit", 0.25)


## Whether his head is about to run into something: a beam, a gateway, a bough, a trunk.
func _bumped() -> bool:
	if mount.struck > 3.6:
		return true
	if mount._speed < 3.6:
		return false
	var ball := SphereShape3D.new()
	ball.radius = 0.16
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = ball
	q.collision_mask = 1
	q.exclude = [get_rid()]
	q.transform.origin = person.bone_position("head") + Vector3.UP * 0.08 + forward() * (0.22 + mount._speed * get_physics_process_delta_time())
	return not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


## Swept out of the saddle: the horse goes on, he does not. It hurts, but it does not kill.
func _swept() -> void:
	var fast := maxf(mount._speed, mount.struck)
	mount.lose()
	mount = null
	hurt(minf(4.0 + fast * 1.1, maxf(hp - 1.0, 0.0)))
	_quiet = 0.0
	enter("down")
	t = -0.55
	_iframes = 1.6
	person.player.speed_scale = 1.0
	person.play("knockdown", 0.06)
	push = -forward() * (2.0 + fast * 0.25)
	_drop = 0.0
	Sound.play_at("hit_flesh", self, 0.0, 0.8)
	shake(0.55)
	hitstop(0.06)


## Out of the saddle and down on his back, not set on his feet at once.
func _fall(dt: float) -> void:
	if person.position.y > 0.0:
		_drop += 9.8 * dt
		person.position.y = maxf(person.position.y - _drop * dt, 0.0)
		if person.position.y == 0.0:
			Sound.play_at("roll", self, 2.0, 0.75)
			shake(0.3)
			Fx.snow(self, global_position + Vector3.UP * 0.1, 26, 1.1)


func _off() -> void:
	if state == "ride":
		_free()
		mount.visible = false
	person.position.y = 0.0
	mount.leave()
	mount = null


func can_aim() -> bool:
	return control and not (unarmed or small or hushed or run_only or _thrown) and Game.owns("crossbow")


## In his hands only while he aims.
func _show_bow() -> void:
	var on := state == "aim"
	if on and _bow == null:
		_bow = Mats.weapon("crossbow")
		person.hold(_bow, "r", 0.2, person.skeleton.motion_scale)
	if _bow:
		_bow.visible = on
		if on:
			level(_bow, forward() * cos(pitch) + Vector3.UP * sin(pitch))
		if weapon and not _thrown:
			weapon.visible = not on


## How far the crossbow is from being ready, 0 to 1.
func spanning() -> float:
	return _span / _span_time()


func _span_time() -> float:
	return 1.15 if Game.has("h4") else 2.3


func _shoot() -> void:
	if Game.count("bolt") < 1:
		Sound.play("deny", -8.0)
		return
	Game.state.goods["bolt"] = Game.count("bolt") - 1
	_span = _span_time()
	Sound.play_at("bow", self, 0.0, randf_range(0.95, 1.05))
	person.play("reload", 0.25, 1.667 / _span)
	shake(0.12)
	var space := get_world_3d().direct_space_state
	var eye := cam.global_position
	var look := -cam.global_basis.z
	var aimed := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, eye + look * 90.0, 1))
	var from := global_position + Vector3.UP * 1.42 + forward() * 0.6
	var to: Vector3 = aimed.position if not aimed.is_empty() else eye + look * 90.0
	for f: Fighter in _around(60.0):
		var near := Geometry3D.get_closest_point_to_segment(f.heart(), eye, eye + look * 90.0)
		if near.distance_to(f.heart()) < 0.5:
			to = near
	if quarry:
		to = quarry.sighted(eye, to)
	_bolt(from, (to - from).normalized() * 48.0)


## A bolt sticks in something that does not bleed.
signal stuck(at: Vector3, what: Object)


## One bolt, from the bow to whatever it meets.
func _bolt(at: Vector3, v: Vector3) -> void:
	var b := Mats.weapon("bolt")
	get_parent().add_child(b)
	var space := get_world_3d().direct_space_state
	var dmg: float = Rules.GOODS["crossbow"].dmg * (1.5 if Game.has("h5") else 1.0)
	var flown := 0.0
	while is_inside_tree() and flown < 2.0:
		var dt := get_physics_process_delta_time()
		flown += dt
		v.y -= 2.2 * dt
		var next := at + v * dt
		b.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, v.normalized())), at)
		if quarry:
			var hit := quarry.struck(at, next, dmg)
			if hit:
				hit.bolts += 1
				Sound.play_at("hit_flesh", hit, -2.0, 1.2)
				b.queue_free()
				return
		for f: Fighter in _around(60.0):
			if Geometry3D.get_closest_point_to_segment(f.heart(), at, next).distance_to(f.heart()) < 0.38 + f.radius * 0.5:
				(f as Foe).take(self, dmg * 0.6, 10.0, {"hurl": true})
				b.queue_free()
				return
		var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(at, next, 1))
		if not wall.is_empty():
			b.global_position = wall.position - v.normalized() * 0.22
			stuck.emit(wall.position, wall.collider)
			Sound.play_at("hit_stone", b, -12.0, 1.6)
			get_tree().create_timer(25.0, false).timeout.connect(b.queue_free)
			return
		at = next
		await get_tree().physics_frame
	if is_instance_valid(b):
		b.queue_free()


## Small steps behind the axe.
func _creep(w: Vector3, dt: float) -> Vector3:
	_pace = _pace.move_toward(w * 1.9, START * dt)
	if _pace.length() < 0.25:
		person.loop("guard", 0.12)
	else:
		person.go("guard_walk", _pace.length(), 0.2)
	return _pace


func enter(s: String) -> void:
	super.enter(s)
	if s != "move":
		person.puff(false)
	_task = 0.75


## Something done with his hands: he turns to it, and the movement gets the time it needs.
func act(what: String, secs: float, toward := Vector3.INF, speed := 1.0) -> void:
	enter("cast")
	_task = secs
	if toward != Vector3.INF and Vector2(toward.x - global_position.x, toward.z - global_position.z).length() > 0.2:
		facing = atan2(toward.x - global_position.x, toward.z - global_position.z)
	person.play(what, 0.3, speed)


## Where the axe lands in "fell": metres to his side, above the ground and ahead of him, and when.
const REACH := Vector3(0.14, 0.51, 0.93)
const LANDS := 0.17


## Blow after blow at something that stands still at "foot", "off" metres nearer to him than its middle.
## Calls "hit" with the number of each blow. False when somebody had other plans for him.
func strokes(foot: Vector3, off: float, n: int, hit: Callable) -> bool:
	var way := ((foot - global_position) * Vector3(1, 0, 1)).normalized()
	var stand := foot - way * (REACH.z + off) - way.cross(Vector3.UP) * REACH.x
	var from := global_position
	control = false
	facing = atan2(way.x, way.z)
	enter("cast")
	if stowed:
		# For work it comes off his back by itself
		stowed = false
		refresh()
	person.loop("fell", 0.3)
	# He begins by drawing back
	person.player.seek(0.40)
	var whole := true
	for i in n:
		var was := 1.0
		var till := Time.get_ticks_msec() + 2500
		while whole and Time.get_ticks_msec() < till:
			await get_tree().physics_frame
			whole = state == "cast" and not fighting()
			t = 0.0
			from = from.lerp(stand, 0.2)
			global_position = Vector3(from.x, global_position.y, from.z)
			var now: float = person.player.current_animation_position
			if was < LANDS and now >= LANDS and now < 0.5:
				break
			was = now
		if not whole:
			break
		hit.call(i)
	if whole:
		await get_tree().create_timer(0.35, false).timeout
	control = true
	if state == "cast":
		enter("move")
	return whole


func _free() -> void:
	enter("move")
	person.player.speed_scale = 1.0


func _aim() -> Fighter:
	return lock if lock else pick_near(5.5)


func pick_near(reach: float) -> Fighter:
	var best: Fighter = null
	var score := 1e9
	var w := wish()
	var f0 := atan2(w.x, w.z) if w.length() > 0.3 else facing
	for o: Node in get_tree().get_nodes_in_group("fighters"):
		var f := o as Fighter
		if f.team == team or not f.alive():
			continue
		var d := f.global_position - global_position
		var a := absf(angle_difference(f0, atan2(d.x, d.z)))
		if d.length() < reach + f.radius and a < 1.5 and d.length() + a * 2.0 < score:
			score = d.length() + a * 2.0
			best = f
	return best


## Held, the key makes him run; tapped, he goes on running until he stops, fights or is tapped again.
func _run(dt: float) -> void:
	if held("sprint"):
		_run_key += dt
	else:
		if _run_key > 0.0:
			_latched = _run_key < 0.25 and not _latched
		_run_key = 0.0
	if not state in ["move", "roll"] or wish().length() < 0.3 or not control:
		_latched = false
	_stride = _stride + dt if _sprint and state == "move" and _peace > 0.0 and not lock and not run_only and _pace.length() > JOG else 0.0


func _move(w: Vector3, dt: float) -> Vector3:
	_sprint = not (hushed or hauls or bears) and (held("sprint") or _latched) and w.length() > 0.5 and state == "move"
	var speed := lerpf(RUN, STRIDE, smoothstep(1.5, 4.0, _stride)) if _sprint else JOG
	if _sprint and _peace > 0.0 and Game.has("y1"):
		speed *= 1.12
	if w.length() < 0.55:
		speed = WALK / 0.55
	if held("sneak") and not _sprint and not hushed and not run_only:
		speed = minf(speed, SOFT)
	if hushed:
		w = w.normalized() * 0.5 if w.length() > 0.1 else w
		speed = 3.4
	if small:
		speed *= 0.72
	if hauls or bears:
		speed = minf(speed, WALK)
	return _walk(w, w.length() * speed * (0.88 if lock and not _sprint else 1.0), dt)


func _fighting() -> bool:
	for o: Node in get_tree().get_nodes_in_group("fighters"):
		if o is Foe and o.team != team and o.alive() and o.awake and flat_to(o) < 26.0:
			return true
	return false


func fighting() -> bool:
	if quarry and quarry.beasts.any(func(b: Beast) -> bool: return b.hunts()):
		return true
	return _fighting()


## Brings the speed he has towards the speed that is wanted, and lets the legs show it.
func _walk(w: Vector3, speed: float, dt: float) -> Vector3:
	var want := w.normalized() * speed if w.length() > 0.05 else Vector3.ZERO
	var rate := STOP
	var free := lock == null or _sprint
	if free and w.length() > 0.1:
		var way := atan2(w.x, w.z)
		# To turn back he stops first. Otherwise he goes where his body points: nobody glides sideways into a turn
		if absf(angle_difference(facing, way)) > 2.0 and _pace.length() > 1.5:
			want = Vector3.ZERO
		else:
			# The faster he goes, the wider he turns
			facing = rotate_toward(facing, way, lerpf(15.0, 8.0, clampf(_pace.length() / RUN, 0.0, 1.0)) * dt)
			_pace = forward() * _pace.length()
			want = forward() * speed * maxf(cos(angle_difference(facing, way)), 0.2)
	if want.length() >= _pace.length():
		rate = SPURT if _pace.length() > JOG - 0.3 and speed > JOG else START
	_pace = _pace.move_toward(want, rate * dt)
	# Walls and slopes take speed away; the legs must not run on against them
	var real := Vector3(velocity.x, 0, velocity.z).length() if is_on_wall() else _pace.length()
	var v := minf(_pace.length(), real + 0.6)
	if v < 0.25:
		person.loop("stance" if (lock or _fighting()) and not unarmed else "idle", 0.15)
		return _pace
	if lock and not _sprint:
		turn_to(lock.global_position, 9.0, dt)
		var local := Basis(Vector3.UP, facing).inverse() * _pace
		# There are four gaits and any number of directions: the hips turn by the rest, so that the feet go where he goes
		var course := atan2(local.x, local.z)
		var side := "f" if absf(course) < 0.9 else ("b" if absf(course) > PI - 0.9 else ("l" if course > 0.0 else "r"))
		_sidle = angle_difference({"f": 0.0, "b": PI, "l": PI / 2, "r": -PI / 2}[side], course)
		person.go(("walk_" if v < 2.6 else "jog_") + side, v, 0.22)
		return _pace
	person.go("walk_f" if v < 2.6 else ("jog_f" if v < 5.6 else "sprint"), v, 0.22)
	return _pace


## The body leans into what it does: forward when it sets off, back when it brakes, inward in a turn.
func _bend(dt: float) -> void:
	var v := Vector3(velocity.x, 0, velocity.z)
	var turn := angle_difference(_was_facing, facing) / maxf(dt, 0.001)
	_was_facing = facing
	var want := Vector2.ZERO
	if state in ["move", "drink"] and is_on_floor():
		var asked := _pace.dot(forward())
		want.x = clampf((asked - _asked) / maxf(dt, 0.001) * 0.010, -0.13, 0.11) + clampf(v.length() - JOG, 0.0, 2.5) * 0.025
		want.y = clampf(-turn * v.length() * 0.006, -0.16, 0.16)
		if hauls:
			want.x += 0.13 * clampf(v.length(), 0.0, 1.0)
		_asked = asked
	_lean = _lean.lerp(want, 1.0 - exp(-7.0 * dt))
	person.rotation.x = _lean.x
	person.rotation.z = _lean.y
	if state == "ride" and mount:
		person.rotation.x += mount.tilt().x
		person.rotation.z += mount.tilt().y


var _asked := 0.0
## By how much the hips are turned away from where he looks, and by how much they should be.
var _hips := 0.0
var _sidle := 0.0


func _spend(n: float) -> bool:
	if stamina <= 0.0:
		return false
	stamina = maxf(stamina - n, 0.0)
	_rest = 0.0
	return true


## Has he the breath for it? Then it is spent.
func _afford(m: Dictionary) -> bool:
	if stamina < m.tire:
		return false
	return _spend(m.tire)


func _act(w: Vector3) -> void:
	if not control or _buffer == "":
		return
	var a := _buffer
	_buffer = ""
	if hushed or small or run_only and a != "dodge":
		return
	if unarmed and a in ["light", "heavy", "parry"] or unarmed and a.begins_with("ability"):
		return
	if stowed and (a in ["light", "heavy", "parry"] or a.begins_with("ability")):
		if _reaching:
			# As soon as he has it
			_buffer = a
			_buffer_t = 0.32
			return
		Sound.play("deny", -8.0)
		get_tree().get_first_node_in_group("director").hud.tip("stow", "Take the axe in hand first", 4.0)
		return
	if _thrown and a in ["light", "heavy", "parry"]:
		# Until it is back in his hand
		_buffer = a
		return
	match a:
		"light":
			if _riposte > 0.0:
				_riposte = 0.0
				_reach_for(Rules.RIPOSTE)
				return
			var v := _at_mercy()
			if v:
				_execute(v)
				return
			if state == "guard":
				if _afford(Rules.SHOVE):
					_reach_for(Rules.SHOVE)
				return
			if state == "roll":
				_combo = 1
				_rest_combo = Time.get_ticks_msec() + 1400
				_reach_for(Rules.CUT)
				return
			if _sprint and state == "move":
				_reach_for(Rules.DASH)
				return
			v = _doomed(1.0)
			if v:
				_execute(v)
				return
			if state == "move" and _rest_combo < Time.get_ticks_msec():
				_combo = 0
			_reach_for(Rules.LIGHTS[_combo])
			_combo = (_combo + 1) % 4
			_rest_combo = Time.get_ticks_msec() + 1400
		"heavy":
			var v := _at_mercy()
			if v:
				_execute(v)
				return
			if _riposte > 0.0 and Game.has("b8"):
				_riposte = 0.0
				_combo = 0
				_reach_for(Rules.ANSWER)
				return
			if state == "guard":
				if _afford(Rules.HURL):
					strike(Rules.HURL)
				return
			if _sprint and state == "move" and _afford(Rules.LEAP):
				_reach_for(Rules.LEAP)
				return
			if state == "attack" and move.has("chain"):
				var m: Dictionary = Rules.WHIRL if move.chain == 4 and Game.has("b7") else Rules.FINISHERS[mini(move.chain, 3) - 1]
				if _afford(m):
					_combo = 0
					_reach_for(m)
					return
			enter("charge")
			_charge = 0.0
			person.play("charge_hold", 0.12)
		"dodge":
			if _spend(20.0 * (0.67 if Game.has("r4") else 1.0)):
				_dir = w.normalized() if w.length() > 0.2 else -forward()
				enter("roll")
				_iframes = 0.52
				_slipped = false
				facing = atan2(_dir.x, _dir.z)
				person.play("roll", 0.06, 2.0)
				Sound.play_at("roll", self, -8.0)
				if global_position.y > -50.0:
					Fx.snow(self, global_position, 12, 0.7)
		"parry":
			if _sprint and state == "move" and Game.has("r7") and _afford(Rules.RAM):
				_reach_for(Rules.RAM)
				return
			enter("parry")
			_parry_t = [0.34, 0.28, 0.24][Game.settings.difficulty] * (1.5 if Game.has("b3") else 1.0) * (1.0 - 0.3 * Game.tipsy())
			person.play("parry", 0.04, 1.0)
			Sound.play_at("swing", self, -12.0, 1.5)
		"heal":
			if flasks > 0 and hp < max_hp:
				flasks -= 1
				_drank = false
				enter("drink")
				person.drink()
			elif flasks <= 0:
				Sound.play("deny", -8.0)
				refused.emit(a)
		_:
			_ability(int(a.right(1)) - 1)


func broken_near() -> Fighter:
	for o: Node in get_tree().get_nodes_in_group("fighters"):
		var f := o as Fighter
		if f.team != team and f.state == "broken" and f.alive() and flat_to(f) < 3.0 + f.radius:
			return f
	return null


## Someone who has not noticed him and has his back to him, within reach.
func unaware_near() -> Fighter:
	if not control or unarmed or stowed or hushed or run_only:
		return null
	for o: Node in get_tree().get_nodes_in_group("fighters"):
		var f := o as Foe
		if f and f.team != team and f.unaware() and flat_to(f) < 2.2 + f.radius and absf(f.global_position.y - global_position.y) < 1.5:
			var d := global_position - f.global_position
			if absf(angle_difference(f.facing, atan2(d.x, d.z))) > 1.6 and absf(angle_difference(facing, atan2(-d.x, -d.z))) < 1.2:
				return f
	return null


func _at_mercy() -> Fighter:
	var v := broken_near()
	return v if v else unaware_near()


func _release() -> void:
	var m := Rules.HEAVY.duplicate()
	var full := _charge > 0.7
	if full:
		m.dmg = 3.6
		m.post = 52
		m.knock = true
		m.full = true
		m.wind = 1.1
	if Game.has("b2"):
		m.reach += 0.7
		m.pierce = true
	_combo = 0
	_reach_for(m)


## Every weapon has its own weight: how soon the blow falls, how long he needs after it, how far it goes.
func strike(m: Dictionary) -> void:
	var w: Dictionary = Rules.GOODS[Game.state.weapon]
	if w.has("mesh"):
		m = m.duplicate()
		m.wind *= w.wind
		m.rec = m.get("rec", 0.4) * w.rec
		if m.reach > 0.0:
			m.reach += w.reach
	super(m)


## Starts a blow and carries it to whoever it is meant for: an axe swung at someone two steps away should arrive.
func _reach_for(m: Dictionary) -> void:
	var f := _aim()
	if f:
		var gap := flat_to(f) - radius - f.radius - 0.75
		m = m.duplicate()
		m.lunge = clampf(gap, 0.15, m.lunge + 2.0)
		turn_to(f.global_position, 5.0, 0.12)
	strike(m)


## The last blow of a fight, and now and then another one that kills, becomes a finisher. It takes nobody who would have lived.
func _doomed(dmg: float) -> Fighter:
	var f := _aim() as Foe
	if f == null or state != "move" or f.boss() or f.spare or f.data.get("yields", false) or f.data.get("armor", false) or f.state in ["down", "spring", "emerge", "evade", "attack"] or flat_to(f) > 2.5 + f.radius or absf(f.global_position.y - global_position.y) > 0.7:
		return null
	if f.hp > power() * dmg:
		return null
	for o: Node in get_tree().get_nodes_in_group("fighters"):
		if o != f and o is Foe and o.team != team and o.alive() and o.awake and flat_to(o) < 26.0:
			return f if randf() < 0.3 else null
	return f


## Which finisher: never the same twice running, nobody is thrown who is too heavy for it, and a sleeper is killed quietly.
func _finisher(foe: Foe) -> Dictionary:
	if foe.unaware():
		return Rules.KILLS[0]
	var fits := range(Rules.KILLS.size()).filter(func(i: int) -> bool: return i != _finished and not (Rules.KILLS[i].has("down") and (foe.boss() or foe.size > 1.15 or foe.data.get("armor", false) or foe.data.get("yields", false) or foe.spare)))
	_finished = fits.pick_random() if next_finisher < 0 else next_finisher
	next_finisher = -1
	return Rules.KILLS[_finished]


func _execute(v: Fighter) -> void:
	_victim = v
	var foe := v as Foe
	var softly := foe.unaware()
	var last := _finisher(foe)
	enter("execute")
	_task = 9.0
	var d := (global_position - v.global_position) * Vector3(1, 0, 1)
	d = d.normalized() if d.length() > 0.1 else -forward()
	create_tween().tween_property(self, "global_position", v.global_position + d * (1.05 + v.radius) + Vector3.UP * 0.05, 0.10)
	facing = atan2(-d.x, -d.z)
	# Seen from the side that is nearer to where the camera is already
	_side = 0.0 if softly else (1.0 if angle_difference(facing + PI, yaw) >= 0.0 else -1.0)
	foe.held_for_execution(self)
	for i in last.moves.size():
		var m: Array = last.moves[i]
		person.play(m[0], 0.10, m[2], m[1])
		await get_tree().create_timer((Person.moves[m[0]].hit[0] - m[1]) / m[2], false).timeout
		if state != "execute" or not is_instance_valid(v) or not v.alive():
			_task = t
			return
		if i < last.moves.size() - 1:
			foe.person.play(m[3], 0.05)
			Sound.play_at("hit_axe" if m[0] in ["thrust", "sweep"] else "hit_flesh", v, 0.0, randf_range(0.9, 1.05))
			if m[0] in ["thrust", "sweep"]:
				Fx.blood(self, v.center(), forward(), 1.0)
			shake(0.25)
			hitstop(0.06)
			if m[3] == "knockdown":
				# He steps after whoever has been thrown on his back
				create_tween().tween_property(self, "global_position", global_position + forward() * 0.45, 0.35)
			await get_tree().create_timer(0.24 if m[3] != "knockdown" else 0.30, false).timeout
			if state != "execute" or not is_instance_valid(v):
				_task = t
				return
	Sound.play_at("execute", v, -6.0 if softly else 2.0)
	Fx.blood(self, v.center() if not last.has("down") else v.global_position + forward() * 0.5 + Vector3.UP * 0.25, forward(), 2.2)
	if last.has("down"):
		Fx.snow(self, v.global_position + forward() * 0.4, 20, 1.0)
	shake(0.2 if softly else 0.5)
	hitstop(0.12)
	gain_wrath(18.0)
	if Game.has("b4"):
		hp = minf(hp + 25.0, max_hp)
	_task = t + 0.83
	_iframes = 1.4
	foe.executed(self, last.has("down"))
	if not softly and is_inside_tree():
		slowly(0.4, 0.22)


func on_swing() -> void:
	super()
	if quarry and not move.has("hurl"):
		quarry.struck(center(), center() + forward() * 1.7, power(), 0.3)
	if move.has("hurl"):
		_hurl(move)
	elif move.has("ring"):
		var at := global_position + forward() * 1.3
		Fx.snow(self, at, 30, 1.4)
		Sound.play_at("slam", self, -2.0, randf_range(1.1, 1.25))
		shake(0.35)
	if move.has("again"):
		_mill(move)
	if move.anim == "sweep" and ember > 0.0 and Game.has("w8"):
		Fx.ring(self, global_position, 5.0, Color(1.8, 0.7, 0.2), 0.5)
		Sound.play_at("ignite", self, -2.0)
		for f: Foe in _around(4.6):
			f.burning = 4.0
	if move.get("full", false):
		shake(0.25)
		if Game.state.axe >= 3:
			_frost_line()
	if move.anim == "light_4" and Game.state.axe >= 5:
		Fx.ring(self, global_position, 3.6, Color(0.4, 0.7, 1.4))
		for f in _around(3.4):
			if not _struck.has(f):
				_struck[f] = true
				land(f)
	if move.anim == "dash_attack" and Game.state.axe >= 4:
		get_tree().create_timer(0.16, false).timeout.connect(func() -> void: _struck.clear())


## Round once more, unless something stopped him.
func _mill(first: Dictionary) -> void:
	await get_tree().create_timer(0.3, false).timeout
	if alive() and state == "attack" and is_same(move, first):
		strike(Rules.WHIRL_END)


## The axe flies straight, stops at the first thing it meets, and comes back to the hand.
func _hurl(m: Dictionary) -> void:
	_thrown = true
	weapon.visible = false
	var a := Fighter.blade(in_hand())
	get_parent().add_child(a)
	var f := lock if lock else pick_target(20.0, 0.5)
	var from := center() + forward() * 0.5 + Vector3.UP * 0.25
	var prey: Beast = quarry.ahead(cam.global_position, -cam.global_basis.z, 24.0) if quarry and not f else null
	var way: Vector3 = (f.heart() - from).normalized() if f else ((prey.heart() - from).normalized() if prey else -cam.global_basis.z)
	if not f and not prey:
		way = Vector3(way.x, clampf(way.y, -0.15, 0.3), way.z).normalized()
	var turn := atan2(way.x, way.z)
	var at := from
	var spin := 0.0
	var gone := 0.0
	var back := false
	var stuck := 0.0
	var met := []
	while is_inside_tree() and is_instance_valid(a):
		var dt := get_physics_process_delta_time()
		spin += dt * (22.0 if stuck <= 0.0 else 0.0)
		stuck -= dt
		if back and stuck <= 0.0:
			var hand := person.bone_position("hand_r")
			at = at.move_toward(hand, 32.0 * dt)
			if at.distance_to(hand) < 0.35:
				break
		elif not back:
			var next := at + way * 27.0 * dt
			var wall := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at, next + way * 0.2, 1))
			gone += 27.0 * dt
			if quarry and quarry.struck(at, next, power() * m.dmg, 0.22):
				back = true
				stuck = 0.08
				Sound.play_at("hit_flesh", self, -4.0)
			at = next
			if not wall.is_empty():
				at = wall.position
				back = true
				stuck = 0.10
				Fx.sparks(self, at)
				Sound.play_at("hit_stone", self, -6.0)
			for o: Fighter in _around(24.0):
				if not back and not o in met and o.heart().distance_to(at) < 0.65 + o.radius:
					met.append(o)
					var on := _second_tree(at, met) if Game.has("b9") and met.size() == 1 else null
					if on:
						way = (on.heart() - at).normalized()
						gone = 8.0
					else:
						back = true
						stuck = 0.08
					if (o as Foe).take(self, power() * m.dmg, m.post, {"heavy": true, "hurl": true}):
						gain_wrath(5.0)
						hitstop(0.05)
						if ember > 0.0:
							o.burning = 2.6
						if Game.has("w7") and o.alive():
							(o as Foe).frozen = 0.7 if (o as Foe).boss() else 1.6
					if on:
						break
			if gone > 19.0:
				back = true
		a.global_transform = Transform3D(Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, spin), at)
		if Engine.get_physics_frames() % 14 == 0:
			Sound.play_at("swing", a, -12.0, 1.4)
		await get_tree().physics_frame
	if is_instance_valid(a):
		a.queue_free()
	_thrown = false
	if is_inside_tree() and weapon:
		weapon.visible = true
		Sound.play_at("block", self, -12.0, 1.5)


## The next one the axe can reach from where it is, with nothing solid between.
func _second_tree(at: Vector3, met: Array) -> Fighter:
	var best: Fighter = null
	for o: Fighter in _around(24.0):
		var far := o.heart().distance_to(at)
		if not o in met and far < (best.heart().distance_to(at) if best else 10.0) \
				and get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at, o.heart(), 1)).is_empty():
			best = o
	return best


func _around(r: float) -> Array:
	return get_tree().get_nodes_in_group("fighters").filter(func(f: Fighter) -> bool: return f.team != team and f.alive() and flat_to(f) < r + f.radius and absf(f.global_position.y - global_position.y) < 3.0 and not walled(f))


func _frost_line() -> void:
	var at := global_position
	var d := forward()
	for i in range(1, 6):
		await get_tree().create_timer(0.06, false).timeout
		var p := at + d * (1.4 + i * 1.35)
		if terrain and p.y > -50.0:
			p = terrain.ground(p)
		Fx.spikes(self, p, 0.55, 4, "ice_clear", 0.6)
		for o: Node in get_tree().get_nodes_in_group("fighters"):
			var f := o as Foe
			if f and f.team != team and f.alive() and not _struck.has(f) and f.global_position.distance_to(p) < 1.6:
				_struck[f] = true
				f.take(self, power() * 1.6, 25.0, {})


func land(f: Fighter) -> void:
	var dmg: float = power() * move.dmg
	var post: float = move.post * (1.0 + 0.15 * (Game.state.axe - 1)) * Rules.GOODS[Game.state.weapon].get("post", 1.0)
	if hp < max_hp / 3.0 and Game.has("r9"):
		dmg *= 1.25
	if move.anim.begins_with("light") and Game.has("b1"):
		dmg *= 1.15
	if move.anim == "light_4" and Game.has("b5"):
		post *= 2.0
	if move.get("heavy", false) and Game.has("b6") and f.hp < f.max_hp * 0.2 and not (f as Foe).data.get("boss", false):
		dmg = 9999.0
	var ok: bool = (f as Foe).take(self, dmg, post, move)
	if ok:
		gain_wrath(3.0 + move.dmg * 1.6)
		if ember > 0.0:
			f.burning = 2.6
		if hour > 0.0 and Game.has("w5"):
			hp = minf(hp + 4.0, max_hp)
		shake(0.10 + move.dmg * 0.07)
		hitstop(0.035 + move.dmg * 0.018)


## An enemy's blow arrives. Returns what became of it.
func take(from: Fighter, dmg: float, m: Dictionary) -> String:
	if state == "ride":
		_free()
	if not alive() or state == "execute" or not control and not run_only:
		return "miss"
	if _iframes > 0.0:
		if state == "roll" and not _slipped:
			# A blow that finds him already gone leaves whoever struck it open
			if from and t < 0.38:
				_slipped = true
				_riposte = 1.1
				if Game.has("w9") and from is Foe:
					(from as Foe).frozen = 0.6 if (from as Foe).boss() else 1.5
					Fx.spikes(self, from.global_position, 0.8, 7, "ice_clear", 0.9)
					Sound.play_at("frost", from, -4.0, 1.3)
				gain_wrath(8.0)
				Sound.play_at("swing_big", self, -2.0, 0.6)
				Fx.glow(self, center(), Color(0.6, 0.8, 1.0), 0.5, 0.35, 3.0)
				slowly(0.35, 0.28)
			else:
				gain_wrath(2.0)
		return "dodged"
	# An animal is no fighter, but it comes from somewhere, too
	var where: Vector3 = from.global_position if from else m.get("at", Vector3.INF)
	if state == "parry" and _parry_t > 0.0 and not m.get("hard", false) and where != Vector3.INF:
		var d := where - global_position
		if absf(angle_difference(facing, atan2(d.x, d.z))) < 1.75:
			facing = atan2(d.x, d.z)
			_riposte = 1.3
			_iframes = 0.35
			stamina = max_stamina()
			gain_wrath(9.0)
			Sound.play_at("parry", self, 3.0, randf_range(0.95, 1.05))
			Fx.sparks(self, center() + forward() * 0.7)
			shake(0.22)
			hitstop(0.09)
			t = 0.30
			if from is Foe:
				(from as Foe).parried(self)
			return "parried"
	dmg *= Rules.hurt() * (1.0 - Game.boon("guard") + Game.boon("open"))
	if state == "guard" and where != Vector3.INF and not m.get("hard", false) and m.get("special", "") != "shot":
		var d := where - global_position
		if absf(angle_difference(facing, atan2(d.x, d.z))) < 1.4:
			_quiet = 0.0
			_rest = 0.0
			stamina -= dmg * (0.75 if Game.has("r8") else 1.5) * (1.0 - Game.boon("brace"))
			struck = where
			Sound.play_at("block", self, 1.0, randf_range(0.85, 1.0))
			Fx.sparks(self, center() + forward() * 0.6)
			push = -forward() * 4.0
			if stamina > 0.0:
				hurt(minf(dmg * 0.12, maxf(hp - 1.0, 0.0)))
				shake(0.2)
				return "blocked"
			# Out of breath: the axe is beaten aside
			stamina = 0.0
			dmg *= 0.5
	if immortal:
		dmg = minf(dmg, maxf(hp - 1.0, 0.0))
	if dmg >= hp and Game.has("r6") and mercy:
		mercy = false
		dmg = maxf(hp - 1.0, 0.0)
		_iframes = 1.5
		Sound.play("last_breath", 0.0)
	struck = where
	hurt(dmg)
	_quiet = 0.0
	var away := (global_position - where).normalized() if where != Vector3.INF else -forward()
	Fx.blood(self, center(), away, 0.8)
	Sound.play_at("hit_flesh", self, -2.0, randf_range(0.9, 1.05))
	shake(0.3 + dmg * 0.012)
	push = away * (9.0 if m.get("knock", false) else 4.0)
	_combo = 0
	_riposte = 0.0
	if hp <= 0.0:
		enter("dead")
		lock = null
		person.player.speed_scale = 1.0
		person.play("death_1", 0.1)
		Sound.play("death", 0.0)
		died.emit(self)
	elif m.get("knock", false):
		enter("down")
		person.player.speed_scale = 1.0
		person.play("knockdown", 0.06)
		_iframes = 0.9
	else:
		if state != "drink" or dmg > 14.0:
			enter("hit")
			person.player.speed_scale = 1.0
			person.play(["hit_f", "hit_l", "hit_r"][randi() % 3], 0.05)
			_iframes = [0.8, 0.6, 0.45][Game.settings.difficulty]
	return "hit"


func burn(_amount: float) -> void:
	pass


# ---- Abilities ----

func _ability(i: int) -> void:
	var id: String = Rules.ABILITY_ORDER[i]
	if not id in Game.state.abilities:
		return
	var c := Rules.cost(id)
	if wrath < c:
		Sound.play("deny", -8.0)
		refused.emit("ability_%d" % (i + 1))
		return
	match id:
		"chain":
			var f := lock if lock else pick_target(20.0, 0.8)
			var reach := 19.0 if Game.has("w2") else 13.0
			if f == null or flat_to(f) > reach:
				Sound.play("deny", -8.0)
				return
			wrath -= c
			turn_to(f.global_position, 100.0, 1.0)
			enter("cast")
			person.play("hook", 0.08, 1.2)
			Sound.play_at("chain", self, 0.0)
			_throw_chain(f)
			await get_tree().create_timer(0.22, false).timeout
			if is_instance_valid(f) and f.alive():
				(f as Foe).dragged(self)
				if Game.has("w2"):
					(f as Foe).take(self, power(), 20.0, {})
		"ember":
			wrath -= c
			enter("cast")
			person.play("cast", 0.1, 2.0, 0.5)
			ember = 18.0 if Game.has("w3") else 12.0
			Sound.play_at("ignite", self, 0.0)
			Fx.glow(self, center(), Color(1, 0.5, 0.15), 6.0, 0.8)
		"frost":
			wrath -= c
			enter("cast")
			person.play("slam", 0.08, 2.6, 0.35)
			await get_tree().create_timer(0.26, false).timeout
			var r := 8.5 if Game.has("w4") else 6.0
			Sound.play_at("frost", self, 3.0)
			Fx.ring(self, global_position, r * 1.15, Color(0.5, 0.9, 1.8), 0.5)
			Fx.spikes(self, global_position, r, 34, "ice_clear", 2.0)
			Fx.glow(self, center(), Color(0.4, 0.75, 1), 7.0, 0.7, 14.0)
			shake(0.6)
			for f: Foe in _around(r):
				f.take(self, power() * 2.2, 45.0, {})
				f.frozen = (4.0 if Game.has("w4") else 2.4) * (0.45 if f.data.get("boss", false) else 1.0)
		"hour":
			wrath -= c
			hour = 9.0 if Game.has("w5") else 6.0
			Fighter.tempo = 0.32
			Sound.play("hour", 2.0)
			Fx.ring(self, global_position, 16.0, Color(1.2, 0.2, 0.15), 0.9)


func _throw_chain(f: Fighter) -> void:
	if _chain == null:
		_chain = MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.022
		c.bottom_radius = 0.022
		c.height = 1.0
		_chain.mesh = c
		_chain.top_level = true
		_chain.material_override = Mats.surface("iron")
		add_child(_chain)
	_chain.visible = true
	var k := 0.0
	while k < 0.6 and is_instance_valid(f):
		k += get_physics_process_delta_time()
		var a := person.bone_position("hand_l")
		var b := a.lerp(f.center(), minf(k / 0.18, 1.0))
		var d := b - a
		if d.length() > 0.1:
			_chain.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, d.normalized())).scaled_local(Vector3(1, d.length(), 1)), (a + b) / 2.0)
		await get_tree().physics_frame
	_chain.visible = false


func _timers(dt: float) -> void:
	if ember > 0.0:
		ember -= dt
		if _flame == null and weapon:
			_flame = Fire.make(weapon, Vector3(0, 0.16, 0), 0.34, 2.2, 6.0)
			trail.color = Color(1.0, 0.45, 0.12)
	elif _flame:
		_flame.queue_free()
		_flame = null
		trail.color = Color(0.55, 0.62, 0.75)
	if hour > 0.0:
		hour -= dt
		if hour <= 0.0:
			Fighter.tempo = 1.0


func _exit_tree() -> void:
	Fighter.tempo = 1.0
	Engine.time_scale = 1.0


# ---- Camera ----

## How far the lens can travel from a to b before it touches something solid.
func _sweep(a: Vector3, b: Vector3) -> Vector3:
	var ball := PhysicsShapeQueryParameters3D.new()
	ball.shape = _eye
	ball.collision_mask = 1
	ball.transform.origin = a
	ball.motion = b - a
	return a.lerp(b, get_world_3d().direct_space_state.cast_motion(ball)[0])


## Someone big who walks beside him must not fill the picture: they keep their shadow and are not drawn while they stand in it.
func _clear_view(lens: Vector3, head: Vector3) -> void:
	var near := lens + (head - lens).limit_length(maxf(lens.distance_to(head) - 1.0, 0.0))
	var now: Array[Person] = []
	for a: Actor in get_tree().get_nodes_in_group("actors"):
		if cam.current and a.visible and a.global_position.distance_squared_to(lens) < 36.0:
			var at := Vector3(a.global_position.x, lens.y, a.global_position.z)
			var on := Geometry3D.get_closest_point_to_segment(at, lens, Vector3(near.x, lens.y, near.z))
			if on.distance_to(at) < (0.75 if a.person in _aside else 0.6) * a.person.skeleton.motion_scale:
				now.append(a.person)
	for p in now:
		if p not in _aside:
			p.unseen(true)
	for p: Variant in _aside:
		if is_instance_valid(p) and p not in now:
			p.unseen(false)
	_aside = now


func _camera(dt: float) -> void:
	var stick := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	# Small movements of the stick aim finely, large ones turn quickly
	stick *= stick.length()
	if stick.length() > 0.02 and control:
		yaw -= stick.x * 3.4 * dt * Game.settings.sensitivity
		pitch = clampf(pitch - stick.y * 2.3 * dt * (-1.0 if Game.settings.invert_y else 1.0), -1.15, 0.75)
		_look_t = 0.0
	if lock and absf(stick.x) > 0.55 and not _stick_over:
		change_lock(signf(stick.x))
	_stick_over = absf(stick.x) > (0.2 if _stick_over else 0.55)
	if _look_t > 0.0 and not lock:
		_look_t -= dt
		var d := _look_to - global_position
		yaw = lerp_angle(yaw, atan2(-d.x, -d.z), 1.0 - exp(-7.0 * dt))
		pitch = lerpf(pitch, -0.10, 1.0 - exp(-5.0 * dt))
	var close := 0.0
	if lock:
		focus = lock.heart() if _focus_on != lock else focus.lerp(lock.heart(), 1.0 - exp(-20.0 * dt))
		var d := focus - (global_position + Vector3.UP * 1.6)
		yaw = lerp_angle(yaw, atan2(-d.x, -d.z), 1.0 - exp(-7.0 * dt))
		pitch = lerpf(pitch, clampf(atan2(d.y, Vector2(d.x, d.z).length()) - 0.17, -0.6, 0.35), 1.0 - exp(-5.0 * dt))
		close = lock.size - 1.0
	_focus_on = lock
	# Head, lagging pivot, shoulder, lens: each step is swept, so the lens can never end up behind a wall
	var head := global_position + Vector3.UP * (1.10 if small or nearby > 0.0 else (mount.high if state == "ride" and mount else 1.52))
	# A finisher is looked at in the middle between the two
	_between = move_toward(_between, 1.0 if state == "execute" and _side != 0.0 else 0.0, dt * 4.0)
	head += forward() * 0.75 * _between + Vector3.DOWN * 0.25 * _between
	_cam_at = _sweep(head, _cam_at.lerp(head, 1.0 - exp(-15.0 * dt)))
	var aside := state == "execute" and _side != 0.0
	_swing = lerpf(_swing, angle_difference(yaw, facing + PI + _side * 1.15) if aside else 0.0, 1.0 - exp(-(6.0 if aside else 3.5) * dt))
	var b := Basis(Vector3.UP, yaw + _swing) * Basis(Vector3.RIGHT, pitch)
	var want := (2.5 if small else (3.9 if _fighting() else 3.3)) + close * 5.0
	if state == "execute":
		want = 3.3
	elif state == "aim":
		want = 1.5
	elif state == "ride":
		want = 5.2 + 0.9 * mount.rush()
	if nearby > 0.0:
		want = nearby
	var wide := 0.72 if lock else 0.5
	_over = move_toward(_over, _over_to, dt * 5.0)
	var shoulder := _sweep(_cam_at, _cam_at + b.x * wide * _over)
	var room := shoulder.distance_to(_sweep(shoulder, shoulder + b.z * want))
	if (room < 1.4 or _over_to < 0.0) and is_equal_approx(_over, _over_to):
		var other := _sweep(_cam_at, _cam_at - b.x * wide * _over)
		var there := other.distance_to(_sweep(other, other + b.z * want))
		# Away from the right shoulder only for much more room, back to it as soon as it is free
		if (there > room + 0.8) if _over > 0.0 else (there > want - 0.2):
			_over_to = -_over
	_cam_dist = minf(lerpf(_cam_dist, want, 1.0 - exp(-4.0 * dt)), room)
	RenderingServer.global_shader_parameter_set("hero_pos", global_position)
	_shake = maxf(_shake - dt * 1.7, 0.0)
	var s := _shake * _shake * 0.55
	var tm := Time.get_ticks_msec() * 0.001
	var sway := Game.tipsy()
	if sway > 0.0:
		b = b * Basis(Vector3.FORWARD, sin(tm * 0.9) * 0.075 * sway) * Basis(Vector3.UP, sin(tm * 0.63 + 1.0) * 0.05 * sway) * Basis(Vector3.RIGHT, sin(tm * 1.27) * 0.025 * sway)
	cam.global_transform = Transform3D(b * Basis(Vector3.FORWARD, sin(tm * 41.0) * s * 0.12), shoulder + b.z * _cam_dist + b.x * sin(tm * 53.0) * s + b.y * cos(tm * 47.0) * s)
	# Pressed against a wall the camera would sit in the head: hide the body instead of showing its inside
	person.visible = _cam_dist > 0.75
	_clear_view(cam.global_position, head)
	cam.fov = lerpf(cam.fov, 50.0 if state == "execute" else 42.0 if state == "aim" else 62.0 + 13.0 * mount.rush() if state == "ride" and mount else (69.0 + 4.0 * smoothstep(1.5, 4.0, _stride) if _sprint else 62.0), 1.0 - exp(-5.0 * dt))
