class_name Homes
## Floor plans for the ways people lived: walk-ups, courts, motels, bungalows, block houses, shotguns, rooming houses,
## galleries, row housing and towers. Rooms are furnished for a kind of household, then checked: every spot can be reached.

## w, d: the house itself. set: how far it stands back. lot: frontage it takes. f: floors.
const STYLE := {
	"walkup": {"w": 23.0, "d": 27.0, "set": 2.6, "lot": 24.0, "f": 3}, "court": {"w": 23.0, "d": 26.0, "set": 2.0, "lot": 24.0, "f": 2},
	"gallery": {"w": 23.0, "d": 10.0, "set": 5.0, "lot": 24.0, "f": 3}, "motel": {"w": 34.0, "d": 8.4, "set": 11.5, "lot": 37.0, "f": 2},
	"rooming": {"w": 12.4, "d": 17.0, "set": 3.4, "lot": 15.0, "f": 2}, "bungalow": {"w": 9.6, "d": 12.6, "set": 6.6, "lot": 14.4, "f": 1},
	"spanish": {"w": 12.8, "d": 13.6, "set": 7.4, "lot": 18.0, "f": 1}, "block": {"w": 12.6, "d": 9.6, "set": 7.0, "lot": 17.0, "f": 1},
	"shotgun": {"w": 6.0, "d": 14.4, "set": 3.6, "lot": 8.6, "f": 1}, "duplex": {"w": 12.0, "d": 9.8, "set": 4.6, "lot": 15.0, "f": 1},
	"rows": {"w": 30.0, "d": 8.6, "set": 5.4, "lot": 32.0, "f": 2}, "tower": {"w": 25.0, "d": 22.0, "set": 9.0, "lot": 34.0, "f": 14},
	"landing": {"w": 18.4, "d": 17.0, "set": 0.0, "lot": 18.4, "f": 1}}  # a floor of a tower, up in the elevator
## Which households a street of this kind draws.
const TASTE := {"walkup": ["old", "old", "worker", "young", "night", "family"], "court": ["old", "old", "family", "artist", "worker"], "gallery": ["worker", "young", "old", "night", "family"],
	"motel": ["poor", "night", "worker", "poor"], "rooming": ["poor", "worker", "poor", "old"], "bungalow": ["family", "old", "family", "artist"], "spanish": ["rich", "rich", "family"], "block": ["family", "worker", "family", "old"],
	"shotgun": ["poor", "family", "old", "worker"], "duplex": ["worker", "family", "old", "poor"], "rows": ["family", "worker", "family", "old", "poor"], "tower": ["rich", "old"], "landing": ["rich", "old", "artist", "rich", "family", "old"]}

const BATH := 1.75

## A unit is drawn as if its door were on the near wall: x runs along that wall, y runs inward.
class Unit:
	var p: Dictionary; var o: Vector2; var x: Vector2; var y: Vector2; var s: int; var w: float; var d: float
	var n: int; var r: RandomNumberGenerator; var taste := ""; var keep: Array = []; var put: Array = []; var rooms: Array = []; var walls: Array = []; var flip := false; var his := false
	func at(a: float, b: float) -> Vector2: return o + x * (w - a if flip else a) + y * b
	func rot(q: float) -> float: return fposmod((-q if flip else q) + s, 4.0)

## What climbs: a straight flight against one wall of the hall, or out in front of a gallery. The next floor is the same
## building again: same hall, same stair, so flights stand one over the other. rise is measured floor to floor.
const CLIMB := ["walkup", "court", "gallery", "motel", "rooming", "rows"]
const RUN := 3.9          ## length of a flight on the ground
const TREAD := .88        ## width of one
const LANDING := 1.1
const DECK := 1.5         ## width of an outside walkway
static func base_of(level: int) -> float: return 0.0 if level <= 0 else 3.4 + (level - 1) * 3.1

## level: 0 on the ground. of: the plan of the ground floor, when this one stands on it. top: nothing above.
static func make(p: Dictionary, style: String, w: float, d: float, seed_: int, level := 0, of := {}, top := true) -> void:
	var r := RandomNumberGenerator.new(); r.seed = hash("%s/%d" % [style, seed_])
	p.level = level; p.top = top; p.front = 0.0; p.decks = []; p.of = of
	p.units = []; p.rooms = []; p.windows = []; p.floor = "wood"; p.glass = false; p.lit = "hall"; p.depth = d; p.open = []; p.halls = []; p.width = w
	var t: Array = TASTE[style].duplicate()
	for i in range(t.size() - 1, 0, -1): var j := r.randi_range(0, i); var q: String = t[i]; t[i] = t[j]; t[j] = q
	var his := seed_ == 38 and style == "walkup" and level == 0  # the rooms at the Seabreeze: a night clerk owns very little
	p.his = his
	var taste := func() -> String: return "poor" if his and p.units.size() == 2 else t[p.units.size() % t.size()]
	match style:
		"walkup": _walkup(p, w, d, r, taste)
		"court": _court(p, w, d, r, taste)
		"gallery": _row(p, w, d, r, taste, 4, false)
		"motel": _row(p, w, d, r, taste, 7, true)
		"rows": _row(p, w, d, r, taste, 5, false)
		"duplex": _row(p, w, d, r, taste, 2, false)
		"rooming": _rooming(p, w, d, r, taste)
		"tower": _tower(p, w, d, r)
		"landing": _landing(p, w, d, r, taste)
		_:
			unit(p, 0, 0, w, d, 0, r, taste.call(), w * (.5 if style == "shotgun" else r.randf_range(.3, .7)), style)
			p.door = p.units[0].door.x
	p.erase("of")
	if style != "tower": _windows(p, w, p.depth, r)

## Outside walls of the footprint: [from, to, outward], with the court counted as outside.
static func edges(p: Dictionary, w: float, d: float) -> Array:
	var o := []
	var y: float = p.get("front", 0.0)  # an upper floor on a gallery stands back behind its walkway
	if p.get("open", []).is_empty(): o.append([Vector2(0, y), Vector2(w, y), Vector2(0, -1)])
	else:
		var c: Rect2 = p.open[0]
		o.append([Vector2(0, 0), Vector2(c.position.x, 0), Vector2(0, -1)]); o.append([Vector2(c.end.x, 0), Vector2(w, 0), Vector2(0, -1)])
		o.append([Vector2(c.position.x, 0), Vector2(c.position.x, c.end.y), Vector2(1, 0)]); o.append([Vector2(c.end.x, 0), Vector2(c.end.x, c.end.y), Vector2(-1, 0)]); o.append([Vector2(c.position.x, c.end.y), Vector2(c.end.x, c.end.y), Vector2(0, -1)])
	o.append([Vector2(0, y), Vector2(0, d), Vector2(-1, 0)]); o.append([Vector2(w, y), Vector2(w, d), Vector2(1, 0)]); o.append([Vector2(0, d), Vector2(w, d), Vector2(0, 1)])
	return o

const TALL := ["dresser", "vanity", "clothes", "easel", "fridge", "wardrobe", "bookcase", "china", "surfboard", "stairs", "mailboxes", "elevator", "floorlamp", "vending", "keys", "stove", "kitchenette"]

## Real openings: what can be seen in or out of depends on who has drawn the curtains.
static func _windows(p: Dictionary, w: float, d: float, r: RandomNumberGenerator) -> void:
	var tall: Array[Rect2] = []
	for i: Dictionary in p.items: if i.k in TALL: tall.append(Rect2(i.u - i.w * .5, i.v - i.d * .5, i.w, i.d).grow(.12))
	for e: Array in edges(p, w, d):
		var along: Vector2 = (e[1] - e[0]).normalized()
		for room: Dictionary in p.rooms:
			var c: Rect2 = room.r; var gap: float = absf((c.get_center() - e[0]).dot(e[2])) - absf((c.size * .5).dot(e[2].abs()))
			if gap > .4: continue
			var t0: float = minf((c.position - e[0]).dot(along), (c.end - e[0]).dot(along)); var t1: float = maxf((c.position - e[0]).dot(along), (c.end - e[0]).dot(along))
			if t1 < .2 or t0 > e[0].distance_to(e[1]) - .2: continue
			var bath: bool = room.k == "bath"; var half := .3 if bath else .6 if t1 - t0 > 2.6 else .45; var n := 1 if t1 - t0 < 5.0 else 2
			for k in n:
				var base := lerpf(t0, t1, (k + .5) / n)
				for slide: float in [0.0, .4, -.4, .8, -.8, 1.2, -1.2, 1.7, -1.7]:
					var t := base + slide; if t - half < t0 + .12 or t + half > t1 - .12: continue
					var m: Vector2 = e[0] + along * t; var box := Rect2(m, Vector2.ZERO).expand(m + along * half).expand(m - along * half).expand(m - e[2] * .5); var bad := false
					for u: Dictionary in p.units: if u.door.distance_to(m) < half + .7: bad = true
					for o in tall: if o.intersects(box) and not bath: bad = true
					if bath: for i: Dictionary in p.items: if i.k == "basin" and Rect2(i.u - i.w * .5, i.v - i.d * .5, i.w, i.d).intersects(box): bad = true  # the mirror hangs there
					for o: Dictionary in p.windows: if o.m.distance_to(m) < half + o.half + .3: bad = true
					if bad: continue
					p.windows.append({"m": m, "along": along, "n": e[2], "half": half, "y0": 1.55 if bath else .92, "y1": 2.1, "unit": room.unit, "bath": bath, "habit": r.randf()}); break
	for u: Dictionary in p.windows:
		for i in range(p.items.size() - 1, -1, -1): if p.items[i].k == "poster" and Vector2(p.items[i].u, p.items[i].v).distance_to(u.m) < u.half + .6: p.items.remove_at(i)

static func _walkup(p: Dictionary, w: float, d: float, r: RandomNumberGenerator, taste: Callable) -> void:
	# A hall down the middle, but no two halls cut the floor the same way.
	p.floor = "terrazzo"; p.depth = 15.0; d = 15.0
	var c: float = p.of.door if p.level > 0 else w * r.randf_range(.44, .56); var h := 1.08; p.door = c
	var cuts := [[6.4, 8.6], [7.5, 7.5], [5.0, 5.0, 5.0], [6.4, 8.6], [4.6, 5.6, 4.8]]
	for side in 2:
		var v := 0.0
		for len: float in cuts[r.randi() % 2 if side == 0 else 2 + r.randi() % 3]:  # the stair goes up on the left, where the doors are far apart
			if side == 0: unit(p, 0, v, c - h, v + len, 1, r, taste.call(), .9)
			else: unit(p, c + h, v, w, v + len, 3, r, taste.call(), len - .9)
			v += len
	p.halls.append(Rect2(c - h, 0, h * 2, d)); _flight(p, c - h, 9.35, false)
	if p.level == 0: Plans._it(p, "mailboxes", c - h + .1, 3.4, .12, 1.1, 1)

## A flight against the left wall of a hall, climbing away from the street. at: where the bottom step is. out: beside a gallery,
## running along the front instead.
static func _flight(p: Dictionary, wall: float, at: float, out: bool, run := RUN) -> void:
	var q := Rect2(wall + .07, at, TREAD, run) if not out else Rect2(at, wall, run, TREAD)
	p.stair = {"r": q, "out": out}
	if p.level > 0 or not out: Plans._it(p, "stairs", q.get_center().x, q.get_center().y, q.size.x, q.size.y, 0)

static func _court(p: Dictionary, w: float, d: float, r: RandomNumberGenerator, taste: Callable) -> void:
	# Two wings and a back building round an open court.
	p.floor = "terrazzo"; p.lit = "court"
	var cw: float = p.of.gate if p.level > 0 else r.randf_range(5.6, 7.4); var a := (w - cw) * .5; var z := w - a; var back := 6.4; var side_d := d - back
	p.door = w * .5; p.gate = cw; p.open = [Rect2(a, 0, cw, side_d)]
	var n := 3 if side_d > 18.0 else 2
	for side in 2:
		for i in n:
			var v0 := side_d * i / n; var v1 := side_d * (i + 1) / n
			if side == 0: unit(p, 0, v0, a, v1, 1, r, taste.call(), (v1 - v0) * .5)
			else: unit(p, z, v0, w, v1, 3, r, taste.call(), (v1 - v0) * .5)
	var hh := 1.08
	unit(p, 0, side_d, w * .5 - hh, d, 1, r, taste.call(), .72)
	unit(p, w * .5 + hh, side_d, w, d, 3, r, taste.call(), back - .8)
	p.halls.append(Rect2(w * .5 - hh, side_d, hh * 2.0, back)); _flight(p, w * .5 - hh, side_d + 1.36, false)
	if p.level > 0:  # a walkway round the court, over the doors below
		p.decks = [Rect2(a, 0, 1.25, side_d), Rect2(z - 1.25, 0, 1.25, side_d), Rect2(a + 1.25, side_d - 1.25, cw - 2.5, 1.25)]; return
	var m: String = ["fountain", "palmbed", "fountain", "clothesline"][r.randi() % 4]
	Plans._it(p, m, w * .5, side_d * .46, 1.7 if m == "fountain" else 2.0, 1.7 if m == "fountain" else 2.0)
	Plans._it(p, "lawnchair", w * .5 - .5, side_d * .78, .6, .7, 0); Plans._it(p, "lawnchair", w * .5 + .6, side_d * .78, .6, .7, 0)
	Plans._sp(p, "court", w * .5 - .5, side_d * .78 - .25, 0); p.spots[-1].p = "sit"; Plans._sp(p, "court", w * .5 + .6, side_d * .78 - .25, 0); p.spots[-1].p = "sit"
	for i in n - 1:  # between the doors, never in front of one
		for e: float in [-1.0, 1.0]: Plans._it(p, "planter", w * .5 + e * (cw * .5 - .35), side_d * (i + 1) / n, .5, 1.0)

static func _row(p: Dictionary, w: float, d: float, r: RandomNumberGenerator, taste: Callable, n: int, office: bool) -> void:
	# Doors straight onto the street, a lot, or a gallery.
	p.doors = []; var u := 0.0; var ow := 5.4; var y := 0.0
	if p.level > 0:  # the walkway, with the stair arriving in front of it
		y = TREAD + .12 + DECK; p.front = y; d += y; p.depth = d; p.decks = [Rect2(0, y - DECK, w, DECK)]
	if office:
		u = ow
		if p.level > 0: unit(p, 0, y, ow, d, 0, r, taste.call(), 1.6)
		else:
			Plans._wall(p, ow, 0, ow, d); p.door = 1.6; p.office = Rect2(0, 0, ow, d); p.doors.append({"u": 1.6, "unit": -1})
			Plans._it(p, "counter", 2.6, 3.6, 3.4, .7, 0, {"register": true}); Plans._it(p, "keys", 2.6, 5.49, 2.2, .1); Plans._it(p, "sofa", ow - .49, 1.6, .8, 1.7, 3); Plans._it(p, "vending", .62, 2.6, .8, .8, 1)
			Plans._sp(p, "work", 2.6, 4.5, 0); Plans._sp(p, "queue", 2.6, 2.7, 2); Plans._wall(p, 0, 5.6, ow, 5.6, 4.6, "staff"); Plans._sp(p, "staff", 2.6, 6.8, 0)
		n = int((w - u) / 4.0)
	var each := (w - u) / n; var at := [] if not office else [1.6]
	for i in n:
		var flip := i % 2 == 1; var e := 1.1 if not flip else each - 1.1; at.append(u + each * i + e)
		unit(p, u + each * i, y, u + each * (i + 1), d, 0, r, taste.call(), e, "", flip)
		p.doors.append({"u": p.units[-1].door.x, "unit": p.units.size() - 1})
	if p.level > 0: p.doors = []; p.door = p.of.stair.r.end.x + LANDING * .5; _flight(p, 0.0, p.of.stair.r.position.x, true); _bays(p); return
	if not office: p.door = p.doors[0].u
	if p.top: return
	# The stair goes in the widest stretch of front with no door in it.
	var best := 0.0; var wide := 0.0
	for i in at.size() - 1: if at[i + 1] - at[i] > wide + .01: wide = at[i + 1] - at[i]; best = (at[i] + at[i + 1]) * .5
	_flight(p, -DECK - .12 - TREAD, best - (RUN + LANDING) * .5 - (.0 if office else .3), true)

## Where the stair meets the walkway: a landing at the head of the flight from below, and one at the foot of the next.
static func _bays(p: Dictionary) -> void:
	var q: Rect2 = p.stair.r; p.decks.append(Rect2(q.end.x, 0, LANDING, p.front - DECK + .05))
	if not p.top: p.decks.append(Rect2(q.position.x - LANDING, 0, LANDING, p.front - DECK + .05))
	var cut := [Vector2(q.end.x, q.end.x + LANDING)]; if not p.top: cut.push_front(Vector2(q.position.x - LANDING, q.position.x))
	var at := .05; p.rails = []; p.cuts = cut
	for c: Vector2 in cut + [Vector2(p.width - .05, 0)]: p.rails.append([Vector2(at, p.front - DECK + .05), Vector2(c.x, p.front - DECK + .05)]); at = c.y

static func _rooming(p: Dictionary, w: float, d: float, r: RandomNumberGenerator, taste: Callable) -> void:
	p.door = w * .5; var c := w * .5; var h := 1.02; var v := 0.0
	for len: float in [3.5, 3.5, 3.5]:
		unit(p, 0, v, c - h, v + len, 1, r, taste.call(), len * .5, "room"); unit(p, c + h, v, w, v + len, 3, r, taste.call(), len * .5, "room"); v += len
	_flight(p, c - h, v + 1.62, false, 3.6)
	if p.level > 0:  # more rooms, and the other bath
		unit(p, 0, v, c - h, d, 1, r, taste.call(), .85, "room")
		Plans._wall(p, c + h, v, w, v); Plans._wall(p, c + h, v, c + h, v + 3.0, v + 1.4, "bath"); Plans._it(p, "tub", w - 1.02, v + .47, 1.6, .75, 2); Plans._it(p, "toilet", w - .53, v + 2.4, .6, .5, 3); Plans._it(p, "basin", c + h + 1.0, v + .315, .55, .45, 2); Plans._sp(p, "bath", w - 1.4, v + 1.8, 1)
		unit(p, c + h, v + 3.0, w, d, 3, r, taste.call(), .7, "room"); p.windows.append({"m": Vector2(c, 0), "along": Vector2(1, 0), "n": Vector2(0, -1), "half": .5, "y0": .8, "y1": 2.1, "unit": -1, "bath": false, "habit": 1.0}); p.halls.append(Rect2(c - h, 0, h * 2, d)); p.halls.append(Rect2(c + h, v, w - c - h, 3.0)); return
	# One kitchen, one bath, for everybody.
	Plans._wall(p, 0, v, c - h, v); Plans._wall(p, c + h, v, w, v)
	Plans._wall(p, c - h, v, c - h, d, v + .8, "kitchen"); Plans._wall(p, c + h, v, c + h, v + 3.2, v + 1.4, "bath"); Plans._wall(p, c + h, v + 3.2, w, v + 3.2)
	Plans._it(p, "stove", 2.4, d - .57, 2.4, .7); Plans._it(p, "fridge", .6, v + 1.0, .75, .75, 1); Plans._it(p, "table", 2.6, v + 2.9, 1.5, .9); for q: Array in [[1.9, 2], [3.3, 2]]: Plans._it(p, "chair", q[0], v + 2.1, .45, .45, 2)
	Plans._sp(p, "shared", 1.9, v + 2.15, 2); p.spots[-1].p = "eat"; Plans._sp(p, "shared", 3.3, v + 2.15, 2); p.spots[-1].p = "eat"; Plans._sp(p, "shared", 2.6, d - 1.15, 2); p.spots[-1].p = "work"
	Plans._it(p, "tub", w - 1.02, v + .47, 1.6, .75, 2); Plans._it(p, "toilet", w - .53, v + 2.6, .6, .5, 3); Plans._it(p, "basin", c + h + 1.0, v + .315, .55, .45, 2); Plans._sp(p, "bath", w - 1.4, v + 1.9, 1)
	Plans._it(p, "sofa", w - 1.6, d - .63, 1.7, .8, 0); Plans._it(p, "tv", w - 1.6, v + 3.52, .7, .45, 2); Plans._sp(p, "shared", w - 1.6, d - .75, 0); p.spots[-1].p = "sit"
	p.halls.append(Rect2(c - h, 0, h * 2, d)); p.halls.append(Rect2(0, v, c - h, d - v)); p.halls.append(Rect2(c + h, v, w - c - h, d - v))

## Elevator at one end, a window at the other, and doors nobody is seen to open.
static func _landing(p: Dictionary, w: float, d: float, r: RandomNumberGenerator, taste: Callable) -> void:
	p.door = w * .5; var c := w * .5; var h := 1.1; var len := d * .5
	for i in 2:
		unit(p, 0, len * i, c - h, len * (i + 1), 1, r, taste.call(), len * (.38 + .24 * i)); unit(p, c + h, len * i, w, len * (i + 1), 3, r, taste.call(), len * (.38 + .24 * i))
	Plans._it(p, "elevator", c, .325, 1.7, .22, 2); Plans._it(p, "plant", c - .72, d - .5, .5, .5); Plans._it(p, "rug", c, d * .5, 1.3, d - 3.0)
	Plans._it(p, "ashstand", c + 1.0 - .16, .55, .24, .24)
	for q: Array in [[.8, 1], [d - .8, 1], [len * .82, 1], [.8, 3], [d - .8, 3], [len * 1.18, 3]]: Plans._it(p, "sconce", c - h + .1 if q[1] == 1 else c + h - .1, q[0], .18, .12, q[1])
	p.windows.append({"m": Vector2(c, d), "along": Vector2(1, 0), "n": Vector2(0, 1), "half": .5, "y0": .7, "y1": 2.15, "unit": -1, "bath": false, "habit": 1.0})
	p.halls.append(Rect2(c - h, 0, h * 2, d))

static func _tower(p: Dictionary, w: float, d: float, r: RandomNumberGenerator) -> void:
	p.floor = "terrazzo"; p.glass = true; p.lit = "warm"; p.depth = 15.0; d = 15.0; p.door = w * .5
	Plans._it(p, "counter", w * .5 - 4.6, 5.0, 3.4, .8, 0, {"register": false}); Plans._sp(p, "work", w * .5 - 4.6, 6.0, 0); Plans._sp(p, "queue", w * .5 - 4.6, 3.9, 2)
	for e: float in [-1.0, 1.0]: Plans._it(p, "elevator", w * .5 + e * 1.1, 11.335, 1.6, .2)
	Plans._wall(p, 0, 11.5, w, 11.5, 2.0, "staff"); Plans._sp(p, "staff", 3.0, 13.0, 0); Plans._sp(p, "upstairs", w * .5 + 1.1, 10.6, 2); Plans._sp(p, "upstairs", w * .5 - 1.1, 10.6, 2)
	Plans._it(p, "rug", w * .5 + 5.4, 4.6, 4.2, 3.4); Plans._it(p, "sofa", w * .5 + 5.4, 6.6, 2.2, .9, 0); Plans._it(p, "sofa", w * .5 + 8.0, 4.4, .9, 2.0, 3); Plans._it(p, "lowtable", w * .5 + 5.4, 4.6, 1.2, .7)
	Plans._sp(p, "seat", w * .5 + 5.0, 6.45, 0); Plans._sp(p, "seat", w * .5 + 7.85, 4.0, 3)
	for u: float in [1.0, w - 1.0]: Plans._it(p, "plant", u, 1.2, .7, .7)
	Plans._it(p, "mailboxes", w - .275, 8.6, .12, 2.6, 3); Plans._it(p, "plant", w * .5 + 3.0, 10.9, .7, .7)
	p.up = 26

## --- one household ---
static func unit(p: Dictionary, u0: float, v0: float, u1: float, v1: float, side: int, r: RandomNumberGenerator, taste: String, door: float, shape := "", flip := false) -> void:
	var n: int = p.units.size(); var items: int = p.items.size(); var spots: int = p.spots.size(); var walls: int = p.walls.size()
	for go in 24:
		p.items.resize(items); p.spots.resize(spots); p.walls.resize(walls)
		var q := Unit.new(); q.p = p; q.s = side; q.n = n; q.r = r; q.taste = taste; q.flip = flip; q.his = p.get("his", false) and n == 2
		q.o = [Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1)][side]
		q.x = [Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0), Vector2(0, -1)][side]; q.y = [Vector2(0, 1), Vector2(-1, 0), Vector2(0, -1), Vector2(1, 0)][side]
		q.w = u1 - u0 if side % 2 == 0 else v1 - v0; q.d = v1 - v0 if side % 2 == 0 else u1 - u0
		var e := q.w - door if flip else door
		q.keep.append(Rect2(e - .55, 0, 1.1, 1.25))
		_rooms(q, e, shape)
		if side != 0: _wall(q, 0, 0, q.w, 0, e, "unit%d" % n)
		if v0 > .01 and side % 2 == 1: Plans._wall(p, u0, v0, u1, v0)
		if u0 > .01 and side % 2 == 0: Plans._wall(p, u0, v0, u0, v1)  # the front of a unit on a gallery is the building's own face
		var at := q.at(e, 0.0)
		var box := Rect2(u0, v0, u1 - u0, v1 - v0)
		if _reach(q, items, spots, walls, box, at) and (_roomy(q, items, spots, walls, box, at) or go > 18) or go == 23:
			var into := q.y
			for a: Array in q.rooms: var c := q.at(a[1].position.x, a[1].position.y); p.rooms.append({"k": a[0], "r": Rect2(c, Vector2.ZERO).expand(q.at(a[1].end.x, a[1].end.y)), "unit": n})
			if go == 23: push_warning("a unit stayed cramped: %s %s %.1f x %.1f" % [taste, shape, q.w, q.d])
			p.units.append({"id": n, "u0": u0, "v0": v0, "u1": u1, "v1": v1, "door": at, "in": into, "side": side, "taste": taste, "beds": p.items.slice(items).filter(func(i: Dictionary) -> bool: return i.k in ["bed", "mattress"]).reduce(func(a: int, i: Dictionary) -> int: return a + (2 if i.get("two", false) else 1), 0)})
			return

static func _wall(q: Unit, x0: float, y0: float, x1: float, y1: float, gap := -1.0, door := "") -> void:
	var a := q.at(x0, y0); var b := q.at(x1, y1); var g := -1.0
	if gap >= 0.0:
		var c := q.at(gap, y0) if y0 == y1 else q.at(x0, gap)
		g = c.y if absf(a.x - b.x) < .001 else c.x
	if absf(a.x - b.x) < .001: b.x = a.x
	else: b.y = a.y
	if a.x > b.x or a.y > b.y: var t := a; a = b; b = t
	Plans._wall(q.p, a.x, a.y, b.x, b.y, g, door)
	q.walls.append([Vector2(x0, y0), Vector2(x1, y1), gap])
	if gap >= 0.0: q.keep.append(Rect2(gap - .55, y0 - .85, 1.1, 1.7) if y0 == y1 else Rect2(x0 - .85, gap - .55, 1.7, 1.1))

static func _it(q: Unit, k: String, a: float, b: float, w: float, d: float, turn := 0, extra := {}) -> void:
	var c := q.at(a, b); var odd := q.s % 2 == 1
	Plans._it(q.p, k, c.x, c.y, d if odd else w, w if odd else d, int(q.rot(turn)), extra)

static func _spot(q: Unit, t: String, a: float, b: float, f: float, pose := "") -> void:
	var c := q.at(a, b); Plans._sp(q.p, t + str(q.n), c.x, c.y, q.rot(f)); q.p.spots[-1].p = pose

## Put something against a wall of a room. Returns its centre and which way it faces, or nothing if there is no space.
static func _against(q: Unit, room: Rect2, k: String, along: float, deep: float, walls: Array, extra := {}, front := .55, hang := false) -> Dictionary:
	var order := walls.duplicate()
	if order.size() > 1 and q.r.randf() < .5: order.push_back(order.pop_front())
	for f: int in order:  # f: the way it faces. 0 toward the door wall, 1 toward +x, 2 inward, 3 toward -x
		var span := (room.size.x if f % 2 == 0 else room.size.y) - along
		if span < 0.0: continue
		var n := maxi(1, int(span / .25)); var first := q.r.randi() % 2
		for i in n + 1:
			var t := span * (float(i) / n if first == 0 else 1.0 - float(i) / n)
			var c: Rect2; var z: Rect2
			match f:
				0: c = Rect2(room.position.x + t, room.end.y - deep, along, deep); z = Rect2(c.position.x, c.position.y - front, along, front)
				1: c = Rect2(room.position.x, room.position.y + t, deep, along); z = Rect2(c.end.x, c.position.y, front, along)
				2: c = Rect2(room.position.x + t, room.position.y, along, deep); z = Rect2(c.position.x, c.end.y, along, front)
				3: c = Rect2(room.end.x - deep, room.position.y + t, deep, along); z = Rect2(c.position.x - front, c.position.y, front, along)
			var bad := false
			for o: Rect2 in q.keep: if o.intersects(c): bad = true; break
			if not bad and not hang: for o: Array in q.put: if (o[0] as Rect2).intersects(c) or (o[1] as Rect2).intersects(c) or (o[0] as Rect2).intersects(z): bad = true; break
			if bad: continue
			q.put.append([c, z]); var m := c.get_center()
			_it(q, k, m.x, m.y, along if f % 2 == 0 else deep, deep if f % 2 == 0 else along, f, extra)
			return {"c": m, "f": f, "r": c}
	return {}

static func _front(g: Dictionary, dist: float, slide := 0.0) -> Vector2:
	var o: Vector2 = [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)][g.f]; var s := Vector2(-o.y, o.x)
	var half: float = (g.r.size.y if g.f % 2 == 0 else g.r.size.x) * .5
	return g.c + o * (half + dist) + s * slide

static func _rooms(q: Unit, e: float, shape: String) -> void:
	var w := q.w; var d := q.d; var r := q.r; var m := .09
	var all := Rect2(m, m, w - m * 2, d - m * 2)
	if shape == "room": q.rooms = [["bed", all]]; _furnish(q); return
	if shape == "shotgun":
		var a := d * .36; var b := d * .68; var g := w * .5
		_wall(q, 0, a, w, a, g, "in"); _wall(q, 0, b, w, b, g, "in"); _wall(q, BATH + .1, b, BATH + .1, b + 2.3, b + 1.5, "bath"); _wall(q, 0, b + 2.3, BATH + .1, b + 2.3)
		q.rooms = [["live", Rect2(m, m, w - m * 2, a - m * 2)], ["bed", Rect2(m, a + m, w - m * 2, b - a - m * 2)], ["bath", Rect2(m, b + m, BATH - .1, 2.1)], ["kitchen", Rect2(BATH + .2, b + m, w - BATH - .3, d - b - m * 2)]]
	elif w >= 8.6 and d >= 8.8:  # a house: front rooms, a hall wall, bedrooms and bath behind
		var y := d * r.randf_range(.48, .54)
		var bx := r.randf_range(w * .42, w * .5); var bz := bx + BATH + .25
		_wall(q, 0, y, bx, y, bx - .9, "in"); _wall(q, bx, y, bz, y, bx + BATH * .5 + .1, "bath"); _wall(q, bz, y, w, y, bz + .9, "in")
		_wall(q, bx, y, bx, d); _wall(q, bz, y, bz, d)
		var big := e < w * .5; var kx := w * .60 if big else w * .40
		for slide: float in [0.0, -.2, .2, -.4, .4, -.6, .6, -.8, .8, -1.0, 1.0]:  # never into the middle of a doorway
			if [bx - .9, bx + BATH * .5 + .1, bz + .9].all(func(g: float) -> bool: return absf(kx + slide - g) > .72): kx += slide; break
		_wall(q, kx, 0, kx, y, y * .62, "arch")
		var live := Rect2(m, m, kx - m * 2, y - m * 2); var kit := Rect2(kx + m, m, w - kx - m * 2, y - m * 2)
		if not big: live = Rect2(kx + m, m, w - kx - m * 2, y - m * 2); kit = Rect2(m, m, kx - m * 2, y - m * 2)
		q.rooms = [["live", live], ["kitchen", kit], ["bed", Rect2(m, y + m, bx - m * 2, d - y - m * 2)], ["bath", Rect2(bx + m, y + m, bz - bx - m * 2, d - y - m * 2)], ["bed", Rect2(bz + m, y + m, w - bz - m * 2, d - y - m * 2)]]
	elif d >= 6.6 and w >= 3.9:  # living in front, bed and bath behind
		var y := d * r.randf_range(.50, .58); var left := e > w * .5; var bx := BATH + .12
		if left:
			_wall(q, 0, y, bx, y, bx * .5, "bath"); _wall(q, bx, y, w, y, minf(w - .75, bx + .9) if w < 5.0 else w - .9, "in"); _wall(q, bx, y, bx, d)
			q.rooms = [["livekitchen", Rect2(m, m, w - m * 2, y - m * 2)], ["bath", Rect2(m, y + m, bx - m * 2, d - y - m * 2)], ["bed", Rect2(bx + m, y + m, w - bx - m * 2, d - y - m * 2)]]
		else:
			bx = w - bx
			_wall(q, bx, y, w, y, (bx + w) * .5, "bath"); _wall(q, 0, y, bx, y, maxf(.75, bx - .9) if w < 5.0 else .9, "in"); _wall(q, bx, y, bx, d)
			q.rooms = [["livekitchen", Rect2(m, m, w - m * 2, y - m * 2)], ["bath", Rect2(bx + m, y + m, w - bx - m * 2, d - y - m * 2)], ["bed", Rect2(m, y + m, bx - m * 2, d - y - m * 2)]]
	else:  # one room and a bath in the far corner
		var bd := minf(2.2, d * .5); var left := r.randf() < .5 and w > 4.4 or e > w * .5; var bx := BATH + .12
		if left:
			_wall(q, 0, d - bd, bx, d - bd, bx * .5, "bath"); _wall(q, bx, d - bd, bx, d)
			q.rooms = [["studio", all], ["bath", Rect2(m, d - bd + m, bx - m * 2, bd - m * 2)]]; q.put.append([Rect2(0, d - bd - .1, bx + .1, bd + .1), Rect2(0, 0, 0, 0)])
		else:
			_wall(q, w - bx, d - bd, w, d - bd, w - bx * .5, "bath"); _wall(q, w - bx, d - bd, w - bx, d)
			q.rooms = [["studio", all], ["bath", Rect2(w - bx + m, d - bd + m, bx - m * 2, bd - m * 2)]]; q.put.append([Rect2(w - bx - .1, d - bd - .1, bx + .1, bd + .1), Rect2(0, 0, 0, 0)])
	_furnish(q)

## Outside walls are drawn thicker than partitions, so a room stops short of them: furniture stands against what is seen.
static func _inset(q: Unit) -> void:
	var outer := [Vector4(0, 0, q.w, 0), Vector4(0, q.d, q.w, q.d), Vector4(0, 0, 0, q.d), Vector4(q.w, 0, q.w, q.d)].map(func(e: Vector4) -> bool: return outside(q.p, q.at(e.x, e.y), q.at(e.z, e.w)))
	for a: Array in q.rooms:
		var room: Rect2 = a[1]
		for k in 4:
			var gap: float = [room.position.y, q.d - room.end.y, room.position.x, q.w - room.end.x][k]
			if gap > .12 or not outer[k]: continue
			match k:
				0: room.position.y += THICK; room.size.y -= THICK
				1: room.size.y -= THICK
				2: room.position.x += THICK; room.size.x -= THICK
				3: room.size.x -= THICK
		a[1] = room

const THICK := .125
## Does more than a hand's breadth of this side lie on an outside wall? The builder draws the whole side thick then.
static func outside(p: Dictionary, a: Vector2, z: Vector2) -> bool:
	var along := (z - a).normalized(); var n := along.orthogonal(); var len := a.distance_to(z)
	for e: Array in edges(p, p.width, p.depth):
		var s: float = (e[0] - a).dot(along); var t: float = (e[1] - a).dot(along)
		if absf((e[0] - a).dot(n)) < .05 and absf((e[1] - a).dot(n)) < .05 and minf(len, maxf(s, t)) - maxf(0.0, minf(s, t)) > .2: return true
	return false

static func _furnish(q: Unit) -> void:
	_inset(q)
	for a: Array in q.rooms:
		var room: Rect2 = a[1]
		match a[0]:
			"bath": _bath(q, room)
			"bed": _bed(q, room); if q.rooms.size() == 1: _hotplate(q, room)
			"live": _live(q, room)
			"kitchen": _kitchen(q, room, true)
			"livekitchen": _kitchen(q, room, false); _live(q, room)
			"studio": _bed(q, room); _kitchen(q, room, false); _live(q, room)
	_walls(q)

static func _bath(q: Unit, room: Rect2) -> void:
	var saved := q.put; q.put = []
	var far := 0; var tight := room.size.x < 1.9  # a bathroom as wide as its door: everything a little smaller
	var t := _against(q, room, "tub", minf(1.6, room.size.x), .72, [far], {}, .3)
	if t.is_empty(): _against(q, room, "tub", minf(1.6, room.size.y - .7), .64 if tight else .72, [1, 3], {}, .3)
	_against(q, room, "toilet", .5, .62, [1, 3], {}, .3); _against(q, room, "basin", .46 if tight else .5, .32 if tight else .4, [3, 1], {}, .3)
	var c := room.get_center(); _spot(q, "bath", c.x, minf(c.y, room.position.y + .75), 2)
	q.put = saved

static func _bed(q: Unit, room: Rect2) -> void:
	var t := q.taste; var two := t in ["family", "rich", "old", "artist"] and room.size.x > 2.9 and room.size.y > 2.9 and room.size.x * room.size.y > 10.0 and (t != "old" or q.r.randf() < .5)
	var k := "mattress" if t == "poor" and q.r.randf() < .5 or t == "young" and q.r.randf() < .35 else "bed"
	var w: float = 1.45 if two else [.95, 1.1, 1.3][q.r.randi() % 3]
	var g := _against(q, room, k, w, 2.0, [0, 1, 3] if q.rooms.size() > 1 else [1, 3, 0], {"two": two, "taste": t, "hue": q.r.randi() % 6}, .35)
	if g.is_empty(): g = _against(q, room, k, .85, 1.9, [0, 1, 3, 2], {"two": false, "taste": t, "hue": q.r.randi() % 6}, .2)
	if g.is_empty(): return
	if two:
		for e: float in [-.36, .36]: var s := _front(g, -1.0, e); _spot(q, "bed", s.x, s.y, g.f, "lie")
	else: _spot(q, "bed", g.c.x, g.c.y, g.f, "lie")
	_against(q, room, "nightstand", .42, .38, [g.f], {"taste": t}, .2)
	_against(q, room, "dresser", 1.1, .48, [2, 1, 3, 0], {"taste": t})
	if q.his: _against(q, room, "calendar", .4, .05, [2, 1, 3, 0], {}, .5, true)
	match t:
		"night": _against(q, room, "vanity", 1.0, .45, [1, 3, 2]); _against(q, room, "clothes", 1.3, .5, [2, 3, 1])
		"young": _against(q, room, "weights", 1.2, .5, [3, 1, 0])
		"old": _against(q, room, "wardrobe", 1.1, .55, [3, 1, 2])
		"rich": _against(q, room, "wardrobe", 1.6, .6, [3, 1, 2]); _against(q, room, "plant", .6, .6, [0, 2])
		"family": _against(q, room, "wardrobe", 1.1, .55, [3, 1, 2]); if q.r.randf() < .5: _against(q, room, "ironing", 1.2, .4, [1, 3])
		"poor": _against(q, room, "boxes", .7, .5, [1, 3, 2])

static func _hotplate(q: Unit, room: Rect2) -> void:
	_against(q, room, "hotplate", .7, .45, [2, 1, 3]); var g := _against(q, room, "chair", .45, .45, [1, 3, 0, 2], {}, .4)
	if not g.is_empty(): var s := _front(g, -.15); _spot(q, "home", s.x, s.y, g.f, "sit")
	else: var c := room.get_center(); _spot(q, "home", c.x, c.y, 2)
	if q.r.randf() < .5: _against(q, room, "fan", .4, .4, [1, 3, 0])

static func _kitchen(q: Unit, room: Rect2, whole: bool) -> void:
	var g := _against(q, room, "kitchenette", 2.4 if whole or room.size.x > 4.6 else 1.9, .6, [0, 3, 1] if not whole else [3, 1, 0], {"taste": q.taste}, .75)
	if g.is_empty(): g = _against(q, room, "kitchenette", 1.5, .6, [1, 3, 0, 2], {"taste": q.taste}, .6)
	if not g.is_empty(): var s := _front(g, .42); _spot(q, "home", s.x, s.y, fposmod(g.f + 2.0, 4.0), "cook")
	if whole: _against(q, room, "fridge", .75, .7, [1, 3, 0, 2])
	# A table with a place for everyone who lives here.
	var big := whole and room.size.x > 2.9
	for tries in 8:
		var c := Vector2(q.r.randf_range(room.position.x + .5, room.end.x - .5), q.r.randf_range(room.position.y + 1.0, room.end.y - .6)); var tw := 1.2 if big else .75
		var box := Rect2(c - Vector2(tw * .5, .4), Vector2(tw, .8)); var sit := Rect2(c.x - tw * .5, box.position.y - .55, tw, .55); var bad := not room.encloses(box) or not room.encloses(sit)
		for o: Rect2 in q.keep: if o.intersects(box) or o.intersects(sit): bad = true
		for o: Array in q.put: if (o[0] as Rect2).intersects(box) or (o[0] as Rect2).intersects(sit) or (o[1] as Rect2).intersects(box): bad = true
		if bad: continue
		q.put.append([box, sit]); _it(q, "table", c.x, c.y, tw, .8, 0, {"taste": q.taste})
		for e: float in ([-.3, .3] if big else [0.0]): _it(q, "chair", c.x + e, box.position.y - .2, .45, .45, 2); _spot(q, "home", c.x + e, box.position.y - .13, 2, "eat")
		return
	_against(q, room, "chair", .45, .45, [1, 3, 0, 2], {}, .4)

static func _live(q: Unit, room: Rect2) -> void:
	var t := q.taste; var area := room.size.x * room.size.y; var g := {}
	if t == "poor": g = _against(q, room, "armchair", .8, .75, [1, 3, 0], {"taste": t}, .5)
	else: g = _against(q, room, "sofa", 1.9 if area > 14.0 else 1.5, .82, [1, 3, 0], {"taste": t}, .8)
	if g.is_empty(): g = _against(q, room, "armchair", .8, .75, [1, 3, 0, 2], {"taste": t}, .5)
	if not g.is_empty():
		var wide: bool = g.r.size.x + g.r.size.y > 2.2
		for e: float in ([-.42, .42] if wide else [0.0]): var s := _front(g, -.24, e); _spot(q, "home", s.x, s.y, g.f, "sit")
		if area > 13.0 and wide:
			var l := _front(g, .95); var box := Rect2(l - Vector2(.45, .3), Vector2(.9, .6)); var clear := room.encloses(box)
			for o: Rect2 in q.keep: if o.intersects(box): clear = false
			for o: Array in q.put: if (o[0] as Rect2).intersects(box): clear = false
			if clear: q.put.append([box, box]); _it(q, "lowtable", l.x, l.y, .9, .6, 0, {"taste": t})
		var opposite := int(fposmod(g.f + 2, 4)); var tv := _against(q, room, "tv", .75, .45, [opposite, 2, 0], {"taste": t}, .6)
		if tv.is_empty(): _against(q, room, "tv", .75, .45, [1, 3, 2, 0], {"taste": t}, .3)
	if t != "poor" and area > 9.0: var c := room.get_center(); _it(q, "rug", c.x, c.y, minf(2.4, room.size.x - .8), minf(1.7, room.size.y - .8), 0, {"taste": t})
	var more: Array = {"old": ["china", "armchair", "sewing", "radio"], "worker": ["toolbox", "cooler_box", "stereo"], "young": ["stereo", "surfboard", "crates"], "family": ["bookcase", "stereo", "ironing", "plant"], "poor": ["boxes", "papers", "fan"], "rich": ["stereo", "plant", "barcart", "bookcase", "armchair"],
		"night": ["stereo", "plant", "barcart"], "artist": ["easel", "bookcase", "typewriter", "plant"]}[t]
	var size := {"china": [1.1, .42], "armchair": [.8, .75], "sewing": [.95, .45], "radio": [.6, .4], "toolbox": [.55, .3], "cooler_box": [.6, .4], "stereo": [1.2, .42], "surfboard": [.6, .25], "crates": [.6, .5], "bookcase": [1.0, .32], "ironing": [1.2, .4], "plant": [.55, .55], "boxes": [.8, .6], "papers": [.6, .5], "fan": [.4, .4], "barcart": [.8, .45], "easel": [.8, .7], "typewriter": [1.1, .6]}
	for k: String in more: _against(q, room, k, float(size[k][0]), float(size[k][1]), [0, 1, 2, 3], {"taste": t}, .25)
	_against(q, room, "phone_table", .4, .35, [1, 3, 2, 0], {}, .4); if q.p.items[-1].k == "phone_table": var pi: Rect2 = q.put[-1][1]; var pc := pi.get_center(); _spot(q, "call", pc.x, pc.y, 0, "phone")
	_against(q, room, "floorlamp", .35, .35, [0, 1, 3], {"taste": t}, .1)

## Windows onto the light well, pictures, a calendar: hung, so they take no floor.
static func _walls(q: Unit) -> void:
	for a: Array in q.rooms:
		if a[0] == "bath": continue
		var room: Rect2 = a[1]; var pics: int = {"old": 4, "family": 4, "poor": 1, "worker": 1, "rich": 3, "young": 3, "night": 2, "artist": 5}[q.taste]
		for i in pics:
			var f := q.r.randi() % 4; var span := room.size.x if f % 2 == 0 else room.size.y; if span < 1.4: continue
			var t := q.r.randf_range(.5, span - .5); var c: Vector2 = [Vector2(room.position.x + t, room.end.y), Vector2(room.position.x, room.position.y + t), Vector2(room.position.x + t, room.position.y), Vector2(room.end.x, room.position.y + t)][f]
			var clash := false
			for o: Rect2 in q.keep: if o.grow(.25).has_point(c): clash = true
			for o: Array in q.put: if o.size() > 2 and (o[2] as Vector2).distance_to(c) < .95: clash = true
			if clash: continue
			q.put.append([Rect2(), Rect2(), c]); _it(q, "poster", c.x, c.y, .7 if f % 2 == 0 else .05, .05 if f % 2 == 0 else .7, f, {"art": {"young": 1, "night": 1}.get(q.taste, [1, 2, 3, 4][q.r.randi() % 4]), "taste": q.taste})

## What gives way when a room is too full to walk through.
const LOOSE := ["radio", "plant", "boxes", "papers", "fan", "toolbox", "cooler_box", "stereo", "surfboard", "crates", "bookcase", "ironing", "easel", "typewriter", "barcart", "china", "sewing", "floorlamp", "nightstand", "wardrobe", "lowtable", "clothes", "weights", "vanity", "dresser"]

## The same question asked with a body's real width, now that furniture is solid. Anything loose that is in the way goes.
static func _roomy(q: Unit, from_items: int, from_spots: int, from_walls: int, box: Rect2, door: Vector2) -> bool:
	var stuck := _tight(q, from_items, from_spots, from_walls, box, door)
	var i: int = q.p.items.size() - 1
	while stuck > 0 and i >= from_items:
		var it: Dictionary = q.p.items[i]
		if it.k in LOOSE:
			q.p.items.remove_at(i); var now := _tight(q, from_items, from_spots, from_walls, box, door)
			if now < stuck: stuck = now
			else: q.p.items.insert(i, it)
		i -= 1
	return stuck == 0

## How many places in here nobody .54 m wide can get to.
static func _tight(q: Unit, from_items: int, from_spots: int, from_walls: int, box: Rect2, door: Vector2) -> int:
	const C := .15; const R := .27; var g := AStarGrid2D.new(); g.region = Rect2i(0, 0, int(box.size.x / C), int(box.size.y / C)); g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER; g.update()
	var fill := func(a: Vector2, b: Vector2) -> void:
		var lo := Vector2i(((a - box.position) / C - Vector2(.5, .5)).ceil()); var hi := Vector2i(((b - box.position) / C - Vector2(.5, .5)).floor()) + Vector2i.ONE; var r := g.region.intersection(Rect2i(lo, (hi - lo).max(Vector2i.ZERO)))
		if r.has_area(): g.fill_solid_region(r)
	var m := Vector2(R, R)
	for i: Dictionary in q.p.items.slice(from_items): if i.k not in CityMap.FLAT: var h := Vector2(i.w, i.d) * .5; fill.call(Vector2(i.u, i.v) - h - m, Vector2(i.u, i.v) + h + m)
	for l: Dictionary in q.p.walls.slice(from_walls):
		if l.gap < 0.0: fill.call(l.a - m, l.b + m); continue
		var up: bool = l.a.x == l.b.x; var c := Vector2(l.a.x, l.gap) if up else Vector2(l.gap, l.a.y); var half := Vector2(0, .5) if up else Vector2(.5, 0)
		fill.call(l.a - m, c - half + m); fill.call(c + half - m, l.b + m)
	var start := Vector2i(((door + q.y * .5 - box.position) / C).floor()); if not g.is_in_boundsv(start) or g.is_point_solid(start): return 99
	var bad := 0
	for s: Dictionary in q.p.spots.slice(from_spots):
		var at := Vector2(s.u, s.v); var got := false
		var lie: bool = s.p == "lie"; if lie: at -= [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)][int(s.f) % 4] * .33  # a bed is got into, and leaned over, from its side: up by the chest, not down at the foot
		for d: float in ([.65, .8, .95, 1.1, 1.25, 1.38] if lie else [0.0, .35, .6, .85, 1.1]):
			for k in (1 if d == 0.0 else 16 if lie else 8):
				var c := Vector2i(((at + Vector2.from_angle(TAU * k / (16.0 if lie else 8.0)) * d - box.position) / C).floor())
				if g.is_in_boundsv(c) and not g.is_point_solid(c) and not g.get_id_path(start, c).is_empty(): got = true; break
			if got: break
		if not got: bad += 1
	return bad

## Can somebody walk from the door to every spot? Judged on the same grid people will use.
static func _reach(q: Unit, from_items: int, from_spots: int, from_walls: int, box: Rect2, door: Vector2) -> bool:
	var c := CityMap.CELL; var p := q.p
	var x0 := int(box.position.x / c); var y0 := int(box.position.y / c); var nx := int(ceil(box.end.x / c)) - x0; var ny := int(ceil(box.end.y / c)) - y0
	var solid := PackedByteArray(); solid.resize(nx * ny); var boxes: Array[Rect2] = []; var walls: Array = p.walls.slice(from_walls)
	for i: Dictionary in p.items.slice(from_items): if not i.k in CityMap.FLAT: boxes.append(Rect2(i.u - i.w * .5 - .17, i.v - i.d * .5 - .17, i.w + .34, i.d + .34))
	for y in ny:
		for x in nx:
			var at := Vector2((x0 + x + .5) * c, (y0 + y + .5) * c)
			var bad := at.x < box.position.x + .3 or at.x > box.end.x - .3 or at.y < box.position.y + .3 or at.y > box.end.y - .3
			if bad and at.distance_to(door) < .5 and at.y > .3 and at.x > .35: bad = false
			if not bad: for o in boxes: if o.has_point(at): bad = true; break
			if not bad: for l: Dictionary in walls: if at.distance_to(Geometry2D.get_closest_point_to_segment(at, l.a, l.b)) < .28 and not CityMap.in_gap(l, at): bad = true; break
			solid[y * nx + x] = int(bad)
	var near := func(at: Vector2) -> int:
		var best := -1; var bd := 1e9
		for y in ny:
			for x in nx:
				if solid[y * nx + x] == 1: continue
				var k := Vector2((x0 + x + .5) * c, (y0 + y + .5) * c); var d := k.distance_to(at)
				if d < bd and not CityMap.walled(walls, at, k): bd = d; best = y * nx + x
		return best if bd < 1.5 else -1
	var start: int = near.call(door + q.y * .6)
	if start < 0: return false
	var todo: Array[int] = [start]; var seen := {start: true}
	while not todo.is_empty():
		var k: int = todo.pop_back(); var x := k % nx; var y := k / nx
		for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var a := x + o.x; var b := y + o.y; var j := b * nx + a
			if a < 0 or b < 0 or a >= nx or b >= ny or seen.has(j) or solid[j] == 1: continue
			seen[j] = true; todo.append(j)
	var beds := 0; var homes := 0
	for s: Dictionary in p.spots.slice(from_spots):
		if not seen.has(near.call(Vector2(s.u, s.v))): return false
		if s.t.begins_with("bed"): beds += 1
		if s.t.begins_with("home"): homes += 1
	return beds > 0 and homes > 0
