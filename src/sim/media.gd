class_name Media
extends RefCounted
## What the city knows, thinks it knows, and is afraid of. Papers, radio, television and mouths.
## Only what has been discovered travels. Fear belongs to neighborhoods first and to the whole city later.

const STAGES := ["quiet", "rumor", "linked", "gripped"]
const AREAS := ["South Beach", "Flamingo", "Alton Road", "Downtown", "Overtown", "Little Havana", "Brickell"]
const DAILY := .955         ## fear halves in about two weeks when nothing happens
var fear := 0.0             ## the city as a whole
var near := {}              ## neighborhood -> 0..1
var pressure := 0.0         ## what the papers and city hall put on the police
var stage := 0              ## see STAGES
var moniker := ""           ## the name the papers gave him
var hot_spot := Vector3(30, 0, 150)
var editions: Array = []    ## {day, date, headline, stories: [{title, body}], sketch, big}
var wire: Array = []        ## stories waiting for the next edition
var radio: Array = []       ## lines the radio and television can read now
var last_day := -1
var killings := 0           ## deaths the papers have counted
var toll: Array = []        ## {name, age, sex, id, day, area, where, pos, how, asleep, home}
var flyers: Array = []      ## people missing: {name, age, sex, id, day, pos}
var shrines: Array = []     ## candles and flowers: {pos, name, day}
var rumors: Array = []      ## {text, day, area}
var whispered := -1         ## the neighbor people have decided it must be
var tip_line := false
var reward := 0
var last_kill := -1000      ## day of the last death anyone found
var wary := 0.0             ## how fast it all comes back: experience does not fade
var vigil := {}             ## {day, pos, name}: tonight's, if any
var watch := {}             ## a storm out at sea: {name, from, day, hits}

const FILLER := [["Storm drains to be cleared before peak season", "City crews begin work on Washington Avenue this week. Commissioners say last summer's flooding must not be repeated."],
	["Preservationists rally for Ocean Drive hotels", "Residents and architects gathered to oppose demolition permits for two 1930s hotels. \"You don't tear down your own face,\" one speaker said."],
	["Arrivals rebuild lives on the Beach", "Seven years after the boatlift, many who came from Mariel now own shops, coach baseball and worry about rent like everyone else."],
	["Metromover ridership climbs", "The downtown loop, open just over a year, is carrying more lunchtime riders than planners expected."],
	["Heat index passes 100 again", "Doctors remind older residents to rest at midday and check on neighbors who live alone."],
	["Retirees fight hotel closures", "Long-term guests say they were given thirty days. \"I have lived in this room eleven years,\" said one tenant."],
	["Fishing pier reopens after repairs", "Anglers lined up before dawn. The first catch of note was a boot."],
	["Domino park gets new tables", "The old ones were worn hollow. Two regulars asked to take theirs home."],
	["River tug pulls car from mud", "Nobody was in it. It had been reported stolen in 1981."],
	["Bus fares may rise a nickel", "Riders at the depot said they would believe it when the bus came."],
	["School band needs trombones", "Six students are sharing two. The bandleader calls it a lesson in rhythm."],
	["Causeway lights out for third week", "The county says the part is on order. Fishermen say the snook don't mind."],
	["Church kitchen feeds four hundred", "Volunteers in Overtown cooked through a power cut on two gas rings."],
	["Parrot returned after eleven days", "It had learned a new word. The family asked that it not be printed."],
	["Freighter crew stranded on the river", "Nine sailors unpaid since spring are living on rice and what neighbors bring to the rail."],
	["Bakery on Calle Ocho marks 20 years", "Lines formed at five for free guava pastry. By seven the free part was over."]]
const SEASONAL := {12: [["Boat parade lights the bay", "Forty boats, one collision, no injuries. A plastic reindeer is still missing."], ["Toy drive short this year", "Firefighters say the bins at every station are half empty."]], 7: [["Fireworks over the bay", "Police ask residents to leave the rockets to the city."]], 10: [["Pumpkins arrive by truck, soft", "The heat got to them outside Ocala."]],
	1: [["Growers wrap trees against cold", "Forty degrees by the airport before dawn. Iguanas fell out of trees in the park."]], 2: [["Boat show jams the causeway", "A man rowed to work."]], 3: [["Spring crowds fill Ocean Drive", "Hotels that were empty in fall are hanging out signs."]], 11: [["Turkeys for the shelter", "Two hundred plates, and someone brought a fiddle."]], 6: [["Hurricane season opens", "Officials ask residents to count their batteries."]]}

func report(kind: String, data: Dictionary) -> void:
	wire.append({"kind": kind, "data": data})

func at(area: String) -> float:
	return clampf(near.get(area, near.get("Flamingo", 0.0) if area == "the Causeway" else fear), 0.0, 1.0)

static func mainland(area: String) -> bool: return area in ["Downtown", "Overtown", "Little Havana", "Brickell", "the River"]

## Fear lands where it happened, spills next door, and crosses the bay only once people believe it is one man.
func scare(area: String, k: float) -> void:
	k *= 1.0 + .8 * wary
	for a: String in AREAS:
		var share: float = 1.0 if a == area else (.5 if stage < 2 else .8) if mainland(a) == mainland(area) else [.12, .2, .65, .85][stage]
		near[a] = minf(1.0, near.get(a, 0.0) + k * share)
	_sum()

func _sum() -> void:
	var t := 0.0; var top := 0.0
	for a: String in AREAS: var v: float = near.get(a, 0.0); t += v; top = maxf(top, v)
	fear = clampf(lerpf(t / AREAS.size(), top, .5), 0.0, 1.0)

func recent(day: int, days: int) -> Array:
	return toll.filter(func(v: Dictionary) -> bool: return day - v.day <= days)

## What the papers call someone they know nothing about.
func _name_him(day: int) -> String:
	var c := {}; var beach := 0; var bed := 0; var late := 0; var all := recent(day, 400)
	for v: Dictionary in all: c[v.how] = c.get(v.how, 0) + 1; beach += int(not mainland(v.area)); bed += int(v.asleep); late += int(v.get("late", false))
	if bed * 2 >= all.size() and bed > 1: return "the Sandman"
	var top := ""; for k: String in c: if top == "" or c[k] > c[top]: top = k
	return {"hammer": "the Handyman", "knife": "the Low Tide Killer" if beach * 2 >= all.size() else "the River Street Slasher", "pistol": "the Porchlight Gunman", "hands": "the Quiet Man", "car": "the Headlight Killer"}.get(top, "the Night Clerk" if late * 2 > all.size() else "the Causeway Killer")

func him() -> String: return moniker if moniker != "" else "the killer"

func step_day(sim: CitySim, rng: RandomNumberGenerator) -> void:
	var day := sim.clock.day_index(); var month: int = sim.clock.date().month
	for a: String in near: near[a] *= DAILY
	_sum(); pressure *= .965; vigil = {}
	var stories := []; var sketch := {}; var big := false
	for w: Dictionary in wire:
		var d: Dictionary = w.data
		match w.kind:
			"homicide":
				killings += 1; last_kill = day
				d.day = day; toll.append(d); shrines.append({"pos": d.pos, "name": d.name, "day": day})
				flyers = flyers.filter(func(f: Dictionary) -> bool: return f.id != d.id)
				var n := recent(day, 60).size(); var shock_: float = .15 + .06 * minf(n, 6)
				hot_spot = d.pos; scare(d.area, shock_); pressure = minf(1.5, pressure + shock_ * (1.3 if stage >= 2 else .85)); wary = minf(1.0, wary + .05); big = stage >= 2 or n >= 3
				var who: String = ["man", "woman"][d.sex]; var body: String = "%s, %d, was found %s %s near %s." % [d.name, d.age, d.when, "at home" if d.home else "outdoors", d.where]
				if stage >= 2: stories.append({"title": ["%s STRIKES AGAIN" % moniker.to_upper(), "%d DEAD" % killings, "ANOTHER ONE"][rng.randi() % 3], "body": body + " Detectives would not say what ties this death to the others. They did not say that nothing does. Neighbors stood in the street until the van left."})
				elif n >= 2: stories.append({"title": "Another killing in %s" % d.area, "body": body + " It is the %s in two months. Police say there is no reason to think the deaths are related. Neighbors said they had begun locking doors they never used to." % ["", "first", "second", "third", "fourth", "fifth", "sixth"][mini(n, 6)]})
				else: stories.append({"title": "%s found dead near %s" % [who.capitalize(), d.where], "body": body + " Police are asking anyone who saw something unusual that evening to call. Friends said %s had no enemies they knew of." % ["he", "she"][d.sex]})
			"assault":
				scare(d.get("area", "South Beach"), .08); pressure = minf(1.5, pressure + .08); hot_spot = d.pos
				stories.append({"title": "Resident attacked near " + d.where if stage < 2 else "Survivor may have seen %s" % him(), "body": "A %d-year-old resident is in hospital after an attack. Detectives hope to speak to the victim when doctors allow." % d.age})
			"missing":
				scare(d.get("area", "South Beach"), .03 if stage < 2 else .07); flyers.append({"name": d.name, "age": d.age, "sex": d.sex, "id": d.get("id", -1), "day": day, "pos": d.get("pos", hot_spot)})
				stories.append({"title": "Family asks for help finding %s" % d.name if d.get("family", true) else "Have you seen %s?" % d.name, "body": "%s, %d, has not been seen since %s. %s" % [d.name, d.age, d.when, "Relatives say it is not like %s to miss work." % ["him", "her"][d.sex] if stage < 2 else "Police will not say whether they think of %s. Everyone else is saying it." % him()]})
			"serial": big = true; _link(day, stories, true)
			"arrest": big = big or stage > 0; stories.append({"title": "ARREST IN KILLINGS" if stage >= 2 else "Arrest in homicide case", "body": "%s was taken into custody. Friends insisted police have the wrong person. %s" % [d.name, "On some blocks people came out and sat on their steps for the first time in weeks." if stage >= 2 else ""]}); pressure *= .5; for a: String in near: near[a] *= .6
			"release": stories.append({"title": "Suspect freed as violence continues", "body": "%s was released after a new attack took place while they were in a cell. The police chief declined to answer questions." % d.name}); pressure = minf(1.5, pressure + .3); scare("Downtown", .1)
			"convicted": stories.append({"title": "Life sentence in killings", "body": "The jury took eleven hours. %s said nothing when it was read. The defender said there had never been a witness who was sure." % d.name}); pressure *= .4; for a: String in near: near[a] *= .5
			"cold": stories.append({"title": "Detective moved off homicide file", "body": "Police say the investigation into the death of %s \"remains open.\" The family says nobody has called them since spring." % d.name})
			"linked_old": big = true; stories.append({"title": "Old case reopened", "body": "Detectives now believe the death of %s, once thought to stand alone, belongs with the others. \"We had the pieces,\" one said. \"We had them in different buildings.\"" % d.name}); scare(d.area, .12); pressure = minf(1.5, pressure + .2)
			"moved": pass
			"sketch":
				sketch = d.sketch
				stories.append({"title": "Police release sketch", "body": "The person sought is described as %s. Tips may be left anonymously." % d.text})
				_contaminate(sim, d.beliefs, rng)
	wire.clear()
	_talk_of_the_town(sim, rng, day, stories)
	var lead: String = stories[-1].title if stories else ""
	if big: for s: Dictionary in stories: if s.title == s.title.to_upper(): lead = s.title
	_weather_desk(sim, rng, day, month, stories)
	if stories and lead == "": lead = stories[0].title
	var pool: Array = FILLER.duplicate(); pool.append_array(SEASONAL.get(month, []))
	while stories.size() < 4:
		var i: int = rng.randi() % pool.size(); stories.append({"title": pool[i][0], "body": pool[i][1]}); pool.remove_at(i)
	if lead == "": lead = stories[0].title
	_sum(); if stage == 2 and fear > .55: stage = 3
	elif stage == 3 and fear < .38: stage = 2
	elif stage >= 2 and day - last_kill > 200 and fear < .06: stage = 1; tip_line = false; pressure *= .5
	elif stage == 1 and day - last_kill > 90 and moniker == "": stage = 0; rumors.clear()
	editions.append({"day": day, "date": sim.clock.date_text(), "headline": lead, "stories": stories, "sketch": sketch, "weather": Weather.NAMES[sim.weather.state], "temp": int(sim.weather.temp_c * 1.8 + 32.0), "big": big})
	if editions.size() > 12: editions.pop_front()
	radio = ["%s. %d degrees at the airport." % [lead.capitalize() if lead == lead.to_upper() else lead, editions[-1].temp]]
	for s: Dictionary in stories: radio.append((s.title.capitalize() if s.title == s.title.to_upper() else s.title) + ".")
	if stage >= 2: radio.insert(1, ["If you live alone, call somebody tonight and tell them so.", "The tip line has taken %d calls. Police ask you to call only if you have seen something." % (80 + int(fear * 900)), "A doctor on Channel 6 says he is polite, and that people will be surprised."][rng.randi() % 3])
	flyers = flyers.filter(func(f: Dictionary) -> bool: return day - f.day < 110 and (f.id < 0 or not sim.people[f.id].found))
	shrines = shrines.filter(func(f: Dictionary) -> bool: return day - f.day < 45)
	rumors = rumors.filter(func(q: Dictionary) -> bool: return day - q.day < 35)
	if pressure > .3 and rng.randf() < pressure:
		for i in rng.randi_range(1, 2 + int(tip_line) * 3): _tip(sim, rng)

func _link(day: int, stories: Array, police: bool) -> void:
	var before := stage; stage = maxi(stage, 2); tip_line = true; reward = maxi(reward, 5000)
	if moniker == "": moniker = _name_him(day)
	wary = minf(1.0, wary + .25)
	for a: String in AREAS: near[a] = minf(1.0, near.get(a, 0.0) + (.28 if before < 2 else .16))
	pressure = minf(1.5, pressure + (.5 if police else .3))
	if before >= 2: return
	if police: stories.append({"title": "POLICE: ONE KILLER", "body": "For the first time, police on both sides of the bay said %d deaths may be the work of one person. A task force begins tonight. This newsroom has been calling him %s. Extra patrols, a telephone line for tips, and a reward of $5,000." % [maxi(3, recent(day, 500).size()), moniker]})
	else: stories.append({"title": "IS IT ONE MAN?", "body": "Police have called %d deaths unrelated. A review by this newspaper found the same hours, the same quiet, the same kind of door. Officers who asked not to be named have a word for him: %s." % [recent(day, 90).size(), moniker]})

const RUMORS := ["He's a sailor. He's gone when the freighter's gone.", "It's two men. It has to be two.", "He calls first. If it rings once and stops, that's him.", "He drives a cab. You get in and that's it.", "He's a cop. Why do you think they don't say anything?", "He only takes people who live alone.", "He wears a repairman's shirt. People just let him in.", "They already caught him. They don't want to say.", "He used to work in a hospital.", "He leaves the radio on. That's how you know.", "It's always the nights with no moon.", "He goes across on the last bus.", "He's somebody's son. Somebody's covering for him.", "The real number is twenty. They're only telling us some."]

## Mouths move faster than papers and get more of it wrong.
func _talk_of_the_town(sim: CitySim, rng: RandomNumberGenerator, day: int, stories: Array) -> void:
	var two := recent(day, 60).size()
	if stage == 0 and two >= 2 and rng.randf() < .10 + .12 * (two - 2): stage = 1
	if stage == 1 and recent(day, 90).size() >= 4 and rng.randf() < .06 + .05 * (recent(day, 90).size() - 4): _link(day, stories, false)
	if stage >= 1 and rng.randf() < .10 + fear * .5:
		var t: String = RUMORS[rng.randi() % RUMORS.size()]
		if not rumors.any(func(q: Dictionary) -> bool: return q.text == t): rumors.append({"text": t, "day": day, "area": AREAS[rng.randi() % 7]})
	if whispered >= 0 and (stage == 0 or not sim.people[whispered].alive or sim.people[whispered].gone or rng.randf() < .02): whispered = -1
	if whispered < 0 and stage >= 1 and rng.randf() < .015 + fear * .05:  # somebody who keeps to himself
		var odd: Array = sim.people.filter(func(n: Npc) -> bool: return n.alive and not n.gone and n.sex == 0 and n.unit >= 0 and n.social < .35 and n.home != sim.player.home and n.age > 25 and n.age < 65)
		if odd: whispered = odd[rng.randi() % odd.size()].id
	if stage < 2 or stories.size() >= 4: return
	if rng.randf() < fear * .8:
		var late: Dictionary = toll[-1] if toll else {"name": "the victims", "area": "South Beach"}
		var q: Array = [["What the experts say about %s" % him(), "\"He will be ordinary,\" said a professor who has never met him. \"He will hold a door for you.\" The department says it is following every lead."],
			["Locks sold out from Flagler to the ocean", "One hardware store took ninety orders for deadbolts on Tuesday. A clerk said people who had never spoken before were comparing chains in line."],
			["Tip line overwhelmed", "Callers named husbands, landlords, a weatherman and a dog. Detectives read all of them."],
			["Night buses run half empty", "Drivers say those who do ride sit up front and talk."],
			["Neighbors walk each other home", "In %s a group of eleven meets the last bus with flashlights and a whistle each." % late.area],
			["Chief defends silence on killings", "\"If I tell you what we know, I tell him,\" the chief said. He was asked whether that meant they knew something."],
			["Second man cleared in killings", "He was in Tampa. He has lost his job and says he will not be going back to his apartment."],
			["Gun counters report a record month", "Police asked new owners to keep them unloaded, and were laughed at."],
			["Reward raised", "The hoteliers' association added money for information about %s." % him()],
			["Family of %s asks for quiet" % late.name, "They have asked reporters to leave the block. \"She was a person before this,\" a sister said." if late.get("sex", 1) == 1 else "They have asked reporters to leave the block. \"He was a person before this,\" a sister said."],
			["Bars feel it after dark", "Owners on both sides of the bay say the late crowd is gone by ten. One has started closing his kitchen."]][rng.randi() % 11]
		if "Reward" in q[0]: reward += 5000
		stories.append({"title": q[0], "body": q[1]})
	if toll and day - toll[-1].day in range(3, 9) and rng.randf() < .35:
		vigil = {"day": day, "pos": toll[-1].pos, "name": toll[-1].name}; stories.append({"title": "Vigil tonight for %s" % toll[-1].name, "body": "Neighbors will gather at eight near %s with candles. Police will be there. Some said that was the reason to come and some said it was the reason not to." % toll[-1].where})

## June to November there is always something turning out past the islands.
func _weather_desk(sim: CitySim, rng: RandomNumberGenerator, day: int, month: int, stories: Array) -> void:
	if watch.is_empty():
		if month in [8, 9, 10] and rng.randf() < .018 or month in [6, 7, 11] and rng.randf() < .004:
			watch = {"name": ["Adele", "Bruno", "Carla", "Duncan", "Estelle", "Floyd", "Gerda", "Hollis"][rng.randi() % 8], "from": day, "day": day + rng.randi_range(3, 5), "hits": rng.randf() < .3}
			stories.append({"title": "Storm %s turns toward Florida" % watch.name, "body": "Forecasters say it is too early to know. Hardware stores say it is not too early for them. Plywood is limited to six sheets."})
	elif day < watch.day: stories.append({"title": "%s %s, watch extended" % [watch.name, ["slows", "strengthens", "wobbles"][rng.randi() % 3]], "body": "Residents of the Beach are asked to know where they would go. Buses will run free over the causeway if the order comes."})
	elif day == watch.day:
		if watch.hits: sim.weather.gale = 1.0; stories.append({"title": "%s DUE TONIGHT" % watch.name.to_upper(), "body": "Shops are boarded on Collins and on Calle Ocho. Stay in. The bridges may close at dusk."})
		else: stories.append({"title": "%s turns north" % watch.name, "body": "By midnight there was nothing but swell and a great deal of unsold tape."})
	else:
		if watch.hits: stories.append({"title": "City counts the damage", "body": "Awnings, a sign, three hundred trees. One boat on Alton Road. The lights are coming back block by block."})
		watch = {}

## A published sketch shifts what people think they remember.
func _contaminate(sim: CitySim, beliefs: Dictionary, rng: RandomNumberGenerator) -> void:
	for n in sim.people:
		for m: Dictionary in n.memories:
			if m.kind == "sighting" or m.get("contaminated", false) or rng.randf() > .35: continue
			for a: String in m.attrs:
				if a != "face" and m.attrs[a][1] < .5 and rng.randf() < .5:
					var b: Array = beliefs[a]
					m.attrs[a] = [b.find(b.max()), minf(.8, m.attrs[a][1] + .2)]
			m.contaminated = true

## Tip lines are mostly junk, and somebody's neighbor.
func _tip(sim: CitySim, rng: RandomNumberGenerator) -> void:
	var live: Array = sim.cases.incidents.filter(func(i: Dictionary) -> bool: return i.reported >= 0.0 and sim.clock.seconds - i.time < 200.0 * 86400.0)
	if live.is_empty(): return
	var inc: Dictionary = live[rng.randi() % live.size()]
	if rng.randf() < .4:  # someone names a neighbour they never liked
		var n: Npc = sim.people[whispered if whispered >= 0 and rng.randf() < .4 else rng.randi() % sim.people.size()]
		if n.gone or not n.alive: return
		sim.cases.add_evidence("named", rng.randf_range(.1, .55), sim.clock.seconds, inc.pos, inc.id, "an anonymous caller who named %s" % n.name, {"who": n.id, "tip": true})
		return
	var a: String = ["height", "build", "hair", "beard", "glasses"][rng.randi() % 5]
	sim.cases.add_evidence("tip", rng.randf_range(.03, .22), sim.clock.seconds, inc.pos, inc.id, "an anonymous tip", {"attrs": {a: [rng.randi() % Senses.ATTRS[a].size(), rng.randf_range(.1, .5)]}})
