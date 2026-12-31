class_name Motor
extends RefCounted
## Cars that are his, cars that are not, and who is looking for them.

## How each one goes: pull, top speed (m/s), grip, wheelbase, how fast the wheel can be wound on.
const DRIVE := {"coupe": [3.6, 38.0, 6.9, 2.6, 1.5], "sedan": [3.1, 35.0, 6.3, 2.85, 1.3], "wagon": [2.8, 33.0, 6.0, 2.95, 1.2], "compact": [2.7, 31.0, 6.7, 2.3, 1.75], "pickup": [3.3, 34.0, 5.6, 3.1, 1.15], "van": [2.3, 28.0, 5.2, 3.0, 1.05], "taxi": [3.3, 36.0, 6.3, 2.85, 1.3], "aero": [3.4, 38.0, 7.2, 2.65, 1.5], "minivan": [2.6, 31.0, 5.8, 2.85, 1.15]}
const NAME := {"coupe": "coupe", "sedan": "sedan", "wagon": "station wagon", "compact": "little hatchback", "pickup": "pickup", "van": "van", "taxi": "taxi", "aero": "new sedan", "minivan": "minivan"}
const PARTS := {"coupe": 210.0, "sedan": 170.0, "wagon": 150.0, "compact": 110.0, "pickup": 230.0, "van": 190.0, "taxi": 120.0, "aero": 320.0, "minivan": 280.0}
const COLOR := ["cream", "black", "red", "blue", "green", "tan", "yellow", "gray"]

var gone := {}            ## which of the cars at the kerb is not at the kerb any more -> when
var rides: Array = []     ## what he has left standing somewhere, his own among them
var cur := {"id": 0, "own": true, "stolen": false, "noticed": -1.0, "reported": -1.0, "victim": -1, "plates": 0, "painted": false}
var next_id := 1
var stats := {"taken": 0, "pulled": 0, "found": 0, "sold": 0}

static func drive(type: String) -> Array: return DRIVE.get(type, DRIVE.sedan)
## What a witness would call it: an index into Senses.ATTRS.car.
static func look(type: String, color: int) -> int: return 6 if type == "pickup" else [2, 1, 3, 4, 4, 5, 2, 2][color % 8]

func _pack(sim: CitySim) -> Dictionary:
	var p := sim.player; var r := cur.duplicate(); r.merge({"type": p.car_type, "color": p.car_color, "pos": p.car_pos, "yaw": p.car_heading, "damage": p.car_damage, "gas": p.gas, "seats": p.seats, "trunk": p.trunk.duplicate(), "t": sim.clock.seconds}, true); return r
func _load(sim: CitySim, r: Dictionary) -> void:
	var p := sim.player; p.car_type = r.type; p.car_color = r.color; p.car_pos = r.pos; p.car_heading = r.yaw; p.car_damage = r.damage; p.gas = r.gas; p.seats = r.seats; p.trunk = r.trunk.duplicate()
	cur = {}; for k: String in ["id", "own", "stolen", "noticed", "reported", "victim", "plates", "painted"]: cur[k] = r[k]
func _new(sim: CitySim, type: String, color: int, pos: Vector3, yaw: float) -> Dictionary:
	next_id += 1; var r: RandomNumberGenerator = sim.rng.world
	return {"id": next_id, "own": false, "stolen": true, "noticed": -1.0, "reported": -1.0, "victim": -1, "plates": 0, "painted": false, "type": type, "color": color, "pos": CityMap.flat(pos), "yaw": yaw, "damage": 0.0, "gas": r.randf_range(.18, .85), "seats": 0.0, "trunk": [], "t": sim.clock.seconds}

## Leave the one he has where it stands and sit down in another.
func swap(sim: CitySim, r: Dictionary) -> void:
	var was := _pack(sim); for id: int in was.trunk: sim.people[id].pos = was.pos
	rides.erase(r); rides.append(was); _load(sim, r)

func take_parked(sim: CitySim, i: int, type: String, color: int, pos: Vector3, yaw: float) -> void:
	gone[i] = sim.clock.seconds; stats.taken += 1; var r := _new(sim, type, color, pos, yaw); r.noticed = sim.clock.seconds + sim.rng.world.randf_range(.6, 13.0) * 3600.0; swap(sim, r)

## Somebody was driving that. They are on the pavement now, and they have seen his face from a foot away.
func pull_out(sim: CitySim, c: Dictionary, door: Vector3) -> Npc:
	var t := sim.traffic; (t.lanes[c.lane] if c.link < 0 else t.links[c.link]).cars.erase(c); t.cars.erase(c)
	var n: Npc = null; var r: RandomNumberGenerator = sim.rng.people
	for go in 60:
		var q := sim.people[r.randi() % sim.people.size()]
		if q.alive and not q.gone and not q.in_custody and not q.down() and q.id != sim.lure.who and q.alarm == "" and q.age < 76 and (q.hidden or q.act == "away" or q.pos.distance_to(sim.player.pos) > 140.0) and q.stash == "" and q.act != "sleep" and (q.household < 0 or q.home != sim.player.home): n = q; break
	var ride := _new(sim, c.type, c.color, c.pos, c.heading); stats.pulled += 1
	if n:
		sim._release(n); n.hidden = false; n.place = -1; n.far = false; n.pos = CityMap.flat(door); n.path.clear(); n.path_i = 0; n.act = "stroll"; n.pose = ""; n.until = sim.clock.seconds + 1800.0; ride.victim = n.id
		var a := Senses.observe(sim.rng.witness, sim.player.attrs(), .86, .8, sim.player.weapon != "hands", sim.light(n.pos)); a["car"] = [look(c.type, c.color), .95]
		sim.remember(n, "carjack", n.pos, a, .86, .8, -1); n.threat = true; n.trust = 0.0; sim.frighten(n, sim.player.pos, .9, "carjack", sim.player.weapon == "pistol", 2)
		if n.alarm not in ["get_help", "call"]: n.set_meta("report", sim.clock.seconds + 900.0)
	swap(sim, ride); return n

## A patrolman has a list on the dash, and this one may be on it.
func hot(sim: CitySim) -> bool: return cur.stolen and cur.reported >= 0.0 and sim.clock.seconds - cur.reported < 30.0 * 86400.0
func knows(_sim: CitySim) -> float: return (.25 if cur.plates > 0 else 1.0) * (.35 if cur.painted else 1.0)  ## how sure a glance makes him

func second(sim: CitySim) -> void:
	if cur.stolen and cur.reported < 0.0 and cur.victim >= 0 and (sim.people[cur.victim].called or not sim.people[cur.victim].alive): cur.reported = sim.clock.seconds

func hourly(sim: CitySim) -> void:
	var now := sim.clock.seconds; var r: RandomNumberGenerator = sim.rng.police; var all := rides.duplicate(); all.append(cur)
	for q: Dictionary in all:
		if not q.stolen or q.reported >= 0.0: continue
		if q.victim >= 0 and r.randf() < .8 or q.noticed >= 0.0 and now > q.noticed:
			q.reported = now; if not sim.years.passing and q.has("pos"): sim.emit("CAR_GONE", q.pos, {})
	for i in range(rides.size() - 1, -1, -1):
		var q: Dictionary = rides[i]; if q.own or q.pos.distance_to(sim.player.pos) < 40.0: continue
		var odds := .035 if q.reported >= 0.0 else .002; if now - q.t > 6.0 * 86400.0: odds *= 2.0
		if not q.trunk.is_empty(): for id: int in q.trunk: odds = maxf(odds, clampf((sim.decay(sim.people[id]).smell - 24.0) * .006, 0.0, .3))
		if r.randf() > odds: continue
		rides.remove_at(i); stats.found += 1; _found(sim, q)
	for i: int in gone.keys(): if now - gone[i] > 25.0 * 86400.0: gone.erase(i)  # insurance

## Two officers and a flashlight along the seats.
func _found(sim: CitySim, q: Dictionary) -> void:
	var now := sim.clock.seconds; var inc := -1
	for id: int in q.trunk:
		var v := sim.people[id]; v.stash = ""; v.pos = q.pos; inc = v.incident
		var m: Npc = null; for n in sim.people: if n.alive and not n.gone and (m == null or n.pos.distance_squared_to(q.pos) < m.pos.distance_squared_to(q.pos)): m = n
		if m: sim.find_body(m, v)
	if inc < 0 and q.seats > .25: inc = sim._recent_incident(q.pos); if inc < 0 and not sim.cases.incidents.is_empty(): inc = sim.cases.incidents.size() - 1
	if inc >= 0:
		sim.cases.add_evidence("print", .55 if not sim.player.gloves else .1, now, q.pos, inc, "the wheel of a stolen %s" % NAME.get(q.type, "car"), {"owner": -1}, 2.0 * 86400.0)
		if q.victim >= 0: sim.cases.add_evidence("sighting", .6, now, q.pos, inc, "the driver of a stolen %s" % NAME.get(q.type, "car"), {"attrs": Senses.observe(sim.rng.witness, sim.player.attrs(), .8, .7, false, .8), "conf": .8})
	elif sim.cases.printed.has("-1") and sim.rng.police.randf() < .45: sim.emit("THEFT", sim.home_pos(-1), {"what": NAME.get(q.type, "car"), "kind": "car"})
	sim.emit("CAR_FOUND", q.pos, {"type": q.type})

## Gone by morning in eleven pieces.
func sell(sim: CitySim) -> float:
	var got := snappedf(PARTS.get(sim.player.car_type, 150.0) * sim.dear() * (1.0 - .5 * sim.player.car_damage), 5.0); sim.player.money = snappedf(sim.player.money + got, .01); stats.sold += 1; back_to_own(sim); return got
func impound(sim: CitySim) -> void:
	if sim.player.seats > .25 and sim._recent_incident(sim.player.car_pos) >= 0: sim.cases.add_evidence("blood", .7, sim.clock.seconds, sim.player.car_pos, sim._recent_incident(sim.player.car_pos), "the seats of a stolen car", {"owner": -1}, 86400.0)
	stats.found += 1; back_to_own(sim)
## However he lost the other one, his own is wherever he left it.
func back_to_own(sim: CitySim) -> void:
	for r: Dictionary in rides: if r.own: rides.erase(r); _load(sim, r); return
