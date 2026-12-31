## Can a body of real width walk from the door of every home to every place in it, round the solid furniture? PART=0..3 for a quarter of them each.
## godot --headless --script tests/rooms.gd
extends SceneTree
const C := .1
func _init() -> void:
	var s := CitySim.new(1); var m := s.map; var n := 0; var bad := 0; var by := {}; var shown := 0; var part := int(OS.get_environment("PART"))
	for b: Dictionary in m.buildings:
		if b.kind != "apts" or b.has("tower") or b.id % 4 != part: continue
		var p: Dictionary = b.plan; var w := int(b.width / C); var h := int(p.depth / C); var solid := PackedByteArray(); solid.resize(w * h)
		var R_ := .26
		for i: Dictionary in p.items:
			if i.k in CityMap.FLAT: continue
			for y in range(maxi(0, int((i.v - i.d * .5 - R_) / C)), mini(h, int((i.v + i.d * .5 + R_) / C) + 1)): for x in range(maxi(0, int((i.u - i.w * .5 - R_) / C)), mini(w, int((i.u + i.w * .5 + R_) / C) + 1)):
				var q := Vector2(x + .5, y + .5) * C; var e := Vector2(maxf(0.0, absf(q.x - i.u) - i.w * .5), maxf(0.0, absf(q.y - i.v) - i.d * .5)); if e.length() < R_: solid[y * w + x] = 1
		for q: Dictionary in p.walls:
			for y in range(maxi(0, int((minf(q.a.y, q.b.y) - .3) / C)), mini(h, int((maxf(q.a.y, q.b.y) + .3) / C) + 1)): for x in range(maxi(0, int((minf(q.a.x, q.b.x) - .3) / C)), mini(w, int((maxf(q.a.x, q.b.x) + .3) / C) + 1)):
				var c := Vector2(x + .5, y + .5) * C; if c.distance_to(Geometry2D.get_closest_point_to_segment(c, q.a, q.b)) < .29:
					var al: float = c.y if q.a.x == q.b.x else c.x
					if q.gap < 0.0 or absf(al - q.gap) > .25: solid[y * w + x] = 1
		var out := false
		for u: Dictionary in p.units:
			var seen := {}; var from: Vector2 = u.door + u["in"] * .45; var c0 := Vector2i((from / C).floor()); var todo := [c0]; seen[c0] = true
			while todo:
				var c: Vector2i = todo.pop_back()
				for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var e := c + o; if e.x < 0 or e.y < 0 or e.x >= w or e.y >= h or seen.has(e): continue
					var at := Vector2(e.x + .5, e.y + .5) * C; if at.x < u.u0 or at.x > u.u1 or at.y < u.v0 or at.y > u.v1: continue
					if solid[e.y * w + e.x] and at.distance_to(from) > .3: continue
					seen[e] = true; todo.append(e)
			for q: Dictionary in p.spots:
				if q.u < u.u0 or q.u > u.u1 or q.v < u.v0 or q.v > u.v1: continue
				n += 1; var got := false; var lie: bool = q.get("p", "") == "lie"; var sp := Vector2(q.u, q.v); var near := 9.0; if lie: var up: Vector2 = [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)][int(q.f) % 4]; sp -= up * .33  # beds: from the side, by the chest
				for e: Vector2i in seen: near = minf(near, (Vector2(e.x + .5, e.y + .5) * C).distance_to(sp))
				if near > (1.45 if lie else 1.2): bad += 1; by[b.style] = by.get(b.style, 0) + 1; if shown < 7: shown += 1; print(b.name, " ", b.style, " unit ", u.id, " ", q.t, " ", q.get("p", ""), " (", snappedf(q.u, .01), " ", snappedf(q.v, .01), ") nearest ", snappedf(near, .01), " cells ", seen.size())
	print("ok  " if bad == 0 else "FAIL", " ", n, " spots, ", bad, " out of reach ", by); quit(int(bad > 0))
