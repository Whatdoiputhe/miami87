class_name Leavings
extends RefCounted
## What he had on him and does not want any more. A thing that has been thrown away has not stopped existing:
## it is in a truck, or on a sandbar, or in the hands of a man who looks through dumpsters for a living.

const DAY := 86400.0
const THINGS := ["knife", "hammer", "pistol"]
var used := {}        ## thing -> {inc, t}: what it was last used for
var bag := {}         ## clothes in a grocery bag: {outfits, blood, inc}
var thrown: Array = []
var turned_up := 0

func mark(sim: CitySim, thing: String, inc: int) -> void:
	if thing in THINGS: used[thing] = {"inc": inc, "t": sim.clock.seconds}

## The clothes with something in them, folded away under the bread.
func pack(sim: CitySim) -> void:
	var p := sim.player; if p.dirty.is_empty(): return
	var worst := 0.0; var stained := []
	for k: String in p.dirty: if p.dirty[k] > .05: worst = maxf(worst, p.dirty[k]); stained.append(k)
	if stained.is_empty(): return
	bag = {"outfits": stained, "blood": maxf(worst, bag.get("blood", 0.0)), "inc": sim.cases.incidents.size() - 1 if p.kills > 0 else -1}
	for k: String in stained: p.closet.erase(k); p.dirty.erase(k)
	p.items["bag"] = 1

func has_bag(sim: CitySim) -> bool: return sim.player.items.get("bag", 0) > 0 and not bag.is_empty()

func can_throw(sim: CitySim) -> Array:
	return (["bag"] + THINGS).filter(func(k: String) -> bool: return sim.player.items.get(k, 0) > 0)

## Shoes nobody should find under his bed.
func box(sim: CitySim, pair: String) -> void:
	var p := sim.player; if p.pairs.size() < 2 or not pair in p.pairs: return
	p.pairs.erase(pair); if p.pair == pair: p.pair = p.pairs[0]
	var wet: float = p.soaked.get(pair, 0.0); p.soaked.erase(pair); if p.items.get("bag", 0) < 1: bag = {"outfits": [], "blood": 0.0, "inc": -1}
	bag.outfits.append(pair); if wet > .05: bag.blood = maxf(bag.blood, wet); bag.inc = sim.cases.incidents.size() - 1 if p.kills > 0 else bag.inc
	p.items["bag"] = 1

## where: "dumpster" or "water".
func throw(sim: CitySim, thing: String, where: String, pos: Vector3) -> void:
	var p := sim.player; var inc: int = bag.get("inc", -1) if thing == "bag" else used.get(thing, {}).get("inc", -1)
	p.items[thing] = p.items.get(thing, 1) - 1; if p.items[thing] <= 0: p.items.erase(thing)
	if p.weapon == thing and not p.items.has(thing): p.weapon = "hands"; p.weapon_out = false
	if p.tucked == thing and not p.items.has(thing): p.tucked = ""
	if thing == "pistol": p.rounds = 0
	var seen := sim.shadow.on and where == "dumpster" and sim.shadow.binned(sim, pos, {"bag": "a bag of clothes", "knife": "a knife", "hammer": "a hammer", "pistol": "a pistol"}[thing])
	var blood: float = bag.get("blood", 0.0) if thing == "bag" else .5 if inc >= 0 else 0.0
	if thing == "bag": bag = {}
	else: used.erase(thing)
	if inc >= 0 and not seen: thrown.append({"thing": thing, "where": where, "pos": pos, "inc": inc, "t": sim.clock.seconds, "blood": blood, "gone": false, "gun": p.gun})

## Put down where somebody can fall over it, or in his own room.
func lay(sim: CitySim, thing: String, pos: Vector3, o: Dictionary) -> void:
	var inc: int = bag.get("inc", -1) if thing == "bag" else used.get(thing, {}).get("inc", -1); o["inc"] = inc
	if thing == "bag": o["bag"] = bag; bag = {}
	elif used.has(thing): o["used"] = used[thing]; used.erase(thing)
	var b := sim.map.building_at(pos); var home := b >= 0 and b == sim.player.home and sim.map.unit_at(sim.map.buildings[b], pos) == sim.player.unit
	if inc >= 0 and not home: thrown.append({"thing": thing, "where": "street", "pos": pos, "inc": inc, "t": sim.clock.seconds, "blood": .5, "gone": false, "gun": sim.player.gun, "loose": o.id})
func lift(_sim: CitySim, o: Dictionary) -> void:
	if o.has("bag"): bag = o.bag
	if o.has("used"): used[o.k] = o.used
	for q: Dictionary in thrown: if q.get("loose", -1) == o.id: thrown.erase(q); break

## Once an hour somebody might look where it is.
func hourly(sim: CitySim) -> void:
	var r: RandomNumberGenerator = sim.rng.police; var now := sim.clock.seconds
	for i in range(thrown.size() - 1, -1, -1):
		var q: Dictionary = thrown[i]; var age: float = (now - q.t) / DAY; var odds := 0.0; var how := ""
		if q.inc >= sim.cases.incidents.size(): thrown.remove_at(i); continue
		var inc: Dictionary = sim.cases.incidents[q.inc]; var near: float = Vector2(q.pos.x - inc.pos.x, q.pos.z - inc.pos.z).length()
		if q.where == "dumpster":
			if int(sim.clock.hour()) == 7 and sim.clock.weekday() in [1, 4] and age > .2: thrown.remove_at(i); continue  # the truck comes Tuesday and Friday
			odds = .0012; how = "a man who collects cans"
			if inc.get("scene_done", false) and near < 130.0 and now - inc.reported < 2.5 * DAY and inc.reported >= 0.0: odds = .10 * (1.0 - near / 170.0); how = "officers going through the dumpsters"
		elif q.where == "street":
			var walk := CityMap.kind_at(q.pos.x, q.pos.z) if sim.map.building_at(q.pos) < 0 else "room"
			odds = {"walk": .11, "road": .09, "sand": .05}.get(walk, .035) * (.35 if sim.clock.hour() < 6.0 else 1.0); how = ["a woman walking her dog", "a man delivering milk", "the man who sweeps the sidewalk", "a mailman"][r.randi() % 4]
			if inc.get("scene_done", false) and near < 90.0 and inc.reported >= 0.0: odds = maxf(odds, .5); how = "officers walking the block"
		else:
			odds = .00008 if age > 1.0 else 0.0; how = ["a snapper fisherman", "a man diving for golf balls", "a dredging crew"][r.randi() % 3]
			if q.thing == "bag": odds *= 4.0  # cloth floats, and comes back
			if inc.get("scene_done", false) and near < 60.0 and now - inc.reported < 6.0 * DAY and inc.reported >= 0.0: odds = .008; how = "a police diver"
		if r.randf() < odds: _found(sim, q, how); thrown.remove_at(i)

func _found(sim: CitySim, q: Dictionary, how: String) -> void:
	turned_up += 1; if q.has("loose"): sim.goods.loose = sim.goods.loose.filter(func(o: Dictionary) -> bool: return o.id != q.loose)
	var wet: bool = q.where == "water"; var r: RandomNumberGenerator = sim.rng.police
	var name_: String = {"bag": "a bag of stained clothes", "knife": "a knife", "hammer": "a hammer", "pistol": "a pistol"}[q.thing]
	var src := "%s, turned in by %s" % [name_, how]
	# Water takes the prints and leaves the thing.
	if not wet and q.thing != "bag" and r.randf() < .55: sim.cases.add_evidence("print", .7, sim.clock.seconds, q.pos, q.inc, src, {"owner": -1}, 3.0 * DAY)
	if q.thing == "bag": sim.cases.add_evidence("record", (.75 if not wet else .35), sim.clock.seconds, q.pos, q.inc, src + ": a man's, large", {"who": -1}, 6.0 * DAY)
	elif q.thing == "pistol": sim.cases.guns.append(q.get("gun", 0)); sim.cases.add_evidence("record", .5, sim.clock.seconds, q.pos, q.inc, src + ", and the pawn slip that goes with it", {"who": -1}, 12.0 * DAY)
	else: sim.cases.add_evidence("tool", .5 if not wet else .3, sim.clock.seconds, q.pos, q.inc, src, {"owner": -1}, 4.0 * DAY)
	sim.media.report("thing", {"what": name_, "how": how, "wet": wet, "where": CityMap.area_at(q.pos), "pos": q.pos})
	sim.emit("FOUND_THING", q.pos, {"what": name_})
	if sim.years.passing: sim.years.write(sim, "In the paper: %s. %s. I know where I left it." % [src.capitalize().left(1) + src.substr(1), CityMap.area_at(q.pos)])
