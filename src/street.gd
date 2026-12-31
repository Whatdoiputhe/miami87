class_name Street
extends RefCounted
## Everything the city says and does around the player that is not aimed at them: talk at the kerb, dogs, hammers, bells,
## candles, a line of cars at a road block. And the moments when it is aimed at them.

var g: Game
var _hear := 18.0
var _lines: Array = []     ## [seconds until, who, text, id]
var _air := 40.0
var _noise := 9.0
var _bell := -1
var heard := 0; var asked := 0   ## for the tests
var _inner := 0.0
var _said := {}

func update(dt: float) -> void:
	var sim := g.sim; _inner -= dt
	_talk(dt); _air_time(dt); _noises(dt)
	var h := int(sim.clock.hour())
	if h != _bell:
		_bell = h; if h in [7, 12, 18]: for b: int in sim.map.by_kind.get("church", []): if sim.map.buildings[b].door.distance_to(sim.player.pos) < 170.0: Sound.at("bell_toll", sim.map.buildings[b].door + Vector3(0, 14, 0), 0.0, 1.0, 26.0); break

func inner(t: String, gap := 25.0) -> void:
	if _inner > 0.0 or _said.get(t, -1e9) > g._t - 240.0: return
	_inner = gap; _said[t] = g._t; g.hud.say("", t)

static func who(n: Npc) -> String: return n.first_name() if n.knows_player else "Woman" if n.sex == 1 else "Man"

func _talk(dt: float) -> void:
	var sim := g.sim
	if _lines:
		_lines[0][0] -= dt
		if _lines[0][0] <= 0.0:
			var l: Array = _lines.pop_front(); var n: Npc = sim.people[l[3]]
			if n.alarm != "" or n.down() or n.pos.distance_to(sim.player.pos) > 17.0: _lines.clear(); return
			Sound.voice(n.sex, n.pos + Vector3(0, 1.55, 0), -5.0); if not g.hud.busy(): g.hud.say(l[1], l[2])
		return
	_hear -= dt
	if _hear > 0.0: return
	_hear = 4.0; if g.hud.busy() or g.player.driving or sim.police.pursuing or not g.player.control: return
	var near: Array[Npc] = []
	for id: int in g.actors.people:
		var n := sim.people[id]; if n.pos.distance_to(sim.player.pos) < 11.0 and n.alarm == "" and not n.down() and not n.hidden and n.act not in ["sleep", "vigil"] and n.alive: near.append(n)
	near.sort_custom(func(x: Npc, y: Npc) -> bool: return int(x.has_meta("chat")) > int(y.has_meta("chat")))
	for a in near:
		for b in near:
			if a.has_meta("chat") and a.get_meta("chat") != b.id: continue
			if a.id >= b.id and not a.has_meta("chat") or a == b or a.pos.distance_to(b.pos) > 2.9 or absf(a.speed - b.speed) > .5 or sim.map.barrier(a.pos, sim.player.pos).walls > 0 or sim.map.barrier(a.pos, b.pos).walls > 0: continue
			if a.has_meta("said") and g._t - float(a.get_meta("said")) < 200.0: continue
			var t := Voices.pair(sim, a, g.talk_r); var at := 0.0; a.set_meta("said", g._t); b.set_meta("said", g._t); heard += 1
			if a.speed < .2 and b.speed < .2 and a.pose == "" and b.pose == "": for q: Array in [[a, b], [b, a]]: var d: Vector3 = q[1].pos - q[0].pos; q[0].heading = atan2(-d.x, -d.z); q[0].pose = "talk"
			for i in t.size(): var n: Npc = [a, b][i % 2]; _lines.append([at, who(n), t[i], n.id]); at = 1.5 + str(t[i]).length() * .052
			_hear = g.talk_r.randf_range(26.0, 60.0); return

## The car radio says more than songs.
func _air_time(dt: float) -> void:
	if not g.player.driving or g.station == 0: return
	_air -= dt; if _air > 0.0: return
	_air = g.talk_r.randf_range(35.0, 75.0); var m := g.sim.media
	if g.station == 4: var l: Array = m.radio if m.radio else ["Eighty-four degrees at the airport."]; g.hud.say("Radio", l[g.talk_r.randi() % l.size()]); _air = g.talk_r.randf_range(12.0, 24.0)
	elif m.stage >= 2 and g.talk_r.randf() < .3 + .6 * m.fear: g.hud.say("DJ", Voices.DJ[g.talk_r.randi() % Voices.DJ.size()])
	else: _air = 60.0

func _noises(dt: float) -> void:
	_noise -= dt; if _noise > 0.0: return
	_noise = g.talk_r.randf_range(9.0, 26.0); var sim := g.sim; var p := sim.player.pos; var h := sim.clock.hour(); var a := g.talk_r.randf() * TAU; var at := p + Vector3(cos(a), 0, sin(a)) * g.talk_r.randf_range(28.0, 60.0) + Vector3(0, 1, 0)
	if CityMap.in_water(at.x, at.z): return
	var storm: bool = not sim.media.watch.is_empty() and sim.media.watch.day - sim.clock.day_index() <= 1
	if h > 8.0 and h < 19.5 and (storm and g.talk_r.randf() < .8 or g.talk_r.randf() < .05 + .22 * sim.media.wary * float(sim.media.stage >= 2)): Sound.at("hammering", at, -6.0, g.talk_r.randf_range(.85, 1.15), 7.0)
	elif (h > 21.0 or h < 6.0) and g.talk_r.randf() < .10 + .25 * sim.media.fear: Sound.at("dog" if g.talk_r.randf() < .6 else "dog_small", at, -10.0, g.talk_r.randf_range(.85, 1.15), 8.0)
	elif (h > 20.0 or h < 4.0) and g.talk_r.randf() < .05 + .20 * minf(sim.media.pressure, 1.0): Sound.at("squelch", at, -12.0, 1.0, 6.0)

func event(kind: String, pos: Vector3, data: Dictionary) -> void:
	var sim := g.sim
	match kind:
		"BUS": Sound.at("bus_brake", pos, -4.0, 1.0, 7.0); g.get_tree().create_timer(.7).timeout.connect(func() -> void: Sound.at("bus_door", pos + Vector3(0, 1.4, 0), 0.0, 1.0, 5.0))
		"BUS_GO": Sound.at("bus_door", pos + Vector3(0, 1.4, 0), -3.0, .9, 5.0)
		"NOTICED" when data.get("seat", false): inner(["They looked in. They looked at the seat, and then at me.", "Somebody just looked through the glass and stopped walking."][randi() % 2])
		"NOTICED": inner([["They've looked back twice.", "They heard my shoes.", "I'm walking at somebody else's speed. They know it."], ["They've crossed the road.", "They're on the other side now. That was because of me."], ["They're almost running. I haven't done anything.", "Keys in their fist. I can see them from here."]][data.k][g.talk_r.randi() % (3 if data.k == 0 else 2)])
		"CLOCKED":
			inner([["That gray sedan was there yesterday.", "Two men in a parked car, and neither of them is asleep."], ["The gray car again. It lets me get exactly this far ahead.", "Same hat in the same window."], ["They don't even turn their heads any more. They want me to see them."]][mini(data.k - 1, 2)][g.talk_r.randi() % mini(2, [2, 2, 1][mini(data.k - 1, 2)])], 5.0)
			sim.player.stress = minf(1.0, sim.player.stress + .06); if data.k == 1: sim.player.notes.append("A gray sedan with two men in it. Yesterday, too.")
		"SLIPPED": inner(["Nobody behind me. I don't think there's anybody behind me.", "I haven't seen the gray car for a while."][g.talk_r.randi() % 2], 5.0)
		"WATCHED": pass
		"UNWATCHED": if g.sim.shadow.clocked > 0 and data.why != "moved": sim.player.notes.append("The gray car is gone. Or it's another color.")
		"DOG": Sound.at("dog" if absi(int(pos.x * 3.0)) % 3 else "dog_small", pos + Vector3(0, .5, 0), 3.0 if data["in"] else 0.0, 1.0, 9.0); if data["in"]: g.hud.say("", "There's a dog.")
		"HOUSE_SHOT":
			Sound.at("gunshot", pos + Vector3(0, 1.4, 0), 2.0, 1.0, 20.0); if g.fx: g.fx.flash(pos + Vector3(0, 1.4, 0), (sim.player.pos - pos).normalized())
			if data.hit: g.player.shake = 1.0; Sound.ui("hit", -4.0); g.hud.say("", "Something kicks me and then it's hot.")
		"VIGIL": _hold_candle(data.name)
		"FUNERAL": g.hud.say("", "The doors are open. They're singing for %s." % data.name, 5.0); Sound.at("bell_toll", pos + Vector3(0, 14, 0), 0.0, 1.0, 26.0); sim.player.stability = maxf(0.0, sim.player.stability - .03)
		"CHECKPOINT": _stop_car(data.ran)
		"CANVASS": if g.visit.is_empty() and not sim.player.evicted: g.visit = {"kind": "canvass", "name": data.name, "since": sim.clock.seconds, "case": -1}

func _hold_candle(name_: String) -> void:
	if g.hud.busy() or not g.player.control or g.player.driving: return
	asked += 1; g._hold(); var p := g.sim.player; Sound.at("sob", g.sim.unease.gathering.pos + Vector3(0, 1.4, 0), -6.0); var mine: bool = p.kills > 0 and g.sim.unease.gathering.id >= 0 and g.sim.people[g.sim.unease.gathering.id].incident >= 0
	g.hud.choose("Somebody holds out a candle", [{"text": "Take it and stand with them", "fn": func() -> void:
			g.hud.say("", "\"%s,\" somebody says, and everybody says it. So I say it." % name_, 4.5); p.stability = clampf(p.stability + (.05 if not mine else -.05), 0.0, 1.0); p.stress = clampf(p.stress + (.12 if mine else -.05), 0.0, 1.0); p.notes.append("I held a candle for %s. The wax ran down my hand." % name_)
			if mine and g.sim.rng.police.randf() < .35: g.sim.cases.add_evidence("field", .22, g.sim.clock.seconds, g.sim.unease.gathering.pos, g.sim.people[g.sim.unease.gathering.id].incident, "a photograph of the crowd at the vigil", {"who": -1}); g.hud.say("", "A man across the street is taking pictures of us. Not of the candles. Of us.", 5.0)
			g.pass_time(20.0, "")},
		{"text": "Shake your head", "fn": func() -> void: g.hud.say("Someone", "It's all right. You can just stand here.")}], "%s's picture is leaning on a milk crate. Nobody is talking above the candles." % name_)

const COP := {"body": "m_cop", "head": "m_cop", "skin": "7a4c32", "top": "c9c2a8", "top2": "3a3a30", "bottom": "2c3a2c", "hair": "241a14", "shoe": "0e0e0e", "height": 1.80}
func _stop_car(ran: bool) -> void:
	var sim := g.sim; var p := sim.player; if g.state != "play" or sim.police.pursuing: return
	if ran: g.hud.say("Officer", "Hey! HEY! Stop the car!"); sim.police.begin_pursuit(sim, "checkpoint"); return
	if g.hud.busy(): return
	asked += 1; g.player.car_v = 0.0; g._hold(); var c := g.player.car
	g.guest_in(COP); var at: Vector3 = c.global_transform * Vector3(-1.45, 0, -.1); g.guest.position = Vector3(at.x, StreetArt.ground(at), at.z); g.guest.rotation.y = c.global_rotation.y - PI * .5
	Sound.voice(0, at + Vector3(0, 1.6, 0), 0.0); g.hud.say("Officer", ["Evening. Everybody gets the same three questions.", "Engine off a second, please. It's everybody tonight, not just you."][g.talk_r.randi() % 2])
	var dirty: bool = p.blood > .12 or not p.trunk.is_empty() or p.seat >= 0 or p.kills > 0 and (p.shows("pistol") or p.shows("knife") or p.shows("hammer"))
	var nerve := p.stress * .5 + p.fatigue * .2 + (.35 if p.blood > .12 else 0.0) + (.35 if p.wanted else 0.0) + clampf(sim.identity_pressure(), 0.0, 1.0) * .3
	var after := func(extra: float) -> void:
		g.guest_out.call_deferred()
		if sim.rng.police.randf() < nerve + extra: _trunk(dirty)
		else: g.hud.say("Officer", "Okay. Straight home. Lock your doors."); p.stress = minf(1.0, p.stress + (.18 if dirty else .04)); p.notes.append("A road block, flares, a flashlight across the back seat. They let me through.")
	g.hud.choose("A flashlight through the window", [{"text": "\"Coming off work. %s.\"" % Work.place(g.sim).name, "fn": after.bind(-.10 if not p.fired else .05)}, {"text": "\"Couldn't sleep. I drive around.\"", "fn": after.bind(.16)},
		{"text": "Offer to open the trunk", "fn": func() -> void: g.guest_out.call_deferred(); (_trunk(dirty) if sim.rng.police.randf() < (.85 if not dirty else .45) else g.hud.say("Officer", "No, no. You're fine. Go on."))},
		{"text": "Put your foot down", "fn": func() -> void: g.guest_out.call_deferred(); g.player.car_v = 6.0; sim.police.begin_pursuit(sim, "checkpoint")}], "\"Where are you coming from tonight?\"", false)

func _trunk(dirty: bool) -> void:
	var p := g.sim.player; g.hud.say("Officer", "Pop the trunk for me."); Sound.at("car_door", g.player.car.position)
	if p.seat >= 0: g.hud.say("Officer", "Sir, is she— Ma'am? ...Hands! HANDS!" if g.sim.people[p.seat].sex == 1 else "Sir, is your friend— ...Hands! HANDS!"); g.sim.people[p.seat].found = true
	if not p.trunk.is_empty(): g.hud.say("Officer", "...Oh, Lord. Hands! HANDS!"); for id: int in p.trunk: g.sim.people[id].found = true
	if dirty: g.sim.police.begin_pursuit(g.sim, "blood" if p.blood > .12 or p.trunk or p.seat >= 0 else "weapon")
	else: g.hud.say("Officer", "A jack and a beach towel. Go home."); p.stress = minf(1.0, p.stress + .06)

## Two uniforms and a list of every door on the block.
func canvass(v: Dictionary) -> void:
	var sim := g.sim; var p := sim.player; asked += 1; g._hold(); Sound.at("knock", g.player.position + g.player.forward() * 2.5, 2.0); g.guest_in(COP, 40, true); var inc := sim._recent_incident(p.pos) if sim._recent_incident(p.pos) >= 0 else sim.cases.incidents.size() - 1
	g.hud.say("Officer", "We're asking on every floor. %s, two streets over. Were you home that night?" % v.name); Sound.voice(0, g.player.position, 0.0)
	var card := func(q: float) -> void: if inc >= 0: sim.cases.add_evidence("field", q, sim.clock.seconds, p.pos, inc, "the door-to-door list", {"who": -1})
	if p.blood > .15: g.hud.say("Officer", "What's that on your sleeve?"); card.call(.8); sim.police.begin_pursuit(sim, "blood"); return
	g.hud.choose("An officer with a clipboard", [{"text": "\"I was here. I didn't hear anything.\"", "fn": func() -> void: g.hud.say("Officer", "Nobody did. Okay. Two hundred apartments and nobody did."); card.call(.06)},
		{"text": "\"I work nights. Ask at %s.\"" % Work.place(g.sim).name, "off": p.fired, "fn": func() -> void: g.hud.say("Officer", "You see anybody odd come in, you call us."); p.stability = minf(1.0, p.stability + .01)},
		{"text": "\"There's a man on the next block. He walks at night.\"", "fn": func() -> void: _point(inc)}, {"text": "\"Did they suffer?\"", "fn": func() -> void: g.hud.say("Officer", "...What kind of a question is that?"); card.call(.30); p.stress = minf(1.0, p.stress + .05)}], "She has a photograph of %s paper-clipped to the board." % v.name, false)

## Give them somebody. It works, which is the worst of it.
func _point(inc: int) -> void:
	var sim := g.sim; var p := sim.player; var odd: Array = sim.people.filter(func(n: Npc) -> bool: return n.alive and not n.gone and n.sex == 0 and n.home >= 0 and n.home != p.home and n.pos.distance_to(p.pos) < 260.0 and n.social < .5)
	if odd.is_empty() or inc < 0: g.hud.say("Officer", "What's he look like? ...That's everybody."); return
	var n: Npc = odd[sim.rng.police.randi() % odd.size()]; sim.cases.add_evidence("named", .4, sim.clock.seconds, p.pos, inc, "a neighbor who named %s" % n.name, {"who": n.id, "tip": true})
	g.hud.say("Officer", "What number? ...Okay. We'll have a word with him."); p.stability = maxf(0.0, p.stability - .05); p.notes.append("I gave them %s. I've never spoken to %s." % [n.name, n.first_name()])
