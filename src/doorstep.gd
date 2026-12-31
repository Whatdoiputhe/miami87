class_name Doorstep
extends RefCounted
## A knock, and what comes of it: feet in the hall, a chain, a face. They come to the door, they stand in it, they say what they want
## and then the door shuts again. Nobody walks into somebody's home because they knocked.

const COMING := ["Coming, coming.", "Just a minute.", "One second!", "Hold your horses.", "I'm coming. I've got one shoe on."]
const COMING_LATE := ["Who... hold on.", "What time is it? ...Hold on.", "All right. All right. I'm up."]
const WHO := ["Yes?", "Can I help you?", "Hi. Yes?", "If it's the newspaper, I already get the newspaper.", "Are you here about the sink?", "Oh. I thought you were my sister.", "You're not the pizza."]
const WHO_LATE := ["Do you know what time it is?", "Is something wrong? Is it a fire?", "It's the middle of the night.", "What happened? Did somebody get hurt?"]
const WHO_FEAR := ["Stay back there where I can see you. What is it?", "Who sent you?", "I don't open this for people. What do you want?", "Say it from there, please."]
const KNOWN := ["Oh, it's you. Hi.", "Hey! Come here, look at you.", "I knew that knock.", "You! I was about to put coffee on.", "Hello, neighbor. What did I do?"]
const KNOWN_LATE := ["You can't sleep either?", "It's late, honey. Are you all right?", "It's you. You scared the life out of me."]
const CHAIN := ["Yes? What is it?", "Do I know you?", "If it's about the rent, he's not here.", "I can hear you fine from here."]
const CHAIN_FEAR := ["The chain stays on. What do you want?", "Show me your hands. ...Okay. What?", "My brother's in the next room. What do you want?"]
const THROUGH := ["Who is it?", "Who's there?", "What do you want? I can hear you.", "Leave it on the mat."]
const THROUGH_FEAR := ["I'm not opening this door.", "Go away. I'm calling somebody.", "My husband is right here. He's right here.", "There's a dog in here. A big one."]
const WRONG := ["Happens. It's the numbers, they repaint them.", "That's all right. Everybody wants 4.", "Okay. Good night, then.", "No harm. Try downstairs."]
const PHONE_YES := ["It's in the kitchen. Local calls only, okay?", "Sure. Wipe your feet. It's on the wall there.", "Come on. Five minutes, I'm expecting a call."]
const PHONE_NO := ["There's a pay phone on the corner.", "It's out. They cut it off Friday.", "I'll call for you. What's the number? ...No? Then no.", "Not tonight. I'm sorry. Not with everything."]
const IN_YES := ["Come in, come in. Don't look at the dishes.", "Sure. Sit anywhere that isn't laundry.", "For a minute. I've got something on the stove."]
const IN_NO := ["It's not a good time.", "The place is a mess. Another day.", "I'd rather talk here, if that's all right.", "No. ...No, I don't think so."]
const BYE := ["Okay. Bye now.", "All right. Take care.", "Good night. Lock yours.", "Mm. Bye."]
const NOBODY := ["Hello? ...Kids.", "Hello? Is somebody there?", "Very funny.", "...I know I heard it."]
const HEY := ["Hey! What are you doing? Get out!", "No! No, you can't come in here!", "Get back! Get back outside!"]
const NEXT_DOOR := ["{n}? Two doors along. Plays the radio.", "{n} works odd hours. I hear the key.", "I know {n} to nod to. We share a wall. You learn things.", "{n}'s all right. Borrowed my ladder in the spring. I'd like it back."]
const NEXT_NONE := ["It's empty on that side. They're waiting for a paint job.", "I don't know them. I know their shoes. They go by at six.", "Couldn't tell you. People keep to themselves here now."]

var g: Game; var who := -1; var d := {}; var key := ""; var how := ""; var phase := ""; var t := 0.0; var refused := 0; var away := 0.0

func busy() -> bool: return phase != ""

func begin(door: Dictionary, res: Dictionary) -> void:
	if phase != "": g.world.ajar.erase(key)
	var n: Npc = res.who; who = n.id; d = door; key = Locks.key(d.b, d.unit); how = res.how; phase = "coming"; t = 0.0; refused = 0; away = 0.0
	g.sim.answer(n); g.world.ajar[key] = 0.0
	if how != "through": g.hud.say(_name(n), _pick(COMING_LATE if _late() else COMING), 2.2); Sound.voice(n.sex, d.pos - _in() * -1.6, -8.0)

func _late() -> bool: var h := g.sim.clock.hour(); return h > 22.0 or h < 7.0
func _name(n: Npc) -> String: return n.first_name() if n.knows_player or n.trust > .1 else "Somebody" if phase == "coming" else "At the door"
func _pick(a: Array) -> String: return Talk.fresh(a, g.talk_r)
func _in() -> Vector3:
	var b := g.sim.map.buildings[d.b]; var u: Dictionary = b.plan.units[d.unit]; var a := CityMap.local(b, u.door.x, u.door.y); return (CityMap.local(b, u.door.x + u["in"].x, u.door.y + u["in"].y) - a).normalized()

func step(dt: float) -> void:
	if phase == "": return
	var sim := g.sim; var n := sim.people[who]; t += dt; var p := g.player.position; var gap := Vector2(p.x - d.pos.x, p.z - d.pos.z).length()
	if phase == "shut":
		if n.pos.distance_to(d.pos) > 1.75 or t > 7.0 or n.down(): _end()
		return
	if n.down() or n.alarm != "" or n.gone or n.act != "door": _end(); return
	var inside: bool = sim.map.building_at(p) == d.b and sim.map.unit_at(sim.map.buildings[d.b], p) == d.unit
	if phase == "welcome":
		if inside or t > 14.0: _end()
		return
	if inside and not (d.b == sim.player.home and d.unit == sim.player.unit):  # he did not wait to be asked
		g.hud.close(); g.hud.say(_name(n), _pick(HEY), 3.0); Sound.voice(n.sex, n.pos + Vector3(0, 1.6, 0), 4.0); sim.locks.welcome.erase(key); n.act = "home"; n.until = sim.clock.seconds + 900.0; g.world.ajar[key] = 1.0
		sim.frighten(n, p, .95, "burglary", sim.player.weapon_out); sim.scream(n); _end(); return
	n.until = maxf(n.until, sim.clock.seconds + 60.0)
	if n.path_i >= n.path.size() and who != sim.held: var to := p - n.pos; n.heading = lerp_angle(n.heading, atan2(-to.x, -to.z), 1.0 - exp(-6.0 * dt)); n.pose = ""
	away = away + dt if gap > 4.2 else 0.0
	match phase:
		"coming":
			if n.path_i < n.path.size() and t < 22.0: return
			phase = "there"; t = 0.0
			match how:
				"open": g.world.ajar[key] = 1.0
				"chain": g.world.ajar[key] = .19; var latch: Vector3 = (Vector3(d.pos.x, 0, d.pos.z) - Vector3(d.node.global_position.x, 0, d.node.global_position.z)).normalized(); n.path = PackedVector3Array([n.pos, Vector3(d.pos.x, n.pos.y, d.pos.z) + _in() * .62 + latch * .40]); n.path_i = 0; n.speed = .7; Sound.at("door_locked", d.pos, -16.0)
		"there":
			if t < (.75 if how == "open" else .45): return
			phase = "talk"; t = 0.0
			if how == "open": n.path = PackedVector3Array([n.pos, Vector3(d.pos.x, n.pos.y, d.pos.z) + _in() * .5]); n.path_i = 0; n.speed = .9
			if gap > 3.4: g.hud.say(_name(n), _pick(NOBODY), 3.0); Sound.voice(n.sex, n.pos + Vector3(0, 1.6, 0), 0.0); t = 30.0; return
			_greet(n)
		"talk":
			if g.hud.busy() or sim.held == who: t = 0.0; return
			if t > 5.0 or away > 1.0: shut(n)

func _greet(n: Npc) -> void:
	var late := _late(); var known := n.knows_player or n.trust > .25; var l: Array = {"chain": CHAIN if n.fear < .4 else CHAIN_FEAR, "through": THROUGH if n.fear < .3 else THROUGH_FEAR}.get(how, (KNOWN_LATE if late else KNOWN) if known else WHO_FEAR if n.fear > .5 else WHO_LATE if late else WHO)
	if g.sim.player.blood > .25 and how != "through": l = ["Is that blood? Is that... stay there. Don't move.", "Oh my God. What happened to you?"]
	Sound.voice(n.sex, d.pos + Vector3(0, 1.6, 0), -2.0 if how != "through" else -9.0)
	if g.player.driving or g.sim.player.dragging >= 0 or g.hud.busy() or not g.player.control: g.hud.say(_name(n), _pick(l), 3.5); return
	menu(n, _pick(l))

func menu(n: Npc, line: String) -> void:
	var sim := g.sim; g._hold(); sim.held = who; if how != "through": g.actors.talking = who
	g.hud.hush(); g.hud.say(_name(n) if how != "through" else "Through the door", line, 0.0); var again := func(l: String) -> Callable: return func() -> void: Sound.voice(n.sex, d.pos + Vector3(0, 1.6, 0), -2.0); menu(n, l)
	var o := []; var known := n.knows_player or n.trust > .25
	if how == "through": o = [{"text": "\"Wrong door. Sorry.\"", "fn": _leave.bind(n, _pick(WRONG))}, {"text": "\"It's your neighbor.\"", "off": not known, "fn": func() -> void: _open_up(n)}, {"text": "Say nothing", "fn": _leave.bind(n, "")}]
	else:
		if known: o.append({"text": "\"Just saying hello.\"", "fn": func() -> void: n.trust = minf(1.0, n.trust + .03); sim.player.stress = maxf(0.0, sim.player.stress - .02); again.call(Talk.how(n, sim, g.talk_r)).call()})
		else: o.append({"text": "\"Wrong door. Sorry.\"", "fn": _leave.bind(n, _pick(WRONG))})
		o.append({"text": "\"Who lives next door?\"", "fn": again.call(_next_door(n))}); o.append({"text": "\"See anything strange lately?\"", "fn": again.call(Talk.saw(n, sim))})
		if how == "open": o.append({"text": "\"Could I use your telephone?\"", "off": refused > 1, "fn": _ask_in.bind(n, true)}); o.append({"text": "\"Can I come in?\"", "off": refused > 1, "fn": _ask_in.bind(n, false)})
		o.append({"text": "\"Good night.\"" if sim.clock.hour() > 19.0 or sim.clock.hour() < 5.0 else "\"Have a good day.\"", "fn": _leave.bind(n, _pick(BYE))})
	n.knows_player = n.knows_player or n.trust > .15; g.hud.choose(n.name if n.trust > 0.0 else "%s, number %d" % [sim.map.buildings[d.b].name, CityMap.number(sim.map.buildings[d.b], d.unit)], o)

func _next_door(n: Npc) -> String:
	for q: int in [1, -1, 2]:
		if d.unit + q < 0 or d.unit + q >= g.sim.map.buildings[d.b].plan.units.size(): continue
		var h := g.sim.locks.household(g.sim, d.b, d.unit + q)
		if not h.is_empty(): return NEXT_DOOR[(n.id + q) % NEXT_DOOR.size()].replace("{n}", h[0].first_name())
	return NEXT_NONE[n.id % NEXT_NONE.size()]

func _leave(n: Npc, line: String) -> void:
	if line != "": g.hud.say(_name(n), line, 2.5); Sound.voice(n.sex, d.pos + Vector3(0, 1.6, 0), -4.0)
	shut(n)

func _open_up(n: Npc) -> void:
	how = "open"; phase = "there"; t = 0.0; g.world.ajar[key] = 1.0; g.hud.say(n.first_name(), "Oh! Wait. Wait, let me get this.", 2.0)

func _ask_in(n: Npc, phone: bool) -> void:
	if g.sim.locks.let_in(g.sim, n, phone):
		g.sim.locks.welcome[key] = g.sim.clock.seconds + (900.0 if phone else 1800.0); n.trust = minf(1.0, n.trust + .03); g.hud.say(_name(n), _pick(PHONE_YES if phone else IN_YES), 3.5); Sound.voice(n.sex, d.pos + Vector3(0, 1.6, 0), -2.0)
		phase = "welcome"; t = 0.0; g.sim.held = -1
		var b := g.sim.map.buildings[d.b]; var u: Dictionary = b.plan.units[d.unit]; var c := CityMap.local(b, (u.u0 + u.u1) * .5, (u.v0 + u.v1) * .5); n.path = g.sim.map.route(n.pos, n.pos.lerp(c, .8)); n.path_i = 0; n.speed = 1.1; return
	refused += 1; n.suspicion = minf(1.0, n.suspicion + .04); var l := _pick(PHONE_NO if phone else IN_NO)
	if refused > 1: _leave(n, l)
	else: Sound.voice(n.sex, d.pos + Vector3(0, 1.6, 0), -2.0); menu(n, l)

func shut(n: Npc) -> void:
	phase = "shut"; t = 0.0; g.world.ajar[key] = 0.0; g.sim.held = -1; n.until = g.sim.clock.seconds; n.path.clear(); n.path_i = 0; n.act = "home"

func _end() -> void:
	g.world.ajar.erase(key); phase = ""; var n := g.sim.people[who]; if n.act == "door": n.act = "home"; n.until = minf(n.until, g.sim.clock.seconds + 120.0)
	who = -1
