class_name Bot
extends Node
## Plays the fights for the automated tests, at roughly the level of a careful human.
var p: Player
var skill := 0.7
var react := 0.0
var stats := {"parry": 0, "dodge": 0, "hit": 0, "exec": 0, "tech": 0}
var _hide := 0.0
var _seen := {}
var _go := 0.0
## Someone else is steering this frame.
var idle := false
func _physics_process(dt: float) -> void:
	if idle:
		idle = false
		return
	p.bot = {"on": true, "move": Vector2.ZERO}
	if not p.alive() or not p.control:
		return
	_go -= dt
	_hide -= dt
	p.bot.parry = _hide > 0.0
	if p.state == "guard" and _go <= 0.0:
		_go = 0.3
		if p.lock and randf() < 0.6:
			p.press_key("heavy" if p.flat_to(p.lock) > 4.0 else "light"); stats.tech += 1
			return
	if p.state == "attack" and p.move.has("chain") and p.stamina > 45.0 and _go <= 0.0 and randf() < 0.06:
		p.press_key("heavy"); stats.tech += 1
		_go = 0.4
		return
	var foes := get_tree().get_nodes_in_group("fighters").filter(func(f: Fighter) -> bool: return f.team == 1 and f.alive() and f.visible and p.global_position.distance_to(f.global_position) < 40.0)
	if foes.is_empty():
		p.lock = null
		return
	foes.sort_custom(func(x: Foe, y: Foe) -> bool: return p.flat_to(x) - (30.0 if x.state == "broken" else 0.0) < p.flat_to(y) - (30.0 if y.state == "broken" else 0.0))
	if p.lock == null or not foes.has(p.lock) or p.flat_to(foes[0]) + 2.0 < p.flat_to(p.lock):
		p.lock = foes[0]
	var f: Foe = p.lock
	var d := p.flat_to(f)
	# Defence: answer the soonest incoming blow
	for o: Foe in foes:
		if o.state == "attack" and o._hit.size() and p.flat_to(o) < 5.5:
			var left: float = (o._hit[0] - o.t) / maxf(o.move.wind, 0.1) + maxf(o._aim_t, 0.0)
			var id := [o, o.move.anim]
			if left < 0.20 and left > 0.0 and not _seen.has(id):
				_seen[id] = true
				if randf() < skill:
					if o.move.get("hard", false) or o.move.has("special") or p.stamina < 12.0 or randf() < 0.35:
						p.press_key("dodge"); stats.dodge += 1
						p.bot.move = Vector2(1 if randf() < 0.5 else -1, -0.3)
					else:
						p.press_key("parry"); stats.parry += 1
						_hide = 0.9 if randf() < 0.3 else 0.0
				return
		elif _seen.has([o, o.move.get("anim", "")]):
			_seen.erase([o, o.move.anim])
	if p.hp < p.max_hp * 0.42 and p.flasks > 0 and (d > 4.5 or f.state in ["stagger", "broken"]):
		p.press_key("heal")
		return
	if p.hp < p.max_hp * 0.42 and p.flasks > 0:
		p.bot.move = Vector2(0, 1)
		p.bot.sprint = true
		return
	if p.wrath >= 45.0 and Game.state.abilities.size() > 0 and _go <= 0.0:
		p.press_key("ability_%d" % (1 + randi() % Game.state.abilities.size()))
		_go = 1.0
		return
	if d > 2.4 + f.radius and p.broken_near() != f:
		p.bot.move = Vector2(0, -1)
		if f.target != p or not f._sees():
			var way := Basis(Vector3.UP, -p.yaw) * (Paths.toward(p.global_position, f.global_position) - p.global_position)
			p.bot.move = Vector2(way.x, way.z).normalized()
		p.bot.sprint = d > 9.0
	elif f.state == "broken":
		p.press_key("light"); stats.exec += 1
	elif _go <= 0.0 and p.stamina > 26.0 and (not f.state == "attack" or f.t > f._hit[1]):
		p.press_key("light" if randf() < 0.85 else "heavy"); stats.hit += 1
		_go = 0.22
	elif p.stamina < 20.0:
		p.bot.move = Vector2(0.6, 0.8)
