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
	var best: Npc = null
	for n in sim.people:
		if n.home != sim.player.home or n.minor or n.job in ["homeless", "tourist"]: continue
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
	if g.hints.get("beat_day", -1) == day: return
	if n and not n.alive and not g.hints.has("mourned"):
		g.hints["mourned"] = true; g.hints["beat_day"] = day; g.sim.player.stability = maxf(0.0, g.sim.player.stability - .10)
		g.hud.say("", "No radio across the hall. No radio yesterday, either.", 5.0); g.sim.player.notes.append("Nobody knocks any more."); return
	var d := g.sim.clock.date()
	if d.month == 7 and d.day >= 12 and d.day < 26 and g.hints.get("year", 0) != d.year: g.hints["year"] = d.year; anniversary(d.year - 1986); return
	var k: int = g.hints.get("beat", 0)
	if k >= BEATS.size(): return
	var b: Array = BEATS[k]
	if day < b[0] or h < b[2] or h > b[3]: return
	if b[1] == "door" and (n == null or not n.alive or n.gone or n.down() or n.in_custody): g.hints["beat"] = k + 1; return
	g.hints["beat_day"] = day; g.hints["beat"] = k + 1
	call_on(b, n)

func call_on(b: Array, n: Npc) -> void:
	var door: bool = b[1] == "door"; var who := n.first_name() if door and n.knows_player else "Neighbor" if door else "Ellen"; var q: Array = b[4]
	g._hold(); Sound.at("knock" if door else "phone_ring", g.player.position + g.player.forward() * 2.0, 0.0)
	var open := func() -> void:
		g._hold()
		if door: g.guest_in(n.look, n.age, true); n.knows_player = true; Sound.at("door_open", g.player.position, -6.0); Sound.voice(n.sex, g.player.position, 0.0)
		else: g.player.pose = "phone"; Sound.voice(1, g.player.position, -4.0)
		if door and g.sim.player.blood > .15:  # nobody unsees that
			g.hud.say(who, "I made... What is that? Is that... No. No, I'll come back."); g.sim.remember(n, "blood_person", g.sim.player.pos, Senses.observe(g.sim.rng.witness, g.sim.player.attrs(), .95, .4, false, 1.0), .95, .4, g.sim._recent_incident(g.sim.player.pos)); n.memories[-1].named = true; g.hints["bond"] = -2
			g.sim.player.stress = minf(1.0, g.sim.player.stress + .25); g._release_soon(); return
		var o := []
		for a: Array in [q[1], q[2]]: o.append({"text": a[0], "fn": func() -> void: _answer(a, who, n if door else null)})
		g.hud.say(who, q[0], 7.0)
		if door and g.sim.media.killings > 0 and not g.hints.has("warned"): g.hints["warned"] = true; g.hud.say(who, "And lock your door. You've seen the paper.")
		g.hud.choose(who if who != "Neighbor" else "Someone from across the hall", o, "", false)
	g.hud.choose("Someone knocks" if door else "The hall phone is ringing", [{"text": "Open the door" if door else "Answer it", "fn": open}, {"text": "Don't answer", "fn": func() -> void: g.sim.player.stability = maxf(0.0, g.sim.player.stability - .01); g.hud.say("", "I stand very still until the steps go away." if door else "Nine rings. Then the hall is quiet.")}])

func _answer(a: Array, who: String, n: Npc) -> void:
	var p := g.sim.player
	g.hud.say(who, a[1]); g.hints["bond"] = bond() + int(a[2]); p.stability = clampf(p.stability + a[3], 0.0, 1.0); p.stress = maxf(0.0, p.stress - .03)
	if n: n.trust = clampf(n.trust + .15 * int(a[2]), 0.0, 1.0)
	if a[0] == "Take the plate": p.hunger = maxf(0.0, p.hunger - .5)
	p.notes.append((a[5] as String) % n.first_name() if n and "%s" in a[5] else a[5])
	if int(a[4]) > 0: g.pass_time(float(a[4]), "")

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
