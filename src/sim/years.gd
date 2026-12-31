class_name Years
extends RefCounted
## What a city does over months: people age, leave, die of nothing in particular and are replaced; jobs get filled,
## rooms get let, prices creep, and the wish comes back. One quiet step a day, whether the day was lived or let go.

const HIM := ["DETECTIVE", "WARRANT", "EVICTED", "FIRED", "PURSUIT", "STOPPED"]  ## things nobody sleeps through
var last_day := 0
var vacancies: Array = []   ## {b, job, week, day}
var empty := {}             ## "building/unit" -> day the last tenant left
var diary: Array = []       ## what he wrote while the days went by
var told := {}
var passing := false        ## days are being let go
var stop := ""              ## why they stopped
var soon := ""              ## will stop with the next morning paper
var broke := 0
var talk := 0.0            ## how much there is to say about him: late nights, wet shirts, a car that was out

func heard(kind: String, data: Dictionary, sim: CitySim) -> void:
	if not passing: return
	if kind in HIM: stop = kind
	elif kind == "SERIAL" or kind == "BODY_FOUND" and soon == "" and data.who >= 0 and sim.people[data.who].incident >= 0: soon = kind
	elif kind == "PAPER" and soon != "": stop = soon; soon = ""
	elif kind == "RENT" and data.late >= 2: stop = kind

## Twenty-four hours without looking at any of them closely. Returns why it cannot go on, or "".
func pass_day(sim: CitySim) -> String:
	if sim.police.pursuing: return "PURSUIT"
	stop = ""; passing = true; sim.coarse = true; var p := sim.player; var r: RandomNumberGenerator = sim.rng.world
	p.running = false; p.weapon_out = false; p.pos = sim.home_pos(-1)
	for h in 24:
		sim.clock.seconds += 3600.0; sim.weather.step(sim.clock, sim.rng.weather, 3600.0)
		var hr := int(sim.clock.hour())
		if hr == 11: _keep_him(sim, r)
		for n in sim.people:
			if n.alarm != "":
				if n.alarm in ["call", "get_help"]: sim._phone_in(n)
				n.alarm = ""; n.called = false
			if not n.wounds.is_empty() and n.alive and n.suffer(180.0, sim.clock.seconds): sim._died(n)
		var left := 180.0
		while left > 0.0 and sim.police.busy(): sim.police.step(sim, 1.5, sim.rng.police); left -= 1.5
		sim._hourly()
		if stop != "" or sim.over != "": break
	passing = false; sim.coarse = false
	return stop

## Afterwards everyone is wherever they would be now.
func land(sim: CitySim) -> void:
	for n in sim.people:
		n.memories = n.memories.filter(func(m: Dictionary) -> bool: return m.kind != "sighting" or sim.clock.seconds - m.time < 15.0 * 86400.0)
		if n.alive and not n.gone and n.alarm == "" and not n.in_custody: sim._settle(n)
	sim._density(); sim.traffic.cars.clear(); for l in sim.traffic.lanes: l.cars = []
	for l in sim.traffic.links: l.cars = []

## He goes to work, eats, pays what is owed, shaves or does not.
func _keep_him(sim: CitySim, r: RandomNumberGenerator) -> void:
	var p := sim.player; var day := sim.clock.day_index()
	if not p.fired and sim.clock.weekday() not in [0, 3] and day > 0: p.money += 8.0 * sim.wage() * .82; p.worked_today = day; p.shifts += 1
	elif not p.fired: p.worked_today = day
	elif sim.clock.weekday() in [1, 2, 4, 5] and r.randf() < .6: p.money += 24.0 * sim.dear()  # day labor
	var food := 6.4 * sim.dear()
	if p.money >= food: p.money -= food; p.hunger = .25; broke = 0
	else: p.money = maxf(0.0, p.money - 1.0); p.hunger = minf(1.0, p.hunger + .3); broke += 1; if broke == 3: stop = "BROKE"
	if r.randf() < .012: var c := r.randf_range(12, 70) * sim.dear(); p.money = maxf(0.0, p.money - c); write(sim, ["The car needed a water pump.", "A tooth. The dentist on Alton takes cash.", "Shoes. The old ones let the rain in.", "The fan died. Bought another."][r.randi() % 4])
	if day >= p.rent_due_day and p.pay(sim.rent()): p.rent_due_day += 7; p.rent_late = 0; if day >= p.rent_due_day: p.rent_due_day = day + 7
	p.money = snappedf(p.money, .01)
	for i in range(p.wounds.size() - 1, -1, -1):
		p.wounds[i].severity -= .12
		if p.wounds[i].severity <= 0.0: p.wounds.remove_at(i)
	p.blood_level = minf(1.0, p.blood_level + .1); p.stamina = 1.0; p.quiet = maxf(0.0, p.quiet - .4); p.gas = maxf(p.gas, .4)
	p.beard = minf(1.0, p.beard + .11) if p.beard > .5 else r.randf_range(.02, .3)
	var heat := sim.identity_pressure()
	p.stress = lerpf(p.stress, .18 + .30 * p.urge + .25 * heat, .3); p.fatigue = lerpf(p.fatigue, .18 + .30 * p.urge, .4)
	p.stability = lerpf(p.stability, clampf(.84 - .36 * p.urge - .035 * minf(p.kills, 9), .15, 1.0), .06)

## The daily step, lived or not.
func day(sim: CitySim) -> void:
	var d := sim.clock.day_index(); if d == last_day: return
	last_day = d; var r: RandomNumberGenerator = sim.rng.people; var p := sim.player
	p.urge = clampf(p.urge + (.0088 if p.kills > 0 else .0042) * (1.0 + .05 * minf(p.kills, 10)) * (1.0 - .35 * p.urge), 0.0, 1.0)
	var named := {}; var gone := {}; var count := sim.people.size()
	for i in count:
		var n := sim.people[i]
		if not n.alive or n.has_meta("moved"): continue
		n.grief *= .985
		if n.gone:
			if n.until < sim.clock.seconds and n.found and not n.in_custody:  # home from the hospital
				n.gone = false; n.hidden = false; n.wounds.clear(); n.blood = 1.0; n.shock = 0.0; n.trauma = "steady"; n.alarm = ""; n.pose = ""; n.fear = 1.0; n.called = false; sim._settle(n)
			continue
		if n.in_custody or n.down(): continue
		if (n.id * 37 + 11) % 365 == d % 365: n.age += 1
		if n.job == "tourist":
			if (n.id * 7 + d) % 9 == 0: gone[n.id] = "home"
			continue
		var old := float(n.age - 60) / 24.0; var close := n.home == p.home and n.age > 58
		if old > 0.0 and r.randf() < (.010 + .075 * old * old) / 365.0 * (.4 if close else 1.0):  # hearts, mostly
			n.alive = false; n.gone = true; n.hidden = true; n.found = true; n.died = sim.clock.seconds; sim._release(n); n.place = -1; _left(sim, n, d)
			mourn(sim, n, .6)
			if n.home == p.home: write(sim, "%s died. In bed, they said. The ambulance didn't use its siren." % n.first_name())
			continue
		if n.home < 0 or gone.has(n.household) or close: continue
		var restless: float = .00030 * {"poor": 2.2, "young": 2.4, "night": 2.0, "old": .5, "rich": .7}.get(n.taste, 1.0) + .0016 * n.fear * n.fear + .006 * n.grief * n.grief
		if n.household == n.id and r.randf() < restless: gone[n.id] = "fear" if n.fear > .5 else "rent"
	if not gone.is_empty(): named = _named(sim)
	for id: int in gone: _leave(sim, id, gone[id], named, d)
	_let_rooms(sim, d, r); _fill_posts(sim, d, r)
	if d % 7 == 3: _clothes(sim, r)
	_whisper(sim, r)
	_courts(sim, d, r); _brass(sim, d, r); _write_day(sim, d)
	sim.weather.gale = maxf(0.0, sim.weather.gale - .55)

## People the case files talk about keep their place in them.
func _named(sim: CitySim) -> Dictionary:
	var o := {}
	for e: Dictionary in sim.cases.evidence: if e.data.has("who"): o[e.data.who] = true
	for i: Dictionary in sim.cases.incidents: o[i.victim] = true
	for i: Dictionary in sim.cases.interviews: o[i.who] = true
	for i: Dictionary in sim.cases.orders: o[i.who] = true
	for c: Dictionary in sim.cases.cases: for s: Array in c.suspects: o[s[0]] = true
	for t: Dictionary in sim.media.toll + sim.media.flyers: o[t.id] = true
	o[sim.media.whispered] = true; o[sim.cases.arrested] = true; o[sim.held] = true
	return o

func _left(sim: CitySim, n: Npc, d: int) -> void:
	if n.work >= 0: vacancies.append({"b": n.work, "job": n.job, "week": n.week, "day": d})
	if n.unit >= 0 and sim.locks.household(sim, n.home, n.unit).is_empty(): empty["%d/%d" % [n.home, n.unit]] = d
	elif n.unit < 0 and n.home >= 0 and sim.map.buildings[n.home].kind == "apts" and not sim.people.any(func(o: Npc) -> bool: return o.home == n.home and o.household == n.household and o.alive and not o.gone): empty["%d/up%d" % [n.home, n.household]] = d  # somewhere over your head
	n.work = -1

## A murder does this too, once the family has been told.
func vacate(sim: CitySim, n: Npc) -> void: _left(sim, n, sim.clock.day_index())

func mourn(sim: CitySim, v: Npc, k := 1.0) -> void:
	for id: int in v.friends:
		var f := sim.people[id]; if not f.alive: continue
		f.grief = maxf(f.grief, k * (1.0 if f.household == v.household else .45)); if k >= 1.0: f.fear = minf(1.0, f.fear + .3)

func leave_for_good(sim: CitySim, n: Npc) -> void: _leave(sim, n.id, "ohio", _named(sim), sim.clock.day_index())

func _leave(sim: CitySim, id: int, why: String, named: Dictionary, d: int) -> void:
	var head := sim.people[id]; var group: Array[Npc] = [head]
	if head.job != "tourist": group.assign(sim.people.filter(func(n: Npc) -> bool: return n.household == head.household and n.home == head.home and n.alive and not n.gone and not n.in_custody and n.household >= 0))
	else:  # another guest, same bed
		var t := Population.person(sim.rng.people, id, sim.rng.people.randi_range(22, 66), sim.rng.people.randi() % 2, Population.pick(sim.rng.people, {"en": .7, "es": .3})); t.home = head.home; t.job = "tourist"; t.taste = "guest"; Population.dress(t, sim.rng.people); _swap(sim, id, t, named); return
	if head.home == sim.player.home: write(sim, "%s moved out. %s" % [head.name, {"fear": "Didn't say goodbye to anyone.", "rent": "Left a lamp by the dumpster. I took it."}.get(why, "")])
	if why == "fear": told["fled"] = told.get("fled", 0) + 1
	for n in group:
		sim._release(n); n.gone = true; n.hidden = true; n.place = -1; n.set_meta("moved", d); _left(sim, n, d)

## Put a new person in an old place, or at the end of the list if the old one is still wanted for something.
func _swap(sim: CitySim, id: int, n: Npc, named: Dictionary) -> int:
	if id >= 0 and not named.has(id):
		var old := sim.people[id]; sim._release(old)
		for f in sim.people: if id in f.friends: f.friends.erase(id)
		n.id = id; sim.people[id] = n
	else:
		if id >= 0: sim.people[id].gone = true; sim.people[id].hidden = true; sim.people[id].place = -1; sim._release(sim.people[id]); sim.people[id].set_meta("moved", last_day)
		n.id = sim.people.size(); sim.people.append(n)
	sim._settle(n); return n.id

## Rooms do not stay empty, though in a bad month they stay empty longer.
func _let_rooms(sim: CitySim, d: int, r: RandomNumberGenerator) -> void:
	if empty.is_empty(): return
	var free := []; var named := {}
	for k: String in empty.keys():
		if d - empty[k] < 9 or r.randf() > .045 * (1.0 - .8 * sim.media.fear): continue
		var b := int(k.get_slice("/", 0)); var over := "up" in k; var u := -1 if over else int(k.get_slice("/", 1)); empty.erase(k); var bd := sim.map.buildings[b]
		if free.is_empty(): named = _named(sim); for n in sim.people: if n.has_meta("moved") and not named.has(n.id): free.append(n.id)
		var new: Array[Npc] = []; Population.household(sim.map, r, b, {"id": -1, "taste": "rich" if bd.style == "tower" else ["old", "worker", "young"][r.randi() % 3], "beds": 2} if over else bd.plan.units[u], new); var to := {}
		for n in new: var was := n.id; Population.occupy(n, r); to[was] = _swap(sim, free.pop_back() if free else -1, n, {})
		for n in new: n.friends = n.friends.map(func(f: int) -> int: return to[f]); n.household = to[n.household]
		for n in sim.people.duplicate():  # they get to know whoever is on the landing
			if n.home == b and n.alive and not n.gone and not n in new and r.randf() < .3: n.friends.append(new[0].id); new[0].friends.append(n.id)
		if b == sim.player.home: write(sim, "New people upstairs. They walk heavy, or the floor is thin." if over else "New people in number %d. %s nodded at me on the stairs." % [u + 1, new[0].first_name()])

func _fill_posts(sim: CitySim, d: int, r: RandomNumberGenerator) -> void:
	for i in range(vacancies.size() - 1, -1, -1):
		var v: Dictionary = vacancies[i]; if d - v.day < 4 or r.randf() > .18: continue
		var best: Npc = null; var s := 1e9; var at: Vector3 = sim.map.buildings[v.b].door
		for n in sim.people:
			if not n.alive or n.gone or n.in_custody or n.work >= 0 or n.home < 0 or n.age > 62 or n.job in ["tourist", "homeless", "retiree"]: continue
			var q: float = sim.map.buildings[n.home].door.distance_to(at) + r.randf() * 150.0; if q < s: s = q; best = n
		if best: best.job = v.job; best.work = v.b; best.week = v.week; vacancies.remove_at(i)

## Cold snaps bring out jackets nobody has worn since last year.
func _clothes(sim: CitySim, r: RandomNumberGenerator) -> void:
	var cold: bool = sim.clock.date().month in [12, 1, 2]
	for n in sim.people:
		var had: String = n.get_meta("warm", "")
		if cold and had == "" and n.look.body in ["m_tee", "m_tank", "f_tee", "f_tank"] and r.randf() < .25: n.set_meta("warm", n.look.body); n.look = n.look.duplicate(); n.look.body = "m_jacket" if n.sex == 0 else "f_jacket"; n.look.pattern = 0
		elif not cold and had != "": n.look = n.look.duplicate(); n.look.body = had; n.remove_meta("warm")

## Killing leaves habits, and habits get noticed. When the whole city is looking for somebody, people phone in what they noticed.
func after(sim: CitySim, n: Npc) -> void:
	var p := sim.player; var k := .10 + .10 * p.blood + (.12 if n.home == p.home else 0.0) + (.05 if p.dirty.size() > 0 else 0.0)
	for w in sim.people:
		if w.knows_player and w.alive and w.id != n.id: for m: Dictionary in w.memories: if m.kind == "sighting" and absf(m.time - sim.clock.seconds) < 7200.0: k += .06; break
	talk += minf(k, .5)

func _whisper(sim: CitySim, r: RandomNumberGenerator) -> void:
	talk *= .991
	var m := sim.media; if talk < .05 or m.stage < 1 or r.randf() > talk * (.02 + .10 * m.fear) * (1.0 if m.stage < 2 else 1.6): return
	var live: Array = sim.cases.incidents.filter(func(i: Dictionary) -> bool: return i.reported >= 0.0 and i.victim >= 0 and sim.clock.seconds - i.time < 200.0 * 86400.0)
	if live.is_empty(): return
	var inc: Dictionary = live[r.randi() % live.size()]
	sim.cases.add_evidence("named", r.randf_range(.15, .45), sim.clock.seconds, inc.pos, inc.id, ["a caller who works with the player", "a tenant at the Seabreeze who hears the player come in late", "a customer at the Night Owl", "somebody who saw the player's car"][r.randi() % 4], {"who": -1, "tip": true})

## The wrong man, and how long that takes.
func _courts(sim: CitySim, d: int, r: RandomNumberGenerator) -> void:
	var a := sim.cases.arrested; if a < 0: return
	var since: int = told.get_or_add("jailed%d" % a, d)
	if d - since > 160 and not told.has("tried%d" % a) and r.randf() < .02:
		told["tried%d" % a] = true; sim.media.report("convicted", {"name": sim.people[a].name}); sim.player.stability = maxf(0.0, sim.player.stability - .08)
		write(sim, "They gave %s life. Eleven hours, the jury was out. I looked at the picture a long time." % sim.people[a].name)

## City Hall gives a detective about a year and a half, less if he keeps bringing in the wrong people.
func _brass(sim: CitySim, d: int, r: RandomNumberGenerator) -> void:
	var f := sim.cases
	if f.bicycles >= 0:
		if d - f.bicycles > 25 and not told.has("bicycles") and f.interviews.any(func(i: Dictionary) -> bool: return i.who == -1) and not sim.player.wanted: told["bicycles"] = d; sim.emit("FAREWELL", sim.home_pos(-1), {})
		return
	if sim.media.stage < 2 or f.arrested >= 0: return
	var first: int = told.get_or_add("force", d); if d - first > 540 - 130 * mini(f.mistaken, 3) and r.randf() < .012 + .01 * sim.media.pressure:
		f.hand_over(sim); sim.media.report("reassigned", {"dead": sim.media.killings}); write(sim, "Reyes was on page three with a box in his arms. They've given it to a man called Kinney.")

func write(sim: CitySim, line: String) -> void:
	var dt := sim.clock.date(); diary.append({"day": sim.clock.day_index(), "date": "%s %d" % [SimClock.MONTHS[dt.month].left(3), dt.day], "text": line})
	if diary.size() > 90: diary.pop_front()

const HOLIDAY := {"7-4": "Fireworks till two. Every dog on the block under a bed.", "10-31": "Halloween. A man dressed as a policeman bought ice. He might have been a policeman.", "11-26": "Turkey sandwich at the counter. Dolores put a paper pilgrim on it.", "12-24": "Seventy-four degrees and somebody's radio playing sleigh bells.", "12-25": "Ellen sent socks. They're good socks.", "1-1": "They fired guns at the sky at midnight. Nobody called it in.", "2-14": "Sold out of cards by nine. Sold out of the sad ones first.", "3-20": "First day of spring. You can tell by the calendar.", "9-7": "Labor Day. I labored."}
const PLAIN := ["Nothing happened. I wrote it down so I'd know.", "Rained at four. Rains at four.", "Swept the lot. Found a child's shoe and a peso.", "Slept nine hours. Didn't dream, or didn't keep it.", "Changed the tube over the freezer. It buzzes in a different key.", "Walked home along the water. The freighters sit out there with their lights on like a street.", "A man wanted change for a hundred. I said I'd never seen one.", "Ellen called. We talked about her sink.", "The ice machine broke. Everyone took it personally.", "Bought peaches. Ate them over the sink.", "Watched the men play dominoes. One of them slams every tile.", "Read the whole paper. Even the tides.", "Pelicans on the seawall, five of them, like a jury."]
const WANT := ["Couldn't sleep. Counted the footsteps upstairs, and then what was between them.", "Followed a man for six blocks tonight. He was going home. I went home.", "Hands won't keep still. I hold the counter.", "I know when the woman in the blue door puts her light out. I didn't try to know it.", "Thought about it at the register. Gave somebody eleven dollars too much.", "It isn't a voice. People think it's a voice.", "Sat in the car outside a building I don't live in. An hour. Drove back.", "It's like being thirsty and everybody walking past with water."]
const FEAR := ["Nobody comes in alone any more. They wait outside till there's two.", "Sold every flashlight we had.", "A woman asked me to watch her walk to her car. She thanked me. She meant it.", "There's a sign in the elevator across the street: KNOW YOUR NEIGHBOR.", "They were talking about him at the counter. One of them said he'd know him anywhere. He was looking right at me.", "Two men beat up a third behind the laundry because he wouldn't say his name. It wasn't him, obviously.", "My boss put a bat under the register. He showed me how to hold it.", "They call him something now. It's a stupid name. I say it when I'm shaving."]
const AFTER := ["Three months. They've taken down the flyers on Collins. There are staples where they were.", "People sit on their steps again. It takes about that long.", "The detective's car hasn't been by. I noticed I'd been looking.", "They painted the wall."]

func _write_day(sim: CitySim, d: int) -> void:
	var dt := sim.clock.date(); var k := "%d-%d" % [dt.month, dt.day]; var p := sim.player; var r := RandomNumberGenerator.new(); r.seed = hash("%d/%d" % [sim.seed_value, d])
	if HOLIDAY.has(k): write(sim, HOLIDAY[k]); return
	if r.randf() > .14: return
	var o: Array = PLAIN; var x := r.randf()
	if p.kills > 0 and sim.media.fear > .3 and x < .75: o = FEAR
	elif p.urge > .55 and x < .25 + p.urge * .6: o = WANT
	elif p.kills > 0 and sim.media.killings > 0 and d - sim.media.last_kill in range(75, 130) and x < .4: o = AFTER
	var i := r.randi() % o.size(); var key := "%s%d" % [o[0].left(6), i]
	if d - told.get(key, -999) < 200: return
	told[key] = d; write(sim, o[i])
