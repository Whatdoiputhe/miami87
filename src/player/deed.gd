class_name Deed
extends Node3D
## Two bodies and a few seconds. What happens depends on where he stands, what he holds and what they know.
## The simulation decides how it goes; this only shows it. It can go wrong, and the long ones can be let go of.

signal done
const LONG := ["behind_hands", "asleep_hands", "front_hands", "down_hands", "sit_hands"]
var g: Game; var sim: CitySim; var id := -1; var kind := ""; var n: Npc
var t := 0.0; var on := false; var plan := {}; var beat := 0; var over := 0.0
var a: Human; var v: Human
var _from := Vector3.ZERO; var _yaw0 := 0.0; var _spot := Vector3.ZERO; var _yaw := 0.0
var _side := 1.0; var _cam := Transform3D.IDENTITY; var _cam_ok := false; var _broke := 0.0; var _loose := false; var _pillow: MeshInstance3D; var _t0 := 0.0; var _sway := 0.0

## Seconds at which each blow lands, and when it is finished, by kind.
const BLOWS := {"behind_knife": [.95, 1.75], "behind_hammer": [.78], "sit_knife": [.95, 1.6], "sit_hammer": [.85, 1.6], "asleep_knife": [1.25, 1.95], "asleep_hammer": [1.45, 2.2, 2.9], "front_knife": [.55, 1.05, 1.6], "front_hammer": [.7], "down_knife": [1.0, 1.65], "down_hammer": [1.05, 1.8], "behind_pistol": [.95], "front_pistol": [.95], "asleep_pistol": [1.5], "sit_pistol": [1.1], "down_pistol": [1.3], "front_fists": [.62, 1.12, 1.66, 2.30], "down_fists": [1.0, 1.52, 2.02, 2.60, 3.30]}
const LENGTH := {"behind_knife": 3.5, "behind_hammer": 1.5, "sit_knife": 3.0, "sit_hammer": 2.6, "asleep_knife": 3.4, "asleep_hammer": 3.9, "front_knife": 2.9, "front_hammer": 1.4, "down_knife": 2.7, "down_hammer": 2.7, "behind_pistol": 1.5, "front_pistol": 1.5, "asleep_pistol": 2.2, "sit_pistol": 1.8, "down_pistol": 2.1, "front_fists": 3.6, "down_fists": 4.4}

## What could be done to this person from here with what he is holding, or "".
static func offer(sim_: CitySim, act: Actors, who: int, here: Vector3) -> String:
	var m := sim_.people[who]; var w := sim_.player.at_hand()
	if m.minor or m.gone or not m.alive or not act.people.has(who) or w == "pistol" and sim_.player.rounds < 1: return ""
	var q: Dictionary = act.people[who]; var at: Vector3 = q.doll.p[2] if q.doll else q.h.position; var to := here - at; if absf(q.h.position.y - here.y) > 1.6: return ""  # on another floor
	to.y = 0.0
	var beaten: bool = w == "hands" and m.air > .8 and m.wounds.any(func(x: Dictionary) -> bool: return x.type == "blunt")  # it is a beating already
	if m.down(): return "down_" + ("fists" if beaten else w) if to.length() < 1.25 and q.doll and q.doll.age > .8 else ""
	if m.act == "sleep" and m.pose == "lie": return "asleep_" + w if _bone(q.h, Human.CHEST).distance_to(here + Vector3(0, .6, 0)) < 1.5 else ""
	if m.alarm not in ["", "freeze", "held", "door"] + (["struggle", "fight", "hide"] if beaten else []) or m.speed > 2.4 or to.length() > 1.25: return ""
	if beaten and m.pose == "": return "front_fists"
	var back := to.normalized().dot(Vector3(sin(q.h.rotation.y), 0, cos(q.h.rotation.y)))
	if m.pose in ["sit", "eat"]: return "sit_" + w
	if m.pose == "lie": return ""
	return ("behind_" if back > .25 else "front_") + w

static func label(k: String) -> String:
	return {"behind_knife": "Take them from behind", "behind_hammer": "Bring the hammer down", "behind_hands": "Choke them from behind", "sit_knife": "Before they can stand", "sit_hammer": "Bring the hammer down", "sit_hands": "Take them by the throat", "asleep_knife": "While they sleep", "asleep_hammer": "Lift the hammer", "asleep_hands": "Hold the pillow down", "front_knife": "Close the distance", "front_hammer": "Swing first", "front_hands": "Take them by the throat", "front_fists": "Beat them down", "down_fists": "Don't stop hitting them",
		"down_knife": "Finish it", "down_hammer": "Finish it", "down_hands": "Take them by the throat", "down_pistol": "Finish it"}.get(k, "Put it against them")

static func _bone(h: Human, i: int) -> Vector3: return h.skeleton.global_transform * h.skeleton.get_bone_global_pose(i).origin

func begin(game: Game, who: int, k: String) -> void:
	g = game; sim = g.sim; id = who; kind = k; n = sim.people[who]; a = g.player.human; v = g.actors.people[who].h; sim.player.weapon = weapon() if weapon() != "fists" else "hands"
	plan = sim.deed_plan(who, k); on = true; t = 0.0; beat = 0; g.player.control = false; g.player.velocity = Vector3.ZERO; g.player.deed = self; sim.gripped = who; n.path.clear(); n.speed = 0.0
	_from = g.player.position; _yaw0 = a.rotation.y; _t0 = Time.get_ticks_msec() / 1000.0; var h: float = v.rotation.y; var f := Vector3(-sin(h), 0, -cos(h)); var at := v.position
	match k.get_slice("_", 0):
		"behind": _spot = at - f * (.34 if weapon() in ["knife", "hands"] else .58 if weapon() == "hammer" else .95); _yaw = h
		"front": var d := _from - at; d.y = 0; d = d.normalized() if d.length() > .05 else f; _spot = at + d * (.50 if weapon() in ["knife", "hands"] else .60 if weapon() == "fists" else .72 if weapon() == "hammer" else 1.0); _yaw = atan2(d.x, d.z)
		"sit":
			var d := _from - at; d.y = 0; d = d.normalized() if d.length() > .05 else f; _spot = _stand(at, d, .62); d = (_spot - at).normalized(); _yaw = atan2(d.x, d.z)
		"asleep":
			var c := _bone(v, Human.CHEST); var axis := _bone(v, Human.HEAD) - _bone(v, Human.HIPS); axis.y = 0; axis = axis.normalized(); var s := Vector3(-axis.z, 0, axis.x)
			if s.dot(_from - c) < 0.0: s = -s
			var fits := func(p: Vector3) -> bool: var bi := sim.map.building_at(c); return sim.map.building_at(p) == bi and sim.map.barrier(c, p).walls == 0 and sim.map.roomy(p) and (bi < 0 or sim.map.unit_at(sim.map.buildings[bi], p + s * .15) == sim.map.unit_at(sim.map.buildings[bi], c))
			_spot = _from
			for q: Array in [[1.0, -.12], [1.0, -.35], [-1.0, -.12], [-1.0, -.35], [.75, 0.0], [-.75, 0.0]]:
				var p: Vector3 = c + s * _edge(c, s * signf(q[0])) * q[0] + axis * q[1]; p = CityMap.flat(p)
				if fits.call(p): _spot = p; break
			s = _spot - c; s.y = 0.0; s -= axis * s.dot(axis); s = s.normalized(); _yaw = atan2(s.x, s.z)
		"down":
			var doll: Ragdoll = g.actors.people[id].doll; var c := doll.p[Human.CHEST]; var s := _from - c; s.y = 0; s = s.normalized() if s.length() > .05 else f; _spot = _stand(CityMap.flat(c), s, .52 if weapon() != "pistol" else .85); s = ((_spot - c) * Vector3(1, 0, 1)).normalized(); _yaw = atan2(s.x, s.z)
	_spot.y = StreetArt.ground(_spot)
	if weapon() == "hands" and k.begins_with("asleep"):
		_pillow = MeshInstance3D.new(); var b := Shape.new(); b.soft("i.fabric", Vector3.ZERO, Vector3(.58, .20, .40), Shape.tint("e4decd"), 14, 8); _pillow.mesh = b.mesh(); _pillow.layers = 3; add_child(_pillow); _pillow.visible = false
	if g.player.first: _side = 1.0
	Sound.at("cloth", v.position + Vector3(0, 1.2, 0), -10.0)

func weapon() -> String: return kind.get_slice("_", 1)
func long() -> bool: return kind in LONG

## How far from their chest the side of the bed is, plus the room his shins need.
func _edge(c: Vector3, s: Vector3) -> float:
	var bi := sim.map.building_at(c); if bi < 0: return .66
	var b := sim.map.buildings[bi]; var q := CityMap.to_local(b, c); var to := CityMap.to_local(b, c + s) - q
	for i: Dictionary in b.plan.items:
		if i.k not in ["bed", "mattress"]: continue
		var w: float = i.w; var d: float = i.d;
		if absf(q.x - i.u) > w * .5 or absf(q.y - i.v) > d * .5: continue
		var e: float = (w * .5 - (q.x - i.u) * signf(to.x)) / absf(to.x) if absf(to.x) > absf(to.y) else (d * .5 - (q.y - i.v) * signf(to.y)) / absf(to.y)
		return clampf(e + .15, .62, .86)
	return .66

## Somewhere he can actually stand beside them.
func _stand(at: Vector3, d: Vector3, r: float) -> Vector3:
	for q: float in [0.0, .6, -.6, 1.2, -1.2, 2.0, -2.0]:
		var p := at + d.rotated(Vector3.UP, q) * r; if sim.map.building_at(p) == sim.map.building_at(at) and sim.map.barrier(at, p).walls == 0 and sim.map.roomy(p): return p
	return _from if _from.distance_to(at) < 1.6 else at + d * r

static func _k(x: float, keys: Array) -> Variant:
	if x <= keys[0][0]: return keys[0][1]
	for i in range(1, keys.size()):
		if x < keys[i][0]:
			var u: float = (x - keys[i - 1][0]) / (keys[i][0] - keys[i - 1][0]); u = u * u * (3.0 - 2.0 * u)
			return lerp(keys[i - 1][1], keys[i][1], u)
	return keys[-1][1]

func step(dt: float) -> void:
	if not on: return
	t += dt; _sway += dt
	var u := smoothstep(0.0, .34, t); g.player.position = _from.lerp(_spot, u); g.player.position.y = lerpf(_from.y, _spot.y, u); g.player.st.pos = CityMap.flat(g.player.position)
	a.rotation.y = lerp_angle(_yaw0, _yaw, u); g.player.yaw = lerp_angle(g.player.yaw, _yaw, 1.0 - exp(-5.0 * dt)); g.player.st.heading = a.rotation.y
	if not is_instance_valid(v) or not g.actors.people.has(id): finish(); return
	if over > 0.0:
		over -= dt; _rest()
		if over <= 0.0: finish()
	elif _broke > 0.0: _struggle_free(dt)
	else:
		if long(): _hold(dt)
		else: _blows()
		if on and over <= 0.0: _show()
	if on: _camera()

## --- the quick ones ---
func _blows() -> void:
	var bl: Array = BLOWS[kind]
	if plan.fails and t > bl[0] - .18: _go_wrong(); return
	while beat < bl.size() and t >= bl[beat]:
		beat += 1; var r := sim.deed_strike(id, kind, beat, bl.size()); _impact(r)
		if weapon() == "fists" and beat == bl.size() and kind.begins_with("front"): _fall(1.1)
		if beat == 1 and weapon() in ["hammer", "pistol"] and not kind.begins_with("asleep") and not kind.begins_with("down") and not kind.begins_with("sit"): _fall(.9 if weapon() == "hammer" else 1.6)
	if t >= BLOWS[kind][-1] + (.95 if kind.begins_with("behind") or kind.begins_with("front") else .5) and g.actors.people.has(id) and g.actors.people[id].doll == null: _lower()
	if t >= LENGTH[kind]: over = .01

func _impact(r: Dictionary) -> void:
	var at: Vector3 = r.get("at", _bone(v, Human.NECK if weapon() == "knife" and not kind.begins_with("front") else Human.HEAD if weapon() != "knife" else Human.SPINE)); var w := weapon(); var f := Vector3(-sin(a.rotation.y), 0, -cos(a.rotation.y)); var k: float = 1.0 if Settings.v.gore == 1 else 0.0
	if w == "pistol":
		g.player.st.rounds -= 1; a.kick = 1.0; g.player.recoil = .05; Sound.at("gunshot", at, 9.0, 1.0, 26.0); g.fx.flash(_bone(a, Human.HAND_R) + (at - _bone(a, Human.HAND_R)).normalized() * .25, (at - _bone(a, Human.HAND_R)).normalized()); g._bang()
	else: Sound.at("stab" if w == "knife" else "hit", at, -4.0 if w == "knife" else 0.0, randf_range(.9, 1.08))
	if k > 0.0 and (w != "fists" or beat > 1):
		g.fx.wound(at, (f + Vector3(randf_range(-.6, .6), .2, randf_range(-.6, .6))).normalized(), .45 if w not in ["pistol", "fists"] else .8 if w == "pistol" else .16, g.actors.marks)
		g.actors.marks.add(0, CityMap.flat(at) + f * randf_range(-.1, .3), .7 if w != "fists" else .22, .7 if w != "fists" else .22, randf() * TAU, .85)
	v.flinch(); g.player.shake = .5 if w != "fists" else .28
	if beat == 1: Sound.voice(n.sex, at, -16.0); g.hud.film.set_shader_parameter("pain", .35)

## --- the long ones: the button stays down until it is over, or is let go of ---
func _hold(dt: float) -> void:
	if t < .5: return
	if plan.fails and t > plan.breaks: _go_wrong(); return
	if not Input.is_action_pressed("deed") and not Input.is_action_pressed("attack") and not (g.auto and g.auto_hold): _let_go(); return
	var was := n.trauma; sim.deed_press(id, kind, dt)
	g.player.st.stamina = maxf(0.0, g.player.st.stamina - dt * .045)
	if int(t * 1.3) != int((t - dt) * 1.3) and n.air > .45: Sound.at("cloth", v.position + Vector3(0, 1.2, 0), -8.0, randf_range(.8, 1.1)); if n.air > .7 and randf() < .5: Sound.voice(n.sex, v.position + Vector3(0, 1.4, 0), -18.0)
	if was != n.trauma and n.trauma == "unconscious": g.hud.say("", "The hands stop." if kind != "asleep_hands" else "Then nothing under the pillow is pushing back.", 3.5)
	if not n.alive: Sound.ui("heart", -10.0); _lower(); over = .9; return
	if g.player.st.stamina <= .02: g.hud.say("", "My arms give out.", 2.5); _let_go()

func _let_go() -> void:
	if n.down(): _lower(); g.hud.say("", "Still breathing.", 3.0); over = .6; return
	sim.deed_released(id, kind); Sound.voice(n.sex, v.position + Vector3(0, 1.4, 0), 0.0); _broke = .7; _loose = true

func _go_wrong() -> void:
	var r := sim.deed_failed(id, kind); _broke = .85; Sound.at("cloth", v.position, 0.0); g.player.shake = 1.0
	if r.get("cut", false): _impact({})
	if r.get("hurt_back", {}): g._struck(r, id); Sound.ui("hit", -5.0)
	g.hud.say("", {"asleep": "Eyes open. Right there, looking at me.", "behind": "They turn. They were always going to turn.", "sit": "They're up. They're up and they're loud.", "front": "A hand on my wrist, stronger than I thought."}.get(kind.get_slice("_", 0), "No."), 3.0)

func _struggle_free(dt: float) -> void:
	_broke -= dt; var w := clampf(_broke / .8, 0.0, 1.0); var s := sin(_sway * 17.0)
	a.deed = {"w": w, "hips": Vector3(.10 * s, -.10, .12), "lean": -.25 * w, "twist": .4 * s * w, "roll": .12 * s, "nod": -.2}
	v.deed = {"w": w, "hips": Vector3(-.08 * s, -.08, 0), "lean": .25 * w, "twist": -.7 * s * w, "roll": -.15 * s, "nod": 0.0, "l": _bone(a, Human.HAND_R), "r": _bone(a, Human.FORE_L)}
	if _broke <= 0.0: finish()

## He does not drop them. He puts them down.
func _lower() -> void:
	var q: Dictionary = g.actors.people[id]; if not n.down() or q.doll != null: return
	g.actors.shove(id, Vector3(0, -.2, 0)); v.deed = {}
	if q.doll and not kind.begins_with("asleep") and not kind.begins_with("sit"): q.doll.pins = {Human.CHEST: q.doll.p[Human.CHEST], Human.HIPS: q.doll.p[Human.HIPS]}; _loose = false; over = maxf(over, 1.35)
	elif q.doll and kind.begins_with("sit"): q.doll.pins = {Human.HIPS: q.doll.p[Human.HIPS]}  # they stay where they sat

func _fall(k: float) -> void:
	var f := Vector3(-sin(a.rotation.y), 0, -cos(a.rotation.y)); if g.actors.people[id].doll == null and n.down(): v.deed = {}; g.actors.shove(id, f * k)

func _rest() -> void:
	var q: Dictionary = g.actors.people.get(id, {}); if q.is_empty(): return
	if q.doll and q.doll.pins.has(Human.CHEST):
		var x := clampf(over / 1.35, 0.0, 1.0); var hold: Vector3 = q.doll.pins[Human.CHEST]; var dt := get_process_delta_time(); var floor_ := StreetArt.ground(hold); hold.y = move_toward(hold.y, floor_ + .24, dt * .80); q.doll.pins[Human.CHEST] = hold
		var hips: Vector3 = q.doll.pins[Human.HIPS]; var away := hips - a.global_position; away.y = 0; var far := away.length(); hips.y = move_toward(hips.y, floor_ + .13, dt * 1.0); if far < .85: hips += away.normalized() * dt * .45  # hips first, then the shoulders
		q.doll.pins[Human.HIPS] = hips
		a.deed = {"w": 1.0, "hips": Vector3(0, -.34 * (1.0 - x) - .05, .10), "lean": .35 + .65 * (1.0 - x), "twist": 0.0, "roll": 0.0, "nod": .2, "l": q.doll.p[Human.ARM_L], "r": q.doll.p[Human.ARM_R]}
		if over < .25: q.doll.pins = {}; q.doll.wake()
	else: a.deed = {"w": clampf(over * 2.0, 0.0, 1.0), "hips": Vector3(0, -.03, 0), "lean": .15, "twist": 0.0, "roll": 0.0, "nod": .35}

func finish() -> void:
	on = false; a.deed = {}; if is_instance_valid(v): v.deed = {}
	if g.actors.people.has(id) and g.actors.people[id].doll and not kind.begins_with("sit"): g.actors.people[id].doll.pins = {}
	if _pillow: _pillow.queue_free(); _pillow = null
	sim.gripped = -1; g.player.deed = null; g.player.pitch = -.15; g.hud.black_want = 0.0
	if g.state == "play" and not g.hud.busy(): g.player.control = true
	g._struck({}, id); done.emit(); queue_free()

## --- where everybody's hands are ---
func _show() -> void:
	var w := weapon(); var pos := kind.get_slice("_", 0); var ab := a.global_basis.orthonormalized(); var f := -ab.z; var r := ab.x; var up := Vector3.UP
	var head := _bone(v, Human.HEAD); var neck := _bone(v, Human.NECK); var chest := _bone(v, Human.CHEST); var gone: bool = g.actors.people[id].doll != null; var bl: Array = BLOWS.get(kind, []); var s := sin(_sway * 13.0)
	var A := {"w": 1.0, "hips": Vector3.ZERO, "lean": .05, "twist": 0.0, "roll": 0.0, "nod": .1}; var V := {"w": smoothstep(.3, .6, t), "hips": Vector3.ZERO, "lean": 0.0, "twist": 0.0, "roll": 0.0, "nod": 0.0}
	var hit := 0.0; var lift := 0.0  # 1 at the blow; 1 with the arm drawn back
	for b: float in bl: hit = maxf(hit, 1.0 - clampf(absf(t - b - .02) / .13, 0.0, 1.0)); lift = maxf(lift, smoothstep(b - .52, b - .24, t) * (1.0 - smoothstep(b - .10, b, t)))
	var last: float = 99.0 if bl.is_empty() else bl[-1]; var spent := smoothstep(last + .10, last + .45, t); var low := a.global_position + up * .98 + r * .26 + f * .16  # after the last one the arm hangs
	var weak := 0.0 if bl.is_empty() else smoothstep(bl[0], bl[0] + 1.7, t)
	match pos:
		"behind":
			if w == "hands":
				var weary := 1.0 - n.air; A.lean = -.10 + .16 * weary; A.hips = Vector3(0, -.05 - .30 * smoothstep(.45, .9, weary), .08); A.r = neck + f * .115 - r * .14 + up * .015; A.rp = Vector3(1, -.35, -.4); A.l = neck - f * .10 + r * .02 + up * .10; A.lp = Vector3(-1, -.5, .2); A.nod = .25; A.roll = .04 * s * n.air
				V.lean = -.22; V.hips = Vector3(.03 * s * n.air, -.04 - .34 * smoothstep(.45, .9, weary), -.05); V.roll = .10 * s * n.air; V.twist = .22 * sin(_sway * 9.0) * n.air; V.nod = -.25 + .55 * smoothstep(.4, .8, weary)
				var grab := smoothstep(.45, .8, t) * (1.0 - smoothstep(.45, .7, weary)); V.r = neck + f * .16 + r * (.06 + .03 * s); V.l = neck + f * .17 - r * (.08 + .03 * s); V.rw = grab; V.lw = grab
			elif w == "knife":
				A.hips = Vector3(0, -.03 - .22 * smoothstep(1.9, 3.0, t), .04); A.lean = .02 + .10 * hit + .25 * smoothstep(1.9, 3.0, t); A.twist = -.30 * lift + .22 * hit
				A.l = head + f * .15 - up * .045 - r * .01; A.lw = smoothstep(.12, .42, t); A.lp = Vector3(-1, -.5, -.1)
				var out: Vector3 = neck + r * .46 + up * .16 - f * .12; var inn: Vector3 = neck + r * .14 + up * .0 + f * .03; A.r = out.lerp(inn, maxf(hit, smoothstep(bl[0] - .10, bl[0], t) * (1.0 - smoothstep(bl[0] + .26, bl[0] + .45, t)))).lerp(low, spent); A.rw = smoothstep(.15, .5, t); A.rp = Vector3(1, -.2, .5)
				V.lean = -.20 - .06 * weak; V.nod = -.18; V.hips = Vector3(0, -.03 - .30 * weak, .02); V.roll = .05 * s * (1.0 - weak); V.twist = .12 * sin(_sway * 9.0) * (1.0 - weak)
				var grab := smoothstep(.42, .7, t) * (1.0 - smoothstep(.55, .95, weak)); V.l = _bone(a, Human.HAND_L) + f * .03 - up * .05 - r * .05; V.r = _bone(a, Human.HAND_L) + f * .04 - up * .06 + r * .10; V.lw = grab; V.rw = grab
			elif w == "hammer":
				A.lean = -.16 * lift + .38 * hit; A.twist = -.25 * lift + .30 * hit; A.hips = Vector3(0, -.05 * hit, .05 * lift - .10 * hit); A.r = (a.global_position + up * 1.70 * a.height + r * .30 - f * .13).lerp(head + up * .13 + r * .03 - f * .16, hit).lerp(low, spent); A.rw = smoothstep(.05, .3, t) * (1.0 - smoothstep(1.05, 1.4, t)); A.rp = Vector3(1, .1, .4); A.l = a.global_position + up * 1.18 - r * .24 + f * .24; A.lw = .7
			else: _aim(A, head - f * .02, f, r)
		"front":
			if w == "hands":
				var weary := 1.0 - n.air; A.l = neck - r * .055 - f * .05; A.r = neck + r * .055 - f * .05; A.lp = Vector3(-1, -.4, .1); A.rp = Vector3(1, -.4, .1); A.lean = .12 + .25 * weary; A.hips = Vector3(0, -.05 - .30 * smoothstep(.4, .9, weary), .0); A.roll = .04 * s * n.air
				V.lean = -.14; V.hips = Vector3(.04 * s * n.air, -.05 - .36 * smoothstep(.4, .9, weary), .02); V.roll = .10 * s * n.air; V.twist = .2 * sin(_sway * 9.0) * n.air; V.nod = -.3; var grab := 1.0 - smoothstep(.5, .75, weary); V.r = _bone(a, Human.FORE_L).lerp(_bone(a, Human.HAND_L), .6); V.l = _bone(a, Human.FORE_R).lerp(_bone(a, Human.HAND_R), .6); V.rw = grab; V.lw = grab
			elif w == "knife":
				var belly := _bone(v, Human.SPINE); A.l = _bone(v, Human.ARM_R) - f * .06 + up * .04; A.lw = smoothstep(.1, .35, t); A.lp = Vector3(-1, -.5, 0); A.r = (belly - f * .42 + r * .20 - up * .16).lerp(belly - f * .16 + r * .03, hit).lerp(low, spent); A.rw = smoothstep(.05, .3, t); A.rp = Vector3(.8, -.5, .8); A.lean = .08 + .12 * hit; A.twist = -.35 * lift + .30 * hit; A.hips = Vector3(0, -.05, -.04 * hit)
				V.lean = .16 + .34 * weak; V.nod = .1; V.hips = Vector3(0, -.04 - .30 * weak, .05 * hit); V.l = _bone(a, Human.ARM_R) + up * .05 + f * .06; V.r = _bone(a, Human.ARM_L) + up * .05 + f * .06; var grab := smoothstep(.55, .85, t) * (1.0 - smoothstep(.7, 1.0, weak)); V.lw = grab; V.rw = grab; V.roll = .05 * s * (1.0 - weak)
			elif w == "hammer":
				A.twist = -.55 * lift + .40 * hit; A.lean = -.06 * lift + .22 * hit; A.hips = Vector3(0, -.04, .05 * lift - .08 * hit); A.r = (a.global_position + up * 1.72 * a.height + r * .46 - f * .10).lerp(head + r * .13 - f * .10 + up * .04, hit).lerp(low, spent); A.rw = smoothstep(.05, .25, t) * (1.0 - smoothstep(1.0, 1.3, t)); A.rp = Vector3(1, -.1, .4); A.l = a.global_position + up * 1.2 - r * .22 + f * .30; A.lw = .7; V.w = smoothstep(.35, .6, t); V.l = head - f * .22 + r * .02; V.r = head - f * .22 - r * .10; V.lw = lift; V.rw = lift; V.lean = -.12
			elif w == "fists":  # a fistful of shirt, and the other hand
				A.l = chest + up * .12 - f * .10 - r * .03; A.lw = smoothstep(.10, .36, t) * (1.0 - spent); A.lp = Vector3(-1, -.6, .1); A.r = (a.global_position + up * 1.40 * a.height + r * .40 - f * .30).lerp(head - f * .09 + r * .05 - up * .01, hit).lerp(low, spent); A.rw = smoothstep(.05, .28, t); A.rp = Vector3(1, -.15, .5)
				A.twist = -.62 * lift + .52 * hit; A.lean = .05 - .08 * lift + .22 * hit + .16 * weak; A.hips = Vector3(0, -.05 - .10 * weak, .05 * lift - .09 * hit); A.nod = .15; A.roll = -.05 * lift
				V.w = smoothstep(.2, .5, t); V.nod = -.42 * hit + .35 * weak * (1.0 - hit); V.twist = .50 * hit; V.lean = -.10 - .16 * hit + .14 * weak; V.hips = Vector3(.03 * s * (1.0 - weak), -.04 - .30 * weak, .03 + .05 * hit); V.roll = .08 * hit
				var grab := smoothstep(.36, .62, t) * (1.0 - smoothstep(.55, .95, weak)); V.r = _bone(a, Human.HAND_L) + up * .04; V.l = head + f * .20 + r * .10 - up * .04; V.rw = grab; V.lw = grab * (1.0 - .6 * hit)
			else: _aim(A, chest + up * .10, f, r); V.w = smoothstep(.4, .7, t); V.l = chest - f * .24 + r * .10 + up * .12; V.r = chest - f * .24 - r * .10 + up * .12; V.lean = -.12
		"sit":
			if w == "hands":
				var weary := 1.0 - n.air; A.lean = .62; A.hips = Vector3(0, -.12, .10); A.l = neck - r * .055 - f * .05; A.r = neck + r * .055 - f * .05; A.lp = Vector3(-1, -.1, .1); A.rp = Vector3(1, -.1, .1); V.lean = -.18; V.roll = .12 * s * n.air; V.nod = -.3; var grab := 1.0 - smoothstep(.5, .75, weary); V.r = _bone(a, Human.HAND_L) - f * .08; V.l = _bone(a, Human.HAND_R) - f * .08; V.rw = grab; V.lw = grab
			elif w == "knife":
				A.lean = .42 + .16 * hit; A.hips = Vector3(0, -.10, .08); A.l = head - f * .13 - up * .04; A.lw = smoothstep(.15, .45, t); A.lp = Vector3(-1, -.2, .1); A.twist = -.30 * lift + .25 * hit; A.r = (chest - f * .42 + r * .30 + up * .20).lerp(neck - f * .10 + r * .10 - up * .03, hit).lerp(low, spent); A.rw = smoothstep(.1, .4, t); A.rp = Vector3(1, .1, .5)
				V.lean = -.18 + .30 * weak; V.nod = -.2 + .5 * weak; var grab := smoothstep(.42, .7, t) * (1.0 - smoothstep(.5, .9, weak)); V.l = _bone(a, Human.HAND_L) - f * .08; V.r = _bone(a, Human.FORE_L); V.lw = grab; V.rw = grab; V.roll = .06 * s * (1.0 - weak)
			elif w == "hammer":
				A.lean = .10 - .16 * lift + .42 * hit; A.hips = Vector3(0, -.06, .06); A.twist = -.3 * lift + .3 * hit; A.r = (a.global_position + up * 1.70 * a.height + r * .32 - f * .13).lerp(head - f * .16 + up * .13 + r * .03, hit).lerp(low, spent); A.rw = smoothstep(.05, .3, t) * (1.0 - smoothstep(2.0, 2.4, t)); A.rp = Vector3(1, .1, .4); A.l = a.global_position + up * 1.15 - r * .22 + f * .28; A.lw = .7; V.lean = .10 * hit + .35 * weak; V.nod = .2 * hit + .5 * weak; V.roll = .25 * weak; V.w = 1.0
			else: _aim(A, head, f, r)
		"asleep":
			var reach_ := clampf((Vector2(head.x - a.global_position.x, head.z - a.global_position.z).length() - .62) / .3, 0.0, 1.0)  # a wide bed is a longer lean
			if w == "hands":
				var weary := 1.0 - n.air; var press := smoothstep(.35, .75, t); A.lean = .30 + (.42 + .20 * reach_) * press; A.hips = Vector3(0, -.05 - .10 * press, .02 - (.12 + .10 * reach_) * press); var over_ := head + up * (.34 - .085 * press); A.l = over_ - r * .15 - f * .02 + up * .05; A.r = over_ + r * .15 - f * .02 + up * .05; A.lp = Vector3(-1, .1, .2); A.rp = Vector3(1, .1, .2); A.nod = .25; A.roll = .03 * s * n.air
				_pillow.visible = t > .15; _pillow.global_transform = Transform3D(Basis(Vector3.UP, a.rotation.y), over_)
				var grab := smoothstep(.9, 1.3, t) * (1.0 - smoothstep(.45, .7, weary)); V.w = grab; V.l = _bone(a, Human.FORE_R); V.r = _bone(a, Human.FORE_L); V.lw = grab; V.rw = grab; V.roll = .10 * s * n.air; V.twist = .14 * sin(_sway * 8.0) * n.air
			elif w == "knife":
				A.lean = .55 + .22 * reach_ + .16 * hit; A.hips = Vector3(0, -.12, .14 - .14 * reach_); A.l = head + up * .13 - f * .02; A.lw = smoothstep(.35, .7, t); A.lp = Vector3(-1, .1, .2); A.r = (neck + up * .52 - f * .10 + r * .18).lerp(neck + up * .10 + r * .03, hit).lerp(low, spent); A.rw = smoothstep(.15, .55, t); A.rp = Vector3(1, .1, .3); A.nod = .2; A.twist = -.15 * lift + .1 * hit
				var grab := smoothstep(.95, 1.25, t) * (1.0 - smoothstep(.45, .85, weak)); V.w = 1.0; V.l = _bone(a, Human.HAND_L); V.r = _bone(a, Human.HAND_L) + r * .1; V.lw = grab; V.rw = grab; V.roll = .06 * s * grab
			elif w == "hammer":
				var wait_ := smoothstep(.15, .7, t); A.lean = .22 * wait_ - .10 * lift + (.56 + .34 * reach_) * hit; A.hips = Vector3(0, -.06 - .12 * hit, .10 - (.06 + .12 * reach_) * hit); A.r = (a.global_position + up * 1.98 * a.height + r * .18 + f * .02).lerp(head + up * .17 - f * .15 + r * .02, hit).lerp(low, spent); A.rw = wait_ * (1.0 - smoothstep(3.2, 3.7, t)); A.rp = Vector3(1, .1, .4); A.l = a.global_position + up * 1.12 - r * .20 + f * .26; A.lw = .6; A.twist = -.2 * lift + .2 * hit; A.nod = .3; V.w = 1.0; V.roll = .10 * hit; V.nod = .1 * hit
			else: _aim(A, head, f, r); A.lean = .25
		"down":
			var doll: Ragdoll = g.actors.people[id].doll; if doll: head = doll.p[Human.HEAD]; neck = doll.p[Human.NECK]; chest = doll.p[Human.CHEST]
			if w == "pistol": _aim(A, head if (head - a.global_position).length() < 1.6 else chest, f, r); A.lean = .20
			else:
				var kneel := smoothstep(.0, .5, t); A.hips = Vector3(0, -.44 * kneel, .16 * kneel); A.lean = .45 * kneel + .18 * hit - .10 * lift; A.nod = .25
				if w == "hands": A.l = neck + up * .09 - r * .05; A.r = neck + up * .09 + r * .05; A.lean = .85 * kneel
				elif w == "fists":
					A.l = chest + up * .11 - r * .04; A.lw = kneel; A.lp = Vector3(-1, .1, .2); A.r = (a.global_position + up * 1.22 + r * .44 - f * .24).lerp(head + up * .10 - f * .03, hit).lerp(low - up * .4, spent); A.rw = smoothstep(.1, .5, t); A.rp = Vector3(1, .25, .4); A.twist = -.42 * lift + .34 * hit; A.lean = .50 * kneel + .22 * hit - .16 * lift + .10 * spent
					if doll and hit > .9: doll.wake()
				else: A.r = (chest + up * .62 + r * .16 - f * .16).lerp((chest if w == "knife" else head) + up * .13 - f * (.02 if w == "knife" else .14), hit).lerp(low - up * .4, spent); A.l = chest + up * .10 - r * .12; A.lw = kneel * .9; A.rw = smoothstep(.1, .5, t); A.lp = Vector3(-1, .1, .2); A.rp = Vector3(1, .2, .3)
	if gone and pos != "down": A.lw = (A.get("lw", 1.0) as float) * (1.0 - spent)
	a.deed = A
	if not gone: v.deed = V
	g.hud.black_want = .93 if Settings.v.gore == 0 and (hit > 0.0 or weak > 0.0 or long() and t > 1.2) else 0.0

func _aim(A: Dictionary, at: Vector3, f: Vector3, r: Vector3) -> void:
	var from := a.global_position + Vector3(0, 1.46 * a.height, 0) + r * .10; var d := (at - from).normalized(); A.r = from + d * minf(.50, from.distance_to(at) - .22); A.rp = Vector3(.6, -1, .1); A.rf = d; A.lean = .04; A.twist = .18; A.rw = smoothstep(.1, .45, t); A.r += Vector3(0, .05 * a.kick, 0)

## Close, low, from whichever side has room. It does not cut.
const TALL := ["wardrobe", "bookcase", "fridge", "china", "floorlamp", "lockers", "cabinet", "gondola", "shelf", "rack", "cooler", "elevator", "vending", "plant", "clothesline", "bag", "altar", "tires", "clothes", "jukebox", "bottles", "stairs", "ironing"]
var _y := -1.0
func _open_eye(mid: Vector3, eye: Vector3) -> float:
	var got := g.player._clear(mid, eye); var bi := sim.map.building_at(mid); var room := got.distance_to(mid)
	if sim.map.building_at(got) != bi: return 0.0
	if bi < 0: return room
	var b := sim.map.buildings[bi]; if sim.map.unit_at(b, got) != sim.map.unit_at(b, mid) or sim.map.barrier(mid, got).walls > 0: return 0.0
	for i: Dictionary in b.plan.items:
		if i.k not in TALL: continue
		for k in 5:
			var q := CityMap.to_local(b, mid.lerp(got, .28 + k * .18)); var side: bool = int(i.get("r", 0)) % 2 == 1; var w: float = (i.d if side else i.w) * .5 + .12; var d: float = (i.w if side else i.d) * .5 + .12
			if absf(q.x - i.u) < w and absf(q.y - i.v) < d: room = minf(room, .28 * room + k * .05); break
	return room

func _camera() -> void:
	var q: Dictionary = g.actors.people.get(id, {"doll": null}); var c := v.global_position if q.doll == null else (q.doll as Ragdoll).p[2]; if kind.begins_with("asleep"): c = _bone(v, Human.CHEST)
	var high: float = {"behind": 1.32, "front": 1.30, "sit": 1.12, "asleep": 1.10, "down": .85}[kind.get_slice("_", 0)]; if q.doll: high = lerpf(minf(high, .95), .95, .5)
	if _y < 0.0: _y = high
	_y = lerpf(_y, high, 1.0 - exp(-2.2 * get_process_delta_time())); var mid := (a.global_position + Vector3(c.x, a.global_position.y, c.z)) * .5; mid.y += _y
	if not _cam_ok:
		var line := Vector3(sin(_yaw), 0, cos(_yaw)); var best := -1.0
		var low := kind.begins_with("asleep") or kind.begins_with("down")
		for k in 24:
			var up := .25 if k < 12 else .85; if up > .5 and not low: break
			var d := line.rotated(Vector3.UP, k * TAU / 12.0); var room := _open_eye(mid, mid + d * (1.95 if up < .5 else 1.55) + Vector3(0, up, 0)); var side := absf(d.cross(line).y); room += .55 * side
			if low: room += (.35 if up > .5 else 0.0) - 1.6 * maxf(0.0, d.dot(line) - .15)  # his back is not the thing to look at
			elif d.dot(line) > .1: room += .15
			if room > best + .02: best = room; _cam = Transform3D(Basis.IDENTITY, d); _up = up - .25
		_cam_ok = true; _mid = mid
	_mid = _mid.lerp(mid, 1.0 - exp(-4.0 * get_process_delta_time()))
	var dir := _cam.origin.rotated(Vector3.UP, sin(_sway * .5) * .05); var far := lerpf(1.98, 1.75, clampf(t / 3.5, 0.0, 1.0)) + (.35 if q.doll else 0.0); _far = lerpf(_far, far, 1.0 - exp(-3.0 * get_process_delta_time()))
	var eye := g.player._clear(_mid, _mid + dir * _far + Vector3(0, .20 + _up + .05 * sin(_sway * .9) + (.25 if q.doll else 0.0) * smoothstep(0.0, 1.0, t - 1.0), 0)); g.player.scene_cam = Transform3D(Basis.looking_at(_mid - eye - Vector3(0, .05, 0)), eye)
var _up := 0.0; var _mid := Vector3.ZERO; var _far := 1.95
