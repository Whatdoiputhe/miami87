class_name Work
extends RefCounted
## The job, over months: whoever hands him the keys at ten, a manager who counts, raises nobody celebrates, and the next store when this one is done with him.
## What it remembers is in PlayerState.work, so it saves and survives skipped months.

## id, when it can be said, [their line, [his answer, their reply, trust, steadiness] x2]
const TALK := [
	["first", "", "You're the new nights? {me}. The register sticks on the seven. Hit it, don't ask it.", ["\"Hit it how?\"", "Like it owes you.", .10, .02], ["Nod", "Okay. Quiet. Quiet's good on nights.", .04, .0]],
	["cot", "", "There's a cot in the back. Nobody told you about it and there isn't one.", ["\"What cot?\"", "You're going to do fine here.", .10, .02], ["\"I don't sleep.\"", "Everybody says that the first month.", .03, .0]],
	["why", "", "Why nights? You could ask for days. I'd trade you.", ["\"It's quieter.\"", "Quieter than what?", .03, .0], ["\"I don't like the sun.\"", "In Miami. Okay.", .05, .01]],
	["tape", "", "I put the coffee on fresh. I put a sticker on it with the time. You'd be amazed what people drink.", ["\"Thanks.\"", "Somebody's got to be the first person who's nice to you today.", .10, .03], ["Look at the sticker", "...Nine fifty-one. I know. I'm a very exciting person.", .06, .02]],
	["cousin", "n.trust > .15", "My cousin's getting married Saturday. I'm supposed to bring somebody. I'm bringing a casserole.", ["\"Casserole's good company.\"", "It doesn't dance either.", .10, .03], ["\"Congratulations to them.\"", "That's what I said. In that voice.", .04, .01]],
	["shoes", "p.shoes > .1", "What'd you step in? That's all the way from the door.", ["\"Paint.\"", "Huh. Dries brown.", -.06, -.01], ["Get the mop", "I'm not mad. I just mopped, is all.", .0, .0]],
	["hand", "p.pain() > .08", "What'd you do to your hand?", ["\"Box cutter.\"", "We don't have a— Oh. At home. Okay. There's a kit under the lottery tickets.", -.04, .0], ["\"It's nothing.\"", "It's a lot of nothing. It's on the counter.", -.05, -.01]],
	["beard", "p.beard > .75", "You growing that on purpose?", ["\"Trying it out.\"", "You look like somebody's album cover.", .06, .02], ["\"I forgot.\"", "You forgot your face.", .02, .0]],
	["tired", "p.fatigue > .7", "You look like you've been up since Sunday.", ["\"I have.\"", "Go sit in the cooler for five minutes. I'll stay. Go on.", .08, .03], ["\"It's the lights.\"", "It's not the lights.", .0, -.01]],
	["heat", "month in [6, 7, 8, 9]", "Ninety-one degrees at ten at night. A man came in and just stood in front of the milk.", ["\"Did he buy any?\"", "He apologized to it.", .08, .03], ["\"I'd do the same.\"", "I know. I've seen you.", .05, .02]],
	["cold", "month in [12, 1, 2]", "It's fifty-five out and a woman came in wearing a fur. A whole fur. She was so happy.", ["\"Once a year.\"", "That's what she said!", .08, .03], ["\"Good for her.\"", "You say things like a person reading them.", .02, .0]],
	["robbed", "days > 60", "Place on Washington got held up again. Kid with a steak knife. He took the money and a pack of gum and he said thank you.", ["\"What would you do?\"", "Give it to him. It's not my gum.", .06, .01], ["\"I'd give him the gum.\"", "You are so strange. I mean that nicely.", .08, .02]],
	["fear1", "stage == 1", "You hear about these people getting hurt? Walk me to my car. It's right there. I just want somebody to see me get in it.", ["Walk {them} to the car", "Okay. Okay, that's silly. Thank you. Lock it after me, don't laugh.", .14, .02], ["\"You'll be fine.\"", "That's what everybody was, before.", -.02, -.01]],
	["fear2", "stage >= 2", "I bought one of those whistles. For the keys. My sister's got a gun and I've got a whistle.", ["\"Blow it.\"", "In here? ...I don't want to. What if I blow it and nobody looks.", .06, -.01], ["\"You won't need it.\"", "You don't know that. Why do you always talk like you know that?", -.04, -.03]],
	["fear3", "stage >= 2 and n.trust > .2", "Can I ask you something? You're out there every night. You ever see him? Like, do you think he comes in here?", ["\"Everybody comes in here.\"", "Don't. Don't say it like that.", -.05, -.04], ["\"He'd need cigarettes.\"", "...I'm going to be thinking about that for a week.", -.02, -.02]],
	["reward", "reward > 0", "Twenty thousand dollars. I went through everybody I know. I did, I made a list. You're on it. Everybody's on it!", ["\"What number am I?\"", "...I didn't number it.", -.05, -.04], ["Laugh", "See? He laughs. I'm crossing you off.", .08, .01]],
	["sketch", "face > .3", "They put a drawing up by the lottery machine. I took it down. It was looking at the customers.", ["\"Who does it look like?\"", "Nobody. ...You, a little. If you never slept. Well.", -.10, -.05], ["\"Put it back up.\"", "Yeah. Yeah, you're right. We should.", .06, -.02]],
	["cops", "asked", "A detective was in, before you. Brown jacket. He wanted to see the time cards. Just ours, I think everybody's.", ["\"What did you tell him?\"", "That you're never late. That's good, right?", .02, -.03], ["\"He's just doing his job.\"", "That's what he said about you.", -.03, -.03]],
	["sick", "p.missed > 0", "Where were you? I stayed till four. I'm not mad. I'm a little mad.", ["\"I'll make it up.\"", "You'll do my inventory. Congratulations.", .06, .01], ["\"I was sick.\"", "You sound the same as always.", -.05, -.01]],
	["six", "p.shifts > 110", "You know you've been here longer than the ice machine?", ["\"Which one?\"", "Both of them.", .08, .02], ["\"It's just nights.\"", "It's just nights, he says. It's a year. They should give you a pin.", .06, .02]],
	["leave", "p.shifts > 260 and n.trust > .3", "I'm thinking about dental hygiene. Don't laugh. It's nine months and then you wear white and nobody holds you up.", ["\"You'd be good.\"", "You think so? You're the first person who didn't say 'teeth?'", .12, .04], ["\"Who'd make the coffee?\"", "You would. God help them.", .06, .01]],
	["same", "p.shifts > 30", "Slow. Man bought a map. Woman returned an onion.", ["\"Returned it?\"", "She'd peeled it.", .05, .02], ["\"Goodnight, {me}.\"", "Night. Don't let the cooler scare you.", .05, .02]],
	["same2", "p.shifts > 45", "All yours. Nothing happened. I want that on my stone.", ["\"I'll see to it.\"", "He'll see to it.", .05, .02], ["Take the keys", "Goodnight, stranger.", .03, .01]],
	["same3", "p.shifts > 60", "The seven's sticking again.", ["\"Like it owes me.\"", "There you go.", .06, .03], ["Take the keys", "Night.", .02, .0]]]

static func boss(b: Dictionary) -> String: return ["Mr. Pruitt", "Mrs. Lazo", "Mr. Bettencourt", "Mr. Abreu", "Miss Fontaine"][int(b.id) % 5]
static func place(sim: CitySim) -> Dictionary: return sim.map.buildings[sim.player.job_b]

## The person whose jacket is on the hook at ten.
static func mate(sim: CitySim) -> Npc:
	var w: Dictionary = sim.player.work; var id: int = w.get("with", -1)
	if id >= 0 and sim.people[id].work == sim.player.job_b and sim.people[id].alive and not sim.people[id].gone and not sim.people[id].has_meta("moved"): return sim.people[id]
	for n in sim.people: if n.work == sim.player.job_b and n.alive and not n.gone and not n.down() and not n.in_custody and not n.has_meta("moved"): w["with"] = n.id; return n
	return null

## What the relief says tonight: {} most nights.
static func handover(sim: CitySim, r: RandomNumberGenerator) -> Dictionary:
	var w: Dictionary = sim.player.work; var was: int = w.get("with", -1); var n := mate(sim); var now := sim.clock.day_index()
	if was >= 0 and (n == null or n.id != was) and not w.get("lost", []).has(was):
		w["lost"] = w.get("lost", []) + [was]; var m := sim.people[was]
		return {"gone": m, "line": "Somebody has taken %s's apron off the hook and folded it." % m.first_name() if not m.alive else "A different hand on the coffee sticker. %s doesn't work here any more." % m.first_name()}
	if n == null or n.alarm != "": return {}
	var said: Dictionary = w.get("said", {}); w["said"] = said
	if not said.is_empty() and r.randf() > .5: return {}
	var env := {"n": n, "p": sim.player, "month": sim.clock.date().month, "stage": sim.media.stage, "days": now - int(w.get("since", 0)), "reward": sim.media.reward, "face": sim.identity_pressure(), "asked": sim.cases.interviews.any(func(i: Dictionary) -> bool: return i.who == -1) and sim.media.killings > 0}
	var urgent := ["shoes", "hand", "sick", "fear1", "fear2", "sketch", "cops", "tired"]
	for only: bool in [true, false]:
		for t: Array in TALK:
			if only != (t[0] in urgent) or now - int(said.get(t[0], -9999)) < (75 if t[0] in urgent or (t[0] as String).begins_with("same") else 9999): continue
			if t[1] != "" and not _true(t[1], env): continue
			said[t[0]] = now; var them := "her" if n.sex == 1 else "him"; var f := func(s: String) -> String: return s.replace("{me}", n.first_name()).replace("{them}", them)
			return {"who": n, "id": t[0], "line": f.call(t[2]), "say": [t[3], t[4]].map(func(a: Array) -> Array: return [f.call(a[0]), f.call(a[1]), a[2], a[3]])}
	return {}

static var _ex := {}
static func _true(what: String, env: Dictionary) -> bool:
	if not _ex.has(what):
		var e := Expression.new(); _ex[what] = e
		if e.parse(what, PackedStringArray(env.keys())) != OK: push_error("work: " + what)
	return (_ex[what] as Expression).execute(env.values()) == true

static func answer(sim: CitySim, n: Npc, a: Array) -> void:
	n.trust = clampf(n.trust + a[2], 0.0, 1.0); sim.player.stability = clampf(sim.player.stability + a[3], 0.0, 1.0); sim.player.talked[str(n.id)] = sim.clock.seconds; n.knows_player = true
	if a[2] < -.03: n.suspicion = minf(1.0, n.suspicion + .06)

## The envelope, and what the manager says with it. [line, extra note]
static func payday(sim: CitySim) -> Array:
	var p := sim.player; var w := p.work; var k: int = w.get("step", 0); var good := p.shifts - int(w.get("from", 0))
	if k == 0 and good >= 40 and p.missed < 2: w["step"] = 1; w["raise"] = .15; return ["Fifteen cents. Don't spend it all in here.", "A raise. Fifteen cents an hour."]
	if k == 1 and good >= 150 and p.missed < 3: w["step"] = 2; w["raise"] = .40; return ["I'm putting you down as night manager. There's nobody else on nights. It's a quarter an hour.", "I am the night manager. I manage the night."]
	if k == 2 and good >= 420: w["step"] = 3; w["raise"] = .65; return ["You ever think about days? No. No, I didn't think so. Here.", "Another quarter. %s didn't look up." % boss(place(sim))]
	if p.warned == 2 and not w.has("w2"): w["w2"] = true; return ["That's twice. I've got a nephew who wants this job. He's an idiot, but he comes in.", "Warned at work."]
	return []

## --- the next one ---
static func hiring(sim: CitySim, b: Dictionary) -> bool:
	return sim.player.fired and b.kind == "mart" and b.id != sim.player.work.get("last", -1) and hash("%d %d" % [b.id, sim.clock.day_index() / 24]) % 5 < 2

static func ask(g: Game, b: Dictionary) -> void:
	var sim := g.sim; var p := sim.player; var who := boss(b); g._hold(); var old: String = "the Night Owl" if p.work.get("last", p.job_b) == sim.map.named("Night Owl Mart").id else sim.map.buildings[p.work.get("last", p.job_b)].name
	if p.blood > .12: g.hud.say(who, "Is that— No. No, the position's filled. Please go."); p.stress = minf(1.0, p.stress + .08); return
	var try_ := func(k: float, yes: String, no: String) -> void:
		if g.talk_r.randf() < k - .18 * float(p.beard > .6) - .2 * p.shoes: take(sim, b); Sound.ui("paper", -6.0); g.hud.say(who, yes); p.notes.append("I have a job. %s, ten to six, off Sundays and Wednesdays." % b.name)
		else: p.work["no_%d" % b.id] = sim.clock.day_index(); g.hud.say(who, no)
	if sim.clock.day_index() - int(p.work.get("no_%d" % b.id, -99)) < 12: g.hud.say(who, "I said I'd call. I didn't call."); return
	g.hud.choose(who, [{"text": "\"I worked nights at %s.\"" % old, "fn": try_.bind(.72, "I know it. I'll call them. ...No I won't, I need somebody tonight. Ten to six.", "I called over there. They said you stopped coming in. I'm sorry.")},
		{"text": "\"I don't mind nights.\"", "fn": try_.bind(.5, "Nobody says that. Ten to six. Bring your own coffee.", "Everybody minds nights. I'll call you.")},
		{"text": "\"Somebody has to do it. With all this going on.\"", "off": sim.media.stage < 2, "fn": try_.bind(.9, "My last one quit over it. You're not scared? ...Good. Ten to six.", "...Say that again? No. Never mind. We're fine.")}, {"text": "Buy something instead", "fn": g.counter.bind(b)}], "HELP WANTED, NIGHTS. The card has been in the window long enough to fade.")

static func take(sim: CitySim, b: Dictionary) -> void:
	var p := sim.player; for n in sim.people: if n.work == p.job_b and n.home != p.home and n.trust < .1: n.knows_player = false
	p.job_b = b.id; p.fired = false; p.missed = 0; p.warned = 0; p.worked_today = sim.clock.day_index() if sim.clock.hour() > 22.5 else -1
	p.work = {"since": sim.clock.day_index(), "from": p.shifts, "last": p.work.get("last", -1), "jobs": int(p.work.get("jobs", 1)) + 1}
	for n in sim.people: if n.work == b.id: n.knows_player = true
