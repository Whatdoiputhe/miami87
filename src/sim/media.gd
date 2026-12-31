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
var ways := {"home": 0.0, "street": 0.0, "gun": 0.0, "car": 0.0, "ride": 0.0}   ## what kind of afraid
var told_way := {}
var watch := {}             ## a storm out at sea: {name, from, day, hits}

var printed := {}          ## headline -> the last day it ran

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
	for w: String in ways: ways[w] *= .982 if ways[w] > .01 else 0.0
	_sum(); pressure *= .965; vigil = {}
	var stories := []; var sketch := {}; var big := false
	for w: Dictionary in wire:
		var d: Dictionary = w.data
		match w.kind:
			"homicide":
				killings += 1; last_kill = day
				d.day = day; toll.append(d); shrines.append({"pos": d.pos, "name": d.name, "day": day})
				flyers = flyers.filter(func(f: Dictionary) -> bool: return f.id != d.id)
				var n := recent(day, 60).size(); var shock_: float = (.15 + .06 * minf(n, 6)) * _weight(d); _how(d)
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
			"reassigned": big = true; stories.append({"title": "Lead detective taken off killings", "body": "Det. Alan Reyes, who has run the investigation since the task force was formed, has been moved to property crimes. %d people are dead. Det. Walter Kinney will read the file \"from page one.\" Asked if he had anything to say, Reyes said he hoped people would keep calling." % d.dead}); pressure = maxf(pressure, .5)
			"moved": pass
			"thing": stories.append({"title": ["Police hold object found in %s", "Something found in %s"][rng.randi() % 2] % ("the water" if d.wet else d.where), "body": "Detectives have taken in %s, handed over by %s. They would not say which case it belongs to, or whether it belongs to one." % [d.what, d.how]}); pressure = minf(1.5, pressure + .03)
			"sketch":
				sketch = d.sketch
				stories.append({"title": "Police release sketch", "body": "The person sought is described as %s. Tips may be left anonymously." % d.text})
				_contaminate(sim, d.beliefs, rng)
	wire.clear()
	_ways(rng, day, stories); _talk_of_the_town(sim, rng, day, stories)
	var lead: String = stories[-1].title if stories else ""
	if big: for s: Dictionary in stories: if s.title == s.title.to_upper(): lead = s.title
	_weather_desk(sim, rng, day, month, stories)
	if stories and lead == "": lead = stories[0].title
	var pool: Array = News.SEASON.get(month, []); var one := []
	while stories.size() < 4:
		one = News.pick(self, pool, rng, day, 330) if rng.randf() < .12 and pool else []
		if one.is_empty() and (stories.size() >= 2 or stories.size() == 1 and rng.randf() < .85):
			var c := News.column(self, rng); if not stories.any(func(q: Dictionary) -> bool: return q.title == c.title): stories.append(c); continue
		if one.is_empty(): one = News.pick(self, News.LIFE, rng, day)
		stories.append({"title": one[0], "body": one[1]})
	if stage >= 2 and rng.randf() < .30 or stage == 1 and rng.randf() < .06: one = News.pick(self, News.LETTERS.map(func(t: String) -> Array: return [t]), rng, day, 60); stories.append({"title": "Letters", "body": one[0]})
	if printed.size() > 160: for t: String in printed.keys(): if day - int(printed[t]) > 400: printed.erase(t)
	if lead == "": lead = stories[0].title
	_sum(); if stage == 2 and fear > .55: stage = 3
	elif stage == 3 and fear < .38: stage = 2
	elif stage >= 2 and day - last_kill > 200 and fear < .06: stage = 1; tip_line = false; pressure *= .5
	elif stage == 1 and day - last_kill > 90 and moniker == "": stage = 0; rumors.clear()
	var photo := {"k": "sea", "seed": day}
	if toll and toll[-1].day == day and toll[-1].id >= 0:
		var v: Npc = sim.people[toll[-1].id]; var hc := Color.html(str(v.look.get("hair", "241a14"))) if v.look.has("hair") else Color("241a14")
		photo = {"k": "victim", "name": v.name, "age": v.age, "sex": v.sex, "seed": v.id, "tone": clampf(Color.html(str(v.look.get("skin", "b98a62"))).get_luminance() * 1.15 + .22, .42, .88), "hair": 0 if hc.v < .2 else 1 if hc.v < .45 else 3 if hc.s < .25 else 2}
	if stories.any(func(q: Dictionary) -> bool: return q.title in ["POLICE: ONE KILLER", "IS IT ONE MAN?"]) or stage >= 2 and day % 9 == 4: photo = {"k": "map", "seed": day}
	elif photo.k == "sea" and not vigil.is_empty(): photo = {"k": "candles", "seed": day}
	elif photo.k == "sea" and stage >= 1 and toll and day - toll[-1].day < 25: photo = {"k": "street", "seed": day}
	editions.append({"photo": photo, "day": day, "date": sim.clock.date_text(), "headline": lead, "stories": stories, "sketch": sketch, "weather": Weather.NAMES[sim.weather.state], "temp": int(sim.weather.temp_c * 1.8 + 32.0), "big": big})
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

## Who it was decides how loudly it is told. The city is not proud of this.
func _weight(d: Dictionary) -> float:
	return (1.3 if d.home else 1.2 if d.get("lured", false) else 1.0) * (.4 if d.get("job", "") == "homeless" else .85 if d.get("night", false) else 1.2 if d.get("taste", "") == "rich" or d.get("job", "") == "tourist" else 1.0)

func _how(d: Dictionary) -> void:
	var k: float = .20 * (.5 if d.get("job", "") == "homeless" else 1.0)
	for w: String in (["car"] if d.how == "car" else ["home"] if d.home else ["ride"] if d.get("lured", false) else ["street"]) + (["gun"] if d.how == "pistol" else []): ways[w] = minf(1.0, ways[w] + k * (1.25 if w == "home" else 1.0))

func lured(_sim: CitySim) -> void: ways.ride = minf(1.0, ways.ride + .12)

## The fear that is loudest just now, or "".
func way() -> String:
	var top := ""; for w: String in ways: if ways[w] > .22 and (top == "" or ways[w] > ways[top]): top = w
	return top

func _ways(rng: RandomNumberGenerator, day: int, stories: Array) -> void:
	if stories.size() >= 4: return
	var many := 0; for w: String in ways: many += int(ways[w] > .25)
	if many >= 3 and stage >= 1 and day - told_way.get("all", -999) > 60: told_way.all = day; stories.append({"title": "No pattern, police admit", "body": "At home. On the street. Different hours, different means. A retired detective said people always ask what they should avoid, and that for once he has nothing to tell them."}); scare("Downtown", .08); return
	for w: String in ways:
		if ways[w] < .22 or day - told_way.get(w, -999) < 24 or rng.randf() > .4: continue
		told_way[w] = day; var q: Array = News.WAYS[w][int(told_way.get(w + "#", 0)) % News.WAYS[w].size()]; told_way[w + "#"] = int(told_way.get(w + "#", 0)) + 1
		stories.append({"title": q[0], "body": q[1]}); rumors.append({"text": Voices.WAY[w][rng.randi() % Voices.WAY[w].size()], "day": day, "area": AREAS[rng.randi() % 7]}); return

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
	if stories.size() < 4:
		var f := News.after(self, day, rng); if f: stories.append({"title": f[0], "body": f[1]})
	if stage == 1 and stories.size() < 4 and rng.randf() < .08 + fear * .5:
		var q := News.pick(self, News.DOUBT, rng, day, 90); stories.append({"title": News.fill(q[0], self, day), "body": News.fill(q[1], self, day)})
	if stage < 2 or stories.size() >= 4: return
	if day - last_kill > 70 and rng.randf() < .06:
		var q := News.pick(self, News.LULL, rng, day, 120); var t := News.fill(q[0], self, day); stories.append({"title": t.left(1).to_upper() + t.substr(1), "body": News.fill(q[1], self, day)})
	elif rng.randf() < fear * .8:
		var q := News.pick(self, News.DREAD, rng, day, 70); if "Reward" in q[0]: reward += 5000
		stories.append({"title": News.fill(q[0], self, day), "body": News.fill(q[1], self, day)})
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
