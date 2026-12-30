class_name Talk
## What residents say. Lines depend on work, mood, the news and what they know. Never on background.

const HELLO := {"retiree": ["Hot one, isn't it. My knees say rain.", "I've sat on this block since 1961. You learn everybody's shoes.", "You're the young man from the Seabreeze. You keep late hours."],
	"office": ["Sorry, I'm on my lunch.", "They moved us to the new typewriters. The screen kind.", "If my boss asks, you never saw me."],
	"clerk": ["Let me know if you need anything.", "Slow day. I counted the ceiling tiles twice.", "Register's been sticking since the humidity."],
	"cook": ["Kitchen's a hundred and ten degrees. Out here is winter.", "Don't order the snapper. You didn't hear it from me."],
	"hotel": ["Checkout's at eleven. Nobody has ever checked out at eleven.", "They say the whole street's getting painted pink for some TV show."],
	"bartender": ["What'll it be?", "Everyone's got a story. Most of them have the same one."],
	"nurse": ["I just came off a double. Be gentle.", "Drink water. I tell everybody. Nobody drinks water."],
	"labor": ["They pour concrete at six whether you slept or not.", "You looking for work? Ask at the labor hall early."],
	"nightlife": ["Paradiso, after midnight. Wear something that shines.", "Is my hair still up?"],
	"student": ["I have a final I haven't read for.", "Do you have a quarter? I need to call my mother."],
	"tourist": ["Excuse me, is the beach always this loud?", "We're from Ohio. Can you tell?"],
	"homeless": ["Spare some change? No? You looked at me, though. That's something.", "Nobody sees me, so I see everything."]}
const NATIVE := {"es": ["Ay, qué calor. Buenas.", "Buenas noches, vecino."], "ht": ["Bonswa. Kijan ou ye?", "Bonswa, vwazen."]}
const WARY := ["I don't really want to talk right now.", "Do I know you? Keep it moving, please.", "I'm not supposed to stop for strangers anymore."]
const SCARED := ["Please. Please don't.", "Stay back!", "I didn't see anything. I swear."]

static func hello(n: Npc, sim: CitySim, r: RandomNumberGenerator) -> Array:
	if n.fear > .62 and not n.knows_player: return [WARY[r.randi() % 3], ""]
	if sim.player.blood > .3: return ["Is that... are you bleeding?", ""]
	if sim.player.stress > .8: return ["You all right? You look like you haven't slept in a week.", ""]
	if n.lang != "en" and r.randf() < .3: return [NATIVE[n.lang][r.randi() % 2], {"es": "in Spanish", "ht": "in Haitian Creole"}[n.lang]]
	var l: Array = HELLO.get(n.job, HELLO.retiree)
	return [l[r.randi() % l.size()], ""]

static func news(n: Npc, sim: CitySim) -> String:
	var m := sim.media
	if m.killings >= 3: return "They're saying it's one person doing all of it. I push the dresser against the door now."
	if m.killings > 0: return "You read about it? Right here. I walked past that corner the same night."
	if n.fear > .3: return "Something happened over there. I don't know what. I've been sleeping badly."
	return "News? The hotel people want to knock down half of Ocean Drive. That's the news."

static func saw(n: Npc, sim: CitySim) -> String:
	for i in range(n.memories.size() - 1, -1, -1):
		var m: Dictionary = n.memories[i]
		if m.kind == "sighting" or m.kind.begins_with("heard"): continue
		var bits := []
		for a: String in m.attrs: if a in ["height", "build", "hair", "top"] and m.attrs[a][1] > .3: bits.append(Senses.ATTRS[a][m.attrs[a][0]])
		return "I saw something. I told the police%s. I don't like thinking about it." % (": " + ", ".join(bits) if bits else ", not that I was any help")
	for m: Dictionary in n.memories: if m.kind.begins_with("heard"): return "I heard a noise the other night near %s. Could have been a car. I hope it was a car." % sim.map.street_name_at(m.pos)
	return "Me? No. I mind my own business. That's how you get to be my age." if n.age > 60 else "No. Why, did something happen?"
