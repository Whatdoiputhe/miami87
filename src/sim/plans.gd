class_name Plans
## Floor plans shared by the simulation and the world builder.
## u runs along the front wall (left to right from the street), v runs inward from the front door wall.
## An item is {k: kind, u, v, w: size along u, d: size along v, r: facing quarter-turns, ...}.
## A spot is {t: type, u, v, f: facing angle in quarter-turns (0 faces the street)}.

const DEPTH := 15.0
const ROOM := {"mart": 14.0, "diner": 15.0, "cafe": 13.5, "bar": 13.0, "club": 17.0, "hotel": 16.0, "laundry": 12.0, "barber": 10.0, "thrift": 13.0, "pawn": 13.0, "hardware": 13.0, "pharmacy": 13.0, "records": 13.0, "electronics": 13.0, "books": 12.0, "bank": 18.0, "depot": 22.0, "church": 14.0, "garage": 18.0, "warehouse": 20.0, "gym": 16.0, "gas": 12.0, "police": 16.0, "clinic": 16.0, "office": 16.0}

static func make(kind: String, w: float, style := "", deep := 15.0, seed_ := 0, level := 0, of := {}, top := true) -> Dictionary:
	var p := {"depth": DEPTH, "items": [], "spots": [], "walls": [], "door": w * .5, "lit": "warm", "floor": "tile", "glass": true}
	match kind:
		"mart": _mart(p, w)
		"diner", "cafe": _diner(p, w, kind)
		"bar", "club": _bar(p, w, kind)
		"hotel": _hotel(p, w)
		"apts": Homes.make(p, style, w, deep, seed_, level, of, top)
		"laundry": _laundry(p, w)
		"barber": _barber(p, w)
		"thrift", "pawn", "hardware", "pharmacy", "records", "electronics", "books": _shop(p, w, kind)
		"police", "clinic", "office": _office(p, w, kind)
		"gas": _mart(p, w)
		"bank": _bank(p, w)
		"depot": _depot(p, w)
		"church": _church(p, w)
		"garage": _garage(p, w)
		"warehouse": _warehouse(p, w)
		"gym": _gym(p, w)
	if kind != "apts": _snug(p, w)
	return p

## What belongs against a wall stands against it: the wall's face, not its middle. Seats move with the bench they are on.
const HUG := ["shelf", "rack", "crates", "stove", "jukebox", "bench", "washer", "mirror", "cabinet", "lockers", "speaker", "elevator", "toolchest", "phone", "cooler", "vending", "poster", "keys", "caseboard", "bottles", "freezer", "tires", "sofa", "weights", "candles", "plant"]
static func _snug(p: Dictionary, w: float) -> void:
	for i: Dictionary in p.items:
		if not i.k in HUG: continue
		var f: int = i.r % 4; var back: Vector2 = [Vector2(0, 1), Vector2(-1, 0), Vector2(0, -1), Vector2(1, 0)][f]; var c := Vector2(i.u, i.v); var half: float = (i.w if f % 2 else i.d) * .5; var best := 9.0
		for e: Array in [[Vector2(0, 0), Vector2(0, p.depth), .21], [Vector2(w, 0), Vector2(w, p.depth), .21], [Vector2(0, p.depth), Vector2(w, p.depth), .05], [Vector2(0, 0), Vector2(w, 0), .21]] + p.walls.map(func(q: Dictionary) -> Array: return [q.a, q.b, .06]):
			var along: Vector2 = (e[1] - e[0]).normalized(); if absf(along.dot(back)) > .5: continue
			var t: float = (c - e[0]).dot(along); var far: float = (e[0] - c).dot(back)
			if t > 0.0 and t < e[0].distance_to(e[1]) and far > 0.0: best = minf(best, far - half - e[2])
		if best > .9: continue
		var by := back * (best - .006)
		for s: Dictionary in p.spots: if s.t in ["seat", "pew"] and absf(s.u - i.u) < i.w * .5 + .1 and absf(s.v - i.v) < i.d * .5 + .1: s.u += by.x; s.v += by.y
		i.u += by.x; i.v += by.y

static func _it(p: Dictionary, k: String, u: float, v: float, w: float, d: float, r := 0, extra := {}) -> void:
	var i := {"k": k, "u": u, "v": v, "w": w, "d": d, "r": r}
	i.merge(extra)
	p.items.append(i)

static func _sp(p: Dictionary, t: String, u: float, v: float, f := 0.0) -> void:
	p.spots.append({"t": t, "u": u, "v": v, "f": f})

static func _wall(p: Dictionary, u0: float, v0: float, u1: float, v1: float, gap := -1.0, door := "") -> void:
	p.walls.append({"a": Vector2(u0, v0), "b": Vector2(u1, v1), "gap": gap, "door": door})

static func _back(p: Dictionary, w: float, v := 11.5) -> void:
	_wall(p, 0, v, w, v, 1.6, "staff")
	_it(p, "crates", w - 1.2, v + 2.0, 1.4, 1.2)
	_it(p, "shelf", w * .5, DEPTH - .5, w * .5, .5, 0, {"goods": true})
	_it(p, "desk", w * .3, v + 1.9, 1.4, .7)
	_sp(p, "staff", w * .3, v + 1.0, 2)

static func _mart(p: Dictionary, w: float) -> void:
	p.lit = "fluoro"
	for i in 3:
		_it(p, "gondola", w * .5 - 2.3 + i * 2.8, 6.2, .9, 5.0, 1, {"goods": true})
		_sp(p, "browse", w * .5 - .9 + i * 2.8, 4.8, 1); _sp(p, "browse", w * .5 - .9 + i * 2.8, 7.6, 3)
	_it(p, "cooler", w * .5, 11.1, minf(w - 5.0, 12.0), .7, 0)
	_sp(p, "browse", w * .5 - 2, 9.9, 2); _sp(p, "browse", w * .5 + 3, 9.9, 2)
	_it(p, "counter", 2.3, 4.0, .8, 3.4, 1, {"register": true})
	_it(p, "rack", .5, 4.0, .5, 3.4, 1, {"goods": true})
	_sp(p, "work", 1.35, 4.2, 1); _sp(p, "queue", 3.4, 4.0, 3); _sp(p, "queue", 3.4, 2.9, 3)
	_it(p, "phone", w - .3, 2.0, .3, .3, 3)
	_it(p, "freezer", w - 1.0, 5.2, .9, 2.2, 3)
	_back(p, w)

static func _diner(p: Dictionary, w: float, kind: String) -> void:
	p.floor = "check" if kind == "diner" else "terrazzo"
	_it(p, "counter", w * .5, 8.2, w - 6.0, .7, 0, {"register": true})
	_it(p, "stove", w * .5, 11.0, 5.0, .7, 0)
	_sp(p, "work", w * .5 - 1.5, 9.3, 0); _sp(p, "work", w * .5 + 2, 9.3, 0)
	var n := int((w - 7.0) / 1.1)
	for i in n:
		var u := w * .5 - (n - 1) * .55 + i * 1.1
		_it(p, "stool", u, 7.3, .4, .4)
		_sp(p, "seat", u, 7.3, 2)
	for i in 4:
		for side in 2:
			var u := 1.6 if side == 0 else w - 1.6
			if i > 1 and side == 1: continue
			_it(p, "booth", u, 1.7 + i * 1.75, 1.9, 1.6)
			_sp(p, "seat", u - .55, 1.7 + i * 1.75, 1); _sp(p, "seat", u + .55, 1.7 + i * 1.75, 3)
	_it(p, "jukebox", w - 1.0, 5.6, .9, .6, 3)
	_it(p, "phone", w - .3, 7.2, .3, .3, 3)
	_sp(p, "queue", w * .5, 6.0, 2)
	_back(p, w, 12.0)

static func _bar(p: Dictionary, w: float, kind: String) -> void:
	p.lit = "neon"; p.floor = "wood"; p.glass = false
	_it(p, "counter", 2.7, 6.0, .7, 7.0, 1, {"register": true})
	_it(p, "bottles", .4, 6.0, .4, 6.5, 1)
	_sp(p, "work", 1.5, 5.0, 1); _sp(p, "work", 1.5, 7.4, 1)
	for i in 6:
		_it(p, "stool", 3.5, 3.4 + i * 1.05, .4, .4); _sp(p, "seat", 3.5, 3.4 + i * 1.05, 3)
	if kind == "club":
		_it(p, "dancefloor", w * .5 + 2.0, 6.6, 7.0, 6.0)
		for i in 12: _sp(p, "dance", w * .5 - .6 + (i % 4) * 1.7, 4.6 + (i / 4) * 1.9, float(i % 4))
		_it(p, "speaker", w - .9, 10.2, .9, .8); _it(p, "speaker", w - 6.0, 10.6, .9, .8)
	else:
		_it(p, "pool", w * .5 + 2.6, 4.6, 1.5, 2.6)
		_sp(p, "wander", w * .5 + 1.2, 4.6, 1); _sp(p, "wander", w * .5 + 4.2, 3.6, 3)
		for i in 3:
			_it(p, "table", w * .5 - 1.0 + i * 3.0, 9.2, .8, .8)
			_sp(p, "seat", w * .5 - 1.7 + i * 3.0, 9.2, 1); _sp(p, "seat", w * .5 - .3 + i * 3.0, 9.2, 3)
		_it(p, "jukebox", w - .7, 7.4, .9, .6, 3)
	_it(p, "phone", w - .3, 1.8, .3, .3, 3)
	_back(p, w)

static func _hotel(p: Dictionary, w: float) -> void:
	p.floor = "terrazzo"
	_it(p, "counter", w * .5 + 3.0, 9.2, 4.0, .8, 0, {"register": true})
	_it(p, "keys", w * .5 + 3.0, 11.3, 3.0, .15)
	_sp(p, "work", w * .5 + 3.0, 10.3, 0); _sp(p, "queue", w * .5 + 3.0, 8.0, 2)
	for i in 2:
		var u := 3.0 if i == 0 else w - 3.0
		_it(p, "rug", u, 4.6, 3.4, 3.8)
		_it(p, "sofa", u, 6.2, 2.1, .85, 0); _it(p, "sofa", u, 3.0, 2.1, .85, 2); _it(p, "lowtable", u, 4.6, 1.0, .6)
		_sp(p, "seat", u - .5, 6.0, 0); _sp(p, "seat", u + .5, 6.0, 0); _sp(p, "seat", u, 3.2, 2)
	_it(p, "plant", .8, 1.0, .6, .6); _it(p, "plant", w - .8, 1.0, .6, .6); _it(p, "plant", w - .9, 9.0, .6, .6)
	_it(p, "phone", w - .3, 7.9, .3, .3, 3)
	_wall(p, 0, 11.5, w, 11.5, 2.6, "")
	_it(p, "elevator", 2.6, 14.6, 1.6, .3)
	_sp(p, "upstairs", 2.6, 13.6, 2); _sp(p, "staff", w * .6, 13.2, 0)
	_it(p, "vending", w - 1.0, 12.4, .9, .8)

## Ground floor of an apartment house: a corridor with three real homes on each side.
static func _laundry(p: Dictionary, w: float) -> void:
	p.lit = "fluoro"
	for i in int((w - 4.2) / .85): _it(p, "washer", 3.2 + i * .85, 10.9, .7, .7)
	for i in 5: _it(p, "washer", .6, 3.4 + i * .85, .7, .7, 1, {"dryer": true})
	_it(p, "table", w * .5, 6.4, 3.4, 1.0); _it(p, "bench", w - .7, 5.0, .5, 3.0, 3)
	for i in 3: _sp(p, "seat", w - .75, 4.0 + i, 3); _sp(p, "browse", 3.0 + i * 3.0, 9.9, 2)
	_sp(p, "browse", 1.6, 5.0, 3); _sp(p, "work", w * .5, 5.4, 2)
	_it(p, "phone", w - .3, 1.8, .3, .3, 3)
	_back(p, w)

static func _barber(p: Dictionary, w: float) -> void:
	for i in 4:
		_it(p, "barberchair", 1.9, 2.6 + i * 2.1, .7, .8, 1); _it(p, "mirror", .12, 2.6 + i * 2.1, .1, 1.3, 1)
		_sp(p, "seat", 1.9, 2.6 + i * 2.1, 3)
	_sp(p, "work", 2.9, 3.2, 3); _sp(p, "work", 2.9, 5.3, 3)
	_it(p, "bench", w - .7, 4.0, .5, 3.6, 3)
	for i in 3: _sp(p, "seat", w - .75, 2.9 + i * 1.1, 3)
	_it(p, "counter", w * .6, 9.4, 2.4, .7, 0, {"register": true}); _sp(p, "queue", w * .6, 8.2, 2)
	_it(p, "phone", w - .3, 7.4, .3, .3, 3)
	_back(p, w)

static func _shop(p: Dictionary, w: float, kind: String) -> void:
	p.lit = "fluoro" if kind in ["pharmacy", "hardware"] else "warm"
	p.floor = {"thrift": "carpet", "pawn": "carpet", "hardware": "concrete", "pharmacy": "tile", "records": "wood", "electronics": "carpet", "books": "wood"}[kind]
	var rack: String = {"thrift": "clothes", "pawn": "cabinet", "hardware": "gondola", "pharmacy": "gondola", "records": "bins", "electronics": "cabinet", "books": "gondola"}[kind]
	for i in 3:
		_it(p, rack, w * .5 - 4.0 + i * 3.4, 5.0, 1.0, 4.2, 1, {"goods": true})
		_sp(p, "browse", w * .5 - 2.4 + i * 3.4, 4.0, 3); _sp(p, "browse", w * .5 - 2.4 + i * 3.4, 6.2, 1)
	_it(p, "counter", w * .5 + 1.0, 9.2, 5.0, .8, 0, {"register": true, "glass": kind == "pawn"})
	_sp(p, "work", w * .5 + .5, 10.3, 0); _sp(p, "queue", w * .5 + .5, 8.1, 2)
	_it(p, "shelf", .4, 5.5, .5, 7.0, 1, {"goods": true})
	_it(p, "phone", w - .3, 1.8, .3, .3, 3)
	_back(p, w)

static func _office(p: Dictionary, w: float, kind: String) -> void:
	p.lit = "fluoro"
	_it(p, "counter", w * .5, 4.6, w - 7.0, .8, 0)
	_sp(p, "work", w * .5 - 1.5, 5.7, 0); _sp(p, "queue", w * .5, 3.4, 2)
	_it(p, "bench", 1.0, 2.4, .5, 2.6, 1); _sp(p, "seat", 1.05, 1.8, 1); _sp(p, "seat", 1.05, 3.0, 1)
	for i in 3:
		if kind == "clinic":
			_it(p, "bed", 3.0 + i * 4.6, 9.4, 1.0, 2.0, 0, {"cot": true}); _sp(p, "ward", 3.0 + i * 4.6, 9.4, 0)
		else:
			_it(p, "desk", 3.0 + i * 4.6, 8.6, 1.6, .8); _it(p, "chair", 3.0 + i * 4.6, 9.4, .45, .45)
		_sp(p, "work", 3.0 + i * 4.6 + (1.3 if kind == "clinic" else 0.0), 9.4, 0)
	_it(p, "cabinet", w - .5, 9.0, .6, 3.0, 3)
	if kind == "police":
		_it(p, "caseboard", w * .5, 11.38, 3.0, .08); _it(p, "poster", 3.0, .15, 1.0, .05, 2)
	_it(p, "phone", w - .3, 2.0, .3, .3, 3)
	_back(p, w)

static func _bank(p: Dictionary, w: float) -> void:
	p.lit = "fluoro"; p.floor = "terrazzo"
	_it(p, "counter", w * .5, 7.8, w - 6.0, .8, 0)
	for i in 4: _sp(p, "work", w * .5 - 4.0 + i * 2.6, 8.9, 0); _sp(p, "queue", w * .5 - 4.0 + i * 2.6, 6.7, 2)
	_it(p, "table", w * .5, 3.4, 2.0, .6); _it(p, "sofa", 1.2, 3.2, .85, 2.0, 1); _sp(p, "seat", 1.3, 2.8, 1); _it(p, "plant", w - .8, 1.0, .7, .7); _it(p, "plant", .8, 1.0, .7, .7)
	_it(p, "desk", w - 2.6, 3.6, 1.6, .8); _it(p, "chair", w - 2.6, 4.4, .45, .45); _sp(p, "work", w - 2.6, 4.45, 0)
	_back(p, w)

static func _depot(p: Dictionary, w: float) -> void:
	p.lit = "fluoro"; p.floor = "terrazzo"
	for i in 3:
		for k in 2: _it(p, "bench", 4.6 + i * 5.2, 3.2 + k * 2.8, 2.8, .5, 0 if k == 0 else 2); for q: float in [-.8, .1, .9]: _sp(p, "seat", 4.6 + i * 5.2 + q, 3.15 + k * 2.85, 0 if k == 0 else 2)
	_it(p, "counter", w * .5, 9.4, 7.0, .8, 0, {"register": true}); _sp(p, "work", w * .5 - 1.0, 10.4, 0); _sp(p, "work", w * .5 + 1.6, 10.4, 0); _sp(p, "queue", w * .5 - 1.0, 8.2, 2); _sp(p, "queue", w * .5 + 1.6, 8.2, 2)
	_it(p, "vending", .6, 6.0, .9, .9, 1); _it(p, "vending", .6, 7.2, .9, .9, 1); _it(p, "phone", w - .3, 2.4, .3, .3, 3); _it(p, "phone", w - .3, 3.6, .3, .3, 3); _it(p, "lockers", w - .35, 7.4, .5, 3.4, 3)
	_back(p, w)

static func _church(p: Dictionary, w: float) -> void:
	p.glass = false; p.floor = "wood"; p.lit = "church"
	for i in 5:
		for e: float in [-1.0, 1.0]: _it(p, "pew", w * .5 + e * 3.3, 3.0 + i * 1.5, 4.0, .5, 2); for q: float in [-1.2, 0.0, 1.2]: _sp(p, "pew", w * .5 + e * 3.3 + q, 3.0 + i * 1.5, 2)
	_it(p, "altar", w * .5, 12.4, 2.4, .9); _it(p, "lectern", w * .5 + 2.8, 11.6, .6, .5); _sp(p, "work", w * .5 + 2.8, 12.4, 0)
	for u: float in [1.0, w - 1.0]: _it(p, "candles", u, 12.6, 1.0, .5)

static func _garage(p: Dictionary, w: float) -> void:
	p.lit = "fluoro"; p.floor = "concrete"
	_it(p, "carlift", 4.6, 6.0, 2.2, 4.8); _it(p, "carlift", 9.4, 6.0, 2.2, 4.8)
	_it(p, "bench", .6, 6.0, .7, 5.0, 1); _it(p, "toolchest", 7.0, 10.8, 1.2, .6); _it(p, "tires", w - 1.0, 8.6, 1.2, 1.6)
	_it(p, "counter", w - 2.6, 4.0, 2.6, .8, 0, {"register": true}); _sp(p, "work", w - 2.6, 5.0, 0); _sp(p, "queue", w - 2.6, 3.0, 2); _sp(p, "work", 7.0, 6.4, 1); _sp(p, "work", 7.0, 8.6, 3)
	_back(p, w)

static func _warehouse(p: Dictionary, w: float) -> void:
	p.glass = false; p.lit = "fluoro"; p.floor = "concrete"
	for i in 3:
		for k in 2: _it(p, "pallet", 4.0 + i * 5.4, 4.2 + k * 4.2, 2.2, 1.8); _sp(p, "work", 6.6 + i * 5.0, 4.0 + k * 4.2, 1 + 2 * (k % 2))
	_it(p, "desk", 2.0, 1.2, 1.4, .7); _sp(p, "work", 2.0, 2.0, 2); _back(p, w)

static func _gym(p: Dictionary, w: float) -> void:
	p.lit = "fluoro"; p.floor = "wood"
	_it(p, "ring", w * .5 + 1.6, 7.0, 5.0, 5.0); _it(p, "bag", 2.0, 4.0, .4, .4); _it(p, "bag", 2.0, 6.4, .4, .4); _it(p, "weights", 1.2, 9.2, .5, 1.4, 1)
	_it(p, "bench", w - 2.0, 1.9, 2.6, .5, 0); _sp(p, "seat", w - 2.4, 1.9, 0); _sp(p, "browse", 2.9, 4.0, 3); _sp(p, "browse", 2.9, 6.4, 3); _it(p, "desk", w - 1.6, 10.6, 1.4, .7); _sp(p, "work", w - 3.0, 10.6, 3); _sp(p, "queue", 4.0, 1.6, 2)
	_back(p, w)
