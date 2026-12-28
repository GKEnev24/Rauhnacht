class_name Track
## What the compass follows, and the way there. Game.state.track: "" is the story, "task:mill" a task, "talk:rosa" somebody who
## is said to look for help, "mark" his own mark on the map, "camp", "fir" and "dog" what the book lists under those names, and
## "none" that he goes where he likes.

## Shorter than this he sees it for himself; longer ways are told stretch by stretch along the road.
const NEAR := 460.0
const STRETCH := 400.0
## Roads that end so near to another one are tied to it.
const TIE := 160.0

static var _net: AStar2D


## Whether he follows nothing at all. A chase and a march under masks lead him all the same: there the way is the task.
static func roams(story: Director) -> bool:
	return Game.state.track == "none" and not story.chasing and not story.quiet


## [where, what to do, icon, colour]; where is Vector3.INF when there is nothing to walk to.
static func aim(story: Director) -> Array:
	if Game.state.track == "none":
		return [Vector3.INF if roams(story) else story.hud.goal, "", "story", Color("e0402f")]
	var t: String = Game.state.track
	var folk: Folk = story.main.wilds.folk if story.main.wilds else null
	if folk and t != "" and Game.state.mission >= 1:
		var id := t.get_slice(":", 1)
		if t.begins_with("task:"):
			for q: Dictionary in Folk.open():
				if q.id == id:
					return [folk.target(q), Folk.steps(q)[Folk.step_of(id)].next, q.get("icon", "quests"), Color("e8d9a8"), folk.body(Folk.whom(q))]
		elif t.begins_with("talk:") and Folk.PEOPLE.has(id) and not folk.asks(id).is_empty():
			var at := folk.town.whereabouts(id)
			return [at if at != Vector3.INF else folk.home(id), "Speak with %s in %s" % [Director.NAMES[id], folk.village(id)[0]], "subtitles", Look.BONE, folk.body(id)]
		elif t == "mark" and not Game.state.marks.is_empty():
			var m: Array = Game.state.marks[-1]
			return [story.valley.terrain.ground(Vector3(m[0], 0, m[1])), "Your mark on the map", "flag", Look.FROST]
		elif t == "home":
			return [Valley.HOME, "The way home", "house", Color("e8b878")]
		elif t == "camp":
			var c := nearest_camp(story)
			if c != Vector3.INF:
				return [c, "Clear the nearest Percht camp", "camp", Color("c9583a")]
		elif t == "fir" and not Waysides.found("fir"):
			return [story.valley.terrain.ground(Vector3(Yule.FIR.x, 0, Yule.FIR.y)), "Cut the young fir behind the house", "fir", Color("a8c090")]
		elif t == "dog" and not Dog.ours():
			return [Dog.grave(), "Look for the dog by the grave", "paw", Color("c8a878")]
		# It is done, or it is gone
		Game.state.track = ""
	return [story.hud.goal, "", "story", Color("e0402f")]


static func nearest_camp(story: Director) -> Vector3:
	var best := Vector3.INF
	var least := INF
	for i in story.valley.land.camps.size():
		var c: Array = story.valley.land.camps[i]
		var at := Vector3(c[1], c[2], c[3])
		var d := at.distance_squared_to(story.player.global_position)
		if not i in Game.state.camps and d < least:
			least = d
			best = at
	return best


## All roads as one net: each has its own points, and its ends are tied to whatever road passes nearest.
static func _roads(story: Director) -> AStar2D:
	if _net:
		return _net
	_net = AStar2D.new()
	var lines: Array = story.valley.land.paths + story.valley.wide.plan.roads
	var of := []
	# Points by square, so that a road's end asks only its neighbours
	var squares := {}
	for l in lines.size():
		var row: Array = lines[l]
		var last := -1
		for i in row.size():
			if i % 2 == 1 and i < row.size() - 1:
				continue
			var id := of.size()
			_net.add_point(id, Vector2(row[i][0], row[i][-1]))
			of.append(l)
			squares.get_or_add(Vector2i((_net.get_point_position(id) / TIE).floor()), []).append(id)
			if last >= 0:
				_net.connect_points(last, id)
			last = id
	for id in of.size():
		if id > 0 and of[id - 1] == of[id] and id + 1 < of.size() and of[id + 1] == of[id]:
			continue
		var p := _net.get_point_position(id)
		# To the nearest point of every other road that comes close, or of the nearest one
		var near := {}
		var least := INF
		var who := -1
		var c := Vector2i((p / TIE).floor())
		var by := []
		for x in range(-1, 2):
			for z in range(-1, 2):
				by.append_array(squares.get(c + Vector2i(x, z), []))
		for o: int in by if by.any(func(q: int) -> bool: return of[q] != of[id]) else range(of.size()):
			if of[o] == of[id]:
				continue
			var d := p.distance_squared_to(_net.get_point_position(o))
			if d < TIE * TIE and d < near.get(of[o], [INF])[0]:
				near[of[o]] = [d, o]
			if d < least:
				least = d
				who = o
		if near.is_empty() and who >= 0:
			near[-1] = [least, who]
		for q: Array in near.values():
			_net.connect_points(id, q[1])
	return _net


## The way from one place to another: along the roads if that is no great detour, else straight.
static func way(story: Director, from: Vector3, to: Vector3) -> PackedVector2Array:
	var a := Vector2(from.x, from.z)
	var b := Vector2(to.x, to.z)
	var straight := PackedVector2Array([a, b])
	var far := a.distance_to(b)
	if far < NEAR:
		return straight
	var net := _roads(story)
	var p := net.get_point_path(net.get_closest_point(a), net.get_closest_point(b))
	if p.size() < 2:
		return straight
	# He may stand further along already than the point he is nearest to
	while p.size() > 2 and a.distance_to(p[1]) < p[0].distance_to(p[1]):
		p.remove_at(0)
	p.insert(0, a)
	p.append(b)
	return p if length(p) < far * 3.0 and a.distance_to(p[1]) < far * 0.6 else straight


static func length(p: PackedVector2Array) -> float:
	var sum := 0.0
	for i in p.size() - 1:
		sum += p[i].distance_to(p[i + 1])
	return sum


## The end of the first stretch: a point so far along the way. The last stretch may be longer, so that none is tiny.
static func stage(p: PackedVector2Array) -> Vector2:
	if length(p) < STRETCH * 1.5:
		return p[-1]
	var left := STRETCH
	for i in p.size() - 1:
		var d := p[i].distance_to(p[i + 1])
		if d >= left:
			return p[i].lerp(p[i + 1], left / d)
		left -= d
	return p[-1]
