class_name Beyond
## The rest of the city: the blocks past the last corner he ever needs. Nobody lives in them and he never goes there,
## but the avenues do not stop, the lights run on to the vanishing point, and the hotels stand up in the haze.

const DEEP := 36.0
## Each patch: the avenues or streets that run through it, and rows of blocks going away from the edge.
const PATCHES := [
	{"name": "up the beach", "aves": [0, 1, 2, 3, 4], "rows": [[-102.0, -47.0], [-212.0, -118.0], [-322.0, -228.0]], "x": [-396.0, 106.0], "z": [-440.0, -66.2]},
	{"name": "down the beach", "aves": [0, 1, 2, 3, 4], "rows": [[377.0, 432.0], [448.0, 542.0], [558.0, 652.0]], "x": [-396.0, 106.0], "z": [396.2, 770.0]},
	{"name": "uptown", "aves": [5, 6, 7, 8], "rows": [[-212.0, -143.5], [-322.0, -228.0], [-432.0, -338.0]], "x": [-1112.0, -640.0], "z": [-550.0, -178.2]},
	{"name": "down the bay", "aves": [5, 6, 7, 8], "rows": [[463.5, 532.0], [548.0, 642.0], [658.0, 752.0]], "x": [-1112.0, -640.0], "z": [502.2, 880.0]},
	{"name": "out west", "aves": [], "rows": [[-1172.0, -1094.0], [-1292.0, -1188.0], [-1412.0, -1308.0]], "x": [-1530.0, -1112.2], "z": [-550.0, 880.0]}]
const FAR_AVES := [-1180.0, -1300.0, -1420.0]   ## avenues out west that only cross
const SHOPS := [["Ideal Market", "mart", 1, "d0c0a0", "ffcf4f", "", 15.0], ["Three Palms Bar", "bar", 1, "84786c", "ff6a3c", "", 14.0], ["Quick Wash", "laundry", 1, "c4d0d4", "7ad7ff", "", 13.0], ["Paradise Lunch", "diner", 1, "d8c4b0", "ff4f5e", "", 15.0],
	["Union Hardware", "hardware", 1, "bca890", "ffb347", "", 15.0], ["Beacon Pharmacy", "pharmacy", 1, "d4d4c8", "6affa0", "", 15.0], ["Second Chance Thrift", "thrift", 1, "c8b0a4", "ff9ad0", "", 14.0], ["Sal's Barber", "barber", 1, "ccc8c0", "ff4f4f", "", 11.0], ["Cash Fast", "pawn", 1, "b8a68c", "ffd23f", "", 14.0]]
const HOTELS := [["Hotel Alcazar", "hotel", 4, "ecd0b8", "ff5a8a", "", 22.0], ["The Sorrento", "hotel", 3, "cfe0d8", "4fe0ff", "", 22.0], ["Hotel Vendome", "hotel", 5, "e8dcb8", "ffb347", "", 24.0], ["The Lido", "hotel", 4, "d8cfe4", "b57bff", "", 22.0], ["Hotel San Remo", "hotel", 6, "f0dcc8", "ff7ab8", "", 24.0], ["The Marseilles", "hotel", 7, "dce4e0", "5affc8", "", 24.0]]

static func _home(k: String) -> Array: return ["", "apts", 0, "", "ffd27a", k]
static func _pick(r: RandomNumberGenerator, of: Array) -> Array: var q: Variant = of[r.randi() % of.size()]; return _home(q) if q is String else q
static func _shop(r: RandomNumberGenerator) -> Array: return SHOPS[r.randi() % SHOPS.size()]

## What stands on this side of this road, in this row. Empty: nothing does.
static func _kind(patch: int, road: String, side: float, row: int, r: RandomNumberGenerator) -> Array:
	match road:
		"Ocean Drive": return [] if side > 0.0 else _pick(r, HOTELS) if patch == 0 else _pick(r, ["rooming", "walkup", "motel", HOTELS[1], HOTELS[0]])
		"Collins Ave": return _pick(r, HOTELS + [_shop(r), "walkup", "court"]) if patch == 0 else _pick(r, ["walkup", "rooming", "court", "gallery", _shop(r), _shop(r)])
		"Washington Ave": return _pick(r, ["walkup", "court", "gallery", "rooming", _shop(r), _shop(r), _shop(r)])
		"Euclid Ave": return _pick(r, ["bungalow", "bungalow", "spanish", "court", "walkup", "block"])
		"Alton Road": return _pick(r, [["", "apts", 10 + r.randi() % 8, "dcd8cc", "ffd27a", "tower"], "motel", "gallery"]) if side < 0.0 else _pick(r, ["duplex", "block", _shop(r), _shop(r), "gallery"])
		"Biscayne Blvd":
			if patch == 2: return [] if side > 0.0 else _pick(r, ["motel", _shop(r), ["Hotel Carib", "hotel", 8, "d4c4ac", "ff9d4f", "", 24.0], ["Omni Building", "office", 14, "a8b4b8", "ffffff", "", 28.0], "motel", ["Boulevard Motors", "garage", 1, "c0b8a8", "ffcf4f", "", 24.0]])
			return ["", "apts", 13 + r.randi() % 8, ["e8d8c8", "dcdcd0", "d0d8dc"][r.randi() % 3], "ffd27a", "tower"] if side > 0.0 or r.randf() < .4 else ["Brickell Trust", "office", 9 + r.randi() % 9, "a4b0b4", "ffffff", "", 26.0]
		"Miami Ave": return _pick(r, [["Third Avenue Storage", "warehouse", 2, "a89c8c", "ffffff", "", 28.0], "rooming", _shop(r), ["Trade Printers", "warehouse", 3, "b0a898", "ffffff", "", 24.0], "shotgun"]) if patch == 2 else _pick(r, ["court", "bungalow", "spanish", "walkup"])
		"7th Ave", "12th Ave": return _pick(r, ["shotgun", "shotgun", "rows", "duplex", "block", _shop(r)]) if patch == 2 else _pick(r, ["bungalow", "spanish", "duplex", "bungalow", "block"])
		"NW 8th Street", "NW 5th Street": return _pick(r, ["shotgun", "duplex", "block", "shotgun", "rooming", _shop(r)])
		"Calle Ocho": return _pick(r, [_shop(r), _shop(r), _shop(r), "gallery", "motel", "court"])
	return _pick(r, ["bungalow", "bungalow", "spanish", "duplex", "block", "court"])

## One road through one patch, on a worker thread. Out: the nearest row as buildings, the others as finished far-off shapes.
static func jobs() -> Array:
	var o := []
	for p in PATCHES.size():
		if p < 4: for a: int in PATCHES[p].aves: o.append([p, CityData.AVENUES[a], true])
		else: for s: Dictionary in CityData.STREETS: if s.x0 < -1080.0: o.append([p, s, false])
	return o

static func raise(i: int, job: Array) -> Dictionary:
	var m := CityMap.new(1000 + i * 100); var r := RandomNumberGenerator.new(); r.seed = 87 + i * 31; var p: int = job[0]; var road: Dictionary = job[1]; var out := {"near": [], "far": []}
	for row in PATCHES[p].rows.size():
		var span: Array = PATCHES[p].rows[row]; var from := m.buildings.size(); m.sketch = row > 0
		for side: float in [-1.0, 1.0]:
			if road.name == "River Drive" and side > 0.0 or road.name == "Alton Road" and side < 0.0 and row > 0 and p == 1: continue
			var at: float = span[0]; var lots := []; var last := ""
			while true:
				var lot := _kind(p, road.name, side, row, r); if lot.is_empty(): break
				if lot[0] != "" and lot[0] == last: continue
				var w: float = lot[6] if lot.size() > 6 else Homes.STYLE[lot[5]].lot
				if at + w > span[1]: break
				last = lot[0]; lots.append([lot, w]); at += w
			var pad: float = (span[1] - at) / maxi(1, lots.size()); at = span[0]
			for l: Array in lots: m._lot(road, job[2], side, at + .45, at + l[1] + pad - .45, l[0], 30.0 if road.name in ["Collins Ave", "Ocean Drive"] else DEEP, false); at += l[1] + pad
		if m.buildings.size() == from: continue
		if row == 0:
			for b: Dictionary in m.buildings.slice(from): b.beyond = true; out.near.append([b, BuildingArt.far(b).bake()])
		else:
			var all := Shape.new(); for b: Dictionary in m.buildings.slice(from): all.absorb(BuildingArt.far(b))
			out.far.append([all.bake(), all.middle()])
	return out

## Ground, curbs, paint, sand.
static func land(p: int) -> Shape:
	var s := Shape.new(); var patch: Dictionary = PATCHES[p]; var W := CityMap.WALK; var up: Array = []; var across: Array = []  # [centre, half width, from, to]
	if p < 4: for a: int in patch.aves: up.append([CityData.AVENUES[a].x, CityData.AVENUES[a].w * .5])
	else: for x: float in FAR_AVES: up.append([x, 6.0])
	for q: Dictionary in CityData.STREETS: if p == 4 and q.x0 < -1080.0: across.append([q.z, 4.5])
	if p in [0, 2]: for k in 4: across.append([-110.0 * (k + (1 if p == 0 else 2)), 4.5])
	elif p in [1, 3]: for k in 4: across.append([(440.0 if p == 1 else 540.0) + 110.0 * k, 4.5])
	elif p == 4: for k in 4: across.append([540.0 + 110.0 * k, 4.5]); across.append([-220.0 - 110.0 * k, 4.5])
	var xs := [patch.x[0], patch.x[1]]; var zs := [patch.z[0], patch.z[1]]
	for q: Array in up: for v: float in [-q[1] - W, -q[1], q[1], q[1] + W]: if q[0] + v > patch.x[0] and q[0] + v < patch.x[1]: xs.append(q[0] + v)
	for q: Array in across: for v: float in [-q[1] - W, -q[1], q[1], q[1] + W]: if q[0] + v > patch.z[0] and q[0] + v < patch.z[1]: zs.append(q[0] + v)
	if p < 2: xs.append(89.0)
	xs.sort(); zs.sort(); var kind := func(x: float, z: float) -> String:
		if x < patch.x[0] or x > patch.x[1] or z < patch.z[0] or z > patch.z[1]: return "none"
		if CityMap.in_water(x, z) and p == 4: return "none"
		for q: Array in up: if absf(x - q[0]) < q[1]: return "road"
		for q: Array in across: if absf(z - q[0]) < q[1] and not (p < 2 and (x > 85.0 or x < -349.0)) and not (p in [2, 3] and x > -690.0): return "road"
		for q: Array in up: if absf(x - q[0]) < q[1] + W: return "walk"
		for q: Array in across: if absf(z - q[0]) < q[1] + W: return "walk"
		return "green" if p == 4 or x > 89.0 or x < -349.0 and p < 2 or StreetArt.green(Vector3(x, 0, z)) or p == 2 and x > -680.0 else "lot"
	var looks := {"road": ["asphalt", Shape.tint("888680"), -StreetArt.CURB], "walk": ["concrete", Shape.tint("a39c90"), 0.0], "lot": ["concrete", Shape.tint("8f897c"), 0.0], "green": ["grass", Shape.tint("4f7a38"), 0.0]}
	for i in xs.size() - 1:
		for j in zs.size() - 1:
			var a: float = xs[i]; var b: float = xs[i + 1]; var c: float = zs[j]; var d: float = zs[j + 1]; if b - a < .05 or d - c < .05: continue
			var k: String = kind.call((a + b) * .5, (c + d) * .5); if k == "none": continue
			var l: Array = looks[k]; var y: float = l[2]; s.quad(l[0], Vector3(a, y, d), Vector3(b, y, d), Vector3(b, y, c), Vector3(a, y, c), l[1])
			if k == "road": continue
			var lip := Shape.tint("8c867a", .8); var y1 := -StreetArt.CURB
			if i > 0 and kind.call(a - .5, (c + d) * .5) == "road": s.quad("concrete", Vector3(a, y1, c), Vector3(a, y1, d), Vector3(a, 0, d), Vector3(a, 0, c), lip)
			if kind.call(b + .5, (c + d) * .5) == "road": s.quad("concrete", Vector3(b, y1, d), Vector3(b, y1, c), Vector3(b, 0, c), Vector3(b, 0, d), lip)
			if kind.call((a + b) * .5, c - .5) == "road": s.quad("concrete", Vector3(b, y1, c), Vector3(a, y1, c), Vector3(a, 0, c), Vector3(b, 0, c), lip)
			if kind.call((a + b) * .5, d + .5) == "road": s.quad("concrete", Vector3(a, y1, d), Vector3(b, y1, d), Vector3(b, 0, d), Vector3(a, 0, d), lip)
	var yellow := Shape.tint("c89a2c", .85); var white := Shape.tint("c9c6bb", .8); var y := -StreetArt.CURB + .012
	var line := func(x0: float, z0: float, x1: float, z1: float, c: Color) -> void: s.quad("concrete", Vector3(x0, y, z1), Vector3(x1, y, z1), Vector3(x1, y, z0), Vector3(x0, y, z0), c)
	for q: Array in up:
		var z: float = patch.z[0]
		while z < patch.z[1]:
			if not across.any(func(t: Array) -> bool: return absf(t[0] - z - 4.0) < 13.0) and kind.call(q[0], z + 4.0) == "road":
				for e: float in [-.13, .13]: line.call(q[0] + e - .05, z, q[0] + e + .05, z + 8.0, yellow)
				if q[1] > 6.5: for e: float in [-3.55, 3.55]: line.call(q[0] + e - .055, z + 1.0, q[0] + e + .055, z + 4.0, white)
			z += 8.0
	if p == 4: for t: Array in across: line.call(patch.x[0], t[0] - .05, patch.x[1], t[0] + .05, yellow)
	if p < 2:  # the beach goes on
		var z0: float = -900.0 if p == 0 else 481.0; var z1: float = CityMap.NORTH if p == 0 else 900.0; var steps := [106.0, 112.0, 126.0, 134.0, 142.0, 150.0, 158.0, 168.0, 176.0]
		for i in steps.size() - 1:
			var h := func(x: float) -> float: return -.05 - 1.25 * smoothstep(126.0, 166.0, x)
			var c0 := Shape.tint("d8c39a").lerp(Shape.tint("8d7a5e"), smoothstep(148, 158, steps[i])); s.quad("sand", Vector3(steps[i], h.call(steps[i]), z1), Vector3(steps[i + 1], h.call(steps[i + 1]), z1), Vector3(steps[i + 1], h.call(steps[i + 1]), z0), Vector3(steps[i], h.call(steps[i]), z0), c0)
	return s

## The tall ones, too far off to be anything but tall.
static func skyline() -> Array[Shape]:
	var out: Array[Shape] = []; var r := RandomNumberGenerator.new(); r.seed = 1926; var id := 9000
	var put := func(s: Shape, x: float, z: float, w: float, d: float, floors: int, tint: String) -> void:
		var u := Vector3(1, 0, 0); id += 1
		s.absorb(BuildingArt.far({"id": id, "style": "tower" if floors > 5 else "walkup", "kind": "apts", "tint": tint, "width": w, "depth": d, "floors": floors, "out": Vector3(0, 0, 1), "uu": u, "corner": Vector3(x - w * .5, -.3, z + d * .5), "off": 0.0, "plan": {"glass": false, "door": w * .5, "open": []}}))
	var pale := ["ece4d4", "e0dcd0", "dce4e4", "f0e0cc", "d8d4c8", "e8d0c4"]
	var hotels := Shape.new()  # the big ones up the beach, shoulder to shoulder along the sand
	for k in 15: put.call(hotels, 58.0 + r.randf_range(-14, 20), -480.0 - k * 34.0 + r.randf_range(-6, 6), r.randf_range(22, 34), r.randf_range(16, 22), 8 + r.randi() % 11, pale[r.randi() % 6])
	for k in 14: put.call(hotels, r.randf_range(-370, -40), r.randf_range(-820, -470), r.randf_range(20, 34), r.randf_range(14, 24), 2 + r.randi() % 3, pale[r.randi() % 6])
	out.append(hotels.bake())
	var point := Shape.new()
	for q: Array in [[20.0, 700.0, 18], [-60.0, 735.0, 12]]: put.call(point, q[0], q[1], 26.0, 20.0, q[2], pale[r.randi() % 6])
	for k in 8: put.call(point, r.randf_range(-370, -90), r.randf_range(680, 760), r.randf_range(18, 30), r.randf_range(14, 22), 2 + r.randi() % 2, pale[r.randi() % 6])
	out.append(point.bake())
	var omni := Shape.new()
	for q: Array in [[-740.0, -500.0, 24], [-722.0, -580.0, 17], [-770.0, -640.0, 14]]: put.call(omni, q[0], q[1], 32.0, 24.0, q[2], pale[r.randi() % 6])
	for k in 18: put.call(omni, r.randf_range(-1080, -720), r.randf_range(-800, -470), r.randf_range(16, 32), r.randf_range(12, 26), 1 + r.randi() % 4, ["b8b0a0", "c4bcae", "a8a8a0", "c8b8a4"][r.randi() % 4])
	out.append(omni.bake())
	var bay := Shape.new()
	for k in 9: put.call(bay, r.randf_range(-725, -650) - k * 6.0, 790.0 + k * 30.0, r.randf_range(24, 34), r.randf_range(18, 24), 13 + r.randi() % 12, pale[r.randi() % 6])
	for k in 14: put.call(bay, r.randf_range(-1090, -780), r.randf_range(790, 1000), r.randf_range(12, 24), r.randf_range(10, 20), 1 + r.randi() % 3, pale[r.randi() % 6])
	out.append(bay.bake())
	var west := Shape.new()
	for k in 44: put.call(west, r.randf_range(-1700, -1440), r.randf_range(-420, 760), r.randf_range(12, 30), r.randf_range(10, 22), 1 + int(r.randf() * r.randf() * 4.0), pale[r.randi() % 6])
	out.append(west.bake())
	return out

## Where the trees and the lamps go: {palms, shade, lamps: [[place, toward the road]]}
static func planted(p: int) -> Dictionary:
	var r := RandomNumberGenerator.new(); r.seed = 500 + p; var o := {"palms": [], "shade": [], "lamps": []}; var patch: Dictionary = PATCHES[p]; var clear := func(v: float, cross: Array) -> bool: return not cross.any(func(c: float) -> bool: return absf(c - v) < 12.0)
	if p < 4:
		var cross := []; for k in 4: cross.append(-110.0 * (k + (1 if p == 0 else 2)) if p in [0, 2] else (440.0 if p == 1 else 540.0) + 110.0 * k)
		for a: int in patch.aves:
			var q: Dictionary = CityData.AVENUES[a]; var z: float = patch.rows[0][0] if p in [1, 3] else patch.rows[2][0]; var end: float = patch.rows[2][1] if p in [1, 3] else patch.rows[0][1]
			while z < end:
				for e: float in [-1.0, 1.0]:
					var at := Vector3(q.x + e * (q.w * .5 + .75), 0, z + r.randf_range(-2, 2))
					if clear.call(at.z, cross) and r.randf() < .62: (o.shade if a in [3, 6, 7, 8] and r.randf() < .7 else o.palms).append(at)
				z += 15.0
			z = patch.rows[0][0] if p in [1, 3] else patch.rows[2][0]; var side := 1.0
			
			while z < end:
				if clear.call(z, cross): o.lamps.append([Vector3(q.x + side * (q.w * .5 + .6), 0, z), Vector3(-side, 0, 0)])
				side = -side; z += 27.0
		if p < 2: for k in 40: o.palms.append(Vector3(r.randf_range(90.5, 104.0), 0, r.randf_range(-430, -70) if p == 0 else r.randf_range(400, 650)))
		if p == 2: for k in 40: (o.palms if k % 2 else o.shade).append(Vector3(r.randf_range(-675, -645), 0, r.randf_range(-430, -180)))
	else:
		for q: Dictionary in CityData.STREETS:
			if q.x0 > -1080.0: continue
			var x := -1412.0; var side := 1.0
			while x < -1100.0:
				for e: float in [-1.0, 1.0]: if clear.call(x, FAR_AVES) and r.randf() < .5: (o.palms if r.randf() < .3 else o.shade).append(Vector3(x + r.randf_range(-2, 2), 0, q.z + e * 5.4))
				x += 15.0
			x = -1410.0
			while x < -1100.0:
				if clear.call(x, FAR_AVES): o.lamps.append([Vector3(x, 0, q.z + side * 5.1), Vector3(0, 0, -side)])
				side = -side; x += 30.0
		for k in 70: o.shade.append(Vector3(r.randf_range(-1600, -1120), 0, r.randf_range(-420, 780)))
	return o

## A great many of one thing.
static func many(mesh: Mesh, at: Array[Transform3D], reach := 420.0) -> MultiMeshInstance3D:
	var m := MultiMesh.new(); m.transform_format = MultiMesh.TRANSFORM_3D; m.mesh = mesh; m.instance_count = at.size(); for k in at.size(): m.set_instance_transform(k, at[k])
	var n := MultiMeshInstance3D.new(); n.multimesh = m; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.visibility_range_end = reach; return n
