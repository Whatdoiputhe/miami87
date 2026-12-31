class_name Mats
## Shared materials. Names: "<texture>" outdoors, "i.<texture>" indoors, plus a few special ones.

const SCALE := {"rooftile": .45, "shingle": .55, "block": .62, "wallpaper": 1.3, "stripes": 1.0, "lino": .8, "plank": .75, "asphalt": .22, "concrete": .33, "plaster": .30, "tile": .55, "wood": .55, "carpet": .8, "grass": .35, "sand": .25, "brick": .8, "metal": .8, "ceiling": .5, "terrazzo": .7, "siding": .5, "bark": .9, "fabric": 1.2, "goods": 1.0, "label": .4}
static var _made := {}

## The same material with one thing set differently, shared by everything that wants it so. (Never "instance uniform":
## many graphics cards only have room for 256 objects using one, and past that they read each other's.)
static var _twins := {}
static func twin(m: Material, what: String, v: float) -> Material:
	if not (m is ShaderMaterial) or m.shader.resource_path.get_file() not in ["surface.gdshader", "lamp.gdshader"]: return m
	var key := [m, what, v]; if not _twins.has(key): var t: ShaderMaterial = m.duplicate(); t.set_shader_parameter(what, v); _twins[key] = t
	return _twins[key]
static func power(n: MeshInstance3D, v: float) -> void:
	for i in n.mesh.get_surface_count(): n.set_surface_override_material(i, null if v == 1.0 else twin(n.mesh.surface_get_material(i), "power", v))
## Its own copies, for the few things that change all the time.
static func own(n: MeshInstance3D) -> MeshInstance3D:
	for i in n.mesh.get_surface_count(): var m := n.mesh.surface_get_material(i); if m: n.set_surface_override_material(i, m.duplicate())
	return n
static func put(n: MeshInstance3D, what: String, v: float) -> void:
	for i in n.mesh.get_surface_count(): var m := n.get_surface_override_material(i) as ShaderMaterial; if m: m.set_shader_parameter(what, v)

static func get_mat(key: String) -> Material:
	if _made.has(key): return _made[key]
	var m := ShaderMaterial.new()
	var noise := preload("res://assets/textures/noise.png")
	match key:
		"window":
			m.shader = preload("res://shaders/window.gdshader")
			m.set_shader_parameter("albedo_tex", preload("res://assets/textures/window.png"))
		"glass": m.shader = preload("res://shaders/glass.gdshader")
		"neon": m.shader = preload("res://shaders/neon.gdshader")
		"paint", "chrome", "trimmat":
			m.shader = preload("res://shaders/surface.gdshader")
			m.set_shader_parameter("albedo_tex", preload("res://assets/textures/label.png")); m.set_shader_parameter("normal_tex", preload("res://assets/textures/label_n.png"))
			m.set_shader_parameter("scale", .3); m.set_shader_parameter("bump", .05); m.set_shader_parameter("outdoors", .6); m.set_shader_parameter("gloss", {"paint": .38, "chrome": .2, "trimmat": .5}[key]); m.set_shader_parameter("moves", 1.0); m.set_shader_parameter("mirror", {"paint": .55, "chrome": .9, "trimmat": .06}[key])
		"carglass": m.shader = preload("res://shaders/carglass.gdshader")
		"headlamp", "taillamp":
			m.shader = preload("res://shaders/lamp.gdshader"); m.set_shader_parameter("gain", 3.2 if key == "headlamp" else 1.1)
		"wheel": m.shader = preload("res://shaders/wheel.gdshader")
		"foliage": m.shader = preload("res://shaders/foliage.gdshader"); m.set_shader_parameter("leaves", preload("res://assets/textures/foliage.png"))
		"leaf": m.shader = preload("res://shaders/leaf.gdshader")
		_:
			var indoor := key.begins_with("i.")
			var t := key.trim_prefix("i.")
			m.shader = preload("res://shaders/surface.gdshader")
			m.set_shader_parameter("albedo_tex", load("res://assets/textures/%s.png" % t))
			m.set_shader_parameter("normal_tex", load("res://assets/textures/%s_n.png" % t))
			m.set_shader_parameter("scale", SCALE[t])
			m.set_shader_parameter("outdoors", 0.0 if indoor else 1.0)
			m.set_shader_parameter("indoor_ambient", 1.0 if indoor else 1.0)
			m.set_shader_parameter("bump", .22 if t in ["plaster", "label", "fabric"] else .5)
			if t == "goods": m.set_shader_parameter("raw", 1.0)
			if indoor and t in ["tile", "terrazzo", "lino"]: m.set_shader_parameter("gloss", .55)
	m.set_shader_parameter("noise_tex", noise)
	_made[key] = m
	return m
