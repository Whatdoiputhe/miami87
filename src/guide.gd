class_name Guide
extends RefCounted
## He has lived here since the winter: he knows the way to work, what is next, and how long he has. This is him knowing it.

var g: Game
var to := -1               ## the building he is walking to on purpose, or -1
var _t := 0.0; var _leg := ""; var _off := 0.0; var _told := {}; var _arrived := false
const DAYS := ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
const FEW := ["", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten"]

static func corner(map: CityMap, p: Vector3) -> String: return map.street_name_at(p)
## When the next one starts: hours from now, and what that day is called; {} without a job.
static func shift(sim: CitySim) -> Dictionary:
	var p := sim.player; if p.fired: return {}
	var h := sim.clock.hour(); var wd := sim.clock.weekday(); var today := sim.clock.day_index()
	if h < 3.0 and posmod(wd - 1, 7) not in [0, 3] and p.worked_today < today - 1 and today > 0: return {"in": 0.0, "day": "now", "late": true}
	for d in 9:
		var on: bool = (wd + d) % 7 not in [0, 3]; if not on or d == 0 and p.worked_today == today: continue
		return {"in": maxf(0.0, d * 24.0 + 22.0 - h), "day": "tonight" if d == 0 else "tomorrow night" if d == 1 else "%s night" % DAYS[(wd + d) % 7], "late": d == 0 and h > 22.0}
	return {}

## The walk, as somebody would say it: [{dir, on, len, at}]
static func legs(map: CityMap, from: Vector3, b: Dictionary) -> Array:
	from = CityMap.ground(from); var bi := map.building_at(from); if bi >= 0: from = map.buildings[bi].outside
	var goal: Vector3 = b.outside; var path := map.route(from, goal); var o := []; var last := from
	for q: Vector3 in path:
		q.y = 0.0; var v := q - last; if v.length() < 3.0: continue
		var ew := absf(v.x) > absf(v.z); var dir := ("east" if v.x > 0 else "west") if ew else ("south" if v.z > 0 else "north"); var mid := (last + q) * .5
		if not o.is_empty() and o[-1].dir == dir: o[-1].len += v.length(); o[-1].to = q
		elif v.length() < 14.0 and not o.is_empty() and q != path[-1]: o[-1].to = q  # across the street, round a hydrant
		else: o.append({"dir": dir, "on": _named(mid, ew), "len": v.length(), "at": last, "to": q})
		last = q
	var i := 1
	while i < o.size():
		if o[i].dir == o[i - 1].dir: o[i - 1].len += o[i].len; o[i - 1].to = o[i].to; o.remove_at(i)
		else: i += 1
	return o

static func _named(p: Vector3, ew: bool) -> String:
	var best := ""; var d := 15.0
	if ew:
		for s: Dictionary in CityMap.STREETS: if p.x > s.x0 - 12.0 and p.x < s.x1 + 12.0 and absf(s.z - p.z) < d: d = absf(s.z - p.z); best = s.name
	else:
		for a: Dictionary in CityMap.AVENUES: if p.z > a.z0 - 12.0 and p.z < a.z1 + 12.0 and absf(a.x - p.x) < d: d = absf(a.x - p.x); best = a.name
	return best
static func _far(m: float) -> String:
	if m < 45.0: return "a few steps"
	var n := maxi(1, roundi(m / 108.0)); return "half a block" if m < 75.0 else "%s block%s" % [FEW[mini(n, 10)], "" if n == 1 else "s"]
static func _turn(a: String, b: String) -> String:
	var r := ["north", "east", "south", "west"]; return ["straight on", "right", "back the way I came", "left"][posmod(r.find(b) - r.find(a), 4)]
## Nobody mentions crossing over, or the few steps round a corner.
static func plain(l: Array) -> Array:
	var o := []
	for q: Dictionary in l:
		if q.len < 40.0 and l.size() > 1: continue
		if not o.is_empty() and o[-1].dir == q.dir: o[-1].len += q.len; o[-1].to = q.to
		else: o.append(q.duplicate())
	return o if not o.is_empty() else [l[0]]
static func say_way(l: Array) -> String:
	if l.is_empty(): return "right here"
	var s := ""; l = plain(l)
	for i in l.size():
		var q: Dictionary = l[i]
		var on: String = " on %s" % q.on if q.on != "" else ""
		s += "%s %s%s" % [_far(q.len), q.dir, on] if i == 0 else ", then %s%s, %s" % [_turn(l[i - 1].dir, q.dir), on, _far(q.len)]
	return s

func work() -> Dictionary: return Work.place(g.sim)
func when_text() -> String:
	var s := shift(g.sim); if s.is_empty(): return "No job."
	if s.late: return "I should be there now."
	var h: float = s.in; return "Next shift: %s at ten%s." % [s.day, ", in %s" % ("%d minutes" % (int(h * 60.0) / 5 * 5) if h < 1.0 else "%d hour%s" % [int(h), "" if int(h) == 1 else "s"]) if h < 14.0 else ""]
## The one thing he ought to be doing, in his own words.
func next() -> String:
	var sim := g.sim; var p := sim.player; var s := shift(sim)
	if p.evicted: return "Find somewhere to sleep."
	if p.pain() > .35: return "Stop the bleeding. Bandages, or the clinic."
	if not s.is_empty() and s.in < 2.0: return "Go to work. %s, %s." % [work().name, corner(sim.map, work().door)]
	if p.blood > .12: return "Wash. The sink at home, or the laundromat."
	if not g.visit.is_empty() and g.visit.kind == "detective": return "A man wants to talk to me. He'll come by the room."
	if p.rent_due_day <= sim.clock.day_index(): return "Pay the rent. The envelope is on the table in my room."
	if p.fired: return "Find work. The labor hall on Alton hires before eleven, and some markets put a card in the window."
	if p.hunger > .7: return "Eat something. The icebox, a diner, any market."
	if p.fatigue > .75: return "Go home and sleep."
	return "Nothing until %s at ten. The rest of the time is mine." % s.day if not s.is_empty() else "Nothing."

func page() -> Array:
	var sim := g.sim; var p := sim.player; var here := p.pos; var home: Dictionary = sim.map.buildings[p.home]; var o := [["What next", next()]]
	if not p.fired:
		var b := work(); var inside: bool = sim.map.building_at(here) == b.id
		o.append(["Work", "%s, %s. Ten at night to six. Sundays and Wednesdays off. The boss is %s. %s%s\n%s" % [b.name, corner(sim.map, b.door), Work.boss(b), when_text(), " Missed %d. Four and I'm out." % p.missed if p.missed > 0 else "", "I'm here." if inside else "From here: %s." % say_way(legs(sim.map, here, b))]])
	else: o.append(["Work", "No job. The labor hall on Alton hires before eleven. Some of the markets put a card in the window."])
	var at_home := sim.map.building_at(here) >= 0 and sim.map.building_at(CityMap.ground(here)) == sim.map.building_at(home.outside) or CityMap.ground(here).distance_to(home.outside) < 12.0
	o.append(["Home", "%s, %s, number %d.%s" % [home.name, corner(sim.map, home.door), CityMap.number(home, p.unit), "" if at_home else " From here: %s." % say_way(legs(sim.map, here, home))]])
	return o

## On the watch: the time, and how long that leaves.
func glance() -> String:
	var s := shift(g.sim); var t := "%s\n%s" % [g.sim.clock.time_text(), g.sim.clock.date_text()]
	if not s.is_empty() and s.in < 10.0 and not g.sim.player.on_shift: t += "\n" + ("Work, now." if s.late else "Work in %s." % ("%d minutes" % int(s.in * 60.0) if s.in < 1.0 else "%d hours" % int(s.in)))
	if to >= 0: t += "\n%s: %s." % [g.sim.map.buildings[to].name, say_way(legs(g.sim.map, g.sim.player.pos, g.sim.map.buildings[to]))]
	return t

func set_out(b: int) -> void: to = b; _leg = ""; _off = 0.0; _arrived = false; _t = 0.0

func step(dt: float) -> void:
	_t -= dt; if _t > 0.0: return
	_t = .7; var sim := g.sim; var p := sim.player; var day := sim.clock.day_index()
	if g.hud.busy() or not g.player.control or sim.police.pursuing: return
	var s := shift(sim)
	if not s.is_empty() and s.in < 1.25 and _told.get("d", -1) != day and sim.map.building_at(p.pos) != p.job_b and not s.late:
		_told["d"] = day; var b := work(); var first: bool = p.shifts == 0
		g.hud.say("", ("First night. " if first else "") + "%s. Work at ten. %s, on %s." % [sim.clock.time_text(), b.name, corner(sim.map, b.door)], 6.0)
		if p.shifts < 3: set_out(b.id); g.hint("way", "%s shows the time and the way. %s is the map: work and home are circled. %s says what comes next." % [Settings.key_name("watch"), Settings.key_name("map"), Settings.key_name("notebook")], 9.0)
	if to < 0: return
	var at := CityMap.ground(p.pos); var b := sim.map.buildings[to]; var bi := sim.map.building_at(p.pos)
	if bi == to: 
		if to == p.job_b and p.shifts == 0 and not g.hints.has("clock_in"): g.hints["clock_in"] = true; g.hud.say("", "This is it. The counter's where the shift starts. Walk up to it.", 5.0)
		to = -1; return
	if bi >= 0 or CityMap.aloft(p.pos): return
	if at.distance_to(b.outside) < 14.0:
		if not _arrived: _arrived = true; g.hud.say("", "%s. That's the door." % b.name, 3.5)
		return
	var l := legs(sim.map, at, b); if l.is_empty(): return
	var cur: Dictionary = l[0]; if cur.len < 11.0 and l.size() > 1: cur = l[1]
	var key := "%s %s" % [cur.dir, cur.on]
	if key != _leg:
		var on: String = " on %s" % cur.on if cur.on != "" else ""; var f := g.player.forward(); var face := ("east" if f.x > 0 else "west") if absf(f.x) > absf(f.z) else ("south" if f.z > 0 else "north"); var turn := _turn(face, cur.dir)
		g.hud.say("", {"straight on": "Straight ahead%s. %s." % [on, _far(cur.len).capitalize()], "back the way I came": "Behind me%s. %s." % [on, _far(cur.len).capitalize()]}.get(turn, "%s here%s. %s." % [turn.capitalize(), on, _far(cur.len).capitalize()]), 3.5); _leg = key
