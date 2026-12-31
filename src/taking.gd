class_name Taking
extends RefCounted
## His hands in other people's things, and his own pockets.

var g: Game
var task := {}             ## what he is in the middle of: {label, t, all, fn, at, pose, every}
var best := {}             ## what the take key would do here
var _was_in := -1
var _hand := ""; var _hand_t := 0.0

const NOTHING := ["Nothing.", "Rubber bands. Keys to nothing.", "Letters. Other people's letters.", "Socks. Somebody folds their socks.", "Coupons, and a photograph face down.", "Buttons in a jar."]
const SHOUT := ["Hey! Hey, that's mine!", "My pocket! He was in my pocket!", "What are you doing? Get your hands off me!", "Thief! Somebody stop him!"]
const QUIET := ["...Excuse me?", "Can I help you with something?", "Did you just...? Never mind.", "Watch it, buddy."]
const CLERK := ["Hey. You going to pay for that?", "I saw that. Put it on the counter.", "I've got eyes, you know. That goes in your shirt, it comes out of your pocket.", "Sir. Sir. The register's over here."]
const OUT := ["Hey! HEY! I'm calling the cops!", "I got your face! You hear me? I got your face!", "Don't you ever come back in here!"]

func can() -> bool: return g.player.control and not g.hud.busy() and not g.player.driving and g.sim.player.dragging < 0 and task.is_empty()

func want(text: String, at: Vector3, fn: Callable, bias := 0.0) -> void:
	var here := g.player.position + Vector3(0, 1, 0); var s: float = at.distance_to(here) + bias - (at - g.player.cam.global_position).normalized().dot(g.player.look_dir()) * 1.6
	if best.is_empty() or s < best.s: best = {"text": text, "fn": fn, "s": s}

## Everything within reach that is not his.
func look() -> void:
	best = {}; var sim := g.sim; var p := sim.player; var here := g.player.position
	if not can(): return
	for id: int in g.actors.people:
		var n := sim.people[id]; var v: Dictionary = g.actors.people[id]; var at: Vector3 = v.doll.p[0] if v.doll else v.h.position; var d := at.distance_to(here); if d > 1.9: continue
		if n.down() or not n.alive:
			if not sim.theft.emptied.has(id): want("Go through their pockets", at, body.bind(id))
		elif n.alarm == "" and not sim.theft.emptied.has(id) and d < 1.45 and id != sim.held:
			var to := p.pos - n.pos; var behind := absf(angle_difference(n.heading, atan2(-to.x, -to.z))) > 1.25
			if n.act == "sleep" or behind or p.sneaking: want("Reach into their %s" % ("clothes on the chair" if n.act == "sleep" else "pocket"), at + Vector3(0, 1.0, 0), pocket.bind(id), .1)
	var bi := sim.map.building_at(p.pos)
	if bi >= 0: _indoors(sim.map.buildings[bi])
	g.wheels.look(self)

func _indoors(b: Dictionary) -> void:
	var sim := g.sim; var p := sim.player; var q := CityMap.to_local(b, p.pos)
	if b.kind == "apts":
		var u := sim.map.unit_at(b, p.pos); if u < 0 or b.id == p.home and u == p.unit: return
		for i in b.plan.items.size():
			var it: Dictionary = b.plan.items[i]; if Vector2(it.u, it.v).distance_to(q) > 1.55 or not sim.theft.can_search(sim, b, i) or sim.map.unit_at(b, CityMap.local(b, it.u, it.v)) != u: continue
			want(Theft.SAY.get(it.k, "Take the %s" % Theft.WHOLE.get(it.k, "")), CityMap.local(b, it.u, it.v, .8), drawer.bind(b, u, i))
	elif sim.is_open(b) and Theft.SHELF.has(b.kind):
		var on: Dictionary = Theft.SHELF[b.kind]
		for it: Dictionary in b.plan.items: if on.has(it.k):
			var near := Vector2(clampf(q.x, it.u - it.w * .5, it.u + it.w * .5), clampf(q.y, it.v - it.d * .5, it.v + it.d * .5)) if int(it.r) % 2 == 0 else Vector2(clampf(q.x, it.u - it.d * .5, it.u + it.d * .5), clampf(q.y, it.v - it.w * .5, it.v + it.w * .5))
			if near.distance_to(q) < 1.15: want("Slip something under your shirt", CityMap.local(b, near.x, near.y, 1.1), shelf.bind(b, it.k), .2)

func act() -> void:
	if not best.is_empty() and can() and not full(): (best.fn as Callable).call()

## Both arms round a television. Nothing else goes in them.
func full() -> bool:
	if not Goods.two(g.sim.player.hand): return false
	g.hud.note("My arms are full. %s puts it down." % Settings.key_name("drop"), 2.5); return true

## Something that takes a moment, and stops if he moves.
func begin(label: String, all: float, fn: Callable, sounds := "cloth", loud := 40.0) -> void:
	task = {"label": label, "t": 0.0, "all": all, "fn": fn, "at": g.player.position, "sound": sounds, "loud": loud, "next": .3}; g.player.st.hand = "" if Goods.pockets(g.player.st.hand) else g.player.st.hand

func step(dt: float) -> void:
	_hand_t = maxf(0.0, _hand_t - dt); var sim := g.sim; var p := sim.player; var b := sim.map.building_at(p.pos)
	if b != _was_in:
		if _was_in >= 0 and sim.theft.owed(_was_in) > 0.0: _left(sim.map.buildings[_was_in])
		if b >= 0 and sim.clock.seconds < sim.theft.barred.get(b, -1.0) and sim.is_open(sim.map.buildings[b]): _barred(sim.map.buildings[b])
		_was_in = b
	if task.is_empty(): return
	if not g.player.control or g.hud.busy() or g.player.position.distance_to(task.at) > .35 or p.dragging >= 0: g.player.pose = ""; task = {}; g.hud.note("", 0.0); return
	task.t += dt; task.next -= dt; g.player.pose = "rummage"
	if task.next <= 0.0: task.next = randf_range(.55, .95); Sound.at(task.sound, g.player.position + g.player.forward() * .5 + Vector3(0, .8, 0), -16.0 if p.sneaking else -11.0); sim.footfall(task.loud - (12.0 if p.sneaking else 0.0))
	g.hud.prompt.text = task.label + ".".repeat(1 + int(task.t * 2.0) % 3)
	if task.t >= task.all: var fn: Callable = task.fn; task = {}; g.player.pose = ""; fn.call()

static func listed(things: Array, cash: float) -> String:
	var l: Array = things.map(func(k: String) -> String: return Goods.a(k)); if cash > 0.0: l.append("$%.2f" % cash)
	return "" if l.is_empty() else (l[0] if l.size() == 1 else ", ".join(l.slice(0, -1)) + " and " + str(l[-1]))
func _got(things: Array, cash: float) -> void:
	var t := listed(things, cash); Sound.ui("coin" if cash > 0.0 or not things.is_empty() else "cloth", -14.0)
	g.hud.note(NOTHING[randi() % NOTHING.size()] if t == "" else t.left(1).to_upper() + t.substr(1) + ".", 3.5)
	var big: Array = things.filter(func(k: String) -> bool: return not Goods.pockets(k)); if not big.is_empty(): g.player.held.take_out(big[0])
	if t != "": g.hint("goods", "What you carry is under %s. Pawn shops buy things and write down your name. In a bar, late, somebody buys them without writing anything." % Settings.key_name("holster"), 8.0)

func pocket(id: int) -> void:
	var sim := g.sim; var n := sim.people[id]; g.player.human.use(); var got := sim.theft.pick(sim, n)
	if got.ok: Sound.at("cloth", g.player.position, -22.0); _got(got.things, got.cash)
	if got.felt:
		var who := n
		if n.act == "sleep": sim.wake(n); return
		if got.has("warned"): who = sim.people[got.warned]; g.hud.say("Somebody", "Hey! He's got your %s!" % (got.things[0] if not got.things.is_empty() else "wallet"), 3.0); Sound.voice(who.sex, who.pos + Vector3(0, 1.5, 0), 6.0)
		else: g.hud.say(n.first_name() if n.knows_player else "They turn around", SHOUT[randi() % SHOUT.size()] if got.ok or randf() < .6 + n.bold * .3 else QUIET[randi() % QUIET.size()], 3.0); Sound.voice(n.sex, n.pos + Vector3(0, 1.5, 0), 6.0)
		sim.remember(n, "thief", sim.player.pos, Senses.observe(sim.rng.witness, sim.player.attrs(), .85, .3, false, sim.light(n.pos)), .85, .3, -1); sim.frighten(n, sim.player.pos, .35, "theft", false, 3); sim.player.stress = minf(1.0, sim.player.stress + .16)
	elif not got.ok: g.hud.note("They shift their weight. Not now.", 2.0)

func body(id: int) -> void:
	begin("Going through their pockets", 2.6, func() -> void:
		var o := g.sim.theft.search(g.sim, g.sim.people[id]); _got(o.things, o.cash)
		if o.key: g.hud.say("", "Keys. A little tag with a number on it: %s, %d." % [g.sim.map.buildings[g.sim.people[id].home].name, CityMap.number(g.sim.map.buildings[g.sim.people[id].home], g.sim.people[id].unit)], 5.0), "cloth", 34.0)

func drawer(b: Dictionary, u: int, i: int) -> void:
	var k: String = b.plan.items[i].k; var whole := Theft.WHOLE.has(k)
	begin("Unplugging it" if whole else "Going through it", 1.8 if whole else 3.4, func() -> void:
		var o := g.sim.theft.drawer(g.sim, b, u, i); _got(o.things, o.cash); if whole: g.world.taken(b.id, i), "cloth" if not whole else "drag", 43.0)

func shelf(b: Dictionary, kind: String) -> void:
	g.hold(); var o := []; var sim := g.sim
	for k: String in Theft.SHELF[b.kind][kind]: o.append({"text": Goods.a(k).left(1).to_upper() + Goods.a(k).substr(1), "fn": _lift.bind(b, k)})
	o.append({"text": "Leave it"}); var eyes := sim.people.filter(func(n: Npc) -> bool: return n.place == b.id and not n.hidden and sim.sees(n, sim.player.pos)).size()
	g.hud.choose("The shelf", o, ["Nobody is looking this way.", "Somebody could see this from where they are.", "People can see me from here."][mini(eyes, 2)])

func _lift(b: Dictionary, k: String) -> void:
	var sim := g.sim; var r := sim.theft.lift(sim, b, k); Sound.at("cloth", g.player.position, -16.0); g.player.human.use()
	if r.clerk: var n := sim.people[r.seen]; n.glance = 4.0; g.hud.say("The clerk", CLERK[randi() % CLERK.size()], 4.0); Sound.voice(n.sex, n.pos + Vector3(0, 1.5, 0), 0.0); sim.player.stress = minf(1.0, sim.player.stress + .1); g.hud.note("Pay at the counter, or walk out with it.", 4.0)
	else: g.hud.note("%s, under my shirt." % Goods.a(k).capitalize() if not Goods.two(k) else "%s. There is no way to hide this." % Goods.a(k).capitalize(), 3.0)
	if Goods.two(k): g.player.held.take_out(k)

func _left(b: Dictionary) -> void:
	var sim := g.sim; var r := sim.theft.walked_out(sim, b); if r.is_empty(): return
	if r.seen >= 0: var n := sim.people[r.seen]; g.hud.say("Behind me", OUT[randi() % OUT.size()], 4.0); Sound.voice(n.sex, n.pos + Vector3(0, 1.5, 0), 8.0); sim.player.stress = minf(1.0, sim.player.stress + .15)
	else: g.hud.say("", ["Nobody said anything.", "The bell over the door. Then nothing. Just the street.", "It was easy. That's not a good thing to know."][randi() % 3], 3.0)

func _barred(b: Dictionary) -> void:
	var sim := g.sim; for n in sim.people: if n.place == b.id and n.act == "work" and not n.down() and not n.hidden:
		g.hud.say("The clerk", ["No. Not you. Out.", "I told you. I've got your picture under the register.", "You've got some nerve. Out, before I pick up this phone."][randi() % 3], 4.0); Sound.voice(n.sex, n.pos + Vector3(0, 1.5, 0), 3.0); n.glance = 5.0; return

## --- his own pockets ---
func hand_note() -> void:
	_hand = g.player.st.hand; _hand_t = 7.0; var h := g.player.held
	if _hand == "": g.hud.hand.text = ""; return
	var u: String = Goods.of(_hand).use; var verb: String = {"read": "fold it" if h.open else "open it", "open": "close it" if h.open else "open it", "smoke": "take a drag" if h.lit > 0 else "light one"}.get(u, Goods.VERB.get(u, ""))
	var l := [Goods.of(_hand).name.capitalize()]; if verb != "": l.append("%s   %s" % [Settings.key_name("attack"), verb])
	if h.reading(): l.append("%s   read it closely" % Settings.key_name("aim"))
	if Goods.pockets(_hand): l.append("%s   put it away" % Settings.key_name("stow"))
	l.append("%s   put it down" % Settings.key_name("drop")); g.hud.hand.text = "\n".join(l)

func stow() -> void:
	var h := g.player.held; var p := g.sim.player
	if p.weapon != "hands": p.tucked = p.weapon; p.weapon = "hands"; p.weapon_out = false; Sound.at("cloth", g.player.position, -8.0); return
	if p.hand != "": h.put_away(); return
	if h.last != "" and g.sim.goods.has(p, h.last): h.take_out(h.last); return
	g.weapons()

func drop() -> void:
	if g.player.driving or g.sim.player.dragging >= 0: return
	var k: String = g.sim.player.hand if g.sim.player.hand != "" else g.sim.player.weapon if g.sim.player.weapon != "hands" else ""
	if k == "": return
	g.player.held.put_down(k)
	if k in Goods.WEAPONS: g.hud.note("I left it there. Anybody could find it.", 3.0)

## What he can be sold, and what he can sell.
func selling(b: Dictionary, paper: bool) -> void:
	g.hold(); var sim := g.sim; var p := sim.player; var o := []
	for k: String in p.items:
		if Goods.worth(k) < 2.0 or k in ["cigarettes", "aspirin", "magazine"] or sim.theft.unpaid.any(func(q: Dictionary) -> bool: return q.k == k and q.b == b.id): continue
		o.append({"text": "%s   $%.2f" % [Goods.a(k).left(1).to_upper() + Goods.a(k).substr(1), sim.theft.price(sim, k, Theft.PAWN if paper else Theft.FENCE)], "fn": func() -> void:
			var got := sim.theft.sell(sim, k, b.id, paper); Sound.ui("register" if paper else "paper", -8.0)
			if paper: g.hint("slip", "He writes a slip: the thing, the date, my name. The police come and read the slips.", 7.0)
			g.hud.note("$%.2f." % got, 2.0); selling(b, paper)})
	o.append({"text": "Never mind", "fn": func() -> void: g.counter(b) if paper else null})
	g.hud.choose("Sell something" if paper else "The man by the jukebox", o, ("\"Sign here. Print it, too.\"" if paper else "\"I don't write things down. That's why it's less.\"") if o.size() > 1 else "\"You haven't got anything.\"")
