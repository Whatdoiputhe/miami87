class_name Shape
extends RefCounted
## Collects boxes, tubes and quads per material and turns them into one mesh.

var xf := Transform3D.IDENTITY
var parts := {}
var solids: Array = []     ## [Transform3D, Vector3 size]: collision boxes

class Part:
	var v := PackedVector3Array(); var n := PackedVector3Array(); var uv := PackedVector2Array(); var uv2 := PackedVector2Array(); var c := PackedColorArray(); var i := PackedInt32Array()

func part(mat: String) -> Part:
	if not parts.has(mat): parts[mat] = Part.new()
	return parts[mat]

static func tint(hex: Variant, k := 1.0, glow := 0.0) -> Color:
	var c: Color = hex if hex is Color else Color(str(hex))
	c = c.srgb_to_linear()
	return Color(c.r * k, c.g * k, c.b * k, 1.0 - glow)

## Corners anticlockwise seen from the front. c2 tints the last two corners.
func quad(mat: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, uvs: Array = [], c2: Variant = null, uv2 := Vector2.ZERO) -> void:
	var p := part(mat); var o := p.v.size()
	var n := xf.basis * (c - a).cross(b - a).normalized() * -1.0
	if uvs.is_empty():
		var w := a.distance_to(b); var h := a.distance_to(d)
		var s := a.dot((b - a).normalized()); var t := -a.dot((d - a).normalized())
		uvs = [Vector2(s, t), Vector2(s + w, t), Vector2(s + w, t - h), Vector2(s, t - h)]
	var q := [a, b, c, d]
	for k in 4:
		p.v.append(xf * q[k]); p.n.append(n); p.uv.append(uvs[k]); p.uv2.append(uv2)
		p.c.append(col if k < 2 or c2 == null else c2)
	p.i.append_array([o, o + 2, o + 1, o, o + 3, o + 2])

## A square of leaves: turned any way, but lit as part of the round thing it grows on.
func spray(at: Vector3, size: float, out: Vector3, r: RandomNumberGenerator, col: Color, sway := .6, facing := false) -> void:
	var p := part("foliage"); var o := p.v.size(); var q := Basis(Vector3(r.randf_range(-1, 1), r.randf_range(-1, 1), r.randf_range(-1, 1)).normalized(), r.randf() * TAU) * size * .5
	if facing: var z := (out.normalized() + Vector3(r.randf_range(-.35, .35), r.randf_range(-.35, .35), r.randf_range(-.35, .35))).normalized(); var x := (Vector3.UP if absf(z.y) < .8 else Vector3.RIGHT).cross(z).normalized(); q = Basis(z, r.randf() * TAU) * Basis(x, z.cross(x), z) * size * .5
	var cell := Vector2(r.randi() % 2, r.randi() % 2) * .5; var n := (xf.basis * out).normalized(); var c := Color(col.r, col.g, col.b, 1.0 - sway)
	for k: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		p.v.append(xf * (at + q.x * k.x + q.y * k.y)); p.n.append(n); p.uv.append(cell + (k * .49 + Vector2(.5, .5)) * .5); p.uv2.append(Vector2.ZERO); p.c.append(c)
	p.i.append_array([o, o + 2, o + 1, o, o + 3, o + 2])

## Everything another shape has, where it has it.
func absorb(o: Shape) -> void:
	for key: String in o.parts:
		var a := part(key); var b: Part = o.parts[key]; var k := a.v.size()
		a.v.append_array(b.v); a.n.append_array(b.n); a.uv.append_array(b.uv); a.uv2.append_array(b.uv2); a.c.append_array(b.c); for i in b.i: a.i.append(i + k)
	solids.append_array(o.solids)

func middle() -> Vector3:
	var n := 0; var c := Vector3.ZERO; for p: Part in parts.values(): n += p.v.size(); for v in p.v: c += v
	return c / maxi(1, n)

## Box from its centre. faces: any of "xXyYzZ" (lower case is the negative side).
func box(mat: String, at: Vector3, size: Vector3, col: Color, faces := "xXyYzZ", solid := false, ao := 1.0) -> void:
	var h := size * .5
	var lo := at - h; var hi := at + h
	var low := Color(col.r * ao, col.g * ao, col.b * ao, col.a)
	if "Z" in faces: quad(mat, Vector3(lo.x, lo.y, hi.z), Vector3(hi.x, lo.y, hi.z), Vector3(hi.x, hi.y, hi.z), Vector3(lo.x, hi.y, hi.z), low, [], col)
	if "z" in faces: quad(mat, Vector3(hi.x, lo.y, lo.z), Vector3(lo.x, lo.y, lo.z), Vector3(lo.x, hi.y, lo.z), Vector3(hi.x, hi.y, lo.z), low, [], col)
	if "X" in faces: quad(mat, Vector3(hi.x, lo.y, hi.z), Vector3(hi.x, lo.y, lo.z), Vector3(hi.x, hi.y, lo.z), Vector3(hi.x, hi.y, hi.z), low, [], col)
	if "x" in faces: quad(mat, Vector3(lo.x, lo.y, lo.z), Vector3(lo.x, lo.y, hi.z), Vector3(lo.x, hi.y, hi.z), Vector3(lo.x, hi.y, lo.z), low, [], col)
	if "Y" in faces: quad(mat, Vector3(lo.x, hi.y, hi.z), Vector3(hi.x, hi.y, hi.z), Vector3(hi.x, hi.y, lo.z), Vector3(lo.x, hi.y, lo.z), col)
	if "y" in faces: quad(mat, Vector3(lo.x, lo.y, lo.z), Vector3(hi.x, lo.y, lo.z), Vector3(hi.x, lo.y, hi.z), Vector3(lo.x, lo.y, hi.z), low)
	if solid: solids.append([xf * Transform3D(Basis.IDENTITY, at), size])

func solid(at: Vector3, size: Vector3) -> void:
	solids.append([xf * Transform3D(Basis.IDENTITY, at), size])

## Smooth tapered cylinder between two points.
func rod(mat: String, a: Vector3, b: Vector3, r0: float, r1: float, seg: int, col: Color, caps := true) -> void:
	var p := part(mat)
	var ax := (b - a).normalized()
	var s := ax.cross(Vector3.RIGHT if absf(ax.x) < .9 else Vector3.UP).normalized(); var t := s.cross(ax)
	var o := p.v.size(); var length := a.distance_to(b)
	for k in seg + 1:
		var an := TAU * k / seg
		var d := s * cos(an) + t * sin(an)
		for e in 2:
			p.v.append(xf * ((a if e == 0 else b) + d * (r0 if e == 0 else r1))); p.n.append(xf.basis * d); p.c.append(col); p.uv2.append(Vector2.ZERO)
			p.uv.append(Vector2(an * maxf(r0, .12), -length * e))
	for k in seg: p.i.append_array([o + k * 2, o + k * 2 + 2, o + k * 2 + 1, o + k * 2 + 1, o + k * 2 + 2, o + k * 2 + 3])
	if caps:
		for e in 2:
			var c := p.v.size(); var n := ax * (1.0 if e == 1 else -1.0)
			p.v.append(xf * (b if e == 1 else a)); p.n.append(xf.basis * n); p.c.append(col); p.uv.append(Vector2.ZERO); p.uv2.append(Vector2.ZERO)
			for k in seg + 1:
				var an := TAU * k / seg; var d := (s * cos(an) + t * sin(an)) * (r0 if e == 0 else r1)
				p.v.append(xf * ((a if e == 0 else b) + d)); p.n.append(xf.basis * n); p.c.append(col); p.uv.append(Vector2(d.dot(s), d.dot(t))); p.uv2.append(Vector2.ZERO)
			for k in seg:
				if e == 1: p.i.append_array([c, c + k + 1, c + k + 2])
				else: p.i.append_array([c, c + k + 2, c + k + 1])

## Something stuffed: a pillow, a cushion, a sack. Corners pulled in, middle full.
func soft(mat: String, at: Vector3, size: Vector3, col: Color, across := 8, down := 6) -> void:
	var p := part(mat); var o := p.v.size(); var P := func(x: float) -> float: return signf(x) * pow(absf(x), .42)
	for j in down + 1:
		for i in across + 1:
			var th := TAU * i / across; var ph := PI * j / down - PI * .5; var d := Vector3(cos(ph) * cos(th), sin(ph), cos(ph) * sin(th)); var q := Vector3(P.call(d.x) * absf(cos(ph)) ** .25, d.y, P.call(d.z) * absf(cos(ph)) ** .25) * size * .5
			q.y *= 1.0 - .45 * pow(absf(q.x) / (size.x * .5) * absf(q.z) / (size.z * .5), 2.0)
			p.v.append(xf * (at + q)); p.n.append((xf.basis * Vector3(d.x / size.x, d.y / size.y, d.z / size.z)).normalized()); p.uv.append(Vector2(q.x, q.z)); p.c.append(col); p.uv2.append(Vector2.ZERO)
	for j in down:
		for i in across: var a := o + j * (across + 1) + i; for k: int in [a, a + across + 1, a + 1, a + 1, a + across + 1, a + across + 2]: p.i.append(k)

func tube(mat: String, points: Array, r: float, col: Color, seg := 5) -> void:
	for k in points.size() - 1: rod(mat, points[k], points[k + 1], r, r, seg, col, false)

var baked := {}
## The slow half of making a mesh. Safe on a worker thread.
func bake() -> Shape:
	for key: String in parts:
		var p: Part = parts[key]
		if p.v.is_empty() or baked.has(key): continue
		var a := []; a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = p.v; a[Mesh.ARRAY_NORMAL] = p.n; a[Mesh.ARRAY_TEX_UV] = p.uv; a[Mesh.ARRAY_TEX_UV2] = p.uv2; a[Mesh.ARRAY_COLOR] = p.c; a[Mesh.ARRAY_INDEX] = p.i
		var tan := PackedFloat32Array(); tan.resize(p.v.size() * 4); var last := Vector3.ZERO; var t := Vector3.RIGHT
		for k in p.v.size():
			var n := p.n[k]
			if n != last: last = n; t = (Vector3.UP if absf(n.y) < .9 else Vector3.BACK).cross(n).normalized()
			tan[k * 4] = t.x; tan[k * 4 + 1] = t.y; tan[k * 4 + 2] = t.z; tan[k * 4 + 3] = 1.0
		a[Mesh.ARRAY_TANGENT] = tan; baked[key] = a
	return self

func mesh(only := "") -> ArrayMesh:
	var m := ArrayMesh.new(); bake()
	for key: String in baked:
		if only != "" and key != only: continue
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, baked[key])
		m.surface_set_material(m.get_surface_count() - 1, Mats.get_mat(key))
	return m

func node(layer := 1) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = kept if kept else mesh(); i.layers = layer
	return i

## For what is the same in every life: the card holds it from now on, and the working is thrown away.
var kept: ArrayMesh
func keep() -> Shape:
	if kept == null: kept = mesh(); parts = {}; baked = {}
	return self

func body(layer := 1) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = layer; b.collision_mask = 0
	for s: Array in solids:
		var c := CollisionShape3D.new(); var x := BoxShape3D.new()
		x.size = s[1]; c.shape = x; c.transform = s[0]
		b.add_child(c)
	return b
