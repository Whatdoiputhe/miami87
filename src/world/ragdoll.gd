class_name Ragdoll
extends RefCounted
## Position-based body: joints are particles, bones are rods. Cannot explode, settles, then sleeps.

const RADIUS := [.12, .11, .12, .07, .10, .06, .045, .04, .06, .045, .04, .08, .06, .05, .08, .06, .05]
var human: Human
var p: Array[Vector3] = []
var o: Array[Vector3] = []
var sticks: Array = []     ## [a, b, length, stiffness, min_only]
var pins := {}
var still := 0.0
var asleep := false
var space: PhysicsDirectSpaceState3D
var _carry := 0.0
var _go := INF             ## how much go is left in it: height and speed together
var age := 0.0
var _hold: Array = []      ## legs and back that still have some strength for a moment

func start(h: Human, velocity: Vector3, push: Vector3) -> void:
	human = h
	var sk := h.skeleton; var g := sk.global_transform
	for i in Human.CORE:
		var q: Vector3 = g * sk.get_bone_global_pose(i).origin
		var kick := push * (1.0 if i in [Human.CHEST, Human.HEAD, Human.NECK] else .35)
		p.append(q); o.append(q - (velocity + kick) / 60.0)
	if space and p[Human.HEAD].y - p[Human.HIPS].y < .35:  # already lying on something: start on top of the mattress, not in it
		var up := 0.0
		for i in Human.CORE:
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p[i] + Vector3(0, .45, 0), p[i] - Vector3(0, .05, 0), 1))
			if hit and hit.normal.y > .7: up = maxf(up, hit.position.y + RADIUS[i] * .8 - p[i].y)
		for i in Human.CORE: p[i].y += minf(up, .16); o[i].y += minf(up, .16)
	for i in range(1, Human.CORE): _stick(i, Human.PARENT[i], 1.0)
	var core := [Human.HIPS, Human.SPINE, Human.CHEST, Human.NECK, Human.ARM_L, Human.ARM_R, Human.LEG_L, Human.LEG_R]
	for a in core.size():
		for b in range(a + 1, core.size()): _stick(core[a], core[b], .8)
	_stick(Human.HEAD, Human.CHEST, .5)
	for s in 2:
		var arm := Human.ARM_L if s == 0 else Human.ARM_R; var leg := Human.LEG_L if s == 0 else Human.LEG_R
		sticks.append([arm, arm + 2, .30, .5, true]); sticks.append([leg, leg + 2, .50, .6, true]); sticks.append([Human.CHEST, leg + 1, .42, .4, true]); sticks.append([arm + 2, Human.SPINE, .20, .3, true])
	sticks.append([Human.SHIN_L, Human.SHIN_R, .17, .5, true]); sticks.append([Human.FOOT_L, Human.FOOT_R, .15, .5, true])
	for q: Array in [[Human.HIPS, Human.FOOT_L, .20], [Human.HIPS, Human.FOOT_R, .14], [Human.CHEST, Human.SHIN_L, .10], [Human.CHEST, Human.SHIN_R, .10], [Human.HEAD, Human.HIPS, .16]]: _hold.append([q[0], q[1], p[q[0]].distance_to(p[q[1]]), q[2]])

## Knees and elbows fold one way, hips and necks only so far.
func _limits() -> void:
	var up := (p[Human.CHEST] - p[Human.HIPS]).normalized()
	for s in 2:
		var leg := Human.LEG_L if s == 0 else Human.LEG_R; var arm := Human.ARM_L if s == 0 else Human.ARM_R
		var fore := up.cross(p[Human.LEG_R] - p[Human.LEG_L]).normalized(); _hinge(leg, fore, .5)
		var t := (p[leg + 1] - p[leg]).normalized(); var back := -t.dot(fore) - .34  # a thigh goes about twenty degrees behind the body
		if back > 0.0 and not pins.has(leg + 1): p[leg + 1] += fore * back * .10; p[Human.HIPS] -= fore * back * .02
		var front := up.cross(p[Human.ARM_R] - p[Human.ARM_L]).normalized(); _hinge(arm, -front, .35)
	var nod := p[Human.HEAD] - p[Human.NECK]; var tilt := .55 - nod.normalized().dot((p[Human.NECK] - p[Human.CHEST]).normalized())
	if tilt > 0.0: p[Human.HEAD] += (p[Human.NECK] - p[Human.CHEST]).normalized() * tilt * .03

func _hinge(a: int, way: Vector3, k: float) -> void:
	var line := (p[a + 2] - p[a]).normalized(); var off := p[a + 1] - p[a]; off -= line * off.dot(line); var w := way - line * way.dot(line)
	if w.length() < .35: return  # looking along the limb: no telling which way it bends
	w = w.normalized(); var wrong := -off.dot(w)
	if wrong <= 0.0: return
	if not pins.has(a + 1): p[a + 1] += w * wrong * k
	if not pins.has(a): p[a] -= w * wrong * k * .3
	if not pins.has(a + 2): p[a + 2] -= w * wrong * k * .5

func _stick(a: int, b: int, k: float) -> void:
	sticks.append([a, b, p[a].distance_to(p[b]), k, false])

func update(dt: float) -> void:
	if asleep and pins.is_empty(): return
	_carry = minf(_carry + dt, .1)
	while _carry >= 1.0 / 60.0: _carry -= 1.0 / 60.0; step()
	pose()

func step() -> void:
	age += 1.0 / 60.0
	var moved := 0.0
	for i in p.size():
		if pins.has(i): o[i] = p[i]; p[i] = p[i].lerp(pins[i], .35); continue
		var v := (p[i] - o[i]) * .985
		if v.length() > .25: v = v.normalized() * .25
		o[i] = p[i]; p[i] += v + Vector3(0, -9.8 / 3600.0, 0)
	if age < .8 and pins.is_empty():  # going down: the legs give way, they do not vanish
		for s: Array in _hold:
			var foot: bool = s[1] in [Human.FOOT_L, Human.FOOT_R]
			if foot and p[s[1]].y > StreetArt.ground(p[s[1]]) + .12: continue  # a leg holds nothing up unless it is standing on something
			var d := p[s[1]] - p[s[0]]; var l := maxf(d.length(), .01); var c: Vector3 = d * ((l - s[2]) / l * s[3] * (1.0 - age / .8))
			c = c.limit_length(maxf(0.0, o[s[0]].y - p[s[0]].y) * .7); p[s[0]] += c  # it slows a fall. It does not lift
			if not foot: p[s[1]] -= c
	for it in 8:
		if it % 2 == 0 and not rigid: _limits()
		for s: Array in sticks:
			var d := p[s[1]] - p[s[0]]; var l := d.length()
			if l < 1e-5 or s[4] and l > s[2]: continue
			var c: Vector3 = d * ((l - s[2]) / l * .5 * s[3])
			var pa := pins.has(s[0]); var pb := pins.has(s[1])
			if not pa: p[s[0]] += c * (2.0 if pb else 1.0)
			if not pb: p[s[1]] -= c * (2.0 if pa else 1.0)
		for i in p.size():
			var floor_y: float = StreetArt.ground(p[i]) + RADIUS[i]
			if p[i].y < floor_y:
				p[i].y = floor_y
				if it == 7:  # friction and no bounce
					var h := p[i] - o[i]; o[i] = Vector3(p[i].x - h.x * .55, p[i].y, p[i].z - h.z * .55)
	if space:
		for i in p.size():
			if o[i].distance_squared_to(p[i]) < 4e-6: continue
			var dir := (p[i] - o[i]).normalized()
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(o[i], p[i] + dir * RADIUS[i], 1))
			if hit and hit.normal.y < .7: p[i] = hit.position + hit.normal * (RADIUS[i] + .005); o[i] = p[i]
			elif hit: p[i].y = maxf(p[i].y, hit.position.y + RADIUS[i]); o[i] = o[i].lerp(p[i], .5)
		# A limb caught on the far side of something thin goes back to its own side.
		for i in range(1, p.size()):
			var q: int = Human.PARENT[i]
			if absf(p[i].distance_to(p[q]) - sticks[i - 1][2]) < .03: continue
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p[q], p[i], 1))
			if hit: p[i] = hit.position + hit.normal * .02 if hit.normal != Vector3.ZERO else p[q]
			p[i] = p[q] + (p[i] - p[q]).limit_length(sticks[i - 1][2]); o[i] = p[i]
	# Nothing dropped ever has more go in it than it was dropped with.
	if pins.is_empty():
		var high := 0.0; var fast := 0.0
		for i in p.size(): high += p[i].y * 9.8; fast += p[i].distance_squared_to(o[i]) * 1800.0
		if high + fast > _go: var k := sqrt(clampf((_go - high) / maxf(fast, 1e-6), 0.0, 1.0)); for i in p.size(): o[i] = p[i].lerp(o[i], k)
		_go = minf(_go, high + fast)
	else: _go = INF
	for i in p.size(): moved = maxf(moved, p[i].distance_to(o[i]))
	still = still + 1.0 / 60.0 if moved < .0020 else 0.0
	if (still > .4 or age > 9.0) and pins.is_empty(): asleep = true

## Stiff as a plank, or no longer. A stiff one keeps whatever shape it was lying in.
var rigid := false
func stiffen(on: bool) -> void:
	if on == rigid: return
	rigid = on
	if not on: sticks = sticks.filter(func(s: Array) -> bool: return s.size() < 6); return
	for q: Array in [[Human.HEAD, Human.HIPS], [Human.HEAD, Human.LEG_L], [Human.HAND_L, Human.HIPS], [Human.HAND_L, Human.CHEST], [Human.HAND_R, Human.HIPS], [Human.HAND_R, Human.CHEST], [Human.HAND_L, Human.NECK], [Human.HAND_R, Human.NECK], [Human.FOOT_L, Human.HIPS], [Human.FOOT_R, Human.HIPS], [Human.FOOT_L, Human.CHEST], [Human.FOOT_R, Human.CHEST], [Human.SHIN_L, Human.CHEST], [Human.SHIN_R, Human.CHEST], [Human.SHIN_L, Human.SHIN_R], [Human.FOOT_L, Human.FOOT_R], [Human.FOOT_L, Human.LEG_R], [Human.FOOT_R, Human.LEG_L], [Human.HAND_L, Human.FOOT_L], [Human.HAND_L, Human.FOOT_R], [Human.HAND_R, Human.FOOT_L], [Human.HAND_R, Human.FOOT_R], [Human.HEAD, Human.FOOT_L], [Human.HEAD, Human.FOOT_R], [Human.HAND_L, Human.HEAD], [Human.HAND_R, Human.HEAD]]: sticks.append([q[0], q[1], p[q[0]].distance_to(p[q[1]]), .9, false, 1])

func wake() -> void:
	asleep = false; still = 0.0; age = 0.0; _go = INF

func pose() -> void:
	var sk := human.skeleton
	sk.rotation = Vector3.ZERO; sk.position = Vector3.ZERO
	var inv := sk.global_transform.affine_inverse()
	var l: Array[Vector3] = []
	for q in p: l.append(inv * q)
	var g: Array[Quaternion] = []; g.resize(17)
	var hip_up := (l[Human.SPINE] - l[Human.HIPS]).normalized(); var hip_x := (l[Human.LEG_R] - l[Human.LEG_L]).normalized()
	g[0] = _basis(hip_up, hip_x)
	var top := _basis((l[Human.NECK] - l[Human.CHEST]).normalized(), (l[Human.ARM_R] - l[Human.ARM_L]).normalized())
	g[Human.SPINE] = g[0].slerp(top, .5); g[Human.CHEST] = top; g[Human.NECK] = top
	for i: int in [Human.HEAD]: g[i] = _arc(top, Vector3.UP, l[Human.HEAD] - l[Human.NECK])
	for b: int in [Human.ARM_L, Human.ARM_R, Human.LEG_L, Human.LEG_R]:
		var base := top if b in [Human.ARM_L, Human.ARM_R] else g[0]
		g[b] = _arc(base, (Human.JOINT[b + 1] - Human.JOINT[b]).normalized(), l[b + 1] - l[b])
		if b in [Human.LEG_L, Human.LEG_R]:  # the kneecap faces the way the knee is bent
			var line := (l[b + 2] - l[b]).normalized(); var off := l[b + 1] - l[b]; off -= line * off.dot(line)
			g[b] = Human._aim_bone(Human.JOINT[b + 1] - Human.JOINT[b], l[b + 1] - l[b], (g[b] * Vector3.FORWARD).lerp(off.normalized(), smoothstep(.02, .10, off.length())))
		g[b + 1] = _arc(g[b], (Human.JOINT[b + 2] - Human.JOINT[b + 1]).normalized(), l[b + 2] - l[b + 1])
		g[b + 2] = g[b + 1] * (Quaternion(Vector3.UP, (.35 if b == Human.LEG_L else -.35)) * Quaternion(Vector3.RIGHT, -.5) if b in [Human.LEG_L, Human.LEG_R] else Quaternion.IDENTITY)  # feet go slack
	sk.set_bone_pose_position(0, l[0])
	for i in 17:
		var q: int = Human.PARENT[i]
		sk.set_bone_pose_rotation(i, g[i].normalized() if q < 0 else (g[q].inverse() * g[i]).normalized())

static func _basis(up: Vector3, x: Vector3) -> Quaternion:
	var z := x.cross(up)
	if z.length() < .01: z = Vector3.BACK if absf(up.z) < .9 else Vector3.RIGHT
	z = z.normalized(); return Basis(up.cross(z).normalized(), up, z).orthonormalized().get_rotation_quaternion()

static func _arc(base: Quaternion, rest: Vector3, dir: Vector3) -> Quaternion:
	var from := (base * rest).normalized(); var to := dir.normalized()
	if from.dot(to) < -.9995: return Quaternion((base * Vector3.RIGHT).normalized(), PI) * base
	return Quaternion(from, to) * base

## How far any joint sits below the ground, for tests.
func sunk() -> float:
	var s := 0.0
	for i in p.size(): s = maxf(s, StreetArt.ground(p[i]) - p[i].y)
	return s
