class_name CityMap
## South Beach, compressed: three avenues, four streets, the park, the beach. Pure data and queries.
## +X is east (the ocean), -Z is north. Units are metres.

const AVENUES := [{"name": "Washington Ave", "x": -130.0, "w": 14.0, "lanes": 2, "speed": 13.4}, {"name": "Collins Ave", "x": -20.0, "w": 12.0, "lanes": 1, "speed": 13.4}, {"name": "Ocean Drive", "x": 80.0, "w": 10.0, "lanes": 1, "speed": 9.0}]
const STREETS := [{"name": "12th Street", "z": 0.0}, {"name": "11th Street", "z": 110.0}, {"name": "10th Street", "z": 220.0}, {"name": "9th Street", "z": 330.0}]
const STREET_W := 9.0
const WALK := 3.5
const NORTH := -26.0
const SOUTH := 356.0
const WEST := -178.0
const BEACH_X := 106.0
const WATER_X := 158.0

## name, kind, floors, facade tint, neon tint. Every business name is invented.
const LOTS := {
	"ocean": [["Hotel Marlowe", "hotel", 3, "e9c7b0", "ff4f8b"], ["The Coralina", "hotel", 3, "cfe0d2", "4fe0ff"], ["Cafe Bahia", "cafe", 2, "e8dfc4", "ffb347"], ["Hotel Pelican Bay", "hotel", 3, "d6cfe6", "b57bff"],
		["The Windmere", "hotel", 4, "efe0b8", "ff5a4f"], ["Tides End Bar", "bar", 2, "bfd3dc", "4fa8ff"], ["Hotel Leonora", "hotel", 3, "f0cfc4", "ff7ab8"], ["Seawall Apartments", "apts", 3, "dcd8c2", "ffd27a"],
		["The Adair", "hotel", 3, "cfe3e0", "5affc8"], ["Hotel Santander", "hotel", 4, "ead2b2", "ff9d4f"], ["Breakwater Cafe", "cafe", 2, "e6e2d6", "ff5f7a"], ["Beach House Apartments", "apts", 3, "d8c4c0", "ffd27a"]],
	"collins_e": [["Night Owl Mart", "mart", 1, "c9c2b0", "ff6a3c"], ["Collins Coin Laundry", "laundry", 1, "c4d0d4", "7ad7ff"], ["Seabreeze Apartments", "apts", 3, "d9c7a4", "ffd27a"], ["Rialto Records", "records", 2, "c9b6c8", "c77bff"],
		["Collins Pharmacy", "pharmacy", 2, "d8d8cc", "6affa0"], ["La Estrella Diner", "diner", 1, "e0d2c8", "ff4f5e"], ["Palmetto Apartments", "apts", 3, "bfcdbd", "ffd27a"], ["Gulfstream Hardware", "hardware", 1, "c8b89a", "ffb347"],
		["Hotel Bonaventure", "hotel", 3, "e6cdb6", "ff8a5a"], ["Sunset Barber Shop", "barber", 1, "d0d4d8", "ff4f4f"], ["Second Tide Thrift", "thrift", 2, "cdbfa8", "8affd0"], ["Coral Court Apartments", "apts", 3, "e2c3ae", "ffd27a"]],
	"collins_w": [["Mirador Apartments", "apts", 3, "cdd6c4", "ffd27a"], ["The Low Room", "bar", 1, "8c7f86", "ff3f6a"], ["Flamingo Apartments", "apts", 2, "e4bdb4", "ffd27a"], ["Biscayne Travel", "office", 2, "ccd0cc", "7ad7ff"],
		["Tropicana Apartments", "apts", 3, "d6cfa8", "ffd27a"], ["Rosario's Market", "mart", 1, "d9b896", "ffcf4f"], ["Bayshore Clinic", "clinic", 2, "d4dcdc", "5aa8ff"], ["Everglade Apartments", "apts", 3, "b9c6b4", "ffd27a"],
		["Club Paradiso", "club", 2, "6f6478", "ff3fd0"], ["Sandpiper Apartments", "apts", 2, "e0d6c0", "ffd27a"], ["Del Mar Office", "office", 2, "c6c4bc", "ffffff"], ["Oleander Apartments", "apts", 3, "ddb8b0", "ffd27a"]],
	"wash_e": [["Beach Police", "police", 2, "c8c4b4", "6aa0ff"], ["Lucky's Pawn", "pawn", 1, "b8a68c", "ffd23f"], ["Washington Arms", "apts", 3, "cbbca6", "ffd27a"], ["Cafe Matanzas", "cafe", 1, "e0c39c", "ff6a3c"],
		["Star Apartments", "apts", 3, "c4c8b4", "ffd27a"], ["Plaza Pharmacy", "pharmacy", 1, "d8d4cc", "6affa0"], ["Royal Palm Apartments", "apts", 3, "d8c0a4", "ffd27a"], ["Washington Hardware", "hardware", 1, "bfae98", "ffb347"],
		["El Faro Bar", "bar", 1, "9a8878", "ffb03f"], ["Atlantic Apartments", "apts", 3, "bccad0", "ffd27a"], ["Rag Picker Thrift", "thrift", 1, "c8b4a8", "ff9ad0"], ["Alton Labor Hall", "office", 1, "b4ac9c", "ffffff"]],
	"wash_w": [["Jefferson Apartments", "apts", 3, "cfc4ac", "ffd27a"], ["Meridian Apartments", "apts", 2, "c0ccc0", "ffd27a"], ["Lincoln Diner", "diner", 1, "d6c8bc", "ff5a4f"], ["Euclid Apartments", "apts", 3, "d8b8a8", "ffd27a"],
		["Pennsylvania Apartments", "apts", 3, "c4c0b0", "ffd27a"], ["Drexel Laundry", "laundry", 1, "c8d0cc", "7ad7ff"], ["Lenox Apartments", "apts", 3, "ddd0a8", "ffd27a"], ["Beach Storage", "office", 1, "a8a49c", "ffcf4f"],
		["Michigan Apartments", "apts", 2, "c8b8b8", "ffd27a"], ["Alton Apartments", "apts", 3, "b8c4b0", "ffd27a"], ["Kings Barber", "barber", 1, "ccc8c0", "ff4f4f"], ["West Avenue Apartments", "apts", 3, "d4bca0", "ffd27a"]],
}

var buildings: Array[Dictionary] = []
var lamps: Array[Vector3] = []
var props: Array = []      ## [kind, position, yaw]
var _edges: Array = []
var payphones: Array[Dictionary] = []
var benches: Array[Dictionary] = []
var beach_spots: Array[Vector3] = []
var dumpsters: Array[Vector3] = []
var graph := AStar2D.new()
var by_kind := {}
var _columns: Array = []  ## buildings grouped by x range, so sight checks skip most of the map
var _grids := {}
var _node_ids := {}

func _init() -> void:
	_make_buildings()
	_make_graph()
	_make_furniture()

func _make_buildings() -> void:
	# side: lot column -> [front x, face direction]
	var cols := {"wash_w": [-130.0 - 7.0 - WALK, 1.0], "wash_e": [-130.0 + 7.0 + WALK, -1.0], "collins_w": [-20.0 - 6.0 - WALK, 1.0], "collins_e": [-20.0 + 6.0 + WALK, -1.0], "ocean": [80.0 - 5.0 - WALK, 1.0]}
	for key: String in ["wash_w", "wash_e", "collins_w", "collins_e", "ocean"]:
		var front: float = cols[key][0]
		var face: float = cols[key][1]
		var column := {"x0": 1e9, "x1": -1e9, "list": []}
		_columns.append(column)
		for i in 12:
			var lot: Array = LOTS[key][i]
			var block := i / 4
			var z0 := block * 110.0 + STREET_W * .5 + WALK
			var cell := (110.0 - STREET_W - WALK * 2.0) / 4.0
			var gap := .9
			var za := z0 + (i % 4) * cell + (0.0 if i % 4 == 0 else gap)
			var zb := z0 + (i % 4 + 1) * cell - (0.0 if i % 4 == 3 else gap)
			var setback := 2.6 if key == "ocean" or lot[1] == "apts" else 0.0
			var f := front - face * setback
			var ave: int = {"wash_w": 0, "wash_e": 0, "collins_w": 1, "collins_e": 1, "ocean": 2}[key]
			var depth: float = (30.0 if key in ["ocean", "collins_e"] else 36.0) - (3.0 if lot[1] == "apts" else 0.0)
			var b := {"id": buildings.size(), "name": lot[0], "kind": lot[1], "floors": lot[2], "tint": lot[3], "neon": lot[4], "face": face, "front": f, "za": za, "zb": zb, "depth": depth, "setback": setback,
				"address": "%d %s" % [1201 - 100 * block - 20 * (i % 4) - (1 if face > 0 else 0) , AVENUES[ave].name], "ave": ave}
			b.width = zb - za
			b.rect = Rect2(minf(f, f - face * depth), za, depth, zb - za)
			# Shops fill part of the lot; the rest is the shuttered unit next door.
			b.room = minf(b.width, Plans.ROOM.get(lot[1], 99.0))
			b.off = (b.width - b.room) * [.12, .5, .88][int(b.id) % 3]
			b.plan = Plans.make(lot[1], b.room)
			b.door = local(b, b.plan.door, 0.0)
			b.outside = local(b, b.plan.door, -setback - WALK * .5)
			buildings.append(b)
			column.x0 = minf(column.x0, b.rect.position.x); column.x1 = maxf(column.x1, b.rect.end.x); column.list.append(b)
			if not by_kind.has(lot[1]): by_kind[lot[1]] = []
			by_kind[lot[1]].append(b.id)

## Building-local floor plan coordinates to world.
static func local(b: Dictionary, u: float, v: float, y := 0.0) -> Vector3:
	# Facing east (face = 1) the viewer looks west, so their right is north.
	return Vector3(b.front - b.face * v, y, b.zb - b.off - u if b.face > 0 else b.za + b.off + u)

static func to_local(b: Dictionary, p: Vector3) -> Vector2:
	return Vector2((b.zb - p.z if b.face > 0 else p.z - b.za) - b.off, (b.front - p.x) * b.face)

## Heading (radians about +Y, 0 = facing -Z) for a plan facing given in quarter-turns from "toward the street".
static func heading(b: Dictionary, quarter: float) -> float:
	return (-PI * .5 if b.face > 0 else PI * .5) + quarter * PI * .5

func named(name: String) -> Dictionary:
	for b in buildings:
		if b.name == name: return b
	return {}

func building_at(p: Vector3) -> int:
	var q := Vector2(p.x, p.z)
	for c: Dictionary in _columns:
		if p.x < c.x0 or p.x > c.x1: continue
		for b: Dictionary in c.list: if b.rect.has_point(q): return b.id
	return -1

func spot_pos(b: Dictionary, i: int) -> Vector3:
	var s: Dictionary = b.plan.spots[i]
	return local(b, s.u, s.v)

func street_name_at(p: Vector3) -> String:
	var a: Dictionary = AVENUES[0]; var s: Dictionary = STREETS[0]
	for x in AVENUES: if absf(x.x - p.x) < absf(a.x - p.x): a = x
	for x in STREETS: if absf(x.z - p.z) < absf(s.z - p.z): s = x
	return "%s and %s" % [s.name, a.name]

## --- walking graph ---
func _node(p: Vector2) -> int:
	var key := Vector2i(roundi(p.x * 4), roundi(p.y * 4))
	if not _node_ids.has(key):
		_node_ids[key] = graph.get_point_count()
		graph.add_point(_node_ids[key], p)
	return _node_ids[key]

func _make_graph() -> void:
	for a in AVENUES.size():
		var av: Dictionary = AVENUES[a]
		for side: float in [-1.0, 1.0]:
			var x: float = av.x + side * (av.w * .5 + WALK * .5)
			var zs: Array[float] = [NORTH + 6.0, SOUTH - 6.0]
			for s in STREETS:
				for e: float in [-1.0, 1.0]: zs.append(s.z + e * (STREET_W * .5 + WALK * .5))
			for b in buildings:
				if absf(b.outside.x - x) < .1: zs.append(b.outside.z)
			zs.sort()
			for i in zs.size() - 1:
				var gap := zs[i + 1] - zs[i]
				graph.connect_points(_node(Vector2(x, zs[i])), _node(Vector2(x, zs[i + 1])))
				# Corner to corner across a side street is a crosswalk; so are the avenue crossings below.
				if side < 0 and gap > 0.0 and zs[i + 1] in _corner_z():
					graph.connect_points(_node(Vector2(x, zs[i + 1])), _node(Vector2(av.x + av.w * .5 + WALK * .5, zs[i + 1])))
	for z in _corner_z():
		for a in 2:
			var l: float = AVENUES[a].x + AVENUES[a].w * .5 + WALK * .5
			var r: float = AVENUES[a + 1].x - AVENUES[a + 1].w * .5 - WALK * .5
			var mid := alley_x(a)
			graph.connect_points(_node(Vector2(l, z)), _node(Vector2(mid, z)))
			graph.connect_points(_node(Vector2(mid, z)), _node(Vector2(r, z)))
	for a in 2:  # service alleys between the avenues
		for s in 3:
			var z0: float = STREETS[s].z + STREET_W * .5 + WALK * .5; var z1: float = STREETS[s + 1].z - STREET_W * .5 - WALK * .5
			graph.connect_points(_node(Vector2(alley_x(a), z0)), _node(Vector2(alley_x(a), (z0 + z1) * .5)))
			graph.connect_points(_node(Vector2(alley_x(a), (z0 + z1) * .5)), _node(Vector2(alley_x(a), z1)))
	for i in 12:  # park path and beach
		var z := i * 30.0
		graph.connect_points(_node(Vector2(96, z)), _node(Vector2(96, minf(z + 30.0, SOUTH - 6.0))))
		graph.connect_points(_node(Vector2(96, z)), _node(Vector2(118, z)))
		graph.connect_points(_node(Vector2(118, z)), _node(Vector2(118, minf(z + 30.0, SOUTH - 6.0))))
	for z in _corner_z():
		graph.connect_points(_node(Vector2(80 + 5 + WALK * .5, z)), _node(Vector2(96, roundf(z / 30.0) * 30.0)))

func _corner_z() -> Array[float]:
	var o: Array[float] = []
	for s in STREETS:
		for e: float in [-1.0, 1.0]: o.append(s.z + e * (STREET_W * .5 + WALK * .5))
	return o

static func alley_x(i: int) -> float:
	return -76.25 if i == 0 else 30.5

func route(from: Vector3, to: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	var fb := building_at(from); var tb := building_at(to)
	if fb >= 0 and fb == tb:
		out.append_array(inside_route(buildings[fb], from, to))
		return out
	var start := from; var goal := to
	if fb >= 0:
		var b := buildings[fb]
		out.append_array(inside_route(b, from, local(b, b.plan.door, .6)))
		out.append(local(b, b.plan.door, -.5)); start = b.outside; out.append(start)
	if tb >= 0: goal = buildings[tb].outside
	var a := graph.get_closest_position_in_segment(Vector2(start.x, start.z))
	var ia := graph.get_closest_point(Vector2(start.x, start.z)); var ib := graph.get_closest_point(Vector2(goal.x, goal.z))
	if fb < 0 and a.distance_to(Vector2(start.x, start.z)) < 40.0: out.append(Vector3(a.x, 0, a.y))
	var pts := graph.get_point_path(ia, ib)
	# Skip a first node that lies behind the walker.
	var skip := 1 if pts.size() > 1 and a.distance_to(pts[1]) < pts[0].distance_to(pts[1]) else 0
	for i in range(skip, pts.size()): out.append(Vector3(pts[i].x, 0, pts[i].y))
	if tb >= 0:
		var b := buildings[tb]
		out.append(local(b, b.plan.door, -.5)); out.append(local(b, b.plan.door, .6))
		out.append_array(inside_route(b, local(b, b.plan.door, .6), to))
	else:
		out.append(goal)
	return out

const CELL := .4
func _grid(b: Dictionary) -> AStarGrid2D:
	if _grids.has(b.id): return _grids[b.id]
	var g := AStarGrid2D.new()
	g.region = Rect2i(0, 0, int(b.room / CELL), int(Plans.DEPTH / CELL))
	g.cell_size = Vector2(CELL, CELL); g.offset = Vector2(CELL, CELL) * .5
	g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	g.update()
	var w := g.region.size.x; var h := g.region.size.y
	for x in w:
		for y in h:
			if (x + .5) * CELL < .35 or (x + .5) * CELL > b.room - .35 or (y + .5) * CELL < .3 or (y + .5) * CELL > Plans.DEPTH - .3: g.set_point_solid(Vector2i(x, y))
	for i: Dictionary in b.plan.items:
		if i.k in ["rug", "dancefloor", "phone", "mirror", "stool", "chair", "poster", "keys", "caseboard"]: continue
		var hu: float = i.w * .5 + .17; var hv: float = i.d * .5 + .17
		for y in range(maxi(0, int((i.v - hv) / CELL) - 1), mini(h, int((i.v + hv) / CELL) + 2)):
			for x in range(maxi(0, int((i.u - hu) / CELL) - 1), mini(w, int((i.u + hu) / CELL) + 2)):
				if absf((x + .5) * CELL - i.u) < hu and absf((y + .5) * CELL - i.v) < hv: g.set_point_solid(Vector2i(x, y))
	for q: Dictionary in b.plan.walls:
		for y in range(maxi(0, int((minf(q.a.y, q.b.y) - .28) / CELL) - 1), mini(h, int((maxf(q.a.y, q.b.y) + .28) / CELL) + 2)):
			for x in range(maxi(0, int((minf(q.a.x, q.b.x) - .28) / CELL) - 1), mini(w, int((maxf(q.a.x, q.b.x) + .28) / CELL) + 2)):
				var p := Vector2(x + .5, y + .5) * CELL
				if p.distance_to(Geometry2D.get_closest_point_to_segment(p, q.a, q.b)) < .28 and not in_gap(q, p): g.set_point_solid(Vector2i(x, y))
	_grids[b.id] = g
	return g

## Do the work before play so nobody's first visit to a shop costs a frame.
func warm() -> void:
	for b in buildings: _grid(b)

static func in_gap(w: Dictionary, p: Vector2) -> bool:
	if w.gap < 0.0: return false
	return absf((p.y if w.a.x == w.b.x else p.x) - w.gap) < .5

func inside_route(b: Dictionary, from: Vector3, to: Vector3) -> PackedVector3Array:
	var g := _grid(b)
	var a := _free(g, to_local(b, from)); var z := _free(g, to_local(b, to))
	var out := PackedVector3Array()
	var ids := g.get_id_path(a, z)
	var last := Vector2i.ZERO
	for i in range(1, ids.size()):
		var dir := ids[i] - ids[i - 1]
		if dir != last and i > 1: out.append(local(b, (ids[i - 1].x + .5) * CELL, (ids[i - 1].y + .5) * CELL))
		last = dir
	out.append(to)
	return out

func _free(g: AStarGrid2D, p: Vector2) -> Vector2i:
	var c := Vector2i(clampi(int(p.x / CELL), 0, g.region.size.x - 1), clampi(int(p.y / CELL), 0, g.region.size.y - 1))
	if not g.is_point_solid(c): return c
	for r in range(1, 8):
		var best := Vector2i(-1, -1); var bd := 1e9
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				var q := c + Vector2i(x, y)
				if g.region.has_point(q) and not g.is_point_solid(q):
					var d := (Vector2(q) + Vector2(.5, .5)) .distance_to(p / CELL)
					if d < bd: bd = d; best = q
		if best.x >= 0: return best
	return c

## Nudge a street object until nobody's walking line runs through it.
func off_path(p: Vector3, gap := .62) -> Vector3:
	var q := Vector2(p.x, p.z)
	for pass_ in 3:
		var best := gap; var away := Vector2.ZERO
		for e in _edges:
			var c := Geometry2D.get_closest_point_to_segment(q, e[0], e[1]); var d := q.distance_to(c)
			if d < best: best = d; away = (q - c) / d if d > .01 else (e[1] - e[0]).normalized().orthogonal(); away *= gap + .01 - d
		if away == Vector2.ZERO: break
		q += away
	return Vector3(q.x, p.y, q.y)

## --- street furniture the simulation cares about ---
func _make_furniture() -> void:
	for id: int in graph.get_point_ids():
		for o: int in graph.get_point_connections(id): if o > id: _edges.append([graph.get_point_position(id), graph.get_point_position(o)])
	for a in AVENUES:
		for i in 12:
			var side := 1.0 if i % 2 == 0 else -1.0
			props.append([["trash", "news", "hydrant", "trash"][i % 4], off_path(Vector3(a.x + side * (a.w * .5 + .55), 0, 16.0 + i * 28.6)), -side * PI * .5])
	for a in AVENUES.size():
		var av: Dictionary = AVENUES[a]
		var z := -14.0; var k := 0
		while z < SOUTH - 6.0:
			var near := false
			for s in STREETS: if absf(s.z - z) < 5.5: near = true
			if not near: lamps.append(Vector3(av.x + (-1 if k % 2 == 0 else 1) * (av.w * .5 + .7), 7.2, z))
			z += 19.0; k += 1
	for s in STREETS:
		for a in 2: lamps.append(Vector3(alley_x(a) + 14.0, 7.2, s.z - STREET_W * .5 - .7))
	var corners := [[0, 1, 1.0], [0, 2, -1.0], [1, 0, 1.0], [1, 2, 1.0], [1, 3, -1.0], [2, 1, -1.0], [2, 2, -1.0]]
	for c: Array in corners:
		var av: Dictionary = AVENUES[c[0]]
		payphones.append({"pos": Vector3(av.x + c[2] * (av.w * .5 + .9), 0, STREETS[c[1]].z + 9.6), "b": -1})
	for c in payphones: c.pos = off_path(c.pos)
	for b in buildings:
		for i: Dictionary in b.plan.items:
			if i.k == "phone": payphones.append({"pos": local(b, i.u - .7, i.v), "b": b.id})
	for i in 14: benches.append({"pos": Vector3(93.4, 0, 14.0 + i * 24.0), "f": PI * -.5})
	for b in benches: b.pos = off_path(b.pos, .8)
	for i in 40: beach_spots.append(Vector3(122.0 + fmod(i * 7.3, 24.0), 0, 8.0 + i * 8.4))
	for a in 2:
		for s in 3:
			for e in 2: dumpsters.append(Vector3(alley_x(a) + (2.1 if e == 0 else -2.1), 0, s * 110.0 + 30.0 + e * 46.0))

## --- sight, light, walls ---
## How many walls stand between two points, and whether one can see through.
func barrier(a: Vector3, z: Vector3) -> Dictionary:
	var p := Vector2(a.x, a.z); var q := Vector2(z.x, z.z)
	var walls := 0; var clear := true
	var x0 := minf(p.x, q.x) - .01; var x1 := maxf(p.x, q.x) + .01
	var z0 := minf(p.y, q.y) - .01; var z1 := maxf(p.y, q.y) + .01
	var between := false
	var near: Array[Dictionary] = []
	for c: Dictionary in _columns:
		if c.x1 < x0 or c.x0 > x1: continue
		for b: Dictionary in c.list: if b.zb >= z0 and b.za <= z1 and b.rect.end.x >= x0 and b.rect.position.x <= x1: near.append(b)
	for b in near:
		var r: Rect2 = b.rect
		var pi := r.has_point(p); var qi := r.has_point(q)
		if pi and qi:
			var lp := to_local(b, a); var lq := to_local(b, z)
			for w: Dictionary in b.plan.walls:
				var hit: Variant = Geometry2D.segment_intersects_segment(lp, lq, w.a, w.b)
				if hit != null and not in_gap(w, hit): walls += 1; clear = false
			for i: Dictionary in b.plan.items:
				if i.k in ["gondola", "clothes", "shelf"] and Geometry2D.segment_intersects_segment(lp, lq, Vector2(i.u, i.v - i.d * .5), Vector2(i.u, i.v + i.d * .5)) != null: clear = false
		elif pi or qi:
			var inner := to_local(b, a if pi else z); var outer := to_local(b, z if pi else a)
			walls += 1
			var t := inner.y / maxf(inner.y - outer.y, .001)
			var u := lerpf(inner.x, outer.x, t)
			# Only the front is glass; side and back walls block sight.
			if outer.y > 0.0 or u < .6 or u > b.room - .6 or not (b.plan.glass or absf(u - b.plan.door) < .5): clear = false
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
	if b >= 0: return maxf(.75 if open_now.call(b) else .06, daylight * .35)
	var l := maxf(daylight, .03)
	for lamp in lamps:
		var d := Vector2(lamp.x - p.x, lamp.z - p.z).length()
		if d < 14.0: l = maxf(l, .42 * (1.0 - smoothstep(3.0, 14.0, d)))
	return clampf(l, 0.0, 1.0)
