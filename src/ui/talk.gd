class_name Talk
## What residents say. Lines depend on work, the hour, the weather, the news, what they know and how long they have known you.
## Never on background.

const LED := {
	"yes_ride": ["You don't mind? It's not far. ...It's a little far.", "Oh, thank God. My feet are done.", "Sure. Okay. Sure."], "yes_carry": ["Is it heavy? Never mind. Where's the car?", "I've got two arms. Lead on.", "All right. Five minutes."],
	"yes_visit": ["Just coffee? ...I could have a coffee.", "Okay. I should warn you, I talk.", "Nobody's asked me up for a coffee since March."], "yes_walk": ["I'd like that. I don't love this stretch.", "Two's better than one. Okay.", "You're going this way? Come on, then."],
	"no": ["No. Thank you. I'm fine.", "That's nice of you. No.", "I've got somebody coming.", "I'd rather walk. It's not you."], "no_fear": ["No. Get away from me.", "Are you serious? With everything that's going on?", "I don't know you. No. I'm going to stand over there now.", "That's what he does. That's what they said he does."],
	"uneasy": ["You're quiet.", "You don't talk much, do you?", "...Is this the way?", "I think I left something on. At home."], "stop": ["You can stop here. Here's fine.", "I'm going to go now. Okay? Okay.", "No, really. This is close enough. Stop."],
	"home": ["This is me. Thank you. You're a good person, you know that?", "That's my light. Good night. Get home safe.", "Thanks. I'd have been an hour."], "car": ["Okay. What are we lifting?", "This one? What do you need?"], "room": ["So this is you. It's... tidy.", "You don't have any pictures up.", "I'll sit here. Is here all right?"],
	"thanks": ["I should get back. This was nice.", "That's that, then. You take care."], "leave": ["I'm going to go. Don't walk with me.", "I changed my mind. Good night."], "bolt": ["Let me go! Somebody! Somebody!", "Get away from me! Help!"],
	"talk": ["My mother used to live on this block. It was all oranges then.", "You ever think about just driving to Georgia? Not for anything. Just to have done it.", "I had a cat. He moved in with the people downstairs. I still see him.", "Everybody I know says they're leaving. Nobody's left.", "What do you do, nights? You have a nights face.", "I like it when it's like this. Nobody wanting anything."]}

const HELLO := {
	"retiree": ["Hot one, isn't it. My knees say rain.", "You learn everybody's shoes, sitting here.", "You're the young man from the Seabreeze. You keep late hours.", "My doctor told me to walk. I walked. Now I'm sitting.", "They took out the good bench. This is the other bench.",
		"You want advice? Buy a hat.", "There were nine of us who played cards. There's three of us who play cards.", "Don't get up. I'm only passing. I'll be passing for about ten minutes."],
	"office": ["Sorry, I'm on my lunch.", "They moved us to the new typewriters. The screen kind.", "If my boss asks, you never saw me.", "I have a meeting about a meeting.", "They're giving us a plaque instead of a raise. It has my name spelled wrong.", "Don't let them put you by the window. Everyone thinks it's good. It's an oven.", "I've been carrying this folder since nine. There's nothing in it. Nobody stops you with a folder.",
		"Everybody on my floor is selling their boat."],
	"clerk": ["Let me know if you need anything.", "Slow day. I counted the ceiling tiles twice.", "Register's been sticking since the humidity.", "A man came in and bought forty light bulbs. I didn't ask.", "I'm supposed to say have a nice day. So.", "Inventory is Sunday. Pray for me.", "People put things back in the wrong place on purpose. I'm sure of it.", "Do you know how many people try to return a used towel?"],
	"cook": ["Kitchen's a hundred and ten degrees. Out here is winter.", "Don't order the snapper. You didn't hear it from me.", "I dream in tickets. Two eggs, side of toast, all night.", "The hood fan broke in March. They're waiting on a part.", "I cut myself so often the knife feels bad about it.", "You ever peel fifty pounds of onions? You stop crying. That's what worries me."],
	"hotel": ["Checkout's at eleven. Nobody has ever checked out at eleven.", "They say the whole street's getting painted pink for some TV show.", "Room nine's been asking for a quieter ocean.", "Somebody left a wedding dress in the closet. No note.", "You learn a lot about people from what they leave in the drawer.", "We have a pool. We have had a pool sign longer than we've had a pool."],
	"bartender": ["What'll it be?", "Everyone's got a story. Most of them have the same one.", "First one always tips. Last one always cries.", "I cut off a judge last night. Best part of my year.", "I water the plants with what they don't finish. The plants are doing great.", "Do me a favor and be boring tonight."],
	"nurse": ["I just came off a double. Be gentle.", "Drink water. I tell everybody. Nobody drinks water.", "Full moon last night. You'd think it's a story. It isn't a story.", "Somebody thanked me today. I didn't know what to do with my face.", "If you ever have to come in, come on a Tuesday morning.", "I can still hear the monitors when I'm in the shower.", "Wear shoes on the beach at night. Trust me on that one."],
	"labor": ["They pour concrete at six whether you slept or not.", "You looking for work? Ask at the labor hall early.", "See that building? I hung every door on the fourth floor. You'll never notice. That's how you know it's right.", "My back is fifty. The rest of me is thirty-four.", "They paid us in cash and an apology.", "Tuesday the crane didn't show. We sat and got paid to look at a hole.", "Never lend a man your good hammer."],
	"nightlife": ["Paradiso, after midnight. Wear something that shines.", "Is my hair still up?", "What day is it? No, don't tell me.", "I know the doorman. Everybody knows the doorman. The doorman doesn't know anybody.", "I lost a shoe on Saturday and somebody mailed it to me. Isn't that beautiful?", "I'm going to bed early tonight. Three, maybe."],
	"student": ["I have a final I haven't read for.", "Do you have a quarter? I need to call my mother.", "My roommate practices trumpet. Not plays. Practices.", "Did you know the whole beach is trucked in? The sand. It's from somewhere else.", "I changed my major again. My father doesn't know I changed it the first time.", "I sell my blood on Thursdays. It's legal. I looked it up."],
	"artist": ["I'm painting the hotels before they paint the hotels.", "I sold one. To my aunt.", "The light's no good until five. So neither am I.", "People ask what it means. I say forty dollars.", "I found a whole neon sign in an alley. It says VACANCY. It still works."],
	"tourist": ["Excuse me, is the beach always this loud?", "We're from Ohio. Can you tell?", "We paid for ocean view. If you lean, there's ocean.", "Is that a real flamingo? I saw one. I think it was plastic. It was in a yard.", "I've had sunscreen in my eye since Tuesday.", "Do you live here? Actually live here? All year?", "The brochure had a different color of water."],
	"pastor": ["Doors are open Sunday. Doors are open Wednesday too, but nobody believes me.", "The roof leaks over the third pew. The third pew has become very devout about sitting elsewhere.", "I'm going to visit somebody at the hospital. Would you like to tell me your name, so I have two people to think about?"],
	"idle": ["I'm between things.", "I'm supposed to be somewhere at two. It's all right. It's always two somewhere.", "I walk. It costs nothing.", "I had a car. Then I had a car payment. Now I have a bus pass.", "You got the time? Not that I need it."],
	"homeless": ["Spare some change? No? You looked at me, though. That's something.", "Nobody sees me, so I see everything.", "They hosed the alley. I had books in that alley.", "I used to do people's taxes. You'd be surprised who's lying.", "The shelter's full at six. They let you line up at four. So that's my day.", "Somebody left a whole sandwich on a wall. Wrapped. It's going to be a good one."]}
const NATIVE := {"es": ["Ay, qué calor. Buenas.", "Buenas. ¿Todo bien?", "Mira, qué cielo."], "ht": ["Bonswa. Kijan ou ye?", "Bonswa, vwazen.", "Cho anpil jodi a, wi?"]}
const WARY := ["I don't really want to talk right now.", "Do I know you? Keep it moving, please.", "I'm not supposed to stop for strangers anymore.", "Can you say it from over there?", "My husband's right behind me. He's parking.", "Whatever it is, no. I'm sorry. No.", "I've got my keys in my hand. I'm just telling you that."]
const RAIN := ["You're going to stand in this?", "It'll stop in ten minutes. It always stops in ten minutes. It's been an hour.", "I own four umbrellas. They're all at work.", "Look at the street. That's a river with parking.", "Smells good though, doesn't it. The first five minutes."]
const HEAT := ["It's too hot to be polite. Hello.", "I saw a dog refuse to cross the street.", "The steering wheel burned my hand. I have a mark.", "My air conditioner died in the night. We had a small service.", "They say it's not the heat. It's the heat."]
const COLD := ["Fifty degrees! I had to find my coat. It still had 1981 in the pocket.", "The iguanas are falling out of the trees. I'm not joking. Look up when you walk.", "You see everyone in their one sweater?"]
const DAWN := ["You're up early. Or late.", "This is the only good hour. Don't tell anybody.", "The street looks like it's been put back.", "Coffee first. Then you can talk to me."]
const LATE := ["It's late to be stopping people.", "I'm just getting home. Were you waiting for the bus?", "Can't sleep either?", "Everything open now is open for a reason.", "I thought you were somebody else. You walk like somebody else."]
const BEACH := ["You're standing in my sun.", "Is it just me or did the water move back?", "Something touched my foot out there. I'm done.", "I read the same page nine times. It's a wonderful page."]
const EATING := ["Let me chew, honey. Then ask me.", "The pie's better than it looks.", "They gave me somebody else's eggs. I'm keeping them."]
const BUSSTOP := ["Eleven minutes, it says. It has said eleven minutes since I sat down.", "If two come at once I'm taking it personally.", "You have change for a dollar? The driver won't make change."]
const BENCH := ["Sit, sit. It's a public bench. I only act like I own it.", "I come here for the breeze. You have to be patient about the breeze.", "See the third floor, with the plant? She waters it at four. That's my program."]
const WORKING := ["I'm working, but go ahead. I can hear and carry.", "Quick, before somebody sees me standing still.", "You need something, or are you just in the way? I don't mind either."]
const HOLIDAY := {"12-24": ["My tree has no needles left. It's a hat stand with lights.", "Merry Christmas. It's seventy-four degrees."], "12-25": ["Merry Christmas. You're not with anybody?", "Everything's closed but the ocean."], "12-31": ["Are you going out, or are you smart?", "One more day of this one."], "1-1": ["Happy New Year. Don't talk loud.", "I made a resolution. It's gone already."],
	"7-4": ["You going down to the water tonight? Everybody goes.", "My dog's in the bathtub until tomorrow."], "10-31": ["I bought candy. I ate the candy. I have the lights off.", "Someone went by dressed as a lobster. Nobody turned around."], "11-26": ["Something in my oven weighs more than I do.", "I'm bringing the rolls. They always give me the rolls."], "2-14": ["Do you know what they want for a rose today?", "I bought myself chocolates. It went very well."]}
const AGAIN := ["You again. Good.", "Oh, hello. I was just thinking about nothing.", "There you are. Same time as always.", "Hey. You owe me the end of a story, I think. Or I owe you one.", "I told somebody about you. Only good things. There were two."]
const LONG := ["Look at you! It's been, what. It was hot then too.", "I thought you moved. People move and you find out from the mailbox.", "You got thin. Or I got glasses.", "I was saying to someone, what happened to that one from the Seabreeze. And here."]
const GRIEVING := ["I'm sorry, I'm not very good company.", "People keep bringing food. I don't know where to put it.", "I went to call them this morning. I dialed four numbers before I remembered.", "Everyone says time. How much? Nobody says how much."]
const KNOWS_DEAD := ["I keep looking for them in the line at the market.", "I have something of theirs. A casserole dish. What do I do with the dish?"]

const DO := {
	"retiree": ["I'm retired. That means I work here now, on this bench.", "Forty years at the same machine. Now I feed birds. The birds are worse than management.", "I was a merchant seaman. I've been everywhere and I liked here.", "I was a tailor. That jacket's fighting you in the shoulders.", "I had a store on this street thirty years. It's a place for smoothies now.", "I drove a bus. The eleven. I still wake up at four and there's no bus.", "I typed for the county. Everything that county ever regretted, I typed.", "I kept house for a doctor on Star Island. I could tell you things. I won't."],
	"homeless": ["I keep an eye on the alley.", "Taxes. I told you, or I told somebody. I did taxes."], "tourist": ["I sell insurance. In Ohio. It's raining there.", "I teach fourth grade. I'm on day three of not hearing my own name.", "Farm equipment. You'd be surprised. No, you wouldn't."],
	"nightlife": ["Depends who's asking and what time it is.", "I dance. Then I sleep. There's a third thing but I haven't found it.", "I'm on a list. That's nearly a job."], "student": ["I study. In theory.", "Marine biology. I get seasick."], "artist": ["I paint. I also frame other people's paintings, which is what pays for the paint."], "idle": ["Whatever the hall gives me that morning.", "I was laid off in the spring. They kept the plant and let go of the people who watered it."],
	"pastor": ["I listen, mostly. On Sundays I talk, and then they listen, mostly."]}
const DO_AT := ["I work at {w}. It's fine. It's a job with a door.", "{w}. {y}", "At {w}. If you come in, ask for me and I'll pretend I've never seen you.", "I'm at {w}. My feet could tell you more about it."]

## for people who know you
const HOW := ["Can't complain. I tried, nobody came.", "I lost my keys and found somebody else's.", "I went to the movies in the afternoon. By myself. It felt like stealing.", "I had a tooth. Now I have a hole and a bill.", "I finally fixed the drip. Now I can't sleep, it's so quiet.", "I got a postcard from someone I thought was mad at me.", "I'm on a diet. Don't ask me about the diet.", "Same as yesterday, but with a different shirt.", "Tired. Good tired, I think. It's hard to tell them apart.", "I slept through the night. First time since I don't know. I woke up suspicious.", "My sister called. That's all. It was just nice.", "The rent went up. The ceiling came down. You have to laugh."]
const HOW_ALONE := ["I've been cooking for one. You always make too much for one.", "I bought a second chair. Then I looked at it.", "I talk to the television now. It's fine. It doesn't talk back unless it's on.", "I went three days without saying anything out loud. Then I thanked a door."]
const HOW_BOTH := ["We're all right. We had a fight about a lamp. It wasn't about the lamp.", "Somebody ate my yogurt and nobody lives there but us.", "We're painting the bathroom. We're on the third color. We're not speaking.", "They snore. I count it like sheep."]
const HOW_WORK := ["They cut my hours, and then they asked why I looked tired.", "I got a raise. A quarter. I'm going to buy a boat with it.", "The new manager is nineteen and has ideas.", "Somebody quit in the middle of a sentence. We're all very proud."]
const HOW_FEAR := ["I check the window. Then I check it again so the first check doesn't get lonely.", "I moved the bed. You can see the door from it now.", "Honestly? I drive around the block until somebody else is walking in.", "I bought a chain. The man at the hardware store said I got the last one. He said it to the woman behind me too."]
const HOW_OLD := ["I had a birthday. I didn't tell anybody, and nobody said anything, and I was furious.", "The doctor found something. Then he looked again and it wasn't. You should see how blue the water was that day."]
const HOME := ["I'm over on {s}. Second time this year the hot water's been a rumor.", "On {s}. You can hear the neighbors think.", "{s}. It's quiet. It used to be quiet in a good way.", "Up on {s}. The landlord lives in Boca. He thinks we have a lawn."]
const HOME_ALONE := ["{s}. Just me. I leave the radio on so the place doesn't feel left out.", "On {s}, by myself. I probably shouldn't tell people that."]
const HOME_WITH := ["{s}, with {t}. Three rooms and one opinion.", "We're on {s}, {t} and me. I get the closet by the kitchen."]

const ONLY := {"on my lunch": [11.0, 14.6], "typewriters": [7.0, 19.0], "going to bed early": [19.0, 26.0], "Paradiso, after midnight": [12.0, 25.0], "be boring tonight": [16.0, 27.0], "Slow day": [9.0, 21.0], "in my sun": [9.0, 18.5], "Hot one": [9.0, 19.0], "The light's no good until five": [8.0, 17.0], "She waters it at four": [9.0, 19.5]}  ## true at some hours only

static var _said: Array = []

## Not something they, or anyone lately, has just told you.
static func fresh(pool: Array, r: RandomNumberGenerator) -> String:
	var o := pool.filter(func(t: String) -> bool: return t not in _said); if o.is_empty(): o = pool
	var t: String = o[r.randi() % o.size()]; _said.append(t); if _said.size() > 240: _said.pop_front()
	return t

static func hello(n: Npc, sim: CitySim, r: RandomNumberGenerator, last := -1.0) -> Array:
	var h := sim.clock.hour(); var out := n.place < 0; var d := sim.clock.date(); var day := "%d-%d" % [d.month, d.day]
	if n.fear > .62 and not n.knows_player: return [fresh(WARY, r), ""]
	if sim.player.blood > .3: return [["Is that... are you bleeding?", "You've got something on your shirt. That's... you should sit down.", "Oh my God. Whose is that?"][r.randi() % 3], ""]
	if n.grief > .35: return [fresh(GRIEVING, r), ""]
	if sim.player.stress > .8: return [["You all right? You look like you haven't slept in a week.", "You're shaking. Did you eat today?", "Hey. Hey. Breathe. What happened?"][r.randi() % 3], ""]
	if n.lang != "en" and r.randf() < .22: return [NATIVE[n.lang][r.randi() % NATIVE[n.lang].size()], {"es": "in Spanish", "ht": "in Haitian Creole"}[n.lang]]
	if last > 0.0 and n.knows_player:
		if sim.clock.seconds - last > 86400.0 * 45.0: return [fresh(LONG, r), ""]
		if r.randf() < .35: return [fresh(AGAIN, r), ""]
	var pools := []
	if HOLIDAY.has(day): pools.append(HOLIDAY[day]); pools.append(HOLIDAY[day])
	if out and sim.weather.rain > .2: pools.append(RAIN); pools.append(RAIN)
	elif out and sim.weather.temp_c > 31.0: pools.append(HEAT)
	elif out and sim.weather.temp_c < 14.0: pools.append(COLD); pools.append(COLD)
	if h > 4.8 and h < 7.2: pools.append(DAWN)
	elif h > 23.0 or h < 4.0: pools.append(LATE); if out: pools.append(LATE)
	match n.act:
		"beach": pools.append(BEACH)
		"eat": pools.append(EATING)
		"bus": pools.append(BUSSTOP); pools.append(BUSSTOP)
		"bench": pools.append(BENCH)
		"work": if n.job not in ["bartender", "pastor"]: pools.append(WORKING)
	pools.append(HELLO.get(n.job, HELLO.idle)); if pools.size() < 3: pools.append(HELLO.get(n.job, HELLO.idle))
	var l: Array = pools[r.randi() % pools.size()].filter(func(t: String) -> bool:
		for k: String in ONLY: if k in t and fposmod(h - ONLY[k][0], 24.0) > ONLY[k][1] - ONLY[k][0]: return false
		return true)
	return [fresh(l if l else ["Hello.", "Evening.", "Hi. Yes?"], r), ""]

static func does(n: Npc, sim: CitySim, r: RandomNumberGenerator) -> String:
	if n.work >= 0 and not DO.has(n.job): return (DO_AT[n.id / 3 % DO_AT.size()] as String).replace("{w}", sim.map.buildings[n.work].name).replace("{y}", "Two years in the spring." if n.id % 3 == 0 else "Since they opened." if n.id % 3 == 1 else "I'm new. I still don't know where the light switch is.")
	var l: Array = DO.get(n.job, DO.idle); return l[n.id / 3 % l.size()]  # a life does not change between one asking and the next

## Only somebody who knows you gets asked, and only then is it an answer.
const JAILED := ["They let me out in the middle of the night. No bus. I walked home from the jail.", "Lost the job. Lost the apartment. They said sorry about the inconvenience.", "People cross the street. The paper put my name in big. It put my name out small.", "My mother believed them for two days. She says she didn't.", "I still sleep with the light on. In there it's always on."]
const ASKED := ["Two detectives had me in a room for four hours. I was home alone. You try proving that.", "They took my fingerprints. My own fingerprints. I had ink on my shirt at work.", "They asked where I was. Then they asked again like I'd said something different.", "A detective gave me his card. I don't know what I'm supposed to do with it. I can't throw it out.", "The one with the kind voice kept asking about my shoes."]
const CLEARED := ["They had me downtown. My sister had to come in and swear to it.", "I told them I was working and my boss had the card. That was that. My hands shook for a day.", "They said I was free to go. I hadn't known I wasn't."]
const HEARD := ["They had {n} in for questioning. From over by {s}. I used to say hello.", "You hear they talked to {n}? Four hours. You don't talk to somebody four hours for nothing.", "Police were at {n}'s door. Nobody's said anything to {f}. Nobody's said anything to {f} at all, is what I mean.", "{n} says it was just questions. That's what I'd say."]
const HEARD_OUT := ["{n} is out. They had the wrong one. I don't know. They had some reason, didn't they?", "Somebody wrote a word on {n}'s door. {f} was in a cell when it happened. Doesn't matter to some people.", "I should go say something to {n}. I keep not doing it."]

## What the case has done to somebody who had nothing to do with it.
static func case_of(n: Npc, sim: CitySim, r: RandomNumberGenerator) -> String:
	if sim.years.told.has("jailed%d" % n.id): return fresh(JAILED, r)
	for i: Dictionary in sim.cases.interviews:
		if i.who == n.id and sim.clock.seconds - i.time < 45.0 * 86400.0: return fresh(CLEARED if sim.cases.cleared.has(str(n.id)) else ASKED, r)
	return ""

## The same, said behind their back.
static func heard(n: Npc, sim: CitySim, r: RandomNumberGenerator) -> String:
	for k in range(sim.cases.interviews.size() - 1, maxi(-1, sim.cases.interviews.size() - 12), -1):
		var i: Dictionary = sim.cases.interviews[k]; if i.who < 0 or i.who == n.id or sim.clock.seconds - i.time > 21.0 * 86400.0: continue
		var m := sim.people[i.who]; if m.home < 0 or not m.alive or m.gone or sim.home_pos(m.id).distance_to(sim.home_pos(n.id)) > 110.0: continue
		var out: bool = sim.years.told.has("jailed%d" % m.id); if m.in_custody: continue
		return fresh(HEARD_OUT if out else HEARD, r).replace("{n}", m.name).replace("{f}", m.first_name()).replace("{s}", near(sim, sim.map.buildings[m.home].door))
	return ""

static func how(n: Npc, sim: CitySim, r: RandomNumberGenerator) -> String:
	var was := case_of(n, sim, r); if was != "" and r.randf() < .75: return was
	if n.grief > .15: return fresh(GRIEVING + KNOWS_DEAD, r)
	if n.fear > .35 and sim.media.stage >= 1: return fresh(HOW_FEAR, r)
	var l := HOW + (HOW_ALONE if _with(n, sim).is_empty() else HOW_BOTH); if n.age > 55: l = l + HOW_OLD
	if n.work >= 0: l = l + HOW_WORK
	return fresh(l, r)

static func _with(n: Npc, sim: CitySim) -> Array:
	return sim.people.filter(func(m: Npc) -> bool: return m != n and n.household >= 0 and m.household == n.household and m.alive and not m.gone)

static func home(n: Npc, sim: CitySim, r: RandomNumberGenerator) -> String:
	if n.fear > .45 and n.trust < .5: return ["Why do you want to know where I live?", "Around.", "I'd rather not say. It's not you. It's a little bit you."][r.randi() % 3]
	if n.home < 0: return "I'm at the hotel till Sunday." if n.taste == "visitor" or n.job == "tourist" else "Here and there. Mostly there."
	var t := ""; var w := _with(n, sim)
	if w: var m: Npc = w[0]; t = {"spouse": "my %s" % ("wife" if m.sex == 1 else "husband"), "parent": "my %s" % ("mother" if m.sex == 1 else "father"), "child": "my %s" % ("daughter" if m.sex == 1 else "son"), "roommate": "a roommate", "sibling": "my %s" % ("sister" if m.sex == 1 else "brother")}.get(m.tie, m.first_name())
	var l := HOME if r.randf() < .4 else HOME_WITH if w else HOME_ALONE
	return _up(fresh(l, r).replace("{s}", near(sim, sim.map.buildings[n.home].door)).replace("{t}", t))

## Nobody says "12th Street and Washington Avenue" about where they live.
static func near(sim: CitySim, p: Vector3) -> String:
	var s := sim.map.street_name_at(p).replace(" Street", "").replace(" Ave", "").split(" and "); return s[0] + (", near " + s[1] if s.size() > 1 else "")

static func _up(t: String) -> String: return t[0].to_upper() + t.substr(1)

static func news(n: Npc, sim: CitySim, r: RandomNumberGenerator) -> String:
	if r.randf() < .35: var h := heard(n, sim, r); if h != "": return h
	return Voices.news(n, sim, r)

static func saw(n: Npc, sim: CitySim) -> String:
	var l := saw_(n, sim); if l != "": return l
	return _saw(n, sim)

static func saw_(n: Npc, sim: CitySim) -> String:
	if n.memories.any(func(m: Dictionary) -> bool: return m.kind != "sighting"): return ""
	return Lives.lately(sim, n)

static func _saw(n: Npc, sim: CitySim) -> String:
	for i in range(n.memories.size() - 1, -1, -1):
		var m: Dictionary = n.memories[i]
		if m.kind == "sighting" or m.kind.begins_with("heard"): continue
		if m.kind == "body": return ["I'm the one who found them. I don't sleep on that side of the bed now. I don't know why that side.", "I found somebody. They gave me a card to call. I have it in my shoe, I don't know why I put it in my shoe."][n.id % 2]
		var bits := []
		for a: String in m.attrs: if a in ["height", "build", "hair", "top"] and m.attrs[a][1] > .3: bits.append(Senses.ATTRS[a][m.attrs[a][0]])
		return "I saw something. I told the police%s. I don't like thinking about it." % (": " + ", ".join(bits) if bits else ", not that I was any help")
	for m: Dictionary in n.memories: if m.kind.begins_with("heard"): return ["I heard a noise the other night near %s. Could have been a car. I hope it was a car.", "Something woke me, over by %s. I lay there and decided it was cats.", "There was a sound on %s. I told myself somebody else would call. I expect somebody else told themselves that."][n.id % 3] % sim.map.street_name_at(m.pos)
	var r := RandomNumberGenerator.new(); r.seed = n.id + sim.clock.day_index()
	if n.age > 60 and r.randf() < .5: return fresh(["Me? No. I mind my own business. That's how you get to be my age.", "Strange? It's Miami. Give me a smaller word.", "I saw a man walking a lizard. Is that what you mean?", "At my age it's all strange or none of it is.", "The paper boy smiled at me. That was strange."], r)
	return fresh(["No. Why, did something happen?", "Strange how? Strange for here?", "Nothing I'd call anybody about.", "There's a van that's been parked by the wash all week. Flowers on the side. Probably it's flowers.", "No, and I'd like to keep it that way.", "A phone booth was ringing on the corner last night. Just ringing. I crossed the street.", "Somebody's been leaving oranges on our step. Nice oranges. Nobody will eat them.", "The dog at the end of the block stopped barking. You notice a thing like that after a while.", "Only you, asking.", "The streetlight goes off when I walk under it. Just that one. Just me.", "I had a wrong number three nights running. They don't say anything. Then they say sorry."], r)
