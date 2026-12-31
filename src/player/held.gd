class_name Held
extends Node3D
## The thing in his right hand when it is not a weapon: taking it out, using it, putting it away, putting it down.

var p: Player; var sim: CitySim
var art := MeshInstance3D.new()
var sheet := MeshInstance3D.new()     ## a newspaper held open
var page: SubViewport
var _printed := {}
var _name := ""                       ## the mesh now in the hand
var open := false                     ## the paper is spread, the umbrella is up
var lit := 0; var _smoke := 0.0       ## drags left in the cigarette between his lips and his fingers
var act := ""; var t := 0.0; var _done := false
var _up := 0.0                        ## 0 at his side, 1 where he uses it
var last := ""                        ## what he had in his hand before this
var _flat := Vector3.ZERO; var _posing := false

const LONG := {"drink": 1.9, "eat": 1.6, "smoke": 2.3, "light": 1.6, "pill": 1.6, "bandage": 2.4, "look": 2.2, "wipe": 1.2}

func setup(player: Player) -> void:
	p = player; sim = p.sim; art.layers = 3; sheet.layers = 3; sheet.visible = false; add_child(art); add_child(sheet); top_level = true

## What he is seen to be holding: a flashlight counts, even though he never takes it out by name.
func what() -> String:
	if p.st.weapon != "hands" or p.st.dragging >= 0 or p.deed != null or p.scrubbing or p.pose != "" or p.driving: return ""
	return p.st.hand if p.st.hand != "" else "flashlight" if p.torch.visible else ""

func reading() -> bool: return open and p.st.hand == "newspaper" and what() == "newspaper"
func busy() -> bool: return act != ""
func slow() -> float: return .62 if reading() else .72 if Goods.two(p.st.hand) and p.st.dragging < 0 else .85 if act != "" else 1.0
func still() -> bool: return reading() or Goods.two(p.st.hand) and p.st.dragging < 0

func take_out(k: String) -> void:
	if not sim.goods.has(p.st, k): return
	if p.st.hand != "" and p.st.hand != k: put_away()
	if p.st.hand != "" and p.st.hand != k: return
	p.st.weapon = "hands"; p.st.weapon_out = false; p.st.hand = k; open = false; act = ""; _up = 0.0; last = k
	Sound.at("paper" if k in ["newspaper", "magazine"] else "cloth", p.position + Vector3(0, 1.0, 0), -12.0); told.emit()

signal told

## Into the pocket, or if no pocket is big enough, onto whatever is in front of him.
func put_away() -> void:
	var k := p.st.hand; if k == "": return
	if not Goods.pockets(k) or sim.goods.left.has(k) and k in ["soda", "beer"]: put_down(); return
	last = k; p.st.hand = ""; open = false; act = ""; lit = 0; Sound.at("cloth", p.position + Vector3(0, 1.0, 0), -14.0); told.emit()

func put_down(k := "") -> Dictionary:
	if k == "": k = p.st.hand if p.st.hand != "" else p.st.weapon
	if k in ["", "hands"] or not sim.goods.has(p.st, k): return {}
	var f := p.forward(); var from := p.global_position + Vector3(0, 1.25, 0); var ahead := .62 if Goods.two(k) else .55; var space := p.get_world_3d().direct_space_state
	var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + f * (ahead + .15), 1)); if wall: ahead = maxf(.12, from.distance_to(wall.position) - .2)
	var top := from + f * ahead; var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(top, top + Vector3(0, -2.2, 0), 1)); var at := top; at.y = maxf(StreetArt.ground(top), hit.position.y if hit else -100.0) + Goods.of(k).rest
	var o := sim.goods.put_down(sim, k, at, p.human.rotation.y + (0.0 if Goods.two(k) else randf_range(-.5, .5)))
	if not o.is_empty():
		if k == "newspaper": o["paper"] = sim.goods.paper
		open = false; act = ""; lit = 0; Sound.at("thud" if Goods.of(k).kg > 3.0 else "coin" if "chrome" in k or k in ["empty can", "ring", "watch"] else "cloth", at, -12.0); p.human.use(); told.emit()
	return o

## The left button.
func use() -> void:
	var k := p.st.hand; if k == "" or act != "" or p.st.dragging >= 0: return
	var u: String = Goods.of(k).use
	match u:
		"read", "open": open = not open; Sound.at("paper" if u == "read" else "cloth", p.position + Vector3(0, 1.2, 0), -6.0); told.emit()
		"smoke":
			act = "smoke" if lit > 0 else "light"; t = 0.0; _done = false
		"light": p.torch.visible = not p.torch.visible; Sound.ui("tick", -8.0)
		"wear": p.st.gloves = true; p.st.hand = ""; Sound.at("cloth", p.position + Vector3(0, 1.0, 0), -8.0); p.told_him.emit("On. It is too warm for them, and anybody can see that." if sim.weather.temp_c > 18.0 else "On."); told.emit()
		"bandage":
			if p.st.wounds.is_empty(): p.told_him.emit("Nothing on me is bleeding.")
			else: act = u; t = 0.0; _done = false
		"wipe", "": pass
		_: act = u; t = 0.0; _done = false

func tick(dt: float) -> void:
	var k := what(); var hand := p.st.hand
	if hand != "" and not sim.goods.has(p.st, hand): p.st.hand = ""; hand = ""; k = what()
	if hand != "" and p.st.weapon != "hands": p.st.hand = "" if Goods.pockets(hand) else hand
	if p.driving and hand != "": if Goods.pockets(hand): put_away()
	if act != "":
		t += dt; var all: float = LONG.get(act, 1.6)
		if k != hand or k == "": act = ""
		elif not _done and t > all * .55:
			_done = true; _effect(hand)
		if t >= all: act = ""
	if lit > 0 and hand == "cigarettes":
		_smoke -= dt
		if _smoke <= 0.0: _smoke = .75; p.fx.burst("smoke", _tip(), Vector3.UP, .12)
	_up = move_toward(_up, 1.0 if act != "" else 0.0, dt * 2.6)

func _tip() -> Vector3: return art.global_transform * Vector3(-.055, -.13, -.012)

func _effect(k: String) -> void:
	match act:
		"drink", "eat": Sound.at("eat", p.position + Vector3(0, 1.5, 0), -14.0 if act == "eat" else -18.0); if not sim.goods.use(p.st, k): told.emit()
		"pill": Sound.at("eat", p.position + Vector3(0, 1.5, 0), -20.0); sim.goods.use(p.st, k)
		"light":
			if sim.goods.has(p.st, k): Sound.at("tick", p.position + Vector3(0, 1.4, 0), -4.0); lit = 9; sim.goods.use(p.st, k); told.emit()
		"smoke":
			lit -= 1; p.st.stress = maxf(0.0, p.st.stress - .008); p.fx.burst("smoke", _mouth() + p.forward() * .06, p.forward() + Vector3(0, .15, 0), .5)
			if lit <= 0: sim.trace("object", p.st.pos, sim._recent_incident(p.st.pos), .12, {"owner": -1, "what": "a cigarette end"}); told.emit()
		"bandage": sim.goods.take(p.st, k); for w: Dictionary in p.st.wounds: w.treated = true; w.severity *= .85
		"look": p.told_him.emit(about(k))

## What he sees when he turns it over.
func about(k: String) -> String:
	var h := sim.goods.whose(k); var who := ""
	if h.get("who", -1) >= 0: who = sim.people[h.who].name
	match k:
		"wallet": return ("%s's. A library card, a photograph, a receipt for shoes." % who if who != "" else "My own. It is thinner than it looks.")
		"purse": return "Lipstick, tissues, a bus pass%s." % (" in the name of %s" % who if who != "" else "")
		"ring": return "There are initials inside it. Somebody paid extra for that."
		"gold watch": return "\"For thirty years.\" It still keeps time."
		"watch": return "It says %s. It's a little fast." % sim.clock.time_text()
		"necklace": return "It is still a little warm." if h.has("t") and sim.clock.seconds - h.t < 3600.0 else "The clasp has been mended once."
		"camera": return "Eleven pictures taken. I'll never know of what."
		"book": return "Somebody has underlined a sentence and then crossed the line out."
		"magazine": return "Everyone in it has very good hair."
		"record": return "Side B is always better."
		"cassette player": return "There's a tape in it. Somebody wrote SUMMER on the label."
	return Goods.a(k).capitalize() + "." + (" Not mine." if not h.is_empty() else "")

## --- where it is ---
func _head() -> Transform3D: return p.human.skeleton.global_transform * p.human.skeleton.get_bone_global_pose(Human.HEAD)
func _mouth() -> Vector3:
	if p.first: return p.cam.global_position + Vector3(0, -.115, 0) + p.forward() * (.20 if act != "drink" else .23)
	return _head() * Vector3(0, .055, -.115)

## Before the body is moved: where the hands should be.
func pose(dt: float) -> void:
	var k := what(); var h := p.human
	if k == "" or p.deed != null:
		if _posing: h.deed = {}; _posing = false
		return
	_posing = true
	var up := Vector3.UP; var f := -h.global_basis.z.normalized(); var r := h.global_basis.x.normalized(); var o := h.global_position; var first := p.first
	if first: f = p.forward(); r = Vector3(-f.z, 0, f.x); o = Vector3(p.cam.global_position.x, h.global_position.y, p.cam.global_position.z) - f * .02
	var eye := p.cam.global_position.y - h.global_position.y if first else 1.62 * h.height; var bob := sin(p._bob * 4.2) * .008 * clampf(p.st.speed, 0.0, 2.0)
	var d := {"w": 1.0, "hips": Vector3.ZERO, "lean": 0.0, "twist": 0.0, "roll": 0.0, "nod": 0.0, "rp": Vector3(.7, -1, .15), "lp": Vector3(-.7, -1, .15), "lw": 0.0}
	var low: Vector3 = o + r * .27 + f * .30 + up * (eye - .52 + bob) if first else o + r * .23 + f * .25 + up * (1.06 + bob)
	var cb := p.cam.global_basis; var tilt := Basis(cb.x.normalized(), clampf(p.cam.global_rotation.x, -.9, .5) * .8) * Basis(Vector3.UP, atan2(-f.x, -f.z))
	if first: low = p.cam.global_position + tilt * Vector3(.215, -.235 + bob, -.40)
	if Goods.two(k):
		var w: float = {"television": .27, "stereo": .23, "video recorder": .225, "radio": .18, "typewriter": .19}.get(k, .2); var c: Vector3 = o + f * (.40 if k != "television" else .44) + up * ((eye - .43) if first else 1.05); d.r = c + r * w - up * .05; d.l = c - r * w - up * .05; d.lw = 1.0; d.lean = -.06; _flat = c
	elif k in ThingArt.HANG: d.w = .0
	elif reading():
		var c: Vector3 = o + f * .43 + up * ((eye - .27) if first else 1.32) + up * bob; _flat = c; d.r = c + r * .265 - up * .07; d.l = c - r * .265 - up * .07; d.lw = 1.0; d.nod = 0.0 if first else .34; d.rf = (up * .8 - r * .25 + f * .3).normalized(); d.lf = (up * .8 + r * .25 + f * .3).normalized()
	elif k == "umbrella" and open: d.r = o + r * (.13 if not first else .20) + f * (.22 if not first else .34) + up * (1.20 if not first else eye - .40)
	elif k == "flashlight" and p.st.hand == "": d.r = o + r * .24 + f * .24 + up * ((eye - .44) if first else 1.10); d.rf = f
	else:
		var s := smoothstep(0.0, 1.0, _up); d.r = low; d.rf = f if not first else -(tilt.z)
		if k in ThingArt.FLAT and act != "look": d.r = o + r * .27 + f * .10 + up * (.92 + bob) if not first else p.cam.global_position + tilt * Vector3(.27, -.27 + bob, -.38); d.rf = (f * .5 - up * .85).normalized()
		if act in ["drink", "eat", "pill", "smoke", "light"]:
			var m := _mouth(); var to: Vector3 = m + r * (.055 if act != "drink" else .035) + f * (.075 if act != "drink" else .085) - up * (.045 if act != "drink" else .03); d.r = d.r.lerp(to, s); d.rf = (f.lerp((-r * .75 + up * .45 + f * .1), s)).normalized(); d.nod = -.18 * s if act == "drink" else .05 * s
			if act == "light": d.l = d.r - r * .07 + f * .03; d.lw = s
		elif act == "look": d.r = d.r.lerp(o + r * .06 + f * .34 + up * (eye - .22), s); d.nod = .22 * s if not first else 0.0
		elif act == "bandage": d.r = o + r * .02 + f * .30 + up * 1.12 + r * .04 * sin(t * 7.0); d.l = o - r * .10 + f * .32 + up * 1.08; d.lw = 1.0; d.nod = .3
	if d.w <= 0.0: h.deed = {}
	else: h.deed = d
	h.ready_hand = false; _flat = _flat if d.has("r") else Vector3.ZERO

## After it: the thing goes where the hand got to.
func place() -> void:
	var k := what(); var h := p.human; var name_ := k if not (k == "cigarettes" and lit > 0) else "lit"
	if name_ != _name:
		_name = name_; art.mesh = null if k == "" else Player.prop_mesh("cigarette") if name_ == "lit" else ThingArt.mesh(k)
	art.visible = k != "" and not (reading() or k == "umbrella" and open); sheet.visible = reading() or k == "umbrella" and open and k != ""
	if k == "": return
	var hand := h.hand_right.global_transform; var hb := hand.basis.orthonormalized(); var f := -h.global_basis.z.normalized(); if p.first: f = p.forward()
	var yaw := Basis(Vector3.UP, atan2(-f.x, -f.z))
	if name_ == "lit":  # between two fingers, the lit end away from him
		var side := Vector3(-f.z, 0, f.x); var away := (f * .9 - side * (.55 - .35 * _up) + Vector3(0, .15 * (1.0 - _up), 0)).normalized(); var u := (Vector3.UP - away * away.y).normalized(); var turn := Basis(-away, u, (-away).cross(u)); art.global_transform = Transform3D(turn, hand * Vector3(-.012, -.128, -.012) - turn * Vector3(.008, -.128, -.012)); return
	var g: float = ThingArt.GIRTH.get(k, .012); var at := hand * Vector3(-.006 - g * .62, -.078, 0); var b := yaw
	if Goods.two(k):
		var l := h.hand_left.global_transform * Vector3(.02, -.078, 0); var r := hand * Vector3(-.02, -.078, 0); at = (l + r) * .5 + Vector3(0, .05, 0); b = Basis(Vector3.UP, atan2(-f.x, -f.z) + PI)
	elif k in ThingArt.HANG: at = hand * Vector3(-.01, -.09, 0) + Vector3(0, -.19 if k != "bleach" else -.035, 0); b = yaw * Basis(Vector3.UP, PI * .5) if k != "bleach" else yaw
	elif reading(): _spread(f); return
	elif k == "umbrella" and open: _shade(at, h); return
	elif k in ThingArt.FLAT and act != "look": b = yaw * Basis(Vector3.BACK, PI * .5 - .12) * Basis(Vector3.RIGHT, -.25)
	elif k == "umbrella" or k == "flashlight": b = Basis(hb.x, hb.z, -hb.y).orthonormalized() if k == "umbrella" else Basis.looking_at(-p.cam.global_basis.z if p.first else f, Vector3.UP)
	if act == "drink": b = yaw * Basis(Vector3.RIGHT, smoothstep(.3, 1.0, _up) * lerpf(1.05, 1.75, 1.0 - float(sim.goods.left.get(k, Goods.of(k).get("doses", 5))) / Goods.of(k).get("doses", 5)))
	elif act == "eat" and k == "sandwich": b = yaw * Basis(Vector3.UP, PI * _up)
	elif act == "look": var to := (p.cam.global_position if p.first else _head().origin) - at; b = yaw * Basis(Vector3.RIGHT, .9 * _up) * Basis(Vector3.UP, sin(t * 1.4) * .5); if to.length() < .1: b = yaw
	art.global_transform = Transform3D(b, at)

func _shade(at: Vector3, h: Human) -> void:
	if not sheet.has_meta("u"): sheet.mesh = Player.prop_mesh("umbrella0"); sheet.material_override = null; sheet.set_meta("u", true)
	sheet.global_transform = Transform3D(Basis(h.global_basis.x.normalized(), .10) * Basis(Vector3.UP, h.rotation.y), at)

## Two sides of newsprint between two hands, turned to be read.
func _spread(f: Vector3) -> void:
	if sheet.has_meta("u") or sheet.mesh == null:
		var s := Shape.new(); var w := .29; var y := .195; var n := 6
		for i in n * 2:  # it bows away from him in the middle, as a held page does
			var a := -w + 2.0 * w * i / (n * 2.0); var z := -w + 2.0 * w * (i + 1) / (n * 2.0); var za := -.035 * (1.0 - pow(a / w, 2.0)); var zz := -.035 * (1.0 - pow(z / w, 2.0)); var ua := (a + w) / (2.0 * w); var uz := (z + w) / (2.0 * w)
			s.quad("trimmat", Vector3(a, -y, za), Vector3(z, -y, zz), Vector3(z, y, zz), Vector3(a, y, za), Color.WHITE, [Vector2(ua, 1), Vector2(uz, 1), Vector2(uz, 0), Vector2(ua, 0)])
			s.quad("trimmat", Vector3(z, -y, zz - .002), Vector3(a, -y, za - .002), Vector3(a, y, za - .002), Vector3(z, y, zz - .002), Color.WHITE, [Vector2(1.0 - uz, 1), Vector2(1.0 - ua, 1), Vector2(1.0 - ua, 0), Vector2(1.0 - uz, 0)])
		sheet.mesh = s.mesh(); sheet.remove_meta("u") if sheet.has_meta("u") else null
	print_page()
	var h := p.human; var l := h.hand_left.global_transform * Vector3(.02, -.09, 0); var r := h.hand_right.global_transform * Vector3(-.02, -.09, 0); var mid := (l + r) * .5 + Vector3(0, .085, 0) + f * .015
	var x := (r - l); x.y *= .6; x = x.normalized(); var eye := p.cam.global_position if p.first else _head().origin; var z := (eye - mid).normalized(); z = (z * .8 + Vector3(-f.x, .1, -f.z) * .2).normalized(); z = (z - x * z.dot(x)).normalized()
	sheet.global_transform = Transform3D(Basis(x, z.cross(x), z), mid)

func edition() -> Dictionary: return sim.goods.paper if not sim.goods.paper.is_empty() else sim.media.editions[-1] if not sim.media.editions.is_empty() else {}

## Set once for each edition.
func print_page() -> void:
	var e := edition(); if e.is_empty() or page != null and _printed.get("day", -1) == e.day: return
	_printed = {"day": e.day}
	if page: page.queue_free()
	page = FrontPage.press(p.hud, e, sim.media); add_child(page)
	var m := StandardMaterial3D.new(); m.albedo_texture = page.get_texture(); m.roughness = 1.0; m.metallic_specular = 0.0; m.albedo_color = Color(.86, .85, .82); m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	sheet.material_override = m
