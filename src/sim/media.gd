class_name Media
extends RefCounted
## The morning paper and the radio. Coverage lags events, feeds fear, and bends witnesses' memories.

var fear := 0.0
var pressure := 0.0
var hot_spot := Vector3(30, 0, 150)
var editions: Array = []   ## {day, date, headline, stories: [{title, body}], sketch}
var wire: Array = []       ## stories waiting for the next edition
var radio: Array = []      ## lines the radio can read now
var last_day := -1
var killings := 0

const FILLER := [["Storm drains to be cleared before peak season", "City crews begin work on Washington Avenue this week. Commissioners say last summer's flooding must not be repeated."],
	["Preservationists rally for Ocean Drive hotels", "Residents and architects gathered to oppose demolition permits for two 1930s hotels. \"You don't tear down your own face,\" one speaker said."],
	["Arrivals rebuild lives on the Beach", "Seven years after the boatlift, many who came from Mariel now own shops, coach baseball and worry about rent like everyone else."],
	["Metromover ridership climbs", "The downtown loop, open just over a year, is carrying more lunchtime riders than planners expected."],
	["Heat index passes 100 again", "Doctors remind older residents to rest at midday and check on neighbors who live alone."],
	["Retirees fight hotel closures", "Long-term guests say they were given thirty days. \"I have lived in this room eleven years,\" said one tenant."],
	["Fishing pier reopens after repairs", "Anglers lined up before dawn. The first catch of note was a boot."]]

func report(kind: String, data: Dictionary) -> void:
	wire.append({"kind": kind, "data": data})

func step_day(sim: CitySim, rng: RandomNumberGenerator) -> void:
	fear *= .90; pressure *= .93
	var stories := []
	var sketch := {}
	for w: Dictionary in wire:
		var d: Dictionary = w.data
		match w.kind:
			"homicide":
				killings += 1
				var shock_: float = .16 + .07 * minf(killings, 6)
				fear = minf(1.0, fear + shock_); pressure = minf(1.5, pressure + shock_ * 1.2)
				hot_spot = d.pos
				stories.append({"title": ["Man found dead", "Woman found dead"][d.sex] + " near " + d.where if killings < 3 else "Another killing on the Beach: %d dead" % killings,
					"body": "%s, %d, was found %s near %s. Police are asking anyone who saw something unusual that evening to call the Beach station." % [d.name, d.age, d.when, d.where] + (" Neighbors said they had begun locking doors they never used to." if killings > 1 else "")})
			"assault":
				fear = minf(1.0, fear + .10); pressure = minf(1.5, pressure + .10); hot_spot = d.pos
				stories.append({"title": "Resident attacked near " + d.where, "body": "A %d-year-old resident is in hospital after an attack. Detectives hope to speak to the victim when doctors allow." % d.age})
			"missing":
				fear = minf(1.0, fear + .04)
				stories.append({"title": "Family asks for help finding %s" % d.name, "body": "%s, %d, has not been seen since %s. Relatives say it is not like %s to miss work." % [d.name, d.age, d.when, ["him", "her"][d.sex]]})
			"serial":
				fear = minf(1.0, fear + .25); pressure = minf(1.5, pressure + .5)
				stories.append({"title": "POLICE LINK KILLINGS; TASK FORCE FORMED", "body": "For the first time, police said the deaths may be the work of one person. Extra patrols begin tonight. Federal analysts have been asked to review the files."})
			"arrest": stories.append({"title": "Arrest in Beach case", "body": "%s was taken into custody. Friends insisted police have the wrong person." % d.name}); pressure *= .5; fear *= .7
			"release": stories.append({"title": "Suspect freed as violence continues", "body": "%s was released after a new attack took place while they were in a cell. The police chief declined to answer questions." % d.name}); pressure += .3
			"sketch":
				sketch = d.sketch
				stories.append({"title": "Police release sketch", "body": "The person sought is described as %s. Tips may be left anonymously." % d.text})
				_contaminate(sim, d.beliefs, rng)
	wire.clear()
	var lead: String = stories[-1].title if stories else ""
	var order := range(FILLER.size())
	while stories.size() < 3:
		var i: int = order.pop_at(rng.randi() % order.size())
		stories.append({"title": FILLER[i][0], "body": FILLER[i][1]})
	if lead == "": lead = stories[0].title
	editions.append({"day": sim.clock.day_index(), "date": sim.clock.date_text(), "headline": lead, "stories": stories, "sketch": sketch, "weather": Weather.NAMES[sim.weather.state], "temp": int(sim.weather.temp_c * 1.8 + 32.0)})
	if editions.size() > 12: editions.pop_front()
	radio = ["%s. %d degrees on the Beach." % [lead, editions[-1].temp]]
	for s: Dictionary in stories: radio.append(s.title + ".")
	if pressure > .4 and rng.randf() < pressure:
		for i in rng.randi_range(1, 4): _tip(sim, rng)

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

## Tip lines are mostly junk.
func _tip(sim: CitySim, rng: RandomNumberGenerator) -> void:
	if sim.cases.incidents.is_empty(): return
	var inc: Dictionary = sim.cases.incidents[rng.randi() % sim.cases.incidents.size()]
	if rng.randf() < .4:  # someone names a neighbour they never liked
		var n: Npc = sim.people[rng.randi() % sim.people.size()]
		sim.cases.add_evidence("named", rng.randf_range(.1, .75), sim.clock.seconds, inc.pos, inc.id, "an anonymous caller who named %s" % n.name, {"who": n.id})
		return
	var a: String = ["height", "build", "hair", "beard", "glasses"][rng.randi() % 5]
	sim.cases.add_evidence("tip", rng.randf_range(.03, .22), sim.clock.seconds, inc.pos, inc.id, "an anonymous tip", {"attrs": {a: [rng.randi() % Senses.ATTRS[a].size(), rng.randf_range(.1, .5)]}})
