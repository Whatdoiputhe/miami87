class_name Motion
extends RefCounted
## Recorded human movement (tools/bake/motion.py), and one person's place in it.
## Two layers: what the body does while staying put, and a walk or run driven by the step phase.

const STAND := ["stand_wait", "stand_easy", "stand_hip", "stand_sway", "stand_shift", "stand_plain", "stand_rest"]
const CALM := ["calm_stand_wait", "calm_stand_easy", "calm_stand_hip", "calm_stand_sway", "calm_stand_shift", "calm_stand_plain", "calm_stand_rest"]
const STILL := ["calm_stand_easy", "calm_stand_sway", "calm_stand_plain", "calm_stand_rest"]
const SIT := ["sit_knees", "sit_slouch", "sit_lean", "sit_ankle", "sit_plain", "sit_chin", "sit_perch", "sit_talk"]
const SIT_SKIRT := ["sit_lean", "sit_perch", "sit_knees"]
const EAT := ["sit_lean", "sit_perch", "sit_knees"]
const WALK := ["walk_a", "walk_b", "walk_c", "walk_d", "walk_e", "walk_brisk", "walk_shy"]
## Things a whole body does that only a recording gets right.
const WHOLE := {"argue": "argue_a", "argue_b": "argue_b", "laugh": "laugh", "cry": "cry", "cry_low": "cry_low", "yawn": "yawn", "sweep": "sweep", "mop": "mop", "wipe": "wipe"}
const SWAP := [0, 1, 2, 3, 4, 8, 9, 10, 5, 6, 7, 14, 15, 16, 11, 12, 13]

## Talking with the hands is done from one place: the arms and the head of the recording over somebody standing still.
const PLANT := {"argue_a": "calm_stand_plain", "argue_b": "calm_stand_easy", "talk_a": "calm_stand_plain", "talk_b": "calm_stand_sway"}

class Clip:
	var name := ""; var frames := 0; var fps := 20.0; var stride := 0.0; var pace := 0.0
	var hips := PackedVector3Array(); var feet := PackedVector3Array(); var bones: Array[Quaternion] = []

static var clips := {}

static func load_all() -> void:
	if not clips.is_empty(): return
	var f := FileAccess.open("res://assets/people/motion.bin", FileAccess.READ); assert(f != null, "missing recorded movement")
	for k in f.get_32():
		var c := Clip.new(); c.name = f.get_buffer(f.get_8()).get_string_from_ascii(); c.frames = f.get_16(); c.fps = f.get_float(); c.stride = f.get_float(); c.pace = c.stride * c.fps / c.frames
		for i in c.frames:
			var h := f.get_buffer(12); c.hips.append(Vector3(h.decode_float(0), h.decode_float(4), h.decode_float(8)))
			var q := f.get_buffer(136)
			for b in 17: c.bones.append(Quaternion(q.decode_s16(b * 8) / 32767.0, q.decode_s16(b * 8 + 2) / 32767.0, q.decode_s16(b * 8 + 4) / 32767.0, q.decode_s16(b * 8 + 6) / 32767.0).normalized())
			var a := f.get_buffer(24)
			for s in 2: c.feet.append(Vector3(a.decode_float(s * 12), a.decode_float(s * 12 + 4), a.decode_float(s * 12 + 8)))
		clips[c.name] = c
	for n: String in STAND: _settle(clips[n])
	for n: String in PLANT: _plant(clips[n], clips[PLANT[n]])

## The recordings of people standing were made to be seen from across a room: they pace, they turn right round, they swing their arms.
## Nobody does that at a bus stop. This finds the moment in each one where the weight has come to rest, and keeps that:
## feet where they are, a little drift from one hip to the other, a slow breath, and now and then a look along the street.
static func _settle(c: Clip) -> void:
	var best := 0; var least := 1e9
	for i in c.frames:
		var a := posmod(i - 6, c.frames); var b := (i + 6) % c.frames; var f0 := c.feet[i * 2]; var f1 := c.feet[i * 2 + 1]
		if i < 7 or i > c.frames - 8: continue
		var cost := (c.hips[a].distance_to(c.hips[b]) + c.feet[a * 2].distance_to(c.feet[b * 2]) + c.feet[a * 2 + 1].distance_to(c.feet[b * 2 + 1])) * 8.0
		for k in [2, 5, 6, 8, 9]: cost += c.bones[a * 17 + k].angle_to(c.bones[b * 17 + k])
		var apart := Vector2(f0.x - f1.x, f0.z - f1.z).length(); var mid := (f0 + f1) * .5
		cost += maxf(0.0, f0.y - .095) * 40.0 + maxf(0.0, f1.y - .095) * 40.0 + maxf(0.0, apart - .34) * 9.0 + maxf(0.0, .16 - apart) * 12.0 + Vector2(c.hips[i].x - mid.x, c.hips[i].z - mid.z).length() * 6.0
		cost += c.bones[i * 17 + 2].angle_to(c.bones[i * 17]) * .8 + Vector3.UP.angle_to(c.bones[i * 17 + 2] * Vector3.UP) * 3.0
		if cost < least: least = cost; best = i
	var o := Clip.new(); o.name = "calm_" + c.name; o.fps = 20.0; o.frames = 560; var at := best * 17
	var fwd := (c.bones[at + 2] as Quaternion) * Vector3.FORWARD; var face := Quaternion(Vector3.UP, -atan2(-fwd.x, -fwd.z)); var mid := (c.feet[best * 2] + c.feet[best * 2 + 1]) * .5; mid.y = 0.0
	var home := Vector3(0, 0, .015); var hip := face * (c.hips[best] - mid) + home; hip.y = c.hips[best].y; var feet_: Array[Vector3] = []
	for s in 2: var p := face * (c.feet[best * 2 + s] - mid) + home; p.y = minf(c.feet[best * 2 + s].y, .09); feet_.append(p)
	var base: Array[Quaternion] = []
	for b in 17: base.append(face * c.bones[at + b])
	for b in 3:  # nobody at rest hangs off to one side
		var up_ := base[b] * Vector3.UP; var axis := up_.cross(Vector3.UP); if axis.length() > .001: var fix := Quaternion(axis.normalized(), up_.angle_to(Vector3.UP) * .7); for k in range(b, 17 if b == 0 else 11): if k < 11: base[k] = (fix * base[k]).normalized()
	hip.x *= .4; hip.z *= .4
	base[3] = base[2].slerp(base[3], .4); base[4] = base[2].slerp(base[4], .35)
	var seed_ := float(hash(c.name) % 1000) * .01
	for i in o.frames:
		var u := float(i) / o.frames * TAU; var sway := sin(u * 2.0 + seed_) * .7 + sin(u * 3.0 + seed_ * 2.0) * .3; var bob := sin(u * 7.0)
		o.hips.append(hip + Vector3(sway * .014, -absf(sway) * .003, sin(u * 3.0 + seed_) * .005))
		o.feet.append(feet_[0]); o.feet.append(feet_[1])
		var look := smoothstep(.45, .8, sin(u + seed_)) * .42 - smoothstep(.55, .85, sin(u * 2.0 + seed_ + 2.0)) * .34; var nod := sin(u * 2.0 + seed_ * 3.0) * .035
		var lean := Quaternion(Vector3.BACK, sway * .016); var turn := Quaternion(Vector3.UP, look * .10)
		for b in 17:
			var q := base[b]
			if b in [0, 1]: q = lean * q
			elif b == 2: q = turn * Quaternion(Vector3.RIGHT, bob * .006) * q
			elif b == 3: q = Quaternion(Vector3.UP, look * .5) * q
			elif b == 4: q = Quaternion(Vector3.UP, look) * Quaternion(Vector3.RIGHT, nod) * q
			elif b < 11: q = turn * Quaternion(Vector3.RIGHT, bob * .008 + sway * .012) * q
			o.bones.append(q.normalized())
	clips[o.name] = o

static func _yaw_of(q: Quaternion) -> float: var f := q * Vector3.FORWARD; return atan2(-f.x, -f.z)

static func _plant(c: Clip, on: Clip) -> void:
	var yaws := PackedFloat32Array(); var mid := Vector3.ZERO; var slow := PackedVector3Array(); var smooth := PackedFloat32Array()
	for i in c.frames:
		var y := _yaw_of(c.bones[i * 17 + 2]); yaws.append(y if i == 0 else yaws[-1] + wrapf(y - yaws[-1], -PI, PI)); mid += c.hips[i] / c.frames
	var turn := yaws[-1] - yaws[0]; turn = wrapf(_yaw_of(c.bones[2]) - _yaw_of(c.bones[(c.frames - 1) * 17 + 2]), -PI, PI) + turn  # whole turns made on the way round
	for i in c.frames: yaws[i] -= turn * i / c.frames
	for i in c.frames:
		var a := 0.0; var p := Vector3.ZERO
		for k in range(-12, 13): a += yaws[posmod(i + k, c.frames)] / 25.0; p += c.hips[posmod(i + k, c.frames)] / 25.0
		smooth.append(a); slow.append(p)
	var bones_: Array[Quaternion] = []; bones_.resize(c.bones.size())
	for i in c.frames:
		var f := Quaternion(Vector3.UP, -smooth[i]); var o := i * 17; var q := (i % on.frames) * 17; var chest := (f * c.bones[o + 2]).normalized(); var still := on.bones[q + 2]
		var held := still.slerp(chest, .6); var fix := held * chest.inverse()
		for b in 17:
			if b == 0: bones_[o] = on.bones[q].slerp(held, .12)
			elif b == 1: bones_[o + 1] = on.bones[q + 1].slerp(held, .45)
			elif b == 2: bones_[o + 2] = held
			elif b < 11: bones_[o + b] = (fix * f * c.bones[o + b]).normalized()
			else: bones_[o + b] = on.bones[q + b]
	for go in 3:  # a wrist that rolls right over between two frames is the recording's mistake
		for b in range(5, 11):
			var was: Array[Quaternion] = []; for i in c.frames: was.append(bones_[i * 17 + b])
			for i in c.frames: bones_[i * 17 + b] = was[posmod(i - 1, c.frames)].slerp(was[(i + 1) % c.frames], .5).slerp(was[i], .5)
	for i in c.frames:
		var d := Quaternion(Vector3.UP, -smooth[i]) * (c.hips[i] - slow[i]); d.y = 0.0
		c.hips[i] = on.hips[0] + (d * .5).limit_length(.035); c.feet[i * 2] = on.feet[0]; c.feet[i * 2 + 1] = on.feet[1]
	c.bones = bones_

## The pose now: read these after stay() and go().
var hips := Vector3(0, .94, 0)
var feet: Array[Vector3] = [Vector3(-.1, .085, .015), Vector3(.1, .085, .015)]
var bones: Array[Quaternion] = []
var now := ""            ## the staying-put clip
var fade := 1.0          ## 0 just changed .. 1 settled
var rise := 0.0          ## how much of a change of height is under way, 0..1..0

var coarse := false      ## far away: nearest frame will do
var _clip: Clip
var _t := 0.0; var _flip := false; var _long := .8; var _low := false
var _h0 := Vector3.ZERO; var _f0: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]; var _b0: Array[Quaternion] = []

func _init() -> void:
	load_all(); bones.resize(17); _b0.resize(17); bones.fill(Quaternion.IDENTITY); _b0.fill(Quaternion.IDENTITY)

## Stay put in this clip. The first call starts settled; later changes ease over from wherever the body is.
func stay(name: String, flip: bool, dt: float, seed_ := 0.0, hidden := false, rough := false) -> void:
	if name != now or flip != _flip:
		var low := name.begins_with("sit")
		if now != "":
			fade = 0.0; _long = 1.15 if low != _low else .9; rise = 1.0 if low != _low else 0.0
			_h0 = hips; for i in 17: _b0[i] = bones[i]
			_f0[0] = feet[0]; _f0[1] = feet[1]
		_low = low; now = name; _flip = flip; _clip = clips[name]; _t = fposmod(seed_, 1.0) * _clip.frames / _clip.fps
	_t += dt; fade = minf(1.0, fade + dt / _long)
	coarse = rough
	if hidden: fade = 1.0; rise = 0.0; return  # a walk covers all of it
	_read(_clip, _t * _clip.fps, 1.0, _flip, 1.0)
	if fade < 1.0:
		var u := fade * fade * (3.0 - 2.0 * fade)
		hips = _h0.lerp(hips, u); for i in 17: bones[i] = _b0[i].slerp(bones[i], u)
		for s in 2: var up := sin(u * PI) * minf(.05, _f0[s].distance_to(feet[s]) * .3); feet[s] = _f0[s].lerp(feet[s], u) + Vector3(0, up, 0)
	else: rise = 0.0

## Lay a walk over it. phase 0 is the left heel coming down; size scales the length of the steps.
func go(name: String, phase: float, w: float, size: float, travel: Vector2) -> void:
	var c: Clip = clips[name]; _read(c, phase * c.frames, w, false, size, travel)

func _read(c: Clip, at: float, w: float, flip: bool, size: float, travel := Vector2(0, -1)) -> void:
	if w <= .001: return
	var i := int(at) % c.frames; var j := (i + 1) % c.frames; var u := at - floorf(at); var h := c.hips[i].lerp(c.hips[j], u); var i17 := i * 17; var j17 := j * 17
	if flip: h.x = -h.x
	hips = hips.lerp(h, w)
	if coarse and w >= .999 and not flip: for b in 17: bones[b] = c.bones[i17 + b]
	else: for b in 17:
		var s: int = SWAP[b] if flip else b; var q := c.bones[i17 + s].slerp(c.bones[j17 + s], u)
		if flip: q = Quaternion(q.x, -q.y, -q.z, q.w)
		bones[b] = q if w >= .999 else bones[b].slerp(q, w)
	for s in 2:
		var k := 1 - s if flip else s; var p := c.feet[i * 2 + k].lerp(c.feet[j * 2 + k], u)
		if flip: p.x = -p.x
		if size != 1.0 or travel != Vector2(0, -1): p = Vector3(p.x + travel.x * p.z * -size, p.y, p.z * -travel.y * size)
		feet[s] = feet[s].lerp(p, w)
