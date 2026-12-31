class_name Fx
extends Node3D
## Short-lived things: spray, flash, dust, steam, splashes. Also the small things violence leaves lying about, and police notices.

## amount, life, speed min/max, spread, gravity, size, growth, colour, takes light
const KINDS := {
	"blood": [18, .55, 1.0, 3.0, 34.0, -9.8, .020, .6, Color(.20, .010, .008, .95), false],
	"dust": [12, .8, .3, 1.5, 55.0, .15, .13, 2.4, Color(.72, .66, .56, .40), true],
	"smoke": [6, 1.5, .15, .5, 24.0, .35, .055, 4.0, Color(.80, .80, .80, .20), true],
	"spark": [16, .45, 2.0, 6.0, 48.0, -9.8, .016, .5, Color(1.0, .74, .34, 1.0), false],
	"glass": [22, .7, 1.0, 4.0, 60.0, -9.8, .018, .9, Color(.72, .84, .86, .8), true],
	"steam": [5, 1.6, .5, 1.1, 20.0, .5, .20, 3.2, Color(.90, .90, .92, .22), true],
	"tyre": [7, 1.1, .2, .9, 70.0, .25, .22, 3.0, Color(.74, .74, .76, .26), true],
	"water": [34, .8, 1.5, 4.2, 28.0, -9.8, .035, .8, Color(.78, .86, .90, .75), true]}
const DROPS := 110
var sim: CitySim
var _pool := {}
var _turn := {}
var _light := OmniLight3D.new()
var _litter := MultiMeshInstance3D.new()
var _splash := MultiMeshInstance3D.new()
var _splash_m := ShaderMaterial.new()
var _next := 0
var _owed := 0.0
var _t := 0.0
var _check := 0.0
var _sheet: SubViewport
var notices: Array[Vector3] = []
var notice := {}           ## the sketch now on the walls
var _papers: Array = []

static func soft() -> GradientTexture2D:
	var g := Gradient.new(); g.set_color(0, Color.WHITE); g.set_color(1, Color(1, 1, 1, 0)); g.add_point(.45, Color(1, 1, 1, .75))
	var t := GradientTexture2D.new(); t.gradient = g; t.width = 32; t.height = 32; t.fill = GradientTexture2D.FILL_RADIAL; t.fill_from = Vector2(.5, .5); t.fill_to = Vector2(1, .5); return t

func setup(s: CitySim) -> void:
	sim = s; var tex := soft()
	for k: String in KINDS:
		_pool[k] = []; _turn[k] = 0; var d: Array = KINDS[k]
		var q := QuadMesh.new(); q.size = Vector2.ONE * d[6]; var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; m.vertex_color_use_as_albedo = true; m.albedo_texture = tex; q.material = m
		var grow := Curve.new(); grow.max_value = 4.0; grow.add_point(Vector2(0, 1)); grow.add_point(Vector2(1, d[7]))
		var fade := Gradient.new(); fade.set_color(0, Color.WHITE); fade.set_color(1, Color(1, 1, 1, 0)); fade.add_point(.6, Color(1, 1, 1, .8))
		for i in 3:
			var p := CPUParticles3D.new(); p.mesh = q; p.amount = d[0]; p.lifetime = d[1]; p.one_shot = true; p.explosiveness = .94; p.emitting = false; p.local_coords = false; p.initial_velocity_min = d[2]; p.initial_velocity_max = d[3]; p.spread = d[4]; p.gravity = Vector3(0, d[5], 0)
			p.scale_amount_min = .5; p.scale_amount_max = 1.2; p.scale_amount_curve = grow; p.color_ramp = fade; p.color = d[8]; p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; p.layers = 3; add_child(p); _pool[k].append(p)
	_light.visible = false; _light.omni_range = 9.0; _light.light_color = Color(1, .78, .42); add_child(_light)
	var brass := Shape.new(); brass.rod("chrome", Vector3(-.012, .006, 0), Vector3(.012, .006, 0), .006, .006, 6, Shape.tint("b8923c"))
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = false; mm.mesh = brass.mesh(); mm.instance_count = 48; mm.visible_instance_count = 0
	_litter.multimesh = mm; _litter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _litter.layers = 3; _litter.custom_aabb = AABB(Vector3(-1300, -5, -400), Vector3(1700, 40, 1100)); add_child(_litter)
	var sq := PlaneMesh.new(); sq.size = Vector2(.17, .17); _splash_m.shader = Shader.new()
	_splash_m.shader.code = "shader_type spatial; render_mode unshaded, depth_draw_never, shadows_disabled; uniform float now; uniform vec3 tone = vec3(.7); varying flat float born; void vertex(){ born = INSTANCE_CUSTOM.x; } void fragment(){ float a = (now - born) / .28; float d = length(UV - .5) * 2.0; float r = smoothstep(.16, .0, abs(d - a * .85)); ALBEDO = tone; ALPHA = (a >= 0.0 && a < 1.0) ? r * (1.0 - a) * .55 : 0.0; }"
	sq.material = _splash_m; var sm := MultiMesh.new(); sm.transform_format = MultiMesh.TRANSFORM_3D; sm.use_custom_data = true; sm.mesh = sq; sm.instance_count = DROPS
	for i in DROPS: sm.set_instance_transform(i, Transform3D(Basis(), Vector3(0, -9, 0))); sm.set_instance_custom_data(i, Color(-9, 0, 0, 0))
	_splash.multimesh = sm; _splash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _splash.custom_aabb = _litter.custom_aabb; add_child(_splash)
	for b in sim.map.buildings:
		if not b.has("tower") and not b.has("on") and b.kind in ["mart", "laundry", "bar", "hotel", "hardware", "apts", "diner"]: notices.append(CityMap.local(b, b.plan.door + 1.55, -.05, 1.62))
	refresh_notices()

func burst(kind: String, at: Vector3, dir := Vector3.UP, k := 1.0) -> void:
	if kind == "blood" and Settings.v.gore == 0: k *= .4
	var p: CPUParticles3D = _pool[kind][_turn[kind]]; _turn[kind] = (_turn[kind] + 1) % 3; var d: Array = KINDS[kind]
	p.global_position = at; p.direction = dir.normalized() if dir.length() > .01 else Vector3.UP; p.initial_velocity_max = d[3] * lerpf(.6, 1.2, k); p.scale_amount_max = lerpf(.6, 1.4, k)
	var c: Color = d[8]; var l := (1.0 if not d[9] else .85 if sim.map.building_at(at) >= 0 else lerpf(.30, 1.0, sim.clock.daylight())); p.color = Color(c.r * l, c.g * l, c.b * l, c.a * minf(1.0, .4 + k * .6)); p.restart(); p.emitting = true

func flash(at: Vector3, dir: Vector3) -> void:
	_light.global_position = at + dir * .25; _light.light_energy = 6.0; _light.visible = true
	burst("spark", at, dir, .3); burst("smoke", at, dir, 1.0)

## Spray leaves the body the way the blow was going, and marks a wall if one is close.
func wound(at: Vector3, dir: Vector3, k: float, marks: Marks) -> void:
	burst("blood", at, dir + Vector3(0, .25, 0), k)
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + dir.normalized() * 1.9 + Vector3(0, -.25, 0), 1))
	if hit and absf(hit.normal.y) < .3: marks.wall(6, hit.position, hit.normal, .45 + k * .6, .85)

## Flies. Nobody needs to be told.
var swarm: MultiMeshInstance3D
func flies(at: Vector3, k: float) -> void:
	if k <= 0.0:
		if swarm != null and swarm.visible: swarm.visible = false
		return
	if swarm == null:
		var q := QuadMesh.new(); q.size = Vector2(.011, .011); var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.albedo_color = Color("0c0c0a"); m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED; q.material = m
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = q; mm.instance_count = 16; swarm = MultiMeshInstance3D.new(); swarm.multimesh = mm; swarm.layers = 3; swarm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; swarm.custom_aabb = AABB(Vector3(-2, -1, -2), Vector3(4, 4, 4)); add_child(swarm)
	swarm.visible = true; swarm.global_position = at; swarm.multimesh.visible_instance_count = 3 + int(13.0 * k)
	for i in swarm.multimesh.visible_instance_count:
		var a := _t * (3.1 + fmod(i * 1.37, 2.3)) + i * 9.7; var rest := sin(_t * .37 + i * 2.1) > .45; var r := .12 + .34 * absf(sin(a * .23 + i))
		if rest: a = i * 5.1 + floorf(_t * .5 + i * .3) * .7; r = .14
		swarm.multimesh.set_instance_transform(i, Transform3D(Basis(), Vector3(cos(a) * r + sin(a * 2.7) * .06, .04 if rest else .16 + .22 * absf(sin(a * .61)) + .05 * sin(a * 3.3), sin(a * 1.13) * r)))

func _process(dt: float) -> void:
	if sim == null: return
	_t += dt
	if _light.visible: _light.light_energy -= dt * 90.0; if _light.light_energy <= 0.0: _light.visible = false
	_check -= dt
	if _check <= 0.0: _check = .4; _lying()
	_splash_m.set_shader_parameter("now", _t)
	var cam := get_viewport().get_camera_3d()
	if cam and sim.weather.rain > .03:
		_splash_m.set_shader_parameter("tone", Vector3.ONE * lerpf(.34, .80, sim.clock.daylight()))
		_owed = minf(_owed + dt * 380.0 * clampf(sim.weather.rain, .15, 1.0), 14.0)
		while _owed >= 1.0:
			_owed -= 1.0; var a := randf() * TAU; var r := sqrt(randf()) * 8.5; var f := -cam.global_basis.z; var p := cam.global_position + Vector3(cos(a) * r + f.x * 5.0, 0, sin(a) * r + f.z * 5.0)
			if sim.map.building_at(p) >= 0: continue
			p.y = StreetArt.ground(p) + .012; _splash.multimesh.set_instance_transform(_next, Transform3D(Basis().scaled(Vector3.ONE * randf_range(.6, 1.3)), p)); _splash.multimesh.set_instance_custom_data(_next, Color(_t, 0, 0, 0)); _next = (_next + 1) % DROPS

## Casings on the ground are real evidence: here until someone picks them up.
func _lying() -> void:
	var n := 0; var mm := _litter.multimesh
	for t: Dictionary in sim.traces:
		if n >= 48: break
		if t.type not in ["casing", "object"] or t.found or t.quality <= .02: continue
		var p := spot(t); mm.set_instance_transform(n, Transform3D(Basis(Vector3.UP, fmod(t.time * .37, TAU)).scaled(Vector3.ONE * (1.0 if t.type == "casing" else 1.7)), p)); n += 1
	mm.visible_instance_count = n

func spot(t: Dictionary) -> Vector3:
	var a := fmod(t.time * .713, TAU); var p: Vector3 = t.pos + Vector3(cos(a), 0, sin(a)) * .55
	if sim.map.building_at(p) != sim.map.building_at(t.pos): p = t.pos
	p.y = StreetArt.ground(p) + .006; return p

## The sketch goes up beside doors the morning it runs in the paper.
func refresh_notices() -> void:
	var s := {}
	for e: Dictionary in sim.media.editions: if e.sketch.has("face"): s = e.sketch
	if s.is_empty() or s == notice: return
	notice = s
	if _sheet: _sheet.queue_free()
	for q: MeshInstance3D in _papers: q.queue_free()
	_papers = []
	_sheet = SubViewport.new(); _sheet.size = Vector2i(256, 340); _sheet.render_target_update_mode = SubViewport.UPDATE_ONCE; _sheet.disable_3d = true; add_child(_sheet)
	var bg := ColorRect.new(); bg.color = Color("cfc6a8"); bg.size = Vector2(256, 340); _sheet.add_child(bg)
	var f := Hud.Face.new(); f.face = s.face; f.beliefs = s.beliefs; f.position = Vector2(28, 44); f.size = Vector2(200, 230); _sheet.add_child(f)
	for q: Array in [["SEEN THIS MAN?", 8, 25], ["BEACH POLICE  ·  555-0142", 284, 16], ["You need not give your name.", 308, 14]]:
		var l := Label.new(); l.text = q[0]; l.position = Vector2(0, q[1]); l.size = Vector2(256, 30); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.add_theme_font_size_override("font_size", q[2]); l.add_theme_color_override("font_color", Color("221c16")); _sheet.add_child(l)
	var m := StandardMaterial3D.new(); m.albedo_texture = _sheet.get_texture(); m.roughness = .95; m.albedo_color = Color(.86, .86, .86)
	var quad := QuadMesh.new(); quad.size = Vector2(.34, .45); quad.material = m
	var i := 0
	for b in sim.map.buildings:
		if b.has("tower") or b.has("on") or b.kind not in ["mart", "laundry", "bar", "hotel", "hardware", "apts", "diner"]: continue
		var o := MeshInstance3D.new(); o.mesh = quad; o.position = notices[i]; o.rotation = Vector3(0, CityMap.heading(b, 0) + PI, (i % 5 - 2) * .02); o.visibility_range_end = 45.0; add_child(o); _papers.append(o); i += 1
