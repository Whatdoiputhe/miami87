class_name Motion
extends RefCounted
## Recorded human movement (tools/bake/motion.py), and one person's place in it.
## Two layers: what the body does while staying put, and a walk or run driven by the step phase.

const STAND := ["stand_wait", "stand_easy", "stand_hip", "stand_sway", "stand_shift", "stand_plain", "stand_rest"]
const STILL := ["stand_easy", "stand_sway", "stand_plain", "stand_rest"]
const SIT := ["sit_knees", "sit_slouch", "sit_lean", "sit_ankle", "sit_plain", "sit_chin", "sit_perch", "sit_talk"]
const SIT_SKIRT := ["sit_lean", "sit_perch", "sit_knees"]
const EAT := ["sit_lean", "sit_perch", "sit_knees"]
const WALK := ["walk_a", "walk_b", "walk_c", "walk_d", "walk_e", "walk_brisk", "walk_shy"]
## Things a whole body does that only a recording gets right.
const WHOLE := {"argue": "argue_a", "argue_b": "argue_b", "laugh": "laugh", "cry": "cry", "cry_low": "cry_low", "yawn": "yawn", "sweep": "sweep", "mop": "mop", "wipe": "wipe"}
const SWAP := [0, 1, 2, 3, 4, 8, 9, 10, 5, 6, 7, 14, 15, 16, 11, 12, 13]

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
