class_name Voices
## What is said out loud in a city that may or may not know it has a problem: across a counter, at a bus stop, on the air.
## {him} is whatever the papers call him, {late} the last name in the news, {place} where.

## nobody has put it together
const WAY := {
	"home": ["It's people in their beds. In their own beds.", "He was already inside. That's what I heard. He was already in there.", "I've got a chair under the knob. I know what a chair does. I've got one anyway.", "My sister's on my couch. She says it's my couch that's safe. It's a couch.", "The street's fine. It's going home I don't like."],
	"street": ["It's the alleys. I don't take the alley if it's on fire on the other side.", "I go around by the lights now. It's eleven minutes. I counted.", "I'm all right once I'm in. It's the getting in.", "I walk in the road. Let them honk."],
	"gun": ["Somebody dropped a pan in the kitchen and I was on the floor before I knew it.", "Two police cars for a backfire. I don't mind. I'd like three."],
	"car": ["I don't stand at the curb anymore. I stand at the building and I run for it.", "It had one headlight, they said. You know how many cars have one headlight?"],
	"ride": ["She was talking to him. Somebody saw them. Just talking.", "If a man asks you for help, that's him. That's what it's come to.", "I had a fellow offer me a ride in the rain. Nice fellow. I got soaked."]}

const CALM := ["News? The hotel people want to knock down half of Ocean Drive. That's the news.", "They fixed the light at Lincoln. It took them two years and a petition.", "My cousin's on the television. In the background. You can see his hat.",
	"The bus drivers beat the firemen four to two on Sunday and then they all sat in the same bar and argued about it.", "Somebody stole the propeller off the marina sign. Not off a boat. Off the sign.", "They're digging up Alton again. I think they lost something the first time.", "The pelican's back at the bait shop. They've stopped charging him.", "The man who reads the weather got married. To the woman who reads the traffic. So now you know why it's always clear on the causeway.", "Some lady won eleven thousand dollars at the dog track and tipped the bus driver fifty. It's all anyone wants to talk about.", "They're raising the causeway toll a nickel. Watch. It'll never go back down.", "There's a new place on Washington with sushi. Raw fish. On purpose."]
const ONE := ["You read about {late}? Right here. I walked past that corner the same night.", "They say it was somebody {late} knew. It's always somebody you know. Isn't it?", "It was in the paper, page six. Page six, a whole person.", "I didn't know {late}. I keep thinking I must have held a door for them once."]
## rumour: a pattern with the wrong edges
const TWO := ["My sister says it's the same man. The police say it isn't. My sister's usually right.", "That's how many now? And they keep telling us it's nothing to do with each other.", "I don't say anything. I just notice nobody sits out front any more.", "You hear people talk at the bus stop. I used to not hear people talk."]
## linked
const THREE := ["You've read about {him}? I push the dresser against the door now.", "They've got a number you can call. I called it. I don't even know anything.", "I look at men's hands on the bus. Isn't that awful? I look at their hands.", "My daughter wants me in Orlando until they catch him. I told her I don't run. I might run.",
	"A task force. That means a room with a coffee machine in it.", "{him}. They gave him a name. They ought to be ashamed, giving him a name."]
const FOUR := ["I sleep in the bathtub. It's got a lock and no window. Don't you laugh.", "Nobody goes out. You hear the ice machines. I never knew how loud the ice machines were.", "I don't open the door for my own brother after dark. He has to sing. We picked a song.", "If it's you I'm talking to, I'd like you to know I have a bat behind this counter.",
	"They found {late} near {place}. I used to eat lunch there.", "You shouldn't be out by yourself either. It isn't only women. He isn't choosy."]
## a year of nothing
const FADED := ["Remember when we were all so scared? Feels like somebody else's summer.", "They never got him, you know. They just stopped printing it.", "I took the second lock off. It took me a year to take it off."]

## overheard: two people who are not talking to you
const PAIRS := [
	[["He was sixty-one years old. Who does that?", "Somebody who wants a radio."], ["You're coming to Tía's on Sunday?", "If the car starts."], ["I told him, either the dog or me.", "And?", "It's a very nice dog."], ["Is that new?", "It's from Burdines. It was on the rack. It was almost on the rack."], ["They're filming on Tenth again.", "I got yelled at for owning a blue car."], ["What time does yours get home?", "What day is it?"],
		["Eleven dollars for a lobster.", "Did it at least know how to dance?"], ["She's leaving in June.", "She said that last June."]],
	[["That's two on this side since Easter.", "Two what? People die, Marta."], ["Walk me to the corner?", "It's right there.", "I know where it is. Walk me."], ["My super changed all the locks.", "Mine changed the price of the lock."], ["I heard he's a sailor.", "I heard he's a dentist.", "Who's saying dentist?"], ["Did you know {late}?", "To nod to.", "Me too. To nod to."]],
	[["{him}. Like he's a wrestler.", "Don't say it out here."], ["Where's your whistle?", "In my purse.", "What good is it in your purse?"], ["They had a sketch up at the laundry.", "It looked like Rubén.", "It looks like everybody. It looks like you."], ["I'm on the phone with my mother till I'm inside. Every night.", "The cord doesn't reach the door.", "So I leave the door."], ["You call me when you're in.", "Two rings.", "No. You talk. I want to hear you talk."],
		["He told the police where he was. They wrote it down like it was a joke.", "Where was he?", "...He wouldn't tell me."], ["Don't look. There's a man behind us.", "There's always a man behind us. It's a sidewalk."]],
	[["My cousin saw him.", "Your cousin saw Elvis."], ["If one more person buys a gun in my building I'm going to be shot by an accountant.", "Which accountant?"], ["They took Mr. Alvarez in for nine hours.", "Mr. Alvarez can't open a jar."], ["{late}'s mother sits in the window. All day.", "I know. I started going around the other way.", "I did too."], ["It's half past nine and there's nobody.", "There's him.", "Where?", "I mean somewhere. There's him somewhere."], ["Keep walking.", "I am walking.", "Faster than that."]]]

const DJ := ["This one's for everybody driving home with the windows up tonight.", "It's ten o'clock. Do you know who's walking you to your car?", "We had a caller who wouldn't give a name. We're not going to play it. We gave it to the police.", "Miami, it's eighty degrees and nobody's on the beach. You know why. Here's some music.", "The number again is five five five, oh one four two. You don't have to be sure."]

## A customer under the fluorescent light at three in the morning.
const COUNTER := [
	["Do you work here alone? At night? With all this going on?", "My husband's waiting in the car. He's watching us right now. So.", "I crossed the street twice coming here. There was a man. It was just a man.", "They ought to give you a button to press. Do you have a button?"],
	["Do you ever think he comes in here? He has to buy milk. Everybody has to buy milk.", "I bought a chain and a lock and another lock. I still came out for cigarettes. What does that say about me?", "You're the first person I've talked to since noon. I keep the door shut now.", "Would you stand in the door till I'm in my car? You don't have to do anything. Just stand there.",
		"Have you got anything heavier than that flashlight?", "The one in the paper. {late}. She used to come here, didn't she. Or he. I'm sorry. I don't know why I asked."]]

static func fill(t: String, sim: CitySim) -> String:
	var m := sim.media; var late := "them"; var place := "the water"
	if m.toll: late = m.toll[-1].name; place = sim.map.street_name_at(m.toll[-1].pos)
	elif m.flyers: late = m.flyers[-1].name
	return t.replace("{him}", m.him()).replace("{late}", late).replace("{place}", place)

static func level(n: Npc, sim: CitySim) -> int:
	var m := sim.media; var f: float = m.at(sim.map.area_at(n.pos)) if n else m.fear
	return 4 if m.stage == 3 and f > .4 else 3 if m.stage >= 2 else 2 if m.stage == 1 and m.toll.size() > 1 else 1 if m.toll and sim.clock.day_index() - m.toll[-1].day < 40 else 5 if m.moniker != "" else 0

static func news(n: Npc, sim: CitySim, r: RandomNumberGenerator) -> String:
	var m := sim.media; var k := level(n, sim)
	if k in [2, 3, 4] and not m.rumors.is_empty() and r.randf() < .34: return ["You know what I heard? ", "Don't repeat this. ", "This is from someone who'd know. "][r.randi() % 3] + str(m.rumors[r.randi() % m.rumors.size()].text)
	if k >= 2 and k < 5 and m.whispered >= 0 and m.whispered != n.id and r.randf() < .22:
		var w := sim.people[m.whispered]; return "I'm not saying anything. But %s, over by %s? Lives alone. Never says hello. I'm just not saying anything." % [w.name, sim.map.street_name_at(sim.map.buildings[w.home].door) if w.home >= 0 else "the next block"]
	var w_ := m.way(); if w_ != "" and k in [1, 2, 3, 4] and r.randf() < .45: return WAY[w_][r.randi() % WAY[w_].size()]
	var l: Array = [CALM, ONE, TWO, THREE, FOUR, FADED][k]
	return fill(Talk.fresh(l, r), sim)

static func pair(sim: CitySim, n: Npc, r: RandomNumberGenerator) -> Array:
	var k := level(n, sim); var l: Array = PAIRS[{0: 0, 1: 0, 2: 1, 3: 2, 4: 3, 5: 0}[k]]
	if r.randf() < [.72, .6, .5, .35, .2, .7][k]: var own := Lives.between(sim, n, r); if own: return own  # most of what people say has nothing to do with him
	return l[r.randi() % l.size()].map(func(t: String) -> String: return fill(t, sim))

static func counter(sim: CitySim, r: RandomNumberGenerator) -> String:
	var l: Array = COUNTER[1 if sim.media.stage >= 2 else 0]; return fill(l[r.randi() % l.size()], sim)
