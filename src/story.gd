class_name Story
extends RefCounted
## The few people who would notice if he were gone: whoever lives across the hall, and a sister on the hall phone.
## Everything it remembers lives in game.hints, so it saves. One thing a day at most, and only at home.

## day it can first happen, who, hours, [title, line, [answer, reply, bond, steadiness, minutes, note] x2]
const BEATS := [
	[1, "door", 9.0, 21.5, ["I made too much rice. I always make too much rice. You're the one who works nights, aren't you?", ["Take the plate", "Bring the plate back whenever. I'm just across the hall.", 1, .03, 0, "The neighbor across the hall is called %s. There was rice."], ["\"I'm fine, thank you.\"", "Everybody's fine. Good night, then.", 0, -.01, 0, "Somebody across the hall knocked. I said I was fine."]]],
	[3, "door", 9.0, 21.5, ["It's only a light bulb. But I can't get up on the chair any more, and the kitchen's been dark since Tuesday.", ["Change the bulb", "Look at that. Look at that! I'd forgotten the wallpaper was green.", 1, .04, 20, "I changed a light bulb for %s. My hands were steady."], ["\"Ask the landlord.\"", "I asked him in April.", -1, -.02, 0, "%s's kitchen is still dark."]]],
	[5, "phone", 10.0, 23.0, ["It's Ellen. You don't have to talk. I just wanted to hear if you'd pick up.", ["\"I'm sleeping better.\"", "Are you? ...Okay. Okay, good. I'll call again.", 1, .04, 0, "Ellen called. I told her I sleep."], ["Say nothing", "I can hear you breathing, dummy. That's enough. That's fine.", 0, .01, 0, "Ellen called. I didn't say anything. She stayed on anyway."]]],
	[8, "door", 9.0, 21.5, ["I hear you walking at night, when you're off. No, no, I like it. It means somebody's up.", ["\"I'll walk softer.\"", "Don't you dare.", 1, .03, 0, "%s listens to me walk."], ["\"What do you hear?\"", "...Just walking. What else would I hear?", -1, -.04, 0, "%s listens to me walk. I should remember that."]]],
	[11, "phone", 10.0, 23.0, ["It's me. It'll be a year in July. I don't know what I'm asking. Do you think about it?", ["\"Every day.\"", "...Me too. I never know what you mean, but me too.", 1, .02, 0, "Ellen knows there's something. She doesn't know what."], ["\"Think about what?\"", "Right. Never mind. Eat something, okay?", 0, -.02, 0, "I lied to Ellen. She let me."]]],
	[14, "door", 9.0, 21.5, ["This is the spare. If you don't hear my radio by noon some day, you come in. Don't knock. Just come in.", ["Take the key", "There. Now I can stop thinking about it.", 1, .03, 0, "I have a key to %s's door. Somebody gave me a key."], ["\"You shouldn't give me that.\"", "Who else would I give it to?", 1, .05, 0, "%s tried to give me a key. I said no. That was the right thing. I think that was the right thing."]]],
	[18, "door", 9.0, 21.5, ["My son wants me up in Ohio. He's found a place with a nurse. I said I'd have to ask my neighbor.", ["\"You should go.\"", "Maybe. In the fall. When it's less hot. You'd write?", 0, .02, 0, "%s might move to Ohio. That would be good. That would be safest."], ["\"I'd miss the rice.\"", "Well, that settles that.", 1, .05, 0, "I said I'd miss something. It was true when I said it."]]],
	[23, "phone", 10.0, 23.0, ["I could come down for a weekend. See the water. See you. Should I?", ["\"Come in July.\"", "Really? ...Really. Okay. I'm writing it on the calendar in pen.", 1, .05, 0, "Ellen is coming in July. I said yes."], ["\"Not yet.\"", "Okay. You say when.", 0, .0, 0, "I told Ellen not yet."]]]]

var g: Game
var _wait := 8.0

static func neighbor(sim: CitySim) -> Npc:
	var best: Npc = null; var across: int = sim.years.told.get("across", -1)  # once the first one has gone to Ohio: whoever has that flat now
	for n in sim.people:
		if across >= 0 and n.unit != across: continue
		if n.home != sim.player.home or n.minor or n.job in ["homeless", "tourist"] or n.has_meta("moved") or not n.alive and sim.clock.seconds - n.died > 40.0 * 86400.0: continue
		if best == null or n.age > best.age: best = n
	return best

func at_home() -> bool:
	var p := g.sim.player
	if p.evicted or p.home < 0: return false
	var b: Dictionary = g.sim.map.buildings[p.home]; var u: Dictionary = b.plan.units[p.unit]; var q := CityMap.to_local(b, p.pos)
	return q.x > u.u0 and q.x < u.u1 and q.y > u.v0 and q.y < u.v1

func bond() -> int: return g.hints.get("bond", 0)

func update(dt: float) -> void:
	if not g.player.control or g.hud.busy() or g.sim.police.pursuing or g.sim.player.dragging >= 0 or not g.visit.is_empty() or not at_home(): _wait = 8.0; return
	_wait -= dt
	if _wait > 0.0: return
	_wait = 20.0
	var day := g.sim.clock.day_index(); var h := g.sim.clock.hour(); var n := neighbor(g.sim)
	hang()
	if g.hints.get("beat_day", -1) == day: return
	if n and not n.alive and not g.hints.has("mourned"):
		g.hints["mourned"] = true; g.hints["beat_day"] = day; g.sim.player.stability = maxf(0.0, g.sim.player.stability - .10)
		g.hud.say("", "No radio across the hall. No radio yesterday, either.", 5.0); g.sim.player.notes.append("Nobody knocks any more."); return
	var d := g.sim.clock.date()
	if d.month == 7 and d.day >= 12 and d.day < 26 and g.hints.get("year", 0) != d.year: g.hints["year"] = d.year; anniversary(d.year - 1986); return
	var last: int = g.hints.get("beat_day", -9)
	if day > 6 and day - last >= 3:
		for l: Array in Life.ALL:
			if g.hints.has("life_" + l[0]) or h < l[2] or h > l[3] or l[1] in ["door"] and (n == null or n.gone or n.down() or not n.alive or n.in_custody): continue
			if not Life.when(l[0], g, n): continue
			g.hints["life_" + l[0]] = day; g.hints["beat_day"] = day; g.hints["life_seen"] = day; call_on(l.slice(0, 4) + [_say(l[4], n)] if l[0] == "" else ["", l[1], l[2], l[3], _say(l[4], n)], n); return
	g.hints["life_seen"] = day
	var k: int = g.hints.get("beat", 0)
	if k >= BEATS.size():
		if day - last > 26 and h > 10.0 and h < 23.0:
			var c: int = g.hints.get("chatter", 0); var many := Life.ONCE_A_MONTH.size(); var q: Array = Life.ONCE_A_MONTH[c % many if c < 5 else 5 + (c - 5) * 7 % (many - 5)]; if c >= many and day - last < 45: return
			if c >= many: q = ["It's me. I haven't got anything. Can we just stay on a minute?", "Stay on", "...Okay. That was good. Good night.", "\"I have to go.\"", "I know you do. Go."]  # she has said what she has to say
			g.hints["chatter"] = c + 1; g.hints["beat_day"] = day; call_on(["", "phone", 0, 0, [q[0], [q[1], q[2], 1, .03, 0, "Ellen called."], [q[3], q[4], 0, .01, 0, "Ellen called."]]], n)
		return
	var b: Array = BEATS[k]
	if day < b[0] or h < b[2] or h > b[3]: return
	if b[1] == "door" and (n == null or not n.alive or n.gone or n.down() or n.in_custody): g.hints["beat"] = k + 1; return
	g.hints["beat_day"] = day; g.hints["beat"] = k + 1
	call_on(b, n)

## The boat {n} gave him, once it is up.
var _boat: Node3D
func hang() -> void:
	if _boat != null or not g.hints.has("boat"): return
	var p := g.sim.player; if p.home < 0: return
	var b: Dictionary = g.sim.map.buildings[p.home]; var u: Dictionary = b.plan.units[p.unit]; var best := Vector2.INF; var side := 1.0; var score := -1.0
	for e: float in [1.0, -1.0]:
		var x: float = u.u0 + .14 if e > 0 else u.u1 - .14
		for k in 12:
			var v := lerpf(u.v0 + .8, u.v1 - .8, k / 11.0); var room := 3.0
			for i: Dictionary in b.plan.items: if absf(i.u - x) < 1.1: room = minf(room, absf(i.v - v))
			for w: Dictionary in b.plan.get("walls", []): if w.has("a") and Geometry2D.get_closest_point_to_segment(Vector2(x + e * .5, v), w.a, w.b).distance_to(Vector2(x + e * .5, v)) < .5: room = -1.0
			if room > score: score = room; best = Vector2(x, v); side = e
	var s := Shape.new(); s.box("i.wood", Vector3.ZERO, Vector3(.62, .46, .03), Shape.tint("5a3a24")); s.box("i.label", Vector3(0, 0, .018), Vector3(.54, .38, .004), Shape.tint("8fb8c8")); s.box("i.label", Vector3(0, -.10, .021), Vector3(.54, .18, .004), Shape.tint("2f6a88"))
	s.quad("i.label", Vector3(-.12, -.04, .025), Vector3(.14, -.04, .025), Vector3(.10, -.09, .025), Vector3(-.09, -.09, .025), Shape.tint("7a3a24")); s.quad("i.label", Vector3(.02, -.03, .025), Vector3(.12, -.03, .025), Vector3(.02, .13, .025), Vector3(.02, .13, .025), Shape.tint("f0ead8")); s.quad("i.label", Vector3(-.10, -.03, .025), Vector3(.0, -.03, .025), Vector3(.0, .10, .025), Vector3(.0, .10, .025), Shape.tint("e0d8c0"))
	_boat = s.node(); var at := CityMap.local(b, best.x, best.y); var on := CityMap.local(b, best.x + side, best.y); g.world.add_child(_boat); _boat.position = at + Vector3(0, 1.62, 0); var n := on - at; _boat.rotation.y = atan2(n.x, n.z); _boat.rotation.z = -.03

func _say(q: Array, n: Npc) -> Array:
	var o := [Life.text(q[0], g, n)]; for a: Array in [q[1], q[2]]: o.append([Life.text(a[0], g, n), a[1], a[2], a[3], a[4], Life.text(a[5], g, n)])
	return o

## Ellen, as a person who can stand in a doorway.
func sister() -> Npc:
	var r := RandomNumberGenerator.new(); r.seed = 61; var e := Population.person(r, -7, 34, 1, "en"); e.name = "Ellen"; e.job = "clerk"; Population.dress(e, r); e.look.skin = "d59f7c"; e.look.head = "f_long"; e.look.body = "f_blouse"; e.knows_player = true; return e

func call_on(b: Array, n: Npc) -> void:
	if b[1] == "slot": _card(b[4]); return
	if b[1] == "sister": n = sister()
	var door: bool = b[1] in ["door", "sister"]; var who := n.first_name() if door and n.knows_player else "Neighbor" if door else "Ellen"; var q: Array = b[4]
	if q[0].begins_with("It's me, it's only the rent man"): who = "Landlord"
	elif q[0].begins_with("It's only the rent man"): who = "Landlord"
	elif q[0].begins_with("It's the store"): who = "Manager"
	elif q[0].begins_with("Don't mind this, I'm asking"): who = "Writer"
	g._hold(); Sound.at("knock" if door else "phone_ring", g.player.position + g.player.forward() * 2.0, 0.0)
	var open := func() -> void:
		g._hold()
		if door: g.guest_in(n.look, n.age, true); n.knows_player = true; Sound.at("door_open", g.player.position, -6.0); Sound.voice(n.sex, g.player.position, 0.0)
		else: g.player.pose = "phone"; Sound.voice(0 if who == "Manager" else 1, g.player.position, -4.0)
		if door and g.sim.player.blood > .15:  # nobody unsees that
			g.hud.say(who, "I made... What is that? Is that... No. No, I'll come back."); g.sim.remember(n, "blood_person", g.sim.player.pos, Senses.observe(g.sim.rng.witness, g.sim.player.attrs(), .95, .4, false, 1.0), .95, .4, g.sim._recent_incident(g.sim.player.pos)); n.memories[-1].named = true; g.hints["bond"] = -2
			g.sim.player.stress = minf(1.0, g.sim.player.stress + .25); g._release_soon(); return
		var o := []
		for a: Array in [q[1], q[2]]: o.append({"text": a[0], "fn": func() -> void: _answer(a, who, n if door else null)})
		if who in ["Landlord", "Writer"]: g.guest_in(landlord().look if who == "Landlord" else writer().look, 57 if who == "Landlord" else 38, true)
		g.hud.say(who, q[0], 7.0)
		if door and who not in ["Ellen", "Landlord", "Writer"] and g.sim.media.killings > 0 and not g.hints.has("warned"): g.hints["warned"] = true; g.hud.say(who, "And lock your door. You've seen the paper.")
		g.hud.choose(who if who != "Neighbor" else "Someone from across the hall", o, "", false)
	g.hud.choose("Someone knocks" if door else "The hall phone is ringing", [{"text": "Open the door" if door else "Answer it", "fn": open}, {"text": "Don't answer", "fn": func() -> void: g.sim.player.stability = maxf(0.0, g.sim.player.stability - .01); g.hud.say("", "I stand very still until the steps go away." if door else "Nine rings. Then the hall is quiet.")}])

func _answer(a: Array, who: String, n: Npc) -> void:
	var p := g.sim.player
	if a[1] != "": g.hud.say(who, a[1])
	_after(a, n); g.hints["bond"] = bond() + int(a[2]); p.stability = clampf(p.stability + a[3], 0.0, 1.0); p.stress = maxf(0.0, p.stress - .03)
	if n: n.trust = clampf(n.trust + .15 * int(a[2]), 0.0, 1.0)
	if a[0] == "Take the plate": p.hunger = maxf(0.0, p.hunger - .5)
	p.notes.append((a[5] as String) % n.first_name() if n and "%s" in a[5] else a[5])
	if int(a[4]) > 0: g.pass_time(float(a[4]), "")

func landlord() -> Npc:
	var r := RandomNumberGenerator.new(); r.seed = 19; var e := Population.person(r, -8, 57, 0, "en"); e.job = "retiree"; Population.dress(e, r); return e

func writer() -> Npc:
	var r := RandomNumberGenerator.new(); r.seed = 27; var e := Population.person(r, -9, 38, 1, "en"); e.job = "office"; Population.dress(e, r); e.look.body = "f_jacket"; return e

func _card(q: Array) -> void:
	g._hold(); Sound.at("paper", g.player.position + g.player.forward() * 1.5, 0.0); g.hud.say("", q[0], 11.0); var o := []
	for a: Array in [q[1], q[2]]: o.append({"text": a[0], "fn": func() -> void: _answer(a, "", null)})
	g.hud.choose("Something under the door", o, "", false)

## Some answers change more than a mood.
func _after(a: Array, n: Npc) -> void:
	var sim := g.sim; var p := sim.player
	match a[0]:
		"\"Call them, if it helps.\"": if p.kills > 0 and sim.rng.people.randf() < .5: sim.years.talk += .35
		"\"It's always somebody.\"": sim.years.talk = maxf(0.0, sim.years.talk - .10); sim.media.scare("South Beach", .04)
		"\"What did you see?\"", "\"Don't ever do that.\"", "\"You should try to sleep.\"": sim.years.talk += .08
		"\"I'll be there.\"", "Show her the water", "Go across and eat": p.urge *= .55; p.hunger = 0.0
		"Look at the photographs", "\"I'm not doing very well.\"", "\"I've been all right.\"", "\"It comes back.\"", "Put it by the bed", "\"To keep still.\"": p.urge *= .75
		"Take the key": var them := neighbor(sim); var k := Locks.key(them.home, them.unit) if them else ""; if k != "" and k not in sim.locks.keys: sim.locks.keys.append(k); Sound.ui("keys", -6.0) if Sound.has("keys") else Sound.ui("cloth", -6.0)
		"Hang it up": g.hints["boat"] = true; hang()
		"Carry the boxes down", "\"Stay.\"":
			var real := neighbor(sim); if real: g.hints["old_name"] = real.first_name(); if real and real.unit >= 0: sim.years.told["across"] = real.unit
			if real: sim.locks.keys.erase(Locks.key(real.home, real.unit)); await g.get_tree().create_timer(2.5).timeout; sim.years.leave_for_good(sim, real); g.hints["bond"] = 0

## Would the neighbor swear he was home? Only someone who likes him, and only once.
func vouch() -> bool:
	var n := neighbor(g.sim)
	if n == null or not n.alive or n.gone or bond() < 2 or g.hints.has("vouched"): return false
	g.hints["vouched"] = true; return true

## The twelfth of July. The first one was in 1986.
func anniversary(k: int) -> void:
	g._hold(); var p := g.sim.player; var clean := g.sim.clock.seconds - p.last_kill > 330.0 * 86400.0
	if k == 1 and p.kills > 0:
		g.hud.say("", "It's been a year since the first one. It has not been a year since the last.", 6.0); p.notes.append("July 12th. I meant to have a different thing to write here."); g._release_soon(); return
	if k == 1:
		g.hud.say("", "July 12th. A year.", 4.0)
		g.hud.choose("A year", [{"text": "\"One more. Then we'll see.\"", "fn": func() -> void: p.stability = minf(1.0, p.stability + .06); p.urge *= .7; p.notes.append("A year since. If I can do one I can do two."); g.hud.say("", "I say it out loud. Somebody's radio is on across the hall.")}, {"text": "Don't think about it", "fn": func() -> void: g.hud.say("", "It's only a date. Tomorrow's only a date.")}], "The fan turns. I haven't, since. I have a job and a key and a neighbor.", false); return
	if clean:
		g.hud.say("", "July 12th. %s years since the first. %s" % [["", "", "Two", "Three", "Four", "Five"][mini(k, 5)], "None since." if p.kills == 0 else "A whole year since the last."], 5.0)
		g.hud.choose("Another year", [{"text": "Let it be over", "fn": func() -> void: g.ending("quiet")}, {"text": "It isn't over", "fn": func() -> void: g.hud.say("", "It's only a date.")}], "Nothing in me says anything. I wait for it. Nothing.", false); return
	if k >= 6 and p.kills > 0:
		g.hud.choose("Six years", [{"text": "Let them stop looking", "fn": func() -> void: g.ending("cold")}, {"text": "Not yet", "fn": func() -> void: g.hud.say("", "Not yet.")}], "They moved the boxes to a basement on Flagler. I read that. A pipe burst down there in the spring.", false); return
	g.hud.say("", "July 12th. I count them. I don't count them out loud.", 5.0); g._release_soon()
