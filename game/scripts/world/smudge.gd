class_name Smudge
extends Node3D
## The custom that the twelve nights are named after. Between nine and six he puts one of each herb on the coals, carries the pan to four
## places in his house and sets it down again. Game.state.records: "smoked" counts the nights, "smoke_day" is the last of them.

const PAN := Vector3(0.55, 0.0, 2.35)
## [where he stands, what the smoke is for, what is offered, what he says].
const PLACES := [
	[Vector3(-1.9, 0, 0.9), Vector3(-2.6, 0, 2.2), "Smoke the bed", ["matthias", "The bed first. She holds her nose every time, and laughs."]],
	[Vector3(-2.7, 0, -1.7), Vector3(-3.4, 0, -2.5), "Smoke the spinning wheel", ["matthias", "Nobody has spun on this since Marta. The smoke goes round it all the same."]],
	[Vector3(2.0, 0, -1.7), Vector3(2.95, 0, -0.4), "Smoke the table", ["matthias", "Every place at the table. The empty ones most of all."]],
	[Vector3(0.0, 0, -2.3), Vector3(0.0, 0, -4.0), "Smoke the threshold", ["matthias", "And the door. Whatever is in here, out. Whatever is out there, stay there."]],
]
const BEGIN := ["matthias", "Juniper for the eyes, mugwort for sleep, resin for the dead. And the rose, because my mother said so."]
const DONE := [
	["matthias", "It smells like every winter I ever had."],
	["matthias", "My father did this with his hat off. I never asked him whom he was greeting."],
	["matthias", "Clean. As clean as smoke can make it."],
]
const LAST := ["marta", "Open the window a little, Matthias. It has to be able to leave."]

var story: Director
var _pan: Node3D
var _glow: OmniLight3D
var _threads: GPUParticles3D
var _done: Array[bool] = [false, false, false, false]
var _busy := false
var _spots := []
## The pan is in his hand and burns.
var _lit := false:
	set(on):
		_lit = on
		_threads.emitting = on
		_glow.visible = on
		_coals.visible = on
		if story and story.player:
			story.player.bears = on
var _coals: MeshInstance3D
var _t := 0.0


static func nights() -> int:
	return int(Game.state.records.get("smoked", 0))


## The day on which this night began.
static func _tonight() -> int:
	return Nights._day() - (1 if Town.hour() < Nights.TILL else 0)


static func smoked() -> bool:
	return int(Game.state.records.get("smoke_day", -1)) == _tonight()


static func missing() -> Array:
	return Herbs.KINDS.map(func(k: Array) -> String: return k[0]).filter(func(id: String) -> bool: return Game.count(id) < 1)


func _ready() -> void:
	_pan = Mats.prop("brass_pan_01")
	add_child(_pan)
	_pan.scale = Vector3.ONE * 1.35
	_coals = MeshInstance3D.new()
	_coals.mesh = Contest._drum(0.082, 0.008, 0.076, 20)
	_coals.position.y = 0.030
	_coals.material_override = Mats.surface("coals")
	_pan.add_child(_coals)
	_glow = OmniLight3D.new()
	_glow.light_color = Color("ff7a34")
	_glow.light_energy = 0.7
	_glow.omni_range = 2.6
	_glow.position.y = 0.22
	_pan.add_child(_glow)
	_threads = _smoke()
	add_child(_threads)
	_lit = false
	_rest()


static func _smoke() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 46
	p.lifetime = 4.2
	p.local_coords = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-4, -1, -4), Vector3(8, 6, 8))
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.emission_sphere_radius = 0.045
	m.direction = Vector3.UP
	m.spread = 10.0
	m.initial_velocity_min = 0.30
	m.initial_velocity_max = 0.55
	m.gravity = Vector3(0.02, 0.05, 0.0)
	m.damping_min = 0.05
	m.damping_max = 0.12
	m.angle_max = 360.0
	m.angular_velocity_min = -16.0
	m.angular_velocity_max = 16.0
	m.scale_min = 0.7
	m.scale_max = 1.3
	var c := CurveTexture.new()
	c.curve = Curve.new()
	c.curve.add_point(Vector2(0, 0.14))
	c.curve.add_point(Vector2(1, 1))
	m.scale_curve = c
	m.color_ramp = Mats.ramp([Color(0.55, 0.57, 0.62, 0.0), Color(0.55, 0.57, 0.62, 0.75), Color(0.48, 0.50, 0.56, 0.34), Color(0.45, 0.47, 0.52, 0.0)])
	p.process_material = m
	var q := QuadMesh.new()
	q.size = Vector2(0.75, 0.75)
	q.material = Mats.shader("wisp")
	p.draw_pass_1 = q
	return p


## Back on the floor beside the stove.
func _rest() -> void:
	_pan.global_transform = Transform3D(Basis(Vector3.UP, 0.7).scaled(Vector3.ONE * 1.35), Valley.HOME + PAN + Vector3.UP * 0.012)


func _exit_tree() -> void:
	if _lit:
		story.player.bears = false
		story.player.control = true
	if story:
		for s: Dictionary in _spots:
			story.spots.erase(s)


func _free_hands() -> bool:
	return Game.state.mission >= 1 and not _busy and not story.busy and story.offer.is_empty() and not story.player.fighting() and not (story.player.unarmed or story.player.small or story.player.hauls)


func _process(dt: float) -> void:
	if story == null:
		story = get_tree().get_first_node_in_group("director")
		if story == null or story.player == null:
			story = null
			return
		_offer()
	if not _lit:
		return
	var p := story.player
	if p.fighting() or p.state == "ride" or p.global_position.distance_to(Valley.HOME) > 9.0:
		# Out of the house, or something came in: the coals go out, and nothing is lost
		_lit = false
		_rest()
		return
	# Level, whatever the arm does, with the bowl ahead of the hand
	_t += dt
	var way := p.forward()
	var swing := sin(_t * 5.0) * 0.30 if _busy else sin(_t * 2.2) * 0.04
	p.person.offers(Vector3(0.02 + swing * 0.7, -0.24, 0.40))
	way = way.rotated(Vector3.UP, 0.25 + swing)
	var fist := p.person.hauling_hand()
	_pan.global_transform = Transform3D(Basis.looking_at(-way, Vector3.UP).scaled(Vector3.ONE * 1.35), fist + way * 0.41)
	_threads.global_position = _pan.global_position + Vector3.UP * 0.05


func _offer() -> void:
	var home := Valley.HOME
	_spots.append(story.spot(home + PAN, "Put the herbs on the coals", _begin, 1.5, func() -> bool: return not _lit and Nights.now() >= 0 and not smoked() and missing().is_empty() and _free_hands()))
	_spots.append(story.spot(home + PAN, "Look at the smoking pan", _look, 1.2, func() -> bool: return not _lit and (Nights.now() < 0 or smoked() or not missing().is_empty()) and _free_hands()))
	_spots.append(story.spot(home + PAN, "Set the pan down", _end, 1.9, func() -> bool: return _lit and not false in _done and _free_hands()))
	for i in PLACES.size():
		_spots.append(story.spot(home + PLACES[i][0], PLACES[i][2], _swing.bind(i), 1.4, func() -> bool: return _lit and not _done[i] and _free_hands()))


func _look() -> void:
	var lacks := missing()
	if not lacks.is_empty():
		story.hud.gain("It still wants " + ", ".join(lacks.map(func(id: String) -> String: return Rules.GOODS[id].name)), Look.DIM, "smudge")
	elif smoked():
		story.hud.gain("The house has been smoked tonight", Look.DIM, "smudge")
	else:
		story.hud.gain("After nine in the evening", Look.DIM, "smudge")


func _begin() -> void:
	story.player.act("pickup", 1.0, Valley.HOME + PAN)
	_busy = true
	await get_tree().create_timer(0.55, false).timeout
	_busy = false
	_done.fill(false)
	_lit = true
	Sound.play_at("ignite", story.player, -12.0, 1.3)
	if nights() == 0:
		story.bark(BEGIN[0], BEGIN[1])
	story.hud.gain("Carry the smoke to the bed, the wheel, the table and the door", Look.BONE, "smudge")


func _swing(i: int) -> void:
	var p := story.player
	_busy = true
	p.act("idle", 2.4, Valley.HOME + PLACES[i][1])
	Sound.play_at("ignite", p, -18.0, 0.7)
	# It stays in the room for a while
	var cloud := _smoke()
	cloud.one_shot = true
	cloud.explosiveness = 0.5
	cloud.lifetime = 7.0
	(cloud.process_material as ParticleProcessMaterial).emission_sphere_radius = 0.45
	(cloud.draw_pass_1 as QuadMesh).size = Vector2(1.5, 1.5)
	cloud.finished.connect(cloud.queue_free)
	add_child(cloud)
	cloud.global_position = Valley.HOME + (PLACES[i][0] + PLACES[i][1]) * 0.5 + Vector3.UP * 0.8
	cloud.emitting = true
	if nights() == 0:
		story.bark(PLACES[i][3][0], PLACES[i][3][1])
	await get_tree().create_timer(2.4, false).timeout
	_busy = false
	if _lit:
		_done[i] = true
		story.hud.gain("%d of %d" % [_done.count(true), PLACES.size()], Look.DIM, "smudge")


func _end() -> void:
	var p := story.player
	p.act("pickup", 1.0, Valley.HOME + PAN)
	_busy = true
	await get_tree().create_timer(0.5, false).timeout
	_busy = false
	_lit = false
	_rest()
	for k: Array in Herbs.KINDS:
		Game.state.goods[k[0]] = Game.count(k[0]) - 1
	Game.state.records["smoked"] = nights() + 1
	Game.state.records["smoke_day"] = _tonight()
	Game.state.meal["smoke"] = ["smoke", Rules.LASTS * 2.0]
	p.refresh()
	p.hp = p.max_hp
	Game.add_xp(40)
	Sound.play("name", -6.0)
	var n := nights()
	if n == Nights.ALL.size():
		Game.state.points += 2
		story.moment("deed", null, ["Twelve smoking nights", "Two skill points", 7.0, Look.BRASS, "smudge", "For twelve nights the house has smelled of resin. Nothing is under the bed, nothing is behind the stove, and nobody sits at the wheel."])
		story.bark(LAST[0], LAST[1])
	else:
		story.moment("deed", null, ["The house is smoked", "%d of %d nights" % [n, Nights.ALL.size()] if n < Nights.ALL.size() else "", 5.0, Look.BRASS, "smudge", "Until the smell has gone out of his coat, blows do less harm and wounds close sooner."])
		var d: Array = DONE[(n - 1) % DONE.size()]
		story.bark(d[0], d[1])
	story.main.wilds.save()
