class_name Scape
extends RefCounted
## The city by ear. Beds that swell and fade with where he is standing, and single sounds that belong to a part of town and an hour.

var g: Game
var _wait := 3.0
var _air: Array = []   ## walls with an air conditioner humming in them
var _slow := 0.0
var _crowd := 0
var _by := 1e9         ## metres to the bay or the river
var _train := -1

func beds(dt: float, eye: Vector3, inside: bool) -> void:
	var sim := g.sim; var h := sim.clock.hour(); var muffle := -13.0 if inside else 0.0; _slow -= dt
	if _slow <= 0.0:
		_slow = .5; _by = minf(absf(eye.x - CityData.SHORE_E) if eye.x > -640.0 else absf(eye.x - CityData.SHORE_W), 1e9)
		if eye.x < -640.0: _by = minf(_by, maxf(CityData.RIVER.x - eye.z, eye.z - CityData.RIVER.y))
		_crowd = 0
		for id: int in g.actors.people: var n := sim.people[id]; if n.alarm == "" and not n.down() and n.act not in ["sleep", "home"] and n.pos.distance_to(eye) < 26.0: _crowd += 1
	Sound.bed("lap", "amb_lap", -13.0 - 20.0 * log(maxf(_by, 5.0) / 5.0) / log(10.0) * .8 + muffle if _by < 70.0 and eye.x < 60.0 else -80.0)
	var hw := absf(eye.x - CityData.RAIL_X); Sound.bed("highway", "amb_highway", -11.0 - 20.0 * log(maxf(hw, 12.0) / 12.0) / log(10.0) + 8.0 * (Above.rush(h) - .6) + muffle if hw < 330.0 else -80.0)
	Sound.bed("palms", "amb_palms", -30.0 + 13.0 * sqrt(sim.weather.wind) + muffle if CityMap.area_at(eye) not in ["Downtown", "the River"] else -80.0)
	Sound.bed("crowd", "amb_crowd", -40.0 + 6.5 * log(maxf(_crowd - 4.0, 1.0)) / log(2.0) + (4.0 if inside else 0.0) if _crowd > 6 and sim.media.fear < .8 else -80.0)

## What bodies near him do: the hurt, the sleeping, the ones who have just seen.
var _soon := 1.0
var _froze := {}
func close(dt: float) -> void:
	_soon -= dt; if _soon > 0.0: return
	_soon = .5; var eye := g.sim.player.pos
	for id: int in g.actors.people:
		var n: Npc = g.sim.people[id]; if not n.alive or n.gone or n.hidden or n.pos.distance_to(eye) > 14.0: continue
		var at := n.pos + Vector3(0, 1.5 if not n.down() and n.act != "sleep" else .5, 0)
		if n.down():
			if randf() < .09 * clampf(n.blood * 1.6, .3, 1.0): Sound.at("groan", at, -13.0 + 6.0 * n.blood, .82 if n.sex == 0 else 1.18, 3.0, "Voice")
		elif n.act == "sleep":
			if n.alarm == "" and n.pos.distance_to(eye) < 6.0 and randf() < .16: Sound.at("breath_calm", at, -21.0, (.86 if n.sex == 0 else 1.05) * randf_range(.96, 1.04), 1.6, "Voice")
		elif n.alarm == "": _froze.erase(id)
		elif not _froze.has(id): _froze[id] = true; if n.alarm in ["freeze", "hide", "get_help"]: Sound.at("gasp", at, -9.0, .85 if n.sex == 0 else 1.1, 3.0, "Voice")

## Whoever finds one.
func found(at: Vector3) -> void:
	if at.distance_to(g.sim.player.pos) > 45.0: return
	Sound.at("gasp", at + Vector3(1.5, 1.5, 0), -3.0, 1.0, 5.0, "Voice")
	if randf() < .35: g.get_tree().create_timer(2.6).timeout.connect(func() -> void: if g.state == "play": Sound.at("vomit", at + Vector3(3.0, 1.0, 1.0), -7.0, 1.0, 4.0, "Voice"))

## [sound, areas ("" is anywhere), from hour, to hour, weight, db, reach of one unit, height, near, far]
const ONES := [["gull_0", "sea", 6.0, 19.5, 4.0, -7.0, 9.0, 12.0, 15, 50], ["gull_1", "sea", 6.0, 19.5, 2.5, -8.0, 9.0, 12.0, 20, 60], ["gull_2", "sea", 6.0, 19.5, 3.0, -8.0, 9.0, 12.0, 15, 60],
	["rooster", "Little Havana", 4.6, 8.5, 7.0, -8.0, 10.0, .6, 30, 80], ["rooster", "Overtown", 5.0, 8.0, 3.0, -10.0, 10.0, .6, 40, 90], ["rooster", "Little Havana", 8.5, 17.0, .7, -11.0, 10.0, .6, 40, 90],
	["boat_horn", "the River", 6.0, 22.0, 1.6, -4.0, 22.0, 3.0, 60, 150], ["boat_horn", "the Causeway", 6.0, 22.0, .8, -8.0, 22.0, 3.0, 90, 200], ["boat_horn", "Brickell", 6.0, 22.0, .6, -10.0, 22.0, 3.0, 100, 200],
	["dominoes", "Little Havana", 10.0, 20.0, 2.4, -12.0, 4.0, .9, 8, 22], ["mower", "house", 9.0, 18.0, 1.5, -13.0, 8.0, .5, 40, 80], ["sprinkler", "house", 6.0, 9.5, 2.4, -15.0, 4.0, .4, 8, 25], ["sprinkler", "Flamingo", 17.0, 20.0, 1.2, -15.0, 4.0, .4, 8, 25],
	["screen_door", "house", 7.0, 22.0, 2.0, -12.0, 5.0, 1.2, 14, 40], ["dishes", "homes", 18.0, 21.0, 2.4, -17.0, 4.0, 2.0, 7, 22], ["dishes", "homes", 7.0, 9.0, 1.2, -18.0, 4.0, 2.0, 7, 22], ["baby", "homes", 20.0, 24.0, .5, -20.0, 5.0, 4.5, 14, 32], ["baby", "homes", 0.0, 6.0, .8, -21.0, 5.0, 4.5, 14, 32],
	["horn", "Downtown", 7.5, 19.0, 2.6, -13.0, 12.0, 1.0, 40, 120], ["horn", "South Beach", 17.0, 26.0, .8, -16.0, 12.0, 1.0, 50, 120], ["dog", "house", 6.0, 24.0, 1.6, -15.0, 8.0, .5, 30, 80], ["dog_small", "homes", 8.0, 22.0, .8, -17.0, 6.0, 4.0, 14, 40],
	["glass", "Overtown", 21.0, 28.0, .6, -14.0, 7.0, .3, 30, 70], ["glass", "South Beach", 23.0, 28.0, .6, -15.0, 7.0, .3, 30, 80], ["shutter", "", 6.5, 9.0, .8, -14.0, 7.0, 1.5, 20, 60], ["hammering", "Brickell", 8.0, 16.0, 1.8, -12.0, 9.0, 22.0, 60, 130], ["hammering", "Overtown", 9.0, 16.0, .6, -12.0, 8.0, 3.0, 40, 90],
	["phone_ring", "homes", 8.0, 23.0, .8, -20.0, 4.0, 4.0, 9, 26], ["door_close", "homes", 6.0, 24.0, 2.0, -15.0, 5.0, 1.2, 12, 34], ["car_door", "", 6.0, 25.0, 1.6, -13.0, 7.0, .8, 22, 60], ["car_start", "homes", 5.5, 9.0, 2.0, -13.0, 7.0, .7, 22, 60], ["voice_f_1", "homes", 9.0, 23.0, .6, -20.0, 5.0, 4.0, 12, 30], ["voice_m_2", "homes", 9.0, 25.0, .6, -20.0, 5.0, 4.0, 12, 30]]

static func fits(where: String, area: String, eye: Vector3, houses: bool, homes: bool) -> bool:
	match where:
		"": return true
		"sea": return eye.x > 85.0 or area in ["the River", "the Causeway"] or eye.x < -380.0 and eye.x > -420.0 or eye.x < -630.0 and eye.x > -670.0
		"house": return houses
		"homes": return homes or houses
	return where == area

func ones(dt: float) -> void:
	_wait -= dt; if _wait > 0.0: return
	var sim := g.sim; var r := g.talk_r; var h := sim.clock.hour(); var eye := sim.player.pos; var area := CityMap.area_at(eye); _wait = r.randf_range(4.0, 13.0)
	# Two or three times a night a freight goes by west of everything.
	var slot := int(sim.clock.seconds / 3600.0)
	if h > 21.0 or h < 5.5:
		if slot != _train and slot % 3 == 1 and eye.x < -560.0: _train = slot; _wait = 11.0; Sound.at("train_horn", Vector3(-1180, 6, clampf(eye.z + 80.0, NORTH_, SOUTH_)), 0.0, 1.0, 60.0); g.get_tree().create_timer(12.0).timeout.connect(func() -> void: if g.state == "play": Sound.at("train_pass", Vector3(-1170, 3, sim.player.pos.z), -2.0, 1.0, 46.0)); return
	if sim.weather.rain > .5 or g.player.driving: return
	var houses := false; var homes := CityMap.aloft(eye)
	for b in sim.map.buildings:
		if b.door.distance_squared_to(eye) > 2500.0: continue
		if b.kind != "apts": continue
		if b.style in ["bungalow", "spanish", "shotgun", "duplex", "rows"]: houses = true
		else: homes = true
	var hush := 1.0 - .55 * sim.media.fear * float(h > 20.0 or h < 6.0); var total := 5.0; var fit := []
	for o: Array in ONES:
		if not (h >= o[2] and h < o[3] or h + 24.0 < o[3]) or not fits(o[1], area, eye, houses, homes): continue
		if CityMap.aloft(eye) and o[1] != "homes": continue  # nothing from the street carries this high
		total += o[4] * hush; fit.append(o)
	var x := r.randf() * total
	for o: Array in fit:
		x -= o[4] * hush
		if x > 0.0: continue
		var a := r.randf() * TAU; var d := r.randf_range(o[8], o[9]); var at := eye + Vector3(cos(a) * d, o[7], sin(a) * d); Sound.at(o[0], at, o[5], r.randf_range(.92, 1.09), o[6]); return
const NORTH_ := -226.0
const SOUTH_ := 546.0
