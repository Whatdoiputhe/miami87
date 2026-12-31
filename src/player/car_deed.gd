class_name CarDeed
extends Deed
## The same few seconds in the front of a parked car. Nobody can back away, nobody passing sees much,
## and afterwards there is somebody in the seat who has to be somewhere else by morning.

const HITS := {"car_knife": [.85, 1.55, 2.2], "car_hammer": [.9, 1.7], "car_hands": [], "car_pistol": [.95]}
const ENDS := {"car_knife": 3.6, "car_hammer": 3.0, "car_hands": 99.0, "car_pistol": 2.4}
var _sprung: Node3D; var _failed := false; var _freed := false; var _dome: OmniLight3D

static func offer_car(s: CitySim) -> String:
	var w := s.player.at_hand(); if s.lure.idle() or not s.lure.in_car or w == "pistol" and s.player.rounds < 1 or s.player.stamina < .25: return ""
	return "car_" + w

func long() -> bool: return kind == "car_hands"

func begin(game: Game, who: int, k: String) -> void:
	g = game; sim = g.sim; id = who; kind = k; n = sim.people[who]; a = g.player.human; v = g.player._guest; _sprung = g.player.sprung; sim.player.weapon = weapon()
	plan = sim.deed_plan(who, k); on = true; g.player.control = false; g.player.car_v = 0.0; g.player.deed = self; sim.gripped = who; g.player.scene_fov = 72.0
	_dome = OmniLight3D.new(); _sprung.add_child(_dome); _dome.position = Vector3(0, g.player._car_art.eye.y + .10, g.player._car_art.eye.z - .55); _dome.omni_range = 1.7; _dome.light_energy = 0.0; _dome.light_color = Color(1.0, .86, .66)
	Sound.at("cloth", g.player.car.position + Vector3(0, 1, 0), -8.0)

func step(dt: float) -> void:
	if not on: return
	t += dt; _sway += dt; g.player.car_v = 0.0; _dome.light_energy = lerpf(_dome.light_energy, .95, 1.0 - exp(-3.0 * dt))
	if not is_instance_valid(v): finish(); return
	if over > 0.0:
		over -= dt; a.deed = {"w": clampf(over * 1.6, 0.0, 1.0), "hips": Vector3.ZERO, "lean": .05, "twist": 0.0, "roll": 0.0, "nod": .45}; v.deed = slump(1.0)
		if over <= 0.0: finish(); return
	elif _broke > 0.0:
		_broke -= dt; var w := clampf(_broke / .8, 0.0, 1.0); var s := sin(_sway * 17.0)
		a.deed = {"w": w, "hips": Vector3.ZERO, "lean": .1, "twist": -.45 * w, "roll": .12 * s, "nod": .1, "r": _bone(v, Human.ARM_R), "l": _bone(v, Human.CHEST)}
		v.deed = {"w": w, "hips": Vector3(.05 * s, 0, 0), "lean": .1 * s, "twist": .6 * w, "roll": -.18 * s, "nod": 0.0, "l": _bone(a, Human.HAND_R), "r": _bone(a, Human.FORE_R)}
		if _broke <= 0.0: finish(); return
	else:
		if long(): _hold(dt)
		else: _strike()
		if on and over <= 0.0 and _broke <= 0.0: _pose_both()
	_sprung.rotation.z += sin(_sway * 11.0) * .006 * (1.0 if over <= 0.0 else 0.0); _eye()

## Somebody who is not going to sit up again.
static func slump(w: float) -> Dictionary: return {"w": w, "hips": Vector3(0, -.03, .02), "lean": .10, "twist": .25, "roll": -.42, "nod": .95}

func _strike() -> void:
	var bl: Array = HITS[kind]
	if plan.fails and t > bl[0] - .18: _go_wrong(); return
	while beat < bl.size() and t >= bl[beat]: beat += 1; _impact(sim.deed_strike(id, kind, beat, bl.size()))
	if t >= ENDS[kind]: over = .9

func _impact(_r: Dictionary) -> void:
	var at := _bone(v, Human.NECK); var w := weapon(); var k: float = 1.0 if Settings.v.gore == 1 else 0.0
	if w == "pistol": g.player.st.rounds -= 1; a.kick = 1.0; Sound.at("gunshot", at, 7.0, .9, 20.0); g.fx.flash(_bone(a, Human.HAND_R), (at - _bone(a, Human.HAND_R)).normalized()); g._bang()
	else: Sound.at("stab" if w == "knife" else "hit", at, -5.0 if w == "knife" else -2.0, randf_range(.85, 1.0))
	if k > 0.0 and w != "hammer": g.fx.burst("blood", at, (g.player.car.global_basis.x + Vector3(0, .3, 0)).normalized()); v.set_blood(minf(1.0, .35 * beat))
	v.flinch(); g.player.shake = .5
	if beat == 1: Sound.voice(n.sex, at, -14.0); g.hud.film.set_shader_parameter("pain", .35)

func _lower() -> void: over = maxf(over, 1.2)

func _let_go() -> void:
	if n.down(): g.hud.say("", "Still breathing.", 3.0); over = .8; return
	_freed = true; _broke = .8; Sound.voice(n.sex, v.global_position + Vector3(0, 1.0, 0), 0.0)

func _go_wrong() -> void:
	_failed = true; _broke = .9; g.player.shake = 1.0; Sound.at("cloth", g.player.car.position, 0.0); Sound.voice(n.sex, v.global_position + Vector3(0, 1.0, 0), 2.0)
	g.hud.say("", "They have the door open. They had a hand on it the whole time.", 3.5)

func finish() -> void:
	if not on: return
	on = false; a.deed = {}; if is_instance_valid(v): v.deed = {}
	if is_instance_valid(_dome): _dome.queue_free()
	g.player.scene_fov = 50.0; g.player.deed = null; g.hud.black_want = 0.0; sim.gripped = -1
	if n.down(): sim.seat(id); g.hint("seat", "They can't stay in that seat. Get out and go round to the other door.", 8.0)
	else:
		Sound.at("car_door", g.player.car.position, 0.0)
		if _failed:
			var r := sim.deed_failed(id, kind); if r.get("hurt_back", {}): Sound.ui("hit", -5.0)
		elif _freed: sim.deed_released(id, kind)
		else: sim.lure.let_out(sim); sim._bolt(n, kind)
	if g.state == "play" and not g.hud.busy(): g.player.control = true
	g._struck({}, id); done.emit(); queue_free()

func _pose_both() -> void:
	var w := weapon(); var car := g.player.car.global_basis.orthonormalized(); var f := -car.z; var r := car.x; var up := Vector3.UP; var head := _bone(v, Human.HEAD); var neck := _bone(v, Human.NECK); var chest := _bone(v, Human.CHEST); var s := sin(_sway * 13.0)
	var hit := 0.0; var lift := 0.0; var bl: Array = HITS[kind]; var turn := smoothstep(.1, .55, t)
	for b: float in bl: hit = maxf(hit, 1.0 - clampf(absf(t - b - .02) / .14, 0.0, 1.0)); lift = maxf(lift, smoothstep(b - .50, b - .24, t) * (1.0 - smoothstep(b - .10, b, t)))
	var weak := 0.0 if bl.is_empty() else smoothstep(bl[0], bl[0] + 1.9, t)
	var A := {"w": 1.0, "hips": Vector3(.17 * turn, 0, 0), "lean": .12 * turn, "twist": -.75 * turn, "roll": -.16 * turn, "nod": .1}; var V := {"w": smoothstep(.3, .6, t), "hips": Vector3.ZERO, "lean": 0.0, "twist": .30, "roll": 0.0, "nod": 0.0}
	match w:
		"hands":
			var weary := 1.0 - n.air; A.l = neck + f * .06 - r * .05; A.r = neck - f * .05 - r * .05; A.lp = Vector3(-1, -.3, .1); A.rp = Vector3(1, -.6, .1); A.lean = .2; A.roll = -.30 - .10 * weary + .03 * s * n.air
			var grab := smoothstep(.4, .7, t) * (1.0 - smoothstep(.5, .75, weary)); V.l = _bone(a, Human.FORE_L); V.r = _bone(a, Human.FORE_R); V.lw = grab; V.rw = grab; V.roll = -.20 + .10 * s * n.air - .2 * weary; V.lean = -.12; V.nod = -.25 + .9 * smoothstep(.45, .9, weary); V.twist = .2 + .16 * sin(_sway * 9.0) * n.air
		"pistol":
			A.r = chest - r * .34 + up * .04 + Vector3(0, .04 * a.kick, 0); A.rp = Vector3(.6, -1, .1); A.rf = (r + f * .4).normalized(); A.rw = smoothstep(.1, .45, t); A.twist = -.55 * turn; V.l = chest + f * .22 + up * .12; V.r = chest + f * .22 + up * .12 + r * .1; V.lw = 1.0 - weak; V.rw = 1.0 - weak; V.roll = -.12 - .30 * weak; V.nod = .8 * weak
		_:
			A.l = head - r * .13 + f * .05; A.lw = turn * (1.0 - .6 * weak); A.lp = Vector3(-1, -.2, .1); A.r = (chest - r * .42 + up * (.34 if w == "hammer" else .20) + f * .20).lerp((neck if w == "knife" else head) - r * .12 + f * .04 + up * (.0 if w == "knife" else .08), hit); A.rw = smoothstep(.1, .4, t); A.rp = Vector3(.8, -.6, .1); A.twist += .22 * lift - .18 * hit
			var grab := smoothstep(.45, .75, t) * (1.0 - smoothstep(.5, .9, weak)); V.l = _bone(a, Human.HAND_R) + f * .04; V.r = _bone(a, Human.FORE_L); V.lw = grab; V.rw = grab; V.roll = -.12 - .30 * weak + .06 * s * (1.0 - weak); V.nod = -.15 + 1.1 * weak; V.lean = -.05 + .15 * weak
	a.deed = A; v.deed = V
	g.hud.black_want = .93 if Settings.v.gore == 0 and (hit > 0.0 or weak > 0.0 or long() and t > 1.2) else 0.0

## From the dashboard, where nobody is.
func _eye() -> void:
	var e: Vector3 = g.player._car_art.eye; var from: Vector3 = g.player.sprung.global_transform * Vector3(-.10 + .03 * sin(_sway * .6), e.y - .02, e.z - 1.02 + .10 * clampf(t / 4.0, 0.0, 1.0)); var to: Vector3 = g.player.sprung.global_transform * Vector3(.16, e.y - .16, e.z)
	g.player.scene_cam = Transform3D(Basis.looking_at(to - from), from)
