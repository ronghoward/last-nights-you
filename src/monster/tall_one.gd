class_name TallOne
extends Node3D
## The Tall One in the world: it arrives, hears, sees, moves along NavGraph
## routes (doors, ladders, ramps, vents, drops), checks hideouts and catches
## (monster rules SP, H, V, C, HD, VM). Its mind is MonsterBrain; its body TallBody.

signal caught_player(player_id: int)
## It has opened a hideout's lid and is breathing at the hole (HD2): the hideout
## shows it, and the fingers stay for the week (HD4).
signal hideout_checking(hideout_id: int)

const ARRIVE := 20.0
const GENTLE_ARRIVE := 35.0
const CLIMB := 1.8
const CRAWL := 1.4
const DROP := 7.0
const REACH := 1.6
const VENT_REACH := 1.2
const CATCH_ANGLE := deg_to_rad(70.0)
const GRACE := 3.0
const HEAD := 2.6
const REPLAN := 1.5
const CHECK_RANGE := 4.0
const CHECK_TIME := 2.5
const CHECK_EVERY := 40.0
const HIDE_MEMORY := 30.0
## Seconds after it last saw you that it still sees you slip into a hideout.
const SAW_HIDE := 1.5
## It never sees from lower than this in the open, even running on all fours.
const EYE_LEAST := 1.7
## A duct starts this far along a vent's path: before it, the path is still floor.
const DUCT_LIP := 0.9
## It knows you went into a vent if it saw you this recently.
const SAW_YOU_ENTER := 2.5
## You are safe from a grab at the grate for this long after climbing in.
const GRATE_GRACE := 1.5
## Seconds between idle acts.
const ACT_EVERY := Vector2(8.0, 17.0)
## Riding a waterpark slide (CR14 M1-M4): how fast, how close it must be in
## the tube to take you, and how far below the tube's centre its feet are.
const RIDE := 7.5
## How long the Screamer's scream holds its jaw open (CR16), the length of the wail.
const WAIL_FOR := 2.4
const SLIDE_REACH := 1.6
const RIDE_LOW := 0.6

var nav: NavGraph
var layout: HouseLayout
var memory: HabitMemory
var log := RouteLog.new()
var brain: MonsterBrain
var body := TallBody.new()
var gentle := false
var present := false
## Co-op guest (A1): the guest never runs the brain. Night sets this and drives
## the body from MONSTER_STATE; _physics_process stands down entirely.
var remote := false
var yaw := 0.0
## {id: {pos, eye, flags, yaw, beam, hideout_pos (or INF), grace}} from Night each tick.
var targets: Dictionary = {}
var time := 0.0
## True while it sees player 0 (NightStats unseen-near time, rule I2).
var sees_player := false

var _rng := RandomNumberGenerator.new()
var _noises: Array[Dictionary] = []
var _route := PackedVector3Array()
var _step := 0
var _routed_to := Vector3.INF
var _stuck_time := 0.0
var _stuck_from := Vector3.ZERO
var _replans := 0
var _hide_heard := {}
var _checking := -1
var _check_time := 0.0
var _last_check := -CHECK_EVERY
var _checked: Dictionary[int, bool] = {}
var _crawling := false
var _dropping := false
var _landing := false
var _landing_for := 0.0
var _checking_spot := Vector3.INF
var _step_sound := 0.0
var _scrape_sound := 0.0
var _breath: AudioStreamPlayer3D
var _crack_at := -1.0
## The Screamer's jaw hangs wide until then (CR16).
var _wail_until := -1.0
## Player ids it saw this tick, for NightStats unseen-near time.
var _seen_ids: Dictionary = {}
## Idle acts are for show, so they draw from their own dice and leave the
## seeded ones (routes, arrivals) as they were.
var _show := RandomNumberGenerator.new()
var _act_in := 6.0
## Whom it follows through a vent, or -1 (CR10 G10); when it last saw each
## player, and when each went into a vent.
var _following := -1
var _saw_at := {}
var _vent_since := {}
var _slide_since := {}
## Riding a slide right now (CR14).
var _riding := false
var _step_quiet := 0


func setup(new_nav: NavGraph, new_layout: HouseLayout, new_memory: HabitMemory, is_gentle: bool, seed_value: int) -> void:
	nav = new_nav
	layout = new_layout
	memory = new_memory if new_memory else HabitMemory.new()
	gentle = is_gentle
	brain = MonsterBrain.new(seed_value)
	brain.gentle = gentle
	_rng.seed = seed_value
	_show.seed = seed_value + 1
	# Each map has its own monster, and the Screamer takes every third night;
	# host and guest both pick it by night (CR13 H3, H6, CR16).
	body.use_model(TallBody.model_for_night(layout.night))
	body.beat.connect(_on_beat)
	add_child(body)
	visible = false


## A noise a player made: Night forwards every Player.noise_made here.
func hear(player_id: int, kind: StringName, at: Vector3, loudness: float) -> void:
	_noises.append({"player_id": player_id, "kind": kind, "at": at, "loudness": loudness})


func set_targets(new_targets: Dictionary) -> void:
	targets = new_targets


## How much pressure it puts on someone at `pos`, 0 to 1 (Hud heartbeat).
func pressure_on(pos: Vector3) -> float:
	if not present:
		return 0.0
	var close := 1.0 - clampf(pos.distance_to(position) / 20.0, 0.0, 1.0)
	var hunting := 1.0 if brain.state in [MonsterBrain.State.CHASE, MonsterBrain.State.CUT_OFF] else 0.5
	return clampf(close * hunting + brain.alert * 0.3, 0.0, 1.0)


func head_position() -> Vector3:
	return body.head_position() if body.is_inside_tree() else position + Vector3(0, HEAD, 0)


## Where it sees from (CR10 G9): its head, but never from below furniture
## height in the open just because it has dropped to its hands.
func eye_position() -> Vector3:
	var eye := head_position()
	if not _crawling:
		eye.y = maxf(eye.y, position.y + EYE_LEAST)
	return eye


func _physics_process(delta: float) -> void:
	# The co-op guest renders this body from MONSTER_STATE and never simulates
	# it (A1): no senses, no brain, no catching - Night drives the pose itself.
	if remote:
		return
	time += delta
	for id: int in targets:
		log.sample(id, time, targets[id].pos, targets[id].flags)
	if not present:
		if time >= (GENTLE_ARRIVE if gentle else ARRIVE):
			_arrive()
		_noises.clear()
		return
	var senses := _sense()
	sees_player = _seen_ids.has(0)
	var before := brain.state
	brain.update(delta, senses)
	if brain.state != before:
		_on_state(before)
	_choose_act(delta)
	_plan()
	_act(delta)
	_check_hideouts(delta)
	_try_catch()
	_sounds(delta)
	_animate(delta)


## Arrives in the open room farthest by route from every player, on another floor if it can (SP3).
func _arrive() -> void:
	var best := Vector3.ZERO
	var best_score := -1.0
	var their_floors := {}
	for id: int in targets:
		their_floors[HouseLayout.level_at((targets[id].pos as Vector3).y)] = true
	for room in layout.open_rooms(nav.size):
		var spot := _free_point(HouseLayout.room_centre(room))
		if spot == Vector3.INF:
			continue
		var score := INF
		for id: int in targets:
			score = minf(score, spot.distance_to(targets[id].pos))
		score += 0.0 if their_floors.has(room.z) else 30.0
		if score > best_score and _rng.randf() < 0.6:
			best_score = score
			best = spot
	position = best
	present = true
	visible = true
	Sound.play(&"scream", -24.0, 0.7)


func _sense() -> Dictionary:
	var heard: Array = []
	var listening := brain.state == MonsterBrain.State.LISTEN
	for noise in _noises:
		var at: Vector3 = noise.at
		var straight := at.distance_to(position)
		# It knows where you hid only if it saw you go in or heard the lid: a
		# hideout entered out of its sight and hearing stays safe.
		var saw_go_in: bool = noise.kind == &"hide" and time - float(_saw_at.get(noise.player_id, -INF)) < SAW_HIDE
		if saw_go_in:
			_hide_heard[noise.player_id] = {"at": at, "time": time}
		if straight > noise.loudness * Senses.HEAR * Senses.LISTEN_BONUS * 2.0:
			continue
		var target: Dictionary = targets.get(noise.player_id, {})
		var flags: int = target.get("flags", 0)
		var hiding: bool = (flags & Player.HIDDEN_FLAG) != 0 and noise.kind != &"hide"
		var in_vent := (flags & Player.VENT_FLAG) != 0
		var route := nav.route_distance(position, at, true)
		var strength := Senses.hearing(position, at, noise.loudness, route, hiding, listening, in_vent)
		if strength > 0.0:
			heard.append({"player_id": noise.player_id, "at": at, "strength": strength, "kind": noise.kind})
			if noise.kind == &"hide":
				_hide_heard[noise.player_id] = {"at": at, "time": time}
	_noises.clear()
	var seen: Array = []
	var beam_seen := {}
	var dazzled := -1
	var eye := eye_position()
	var my_duct := duct_at(position)
	for id: int in targets:
		var target: Dictionary = targets[id]
		var flags: int = target.flags
		var their_eye: Vector3 = target.eye
		var hidden := (flags & Player.HIDDEN_FLAG) != 0
		var moving := (flags & Player.RUN_FLAG) != 0
		var strength := 0.0
		if (flags & Player.SLIDE_FLAG) != 0:
			# In a tube nobody sees you; it knows only if it saw you get in (CR14 M1).
			if _knows_in_slide(id, target):
				strength = 1.0
		else:
			_slide_since.erase(id)
			if not hidden and their_eye.distance_to(eye) <= Senses.LIT_RANGE * 1.3:
				strength = Senses.sight(eye, yaw, their_eye, _clear(eye, their_eye), (flags & Player.CROUCH_FLAG) != 0, moving, false, false)
			if strength > 0.0:
				_saw_at[id] = time
			if _knows_in_vent(id, target, my_duct):
				strength = 1.0
		if strength > 0.0:
			var look := Vector3(sin(float(target.yaw) + PI), 0, cos(float(target.yaw) + PI))
			var to_me := (eye - their_eye) * Vector3(1, 0, 1)
			seen.append({"player_id": id, "pos": target.pos, "strength": strength, "distance": their_eye.distance_to(eye),
				"facing": look.angle_to(to_me.normalized()) if to_me.length() > 0.01 else 0.0})
		var beam: Dictionary = target.get("beam", {})
		if beam.get("lit", false):
			if Senses.beam_on_face(beam, eye) and _clear(beam.origin, eye):
				dazzled = id
			elif beam_seen.is_empty():
				var points := Senses.beam_points(beam)
				for i in range(0, points.size(), 3):
					var to := points[i] - eye
					if to.length() <= Senses.BEAM_RANGE and Senses.in_view(yaw, to) and _clear(eye, points[i]):
						beam_seen = {"player_id": id, "origin": beam.origin}
						break
	var senses := {"heard": heard, "seen": seen, "beam_seen": beam_seen, "beam_on_face": dazzled, "pos": position,
		"arrived": _route.is_empty() or _step >= _route.size()}
	_seen_ids = {}
	for entry: Dictionary in seen:
		_seen_ids[int(entry.player_id)] = true
	senses.roam_goal = _roam_goal()
	senses.search_spot = _free_point(brain.last_known + Vector3(_rng.randf_range(-4.0, 4.0), 0, _rng.randf_range(-4.0, 4.0))) if brain.last_known != Vector3.INF else senses.roam_goal
	senses.intercept = _intercept()
	senses.ambush_spot = _ambush_spot()
	return senses


## Whether it knows this player is in a vent (VM3, CR10 G10): it saw them go
## in while after them, or it is in the same duct. It keeps knowing until they
## are out again.
func _knows_in_vent(id: int, target: Dictionary, my_duct: Dictionary) -> bool:
	if (int(target.flags) & Player.VENT_FLAG) == 0:
		_vent_since.erase(id)
		if _following == id:
			# Out of the other end: it knows which way you went.
			_following = -1
			_saw_at[id] = time
			brain.last_known = target.pos
		return false
	if not _vent_since.has(id):
		_vent_since[id] = time
	var after := brain.target_id == id and brain.state in [MonsterBrain.State.CHASE, MonsterBrain.State.CUT_OFF, MonsterBrain.State.STALK]
	if after and float(_vent_since[id]) - float(_saw_at.get(id, -INF)) < SAW_YOU_ENTER:
		_following = id
	elif not my_duct.is_empty() and _same_duct(my_duct, duct_at(target.pos, true)):
		_following = id
	elif not after and _following == id:
		_following = -1
	return _following == id


## Whether it knows this player is in a slide (CR14 M1): it saw them get in
## while after them, or it is riding the same one.
func _knows_in_slide(id: int, target: Dictionary) -> bool:
	if not _slide_since.has(id):
		_slide_since[id] = time
	var after := brain.target_id == id and brain.state in [MonsterBrain.State.CHASE, MonsterBrain.State.CUT_OFF, MonsterBrain.State.STALK]
	var mine := slide_here(position)
	var theirs := slide_here(target.pos, true)
	if after and float(_slide_since[id]) - float(_saw_at.get(id, -INF)) < SAW_YOU_ENTER:
		_following = id
	elif not mine.is_empty() and not theirs.is_empty() and int(mine.slide.id) == int(theirs.slide.id):
		_following = id
	elif not after and _following == id:
		_following = -1
	return _following == id


## The slide a body is in, {slide, s}, or {}. A player's feet ride below the tube's centre.
func slide_here(at: Vector3, player := false) -> Dictionary:
	if layout == null or layout.slides.is_empty():
		return {}
	return layout.slide_at(at + Vector3(0, Player.RIDE_LOW if player else 0.0, 0), 0.9 if player else 0.45)


func _clear(from: Vector3, to: Vector3) -> bool:
	if not is_inside_tree():
		return true
	var query := PhysicsRayQueryParameters3D.create(from, to, 1)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## Where to wander: a room you favour (memory), or anywhere, near your floor on night 1.
func _roam_goal() -> Vector3:
	var rooms := memory.places_to_check(8)
	var room: Vector3i
	if not rooms.is_empty() and _rng.randf() < 0.7:
		room = rooms[_rng.randi_range(0, rooms.size() - 1)]
	else:
		var open := layout.open_rooms(nav.size)
		room = open[_rng.randi_range(0, open.size() - 1)]
	if not HouseLayout.is_open(room, nav.size):
		room = HouseLayout.room_at(position)
	var spot := _free_point(HouseLayout.room_centre(room))
	return spot if spot != Vector3.INF else position


## Where it will cut the target off (CU): 6-12 m along the target's heading,
## or at its next link, its key room or the Waking Door - whichever it can
## reach by a route that does not pass through the target itself.
func _intercept() -> Vector3:
	var target: Dictionary = targets.get(brain.target_id, {})
	if target.is_empty():
		return Vector3.INF
	var pos: Vector3 = target.pos
	var spots: Array[Vector3] = []
	var look := Vector3(sin(float(target.yaw) + PI), 0, cos(float(target.yaw) + PI))
	for ahead: float in [8.0, 6.0, 10.0, 12.0]:
		var spot := _free_point(pos + look * ahead)
		if spot != Vector3.INF:
			spots.append(spot)
	var link: Dictionary = nav.next_link(pos, pos + look * 12.0)
	if not link.is_empty():
		var top: Vector3 = link.b if (link.b as Vector3).y > pos.y else link.a
		if nav.is_free(top):
			spots.append(top)
	for room: Vector3i in memory.key_rooms:
		var centre := HouseLayout.room_centre(room)
		var spot := _free_point(centre)
		if spot != Vector3.INF:
			spots.append(spot)
	if layout.exit_room.z > HouseLayout.level_at(pos.y):
		var door := _free_point(layout.exit_point())
		if door != Vector3.INF:
			spots.append(door)
	# The closest that a route reaches without walking through the target.
	var best := Vector3.INF
	var best_cost := INF
	for spot in spots:
		var route := nav.path(position, spot)
		if route.is_empty():
			continue
		var cost := nav.route_distance(position, spot)
		var through := false
		for point in route:
			if (point as Vector3).distance_to(pos) < 1.5:
				through = true
				break
		if not through and cost < best_cost:
			best_cost = cost
			best = spot
	return best


## Where it will lie in wait (AM): the end of a link or vent you have used on
## two or more nights, where the target is likely to come out or past.
func _ambush_spot() -> Vector3:
	var best := Vector3.INF
	var best_cost := INF
	for link in nav.links():
		if int(link.id) not in memory.favourite_links():
			continue
		for end: Vector3 in [link.a as Vector3, link.b as Vector3]:
			if end.distance_to(position) > 25.0 or not nav.is_free(end):
				continue
			var cost := nav.route_distance(position, end)
			if cost < best_cost and cost < INF:
				best_cost = cost
				best = end
	return best


func _free_point(around: Vector3) -> Vector3:
	for attempt in 8:
		var spot := around + Vector3(_rng.randf_range(-1.5, 1.5), 0, _rng.randf_range(-1.5, 1.5)) * attempt * 0.5
		spot.y = HouseLayout.floor_y(HouseLayout.level_at(around.y))
		if nav.is_free(spot) and not nav.is_over_gap(spot):
			return spot
	return Vector3.INF


func _on_state(before: MonsterBrain.State) -> void:
	_routed_to = Vector3.INF
	if brain.state == MonsterBrain.State.FROZEN:
		Sound.play_at(&"wake", head_position(), -4.0)
	elif brain.state == MonsterBrain.State.CHASE and before != MonsterBrain.State.CUT_OFF:
		if body.kind == &"screamer":
			# It screams when it finds you: loud, long, and the whole house hears it.
			Sound.play_at(&"wail", head_position(), 0.0)
			_wail_until = time + WAIL_FOR
		else:
			Sound.play_at(&"caught", head_position(), -6.0)
	# Sharp moves crack the joints: the start of a chase, a spring from an ambush.
	if brain.state == MonsterBrain.State.CHASE and before in [MonsterBrain.State.STALK, MonsterBrain.State.AMBUSH, MonsterBrain.State.SEARCH]:
		_crack_at = time + _rng.randf_range(0.05, 0.25)


func _plan() -> void:
	var goal := brain.goal
	if goal == Vector3.INF or brain.speed() <= 0.0:
		return
	if _routed_to != Vector3.INF and goal.distance_to(_routed_to) < REPLAN and _step < _route.size():
		return
	var drops := brain.state in [MonsterBrain.State.CHASE, MonsterBrain.State.CUT_OFF, MonsterBrain.State.AMBUSH]
	_route = _route_to(goal, drops)
	_step = 1 if _route.size() > 1 else 0
	_routed_to = goal


## A route to `goal`, which may lie inside a duct, from where it is, which may
## be inside one too: out by the better end, over the floor, in by the better end.
func _route_to(goal: Vector3, drops: bool) -> PackedVector3Array:
	if not layout.slides.is_empty():
		var by_slide := _route_by_slide(goal, drops)
		if not by_slide.is_empty():
			return by_slide
	var mine := duct_at(position)
	var theirs := duct_at(goal)
	if mine.is_empty() and theirs.is_empty():
		return nav.path(position, goal, drops)
	if _same_duct(mine, theirs):
		return _through(mine.vent, mine.s, theirs.s)
	var best := INF
	var out_s := 0.0
	var in_s := 0.0
	for leave_s: float in ([0.0, mine.length] if not mine.is_empty() else [0.0]):
		for enter_s: float in ([0.0, theirs.length] if not theirs.is_empty() else [0.0]):
			var from := position if mine.is_empty() else Player.vent_point(mine.vent.path, leave_s)[0]
			var to := goal if theirs.is_empty() else Player.vent_point(theirs.vent.path, enter_s)[0]
			var cost := nav.route_distance(from, to, drops)
			if not mine.is_empty():
				cost += absf(float(mine.s) - leave_s) * NavGraph.CRAWL_COST
			if not theirs.is_empty():
				cost += absf(float(theirs.s) - enter_s) * NavGraph.CRAWL_COST
			if cost < best:
				best = cost
				out_s = leave_s
				in_s = enter_s
	if best == INF:
		return PackedVector3Array()
	var route := PackedVector3Array()
	var start := position
	if not mine.is_empty():
		route.append_array(_through(mine.vent, mine.s, out_s))
		start = route[route.size() - 1]
	var finish := goal if theirs.is_empty() else Player.vent_point(theirs.vent.path, in_s)[0]
	route.append_array(nav.path(start, finish, drops))
	if not theirs.is_empty():
		route.append_array(_through(theirs.vent, in_s, theirs.s))
	return route


## A route when it, or the goal, is in a slide (CR14): in a tube there is no
## way but down (or back up past a clog); into a tube only by its mouth, and
## never into the broken one. Empty when no slide is involved.
func _route_by_slide(goal: Vector3, drops: bool) -> PackedVector3Array:
	var mine := slide_here(position)
	var theirs := slide_here(goal, true)
	if mine.is_empty() and theirs.is_empty():
		return PackedVector3Array()
	var route := PackedVector3Array()
	if not mine.is_empty():
		var slide: Dictionary = mine.slide
		var jam: float = slide.get("jam_s", -1.0)
		if not theirs.is_empty() and int(theirs.slide.id) == int(slide.id) and float(theirs.s) >= float(mine.s):
			return _down(slide, mine.s, theirs.s)
		if jam >= 0.0 and float(mine.s) <= jam:
			# Wedged: back up and out of the mouth.
			route = _down(slide, mine.s, 0.0)
			route.append(WaterHall.mouth(slide))
		else:
			route = _down(slide, mine.s, slide.end_s)
			route.append(WaterHall.landing(slide))
		var from := route[route.size() - 1]
		route.append_array(nav.path(from, goal if theirs.is_empty() else WaterHall.mouth(theirs.slide), drops))
		return route
	var their_slide: Dictionary = theirs.slide
	var mouth := WaterHall.mouth(their_slide)
	route = nav.path(position, mouth, drops)
	if route.is_empty() and position.distance_to(mouth) > 1.5:
		return PackedVector3Array([position])
	if their_slide.kind == WaterHall.BROKEN:
		return route
	route.append_array(_down(their_slide, 0.0, theirs.s))
	return route


## The path points of a slide between two distances down it, in that order.
static func _down(slide: Dictionary, from_s: float, to_s: float) -> PackedVector3Array:
	return _through({"path": slide.path}, from_s, to_s)


## The points along a vent from one distance on its path to another.
static func _through(vent: Dictionary, from_s: float, to_s: float) -> PackedVector3Array:
	var path: PackedVector3Array = vent.path
	var corners := PackedVector3Array()
	var s := 0.0
	for i in path.size():
		if i > 0:
			s += path[i].distance_to(path[i - 1])
		if s > minf(from_s, to_s) + 0.01 and s < maxf(from_s, to_s) - 0.01:
			corners.append(path[i])
	if to_s < from_s:
		corners.reverse()
	var points := PackedVector3Array([Player.vent_point(path, from_s)[0]])
	points.append_array(corners)
	points.append(Player.vent_point(path, to_s)[0])
	return points


## The duct a point lies in: {vent, s, length}, s metres along its path, or {}.
## `to_the_grate` counts the stretch of floor before each grate as well.
func duct_at(at: Vector3, to_the_grate := false) -> Dictionary:
	var best := {}
	var nearest := 0.8 if to_the_grate else 0.25
	for vent: Dictionary in layout.vent_rooms.get(HouseLayout.room_at(at), []):
		if vent.stage > nav.size:
			continue
		var path: PackedVector3Array = vent.path
		var length := HouseLayout.vent_length(vent)
		var s := 0.0
		for i in range(1, path.size()):
			var piece := path[i].distance_to(path[i - 1])
			var on := Geometry3D.get_closest_point_to_segment(at, path[i - 1], path[i])
			var along := s + on.distance_to(path[i - 1])
			if on.distance_to(at) < nearest and (to_the_grate or (along > DUCT_LIP and along < length - DUCT_LIP)):
				nearest = on.distance_to(at)
				best = {"vent": vent, "s": along, "length": length}
			s += piece
	return best


static func _same_duct(a: Dictionary, b: Dictionary) -> bool:
	return not a.is_empty() and not b.is_empty() and int(a.vent.id) == int(b.vent.id)


## Whether it is in the metal with someone at `pos` (the prompt says so).
func shares_duct(pos: Vector3) -> bool:
	return present and _same_duct(duct_at(position), duct_at(pos, true))


## Idle acts (CR10 G5): now and then, with nobody noticed, it stops to sniff
## about, peer round, twitch, stretch or rake a wall. Noticing ends it at once.
func _choose_act(delta: float) -> void:
	var calm := brain.state in [MonsterBrain.State.ROAM, MonsterBrain.State.SEARCH, MonsterBrain.State.LISTEN, MonsterBrain.State.AMBUSH] \
		and brain.alert < 0.35 and _checking < 0 and not _crawling and not _dropping and not _landing and not _on_link()
	if not calm:
		if body.act != &"":
			body.stop_act()
		return
	if body.act != &"":
		return
	_act_in -= delta
	if _act_in > 0.0:
		return
	_act_in = _show.randf_range(ACT_EVERY.x, ACT_EVERY.y)
	var side := -1.0 if _show.randf() < 0.5 else 1.0
	var wall := body.wall_side()
	var choices: Array[StringName] = [&"sniff", &"peek", &"twitch", &"stretch"]
	match brain.state:
		MonsterBrain.State.SEARCH:
			choices = [&"sniff", &"sniff", &"peek", &"twitch"]
		MonsterBrain.State.AMBUSH:
			choices = [&"peek", &"peek", &"twitch"]
	if wall != 0.0 and brain.state != MonsterBrain.State.AMBUSH:
		choices.append_array([&"scratch", &"scratch", &"scratch"])
	var chosen: StringName = choices[_show.randi_range(0, choices.size() - 1)]
	body.start_act(chosen, wall if chosen == &"scratch" else side)


## The body's own moments, heard: footfalls, cracks, sniffs and claws.
func _on_beat(kind: StringName) -> void:
	if not visible or not is_inside_tree():
		return
	match kind:
		&"step":
			if Time.get_ticks_msec() - _step_quiet < 100 or body.stance in [&"crawl", &"climb"]:
				return
			_step_quiet = Time.get_ticks_msec()
			Sound.play_at(&"wet_step", position, -11.0 if body.stance == &"run" else -14.0)
		&"crack":
			Sound.play_at(&"joint_crack", head_position(), -12.0)
		&"sniff":
			Sound.play_at(&"sniff", head_position(), -9.0)
		&"scrape":
			Sound.play_at(&"claw_scrape", position, -15.0)


## Walks the route: climbs, crawls and drops where the route leaves the floor.
func _act(delta: float) -> void:
	if body.act != &"":
		# Busy with an act: it stands where it is, and is not stuck.
		_stuck_time = 0.0
		_stuck_from = position
		return
	var speed := brain.speed()
	var moved := 0.0
	var left := delta
	var was_crawling := _crawling
	var was_riding := _riding
	_crawling = false
	_dropping = false
	_riding = false
	while _step < _route.size() and speed > 0.0 and left > 0.0:
		var next := _route[_step]
		var to := next - position
		var pace := speed
		if not layout.slides.is_empty() and not slide_here(next).is_empty() and not slide_here(position).is_empty():
			# Down a slide head first, as fast as the water takes it (CR14 M4).
			pace = RIDE * (MonsterBrain.GENTLE_SPEED if gentle else 1.0)
			_riding = true
		elif _is_duct(position) or _is_duct(next):
			pace = CRAWL * (MonsterBrain.GENTLE_SPEED if gentle else 1.0)
			_crawling = true
		elif absf(to.y) > 0.3:
			pace = DROP if to.y < -1.0 and _is_drop(next) else CLIMB
			if to.y < -1.0 and _is_drop(next):
				_dropping = true
		var reach := pace * left
		if Vector2(to.x, to.z).length() > 0.05:
			yaw = lerp_angle(yaw, atan2(to.x, to.z), 1.0 - exp(-delta * 8.0))
		if to.length() <= reach:
			position = next
			moved += to.length()
			left -= to.length() / pace
			_step += 1
		else:
			position += to.normalized() * reach
			moved += reach
			left = 0.0
	body.moved = moved
	if _riding and not was_riding:
		Sound.play_at(&"slide_kick", position, -4.0, true)
		if _following >= 0:
			Sound.play_at(&"rasp", position, -6.0)
	elif was_riding and not _riding:
		Sound.play_at(&"splash", position, -2.0)
	if _crawling and not was_crawling:
		# The grate swings: from inside, that is the sound to dread.
		Sound.play_at(&"grate", position, -5.0)
		if _following >= 0:
			Sound.play_at(&"rasp", position, -8.0)
	# Never stuck (SP5): re-plan, and in the end slip ahead unseen.
	_stuck_time += delta
	if _stuck_time >= 3.0:
		if position.distance_to(_stuck_from) < 0.3 and _step < _route.size():
			_replans += 1
			_routed_to = Vector3.INF
			if _replans >= 3 and not _watched():
				position = _route[mini(_step, _route.size() - 1)]
				_replans = 0
		else:
			_replans = 0
		_stuck_time = 0.0
		_stuck_from = position
	# In a duct the sheet metal booms; elsewhere the footfalls come from the body.
	_step_sound -= moved
	if _crawling and _step_sound <= 0.0 and moved > 0.0:
		_step_sound = 0.7
		Sound.play_at(&"vent_bang", position, -10.0)
	# The claws drag and scrape where the floor is hard, between the footfalls.
	if not _crawling and brain.state in [MonsterBrain.State.STALK, MonsterBrain.State.CHASE, MonsterBrain.State.CUT_OFF]:
		_scrape_sound -= moved
		if _scrape_sound <= 0.0:
			_scrape_sound = _rng.randf_range(0.9, 1.7)
			Sound.play_at(&"claw_scrape", position, -16.0)
	# It lands in a crouch when a drop leg ends, and its joints crack as it
	# straightens out of the crouch.
	if _dropping and _step >= _route.size() and moved > 0.0 and not _is_duct(position):
		_dropping = false
		_landing = true
		_landing_for = 0.6
		_crack_at = time + 0.5
		Sound.play_at(&"land", position, -10.0)


func _is_duct(at: Vector3) -> bool:
	return not duct_at(at).is_empty()


func _is_drop(at: Vector3) -> bool:
	return nav.is_free(at) and not _is_duct(at)


func _watched() -> bool:
	for id: int in targets:
		var their_eye: Vector3 = targets[id].eye
		if their_eye.distance_to(position) < 20.0 and _clear(their_eye, head_position()):
			return true
	return false


## Hideout checks (HD1-HD5): breathing, scraping for 2.5 s, then it opens it.
func _check_hideouts(delta: float) -> void:
	if _checking >= 0:
		_check_time += delta
		var target: Dictionary = targets.get(_checking, {})
		if target.is_empty() or (int(target.flags) & Player.HIDDEN_FLAG) == 0:
			_checking = -1
			return
		if _check_time >= CHECK_TIME:
			var id := _checking
			_checking = -1
			caught_player.emit(id)
			_after_catch()
		return
	if time - _last_check < CHECK_EVERY:
		return
	for id: int in targets:
		var target: Dictionary = targets[id]
		var spot: Vector3 = target.get("hideout_pos", Vector3.INF)
		if spot == Vector3.INF or spot.distance_to(position) > CHECK_RANGE:
			continue
		var heard: Dictionary = _hide_heard.get(id, {})
		var recent := not heard.is_empty() and time - float(heard.time) < HIDE_MEMORY and (heard.at as Vector3).distance_to(spot) < 2.0
		# A hiding place you used on other nights it looks in only while it is hunting you.
		var hunting := brain.state in [MonsterBrain.State.INVESTIGATE, MonsterBrain.State.SEARCH, MonsterBrain.State.STALK, MonsterBrain.State.CHASE, MonsterBrain.State.CUT_OFF]
		var remembered := hunting and int(target.get("hideout_id", -1)) in memory.hideouts_used and not _checked.has(int(target.get("hideout_id", -1)))
		if recent or remembered:
			var hideout_id: int = int(target.get("hideout_id", -1))
			_checking = id
			_check_time = 0.0
			_last_check = time
			_checked[hideout_id] = true
			memory.mark_checked(hideout_id)
			_checking_spot = spot
			hideout_checking.emit(hideout_id)
			Sound.play_at(&"rasp", spot, -6.0)
			return


## Catching (C1-C2): close, in front, nothing between, not hidden. In a vent it
## has to be in the duct with you and reach you there (CR10 G10): it never takes
## you through the metal, from outside or from within.
func _try_catch() -> void:
	var eye := eye_position()
	var my_duct := duct_at(position)
	for id: int in targets:
		var target: Dictionary = targets[id]
		if float(target.get("grace", 0.0)) > 0.0:
			continue
		var flags: int = target.flags
		var in_vent := (flags & Player.VENT_FLAG) != 0
		var pos: Vector3 = target.pos
		var my_slide := slide_here(position)
		if (flags & Player.SLIDE_FLAG) != 0 or not my_slide.is_empty():
			# In a tube it takes you only in the same tube, within reach (CR14 M2).
			var their_slide := slide_here(pos, true)
			if not my_slide.is_empty() and not their_slide.is_empty() and int(my_slide.slide.id) == int(their_slide.slide.id) \
					and absf(float(my_slide.s) - float(their_slide.s)) <= SLIDE_REACH:
				caught_player.emit(id)
				_after_catch()
				return
			continue
		if in_vent:
			var their_duct := duct_at(pos, true)
			var caught := false
			if _same_duct(my_duct, their_duct):
				caught = absf(float(my_duct.s) - float(their_duct.s)) <= VENT_REACH
			elif my_duct.is_empty() and not their_duct.is_empty() and _following == id:
				# Still lying at the grate: it reaches in, but not as you climb in.
				var at_grate := float(their_duct.s) <= DUCT_LIP or float(their_duct.s) >= float(their_duct.length) - DUCT_LIP
				caught = at_grate and pos.distance_to(position) <= VENT_REACH and time - float(_vent_since.get(id, time)) > GRATE_GRACE
			if caught:
				caught_player.emit(id)
				_after_catch()
				return
			continue
		if (flags & Player.HIDDEN_FLAG) != 0 or not my_duct.is_empty():
			continue
		var reach := REACH
		var flat := Vector2(pos.x - position.x, pos.z - position.z)
		if flat.length() > reach or absf(pos.y - position.y) > 1.5:
			continue
		if flat.length() > 0.3 and absf(Vector2(sin(yaw), cos(yaw)).angle_to(flat)) > CATCH_ANGLE:
			continue
		if not _clear(eye, target.eye):
			continue
		caught_player.emit(id)
		_after_catch()
		return


## Walks off, so a partner waking nearby is not caught at once (C3).
func _after_catch() -> void:
	_following = -1
	_saw_at.clear()
	brain.alert = 0.3
	brain.state = MonsterBrain.State.SEARCH
	var far := _roam_goal()
	brain.goal = far
	_routed_to = Vector3.INF


## The Tall One's own sounds: a breath loop while it is out there, cracks on
## its sharp moves, and the claw scrape as it walks a hard floor.
func _sounds(delta: float) -> void:
	if _breath == null:
		_breath = Sound.loop_on(self, &"monster_breath", -60.0, 16.0)
	var close := 0.0
	for id: int in targets:
		close = maxf(close, 1.0 - clampf((targets[id].pos as Vector3).distance_to(position) / 16.0, 0.0, 1.0))
	_breath.volume_db = lerpf(-60.0, -8.0, close * close)
	_breath.pitch_scale = lerpf(0.9, 1.35, clampf(brain.speed() / 4.8, 0.0, 1.0))
	if _crack_at >= 0.0 and time >= _crack_at:
		_crack_at = -1.0
		Sound.play_at(&"joint_crack", head_position(), -8.0)
	_scrape_sound = maxf(_scrape_sound, 0.0)
	if _landing:
		_landing_for -= delta
		if _landing_for <= 0.0:
			_landing = false


func _animate(_delta: float) -> void:
	rotation.y = yaw
	var stance := &"stand"
	var mouth := 0.04
	match brain.state:
		MonsterBrain.State.LISTEN, MonsterBrain.State.FROZEN:
			stance = &"listen"
			mouth = 0.12
		MonsterBrain.State.STALK, MonsterBrain.State.AMBUSH:
			stance = &"stalk"
		MonsterBrain.State.CHASE, MonsterBrain.State.CUT_OFF:
			stance = &"run"
			mouth = 0.4
	# What the body is doing right now, over the state: through a duct on
	# elbows and knees, up a ladder or net hand over hand, folded to drop
	# through a gap, crouched low under a lintel, or over a hideout with the
	# claws on the lid.
	if _riding:
		stance = &"slide"
		mouth = 0.5
	elif _crawling:
		stance = &"crawl"
	elif _checking >= 0:
		stance = &"check"
		mouth = 0.16
	elif _dropping:
		stance = &"drop"
		mouth = 0.3
	elif _landing:
		stance = &"duck"
		mouth = 0.1
	elif _on_link():
		stance = &"climb"
		mouth = 0.1
	if time < _wail_until:
		mouth = 1.0
	body.stance = stance
	body.mouth = mouth
	# Riding, its feet are down in the tube, below the path it follows.
	body.position.y = lerpf(body.position.y, -RIDE_LOW if _riding else 0.0, 0.3)
	fold()
	var target: Dictionary = targets.get(brain.target_id, {})
	body.focus_point = target.eye if not target.is_empty() and brain.alert > 0.3 else Vector3.INF


## Folded small to fit the ducts.
func fold() -> void:
	var small := 0.48 if body.stance == &"crawl" else (0.55 if body.stance == &"slide" else 1.0)
	body.scale = body.scale.lerp(Vector3.ONE * small, 0.15)


## Whether it is on a ladder or net right now: between the two ends of one,
## off the floor and out of a duct.
func _on_link() -> bool:
	if _route.size() < 2 or _step < 1 or _step >= _route.size():
		return false
	var below := _route[_step - 1]
	var ahead := _route[mini(_step, _route.size() - 1)]
	if absf(ahead.y - below.y) < 1.0:
		return false
	var above := position.y - HouseLayout.floor_y(HouseLayout.level_at(position.y))
	return above > 0.9 and above < HouseLayout.HEIGHT - 0.6 and not _is_duct(position) and _step < _route.size()
