class_name Theft
extends RefCounted
## Taking what is somebody else's: a pocket, a shelf, a drawer, the dead. Nobody knows until they look for the thing,
## and nothing leads anywhere until it is sold with a name on the slip.

const DAY := 86400.0
## What a drawer in that kind of household is likely to have in it. [thing, chance]
const DRAWERS := {
	"dresser": [["watch", .10], ["gold watch", .03], ["ring", .06], ["necklace", .07], ["earrings", .12], ["wallet", .05]],
	"nightstand": [["watch", .12], ["ring", .05], ["aspirin", .22], ["book", .15], ["cigarettes", .15], ["flashlight", .10]],
	"vanity": [["ring", .16], ["necklace", .22], ["earrings", .30], ["watch", .08]],
	"wardrobe": [["camera", .10], ["umbrella", .15], ["purse", .06], ["cassette player", .05]],
	"china": [["silverware", .42], ["liquor", .15]],
	"kitchenette": [["silverware", .05], ["knife", .30], ["candy bar", .10], ["bleach", .12]],
	"toolbox": [["hammer", .35], ["drill", .28], ["flashlight", .25], ["gloves", .20]],
	"barcart": [["liquor", .85]], "bookcase": [["book", .50], ["camera", .08], ["record", .10]], "phone_table": [["wallet", .07], ["purse", .05], ["cigarettes", .10]],
	"crates": [["cassette player", .08], ["radio", .06], ["record", .15]], "boxes": [["camera", .04], ["record", .08], ["magazine", .15]], "sewing": [["earrings", .05]],
}
const CASH := {"dresser": .5, "nightstand": .4, "kitchenette": .22, "phone_table": .25, "vanity": .25, "bookcase": .12, "wardrobe": .15}
## Things that stand in plain sight and can be carried off whole.
const WHOLE := {"tv": "television", "stereo": "stereo", "radio": "radio", "typewriter": "typewriter"}
const SAY := {"dresser": "Go through the drawers", "nightstand": "Go through the nightstand", "vanity": "Go through the jewelry", "wardrobe": "Go through the wardrobe", "china": "Go through the china cabinet", "kitchenette": "Go through the kitchen", "toolbox": "Look in the toolbox",
	"barcart": "Look over the bottles", "bookcase": "Look behind the books", "phone_table": "Look in the little drawer", "crates": "Look in the crates", "boxes": "Look in the boxes", "sewing": "Look in the sewing box"}
const RICH := {"rich": 2.1, "old": 1.25, "family": 1.1, "artist": .9, "young": .8, "night": .9, "worker": .7, "poor": .35}
## What can go up a sleeve in each kind of shop, and from which piece of furniture.
const SHELF := {
	"mart": {"gondola": ["candy bar", "chips", "aspirin", "bandage"], "cooler": ["soda", "beer"], "rack": ["magazine", "candy bar", "cigarettes"]}, "gas": {"gondola": ["candy bar", "chips"], "cooler": ["soda", "beer"], "rack": ["magazine", "cigarettes"]},
	"pharmacy": {"gondola": ["aspirin", "bandage", "magazine"], "shelf": ["aspirin", "bleach"]}, "hardware": {"gondola": ["flashlight", "gloves", "rags"], "shelf": ["hammer", "knife", "drill"]},
	"books": {"gondola": ["book", "magazine"], "shelf": ["book"]}, "records": {"bins": ["record"], "shelf": ["cassette player"]}, "electronics": {"cabinet": ["camera", "cassette player"], "shelf": ["radio", "cassette player", "video recorder"]},
	"pawn": {"cabinet": ["ring", "watch", "necklace", "camera"], "shelf": ["radio", "cassette player"]}, "thrift": {"shelf": ["umbrella", "book", "radio"]}, "bar": {"bottles": ["liquor"]}, "club": {"bottles": ["liquor"]},
}
const PAWN := .24; const FENCE := .13

var searched := {}        ## place and drawer -> when
var emptied := {}         ## person id -> when their pockets were gone through
var reports: Array = []   ## {id, kind, pos, b, unit, who, t, noticed, called, things, cash, prints, broke, solved}
var unpaid: Array = []    ## [{k, b, price}] on him, and still belonging to the shop
var barred := {}          ## shop -> until when he need not come back
var slips: Array = []     ## [{k, who, b, unit, inc, t, shop}] what he signed for
var skill := .1
var booked := 0
var stats := {"picked": 0, "felt": 0, "drawers": 0, "shelves": 0, "sold": 0}

func _roll(sim: CitySim, k: String) -> RandomNumberGenerator: var r := RandomNumberGenerator.new(); r.seed = hash("%s/%d" % [k, sim.seed_value]); return r

## What somebody has on them. The same until they have been robbed of it.
func on(sim: CitySim, n: Npc) -> Dictionary:
	if emptied.has(n.id): return {"cash": 0.0, "things": [], "key": false}
	var r := _roll(sim, "on/%d/%d" % [n.id, int(sim.clock.day_index() / 4)]); var rich: float = RICH.get(n.taste, 1.0) if n.job != "homeless" else .08; if n.job == "tourist": rich = 1.8
	var o := {"cash": snappedf(maxf(.35, r.randfn(19.0, 13.0)) * rich, .05), "things": [], "key": n.home >= 0 and n.unit >= 0}
	if n.job != "homeless": o.things.append("purse" if n.sex == 1 and n.act not in ["sleep", "beach"] and r.randf() < .5 and n.act != "work" else "wallet")
	if r.randf() < .42 * minf(rich, 1.4): o.things.append("gold watch" if r.randf() < .10 * rich else "watch")
	if r.randf() < (.30 if n.sex == 1 else .16) * minf(rich, 1.5): o.things.append("ring")
	if n.sex == 1 and r.randf() < .22 * minf(rich, 1.6): o.things.append("necklace")
	if n.job == "tourist" and r.randf() < .5: o.things.append("camera")
	if r.randf() < .22: o.things.append("cigarettes")
	return o

## Can a hand get into that pocket without its owner knowing? The odds, 0 to 1.
func odds(sim: CitySim, n: Npc) -> float:
	var p := sim.player; if n.act == "sleep": return .96 if not n.has_meta("listening") else .5
	var to := p.pos - n.pos; var off := absf(angle_difference(n.heading, atan2(-to.x, -to.z)))  # 0 in front of them, PI behind
	var k := .30 + .26 * smoothstep(1.0, 2.6, off) + .30 * skill
	if n.has_meta("chat") or n.act in ["bar", "club"] or n.pose == "phone": k += .13
	if n.act in ["bar", "club"] and fposmod(sim.clock.hour() + 12.0, 24.0) > 12.0: k += .10
	var press := 0; for o in sim.people: if o != n and not o.far and not o.hidden and absf(o.pos.x - n.pos.x) < 3.0 and absf(o.pos.z - n.pos.z) < 3.0: press += 1
	k += .04 * mini(press, 4) - .20 * (n.suspicion - .5) - .30 * n.fear - (.10 if p.gloves else 0.0) - .15 * p.stress - .25 * p.drunk
	if p.speed > 2.2: k -= .3
	if p.weapon_out: k -= .5
	return clampf(k, .04, .93)

## Returns {ok, felt, cash, things, seen}.
func pick(sim: CitySim, n: Npc) -> Dictionary:
	var r: RandomNumberGenerator = sim.rng.people; var p := sim.player; var ok := r.randf() < odds(sim, n); var o := on(sim, n); var got := {"ok": ok, "felt": false, "cash": 0.0, "things": [], "seen": false}
	if ok:
		stats.picked += 1; skill = minf(1.0, skill + .05); got.cash = o.cash
		var one: Array = o.things.filter(func(k: String) -> bool: return k in ["wallet", "purse"]); if one.is_empty(): one = o.things.slice(0, 1)
		if n.act == "sleep": one = o.things
		got.things = one; _gain(sim, got, {"who": n.id, "b": -1, "unit": -1, "t": sim.clock.seconds, "inc": -1}); emptied[n.id] = sim.clock.seconds
		_report(sim, "pickpocket", n.pos, -1, -1, n.id, got.things, got.cash, 0.0)
	elif r.randf() < .78:
		got.felt = true; stats.felt += 1; skill = minf(1.0, skill + .02)
	for w in sim.people:  # and there are other people on this street
		if w == n or w.far or w.down() or w.alarm != "" or w.pos.distance_to(n.pos) > 14.0 or not sim.sees(w, p.pos) or r.randf() > .10 + .25 * w.suspicion - .05 * skill: continue
		got.seen = true; sim.remember(w, "thief", p.pos, Senses.observe(sim.rng.witness, p.attrs(), .6, .2, false, sim.light(p.pos)), .6, .2, -1); w.glance = 3.0
		if w.bold > .45 or n.id in w.friends: got.felt = true; got["warned"] = w.id
		break
	if got.felt: n.trust = maxf(0.0, n.trust - .5); n.set_meta("robbed_by", true)
	return got

func _gain(sim: CitySim, got: Dictionary, whose: Dictionary) -> void:
	sim.player.money = snappedf(sim.player.money + got.cash, .01)
	for k: String in got.things: sim.goods.give(sim.player, k, 1, whose)

## The dead do not mind, and the men who come afterwards count what is missing.
func search(sim: CitySim, n: Npc) -> Dictionary:
	var o := on(sim, n); emptied[n.id] = sim.clock.seconds
	_gain(sim, o, {"who": n.id, "b": -1, "unit": -1, "t": sim.clock.seconds, "inc": n.incident})
	if o.key and not Locks.key(n.home, n.unit) in sim.locks.keys: sim.locks.keys.append(Locks.key(n.home, n.unit))
	else: o.key = false
	if n.incident >= 0: sim.cases.incidents[n.incident]["robbed"] = o.things.duplicate()
	if not sim.player.gloves: sim.trace("print", n.pos, n.incident, .22, {"owner": -1})
	return o

func drawer_key(b: int, i: int) -> String: return "%d:%d" % [b, i]
func can_search(sim: CitySim, b: Dictionary, i: int) -> bool:
	var k: String = b.plan.items[i].k; if not SAY.has(k) and not WHOLE.has(k): return false
	return sim.clock.seconds - searched.get(drawer_key(b.id, i), -1e12) > (30.0 if not WHOLE.has(k) else 60.0) * DAY

## One piece of furniture in somebody's home. The same piece holds the same things however often the game is loaded.
func drawer(sim: CitySim, b: Dictionary, unit: int, i: int) -> Dictionary:
	var item: Dictionary = b.plan.items[i]; var key := drawer_key(b.id, i); var r := _roll(sim, "%s/%d" % [key, int(searched.get(key, 0.0) / DAY)]); var u: Dictionary = b.plan.units[unit]
	var rich: float = RICH.get(u.get("taste", ""), .8); var got := {"cash": 0.0, "things": []}; searched[key] = sim.clock.seconds; stats.drawers += 1
	if WHOLE.has(item.k): got.things = [WHOLE[item.k]]
	else:
		for q: Array in DRAWERS[item.k]: if r.randf() < q[1] * .72 * minf(2.0, rich) and got.things.size() < 2: got.things.append(q[0])
		if r.randf() < CASH.get(item.k, 0.0): got.cash = snappedf(r.randf_range(2.0, 38.0) * rich, .05)
	_gain(sim, got, {"who": -1, "b": b.id, "unit": unit, "t": sim.clock.seconds, "inc": -1})
	if not got.things.is_empty() or got.cash > 0.0: _report(sim, "burglary", CityMap.local(b, item.u, item.v), b.id, unit, -1, got.things, got.cash, 0.0 if sim.player.gloves else .45)
	elif not sim.player.gloves: _smudge(sim, b.id, unit)
	return got

## One home, one night, one report, however many drawers.
func _report(sim: CitySim, kind: String, pos: Vector3, b: int, unit: int, who: int, things: Array, cash: float, prints: float) -> void:
	for q: Dictionary in reports: if kind == "burglary" and q.b == b and q.unit == unit and not q.called and sim.clock.seconds - q.t < DAY: q.things.append_array(things); q.cash += cash; q.prints = maxf(q.prints, prints); return
	reports.append({"id": reports.size(), "kind": kind, "pos": pos, "b": b, "unit": unit, "who": who, "t": sim.clock.seconds, "noticed": -1.0, "called": false, "things": things.duplicate(), "cash": cash, "prints": prints, "solved": false})
	if reports.size() > 160: for q: Dictionary in reports: if q.solved or sim.clock.seconds - q.t > 200.0 * DAY: reports.erase(q); break
func _smudge(sim: CitySim, b: int, unit: int) -> void:
	for q: Dictionary in reports: if q.b == b and q.unit == unit and not q.called: q.prints = maxf(q.prints, .45)

## Off the shelf and into the shirt. Whoever is looking has seen it.
func lift(sim: CitySim, b: Dictionary, k: String) -> Dictionary:
	var p := sim.player; stats.shelves += 1; var r: RandomNumberGenerator = sim.rng.people; var by: Npc = null
	for n in sim.people:
		if n.place != b.id or n.hidden or n.down() or not sim.sees(n, p.pos): continue
		var look := (.62 if n.act == "work" else .16) * (.7 + .6 * n.suspicion) * (1.0 - .5 * skill) * (.55 if n.has_meta("chat") else 1.0) * (1.4 if Goods.of(k).kg > .7 else 1.0) * (.6 if p.sneaking else 1.0)
		if r.randf() < look and (by == null or n.act == "work"): by = n
	var price: float = sim.price(k) if PlayerState.PRICES.has(k) else snappedf(Goods.worth(k) * sim.dear(), .05)
	unpaid.append({"k": k, "b": b.id, "price": maxf(.3, price), "seen": by.id if by else -1}); p.items[k] = p.items.get(k, 0) + 1
	if by == null: skill = minf(1.0, skill + .02)
	return {"seen": by.id if by else -1, "clerk": by != null and by.act == "work", "price": price}
func owed(b: int) -> float:
	var s := 0.0
	for q: Dictionary in unpaid: if q.b == b: s += q.price
	return snappedf(s, .01)
func settle(b: int) -> void: unpaid = unpaid.filter(func(q: Dictionary) -> bool: return q.b != b)
func put_back(sim: CitySim, b: int) -> void:
	for q: Dictionary in unpaid: if q.b == b: sim.goods.take(sim.player, q.k)
	settle(b)
## Out of the door with it. {seen, things}; seen means somebody is already dialling.
func walked_out(sim: CitySim, b: Dictionary) -> Dictionary:
	var mine: Array = unpaid.filter(func(q: Dictionary) -> bool: return q.b == b.id); if mine.is_empty(): return {}
	var saw: Npc = null
	for q: Dictionary in mine:
		sim.goods.hot.append({"k": q.k, "who": -1, "b": b.id, "unit": -1, "t": sim.clock.seconds, "inc": -1})
		if q.seen >= 0 and sim.people[q.seen].place == b.id and not sim.people[q.seen].down() and (saw == null or sim.people[q.seen].act == "work"): saw = sim.people[q.seen]
	settle(b.id); var o := {"seen": -1, "things": mine.map(func(q: Dictionary) -> String: return q.k)}
	if saw == null: return o
	o.seen = saw.id; barred[b.id] = sim.clock.seconds + 21.0 * DAY; var worth := 0.0; for q: Dictionary in mine: worth += q.price
	sim.remember(saw, "thief", b.door, Senses.observe(sim.rng.witness, sim.player.attrs(), .8, .3, false, .9), .8, .3, -1); saw.trust = 0.0
	if worth > 6.0 or saw.civic > .55: sim._start_call(saw, "theft", b.door)
	return o

func price(sim: CitySim, k: String, rate: float) -> float: return maxf(.5, snappedf(Goods.worth(k) * rate * sim.dear(), .5))
## A counter with a cage, a carbon slip, and a man who does not ask. rate is PAWN with a name on paper, FENCE without.
func sell(sim: CitySim, k: String, shop: int, paper: bool) -> float:
	var p := sim.player; var got := price(sim, k, PAWN if paper else FENCE); var h := sim.goods.whose(k); sim.goods.take(p, k); sim.goods.drop_hot(k); p.money = snappedf(p.money + got, .01); stats.sold += 1
	if paper:
		p.records.append({"what": "pawned " + Goods.a(k), "cost": got, "time": sim.clock.seconds, "by": "slip"})
		if not h.is_empty(): slips.append({"k": k, "who": h.who, "b": h.b, "unit": h.unit, "inc": h.inc, "t": sim.clock.seconds, "shop": shop, "done": false})
	return got

## Once an hour: somebody reaches for a wallet, somebody comes home, and a clerk with a pencil goes down the list of slips.
func hourly(sim: CitySim) -> void:
	var r: RandomNumberGenerator = sim.rng.police; var now := sim.clock.seconds
	for id: int in emptied.keys(): if now - emptied[id] > 9.0 * DAY and sim.people[id].alive: emptied.erase(id)
	for q: Dictionary in reports:
		if q.called or now - q.t > 40.0 * DAY: continue
		if q.noticed < 0.0:
			if q.who >= 0:
				var n := sim.people[q.who]
				if not n.alive or n.gone: q.called = true; continue
				if n.act != "sleep" and r.randf() < .55: q.noticed = now
			else:
				var big: bool = q.things.any(func(k: String) -> bool: return Goods.two(k)) or sim.locks.forced.has(Locks.key(q.b, q.unit)) and sim.locks.forced[Locks.key(q.b, q.unit)] > q.t - 7200.0
				for n in sim.locks.household(sim, q.b, q.unit): if n.place == q.b and n.act != "sleep" and not n.hidden and not n.down() and r.randf() < (1.0 if big else .07 + .05 * mini(q.things.size(), 6)): q.noticed = now; q["found"] = n.id; break
			continue
		q.called = true; var n := sim.people[q.get("found", maxi(q.who, 0))]; n.fear = minf(1.0, n.fear + (.35 if q.kind == "burglary" else .12)); n.suspicion = minf(1.0, n.suspicion + .15)
		if r.randf() > .45 + .5 * n.civic: continue  # what would they do about it, anyway
		if not sim.years.passing and now - q.t < DAY: sim.police.call_in(sim, "burglary" if q.kind == "burglary" else "theft", q.pos if q.kind == "burglary" else n.pos, -1, {}, n.name, false, n.id)
		q["filed"] = true; sim.emit("THEFT_NOTICED", q.pos, {"who": n.id, "kind": q.kind})
	if int(sim.clock.hour()) != 11 or sim.clock.is_weekend(): return
	for s: Dictionary in slips:  # the pawn detail comes round on weekday mornings and copies out the book
		if s.done or now - s.t < .6 * DAY: continue
		var odds_ := .0; var inc := -1; var marked: bool = Goods.of(s.k).get("marked", false)
		if s.who >= 0 and not sim.people[s.who].alive:
			var n := sim.people[s.who]; inc = n.incident if n.incident >= 0 else s.inc; if inc < 0 or sim.cases.incidents[inc].reported < 0.0: continue
			odds_ = .22 if marked else .05
		else: for q: Dictionary in reports: if q.get("filed", false) and not q.solved and (q.who == s.who and s.who >= 0 or q.b == s.b and q.unit == s.unit and s.b >= 0) and s.k in q.things: odds_ = .055 if marked else .008; break
		if now - s.t > 45.0 * DAY: s.done = true; continue
		if r.randf() > odds_: continue
		s.done = true
		if inc >= 0:
			var n := sim.people[s.who]; sim.cases.add_evidence("record", .97, now, sim.cases.incidents[inc].pos, inc, "%s that belonged to %s, and a pawn slip with a name on it" % [Goods.a(s.k), n.name], {"who": -1}, 3600.0)
		else:
			for q: Dictionary in reports: if q.b == s.b and q.unit == s.unit and q.who == s.who: q.solved = true
			sim.emit("THEFT", sim.home_pos(-1), {"what": s.k, "kind": "burglary" if s.b >= 0 else "theft"})
	if sim.cases.printed.has("-1"): for q: Dictionary in reports: if q.get("filed", false) and not q.solved and q.prints > 0.0 and q.kind == "burglary" and r.randf() < .10 * q.prints: q.solved = true; sim.emit("THEFT", sim.home_pos(-1), {"what": "", "kind": "burglary"}); break
