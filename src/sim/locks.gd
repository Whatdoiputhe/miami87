class_name Locks
extends RefCounted
## Every home has a door, and somebody decided whether to lock it. In 1987 plenty of people don't, until they do.

var forced := {}    ## door -> game time it was broken; the landlord takes a week
var asked := {}     ## door -> [times knocked lately, last time]
var welcome := {}   ## unit -> game time until which the player is a guest there
var keys := []      ## doors he has a key to

static func key(b: int, unit: int) -> String: return "%d/%d" % [b, unit]

func household(sim: CitySim, b: int, unit: int) -> Array[Npc]:
	var o: Array[Npc] = []
	for n in sim.people: if n.home == b and n.unit == unit and n.alive and not n.gone: o.append(n)
	return o

## The habit of a household: how careful its most careful member is, and how scared they are now.
func locked(sim: CitySim, b: int, unit: int) -> bool:
	var bd: Dictionary = sim.map.buildings[b]; var h := sim.clock.hour(); var night := h > 21.5 or h < 6.0; var k := key(b, unit)
	if sim.clock.seconds - forced.get(k, -1e9) < 7.0 * 86400.0: return false
	if bd.kind != "apts": return not sim.is_open(bd)
	if unit < 0:  # the street door of a building
		match bd.style:
			"landing": return false
			"tower": return night or h < 7.5
			"walkup", "rooming": return night and sim.fear_at(bd.door) > .22 + .3 * _roll(sim, k, 0)
		return false
	var folk := household(sim, b, unit); if folk.is_empty(): return true
	var care := 0.0; var home := false; var up := false; var far := 0.0
	for n in folk: care = maxf(care, n.suspicion); far = maxf(far, n.fear); if n.place == b: home = true; if n.act != "sleep": up = true
	var p: float = .16 + .42 * care + .95 * far + (.24 if night else 0.0) + (.22 if not home else 0.0) - (.20 if up and not night else 0.0) + (.12 if bd.style in ["landing", "spanish"] else 0.0) + .40 * sim.media.ways.home - .18 * far * sim.media.ways.street * (1.0 - sim.media.ways.home)
	return _roll(sim, k, sim.clock.day_index()) < p

## A steel bar from the hardware store, once everybody has read about the bedrooms.
func barred(sim: CitySim, b: int, unit: int) -> bool: return unit >= 0 and sim.media.ways.home > .15 and _roll(sim, key(b, unit), 7) < .75 * sim.media.ways.home

func _roll(sim: CitySim, k: String, day: int) -> float: return float(hash("%s/%d/%d" % [k, day, sim.seed_value]) % 1000) / 1000.0

## May the player simply walk in?
func lets_in(sim: CitySim, b: int, unit: int) -> bool:
	var p := sim.player; var k := key(b, unit)
	if b == p.home and (unit < 0 or unit == p.unit): return not p.evicted
	if k in keys or sim.clock.seconds < welcome.get(k, -1.0): return true
	return not locked(sim, b, unit)

## Is the player somewhere people live and would not expect him?
func trespass(sim: CitySim, n: Npc) -> bool:
	if n.unit < 0 or n.place != n.home or n.home == sim.player.home and n.unit == sim.player.unit: return false
	var bd: Dictionary = sim.map.buildings[n.home]; if sim.map.building_at(sim.player.pos) != n.home: return false
	return sim.map.unit_at(bd, sim.player.pos) == n.unit and sim.clock.seconds >= welcome.get(key(n.home, n.unit), -1.0)

## Knocking. Who comes, and how: {"how": open, chain, through, silence, empty, "who": Npc or null}.
func knock(sim: CitySim, b: int, unit: int) -> Dictionary:
	var k := key(b, unit); var a: Array = asked.get(k, [0, -1e9]); var now := sim.clock.seconds; var h := sim.clock.hour(); var late := h > 21.5 or h < 7.5
	a = [a[0] + 1 if now - a[1] < 14400.0 else 1, now]; asked[k] = a
	var best: Npc = null
	for n in household(sim, b, unit):
		if n.place != b or n.down() or n.alarm != "" or n.hidden: continue
		if n.act == "sleep":
			if sim.rng.people.randf() > .55 + .15 * a[0]: continue
			sim.wake(n)
		if best == null or n.bold > best.bold: best = n
	if best == null: return {"how": "empty", "who": null}
	var p := sim.player; var r: float = sim.rng.people.randf(); var worry: float = best.fear * 1.15 + (.58 if h < 6.0 or h > 23.3 else .30 if late else 0.0) + .25 * (best.suspicion - .5) + .12 * (a[0] - 1) - .9 * best.trust - (.25 if best.knows_player else 0.0) - .2 * best.social + (.9 if p.blood > .2 or p.shows("knife") or p.shows("hammer") or p.shows("pistol") else 0.0)
	var how := "open" if r > worry else "chain" if r > worry * .62 else "through" if r > worry * .3 else "silence"
	if late and how != "open" and a[0] > 1 and sim.rng.people.randf() < .25 + best.fear * .8:
		sim.remember(best, "prowler", p.pos, Senses.observe(sim.rng.witness, p.attrs(), .3 if how == "chain" else .1, .4, false, .4), .4, .4, -1); best.call_kind = "suspicious"; best.call_pos = p.pos; best.alarm = "call"; best.alarm_t = 0.0; how = "through"
	return {"how": how, "who": best}

## Whether somebody lets him over the sill. A telephone is easier to ask for than a chair.
func let_in(sim: CitySim, n: Npc, phone: bool) -> bool:
	var p := sim.player; if p.blood > .12 or p.weapon_out: return false
	var h := sim.clock.hour(); var late := h > 21.5 or h < 7.5
	return sim.rng.people.randf() < (.34 if phone else .10) + 1.0 * n.trust + (.14 if n.knows_player else 0.0) + .25 * (n.social - .5) - 1.1 * n.fear - (.30 if late else 0.0) - .4 * sim.media.ways.home

## A shoulder or a claw hammer against a wooden door. Returns true once it gives.
func force(sim: CitySim, b: int, unit: int, tool: bool) -> bool:
	var p := sim.player; var bd: Dictionary = sim.map.buildings[b]; var strong := .45 if tool else .22
	p.stamina = maxf(0.0, p.stamina - .16); p.stress = minf(1.0, p.stress + .04)
	for n in household(sim, b, unit): if n.act == "sleep" and n.place == b and sim.rng.witness.randf() < .55: sim.wake(n)
	sim.disturb("break_in", p.pos, 84.0 if tool else 88.0, -1, true, -1)
	if barred(sim, b, unit): strong *= .35
	if sim.rng.world.randf() > strong * lerpf(.5, 1.0, p.stamina) * (.5 if bd.kind != "apts" or unit < 0 else 1.0): return false
	forced[key(b, unit)] = sim.clock.seconds
	if tool or not p.gloves: sim.trace("tool" if tool else "print", p.pos, -1, .6 if tool else .35, {"owner": -1, "what": "fresh tool marks on a door frame"} if tool else {"owner": -1})
	return true
