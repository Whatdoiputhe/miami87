class_name CityMap
## The city as pure data and queries: who faces which road, where a person can walk, what blocks a sound or a look.
## +X is east (the ocean), -Z is north. Units are metres. The lots themselves are in CityData.

const AVENUES := CityData.AVENUES
const STREETS := CityData.STREETS
const STREET_W := 9.0
const WALK := 3.5
const NORTH := -228.0   ## the mainland: the rail yard fence, the foot of the expressway, the airport fence
const SOUTH := 548.0
const WEST := -1171.0
const BEACH_N := -121.0  ## the Beach: the canal, and the harbour cut
const BEACH_S := 474.0
const EAST := 164.0
const BEACH_X := 106.0
const WATER_X := 158.0
const DOOR := 1.0        ## width of an inner door

var buildings: Array[Dictionary] = []
var lamps: Array[Vector3] = []
var props: Array = []      ## [kind, position, yaw]
var payphones: Array[Dictionary] = []
var benches: Array[Dictionary] = []
var leans: Array[Dictionary] = []   ## stretches of shop wall with nothing in the way, and which way is out
var beach_spots: Array[Vector3] = []
var dumpsters: Array[Vector3] = []
var domino: Array[Dictionary] = []   ## tables in the park on Calle Ocho
var graph := AStar2D.new()
var by_kind := {}
var curtains := func(_b: Dictionary, o: Dictionary) -> bool: return o.habit > .5  ## open or drawn: the simulation says
var by_area := {}
var _cells := {}           ## buildings by 40 m square
var _edges := {}           ## walking lines by 10 m square, for keeping things out of people's way
var _lamp_cells := {}
var _grids := {}
var _middles := {}
var _node_ids := {}

## first: 0 builds the city; anything else is an empty map to put lots on, numbered from there.
var first := 0
var sketch := false        ## only the outsides matter: no floor plans
func _init(first_ := 0) -> void:
	first = first_; if first > 0: return
	_make_buildings()
	_make_landings()
	_make_uppers()
	_make_graph()
	_make_furniture()

## --- roads ---
static func ave(name: String) -> Dictionary:
	for a in AVENUES: if a.name == name: return a
	return {}

## Avenues crossed by a street, west to east.
static func crossed(s: Dictionary) -> Array:
	var o := []
	for i in AVENUES.size(): if AVENUES[i].x > s.x0 - .5 and AVENUES[i].x < s.x1 + .5 and s.z > AVENUES[i].z0 and s.z < AVENUES[i].z1: o.append(i)
	o.sort_custom(func(a: int, b: int) -> bool: return AVENUES[a].x < AVENUES[b].x)
	return o

## Junctions and the road between them, shared by traffic and patrol cars.
static var _roads := {}
static func roads() -> Dictionary:
	if not _roads.is_empty(): return _roads
	var nodes := []; var ids := {}; var spans := []; var star := AStar2D.new()
	var node := func(a: int, z: float) -> int:
		var k := Vector2i(a, int(z))
		if not ids.has(k): ids[k] = nodes.size(); star.add_point(nodes.size(), Vector2(AVENUES[a].x, z)); nodes.append({"ave": a, "x": AVENUES[a].x, "z": z, "w": AVENUES[a].w})
		return ids[k]
	for s in STREETS: for a: int in crossed(s): node.call(a, s.z)
	for a in AVENUES.size():
		var on := []; for i in nodes.size(): if nodes[i].ave == a: on.append(i)
		on.sort_custom(func(x: int, y: int) -> bool: return nodes[x].z < nodes[y].z)
		for i in on.size() - 1:
			var from: int = on[i]; var to: int = on[i + 1]
			spans.append({"axis": 0, "line": AVENUES[a].x, "from": from, "to": to, "p": nodes[from].z, "q": nodes[to].z, "lanes": AVENUES[a].lanes, "speed": AVENUES[a].speed, "name": AVENUES[a].name})
			star.connect_points(from, to)
	for s in STREETS:
		var on := crossed(s)
		for i in on.size() - 1:
			var from: int = node.call(on[i], s.z); var to: int = node.call(on[i + 1], s.z)
			spans.append({"axis": 1, "line": s.z, "from": from, "to": to, "p": nodes[from].x, "q": nodes[to].x, "lanes": 1, "speed": 15.0 if s.has("bridge") else 9.0, "name": s.name})
			star.connect_points(from, to)
	_roads = {"nodes": nodes, "spans": spans, "star": star}
	return _roads

## Nearest point on any road, and which stretch it is on.
static func on_road(p: Vector3) -> Dictionary:
	p = ground(p)
	var best := {}; var bd := 1e9
	for s: Dictionary in roads().spans:
		var q := Vector3(s.line, 0, clampf(p.z, s.p, s.q)) if s.axis == 0 else Vector3(clampf(p.x, s.p, s.q), 0, s.line)
		var d := Vector2(q.x - p.x, q.z - p.z).length()
		if d < bd: bd = d; best = {"pos": q, "span": s, "d": d}
	return best

## Corners to drive through, kept to the right-hand side.
static func drive(a: Vector3, b: Vector3) -> Array:
	var f := on_road(a); var t := on_road(b); var star: AStar2D = roads().star; var pts := [f.pos]
	if f.span != t.span:
		var best := []; var bd := 1e9
		for i: int in [f.span.from, f.span.to]:
			for k: int in [t.span.from, t.span.to]:
				if i < 0 or k < 0: continue
				var path := star.get_point_path(i, k); var line := []; for v in path: line.append(Vector3(v.x, 0, v.y))
				var d: float = f.pos.distance_to(line[0]) + t.pos.distance_to(line[-1]); for n in line.size() - 1: d += line[n].distance_to(line[n + 1])
				if d < bd: bd = d; best = line
		pts.append_array(best)
	pts.append(t.pos)
	var clean := [pts[0]]
	for v: Vector3 in pts.slice(1): if v.distance_to(clean[-1]) > .5: clean.append(v)
	var out := []
	for i in range(1, clean.size()):
		var d: Vector3 = (clean[i] - clean[i - 1]).normalized(); var off := Vector3(-d.z, 0, d.x) * 1.9
		if i + 1 < clean.size():
			var e: Vector3 = (clean[i + 1] - clean[i]).normalized()
			if absf(d.dot(e)) < .5: off += Vector3(-e.z, 0, e.x) * 1.9
		out.append(clean[i] + off)
	if out.is_empty(): out.append(f.pos + (Vector3(1.9, 0, 0) if f.span.axis == 0 else Vector3(0, 0, 1.9)))
	return out

const LANE := 3.0  ## half the width of an alley: a truck, and somebody flat against the wall
static func alley_x(i: int) -> float: return CityData.ALLEYS[i].x

static func in_water(x: float, z: float, grow := 0.0) -> bool:
	for r: Rect2 in CityData.WATER: if r.grow(grow).has_point(Vector2(x, z)): return true
	return false

static func area_at(p: Vector3) -> String:
	p = ground(p)
	for a: Array in CityData.AREAS: if p.x >= a[1] and p.x < a[2] and p.z >= a[3] and p.z < a[4]: return a[0]
	return "South Beach"

static func mainland(p: Vector3) -> bool: return ground(p).x < -520.0

## What is underfoot, before anything is drawn: road, bridge, alley, lot, walk, grass, sand, water, dirt.
## Where the water is within reach of someone standing here, or INF.
static func water_by(p: Vector3, reach := 3.4) -> Vector3:
	for k in [1.2, 2.2, reach]: for i in 16: var q := p + Vector3(sin(i * TAU / 16.0), 0, cos(i * TAU / 16.0)) * float(k); if kind_at(q.x, q.z) == "water": return q
	return Vector3.INF

## Where the current leaves something: along the same shore, a little way up or down.
static func ashore(p: Vector3, along: float) -> Vector3:
	if p.x > 60.0: return Vector3(WATER_X - 3.0, 0, clampf(p.z + along, BEACH_N + 20.0, BEACH_S - 20.0))
	var river := p.x < CityData.SHORE_W + 6.0
	for tries in 6:
		var o := (Vector3(p.x + along, 0, p.z) if river else Vector3(p.x, 0, p.z + along)) if tries < 5 else p; along *= .5
		for r in range(1, 60):
			for i in 12:
				var q := o + Vector3(sin(i * TAU / 12.0), 0, cos(i * TAU / 12.0)) * r * 1.5
				if kind_at(q.x, q.z) not in ["water", "bridge", "span", "road"] and q.x > WEST and q.z > NORTH and q.z < SOUTH: return q
	return p

static func kind_at(x: float, z: float) -> String:
	if x > 2000.0: return "lot"
	for a in AVENUES:
		if absf(x - a.x) < a.w * .5 and z > a.z0 and z < a.z1: return "bridge" if in_water(x, z) else "road"
		if absf(x - a.x) < a.w * .5 + WALK and z > a.z0 and z < a.z1 and in_water(x, z): return "span"
	for s in STREETS:
		if x > s.x0 and x < s.x1:
			if absf(z - s.z) < STREET_W * .5: return "bridge" if in_water(x, z) else "road"
			if absf(z - s.z) < STREET_W * .5 + WALK and in_water(x, z): return "span"
	if in_water(x, z): return "water"
	if x < -520.0 and (z < NORTH or z > SOUTH or x < WEST): return "yard" if z < NORTH else "verge"
	if x > -396.0 and z > 448.0 and x < 106.0: return "walk" if absf(z - 471.0) < 2.0 or absf(x - 96.0) < 1.6 or absf(x + 75.0) < 1.6 else "grass"  # the park at the point
	if x > 106.0: return "sand"
	if x > 89.0: return "walk" if absf(x - 96.0) < 1.6 else "grass"
	for i in CityData.ALLEYS.size():
		var l: Dictionary = CityData.ALLEYS[i]
		if absf(x - l.x) < LANE and z > l.z0 and z < l.z1: return "alley"
	for l: Dictionary in CityData.CROSS: if absf(z - l.z) < LANE and x > l.x0 and x < l.x1: return "alley"
	if absf(x - CityData.RAIL_X) < 11.0: return "dirt"
	if x > -682.0 + 3.5 and x < -640.0 and z < 236.0: return "walk" if absf(x + 661.0) < 1.6 or x > -646.0 else "grass"
	if z > 228.0 and z < 241.0 and x < -640.0: return "quay"
	for a in AVENUES: if absf(x - a.x) < a.w * .5 + WALK and z > a.z0 - WALK and z < a.z1 + WALK: return "walk"
	for s in STREETS: if absf(z - s.z) < STREET_W * .5 + WALK and x > s.x0 - 10.5 and x < s.x1 + 6.0: return "walk"
	return "lot"

## --- buildings ---
const PAINT := {"walkup": ["dcd8c2", "cdd6c4", "e2c3ae", "d8b8a8"], "court": ["e4bdb4", "d8c0a4", "cfe0d2", "e8d8b0"], "gallery": ["d6d2c0", "bccad0", "c8d4c0", "e0d0b0"], "motel": ["cfe0dc", "e6d2b0"], "rooming": ["b8ac94", "a8b0a4", "c0b4a0", "b4a494"],
	"bungalow": ["e6dcc0", "cfdcd4", "e8cdb8", "d0d4dc", "dcd0b0", "c8d8c0"], "spanish": ["f0e4cc", "eacfb0", "e8c8b0", "f2ead8"], "block": ["d8e0d8", "f0dcb8", "c8d8e0", "e8c8bc", "e0dcc8"], "shotgun": ["c8c0a8", "9cb0a8", "b8a890", "a8b4bc", "c4a898", "d0c8b4"],
	"duplex": ["d4ccb4", "b8c4b8", "d0b8a4", "c4c8cc"], "rows": ["c4b8a4", "b4b8b0"], "tower": ["ded8cc"]}

func _make_buildings() -> void:
	for a in 3:  # the old Beach, four lots to a block
		for side: float in [-1.0, 1.0]:
			var key: String = [["wash_w", "wash_e"], ["collins_w", "collins_e"], ["ocean", ""]][a][int(side > 0.0)]
			if key == "": continue
			for block in 3:
				var z0: float = block * 110.0 + STREET_W * .5 + WALK; var cell := (110.0 - STREET_W - WALK * 2.0) / 4.0
				for i in 4:
					var lot: Array = CityData.LOTS[key][block * 4 + i]
					_lot(AVENUES[a], true, side, z0 + i * cell + (0.0 if i == 0 else .9), z0 + (i + 1) * cell - (0.0 if i == 3 else .9), lot, 36.0, key == "ocean"); if i == (3 if side > 0.0 else 0): buildings[-1].ends = Vector2i(0, 1)
	for s: Dictionary in CityData.STRIPS:
		var road := ave(s.on); var along := true
		if road.is_empty(): along = false; for q in STREETS: if q.name == s.on: road = q
		var lots := []; var used := 0.0; var room: float = s.b - s.a
		for l: Variant in s.lots:
			var q: Array = l if l is Array else ["", "apts", 0, "", "ffd27a", l]
			var w: float = q[6] if q.size() > 6 else Homes.STYLE[q[5]].lot
			if used + w > room + .1: push_warning("no room for %s on %s" % [q[0] if q[0] != "" else q[5], s.on]); continue
			used += w; lots.append([q, w])
		var pad: float = (room - used) / lots.size(); var at: float = s.a
		for l: Array in lots:
			var wide: float = l[1] + pad
			_lot(road, along, s.side, at + .45, at + wide - .45, l[0], s.get("depth", 36.0), false); if is_same(l, lots[-1 if s.side > 0 else 0]): buildings[-1].ends = Vector2i(0, 1)
			at += wide
	var seen := {}
	for b in buildings:
		var n: int = b.number
		while seen.has("%d %s" % [n, b.road]): n += 2
		seen["%d %s" % [n, b.road]] = true; b.address = "%d %s" % [n, b.road]
		if b.name == "": b.name = b.address

## One floor of every tower is really there. Two places cannot share a spot on the map, so the floors stand in a row far
## off to the east of it; the elevator joins each to its lobby, and to the street whatever happens there happens at the tower.
const UP_X := 3000.0
static var _under: Array[Vector3] = []  ## the sidewalk below each floor
static func aloft(p: Vector3) -> bool: return p.x > 2000.0
static func ground(p: Vector3) -> Vector3:
	if p.x < 2000.0: return p
	var i := floori((p.x - UP_X + 30.0) / 80.0); return _under[i] if i >= 0 and i < _under.size() else p
## Walking distance: a ride in an elevator is not one.
static func leg(a: Vector3, b: Vector3) -> float: return 0.0 if aloft(a) != aloft(b) else a.distance_to(b)

func _make_landings() -> void:
	_under.clear()
	for t: Dictionary in buildings.filter(func(q: Dictionary) -> bool: return q.style == "tower"):
		var id := buildings.size(); var st: Dictionary = Homes.STYLE.landing; var floor_ := 3 + id * 5 % (int(t.floors) - 4); var x := UP_X + _under.size() * 80.0
		var b := {"id": id, "name": "%s, %d%s floor" % [t.name, floor_, "th" if floor_ in [11, 12, 13] else ["th", "st", "nd", "rd", "th", "th", "th", "th", "th", "th"][floor_ % 10]], "kind": "apts", "style": "landing", "floors": 1, "level": 0, "base": 0.0, "nth": floor_, "tint": t.tint, "neon": t.neon, "out": Vector3(0, 0, 1), "uu": Vector3(1, 0, 0), "corner": Vector3(x, 0, 0),
			"width": st.w, "depth": st.d, "setback": 0.0, "lot": Vector2(0, st.w), "along": false, "road": t.road, "deep": st.d, "face": t.face, "north": t.north, "rect": Rect2(x, -st.d, st.w, st.d), "room": st.w, "off": 0.0, "origin": Vector3(x, 0, 0), "area": t.area, "number": t.number, "address": "%s, no. %d00" % [t.address, floor_], "tower": t.id}
		b.plan = Plans.make("apts", st.w, "landing", st.d, id); b.door = t.door; b.outside = t.outside
		b.doors = [{"u": b.plan.door, "unit": -1, "door": t.door, "outside": t.outside}]; t.landing = id; _under.append(t.outside); buildings.append(b)
		for y in range(floori(-st.d / 40.0), 1): for k in range(floori(x / 40.0), floori((x + st.w) / 40.0) + 1): _cells.get_or_add(Vector2i(k, y), []).append(b)
		by_kind.get_or_add("apts", []).append(id); by_area.get_or_add(b.area, []).append(id)

## The floors over a house with a stair are houses of their own, standing on it: same corner, one storey up. They share its street
## door. foot and head are where the flight that reaches them starts and ends.
func _make_uppers() -> void:
	_ramps.clear(); _slabs.clear()
	for g: Dictionary in buildings.filter(func(q: Dictionary) -> bool: return q.style in Homes.CLIMB and q.floors > 1):
		var under := g; g.uppers = []
		for l in range(1, g.floors):
			var id := buildings.size(); var nth := l + 1
			var b := g.duplicate(); b.erase("uppers"); b.id = id; b.level = l; b.base = Homes.base_of(l); b.nth = nth; b.on = g.id; b.under = under.id; b.floors = 1
			b.name = "%s, %s floor" % [g.name, ["", "", "2nd", "3rd", "4th", "5th"][nth]]; b.address = "%s, no. %d00" % [g.address, nth]
			b.plan = Plans.make("apts", g.width, g.style, g.depth, id, l, g.plan, l == g.floors - 1)
			b.corner = g.corner + g.out * b.plan.front; b.origin = b.corner; b.depth = b.plan.depth if g.style != "walkup" else g.depth; b.corner.y = b.base; b.origin.y = b.base
			var far: Vector3 = b.corner + b.uu * b.width - b.out * b.depth; b.rect = Rect2(minf(b.corner.x, far.x), minf(b.corner.z, far.z), absf(far.x - b.corner.x), absf(far.z - b.corner.z))
			b.doors = [{"u": -99.0, "unit": -1, "door": g.door, "outside": g.outside}]
			var q: Rect2 = under.plan.stair.r; var out: bool = under.plan.stair.out; var y0: float = under.base; var y1: float = b.base
			var foot := Vector2(q.get_center().x, q.position.y) if not out else Vector2(q.position.x, q.get_center().y); var head := Vector2(q.get_center().x, q.end.y) if not out else Vector2(q.end.x, q.get_center().y)
			b.low = local(under, foot.x, foot.y); b.high = local(under, head.x, head.y, y1 - y0); var along: Vector3 = (b.high - b.low) * Vector3(1, 0, 1); along = along.normalized()
			b.foot = b.low - along * .45; b.head = b.high + along * .5
			var ramp := {"a": b.low, "b": b.high, "along": along, "run": q.size.y if not out else q.size.x, "half": (q.size.x if not out else q.size.y) * .5 + .06}
			for x in range(floori((minf(b.low.x, b.high.x) - 1.0) / 40.0), floori((maxf(b.low.x, b.high.x) + 1.0) / 40.0) + 1):
				for z in range(floori((minf(b.low.z, b.high.z) - 1.0) / 40.0), floori((maxf(b.low.z, b.high.z) + 1.0) / 40.0) + 1): _ramps.get_or_add(Vector2i(x, z), []).append(ramp)
			g.uppers.append(b); buildings.append(b); under = b
			for x in range(floori(b.rect.position.x / 40.0), floori(b.rect.end.x / 40.0) + 1):
				for z in range(floori(b.rect.position.y / 40.0), floori(b.rect.end.y / 40.0) + 1): _cells.get_or_add(Vector2i(x, z), []).append(b); _slabs.get_or_add(Vector2i(x, z), []).append(b)
			by_kind.get_or_add("apts", []).append(id); by_area.get_or_add(b.area, []).append(id)

## The number on a door.
static func number(b: Dictionary, unit: int) -> int: return unit + 1 + 100 * int(b.get("nth", 1 if b.style in ["gallery", "motel"] else 0))

## The ground floor of whatever building this is a floor of.
func stack(b: Dictionary) -> int: return b.get("on", b.id)

static var _ramps := {}   ## flights by 40 m square
static var _slabs := {}   ## upper floors, likewise
## What is under a pair of feet at this height, above the ground: a stair or an upper floor. Zero when it is the ground.
static func deck(p: Vector3) -> float:
	var k := Vector2i(floori(p.x / 40.0), floori(p.z / 40.0)); var best := 0.0; var reach := p.y + .55
	for r: Dictionary in _ramps.get(k, []):
		if r.a.y > reach: continue
		var d: Vector3 = p - r.a; var t: float = d.dot(r.along)
		if t < -.03 or t > r.run + .03 or absf(d.x * r.along.z - d.z * r.along.x) > r.half: continue
		var y := lerpf(r.a.y, r.b.y, clampf(t / r.run, 0.0, 1.0)); if y <= reach and y > best: best = y
	if p.y < 2.0: return best
	for b: Dictionary in _slabs.get(k, []):
		if b.base > reach or b.base <= best or not (b.rect as Rect2).has_point(Vector2(p.x, p.z)): continue
		var q := to_local(b, p); var hole: Rect2 = b.plan.stair.r
		if hole.grow(-.03).has_point(q): continue
		if q.y < b.plan.front - Homes.DECK and not b.plan.decks.any(func(r: Rect2) -> bool: return r.has_point(q)): continue
		best = b.base
	return best

## Between two floors, on a flight.
static func on_stair(p: Vector3) -> bool: return p.y > .1 and p.y < 12.0 and (p.y < 3.3 or fposmod(p.y - 3.4, 3.1) > .1 and fposmod(p.y - 3.4, 3.1) < 3.0)

## The floor somebody's eyes are over.
static func under(eye: Vector3) -> Vector3: return Vector3(eye.x, 0.0 if eye.y < 3.4 else Homes.base_of(int((eye.y - 3.4) / 3.1) + 1), eye.z)
## Under a roof, and not only within the walls: a court and a walkway are outdoors.
func indoors(p: Vector3) -> bool: return building_at(p) >= 0 and not open_air(p)
static func flat(p: Vector3) -> Vector3: return Vector3(p.x, deck(p), p.z)

## In front of the elevator: upstairs, and in the lobby.
func lift(b: Dictionary) -> Vector3: return local(b, b.plan.door, .9)
func lobby_lift(b: Dictionary) -> Vector3: var t := buildings[b.tower]; return local(t, t.plan.door + (1.1 if b.id % 2 == 0 else -1.1), 10.7)

func _lot(road: Dictionary, along: bool, side: float, a: float, z: float, lot: Array, deep: float, ocean: bool) -> void:
	var id := buildings.size() + first; var style: String = lot[5] if lot.size() > 5 else ""; var home: Dictionary = Homes.STYLE.get(style, {})
	var mid := (a + z) * .5; var line: float = (road.x + side * (road.w * .5 + WALK)) if along else (road.z + side * (STREET_W * .5 + WALK))
	var width: float = minf(z - a, home.w) if home else z - a; var lane := false
	if along: for l: Dictionary in CityData.ALLEYS: if mid > l.z0 and mid < l.z1 and (l.x - line) * side > 0.0 and absf(l.x - line) < 60.0: deep = absf(l.x - line) - LANE; lane = true  # back to the alley
	if not along: for l: Dictionary in CityData.CROSS: if mid > l.x0 and mid < l.x1 and (l.z - line) * side > 0.0 and absf(l.z - line) < 60.0: deep = absf(l.z - line) - LANE; lane = true
	var setback: float = home.set if home else 2.6 if ocean else 5.0 if lot[1] in ["church"] else 13.0 if lot[1] == "gas" else 6.0 if lot[1] in ["garage", "bank"] and lot[2] < 12 else 0.0
	if ocean and home: setback = 2.6
	var depth: float = minf(deep - setback, home.d) if home else minf(deep - setback, 15.4 if lot[1] == "gas" else 27.0 if lot[1] == "church" or not lane else deep - setback - [.05, 3.8, .05, .05, 5.2][id % 5])
	var f := line + side * setback; var c := mid if home.is_empty() or home.w < z - a - 6.0 else mid
	var out := Vector3(-side, 0, 0) if along else Vector3(0, 0, -side); var u := Vector3.UP.cross(out)
	var corner := Vector3(f, 0, c) if along else Vector3(c, 0, f); corner -= u * width * .5
	var b := {"id": id, "name": lot[0], "kind": lot[1], "style": style, "floors": lot[2] if int(lot[2]) > 0 else home.f, "tint": lot[3], "neon": lot[4], "out": out, "uu": u, "corner": corner, "width": width, "depth": depth, "setback": setback, "ends": Vector2i.ZERO, "lot": Vector2(a, z), "along": along, "road": road.name, "deep": deep}
	if b.tint == "": b.tint = PAINT[style][id % PAINT[style].size()]
	if style in ["bungalow", "spanish"] and id % 5 == 0 and style == "bungalow": b.floors = 1
	if style == "spanish" and id % 3 == 0: b.floors = 1
	b.lane = lane; b.face = -side; b.north = road.z0 if along and road.has("z0") else 0.0
	var far := corner + u * width - out * depth
	b.rect = Rect2(minf(corner.x, far.x), minf(corner.z, far.z), absf(far.x - corner.x), absf(far.z - corner.z))
	# Shops fill part of the lot; the rest is the shuttered unit next door.
	b.room = width if home else minf(width, Plans.ROOM.get(lot[1], 99.0))
	b.off = (width - b.room) * [.12, .5, .88][id % 3]
	b.origin = corner + u * b.off
	b.base = 0.0; b.level = 0
	b.plan = Plans.make(lot[1], b.room, style, depth, id, 0, {}, b.floors < 2 or first > 0 or not style in Homes.CLIMB) if not sketch or style == "court" else {"glass": style == "" and lot[1] not in ["warehouse", "garage", "church"], "door": b.room * .5, "open": []}
	b.door = local(b, b.plan.door, 0.0); b.outside = local(b, b.plan.door, -setback - WALK * .5)
	b.doors = []
	for d: Dictionary in b.plan.get("doors", [{"u": b.plan.door, "unit": -1}]): b.doors.append({"u": d.u, "unit": d.unit, "door": local(b, d.u, 0.0), "outside": local(b, d.u, -setback - WALK * .5)})
	var centre: Vector3 = local(b, b.room * .5, depth * .5); b.area = area_at(centre)
	var n := 0
	if along: n = int((1210.0 - centre.z) * 100.0 / 110.0) if centre.x > -520.0 else int(absf(110.0 - centre.z) * 7.0) + 20
	else: n = int(absf(-800.0 - centre.x) * 6.0) + 100
	b.number = n / 2 * 2 + int(side > 0.0); b.address = ""
	buildings.append(b)
	for x in range(floori(b.rect.position.x / 40.0), floori(b.rect.end.x / 40.0) + 1):
		for y in range(floori(b.rect.position.y / 40.0), floori(b.rect.end.y / 40.0) + 1): _cells.get_or_add(Vector2i(x, y), []).append(b)
	by_kind.get_or_add(b.kind, []).append(id); by_area.get_or_add(b.area, []).append(id)

## Building-local floor plan coordinates to world: u along the front, v inward.
static func local(b: Dictionary, u: float, v: float, y := 0.0) -> Vector3:
	var p: Vector3 = b.origin + b.uu * u - b.out * v; p.y = b.get("base", 0.0) + y; return p

static func to_local(b: Dictionary, p: Vector3) -> Vector2:
	var d: Vector3 = p - b.origin
	return Vector2(d.dot(b.uu), -d.dot(b.out))

## Heading (radians about +Y, 0 = facing -Z) for a plan facing given in quarter-turns from "toward the street".
static func heading(b: Dictionary, quarter: float) -> float:
	return atan2(-b.out.x, -b.out.z) + quarter * PI * .5

func named(name: String) -> Dictionary:
	for b in buildings:
		if b.name == name: return b
	return {}

func building_at(p: Vector3) -> int:
	var c: Variant = _cells.get(Vector2i(floori(p.x / 40.0), floori(p.z / 40.0)))
	if c == null: return -1
	var q := Vector2(p.x, p.z); var on := storey(p.y)
	for b: Dictionary in c: if b.level == on and b.rect.has_point(q): return b.id
	return -1

## Which floor feet at this height are on. A stair belongs to the floor below for most of its length.
static func storey(y: float) -> int: return 0 if y < 2.5 else int((y - 2.5) / 3.1) + 1

## In a court or on a lot inside a building's lines: walls around, sky above.
func open_air(p: Vector3) -> bool:
	var i := building_at(p)
	if i < 0: return true
	var o: Array = buildings[i].plan.get("open", []) + buildings[i].plan.get("decks", [])
	if o.is_empty(): return false
	var q := to_local(buildings[i], p)
	for r: Rect2 in o: if r.has_point(q): return true
	return false

func unit_at(b: Dictionary, p: Vector3) -> int:
	if not b.plan.has("units"): return -1
	var q := to_local(b, p)
	for u: Dictionary in b.plan.units: if q.x >= u.u0 and q.x <= u.u1 and q.y >= u.v0 and q.y <= u.v1: return u.id
	return -1

## The way in from the street for somebody headed to this point: motels and row houses have a door each.
func way_in(b: Dictionary, p: Vector3) -> Dictionary:
	if b.doors.size() == 1: return b.doors[0]
	var n := unit_at(b, p)
	for d: Dictionary in b.doors: if d.unit == n: return d
	var q := to_local(b, p); var best: Dictionary = b.doors[0]
	for d: Dictionary in b.doors: if absf(d.u - q.x) < absf(best.u - q.x): best = d
	return best

func spot_pos(b: Dictionary, i: int) -> Vector3:
	var s: Dictionary = b.plan.spots[i]
	return local(b, s.u, s.v)

func street_name_at(p: Vector3) -> String:
	p = ground(p)
	var a: Dictionary = AVENUES[0]; var s: Dictionary = STREETS[0]; var bd := 1e9
	for x in AVENUES: if absf(x.x - p.x) < absf(a.x - p.x): a = x
	if p.x < SHORE + 10.0 and p.x > CityData.SHORE_W - 10.0: return "the Causeway"
	for x in STREETS: if p.x > x.x0 - 30.0 and p.x < x.x1 + 90.0 and absf(x.z - p.z) < bd: bd = absf(x.z - p.z); s = x
	return "%s and %s" % [s.name, a.name]
const SHORE := CityData.SHORE_E

## --- walking graph ---
func _node(p: Vector2) -> int:
	var key := Vector2i(roundi(p.x * 4), roundi(p.y * 4))
	if not _node_ids.has(key):
		_node_ids[key] = graph.get_point_count()
		graph.add_point(_node_ids[key], p)
	return _node_ids[key]

func _join(a: Vector2, b: Vector2) -> void:
	var i := _node(a); var j := _node(b); if i != j: graph.connect_points(i, j)  # however close: two nodes a hand apart and not joined cost somebody two hundred metres

func _chain(pts: Array) -> void:
	for i in pts.size() - 1: _join(pts[i], pts[i + 1])

func _make_graph() -> void:
	var fronts := {}
	for b in buildings:
		if b.has("tower") or b.has("on"): continue
		if b.plan.get("stair", {}).get("out", false): var q: Vector2 = b.plan.stair.r.position; fronts.get_or_add(b.road, []).append(local(b, q.x - .45, -b.setback - WALK * .5))
		for d: Dictionary in b.doors: fronts.get_or_add(b.road, []).append(d.outside)
	var half := STREET_W * .5 + WALK * .5
	for av in AVENUES:
		for side: float in [-1.0, 1.0]:
			var x: float = av.x + side * (av.w * .5 + WALK * .5); var zs: Array[float] = [av.z0 + 6.0, av.z1 - 6.0]
			for s in STREETS:
				if av.x < s.x0 - .5 or av.x > s.x1 + .5 or s.z < av.z0 or s.z > av.z1: continue
				for e: float in [-1.0, 1.0]:
					zs.append(s.z + e * half)
					_join(Vector2(av.x - av.w * .5 - WALK * .5, s.z + e * half), Vector2(av.x + av.w * .5 + WALK * .5, s.z + e * half))
			for l: Dictionary in CityData.CROSS: if av.x > l.x0 - .5 and av.x < l.x1 + .5: zs.append(l.z)
			for p: Vector3 in fronts.get(av.name, []): if absf(p.x - x) < .3: zs.append(p.z)
			zs.sort()
			for i in zs.size() - 1: _join(Vector2(x, zs[i]), Vector2(x, zs[i + 1]))
	for s in STREETS:
		var on := crossed(s)
		for e: float in [-1.0, 1.0]:
			var z: float = s.z + e * half
			for k in range(-1, on.size()):
				var l: float = AVENUES[on[k]].x + AVENUES[on[k]].w * .5 + WALK * .5 if k >= 0 else s.x0 + 5.0
				var r: float = AVENUES[on[k + 1]].x - AVENUES[on[k + 1]].w * .5 - WALK * .5 if k + 1 < on.size() else s.x1
				if k < 0 or k + 1 >= on.size(): continue
				var xs := [l, r]
				for a: Dictionary in CityData.ALLEYS: if a.x > l and a.x < r and s.z >= a.z0 and s.z <= a.z1: xs.append(a.x)
				for p: Vector3 in fronts.get(s.name, []): if absf(p.z - z) < .3 and p.x > l and p.x < r: xs.append(p.x)
				if s.has("bridge"): for q in 8: xs.append(lerpf(l, r, (q + 1) / 9.0))
				xs.sort()
				for i in xs.size() - 1: _join(Vector2(xs[i], z), Vector2(xs[i + 1], z))
	for a: Dictionary in CityData.ALLEYS:  # service lanes behind the buildings
		var zs := []
		for s in STREETS: if s.z >= a.z0 and s.z <= a.z1 and a.x > s.x0 and a.x < s.x1: zs.append(s.z)
		zs.sort()
		for i in zs.size() - 1:
			var z0: float = zs[i] + half; var z1: float = zs[i + 1] - half
			_chain([Vector2(a.x, z0), Vector2(a.x, (z0 + z1) * .5), Vector2(a.x, z1)])
	for l: Dictionary in CityData.CROSS:
		var on := crossed(l)
		for i in on.size() - 1: var a: Dictionary = AVENUES[on[i]]; var z: Dictionary = AVENUES[on[i + 1]]; var l0: float = a.x + a.w * .5 + WALK * .5; var r0: float = z.x - z.w * .5 - WALK * .5; _chain([Vector2(l0, l.z), Vector2((l0 + r0) * .5, l.z), Vector2(r0, l.z)])
	for i in range(-4, 16):  # park path and beach
		var z := i * 30.0; var n := minf(z + 30.0, 471.0)
		_join(Vector2(96, z), Vector2(96, n)); _join(Vector2(96, z), Vector2(118, z)); _join(Vector2(118, z), Vector2(118, n))
	for s in STREETS: if s.x1 > 60.0:
		for e: float in [-1.0, 1.0]: _join(Vector2(80 + 5 + WALK * .5, s.z + e * half), Vector2(96, roundf((s.z + e * half) / 30.0) * 30.0))
	# Bayfront Park, and the quay along the river.
	var path := [Vector2(-661, -215.0), Vector2(-661, -170.0)]; for i in 8: path.append(Vector2(-661, -120.0 + i * 50.0))
	_chain(path); var bx := -690.0 + 7.0 + WALK * .5
	for i in [3, 6, 8]: _join(path[i], Vector2(-644, path[i].y))
	for i: int in [0, 2, 4, 5, 7, 9]:
		var best := Vector2.ZERO; for p in graph.get_point_ids(): var q := graph.get_point_position(p); if absf(q.x - bx) < .3 and absf(q.y - path[i].y) < absf(best.y - path[i].y) + (1e6 if best == Vector2.ZERO else 0.0): best = q
		_join(path[i], best)
	var quay := []; for x: float in [-1154.75, -1106.0, -1056.0 - 1.3, -1000.0, -941.0 - 1.75, -927.25, -868.0, -806.0 - 1.75, -792.25, -745.0, -697.0 - 1.75]: quay.append(Vector2(x, 234.0))
	_chain(quay)
	for i: int in [0, 4, 5, 7, 8, 10]: _join(quay[i], Vector2(quay[i].x, 226.25))
	for id: int in graph.get_point_ids():
		for o: int in graph.get_point_connections(id):
			if o < id: continue
			var a := graph.get_point_position(id); var z := graph.get_point_position(o); var r := Rect2(a, Vector2.ZERO).expand(z).grow(2.0)
			for x in range(floori(r.position.x / 10.0), floori(r.end.x / 10.0) + 1):
				for y in range(floori(r.position.y / 10.0), floori(r.end.y / 10.0) + 1): _edges.get_or_add(Vector2i(x, y), []).append([a, z])

func route(from: Vector3, to: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	var fb := building_at(from); var tb := building_at(to)
	if fb >= 0 and fb != tb and buildings[fb].has("on") and not (tb >= 0 and stack(buildings[tb]) == buildings[fb].on and buildings[tb].level > buildings[fb].level):  # down the stairs first
		var b := buildings[fb]; out.append_array(inside_route(b, from, b.head)); out.append(b.high); out.append(b.low); out.append(b.foot); out.append_array(route(b.foot, to)); return out
	if tb >= 0 and tb != fb and buildings[tb].has("on"):  # and up them last
		var b := buildings[tb]; out.append_array(route(from, b.foot)); out.append(b.low); out.append(b.high); out.append(b.head); out.append_array(inside_route(b, b.head, to)); return out
	if fb >= 0 and fb == tb and way_in(buildings[fb], from) == way_in(buildings[fb], to):
		out.append_array(inside_route(buildings[fb], from, to))
		return out
	if fb >= 0 and buildings[fb].has("tower"):  # down in the elevator, and on from the lobby
		var b := buildings[fb]; out.append_array(inside_route(b, from, lift(b))); out.append(lobby_lift(b)); out.append_array(route(lobby_lift(b), to)); return out
	if tb >= 0 and buildings[tb].has("tower"):
		var b := buildings[tb]; out.append_array(route(from, lobby_lift(b))); out.append(lift(b)); out.append_array(inside_route(b, lift(b), to)); return out
	var start := from; var goal := to; var td := {}
	if fb >= 0:
		var b := buildings[fb]; var d := way_in(b, from)
		out.append_array(inside_route(b, from, local(b, d.u, .6)))
		out.append(local(b, d.u, -.5)); start = d.outside; out.append(start)
	if tb >= 0:
		td = way_in(buildings[tb], to); goal = td.outside
		var b := buildings[tb]; var s2 := Vector2(start.x, start.z)  # already on the front path: straight on, not back to the sidewalk first
		if fb != tb and s2.distance_to(Geometry2D.get_closest_point_to_segment(s2, Vector2(goal.x, goal.z), Vector2(td.door.x, td.door.z))) < 1.3:
			out.append(local(b, td.u, -.5)); out.append(local(b, td.u, .6)); out.append_array(inside_route(b, local(b, td.u, .6), to)); return out
	var a := graph.get_closest_position_in_segment(Vector2(start.x, start.z))
	var ia := graph.get_closest_point(Vector2(start.x, start.z)); var ib := graph.get_closest_point(Vector2(goal.x, goal.z))
	if fb < 0 and a.distance_to(Vector2(start.x, start.z)) < 40.0: out.append(Vector3(a.x, 0, a.y))
	var pts := PackedVector2Array()
	for q in graph.get_point_path(ia, ib): if pts.is_empty() or pts[-1].distance_to(q) > .05: pts.append(q)  # two nodes on one spot would send him back and forth between them
	# Skip a first node that lies behind the walker.
	var skip := 1 if pts.size() > 1 and a.distance_to(pts[1]) < pts[0].distance_to(pts[1]) and Geometry2D.get_closest_point_to_segment(a, pts[0], pts[1]).distance_to(a) < .5 else 0  # and only along the same pavement
	if pts.size() > skip and not out.is_empty(): _square(out, Vector3(pts[skip].x, 0, pts[skip].y))
	for i in range(skip, pts.size()): out.append(Vector3(pts[i].x, 0, pts[i].y))
	if tb >= 0:
		var b := buildings[tb]
		out.append(local(b, td.u, -.5)); out.append(local(b, td.u, .6))
		out.append_array(inside_route(b, local(b, td.u, .6), to))
	else:
		if out.size() > 0: _square(out, goal)
		out.append(goal)
	return out

## Up to where they are going, and then straight over: nobody crosses a road along the length of it.
static func _square(out: PackedVector3Array, goal: Vector3) -> void:
	var l := out[-1]; var m := (l + goal) * .5; if absf(l.x - goal.x) < 3.0 or absf(l.z - goal.z) < 3.0 or kind_at(m.x, m.z) != "road": return
	var c := Vector3(l.x, 0, goal.z) if on_road(m).span.axis == 0 else Vector3(goal.x, 0, l.z); if kind_at(c.x, c.z) != "road": out.append(c)

const CELL := .4
const FLAT := ["rug", "dancefloor", "phone", "mirror", "poster", "keys", "caseboard", "mailboxes", "sconce"]  ## no obstacle

static func walled(walls: Array, a: Vector2, z: Vector2) -> bool:
	for w: Dictionary in walls:
		var hit: Variant = Geometry2D.segment_intersects_segment(a, z, w.a, w.b)
		if hit != null and not in_gap(w, hit): return true
	return false

static var _one: CityMap
## The city itself never changes, so every simulation can share it.
static func shared() -> CityMap:
	if _one == null: _one = CityMap.new()
	return _one

func _grid(b: Dictionary) -> AStarGrid2D:
	if _grids.has(b.id): return _grids[b.id]
	var g := AStarGrid2D.new()
	g.region = Rect2i(0, 0, int(b.room / CELL), int(b.plan.depth / CELL))
	g.cell_size = Vector2(CELL, CELL); g.offset = Vector2(CELL, CELL) * .5
	g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	g.update()
	var w := g.region.size.x; var h := g.region.size.y
	for x in w:
		for y in h:
			var q := Vector2(x + .5, y + .5) * CELL
			if q.x < .35 or q.x > b.room - .35 or q.y < .3 or q.y > b.plan.depth - .3: g.set_point_solid(Vector2i(x, y)); continue
			if b.has("on"):  # no walking on air
				var over := false; for o: Rect2 in b.plan.open + ([Rect2(0, 0, b.width, b.plan.front)] if b.plan.front > 0.0 else []): over = over or o.has_point(q)
				for e: Array in b.plan.get("rails", []): if q.distance_to(Geometry2D.get_closest_point_to_segment(q, e[0], e[1])) < .27: g.set_point_solid(Vector2i(x, y))
				if over and not b.plan.decks.any(func(o: Rect2) -> bool: return o.has_point(q) and q.y > .3): g.set_point_solid(Vector2i(x, y))
	for i: Dictionary in b.plan.items:
		if i.k in FLAT: continue
		for y in range(maxi(0, int((i.v - i.d * .5 - .27) / CELL) - 1), mini(h, int((i.v + i.d * .5 + .27) / CELL) + 2)):  # brushing past the furniture only where there is no better way
			for x in range(maxi(0, int((i.u - i.w * .5 - .27) / CELL) - 1), mini(w, int((i.u + i.w * .5 + .27) / CELL) + 2)):
				if absf((x + .5) * CELL - i.u) < i.w * .5 + .27 and absf((y + .5) * CELL - i.v) < i.d * .5 + .27: g.set_point_weight_scale(Vector2i(x, y), 6.0)
		var hu: float = i.w * .5 + .17; var hv: float = i.d * .5 + .17
		for y in range(maxi(0, int((i.v - hv) / CELL) - 1), mini(h, int((i.v + hv) / CELL) + 2)):
			for x in range(maxi(0, int((i.u - hu) / CELL) - 1), mini(w, int((i.u + hu) / CELL) + 2)):
				if absf((x + .5) * CELL - i.u) < hu and absf((y + .5) * CELL - i.v) < hv: g.set_point_solid(Vector2i(x, y))
	for q: Dictionary in b.plan.walls:
		for y in range(maxi(0, int((minf(q.a.y, q.b.y) - .28) / CELL) - 1), mini(h, int((maxf(q.a.y, q.b.y) + .28) / CELL) + 2)):
			for x in range(maxi(0, int((minf(q.a.x, q.b.x) - .28) / CELL) - 1), mini(w, int((maxf(q.a.x, q.b.x) + .28) / CELL) + 2)):
				var p := Vector2(x + .5, y + .5) * CELL
				if p.distance_to(Geometry2D.get_closest_point_to_segment(p, q.a, q.b)) < .28 and not in_gap(q, p): g.set_point_solid(Vector2i(x, y))
	if b.has("on") and b.plan.front > 0.0:  # the wall behind the walkway, but for the doors in it
		for y in h: for x in w:
			var p := Vector2(x + .5, y + .5) * CELL
			if absf(p.y - b.plan.front) < .3 and not b.plan.units.any(func(u: Dictionary) -> bool: return absf(p.x - u.door.x) < .42): g.set_point_solid(Vector2i(x, y))
	# A pocket nobody can get into (the corner behind a chair) is no place to stand.
	var todo: Array[Vector2i] = []; var seen := {}
	for q: Vector2 in b.doors.map(func(e: Dictionary) -> Vector2: return Vector2(e.u, .7)) + b.plan.get("units", []).map(func(u: Dictionary) -> Vector2: return u.door + u["in"] * .6) + ([to_local(b, b.head)] if b.has("on") else [Vector2(b.plan.door, .7)]):
		var c := Vector2i((q / CELL).floor()); if g.region.has_point(c): c = _free(g, q, b.plan.walls); if not seen.has(c) and not g.is_point_solid(c): seen[c] = true; todo.append(c)
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var e := c + o; if g.region.has_point(e) and not seen.has(e) and not g.is_point_solid(e): seen[e] = true; todo.append(e)
	for x in w: for y in h: if not seen.has(Vector2i(x, y)): g.set_point_solid(Vector2i(x, y))
	# Through the middle of a doorway, not along the jamb.
	var mid := {}
	for q: Dictionary in b.plan.walls + b.plan.get("units", []).filter(func(u: Dictionary) -> bool: return b.plan.front > 0.0).map(func(u: Dictionary) -> Dictionary: return {"a": u.door - Vector2(1, 0), "b": u.door + Vector2(1, 0), "gap": u.door.x}):
		if q.gap < 0.0: continue
		var c: Vector2 = Vector2(q.a.x, q.gap) if q.a.x == q.b.x else Vector2(q.gap, q.a.y)
		for y in range(maxi(0, int(c.y / CELL) - 2), mini(h, int(c.y / CELL) + 3)): for x in range(maxi(0, int(c.x / CELL) - 2), mini(w, int(c.x / CELL) + 3)):
			var p := Vector2(x + .5, y + .5) * CELL; var off := (p - c).abs(); if q.a.x != q.b.x: off = Vector2(off.y, off.x)
			if off.x < .3 and off.y < .501 and not g.is_point_solid(Vector2i(x, y)): mid[Vector2i(x, y)] = Vector2(p.x, c.y) if q.a.x == q.b.x else Vector2(c.x, p.y)
	_middles[b.id] = mid; _grids[b.id] = g
	return g

## Do the work before play so nobody's first visit to a shop costs a frame.
func warm() -> void:
	for b in buildings: _grid(b)

static func in_gap(w: Dictionary, p: Vector2) -> bool:
	if w.gap < 0.0: return false
	return absf((p.y if w.a.x == w.b.x else p.x) - w.gap) < .501

func inside_route(b: Dictionary, from: Vector3, to: Vector3) -> PackedVector3Array:
	var g := _grid(b)
	var a := _free(g, to_local(b, from), b.plan.walls); var z := _free(g, to_local(b, to), b.plan.walls)
	var out := PackedVector3Array(); var mid: Dictionary = _middles[b.id]
	var pts := PackedVector2Array(); for c in g.get_id_path(a, z): pts.append(mid.get(c, (Vector2(c) + Vector2(.5, .5)) * CELL))
	for i in range(1, pts.size() - 1): if absf((pts[i] - pts[i - 1]).normalized().cross((pts[i + 1] - pts[i]).normalized())) > .01: out.append(local(b, pts[i].x, pts[i].y))
	if pts.size() > 1:  # square up to the last step, so nobody cuts the corner of a doorway
		var end := local(b, pts[-1].x, pts[-1].y); if end.distance_to(to) > .12: out.append(end)
	out.append(to)
	return out

func _free(g: AStarGrid2D, p: Vector2, walls: Array) -> Vector2i:
	var c := Vector2i(clampi(int(p.x / CELL), 0, g.region.size.x - 1), clampi(int(p.y / CELL), 0, g.region.size.y - 1))
	if not g.is_point_solid(c) and not walled(walls, p, (Vector2(c) + Vector2(.5, .5)) * CELL): return c
	for r in range(1, 8):
		var best := Vector2i(-1, -1); var bd := 1e9
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				var q := c + Vector2i(x, y)
				if g.region.has_point(q) and not g.is_point_solid(q):
					var d := (Vector2(q) + Vector2(.5, .5)) .distance_to(p / CELL)
					if d < bd and not walled(walls, p, (Vector2(q) + Vector2(.5, .5)) * CELL): bd = d; best = q
		if best.x >= 0: return best
	return c

## Nudge a street object until nobody's walking line runs through it.
## Would something standing here be in the way of a front door?
func blocks_door(p: Vector3, gap := 1.0) -> bool:
	var q := Vector2(p.x, p.z)
	for b in buildings:
		if not b.rect.grow(14.0).has_point(q): continue
		for w: Dictionary in b.doors: if Geometry2D.get_closest_point_to_segment(q, Vector2(w.door.x, w.door.z), Vector2(w.outside.x, w.outside.z)).distance_to(q) < gap: return true
	return false

func off_path(p: Vector3, gap := .62) -> Vector3:
	var q := Vector2(p.x, p.z)
	for pass_ in 3:
		var best := gap; var away := Vector2.ZERO
		for e: Array in _edges.get(Vector2i(floori(q.x / 10.0), floori(q.y / 10.0)), []):
			var c := Geometry2D.get_closest_point_to_segment(q, e[0], e[1]); var d := q.distance_to(c)
			if d < best: best = d; away = (q - c) / d if d > .01 else (e[1] - e[0]).normalized().orthogonal(); away *= gap + .01 - d
		if away == Vector2.ZERO: break
		q += away
	return Vector3(q.x, p.y, q.y)

## --- street furniture the simulation cares about ---
func _lamp(p: Vector3) -> void:
	lamps.append(p)
	for x in range(floori((p.x - 14.0) / 20.0), floori((p.x + 14.0) / 20.0) + 1):
		for y in range(floori((p.z - 14.0) / 20.0), floori((p.z + 14.0) / 20.0) + 1): _lamp_cells.get_or_add(Vector2i(x, y), []).append(p)

func _make_furniture() -> void:
	for k in AVENUES.size():
		var a: Dictionary = AVENUES[k]; var n := int((a.z1 - a.z0) / 28.6)
		for i in n:
			var side := 1.0 if i % 2 == 0 else -1.0; var z: float = a.z0 + (17.9 if k < 5 else 16.0) + i * 28.6
			if in_water(a.x, z, 4.0) or z > a.z1 - 8.0: continue
			for go in 14: if kind_at(a.x + side * (a.w * .5 + .55), z) == "road": z += 1.0  # not in the middle of the cross street
			props.append([["trash", "news", "hydrant", "trash"][i % 4] if k not in [3, 7, 8, 9] else ["mailbox", "hydrant", "trash", "news"][i % 4], off_path(Vector3(a.x + side * (a.w * .5 + .55), 0, z)), -side * PI * .5])
	for av in AVENUES:
		var z: float = av.z0 + 12.0; var k := 0; var every := 19.0 if av.name not in ["Euclid Ave", "7th Ave", "12th Ave", "17th Ave"] else 27.0  # some streets are lit better than others
		while z < av.z1 - 6.0:
			var near := false
			for s in STREETS: if absf(s.z - z) < 5.5 and av.x > s.x0 - 1.0 and av.x < s.x1 + 1.0: near = true
			if not near and not (av.name in ["7th Ave", "12th Ave"] and k % 5 == 3): _lamp(Vector3(av.x + (-1 if k % 2 == 0 else 1) * (av.w * .5 + .7), 7.2, z))
			z += every; k += 1
	for s in STREETS:
		var on := crossed(s)
		for i in on.size() - 1:
			var l: float = AVENUES[on[i]].x; var r: float = AVENUES[on[i + 1]].x; var n := int((r - l) / (34.0 if s.has("bridge") else 48.0))
			if s.z > -10.0 and s.z < 340.0 and l > -140.0: _lamp(Vector3(alley_x(0 if l < -100.0 else 1) + 14.0, 7.2, s.z - STREET_W * .5 - .7)); continue
			for q in n: _lamp(Vector3(lerpf(l, r, (q + 1.0) / (n + 1.0)), 7.2, s.z + (-1.0 if q % 2 == 0 else 1.0) * (STREET_W * .5 + .7)))
	for i in range(-2, 6): if kind_at(-657.0, -100.0 + i * 52.0) != "road": _lamp(Vector3(-657.0, 7.2, -100.0 + i * 52.0))
	for k in roads().nodes.size():  # a junction with signals has a light over it, though not always one that works
		var j: Dictionary = roads().nodes[k]; if lamps.any(func(l: Vector3) -> bool: return Vector2(l.x - j.x, l.z - j.z).length() < 15.0): continue
		if area_at(Vector3(j.x, 0, j.z)) == "Overtown" and k % 3 == 0: continue
		_lamp(Vector3(j.x - j.w * .5 - .7, 7.2, j.z - STREET_W * .5 - 1.9))
	for c: Array in [["Washington Ave", 0, 1.0], ["Washington Ave", 220, -1.0], ["Collins Ave", 0, 1.0], ["Collins Ave", 220, 1.0], ["Collins Ave", 330, -1.0], ["Ocean Drive", 110, -1.0], ["Ocean Drive", 220, -1.0], ["Euclid Ave", 110, 1.0], ["Alton Road", 0, 1.0], ["Alton Road", 220, 1.0],
		["Biscayne Blvd", 0, -1.0], ["Biscayne Blvd", 110, -1.0], ["Miami Ave", 0, 1.0], ["Miami Ave", 110, -1.0], ["7th Ave", 0, 1.0], ["7th Ave", -110, -1.0], ["7th Ave", 330, 1.0], ["12th Ave", 0, 1.0], ["12th Ave", 330, 1.0], ["Miami Ave", 330, 1.0], ["12th Ave", 430, 1.0], ["Collins Ave", -110, 1.0], ["Washington Ave", 440, 1.0], ["Alton Road", -110, 1.0], ["17th Ave", 0, 1.0], ["17th Ave", 330, 1.0], ["7th Ave", -220, 1.0], ["Miami Ave", 540, -1.0]]:
		var av := ave(c[0]); payphones.append({"pos": off_path(Vector3(av.x + c[2] * (av.w * .5 + .9), 0, c[1] + 9.6)), "b": -1})
	for b in buildings:
		for i: Dictionary in b.plan.items:
			if i.k == "phone": payphones.append({"pos": local(b, i.u - .7, i.v), "b": b.id})
	for b: Dictionary in buildings:
		if b.setback > .1 or b.kind not in ["diner", "laundry", "barber", "pawn", "cafe", "pharmacy", "hardware", "bar", "thrift", "mart", "records", "electronics", "books", "club"]: continue
		var u := .6
		while u < b.room - .5:
			if b.doors.all(func(d: Dictionary) -> bool: return absf(d.u - u) > 1.5): leans.append({"pos": local(b, u, -.33), "f": CityMap.heading(b, 0.0), "b": b.id})
			u += 1.15
	for i in 23: benches.append({"pos": Vector3(93.4, 0, -100.0 + i * 24.0), "f": PI * -.5})
	for i in 9: benches.append({"pos": Vector3(-658.4, 0, -110.0 + i * 38.0 + (3.4 if i == 5 else 0.0)), "f": PI * -.5})
	for s: Array in [["Washington Ave", 60, 1.0], ["Collins Ave", 170, -1.0], ["Alton Road", 64, 1.0], ["Biscayne Blvd", 60, -1.0], ["Biscayne Blvd", 170, -1.0], ["Miami Ave", -50, -1.0], ["7th Ave", 50, 1.0], ["7th Ave", -60, -1.0], ["12th Ave", 160, 1.0], ["7th Ave", 400, 1.0], ["Miami Ave", 380, 1.0], ["Collins Ave", -60, 1.0], ["Washington Ave", 400, 1.0], ["Alton Road", 410, 1.0], ["7th Ave", -160, 1.0], ["12th Ave", 490, 1.0]]:
		var av := ave(s[0]); benches.append({"pos": Vector3(av.x + s[2] * (av.w * .5 + 2.9), 0, s[1]), "f": (.5 if s[2] > 0.0 else -.5) * PI, "bus": true})
	for i in range(benches.size() - 1, -1, -1):
		var q: Dictionary = benches[i]
		for go in 6:  # a bus stop is moved along rather than blocking somebody's door
			if blocks_door(q.pos, 1.9): q.pos.z += 2.4
			else: break
		q.pos = off_path(q.pos, .8)
	for i in 40: beach_spots.append(Vector3(122.0 + fmod(i * 7.3, 24.0), 0, 8.0 + i * 8.4))
	for i in 16: beach_spots.append(Vector3(122.0 + fmod(i * 7.9, 24.0), 0, -100.0 + i * 8.0 if i < 12 else 360.0 + (i - 12) * 20.0))
	for a in CityData.ALLEYS.size():
		var l: Dictionary = CityData.ALLEYS[a]; var n := int((l.z1 - l.z0) / 110.0)
		for s in n: for e in 2: dumpsters.append(Vector3(l.x + (2.2 if e == 0 else -2.2), 0, l.z0 + s * 110.0 + 30.0 + e * 46.0))
	for l: Dictionary in CityData.CROSS:
		var on := crossed(l)
		for k in on.size() - 1: for e in 2: var x := lerpf(AVENUES[on[k]].x, AVENUES[on[k + 1]].x, .33 + e * .36); if absf(x - CityData.RAIL_X) > 13.0: dumpsters.append(Vector3(x, 0, l.z + (2.2 if e == 0 else -2.2)))
	for i in 5: domino.append({"pos": Vector3(-914.0 + i * 5.2, 0, 300.0)})

## --- sight, light, walls ---
## How many walls stand between two points, and whether one can see through.
## Is there space here for a pair of shoulders, or would a wall push him out the other side?
## Where feet go down beside a bed: {side, edge, floor}, or nothing when it is walled in on both sides.
func bedside(b: Dictionary, spot: int, toward: Vector3) -> Dictionary:
	var c := spot_pos(b, spot); var yaw := heading(b, b.plan.spots[spot].f); var r := Vector3(cos(yaw), 0, -sin(yaw)); var q := to_local(b, c); var best := {}
	for e: float in ([1.0, -1.0] if (toward - c).dot(r) >= 0.0 else [-1.0, 1.0]):  # the near side of the mattress, or the side the door is on
		var side := r * e; var to := to_local(b, c + side) - q; var edge := .5
		for i: Dictionary in b.plan.items:
			if i.k not in ["bed", "mattress"]: continue
			var w: float = i.w; var d: float = i.d;
			if absf(q.x - i.u) > w * .5 or absf(q.y - i.v) > d * .5: continue
			edge = (w * .5 - (q.x - i.u) * signf(to.x)) / absf(to.x) if absf(to.x) > absf(to.y) else (d * .5 - (q.y - i.v) * signf(to.y)) / absf(to.y); break
		if edge > 1.3: continue
		var at := c + side * (edge + .32); if (best.is_empty() or edge < best.edge - .3) and building_at(at) == b.id and roomy(at, .2) and barrier(c, at).walls == 0: best = {"side": side, "edge": edge, "floor": at, "c": c, "yaw": yaw}
	return best

func roomy(p: Vector3, r := .33) -> bool:
	for k in 8: if barrier(p, p + Vector3(sin(k * PI * .25), 0, cos(k * PI * .25)) * r).walls > 0: return false
	return true

func barrier(a: Vector3, z: Vector3) -> Dictionary:
	var p := Vector2(a.x, a.z); var q := Vector2(z.x, z.z)
	var walls := 0; var clear := true
	var x0 := minf(p.x, q.x) - .01; var x1 := maxf(p.x, q.x) + .01
	var z0 := minf(p.y, q.y) - .01; var z1 := maxf(p.y, q.y) + .01
	var between := false
	var near := {}
	for cx in range(floori(x0 / 40.0), floori(x1 / 40.0) + 1):
		for cy in range(floori(z0 / 40.0), floori(z1 / 40.0) + 1):
			for b: Dictionary in _cells.get(Vector2i(cx, cy), []): if b.rect.end.y >= z0 and b.rect.position.y <= z1 and b.rect.end.x >= x0 and b.rect.position.x <= x1: near[b.id] = b
	var ia := building_at(a); var iz := building_at(z)
	if ia >= 0 and iz >= 0 and ia != iz and stack(buildings[ia]) == stack(buildings[iz]):  # one floor and another of the same house
		if open_air(a) and open_air(z): return {"walls": 0, "clear": true}
		return {"walls": absi(buildings[ia].level - buildings[iz].level) + int(p.distance_to(q) > 6.0), "clear": false}
	for id: int in near:
		var b: Dictionary = near[id]
		if b.has("on") and id != ia and id != iz: continue
		if not b.has("on") and (ia >= 0 and buildings[ia].get("on", -1) == id or iz >= 0 and buildings[iz].get("on", -1) == id): continue
		var r: Rect2 = b.rect
		var pi := id == ia; var qi := id == iz
		if b.has("on") and pi != qi and b.plan.front > 0.0 and open_air(a if pi else z):  # out on the walkway
			if to_local(b, z if pi else a).y > b.plan.front: walls += 1; clear = false
			continue
		if pi and qi:
			var lp := to_local(b, a); var lq := to_local(b, z); var line: float = b.plan.get("front", 0.0)
			if line > 0.0 and (lp.y < line) != (lq.y < line):  # through the wall behind a walkway, or a door in it
				var u := lerpf(lp.x, lq.x, (line - lp.y) / (lq.y - lp.y)); if not b.plan.units.any(func(n: Dictionary) -> bool: return absf(n.door.x - u) < .5): walls += 1; clear = false
			for w: Dictionary in b.plan.walls:
				var hit: Variant = Geometry2D.segment_intersects_segment(lp, lq, w.a, w.b)
				if hit != null and not in_gap(w, hit): walls += 1; clear = false
			for i: Dictionary in b.plan.items:
				if i.k in ["gondola", "clothes", "shelf", "wardrobe"] and Geometry2D.segment_intersects_segment(lp, lq, Vector2(i.u, i.v - i.d * .5), Vector2(i.u, i.v + i.d * .5)) != null: clear = false
		elif pi or qi:
			var inner := to_local(b, a if pi else z); var outer := to_local(b, z if pi else a)
			walls += 1
			var t := inner.y / maxf(inner.y - outer.y, .001)
			var u := lerpf(inner.x, outer.x, t)
			# Only the front is glass; side and back walls block sight.
			var seen: bool = b.plan.glass or absf(u - b.plan.door) < (b.plan.gate * .5 if b.plan.has("gate") else .5)
			if not seen: for d: Dictionary in b.doors: if absf(u - d.u) < .5: seen = true
			if outer.y > 0.0 or u < .6 or u > b.room - .6 or not seen:
				clear = false
				for o: Dictionary in b.plan.get("windows", []):  # an undrawn curtain
					if not o.bath and curtains.call(b, o) and Geometry2D.segment_intersects_segment(inner, outer, o.m - o.along * o.half, o.m + o.along * o.half) != null: clear = true; break
			for w: Dictionary in b.plan.walls:
				var hit: Variant = Geometry2D.segment_intersects_segment(inner, outer, w.a, w.b)
				if hit != null and not in_gap(w, hit): walls += 1; clear = false
		else:
			var c := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
			for i in 4:
				if Geometry2D.segment_intersects_segment(p, q, c[i], c[(i + 1) % 4]) != null: between = true; clear = false; break
	# Sound bends over and around whole buildings, so they cost one wall however many there are.
	return {"walls": walls + int(between), "clear": clear}

## Light on a person's face at a point: 0 pitch dark, 1 full daylight.
func light_at(p: Vector3, daylight: float, open_now: Callable) -> float:
	var b := building_at(p)
	if b >= 0 and not open_air(p): return maxf(.75 if open_now.call(b) else .06, daylight * .35)
	var l := maxf(daylight, .03 if b < 0 else .16)
	for lamp: Vector3 in _lamp_cells.get(Vector2i(floori(p.x / 20.0), floori(p.z / 20.0)), []):
		var d := Vector2(lamp.x - p.x, lamp.z - p.z).length()
		if d < 14.0: l = maxf(l, .42 * (1.0 - smoothstep(3.0, 14.0, d)))
	return clampf(l, 0.0, 1.0)
