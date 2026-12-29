class_name Director
extends Node
## The machinery the story is told with: lines, shots, objectives, fights, chases, places to use, interiors.

const NAMES := {"matthias": "Matthias", "theres": "Theres", "florian": "Florian", "afra": "Afra", "ruf": "Corporal Ruf", "balthes": "Balthes", "wendel": "Wendel", "notburga": "Notburga", "leonhard": "Leonhard", "emmeram": "Emmeram", "regina": "Regina", "kilian": "Kilian", "peddler": "Ignaz", "kunz": "Kunz", "rosa": "Rosa", "lorenz": "Lorenz", "gretl": "Gretl", "ambros": "Brother Ambros", "barbara": "Barbara", "dorn": "Captain Dorn", "ilse": "Ilse", "matz": "Matz", "traudl": "Traudl", "urban": "Urban", "zenta": "Zenta", "severin": "Severin", "franzi": "Franzi", "jakob": "Jakob", "liesl": "Liesl", "benedikt": "Father Benedikt", "hanne": "Hanne", "korbinian": "Korbinian", "voss": "Burgomaster Voss", "reiss": "Captain Reiss", "ottilie": "Ottilie", "veit": "Old Veit", "perchta": "Frau Perchta", "krampus": "Krampus", "saint": "Nikolaus", "marta": "Marta", "man_1": "Jakob", "man_2": "Old Anton", "woman_1": "Greta", "beak": "The Long Beak", "walburga": "Walburga", "child_1": "Emil", "child_2": "Anni", "percht": "Masked man", "stranger": "The stranger", "carver": "Sepp the carver", "ruprecht": "Knecht Ruprecht", "jost": "Jost", "agnes": "Agnes", "soldier": "The man you were", "child_3": "Leni", "brine": "The boy in the barrel", "trooper": "Tilly's soldier", "huntsman": "The Huntsman", "anselm": "Brother Anselm", "cellarer": "The Cellarer", "burgher": "Pankraz", "youth": "Wastl", "maid": "Veronika", "granny": "Kreszenz", "caspar": "Caspar Rohm", "vroni": "Red Vroni", "gori": "Lame Gori", "pater": "The False Priest", "schinder": "The Knacker", "wolf": "Sergeant Wolf"}
const VISEME := {"a": "viseme_aa", "e": "viseme_E", "i": "viseme_I", "o": "viseme_O", "u": "viseme_U", "p": "viseme_PP", "f": "viseme_FF", "s": "viseme_SS", "d": "viseme_DD"}
const FACE := {
	"anger": {"browDownLeft": 0.9, "browDownRight": 0.9, "noseSneerLeft": 0.4, "noseSneerRight": 0.4},
	"fear": {"browInnerUp": 0.9, "eyeWideLeft": 0.7, "eyeWideRight": 0.7},
	"grief": {"browInnerUp": 1.0, "mouthFrownLeft": 0.8, "mouthFrownRight": 0.8},
	"warm": {"mouthSmileLeft": 0.5, "mouthSmileRight": 0.5, "browInnerUp": 0.2},
	"": {},
}
const ROOMS := {"mine": Vector3(-1200, -300, 0), "lair": Vector3(0, -300, 0), "nave": Vector3(1200, -300, 0), "burrow": Vector3(-2400, -300, 0), "salt": Vector3(-3600, -300, 0), "crypt": Vector3(2400, -300, 0), "city": Vector3(3600, -300, 0), "hall": Vector3(4800, -300, 0)}
const AIR := {"mine": "cave", "lair": "ice_cave", "nave": "nave", "burrow": "burrow", "salt": "salt", "crypt": "crypt", "city": "city", "hall": "nave"}

var main: Main
var valley: Valley
var air: Atmosphere
var player: Player
var hud: Hud
var cast := {}
var spots: Array = []
var pack: Array = []
var inside := ""
var chasing := false
## Walking in the procession, and the moments in it when nobody may move.
var quiet := false
## Whose name stands under a voice that several share, while one of them speaks.
var called := {}
var still := false
## True while a mission holds the player in a fight or a scene, so the open world keeps quiet.
var busy := false
var fast := false
var cam := Camera3D.new()
var _voice := AudioStreamPlayer.new()
var _index := {}
var _talk := {}
var _drift := Vector3.ZERO
var _held := 0.0
var _aside := 0.0
var _aim_from := Vector3.ZERO
var _move := {}
var _beat := 0
var _prev := ""
var _subject: Person
## Who lifted the face from their knees last, and how high above their feet it comes.
var _bowed: Person
var _bowed_face := 0.0
var _subject_at := Vector3.ZERO
var _subject_high := 0.0
var _barks: Array = []
var _barking := false
## While a boss changes: what is said in that moment, and by whose mouth.
var _turning := false
var _said: Array = []
var _mouth := {}
var moments := Moments.new()
var _ambush: Array = []
var _skip := false
## Scenes the player has sat through since the game was opened or begun: after a death they pass unseen.
static var seen := {}
## Runs through the rest of a scene behind a black picture.
var rush := false
var _skippable := true
var _hold := -1.0
var _whistle := -1.0
var _scene := 0
## How many waves of this step have been started. Game.state.waves counts those that are beaten.
var _fought := 0
var _rooms := {}
var _fence_at := Vector3.INF
var _fence_r := 20.0
var _fence_mesh: MeshInstance3D
var _holes: Array = []
var _spot: Dictionary = {}
var _prey := ""
var _safe := Vector3.ZERO
var _attr := CameraAttributesPractical.new()


func _ready() -> void:
	add_to_group("director")
	moments.story = self
	add_child(moments)
	hud.asked.connect(_calm_down)
	fast = OS.get_cmdline_user_args().has("--fast")
	cam.far = 8000
	cam.near = 0.05
	cam.attributes = _attr
	add_child(cam)
	_voice.bus = "Voice"
	add_child(_voice)
	if FileAccess.file_exists("res://assets/voice/index.json"):
		_index = JSON.parse_string(FileAccess.get_file_as_string("res://assets/voice/index.json"))


func _unhandled_input(e: InputEvent) -> void:
	if hud and hud.in_cinema() and e.is_action_pressed("skip"):
		_skip = true
		_hold = 0.0
	elif player and player.control and not hud.in_cinema():
		if e.is_action_pressed("interact"):
			if player.state == "ride":
				player._free()
			elif not _spot.is_empty():
				use_spot()
			elif Stable.owned() and Mare.may(player):
				_whistle = 0.0


func use_spot() -> void:
	if not _spot.is_empty() and player.alive() and player.state == "move":
		var s := _spot
		_spot = {}
		hud.prompt("", "")
		s.what.call()


## Hurries to the end of the scene.
func _hurry() -> void:
	if not rush:
		rush = true
		_skip = true
		AudioServer.set_bus_mute(AudioServer.get_bus_index("Sfx"), true)
		hud.cover(true)


func _calm_down() -> void:
	if rush:
		rush = false
		AudioServer.set_bus_mute(AudioServer.get_bus_index("Sfx"), false)
		hud.cover(false)


func _exit_tree() -> void:
	Foe.film = false
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Sfx"), false)


func _process(dt: float) -> void:
	# Held down, the key skips the whole scene
	if _hold >= 0.0:
		_hold = _hold + dt if hud.in_cinema() and _skippable and not rush and Input.is_action_pressed("skip") else -1.0
		if _hold > 0.9:
			_hurry()
	if _whistle >= 0.0:
		_whistle = _whistle + dt if Input.is_action_pressed("interact") and Mare.may(player) and inside == "" else -1.0
		if _whistle > 0.5:
			_whistle = -1.0
			Game.set_flag("whistled")
			main.mare.call_to()
	_wait_for_word()
	hud.skipping = clampf((_hold - 0.15) / 0.75, 0.0, 1.0)
	_pass_time(dt)
	_bedtime(dt)
	_lips(dt)
	if cam.current:
		_held += dt
		# A camera held by a hand, not by a stand: it breathes, less the longer the lens
		var hand := 0.011 * cam.fov / 40.0
		# The answers stand at the left: whoever waits for one is seen on the right
		var want := 0.0
		if hud._replies != null and is_instance_valid(_subject):
			var head := cam.global_transform.affine_inverse() * _subject.bone_position("head")
			var half := maxf(-head.z, 0.0) * tan(deg_to_rad(cam.fov / 2.0)) * 1.78
			want = clampf(0.24 * half - head.x, 0.0, 0.5 * half)
		_aside = lerpf(_aside, want, 1.0 - exp(-4.0 * dt))
		cam.h_offset = -_aside + hand * (sin(_held * 0.83) + 0.45 * sin(_held * 1.97 + 1.3))
		cam.v_offset = hand * (0.8 * sin(_held * 0.61 + 0.7) + 0.4 * sin(_held * 2.31))
		if not _move.is_empty():
			_move.t = minf(_move.t + dt / _move.secs, 1.0)
			var k := smoothstep(0.0, 1.0, _move.t)
			cam.global_position = (_move.a as Vector3).lerp(_move.b, k)
			cam.look_at((_move.la as Vector3).lerp(_move.lb, k))
		else:
			cam.global_position += _drift * dt
			# Whoever walks while they speak takes the camera along
			if is_instance_valid(_subject):
				cam.global_position += _subject.global_position - _subject_at
				_subject_at = _subject.global_position
				# Who was stooping over his work when spoken to stands up into the picture
				if not _with.is_empty():
					var up := _subject.bone_position("head").y - _subject.global_position.y - _subject_high
					if absf(up) > 0.10:
						var by := up * minf(dt * 5.0, 1.0)
						_subject_high += by
						cam.global_position.y += by


func weather() -> String:
	return "night"


## An hour lasts a minute and a half by day and half as long by night. Under a roof and in scenes the clock stands still.
func _pass_time(dt: float) -> void:
	if hud.in_cinema() or inside != "" or player == null:
		return
	if Game.state.hour < 0.0:
		Game.state.hour = 16.5
	var h := fposmod(Game.state.hour, 24.0)
	Game.state.hour += dt / (90.0 if h > 6.5 and h < 17.0 else 45.0)
	# In the morning he looks up once, also after a night in a bed
	var day := int(Game.state.hour / 24.0)
	if h > 6.6 and h < 10.0 and day != _looked and Atmosphere.today() in Atmosphere.SAID and Game.state.mission >= 1 and not player.fighting():
		_looked = day
		hud.gain(Atmosphere.SAID[Atmosphere.today()], Look.FROST, "winter")
	# The sky moves on only where it is the one that should be there: storms and scenes with a sky of their own keep theirs.
	# Whoever leaves the valley leaves the sky of its chapter behind
	var now := weather()
	if now != _sky and air.current == _sky:
		air.set_mood(now, 9.0 if (_sky in Atmosphere.BY_HOUR) != (now in Atmosphere.BY_HOUR) else 40.0)
	_sky = now


## The sky that belongs to this hour, at once: the clock has been moved.
func sky_now(secs: float) -> void:
	var now := weather()
	if now != _sky and air.current == _sky:
		air.set_mood(now, secs)
		_sky = now


var _sky := ""
## The day whose weather he has already looked at.
var _looked := -1


## Whether the player is out in the country, where the chapters of Kaltental do not reach.
func abroad() -> bool:
	if player == null or inside != "" or player.global_position.y < -50.0:
		return false
	var p := Vector2(player.global_position.x, player.global_position.z)
	return maxf(absf(p.x), absf(p.y)) > 950.0 and (_afar == Vector2.INF or p.distance_to(_afar) > 700.0)


# ---- Answers ----

## Somebody has spoken to him and waits: {"a": who, "words": what he can say, "till": when they lose patience, "from": when it began}.
var offer := {}
signal _worded(k: int)


## Lets the player answer: the right mouse button held, and then a key. -1 if he walks on or says nothing.
func ask(a: Node3D, words: Array, secs := 11.0) -> int:
	if not offer.is_empty():
		return -1
	offer = {"a": a, "words": words, "till": Time.get_ticks_msec() + secs * 1000.0, "from": Time.get_ticks_msec(), "at": player.global_position}
	player.answering = true
	var k: int = await _worded
	offer = {}
	player.answering = false
	hud.answers([], false)
	return k


## Two people face to face, until part(). Several share a voice: for these words it is this one's. Not before the scene has begun,
## which calls the story's own people home. False while he is speaking with somebody already.
func meet(a: Actor, v: String, name_: String) -> bool:
	if not _with.is_empty() or hud.in_cinema():
		return false
	cine(true, true)
	_with = {"a": a, "v": v, "was": cast.get(v), "back": a.facing}
	cast[v] = a
	called[v] = name_
	face_to("matthias", a.global_position)
	a.look(player.global_position)
	return true


func part() -> void:
	called.erase(_with.v)
	if _with.was == null:
		cast.erase(_with.v)
	else:
		cast[_with.v] = _with.was
	if is_instance_valid(_with.a):
		_with.a.look(_with.a.global_position + Vector3(sin(_with.back), 0, cos(_with.back)))
	_with = {}
	uncine()


var _with := {}


## What he can say to whoever he has met: rows of [key, words, icon], then questions about them, then goodbye. The questions are
## answered here, and as often as he likes; anything else ends it and is returned, "" for goodbye. Nothing hurries him.
func converse(who: String, rows: Array, bye := "Goodbye", n := 0) -> String:
	var asks := About.of(who, _with.v, n)
	while true:
		var list := rows.duplicate()
		for q: Array in asks:
			list.append(["?" + q[0], About.QUESTIONS[q[0]][0], "subtitles", "%s_%s" % [who, q[0]] in Game.state.known])
		list.append(["", bye, "back"])
		_subject = null
		_frame(_with.v)
		var k: int = await hud.reply(called[_with.v], list, rows.size())
		var key: String = list[k][0]
		if not key.begins_with("?"):
			return key
		if not list[k][3]:
			Waysides.know("%s_%s" % [who, key.substr(1)])
		var ask_: Array = About.QUESTIONS[key.substr(1)][1]
		await say(ask_[0], ask_[1])
		var said: Array = asks[k - rows.size()][1]
		await say(said[0], said[1])
	return ""


func _wait_for_word() -> void:
	if offer.is_empty():
		return
	var now := Time.get_ticks_msec()
	var holds := player.held("heavy")
	if holds:
		offer.till = maxf(offer.till, now + 2500.0)
	var a: Variant = offer.a
	var lost: bool = a != null and (not is_instance_valid(a) or player.global_position.distance_to((a as Node3D).global_position) > 7.0) or player.global_position.distance_to(offer.at) > 14.0
	if Game.autoplay >= 0 and now - offer.from > 300.0:
		_worded.emit(mini(Game.autoplay, offer.words.size() - 1))
	elif lost or now > offer.till or hud.in_cinema() or player.fighting() or not player.alive():
		_worded.emit(-1)
	else:
		hud.answers(offer.words, holds)
		for i in offer.words.size():
			var down := Input.is_action_pressed("ability_%d" % (i + 1))
			var was: bool = offer.get(i, down)
			offer[i] = down
			if holds and down and not was:
				Sound.play("piece", -10.0)
				_worded.emit(i)
				return


func _physics_process(dt: float) -> void:
	if player == null:
		return
	Actor.calm = not hud.in_cinema() and alive_foes().is_empty()
	var p := player.global_position
	# Nobody falls out of the world
	if player.is_on_floor():
		_safe = p
	elif p.y < _safe.y - 22.0 and (p.y < -50.0 or p.y < valley.terrain.height(p.x, p.z) - 1.0):
		player.global_position = _safe + Vector3.UP * 0.4
		player.velocity = Vector3.ZERO
	for a: Array in _ambush.duplicate():
		if p.distance_to(a[0]) < a[1] and not hud.in_cinema():
			_ambush.erase(a)
			a[2].call()
	_near_spot(p)
	if _fence_at != Vector3.INF:
		var d := (p - _fence_at) * Vector3(1, 0, 1)
		if d.length() > _fence_r:
			var q := _fence_at + d.normalized() * _fence_r
			player.global_position = Vector3(q.x, p.y, q.z)
		if _fence_mesh:
			_fence_mesh.rotation.y += dt * 0.05
	for h: Dictionary in _holes:
		h.age = minf(h.age + dt * 3.0, 1.0)
		h.life -= dt
		if h.life < 0.6:
			h.r = maxf(h.r - dt * 4.0, 0.0)
		var d := Vector2(p.x - h.at.x, p.z - h.at.z)
		if h.life > 0.6 and h.age >= 1.0 and d.length() < h.r - 0.35 and p.y < 1.0 and player.state != "roll" and player.alive():
			player.take(null, 14.0, {"hard": true})
			var out := Vector3(d.x, 0, d.y).normalized() if d.length() > 0.1 else player.forward()
			player.push = out * 9.0
			Fx.snow(player, p, 30, 1.2)
			Sound.play_at("splash", player, 0.0)
	_holes = _holes.filter(func(h: Dictionary) -> bool: return h.life > 0.0)
	if inside == "" and valley:
		var u := PackedVector4Array()
		u.resize(12)
		for i in mini(_holes.size(), 12):
			u[i] = Vector4(_holes[i].at.x, _holes[i].at.z, _holes[i].r, _holes[i].age)
		(valley.ice.material_override as ShaderMaterial).set_shader_parameter("cracks", u)


## Opens a hole in the lake ice.
func crack(at: Vector3, r := 2.2, life := 13.0) -> void:
	if _holes.size() < 12:
		_holes.append({"at": at, "r": r, "age": 0.0, "life": life})


func _near_spot(p: Vector3) -> void:
	var best := {}
	var near := 1e9
	spots = spots.filter(func(s: Dictionary) -> bool: return typeof(s.at) == TYPE_VECTOR3 or is_instance_valid(s.at))
	if player.control and player.alive() and not hud.in_cinema() and not chasing:
		var fights := player.fighting()
		for s: Dictionary in spots:
			if fights and not s.get("battle", false):
				continue
			var d := p.distance_to(s.at.global_position if s.at is Node3D else s.at)
			# What the story waits for comes before small talk with the same person
			if s.get("story", false):
				d -= 100.0
			if d < s.r - (100.0 if s.get("story", false) else 0.0) and d < near and (not s.has("on") or s.on.call()):
				best = s
				near = d
	# Nothing is offered to a man whose hands are busy
	if player.state == "cast":
		best = {}
	var prey := ""
	if best.is_empty() and player.state != "execute" and player.control:
		prey = "Finish him" if player.broken_near() else ("Strike from behind" if player.unaware_near() else "")
	if best != _spot or prey != _prey:
		_spot = best
		_prey = prey
		if prey != "":
			hud.prompt("light", prey)
		else:
			hud.prompt("interact", best.get("words", ""))


## A place or person that can be used. on decides whether it is available.
func spot(at: Variant, words: String, what: Callable, r := 2.4, on := Callable()) -> Dictionary:
	var s := {"at": at, "words": words, "what": what, "r": r}
	if on.is_valid():
		s["on"] = on
	spots.append(s)
	return s


## Waits until the player uses something. The words are also the objective, so that the screen never shows an old one.
func use(at: Variant, words: String, r := 2.4) -> void:
	if _past():
		return
	var done := [false]
	var s := spot(at, words, func() -> void: done[0] = true, r)
	s.story = true
	objective(words, at.global_position if at is Node3D else at)
	while not done[0]:
		if at is Node3D and is_instance_valid(at):
			hud.goal = at.global_position
		await Game.tick()
	spots.erase(s)
	hud.goal = Vector3.INF


# ---- Progress ----

func at(step: int) -> bool:
	return Game.state.step == step


func mark(step: int) -> void:
	_calm_down()
	Game.state.step = step
	Game.state.waves = 0
	_fought = 0
	_scene = 0
	remember()


func remember() -> void:
	# A dead man's progress does not count, even if a friend lands the last blow
	if not player.alive():
		return
	var p := player.global_position
	Game.state.pos = [p.x, p.y, p.z]
	Game.state.inside = inside
	Game.save()
	hud.gain("Saved", Look.FAINT, "done")


# ---- Staging ----

func wait(sec: float) -> void:
	_skip = false
	var left := 0.05 if fast else sec
	while left > 0.0 and not rush and not (_skip and _skippable and hud.in_cinema()):
		await get_tree().process_frame
		if not get_tree().paused:
			left -= get_process_delta_time()
	if rush:
		await get_tree().process_frame


## True if a later fight of this step is already won: then nobody has to walk there or open the door again.
func _past() -> bool:
	return _fought < int(Game.state.waves)


func g(x: float, z: float) -> Vector3:
	return valley.terrain.ground(Vector3(x, 0, z))


## Where the chapters that leave Kaltental are played, from tools/make_steads.py: what was written for "from" happens at "to".
static var _stages := {}
var _off := Vector2.ZERO
var _afar := Vector2.INF
var _way: Array = []


static func stages() -> Dictionary:
	if _stages.is_empty():
		_stages = JSON.parse_string(FileAccess.get_file_as_string("res://assets/land/stages.json"))
	return _stages


## From here on out() speaks of that place. Whoever comes back to one of the steps that are played there, stands there.
func afar(name: String, first := 99, last := 99) -> void:
	var s: Dictionary = stages()[name]
	_off = Vector2(s.to[0] - s.from[0], s.to[1] - s.from[1])
	_afar = Vector2(s.to[0], s.to[1])
	_way = s.way
	if Game.state.step >= first and Game.state.step <= last and inside == "" and player.global_position.y > -50.0 and Vector2(player.global_position.x - s.to[0], player.global_position.z - s.to[1]).length() > 260.0:
		stage(g(s.to[0] + 9.0, s.to[1] + 9.0), PI * 1.25)


## A spot of the scene, given where it lay when it was written.
func out(x: float, z: float) -> Vector3:
	return g(x + _off.x, z + _off.y)


## On the road there: 0 is half way, 1 to 3 are 900, 380 and 120 metres before the end.
func on_way(i: int) -> Vector3:
	return g(_way[i][0], _way[i][1])


## Foes who wait beside the road there.
func lurk(i: int, kinds: Array, who := "", words := "") -> void:
	var here := on_way(i)
	ambush(here, 34.0, func() -> void:
		if who != "":
			bark(who, words)
		var ahead := on_way(mini(i + 1, 3)) - here if i < 3 else here - on_way(2)
		for q: Array in around(here + ahead.normalized() * 15.0, kinds, 3.5):
			foe(q[0], q[1]))


## A point on the floor of an interior, given where it lies in that room.
func in_room(room: String, x: float, z: float, y := 3.0) -> Vector3:
	var from: Vector3 = ROOMS[room] + Vector3(x, y, z)
	var hit := main.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 30.0, 1))
	return hit.position if not hit.is_empty() else from


func actor(who: String, at_: Vector3, face := 0.0, anim := "idle", model := "") -> Actor:
	if cast.has(who) and is_instance_valid(cast[who]) and cast[who] is Actor:
		var a: Actor = cast[who]
		a.rounds = []
		a._leaving = false
		a.visible = true
		a.watch = null
		if _in_play() and a.flat_to_point(at_) > 0.8 and (Paths.seen(at_) or Paths.seen(a.global_position)) and a.global_position.distance_to(at_) < 60.0 and Paths.reaches(a.global_position, at_):
			a.settle_at(at_, face, anim, 1.6 if a.global_position.distance_to(at_) < 12.0 else 3.4)
			return a
		a.put(at_, face, anim)
		return a
	# Nobody pops into the world before the player's eyes: they come walking from where he cannot see
	if _in_play() and Paths.seen(at_):
		var lies := lies_in_snow(anim)
		var from := Paths.hidden(at_, 0.0 if lies else 5.0, 30.0)
		if from == Vector3.INF and not lies:
			from = Paths.hidden(player.global_position, 10.0, 34.0)
		if from != Vector3.INF and lies:
			at_ = from
		elif from != Vector3.INF:
			var a := Actor.make(main, who, from, atan2(at_.x - from.x, at_.z - from.z), "idle", model)
			cast[who] = a
			a.fresh = 0.5
			var far := from.distance_to(at_)
			a.settle_at(at_, face, anim, 1.7 if far < 12.0 else (2.4 if who in ["benedikt", "veit"] else (3.4 if far < 34.0 else 5.0)))
			return a
	cast[who] = Actor.make(main, who, at_, face, anim, model)
	if _in_play() and lies_in_snow(anim) and Paths.seen(at_):
		(cast[who] as Actor).dig_out()
	return cast[who]


## Poses of someone who is down and cannot come walking.
static func lies_in_snow(anim: String) -> bool:
	return anim in ["broken", "knockdown"]


## The player is free to look about: neither a scene nor a black screen hides what changes.
func _in_play() -> bool:
	return not hud.in_cinema() and not hud.dark()


func here(who: String) -> bool:
	return cast.has(who) and is_instance_valid(cast[who])


## Someone's part is over. In a scene they are simply cut; in play they walk or run off, and are gone once out of sight.
func dismiss(who: String, now := false) -> void:
	if not cast.has(who):
		return
	var a: Variant = cast[who]
	cast.erase(who)
	if not is_instance_valid(a):
		return
	if not now and a is Actor and a.visible and not a.person.current.begins_with("death") and not hud.in_cinema() and not hud.dark():
		a.set_physics_process(true)
		a.leave()
	else:
		a.queue_free()


func stage(at_: Vector3, face := 0.0) -> void:
	player.global_position = at_ + Vector3.UP * 0.05
	_safe = at_
	player.velocity = Vector3.ZERO
	player.push = Vector3.ZERO
	player.facing = face
	player.yaw = face + PI
	player.pitch = -0.12
	player._cam_at = at_ + Vector3.UP * 1.5


func face_to(who: String, p: Vector3) -> void:
	if who == player.person.who:
		var d := p - player.global_position
		player.facing = atan2(d.x, d.z)
	elif cast.has(who):
		cast[who].look(p)


## A chat that anyone can have at any time is not one of the scenes of the step.
## Kaltental goes to bed when it is late; see story.gd.
func _bedtime(_dt: float) -> void:
	pass


## Whoever is in bed gets up: something is about to happen. Kaltental's people are in story.gd.
func rouse() -> void:
	pass


func moment(how: String, at: Variant, words := [], once := "") -> void:
	moments.play(how, at, words, once)


## Called by whoever has just noticed him.
func sighted(f: Foe) -> void:
	moments.sight(f)


func cine(skippable := true, chat := false) -> void:
	moments.stop()
	rouse()
	_skippable = skippable
	if not chat:
		_scene += 1
		if seen.has(_scene_id(_scene)) or OS.get_cmdline_user_args().has("--hurry"):
			_hurry()
	player.control = false
	player.lock = null
	if not hud.in_cinema():
		for a: Node in get_tree().get_nodes_in_group("actors"):
			if a is Actor:
				a.halt()
	player.enter("scene")
	player.ember = 0.0
	player.person.player.speed_scale = 1.0
	player.person.loop("idle", 0.3)
	player.velocity = Vector3.ZERO
	hud.cinema(true, skippable)
	air.film = 1.0
	Person.close = true
	hud.prompt("", "")
	hud.tip("", "")
	_beat = 0
	_prev = ""


func _scene_id(n: int) -> String:
	return "%d.%d.%d" % [Game.state.mission, Game.state.step, n]


func uncine() -> void:
	for n in range(1, _scene + 1):
		seen[_scene_id(n)] = true
	_calm_down()
	air.film = 0.0
	Person.close = false
	hud.cinema(false)
	hud.subtitle("", "")
	_move = {}
	player.cam.make_current()
	player.enter("move")
	player.control = true
	_subject = null
	for a: Node in get_tree().get_nodes_in_group("actors"):
		if a is Actor:
			a.resume()
	_attr.dof_blur_far_enabled = false
	_attr.dof_blur_near_enabled = false


## A long lens is sharp only where it looks: behind the face the country melts, and a shoulder before it too.
func _focus(far: float, on := true) -> void:
	on = on and Game.settings.quality >= 2
	_attr.dof_blur_far_enabled = on
	_attr.dof_blur_far_distance = far * 1.12 + 0.9
	_attr.dof_blur_far_transition = 2.5 + far * 1.4
	_attr.dof_blur_near_enabled = on and far > 1.6
	_attr.dof_blur_near_distance = far * 0.52
	_attr.dof_blur_near_transition = far * 0.25
	_attr.dof_blur_amount = 0.075


## Cuts to a camera; with secs it glides from the first view to the second.
func shot(from: Vector3, look: Vector3, fov := 40.0, secs := 0.0, to := Vector3.INF, look_to := Vector3.INF) -> void:
	cam.make_current()
	_subject = null
	cam.near = 0.05
	cam.fov = fov
	_focus(from.distance_to(look), fov <= 46.0 and from.distance_to(look) < 7.0)
	cam.global_position = from
	cam.look_at(look)
	_drift = Vector3.ZERO
	_move = {} if secs <= 0.0 else {"a": from, "b": from if to == Vector3.INF else to, "la": look, "lb": look if look_to == Vector3.INF else look_to, "secs": 0.05 if fast or rush else secs, "t": 0.0}


func _body(who: String) -> Person:
	if _mouth.has(who) and is_instance_valid(_mouth[who]):
		return _mouth[who]
	if who == player.person.who:
		return player.person
	# The one met on the road speaks with a voice that also lives in the village
	if here("trouble") and (cast.trouble as Actor).person.who == who and not hud.in_cinema():
		return cast.trouble.person
	if cast.has(who) and is_instance_valid(cast[who]) and cast[who].visible:
		return cast[who].person
	return null


func _head(who: String) -> Vector3:
	var b := _body(who)
	return b.bone_position("head") + Vector3.UP * (0.07 * b.skeleton.motion_scale * b.global_basis.get_scale().y + b.sunk()) if b else Vector3.INF


## Films whoever is speaking: over the listener's side, close, with a wider view now and then.
## rise: how far the head is about to come up.
func _frame(who: String, rise := 0.0) -> void:
	var a := _head(who)
	if a == Vector3.INF:
		return
	a.y += rise
	var other := _prev if _prev != "" and _prev != who else (player.person.who if who != player.person.who else "")
	var b := _head(other) if other != "" else Vector3.INF
	var body := _body(who)
	# Somebody still turning round is filmed from where the face will be
	var front := body.global_basis.z.normalized()
	var owner_: Node = player if body == player.person else body.get_parent()
	if owner_ is Actor or owner_ == player:
		front = Vector3(sin(owner_.facing), 0, cos(owner_.facing))
	var both := b != Vector3.INF and b.distance_to(a) <= 14.0
	if not both:
		b = a + front * 1.8
	var d := (b - a) * Vector3(1, 0, 1)
	if d.length() < 0.2:
		d = front
	# A back of a head tells nothing: film from where the face is turned
	if d.normalized().dot(front) < 0.1:
		d = front * 1.8
		b = a + d
		both = false
	var low := 0.0
	if body.current == "broken_say":
		low = 0.12
	elif here(who) and cast[who] is Actor and cast[who].rest == "prowl":
		low = 0.16
	# What somebody holds in the right hand crosses the face, unless it is seen from the left
	var armed := body != player.person and body.skeleton.has_node("Grip_r")
	var side := 1.0 if armed or who < other else -1.0
	var n := d.normalized()
	var perp := Vector3(n.z, 0, -n.x) * side
	var pos: Vector3
	var look: Vector3
	var size := clampf(body.global_basis.get_scale().y * body.skeleton.motion_scale, 0.8, 1.4)
	var mid := (a + b) * 0.5
	# Over the shoulder of whoever listens, with a longer lens
	var past := b + n * 0.90 + perp * 0.48 + Vector3.UP * 0.09
	var wide := mid + perp * (maxf(d.length(), 1.5) * 1.15 + 1.2) + n * 0.5 + Vector3.UP * 0.06
	# Both of them in the picture now and then, but only where nothing stands between
	if both and _beat % 5 == 0 and d.length() < 5.0 and _clear(a, wide) and _clear(b, wide):
		pos = wide
		look = mid + Vector3.DOWN * 0.18
		cam.fov = 38
	elif both and _beat % 5 in [1, 3] and d.length() > 1.1 and d.length() < 4.5 and absf(a.y - b.y) < 0.45 and _clear(b, past) and _clear(a, past) and not _hidden(past, a, who, other):
		pos = past
		look = a + perp * 0.10 + Vector3.DOWN * 0.05
		cam.fov = clampf(74.0 / (d.length() + 0.9), 19.0, 34.0)
	elif here(who) and cast[who] is Actor and cast[who].rest == "knockdown":
		# On their back: film from above
		pos = a + n * 0.45 + perp * 0.55 + Vector3.UP * 1.0
		look = a
		cam.fov = 40
	else:
		pos = a + n.rotated(Vector3.UP, 0.42 * side) * 1.35 * size + Vector3.UP * 0.02
		look = a + perp * -0.10 + Vector3.DOWN * 0.07
		cam.fov = 33
	# From under the brim of his hat
	if who == "reiss":
		low += 0.30
	# Bent over whoever he speaks to: from below, or there is only his hood
	elif who == "ruprecht":
		low += 0.30
	pos.y -= low
	_beat += 1
	# Somebody in the way? Try the other side, then step closer
	if pos != past and _hidden(pos, a, who):
		for t: Vector3 in [a + n.rotated(Vector3.UP, -0.42 * side) * 1.35 * size, a + n.rotated(Vector3.UP, 1.1 * side) * 1.2 * size, a + n.rotated(Vector3.UP, -1.1 * side) * 1.2 * size, a + n * 0.75 * size]:
			t.y -= low
			if not _hidden(t, a, who):
				pos = t
				look = a + Vector3.DOWN * 0.07
				cam.fov = 33
				break
	var hit := _between(a, pos)
	if not hit.is_empty():
		pos = (hit.position as Vector3).lerp(a, 0.15)
	if inside == "":
		pos.y = maxf(pos.y, valley.terrain.ground(pos).y + 0.35)
	_move = {}
	_subject = body
	_subject_at = body.global_position
	_subject_high = body.bone_position("head").y - _subject_at.y
	cam.make_current()
	cam.global_position = pos
	cam.look_at(look)
	_drift = (look - pos).normalized() * 0.035
	# A candle on the table right before the lens would fill the picture
	cam.near = 0.3
	_focus(pos.distance_to(a))


func _pictured(who: String) -> bool:
	var h := _head(who)
	return h != Vector3.INF and cam.current and cam.is_position_in_frustum(h)


## Whether a body stands between the lens and a face, or in the lens.
func _between(a: Vector3, b: Vector3) -> Dictionary:
	return main.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1))


func _clear(a: Vector3, b: Vector3) -> bool:
	return _between(a, b).is_empty()


func _hidden(from: Vector3, face: Vector3, who: String, but := "") -> bool:
	var line := (face - from) * Vector3(1, 0, 1)
	for k: String in cast.keys() + [player.person.who]:
		var b := _body(k)
		if k in [who, but] or b == null:
			continue
		var wide := 0.36 * b.global_basis.get_scale().x * b.skeleton.motion_scale
		var p := (b.global_position - from) * Vector3(1, 0, 1)
		var t := clampf(p.dot(line) / maxf(line.length_squared(), 0.01), 0.0, 1.0)
		if (p - line * t).length() < wide and absf(b.global_position.y - from.y) < 3.0:
			return true
	return false


func _id(who: String, text: String) -> String:
	return who + "_" + (who + text).md5_text().left(10)


func _voice_line(who: String, text: String, volume := 0.0) -> float:
	var id := _id(who, text)
	var secs := 0.9 + text.length() * 0.062
	if _index.has(id):
		secs = _index[id].len
		_voice.stream = load("res://assets/voice/%s.ogg" % id)
		_voice.volume_db = volume
		_voice.play()
	if fast:
		secs = 0.03
	_talk = {"who": who, "v": _index.get(id, {}).get("v", ""), "t": 0.0}
	return secs


func _lips(dt: float) -> void:
	if _talk.is_empty():
		return
	var b := _body(_talk.who)
	_talk.t += dt
	if b == null:
		return
	var i := int(_talk.t * 20.0)
	var now: Dictionary = _talk.get("w", {})
	var ch := ""
	if i < _talk.v.length():
		ch = _talk.v[i]
	for k: String in VISEME:
		now[VISEME[k]] = lerpf(now.get(VISEME[k], 0.0), 0.95 if k == ch else 0.0, 1.0 - exp(-22.0 * dt))
	_talk.w = now
	b.say(now)


func _hush() -> void:
	if not _talk.is_empty():
		var b := _body(_talk.who)
		if b:
			b.say({})
	_talk = {}
	Actor.speaker = null
	_voice.stop()
	hud.subtitle("", "")


## One spoken line in a scene. Waits for it to end or be skipped.
func say(who: String, text: String, mood := "", film := true) -> void:
	_barks.clear()
	_skip = false
	var b := _body(who)
	# Whoever is down on their knees lifts the face to speak, and lets it sink again
	var bowed := b != null and b.current in ["broken", "broken_say"] and (_turning or b == player.person or here(who) and cast[who] is Actor)
	Actor.speaker = b.get_parent() as Node3D if b else null
	if b:
		b.mood = FACE[mood]
		if here(who) and cast[who] is Actor and cast[who].rest in ["idle", "stance", "talk"]:
			# Few words need no hands, and nobody begins every sentence with the same gesture
			if text.length() > 34:
				cast[who].person.loop("talk", 0.45)
				cast[who].person.player.seek(randf() * cast[who].person.length("talk"))
		elif here(who) and cast[who] is Actor and cast[who].seated():
			if text.length() > 34:
				b.loop("sit_talk", 0.45)
		elif bowed:
			if b.current == "broken":
				_bowed = null
			b.loop("broken_say", 0.5)
	if film and hud.in_cinema():
		_frame(who, _lifted(who, b) if bowed else 0.0)
	if rush:
		Actor.speaker = null
		_prev = who
		await get_tree().process_frame
		return
	hud.subtitle(called.get(who, NAMES[who]), text)
	var left := _voice_line(who, text) + 0.28
	var shown := hud.in_cinema() and _pictured(who)
	# While somebody speaks for long, the picture goes to the one who listens, and comes back for the end
	var hears := _prev if _prev != "" and _prev != who else (player.person.who if who != player.person.who else "")
	var long := left
	var looks := 0
	if not (film and shown and long > 5.2 and not bowed and _head(hears) != Vector3.INF and _head(hears).distance_to(_head(who)) < 6.0):
		looks = 2
	while left > 0.0 and not _skip:
		await get_tree().process_frame
		if looks == 0 and left < long * 0.58:
			looks = 1
			_frame(hears)
			continue
		if looks == 1:
			if left < long * 0.58 - 1.7:
				looks = 2
				_frame(who)
			if not get_tree().paused:
				left -= get_process_delta_time()
			continue
		# Somebody who walks out of a held shot in the middle of a sentence is followed
		if shown and (_move.is_empty() or _move.t >= 1.0) and not _pictured(who):
			shown = false
			_frame(who)
		if not get_tree().paused:
			left -= get_process_delta_time()
	_hush()
	if bowed:
		_sink(b, cast[who].rest if here(who) and cast[who] is Actor else "broken")
	elif cast.has(who) and is_instance_valid(cast[who]) and cast[who] is Actor:
		cast[who].person.loop(cast[who].rest, 0.35)
	_prev = who


## How far the face of somebody on their knees has yet to come up. It stays up from one line to the next.
func _lifted(who: String, b: Person) -> float:
	var now := _head(who).y - b.global_position.y
	if _bowed != b:
		_bowed = b
		_bowed_face = now + 0.30
	return _bowed_face - now


## The face goes down again once nothing more follows.
func _sink(b: Person, pose: String) -> void:
	await get_tree().create_timer(0.6, false).timeout
	if is_instance_valid(b) and b.current == "broken_say" and (Actor.speaker == null or Actor.speaker != b.get_parent()):
		b.loop(pose, 0.5)


## A line spoken over play. Several queue up.
## called: whose name the subtitle shows, for people who only lend their voice.
func bark(who: String, text: String, called := "") -> void:
	if _turning:
		_said.append([who, text])
		return
	_barks.append([who, text, called if called != "" else String(NAMES[who])])
	if _barking:
		return
	_barking = true
	while not _barks.is_empty():
		while hud.in_cinema():
			await get_tree().process_frame
			if _barks.is_empty():
				break
		if _barks.is_empty():
			break
		var l: Array = _barks.pop_front()
		hud.subtitle(l[2], l[1])
		await get_tree().create_timer(_voice_line(l[0], l[1]) + 0.35, false).timeout
		if not hud.in_cinema():
			_hush()
	_barking = false


func objective(text: String, at_ := Vector3.INF) -> void:
	hud.objective(text, at_)


## Sends the player somewhere and waits for them to get there.
func go(text: String, to: Vector3, r := 6.0) -> void:
	if _past():
		return
	objective(text, to)
	while Vector2(player.global_position.x - to.x, player.global_position.z - to.z).length() > r or absf(player.global_position.y - to.y) > 9.0:
		await Game.tick()


func goal_on_map() -> Vector3:
	return hud.goal


func ambush(at_: Vector3, r: float, what: Callable) -> void:
	_ambush.append([at_, r, what])


func fade_out(s := 0.8) -> void:
	await hud.fade(1.0, 0.05 if fast or rush else s)


func fade_in(s := 0.8) -> void:
	await hud.fade(0.0, 0.05 if fast or rush else s)


# ---- Fighting ----

func adopt(f: Foe) -> void:
	f.terrain = valley.terrain
	if not pack.has(f):
		pack.append(f)


## Whoever comes for the player starts out of his sight and runs to him; nobody ever sees one come into being.
func foe(kind: String, at_: Vector3, awake := true) -> Foe:
	var data := Rules.foe(kind)
	var free: bool = not data.get("boss", false) and not hud.in_cinema() and not hud.dark()
	var comes := free and awake and not chasing and not player.small and player.global_position.distance_to(at_) < 60.0
	if free and not comes and Paths.seen(at_):
		var p := Paths.hidden(at_, 2.0, 16.0)
		if p == Vector3.INF:
			p = Paths.hidden(player.global_position, 13.0, 34.0)
		if p != Vector3.INF:
			at_ = p
		else:
			comes = true
	var d := player.global_position - at_
	# Whoever is not waiting for him is busy with something else, more or less the other way
	var f := Foe.spawn(main, kind, at_ + Vector3.UP * 0.1, atan2(d.x, d.z) + (0.0 if awake else PI + randf_range(-0.8, 0.8)))
	adopt(f)
	if _fence_at != Vector3.INF:
		f.arena = _fence_at
		f.arena_r = _fence_r
	if comes:
		f.come_in()
	elif awake:
		f.wake()
	return f


func alive_foes() -> Array:
	pack = pack.filter(func(f: Variant) -> bool: return is_instance_valid(f) and f.alive())
	return pack


## Spawns a group, waits until every one is dead. A beaten group stays beaten if the player dies in a later one.
func fight(list: Array, awake := true) -> void:
	_fought += 1
	if _fought <= int(Game.state.waves):
		return
	for l: Array in list:
		foe(l[0], l[1], awake)
	teach()
	await clear(0, awake)
	if player.alive():
		Game.state.waves = _fought
		remember()


## One technique at a time, in the first fight of the chapter it belongs to.
func teach() -> void:
	for q: Array in Rules.TECHNIQUES:
		if Game.state.mission > q[4] and not Game.flag(q[0]):
			Game.set_flag(q[0])
			hud.lesson(q)
			return


## Waits until they are beaten. Nobody the story waits for sleeps on somewhere behind the player: they wake and come.
func clear(down_to := 0, rouse := true) -> void:
	while alive_foes().size() > down_to:
		if rouse:
			for f: Foe in alive_foes():
				f.set_meta("roused", true)
				if not f.awake and f.flat_to(player) < 55.0:
					f.wake()
		await get_tree().create_timer(0.2, false).timeout
		_fetch(0.2)


## Brings back anyone who has fallen off a cliff or lost the way, or the fight would never end.
func _fetch(dt: float) -> void:
	for f: Foe in alive_foes():
		var away := f.flat_to(player)
		if f.awake:
			f.set_meta("roused", true)
		# Whoever has been in the fight belongs to it, even if they lost sight of everyone; sleepers are left to sleep
		if f.boss() or not f.awake and not f.has_meta("roused") and (not busy or away < 50.0):
			continue
		if f.state == "attack" or f.global_position.distance_to(f.get_meta("stood", Vector3.INF)) > 1.5:
			f.set_meta("stood", f.global_position)
			f.set_meta("still", 0.0)
		f.set_meta("still", f.get_meta("still") + dt)
		var lost: bool = absf(f.global_position.y - player.global_position.y) > 12.0 or away > 50.0 or away > 6.0 and not Paths.reaches(f.global_position, player.global_position) or away > 12.0 and f.get_meta("still") > 4.0
		f.set_meta("lost", f.get_meta("lost", 0.0) + dt if lost else 0.0)
		if f.get_meta("lost") > 7.0 and not Paths.seen(f.global_position):
			var p := Paths.hidden(player.global_position, 10.0, 30.0)
			if p != Vector3.INF:
				f.global_position = p + Vector3.UP * 0.2
				f.velocity = Vector3.ZERO
				f.set_meta("lost", 0.0)
				f.wake()


## Places on the ground around a point, for waves that come from the dark.
func around(c: Vector3, kinds: Array, r := 13.0, from := 0.0, spread := TAU) -> Array:
	var out := []
	for i in kinds.size():
		var a := from + (i + 0.5) / kinds.size() * spread - spread / 2.0
		var p := c + Vector3(sin(a), 0, cos(a)) * r
		if c.y > -50.0:
			p = g(p.x, p.z)
			# Never over the edge of a cliff
			while absf(p.y - c.y) > 5.0 and Vector2(p.x - c.x, p.z - c.z).length() > 4.0:
				p = p.lerp(c, 0.2)
				p = g(p.x, p.z)
		out.append([kinds[i], p])
	return out


func boss(kind: String, at_: Vector3, song := "boss") -> Foe:
	var f := foe(kind, at_)
	hud.boss = f
	# First of all who listen, so that what the chapter lets him say at this moment is said in the scene
	f.phase_changed.connect(func(n: int) -> void: _turn(f, n))
	Sound.music(song, 1.0)
	return f


## How a boss changes: how he goes down, how he comes up again, the colour of it, and what breaks out round him.
const TURNS := {
	"habergeiss": ["hit_f", "roar", Color(0.55, 0.75, 1.0), "snow"],
	"overman": ["broken", "stomp", Color(1.0, 0.55, 0.20), "rock"],
	"beak_mother": ["hit_head", "roar", Color(0.9, 0.85, 0.7), "snow"],
	"reiss": ["broken", "ready", Color(1.0, 0.45, 0.15), "fire"],
	"krampus": ["broken", "roar", Color(0.25, 0.55, 1.0), "ice"],
	"saint": ["broken", "bless", Color(1.0, 0.82, 0.42), "holy"],
	"carver": ["broken", "roar", Color(1.0, 0.50, 0.18), "rock"],
	"yourself": ["broken", "ready", Color(1.0, 0.35, 0.08), "fire"],
	"ruprecht_1": ["hit_chest", "stomp", Color(1.0, 0.30, 0.10), "fire"],
	"ruprecht": ["broken", "roar", Color(1.0, 0.22, 0.06), "fire"],
	"huntsman": ["hit_chest", "charge_hold", Color(0.45, 0.70, 1.0), "ice"],
	"voss_masked": ["broken", "bell", Color(0.95, 0.35, 0.15), "snow"],
	"cellarer": ["hit_chest", "stomp", Color(1.0, 0.60, 0.25), "rock"],
	"butcher": ["broken", "roar", Color(0.95, 0.10, 0.06), "fire"],
	"korbinian_masked": ["broken", "roar", Color(1.0, 0.70, 0.30), "fire"],
}


## Nobody is told that a boss has more in him. When it comes out time nearly stops, he goes down, says what he has to say, and gets up
## as something worse. Whoever has seen it once and dies sees only the end of it the next time.
func _turn(f: Foe, n: int) -> void:
	_turning = true
	_said = []
	Foe.film = true
	f.hold_still()
	var how: Array = TURNS.get(f.kind, ["broken", "roar", Color(1.0, 0.4, 0.15), "snow"])
	f.person.play(how[0], 0.08, 0.8)
	Sound.play("title_hit", 0.0, 0.8)
	player.slowly(0.18, 0.45)
	await get_tree().create_timer(0.7, true, false, true).timeout
	# The blow that did it is struck to its end
	while player.alive() and (player.state == "execute" or moments.acting):
		await get_tree().process_frame
	if not is_instance_valid(f) or not f.alive() or not player.alive() or hud.in_cinema():
		_turned()
		return
	if player.state == "ride":
		player._free()
	var lines := _said.duplicate()
	var key := "%s.turn.%d" % [f.kind, n]
	var known := seen.has(key)
	var ember := player.ember
	cine(true, true)
	if OS.get_cmdline_user_args().has("--hurry"):
		_hurry()
	f.collision_layer = 0
	_part(f)
	var tall := f.person.bone_position("head").y - f.global_position.y
	var k: float = f.size
	if not known:
		# Down
		f.person.play(how[0], 0.0, 0.7)
		var o := f.global_position
		var from := _lens(f, 0.55, 2.7 * k, 0.45)
		shot(from, o + Vector3.UP * tall * 0.86, 42.0, 2.4, from.lerp(o + Vector3.UP * tall * 0.6, 0.18), o + Vector3.UP * tall * 0.84)
		Sound.play("heart", 0.0, 0.8)
		await wait(1.7)
		for l: Array in lines:
			if not is_instance_valid(f):
				break
			if l[0] != player.person.who or f.person.who == player.person.who:
				_mouth[l[0]] = f.person
			await say(l[0], l[1], "anger")
		_mouth = {}
	if is_instance_valid(f):
		# And up again
		var o := f.global_position
		tall = _stands(f)
		var from := _lens(f, -0.38, 3.6 * k, 0.35)
		shot(from, o + Vector3.UP * tall * 0.86, 48.0, 2.2, _lens(f, -0.55, 5.0 * k, 0.9), o + Vector3.UP * tall * 0.72)
		f.person.play(how[1], 0.18)
		await wait(0.55)
		_break_loose(f, how[2], how[3])
		await wait(1.5)
	if is_instance_valid(f):
		# Past his shoulder, from where the fight goes on
		var d := (f.global_position - player.global_position) * Vector3(1, 0, 1)
		player.facing = atan2(d.x, d.z)
		player.yaw = player.facing + PI
		player.person.loop("ready" if known else "stance", 0.2)
		f.person.loop(f.data.idle, 0.35)
		var side := d.normalized().cross(Vector3.UP)
		var eye := player.global_position + Vector3.UP * 1.62
		var from := _drawn_in(eye, eye - d.normalized() * 1.5 + side * 0.75)
		shot(from, f.global_position + Vector3.UP * tall * 0.6, 46.0, 1.2, from + d.normalized() * 0.35, f.global_position + Vector3.UP * tall * 0.65)
		await wait(0.9)
	seen[key] = true
	uncine()
	player.ember = ember
	player.push = Vector3.ZERO
	if is_instance_valid(f):
		f.collision_layer = 4
		f._wait = 0.7
		player.lock = f
	_turned()


func _turned() -> void:
	_mouth = {}
	_turning = false
	Foe.film = false


## Whoever stands too close for the picture is moved off, as far as there is room.
func _part(f: Foe) -> void:
	var away := (player.global_position - f.global_position) * Vector3(1, 0, 1)
	away = away.normalized() if away.length() > 0.1 else f.forward()
	f.facing = atan2(away.x, away.z)
	for i in 24:
		if player.flat_to(f) > 5.5 or player.test_move(player.global_transform, away * 0.25):
			break
		player.global_position += away * 0.25
	if inside == "":
		player.global_position.y = maxf(player.global_position.y, valley.terrain.ground(player.global_position).y)


## How high his head is when he stands upright, whatever he is doing just now.
func _stands(f: Foe) -> float:
	return maxf(f.person.bone_position("head").y - f.global_position.y, 1.66 * f.size)


## A place for the camera before him: so far to the side, so far off, so high over his feet, and never in a wall or the ground.
func _lens(f: Foe, turn: float, far: float, high: float) -> Vector3:
	var o := f.global_position
	return _drawn_in(o + Vector3.UP * 1.2, o + f.forward().rotated(Vector3.UP, turn) * far + Vector3.UP * high)


func _drawn_in(eye: Vector3, to: Vector3) -> Vector3:
	var hit := _between(eye, to)
	if not hit.is_empty():
		to = (hit.position as Vector3).lerp(eye, 0.12)
	if inside == "":
		to.y = maxf(to.y, valley.terrain.ground(to).y + 0.3)
	return to


## What was in him comes out. From then on a light of its own hangs about him.
func _break_loose(f: Foe, color: Color, what: String) -> void:
	if not is_instance_valid(f):
		return
	var o := f.global_position
	Sound.play("roar", 3.0, clampf(1.25 - 0.25 * f.size, 0.8, 1.1))
	Sound.play("slam", 2.0, 0.8)
	Fx.ring(f, o, 7.0, color * 2.0, 0.7)
	Fx.glow(f, f.center(), color, 5.0, 1.4, 14.0)
	Fx.snow(f, o, 50, 1.6)
	Loose.burst(f, o, 5.0)
	match what:
		"ice":
			Fx.spikes(f, o, 3.2, 20, "ice_clear", 2.2)
			Sound.play("frost", 0.0, 0.8)
		"rock":
			Fx.spikes(f, o, 3.0, 16, "rock", 1.8)
			Sound.play("rock", 0.0, 0.8)
		"holy":
			Fx.ring(f, o, 11.0, color * 3.0, 1.0)
			Sound.play("holy", 0.0, 0.8)
		"fire":
			for i in 5:
				Fx.sparks(f, o + Vector3(sin(i * TAU / 5.0), 0.3 + 0.35 * (i % 3), cos(i * TAU / 5.0)) * 0.9)
			Sound.play("ignite", 2.0, 0.8)
	f.person.gore = minf(f.person.gore + 0.2, 0.9)
	var l := f.get_node_or_null("Turned") as OmniLight3D
	if l == null:
		l = OmniLight3D.new()
		l.name = "Turned"
		l.position = Vector3.UP * 1.5 * f.size
		l.omni_range = 5.0
		l.light_color = color
		l.light_energy = 0.0
		f.add_child(l)
	create_tween().tween_property(l, "light_energy", 0.7 + 0.5 * f.phase, 0.8)


## A ring of driving snow that holds a boss fight together.
func fence(c: Vector3, r: float, color := Color(0.5, 0.6, 0.75, 0.16)) -> void:
	unfence()
	_fence_at = c
	_fence_r = r
	_fence_mesh = MeshInstance3D.new()
	var m := CylinderMesh.new()
	m.top_radius = r + 1.5
	m.bottom_radius = r + 1.2
	m.height = 7.0
	m.cap_top = false
	m.cap_bottom = false
	m.radial_segments = 96
	_fence_mesh.mesh = m
	var s := Mats.shader("mist")
	s.set_shader_parameter("tint", color)
	_fence_mesh.material_override = s
	_fence_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	main.add_child(_fence_mesh)
	_fence_mesh.global_position = c + Vector3.UP * 3.0


func unfence() -> void:
	_fence_at = Vector3.INF
	if _fence_mesh:
		_fence_mesh.queue_free()
		_fence_mesh = null


## Waits for a boss to fall, then clears its helpers.
func beat(f: Foe) -> void:
	while is_instance_valid(f) and f.alive() and f.state != "held":
		await get_tree().create_timer(0.1, false).timeout
	hud.boss = null
	unfence()
	for o: Foe in alive_foes():
		if o != f:
			o._die(null)
	Sound.music("", 2.0)


# ---- Being hunted ----

## A road through the given points: on(metres) is a place along it.
func _rail(points: Array) -> Dictionary:
	var line: Array[Vector3] = []
	for p: Array in points:
		line.append(g(p[0], p[1]))
	var dist := [0.0]
	for i in range(1, line.size()):
		dist.append(dist[i - 1] + line[i].distance_to(line[i - 1]))
	var total: float = dist[-1]
	return {"total": total, "on": func(s: float) -> Vector3:
		s = clampf(s, 0.0, total)
		for i in range(1, line.size()):
			if s <= dist[i]:
				var q: Vector3 = line[i - 1].lerp(line[i], (s - dist[i - 1]) / maxf(dist[i] - dist[i - 1], 0.01))
				return g(q.x, q.z)
		return line[-1]}


## How fast the column goes, metres a second.
const MARCH := 1.9


## Walks the player along a road inside a column of Perchten. They must keep their place, and stand still when the bell stops.
## beats: [how far along, 0 to 1, what happens there].
func march(points: Array, kinds: Array, beats: Array) -> void:
	quiet = true
	player.hushed = true
	player.lock = null
	# The column forms while the screen is black
	await fade_out(0.4)
	var rail := _rail(points)
	var on: Callable = rail.on
	var row := []
	for i in kinds.size():
		var a := actor("march_%d" % i, on.call(0.0), 0.0, "shamble", kinds[i])
		a.set_physics_process(false)
		row.append(a)
	var before := ceili(kinds.size() / 2.0)
	var s := (before + 1) * 3.2
	var step := randf_range(8.0, 11.0)
	var held := 0.0
	hud.doubt = 0.0
	stage(on.call(s), 0.0)
	fade_in(0.8)
	while s < rail.total - 2.0 and player.alive():
		await Game.tick()
		var dt := get_physics_process_delta_time()
		step -= dt
		if step <= 0.0:
			still = not still
			held = 0.0
			step = randf_range(2.6, 4.0) if still else randf_range(8.0, 13.0)
			Sound.play("toll" if still else "bells_far", -2.0, 1.5)
			if still:
				hud.banner("Be still", "", 1.0, Look.BLOOD)
		if still:
			held += dt
		else:
			s += dt * MARCH
		for i in row.size():
			var k: float = s + (before - i) * 3.2 if i < before else s - (i - before + 1) * 3.2 - 2.5
			var at_: Vector3 = on.call(k)
			var way: Vector3 = on.call(k + 1.5) - at_
			var a: Actor = row[i]
			var side := Vector3(way.z, 0, -way.x).normalized() * (0.8 if i % 2 else -0.8)
			a.global_position = g(at_.x + side.x, at_.z + side.z)
			if way.length() > 0.1:
				a.rotation.y = lerp_angle(a.rotation.y, atan2(way.x, way.z), 0.08)
			if still:
				a.person.loop("stance", 0.3)
			else:
				a.person.go("shamble", MARCH, 0.3)
		var place: Vector3 = on.call(s)
		hud.goal = place
		var off := player.flat_to_point(place)
		var stir := Vector2(player.velocity.x, player.velocity.z).length()
		# Whoever has dropped behind can always catch up, and while he does nobody turns round for him
		var to := (place - player.global_position) * Vector3(1, 0, 1)
		var behind := to.dot((on.call(s + 1.5) as Vector3) - place) > 0.0
		player.hush_pace = clampf(MARCH + (off - 0.6) * 0.8, MARCH, 3.6) if behind else MARCH
		var nears := to.normalized().dot(Vector3(player.velocity.x, 0, player.velocity.z)) > 1.0
		if still and held > 0.9 and stir > 0.7:
			hud.doubt += dt * 0.65
		elif off > 2.8 and not still and not nears:
			hud.doubt += dt * minf((off - 2.8) * 0.16, 0.7)
		else:
			hud.doubt -= dt * 0.07
		hud.doubt = maxf(hud.doubt, 0.0)
		player.shake(hud.doubt * 0.10)
		if hud.doubt >= 1.0:
			hud.doubt = 0.45
			Sound.play("roar", 2.0, 1.2)
			player.take(null, 48.0, {"hard": true})
			stage(place, player.facing)
		if not beats.is_empty() and s / rail.total >= beats[0][0]:
			(beats.pop_front()[1] as Callable).call()
	while not player.alive():
		await get_tree().create_timer(1.0).timeout
	for i in row.size():
		dismiss("march_%d" % i)
	hud.doubt = -1.0
	hud.goal = Vector3.INF
	still = false
	quiet = false
	player.hushed = false


## Someone who walks and fights beside the player.
func companion(kind: String, at_: Vector3) -> Foe:
	var f := Foe.spawn(main, kind, at_ + Vector3.UP * 0.1, player.facing, 0)
	f.terrain = valley.terrain
	f.spare = true
	f.friend = player
	return f


## Runs the player along a road with something behind them. kind: "krampus" or "snow".
func chase(points: Array, kind: String, head_start := 20.0, lead := "") -> void:
	chasing = true
	player.run_only = true
	player.lock = null
	var rail := _rail(points)
	var total: float = rail.total
	var on: Callable = rail.on
	var behind := -head_start
	var beast: Actor = null
	var wall: Node3D = null
	if kind != "snow":
		beast = actor(kind, on.call(0.0), 0.0, "sprint")
		beast.person.scale = Vector3.ONE * (1.12 if kind == "krampus" else 1.04)
		beast.set_physics_process(false)
	else:
		wall = _avalanche()
	# Whoever falls late in the hunt takes it up where a third of the road was last behind him
	var along := minf(float(Game.state.waves), total)
	if along > 0.0:
		var here_: Vector3 = on.call(along)
		var ahead := (on.call(along + 3.0) as Vector3) - here_
		stage(here_ + Vector3.UP * 0.2, atan2(ahead.x, ahead.z))
		behind += along
	var next := 3.0
	var grabs := 0
	var said := 0.0
	while along < total - 5.0 and player.alive():
		await Game.tick()
		var dt := get_physics_process_delta_time()
		player.stamina = maxf(player.stamina, 40.0)
		var p := player.global_position
		var best := 1e9
		for k in 41:
			var s := clampf(along - 6.0 + k * 0.6, 0.0, total)
			var q: Vector3 = on.call(s)
			var d := Vector2(q.x - p.x, q.z - p.z).length()
			if d < best:
				best = d
				along = maxf(along, s) if d < 12.0 else along
		hud.goal = on.call(along + 26.0)
		if int(along / total * 3.0) > int(float(Game.state.waves) / total * 3.0) and player.is_on_floor() and player.alive():
			Game.state.waves = ceili(along)
			remember()
		if here(lead):
			var l: Actor = cast[lead]
			var to: Vector3 = on.call(along + 8.0)
			var way := (to - l.global_position) * Vector3(1, 0, 1)
			l.set_physics_process(false)
			l.global_position = g(lerpf(l.global_position.x, to.x, 1.0 - exp(-3.0 * dt)), lerpf(l.global_position.z, to.z, 1.0 - exp(-3.0 * dt)))
			l.person.loop("sprint" if way.length() > 0.6 else "idle", 0.2, 1.2)
			if way.length() > 0.3:
				l.rotation.y = lerp_angle(l.rotation.y, atan2(way.x, way.z), 0.15)
		var gap := along - behind
		var v := 9.4 if gap > 26.0 else (7.6 if gap > 13.0 else 6.8)
		behind = minf(behind + v * dt, along - 0.5)
		player.shake(clampf(0.42 - gap * 0.018, 0.0, 0.4))
		var from: Vector3 = on.call(maxf(behind, 0.0))
		if beast:
			var d := (on.call(behind + 1.0) as Vector3) - from
			beast.global_position = beast.global_position.lerp(from, 0.25)
			if d.length() > 0.1:
				beast.rotation.y = lerp_angle(beast.rotation.y, atan2(d.x, d.z), 0.15)
			beast.person.loop("sprint", 0.2, 1.1)
		else:
			wall.global_position = from
			var d := (on.call(behind + 3.0) as Vector3) - from
			if d.length() > 0.1:
				wall.rotation.y = atan2(d.x, d.z)
		said -= dt
		if said <= 0.0:
			said = randf_range(4.0, 7.0)
			Sound.play("roar" if beast else "avalanche", clampf(-gap * 0.5, -14.0, 0.0), randf_range(0.8, 1.0))
		next -= dt
		if next <= 0.0:
			next = randf_range(1.5, 2.7)
			_hazard(on.call(along + randf_range(10.0, 14.0)) + Vector3(randf_range(-2.5, 2.5), 0, randf_range(-2.5, 2.5)), kind)
		if gap < 2.0 and behind > 0.0:
			grabs += 1
			player.take(null, 40.0 if beast else 60.0, {"hard": true})
			behind -= 13.0
			player.push = player.forward() * 6.0
			if beast:
				beast.person.play("claw", 0.05, 1.4)
			Sound.play("hit_axe", 0.0)
	while not player.alive():
		await get_tree().create_timer(1.0).timeout
	chasing = false
	player.run_only = false
	hud.goal = Vector3.INF
	if wall:
		wall.queue_free()
	if beast:
		beast.set_physics_process(true)
		dismiss(kind)
	if here(lead):
		cast[lead].set_physics_process(true)


func _hazard(at_: Vector3, kind: String) -> void:
	var p := g(at_.x, at_.z)
	Fx.warn(player, p, 1.9, 1.15, Color(1, 0.2, 0.08) if kind != "snow" else Color(0.5, 0.75, 1.3))
	await get_tree().create_timer(1.15, false).timeout
	Fx.spikes(player, p, 1.3, 9, "rock" if kind != "snow" else "ice_clear", 1.0)
	Fx.snow(player, p, 40, 1.8)
	Sound.play_at("rock", player, -2.0, randf_range(0.8, 1.1))
	if player.alive() and player.global_position.distance_to(p) < 1.9:
		player.take(null, 16.0, {"hard": true})


func _avalanche() -> Node3D:
	var n := Node3D.new()
	main.add_child(n)
	for i in 3:
		var p := GPUParticles3D.new()
		p.amount = 260
		p.lifetime = 2.6
		p.local_coords = false
		p.visibility_aabb = AABB(Vector3(-60, -20, -60), Vector3(120, 60, 120))
		var m := ParticleProcessMaterial.new()
		m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		m.emission_box_extents = Vector3(24, 2.0 + i * 3.0, 3)
		m.direction = Vector3(0, 0.35, 1)
		m.spread = 35.0
		m.initial_velocity_min = 5.0
		m.initial_velocity_max = 13.0
		m.gravity = Vector3(0, -3, 0)
		m.scale_min = 0.6
		m.scale_max = 1.5
		m.angle_max = 360.0
		m.color_ramp = Mats.ramp([Color(0.36, 0.42, 0.52, 0.0), Color(0.36, 0.42, 0.52, 0.75), Color(0.30, 0.36, 0.46, 0.0)])
		p.process_material = m
		var q := QuadMesh.new()
		q.size = Vector2.ONE * (4.0 + i * 2.5)
		q.material = Mats.shader("avalanche")
		p.draw_pass_1 = q
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.position = Vector3(0, 1.5 + i * 3.0, -2.0 - i * 2.0)
		n.add_child(p)
	return n


# ---- Interiors ----

## Builds a room the first time it is needed, and takes the player there.
func into(room: String, x: float, z: float, face := 0.0, y := 3.0) -> void:
	if not _rooms.has(room):
		_build(room)
		await get_tree().physics_frame
		await get_tree().physics_frame
	inside = room
	stage(in_room(room, x, z, y), face)
	air.set_mood(AIR[room], 0.0)


func out_to(p: Vector3, face := 0.0, mood := "night") -> void:
	inside = ""
	stage(p, face)
	air.set_mood(mood, 0.0)


func _build(room: String) -> void:
	var o: Vector3 = ROOMS[room]
	var b := Mats.building(room, 0.0)
	b.position = o
	main.add_child(b)
	Mats.solid(b)
	_rooms[room] = b
	# Timber stands in the way; rubble along the walls and what hangs overhead does not
	for part: String in ["_timber", "_loose"]:
		if Mats.has_building(room + part):
			var made := Mats.building(room + part, 0.0)
			b.add_child(made)
			if part == "_timber":
				Mats.solid(made)
			else:
				made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	await get_tree().physics_frame
	await get_tree().physics_frame
	# Fires on the floor burn in a ring of stones, small ones on a stake
	var pit := func(x: float, z: float, size: float, e: float, reach: float, color := Color("ff9a4a")) -> void:
		var p := in_room(room, x, z)
		valley.place("stone_fire_pit", p, x, size * 1.1, -1, 0.05)
		Fire.make(main, p + Vector3.UP * 0.1, size, e, reach, true, true, color)
	var stake := func(x: float, z: float, high: float, size: float, e: float, reach: float, sh: bool, color := Color("ff9a4a")) -> void:
		Valley.torch(main, in_room(room, x, z), high, size, e, reach, sh, color)
	var put := func(name: String, x: float, z: float, rot := 0.0, s := 1.0, child := -1) -> void:
		valley.place(name, in_room(room, x, z), rot, s, child, 0.0)
	match room:
		"mine":
			for q: Array in [[-1.6, -7], [2.9, -17], [3.6, -27], [0, -40], [13, -40], [13, -52], [-4, -53], [5, -56], [27, -46], [-19, -43]]:
				var p := in_room(room, q[0], q[1])
				put.call("wooden_lantern_01", q[0], q[1])
				Fire.make(main, p + Vector3.UP * 0.35, 0.16, 2.6, 11.0, q[1] < -36)
			for q: Array in [[-33, -102], [5, -102], [-31, -122], [3, -122], [-14, -128]]:
				pit.call(q[0], q[1], 0.9, 4.4, 22.0)
			for q: Array in [[11.6, -50.8, -1.0], [-26, -98, 0.7]]:
				var cart := Mats.building("ore_cart", 0.0)
				main.add_child(cart)
				cart.global_position = in_room(room, q[0], q[1])
				cart.rotation.y = q[2]
				Mats.solid(cart)
			for q: Array in [["wooden_barrels_01", 12, -48], ["wooden_crate_01", -3, -41], ["picke_dirty_01", 3, -54], ["wooden_crate_02", 14, -44], ["wooden_ladder", -5, -47]]:
				put.call(q[0], q[1], q[2], randf() * TAU)
		"lair":
			for q: Array in [[-17, -50], [17, -50], [-19, -74], [19, -74]]:
				pit.call(q[0], q[1], 0.9, 4.0, 19.0, Color("7fb4ff"))
			for q: Array in [[-4.2, -100.4], [4.2, -100.4], [0, -110]]:
				pit.call(q[0], q[1], 0.5, 3.5, 14.0)
			for q: Array in [[1.6, -8], [2.6, -20], [3.4, -36]]:
				stake.call(q[0], q[1], 1.6, 0.24, 2.0, 12.0, false, Color("7fb4ff"))
			for q: Array in [["wicker_basket_01", 3, -104], ["wooden_stool_01", -2, -103], ["wooden_bowl_01", 1, -102]]:
				put.call(q[0], q[1], q[2], randf_range(-0.4, 0.4))
			# Eight small beds along the walls; on the last nobody has slept
			for i in 8:
				var q := -1.0 if i < 4 else 1.0
				var at := in_room(room, q * 7.3, -99.8 - (i % 4) * 2.7)
				valley.bed(main, at, q * PI / 2 + PI, 0.88, i != 3)
			# What a father without a wife thinks children need
			for q: Array in [["hide", -5.4, -100.6, 0.4], ["hide", 5.5, -103.4, -0.5], ["hide", -5.3, -106.0, 1.3]]:
				var rug := Mats.building(q[0], 0.0)
				main.add_child(rug)
				rug.global_position = in_room(room, q[1], q[2]) + Vector3.UP * 0.01
				rug.rotation.y = q[3]
			for q: Array in [["wooden_crate_01", 3.0, -110.6, 0.3], ["wooden_barrels_01", 4.6, -110.0, 1.2], ["wooden_bucket_01", 2.0, -109.4, 0.0], ["jug_01", -1.2, -102.2, 0.6]]:
				put.call(q[0], q[1], q[2], q[3])
			for q: Array in [[-5.6, -103.8], [5.6, -100.9], [5.7, -106.6]]:
				put.call("wooden_lantern_01", q[0], q[1])
				Fire.make(main, in_room(room, q[0], q[1], 0.1) + Vector3.UP * 0.12, 0.09, 1.2, 4.0)
			_horses(o)
			var bell := Mats.building("shrine", 0.6)
			bell.position = in_room(room, 0, -80)
			main.add_child(bell)
			Mats.solid(bell)
		"burrow":
			for q: Array in [[0.8, -3], [-1.4, -14], [-5, -26], [-13, -36], [3, -30], [-4, -46], [4, -58], [18, -34], [-9, -31], [0, -40], [-13, -32], [-9, -42], [5, -64], [4, -103]]:
				stake.call(q[0], q[1], 1.6, 0.26, 2.8, 12.0, q[1] < -25)
			for q: Array in [[-14, -76], [22, -76], [-13, -96], [21, -96]]:
				pit.call(q[0], q[1], 0.8, 4.4, 21.0)
			for q: Array in [["wooden_stool_01", -7, -35], ["wooden_crate_01", -13, -40], ["wine_barrel_01", 3, -40], ["wooden_crate_02", 5, -33], ["wooden_bucket_01", -8, -37]]:
				put.call(q[0], q[1], q[2], randf() * TAU)
			valley.bed(main, in_room(room, 18, -36), 0.4)
			_masks(o + Vector3(-5, 0, -36), 9, atan2(-4.0, -7.0))
			_masks(o + Vector3(4, 0, -82), 13, 0.24)
		"salt":
			for q: Array in [[1, -4], [-1, -16], [7, -29], [20, -46], [5, -48], [2, -62], [34, -55]]:
				stake.call(q[0], q[1], 1.6, 0.26, 2.8, 12.0, q[1] < -25)
			for q: Array in [[-30, -86], [10, -86], [-29, -104], [9, -104]]:
				pit.call(q[0], q[1], 0.9, 4.4, 23.0)
			for q: Array in [["wooden_crate_01", 16, -38], ["wooden_crate_02", 6, -40], ["wooden_barrels_01", 20, -38], ["picke_dirty_01", 8, -47], ["wicker_basket_01", 33, -52], ["wooden_ladder", 3, -44]]:
				put.call(q[0], q[1], q[2], randf() * TAU)
			for q: Array in [[37, -57], [33, -58]]:
				var c := Mats.building("cage", 0.0)
				c.position = in_room(room, q[0], q[1])
				main.add_child(c)
		"crypt":
			_dead(b)
			for i in 5:
				stake.call(1.9 if i % 2 else -1.9, -2 - i * 7.5, 1.7, 0.22, 2.4, 10.0, i % 2 == 0)
			for q: Array in [[-5, -40], [5, -40], [-5, -50], [5, -50], [-14, -45], [14, -45]]:
				stake.call(q[0] + 1.3, q[1], 1.7, 0.22, 2.4, 12.0, false)
			for q: Array in [[-19, -87], [19, -87], [-19, -105], [19, -105]]:
				Fire.make(main, o + Vector3(q[0] - signf(q[0]) * 1.6, -6, q[1]), 0.8, 4.4, 22.0, true, true, Color("9fd0a0"))
				valley.place("stone_fire_pit", o + Vector3(q[0] - signf(q[0]) * 1.6, -6, q[1]), 0.0, 0.9, -1, 0.05)
			for i in 4:
				for q: float in [-1.8, 1.8]:
					stake.call(q, -59 - i * 6.8, 1.5, 0.22, 2.8, 12.0, false)
			for q: float in [-1.0, 1.0]:
				valley.place("brass_candleholders", in_room(room, q * 20.5, -43), 0.0, 1.4, -1, 0.0)
		"city":
			var kinds := ["house_a", "house_d", "house_c", "house_b"]
			for i in 11:
				for q: float in [-1.0, 1.0]:
					var burnt := (i * 3 + int(q)) % 4 == 0
					var h := Mats.building("town_ruin" if burnt else kinds[(i + int(q) + 1) % 4], 0.0)
					h.position = o + Vector3(q * 14.5, 0, 4 - i * 10.2)
					_no_snow(h)
					h.rotation.y = -q * PI / 2.0
					if burnt or i % 3 == 1:
						var fell := Mats.building("debris_%d" % (i % 2), 0.0)
						main.add_child(fell)
						fell.global_position = h.position + Vector3(-q * 4.6, 0, 2.2 - 4.0 * (i % 2))
						fell.rotation.y = i * 1.7
					main.add_child(h)
					Mats.solid(h)
					if (i + int(q) + 1) % 2 == 0 or burnt:
						Fire.make(main, h.position + Vector3(-q * 2.0, 0.3 if burnt else 4.6, 0), 2.4, 7.0, 22.0, i % 3 == 0, burnt)
			var ch := Mats.building("church", 0.0)
			ch.position = o + Vector3(0, 0, -168)
			_no_snow(ch)
			main.add_child(ch)
			Mats.solid(ch)
			# Beyond the wall the rest of the town burns
			for q: Array in [[-41, -20, 13], [40, -58, 15], [-40, -96, 14], [41, -140, 13], [-9, -199, 15]]:
				Fire.make(main, o + Vector3(q[0], q[2], q[1]), 6.0, 0.0, 0.0, false, true)
			for q: Array in [[-24, -128], [25, -132], [-26, -160], [26, -158]]:
				Fire.make(main, o + Vector3(q[0], 0.2, q[1]), 3.0, 8.0, 30.0, true, true)
			for q: Array in [["cannon_01", -5, -30], ["wooden_crate_01", 6, -18], ["wine_barrel_01", -7, -52], ["wooden_ladder", 8, -66], ["wooden_barrels_01", 7, -90], ["cannon_01", 9, -122], ["dead_tree_trunk", -6, -78]]:
				put.call(q[0], q[1], q[2], randf() * TAU)
		"hall":
			for i in 3:
				stake.call(1.9 if i % 2 else -1.9, -2 - i * 7.0, 1.7, 0.22, 2.4, 10.0, i == 1)
			for q: float in [-1.0, 1.0]:
				Fire.make(main, o + Vector3(q * 13.9, 0.2, -41.7), 1.0, 5.0, 22.0, true, true)
				for z: float in [-64.0, -80.0]:
					stake.call(q * 12.6, z, 2.0, 0.32, 3.4, 17.0, z < -70.0)
				# What is on the tables: it never runs out and nobody is ever full
				for i in 15:
					var z := -28.2 - i * 1.96
					for e: float in [-1.0, 1.0]:
						valley.place(["carved_wooden_plate", "wooden_bowl_01"][(i + int(e > 0.0)) % 2], o + Vector3(q * 6.2 + e * 0.42, 0.84, z + e * 0.2), i * 1.3, 1.0, -1, 0.0, false)
					if i % 3 == 1:
						valley.place("jug_01", o + Vector3(q * 6.2 + 0.05, 0.84, z + 0.9), i * 2.1, 1.0, -1, 0.0, false)
					if i % 5 == 2:
						valley.place("wooden_candlestick", o + Vector3(q * 6.2, 0.84, z - 0.6), 0.0, 1.1, -1, 0.0, false)
						Fire.make(main, o + Vector3(q * 6.2, 1.16, z - 0.6), 0.05, 0.9, 5.0)
				for q2: Array in [["wine_barrel_01", 13.2, -24.0], ["wine_barrel_01", 13.0, -25.6], ["wooden_crate_01", 12.9, -60.5]]:
					put.call(q2[0], q * q2[1], q2[2], q2[2])
		"nave":
			for i in 5:
				for q: float in [-17.0, 17.0]:
					stake.call(q - signf(q) * 1.6, 20 - i * 10, 2.0, 0.34, 3.4, 17.0, i % 2 == 0)
			for q: float in [-7.0, 7.0]:
				pit.call(q, -25, 0.8, 4.4, 22.0)
			for q: float in [-1.0, 1.0]:
				valley.place("brass_candleholders", o + Vector3(q * 1.3, 1.97, -26), 0.0, 0.8, -1, 0.0, false)
				valley.place("gothic_statue", in_room(room, q * 6.0, -27.6), PI, 2.6, -1, 0.0)
			# Moonlight falls in long shafts from the high windows
			for i in 4:
				var s := SpotLight3D.new()
				s.light_color = Color(0.74, 0.80, 0.94)
				s.light_energy = 14.0
				s.light_specular = 0.2
				s.light_volumetric_fog_energy = 9.0
				s.spot_range = 30.0
				s.spot_angle = 7.0
				s.spot_attenuation = 0.5
				s.shadow_enabled = i % 2 == 0
				main.add_child(s)
				s.look_at_from_position(o + Vector3(-21.2, 9.6, 15 - i * 10), o + Vector3(-2.0, 0, 13 - i * 10))


## Skulls on bundles of thigh bones along the crypt's shelves. Every stretch of shelf is one drawing with its own detail for its distance, and none throws a shadow.
func _dead(crypt: Node3D) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 1648
	# [x, near end, far end, height of the lowest board, rows], as in tools/blender/buildings.py
	var runs := []
	for q: float in [-1.0, 1.0]:
		for i in 7:
			runs.append([q * 2.45, i * 5 - 1.6, i * 5 + 1.6, 0.5, 3])
		for i in 3:
			runs.append([q * 23.3, 39.5 + i * 3.5, 43.0 + i * 3.5, 0.5, 5])
		for i in 9:
			runs.append([q * 22.2, 83.0 + i * 31.0 / 9.0, 83.0 + (i + 1) * 31.0 / 9.0, -5.4, 7])
	for name: String in ["skull", "thigh_bones"]:
		var mesh := Mats.building_mesh(name)
		for i in mesh.get_surface_count():
			# Dressed already when the crypt is built a second time
			if mesh.surface_get_material(i).resource_name:
				mesh.surface_set_material(i, Mats.surface(mesh.surface_get_material(i).resource_name, 0.0))
	for r: Array in runs:
		var face := -signf(r[0])
		var long: float = r[2] - r[1]
		var turn := Basis(Vector3.UP, 0.0 if face > 0.0 else PI)
		var at := {"skull": [], "thigh_bones": []}
		for row: int in r[4]:
			var y: float = r[3] + row * 0.46 - 0.012
			var n := int(long)
			for i in n:
				at["thigh_bones"].append(Transform3D(turn.scaled(Vector3(1, 1, long / n)), Vector3(r[0], y, -r[1] - (i + 0.5) * long / n)))
			var z := 0.10
			while z < long - 0.08:
				if dice.randf() < 0.93:
					var b := Basis(Vector3.UP, dice.randfn(0.0, 0.22)) * Basis(Vector3.BACK, dice.randfn(0.0, 0.06)) * Basis(Vector3.RIGHT, dice.randfn(0.0, 0.10))
					at["skull"].append(Transform3D((turn * b).scaled(Vector3.ONE * dice.randf_range(0.88, 1.06)), Vector3(r[0] + face * dice.randf_range(0.02, 0.10), y + 0.186, -r[1] - z)))
				z += dice.randf_range(0.148, 0.175)
		for name: String in at:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = Mats.building_mesh(name)
			mm.instance_count = at[name].size()
			var c := Vector3(r[0], r[3], -r[1])
			for i in mm.instance_count:
				var t: Transform3D = at[name][i]
				t.origin -= c
				mm.set_instance_transform(i, t)
			var m := MultiMeshInstance3D.new()
			m.multimesh = mm
			m.position = c
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			m.lod_bias = 0.5 if name == "skull" else 0.3
			m.visibility_range_end = 48.0
			crypt.add_child(m)
		# One box keeps people and the camera out of the bones
		var body := StaticBody3D.new()
		var box := CollisionShape3D.new()
		box.shape = BoxShape3D.new()
		box.shape.size = Vector3(0.5, r[4] * 0.46, long)
		body.position = Vector3(r[0], r[3] + r[4] * 0.23, -(r[1] + r[2]) / 2.0)
		body.collision_mask = 0
		body.add_child(box)
		crypt.add_child(body)


## The horses the father scratched into the ice, one for every winter he was lonely.
func _horses(o: Vector3) -> void:
	var space := main.get_world_3d().direct_space_state
	for i in 7:
		var from := o + Vector3(-8.2 + i * 0.95, 1.75 + 0.12 * sin(i * 2.0), -106)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3(0, 0, -9), 1))
		if hit.is_empty():
			continue
		var d := Decal.new()
		d.texture_albedo = load("res://assets/fx/horse.png")
		d.modulate = Color(0.03, 0.05, 0.07)
		d.size = Vector3(1.0, 1.6, 0.76) * (0.8 + i * 0.05)
		d.cull_mask = 1
		main.add_child(d)
		var n: Vector3 = ((hit.normal as Vector3) * Vector3(1, 0, 1)).normalized()
		d.global_transform = Transform3D(Basis(n.cross(Vector3.DOWN), n, Vector3.DOWN), hit.position)


## Rows of carved faces hung on the rock round a point.
func _masks(c: Vector3, n: int, first: float) -> void:
	var kinds := ["percht_runner", "percht_reaver", "percht_shield", "percht_ringer", "percht_marksman", "percht_brute"]
	var space := main.get_world_3d().direct_space_state
	for i in n:
		var a := first + i / float(n) * TAU
		var away := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-away.z, 0, away.x)
		var reach := []
		for q: float in [-1.1, 0.0, 1.1]:
			var from := c + side * q + Vector3.UP * 1.2
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + away * 40.0, 1))
			reach.append(hit.position.distance_to(from) if not hit.is_empty() else 99.0)
		# No rack stands before a tunnel
		if reach.max() - reach.min() > 1.8:
			continue
		var rack := Mats.building("mask_rack", 0.0)
		main.add_child(rack)
		rack.global_position = c + away * (reach.min() - 0.65)
		rack.rotation.y = atan2(-away.x, -away.z)
		Mats.solid(rack)
		for k in 6:
			if (i * 7 + k * 3) % 11 == 0:
				continue
			var m := Mats.mask(kinds[(i + k) % kinds.size()])
			rack.add_child(m)
			# Fifty carved faces in the shadows of every fire would cost more than the room; the racks cast theirs
			for f: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
				f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				f.lod_bias = 0.35
			m.position = Vector3((k % 3 - 1) * 0.66, 1.50 if k < 3 else 2.12, 0.18 if k < 3 else 0.14)
			m.scale = Vector3.ONE * 1.25
			m.rotation = Vector3(-0.05, randf_range(-0.1, 0.1), randf_range(-0.08, 0.08))


## Magdeburg burned in May.
func _no_snow(b: MeshInstance3D) -> void:
	var none := StandardMaterial3D.new()
	none.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	none.albedo_color = Color(0, 0, 0, 0)
	for i in b.mesh.get_surface_count():
		match b.mesh.surface_get_material(i).resource_name:
			"snow": b.set_surface_override_material(i, Mats.surface("charred", 0.0))
			"ice_clear": b.set_surface_override_material(i, none)
