extends SceneTree
## Every building, measured on what is actually drawn: godot --headless --path . --script tests/build.gd -- [part of parts]
## Doorways go through both faces of the wall and the leaf fills them; corners are closed; nothing can be seen into from
## above; no room has a hole in it; the number is on wall; furniture stands against the wall; every spot can be walked to.
const TWO := ["glass", "foliage", "leaf", "halo", "fabric"]  ## drawn from both sides, or seen through
const AGAINST := ["shelf", "rack", "crates", "stove", "jukebox", "bench", "washer", "cabinet", "lockers", "speaker", "elevator", "toolchest", "vending", "freezer", "sofa", "armchair", "tv", "stereo", "radio", "bookcase", "china", "sewing", "dresser", "wardrobe", "vanity", "nightstand", "phone_table",
	"fridge", "kitchenette", "tub", "toilet", "basin", "weights", "surfboard", "barcart", "typewriter", "boxes", "toolbox", "cooler_box", "ironing", "hotplate"]
var space: PhysicsDirectSpaceState3D
var tally := {}   ## what: [checked, wrong, examples]
func _initialize() -> void: run.call_deferred()

func note(what: String, good: bool, b: Dictionary, more: Variant = "") -> void:
	var t: Array = tally.get_or_add(what, [0, 0, []]); t[0] += 1
	if not good: t[1] += 1; if t[2].size() < 8: t[2].append("%d %s%s %s" % [b.id, b.kind, " " + b.style if b.style != "" else "", more])

func build(shapes: Array, st: Node3D) -> void:
	var one := PackedVector3Array(); var two := PackedVector3Array()
	for s: Shape in shapes:
		for key: String in s.parts:
			var p: Shape.Part = s.parts[key]; for i in p.i: (two if key.trim_prefix("i.") in TWO else one).append(p.v[i])
	for q: Array in [[one, 1], [two, 2]]:
		if q[0].is_empty(): continue
		var o := StaticBody3D.new(); o.collision_layer = q[1]; var c := CollisionShape3D.new(); var t := ConcavePolygonShape3D.new(); t.backface_collision = q[1] == 2; t.set_faces(q[0]); c.shape = t; o.add_child(c); st.add_child(o)

func ray(a: Vector3, d: Vector3, l: float, mask := 1) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, a + d * l, 1); q.hit_back_faces = false; var h := space.intersect_ray(q); if mask == 1 or not h.is_empty(): return h
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(a, a + d * l, 2))  # glass is there from either side
## Blocked from either side.
func shut(a: Vector3, d: Vector3, l: float) -> bool: return not ray(a, d, l, 3).is_empty() or not ray(a + d * l, -d, l, 3).is_empty()

func run() -> void:
	var a := OS.get_cmdline_user_args(); var me := int(a[0]) if a.size() > 1 else 0; var of := int(a[1]) if a.size() > 1 else 1; var m := CityMap.shared()
	await process_frame; await physics_frame; space = root.get_world_3d().direct_space_state
	for b: Dictionary in m.buildings:
		if b.id % of != me or b.has("tower"): continue
		var st := Node3D.new(); root.add_child(st); var ground: Dictionary = m.buildings[b.on] if b.has("on") else b
		var out := [BuildingArt.facade(ground)]; var c := Shape.new(); HomeArt.court(ground, c); out.append(c)
		for q: Dictionary in BuildingArt.rooms(b): out.append(q.shape)
		build(out, st); await physics_frame; await physics_frame
		look(m, b); stand(m, b); st.queue_free()
	var bad := 0
	for k: String in tally: var t: Array = tally[k]; bad += int(t[1] > 0); print("%s %s: %d wrong of %d %s" % ["ok  " if t[1] == 0 else "FAIL", k, t[1], t[0], t[2] if t[1] > 0 else ""])
	print("RESULT %d kinds, %d with faults" % [tally.size(), bad]); quit(bad)

func look(m: CityMap, b: Dictionary) -> void:
	var f := BuildingArt.room_frame(b); var p: Dictionary = b.plan; var g := BuildingArt.frame(b); var glass: bool = p.glass
	var at := func(u: float, y: float, v: float) -> Vector3: return f * Vector3(u, y, -v)
	if not b.has("on"):
		for d: Dictionary in b.doors:
			if d.unit < 0 and p.has("gate"): continue
			for e: Vector2 in [Vector2(0, 1.4), Vector2(-.4, .5), Vector2(.4, 2.0)]: note("street doors are cut through", not shut(at.call(d.u + e.x, e.y, 1.0), b.out, 1.35), b, "door at %.1f" % d.u)
			for e: float in [-.63, .63]: note("the leaf fills its opening", shut(at.call(d.u + e, 1.2, .6), b.out, .9), b, "beside %.1f" % d.u)
		var q := HomeArt.number_spot(b) if b.style != "" and b.style != "tower" else Vector3(p.door, 2.5, .012); var half := StrokeFont.width(b.address.get_slice(" ", 0), .16) * .5; var on := true
		for o: Dictionary in p.get("windows", []): if absf(o.m.y) < .1 and absf(o.m.x - q.x) < o.half + half and q.y > o.y0 - .1 and q.y < o.y1 + .1: on = false
		for d: Dictionary in b.doors: if absf(d.u - q.x) < .55 + half and q.y < 2.4: on = false
		if on: for e: float in [-half, 0.0, half]: on = on and not ray(at.call(q.x + e, q.y, -q.z - .5), -b.out, .75 + q.z).is_empty()
		note("the number is on wall", on, b, q)
	for u: Dictionary in p.get("units", []):
		var into := Vector3(u["in"].x, 0, -u["in"].y); into = f.basis * into; var side := into.cross(Vector3.UP); var c: Vector3 = at.call(u.door.x, 1.2, u.door.y)
		note("flats' doors are cut through", not shut(c - into * .4, into, .8), b, u.door); for e: float in [-.6, .6]: note("flats' doors fill their opening", shut(c - into * .4 + side * e, into, .8), b, u.door)
	for w: Dictionary in p.get("windows", []):
		var n := f.basis * Vector3(w.n.x, 0, -w.n.y); note("windows are cut through", ray(at.call(w.m.x, (w.y0 + w.y1) * .5, w.m.y) - n * .75, n, .5).is_empty(), b, w.m)
	# From the middle of every room, all round and up: something must be there.
	var spots := []
	for r: Dictionary in p.get("rooms", []): spots.append((r.r as Rect2).get_center())
	for r: Rect2 in p.get("halls", []): spots.append(r.get_center())
	if spots.is_empty(): for x in 3: for y in 2: spots.append(Vector2(b.room * (x + .5) / 3, p.depth * (y + .5) / 2))
	for q: Vector2 in spots:
		if p.has("stair") and (p.stair.r as Rect2).grow(.3).has_point(q) or p.get("open", []).any(func(o: Rect2) -> bool: return o.has_point(q)): continue
		for i in 90:
			var y := 1.0 - 2.0 * (i + .5) / 90; var r := sqrt(1 - y * y); var t := i * 2.39996; var d := Vector3(cos(t) * r, y, sin(t) * r); if y < -.05: continue
			var h := ray(at.call(q.x, 1.6, q.y), f.basis * d, 60.0, 3); var door := false
			if h.is_empty(): for e: Dictionary in b.doors: if d.z > .01: var s := q.y / d.z; door = door or absf(q.x + d.x * s - e.u) < .7 and 1.6 + d.y * s < 2.4
			if h.is_empty(): for e: Dictionary in p.get("units", []) if p.get("front", 0.0) > 0.0 or not p.get("open", []).is_empty() else []: door = true if y < .5 else door
			if h.is_empty() and not p.get("open", []).is_empty() and y < .75: door = true
			if h.is_empty(): for w: Dictionary in p.get("windows", []):  # out of a window
				var o := Vector2(d.x, -d.z); var into := o.dot(w.n); if into < .02: continue
				var s: float = (w.m - q).dot(w.n) / into; if s > 0.0 and absf((q + o * s - w.m).dot(w.along)) < w.half + .15 and absf(1.6 + d.y * s - (w.y0 + w.y1) * .5) < (w.y1 - w.y0) * .5 + .15: door = true
			if h.is_empty() and p.has("stair") and d.y > .02: var up := Vector2(d.x, -d.z) * (1.9 / d.y) + q; door = door or (p.stair.r as Rect2).grow(1.3).has_point(up)  # up the stairwell, to the floor above
			note("no holes in a room", not h.is_empty() or door, b, "%s toward %s" % [q.snapped(Vector2(.1, .1)), d.snapped(Vector3(.1, .1, .1))])
	if b.has("on"): return
	var top: float = 3.4 + (b.floors - 1) * 3.1 - .7; var foot := Rect2(b.off, 0, b.room, 23.0) if b.kind == "church" else Rect2(0, 0, b.width, b.depth)
	for x in 9: for z in 9:  # from an airplane
		var q := foot.position + foot.size * Vector2(x + .5, z + .5) / 9.0; if p.get("open", []).any(func(o: Rect2) -> bool: return o.grow(.3).has_point(q)): continue
		for lean: Vector3 in [Vector3.DOWN, Vector3(.5, -1, 0).normalized(), Vector3(-.5, -1, 0).normalized(), Vector3(0, -1, .5).normalized(), Vector3(0, -1, -.5).normalized()]:
			var aim := g * Vector3(q.x, top, -q.y); var h := ray(aim - lean * 60.0, lean, 64.0 + top); note("a roof over everything", not h.is_empty() and h.position.y > minf(top, 2.6) - .1, b, "%s %s" % [q.snapped(Vector2(.1, .1)), "none" if h.is_empty() else str(snappedf(h.position.y, .1))])
	for cx: float in [foot.position.x, foot.end.x]: for cz: float in [0.0, -foot.end.y]: for hgt: float in [.8, 1.8, 2.8, 4.2]:
		if hgt > 3.6 and b.floors < 2: continue
		var sx := -1.0 if cx == foot.position.x else 1.0; var sz := 1.0 if cz == 0.0 else -1.0
		for ang: float in [5.0, 25.0, 45.0, 65.0, 85.0]: for off: float in [.05, .12, .19]:
			var d := Vector3(-sx * cos(deg_to_rad(ang)), 0, -sz * sin(deg_to_rad(ang))); var aim := Vector3(cx - sx * off * float(ang >= 45), hgt, cz - sz * off * float(ang < 45))
			note("corners are closed", not ray(g * (aim - d * .9), g.basis * d, 1.25, 3).is_empty(), b, "%d,%d at %.1f, %d degrees" % [int(cx > 0), int(cz < 0), hgt, int(ang)])

## Furniture: how far its drawn back is from the drawn wall behind it, and whether anybody can get to it.
func stand(m: CityMap, b: Dictionary) -> void:
	var p: Dictionary = b.plan; var home: bool = b.style != "" and b.style != "tower"; var f := BuildingArt.room_frame(b); var r := RandomNumberGenerator.new(); r.seed = b.id
	for i: Dictionary in p.items:
		if not i.k in AGAINST: continue
		var s := Shape.new(); Furniture.put(s, b, i, r, []); var lo := Vector2(1e9, 1e9); var hi := -lo
		for q: Shape.Part in s.parts.values(): for v in q.v: lo = lo.min(Vector2(v.x, -v.z)); hi = hi.max(Vector2(v.x, -v.z))
		if lo.x > hi.x: continue
		note("furniture is solid", not s.solids.is_empty(), b, i.k)
		var turn := int(i.get("r", 0)) % 4; var back: Vector2 = [Vector2(0, 1), Vector2(-1, 0), Vector2(0, -1), Vector2(1, 0)][turn]; var box := Rect2(lo, hi - lo); var best := 9.0
		var lines := []; if home: for u: Dictionary in p.units: if Rect2(u.u0, u.v0, u.u1 - u.u0, u.v1 - u.v0).has_point(Vector2(i.u, i.v)): for e: Array in [[Vector2(u.u0, u.v0), Vector2(u.u1, u.v0)], [Vector2(u.u0, u.v1), Vector2(u.u1, u.v1)], [Vector2(u.u0, u.v0), Vector2(u.u0, u.v1)], [Vector2(u.u1, u.v0), Vector2(u.u1, u.v1)]]: lines.append([e[0], e[1], .205 if Homes.outside(p, e[0], e[1]) else .06])
		if home: for e: Array in Homes.edges(p, b.width, p.depth): lines.append([e[0], e[1], .205])
		else: for e: Array in [[Vector2(0, 0), Vector2(0, p.depth), .21], [Vector2(b.room, 0), Vector2(b.room, p.depth), .21], [Vector2(0, p.depth), Vector2(b.room, p.depth), .05], [Vector2(0, 0), Vector2(b.room, 0), .21]]: lines.append(e)
		for w: Dictionary in p.walls: lines.append([w.a, w.b, .06])
		for e: Array in lines:
			var along: Vector2 = (e[1] - e[0]).normalized(); if absf(along.dot(back)) > .5: continue
			var c := box.get_center(); var t: float = (c - e[0]).dot(along); var far: float = (e[0] - c).dot(back)
			if t > 0.0 and t < e[0].distance_to(e[1]) and far > 0.0: best = minf(best, far - absf((box.size * .5).dot(back.abs())) - e[2])
		if best < 1.0: note("furniture stands against the wall", best > -.06 and best < .16, b, "%s %.2f" % [i.k, best])
	for w: Dictionary in p.walls: if w.gap >= 0.0:  # no wall runs into the middle of a doorway
		var up: bool = w.a.x == w.b.x; var c := Vector2(w.a.x, w.gap) if up else Vector2(w.gap, w.a.y)
		for o: Dictionary in p.walls: if (o.a.x == o.b.x) != up: note("doorways are clear of other walls", Geometry2D.get_closest_point_to_segment(c, o.a, o.b).distance_to(c) > .52, b, c)
	var g := m._grid(b); var from: Vector2 = CityMap.to_local(b, b.head) if b.has("on") else Vector2(p.door, .7)
	for q: Dictionary in p.spots:
		var a := from; for u: Dictionary in p.get("units", []): if q.t.ends_with(str(u.id)) and q.t.trim_suffix(str(u.id)) in ["home", "bed", "call", "bath"]: a = u.door + u["in"] * .6
		var z := m._free(g, Vector2(q.u, q.v), p.walls); note("every spot can be reached", not g.get_id_path(m._free(g, a, p.walls), z).is_empty() and ((Vector2(z) + Vector2(.5, .5)) * CityMap.CELL).distance_to(Vector2(q.u, q.v)) < 2.1, b, q.t)
	if b.has("on"): for q: Vector3 in m.route(b.outside, m.spot_pos(b, 0)): note("stairs lead there on solid ground", absf(CityMap.deck(q) - q.y) < .3, b, q)
