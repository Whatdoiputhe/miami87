class_name Hud
extends CanvasLayer
## Subtitles, prompts, choices and paper things held in the hands. No meters unless asked for.

signal closed
const CREAM := Color("e9dfc3"); const YELLOW := Color("e8c84a"); const INK := Color("26211b"); const PAPER := Color("d6cdb4")
var serif := SystemFont.new()
var film := ShaderMaterial.new()
var fade_rect := ColorRect.new()
var sub := Label.new()
var prompt := Label.new()
var dot := Label.new()
var corner := Label.new()
var meters := Label.new()
var panel: Control          ## whatever currently has the floor
var options: Array = []
var pick := 0
var can_close := true
var _buttons: Array = []
var _lines: Array = []
var _line_t := 0.0
var _corner_t := 0.0
var black := 0.0
var black_want := 0.0

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS; layer = 5
	serif.font_names = PackedStringArray(["Georgia", "Times New Roman", "Liberation Serif", "DejaVu Serif", "serif"])
	var fl := CanvasLayer.new(); fl.layer = 1; add_child(fl)
	var r := ColorRect.new(); r.set_anchors_preset(Control.PRESET_FULL_RECT); film.shader = preload("res://shaders/film.gdshader"); r.material = film; r.mouse_filter = Control.MOUSE_FILTER_IGNORE; fl.add_child(r)
	fade_rect.color = Color(0, 0, 0, 0); fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT); fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(fade_rect)
	_label(sub, 24, YELLOW); sub.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE); sub.offset_top = -150; sub.offset_bottom = -52; sub.offset_left = 160; sub.offset_right = -160; sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; sub.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM; sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label(prompt, 19, CREAM); prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER); prompt.offset_left = -300; prompt.offset_right = 300; prompt.offset_top = 70; prompt.offset_bottom = 130; prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label(dot, 16, Color(1, 1, 1, .55)); dot.text = "·"; dot.set_anchors_and_offsets_preset(Control.PRESET_CENTER); dot.offset_left = -20; dot.offset_right = 20; dot.offset_top = -14; dot.offset_bottom = 14; dot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; dot.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label(corner, 19, CREAM); corner.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT); corner.position = Vector2(34, 26); corner.size = Vector2(620, 90)
	_label(meters, 15, CREAM); meters.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT); meters.offset_left = 30; meters.offset_top = -120; meters.offset_right = 300; meters.offset_bottom = -26; meters.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM

func _label(l: Label, size: int, c: Color) -> void:
	l.add_theme_font_override("font", serif); l.add_theme_font_size_override("font_size", size); l.add_theme_color_override("font_color", c); l.add_theme_color_override("font_outline_color", Color(0, 0, 0, .85)); l.add_theme_constant_override("outline_size", 6); l.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(l)

func text(parent: Control, s: String, size: int, c: Color, wrap := true) -> Label:
	var l := Label.new(); l.text = s; l.add_theme_font_override("font", serif); l.add_theme_font_size_override("font_size", size); l.add_theme_color_override("font_color", c)
	if wrap: l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l)
	return l

## who "" is the narrator. lang adds a label for anything not said in English.
func say(who: String, line: String, hold := 0.0, lang := "") -> void:
	var t := (who + ": " if who != "" else "") + ("(%s) " % lang if lang != "" else "") + line
	if not _lines.is_empty() and _lines[-1][0] == t: return
	_lines.append([t, hold if hold > 0.0 else 1.6 + line.length() * .055])
	if _lines.size() > 6: _lines.remove_at(1)
	if _lines.size() == 1: _line_t = _lines[0][1]; sub.text = t

func hush() -> void:
	_lines.clear(); sub.text = ""

func note(s: String, t := 5.0) -> void:
	corner.text = s; _corner_t = t

func _process(dt: float) -> void:
	sub.add_theme_font_size_override("font_size", int(Settings.v.sub_size))
	if not _lines.is_empty() and not get_tree().paused:
		_line_t -= dt
		if _line_t <= 0.0:
			_lines.pop_front()
			if _lines.is_empty(): sub.text = ""
			else: _line_t = _lines[0][1]; sub.text = _lines[0][0]
	_corner_t -= dt
	corner.modulate.a = clampf(_corner_t, 0.0, 1.0)
	black = move_toward(black, black_want, dt * 1.5); fade_rect.color.a = black

## --- choices ---
func choose(title: String, opts: Array, body := "", closable := true) -> void:
	close(false)
	options = opts; pick = 0; can_close = closable; _buttons = []
	var p := PanelContainer.new(); var sb := StyleBoxFlat.new(); sb.bg_color = Color(.035, .03, .035, .88); sb.border_color = Color(.55, .47, .3, .55); sb.set_border_width_all(1); sb.set_content_margin_all(22); p.add_theme_stylebox_override("panel", sb)
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT); p.grow_vertical = Control.GROW_DIRECTION_BOTH; p.offset_left = 60; p.custom_minimum_size = Vector2(500, 0)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 7); p.add_child(v)
	text(v, title, 25, YELLOW)
	if body != "": var b := text(v, body, 17, CREAM); b.custom_minimum_size.x = 456
	var sp := Control.new(); sp.custom_minimum_size.y = 6; v.add_child(sp)
	var holder := v
	if opts.size() > 11:
		var sc := ScrollContainer.new(); sc.custom_minimum_size = Vector2(470, 400); v.add_child(sc); holder = VBoxContainer.new(); holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL; sc.add_child(holder)
	for i in opts.size():
		var o: Dictionary = opts[i]; var b := Button.new(); b.flat = true; b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.focus_mode = Control.FOCUS_NONE
		b.text = ("%d.  " % (i + 1) if i < 9 else "     ") + o.text; b.disabled = o.get("off", false); b.add_theme_font_override("font", serif); b.add_theme_font_size_override("font_size", 19); b.add_theme_color_override("font_color", CREAM); b.add_theme_color_override("font_hover_color", YELLOW); b.add_theme_color_override("font_disabled_color", Color(.5, .47, .4, .7))
		b.pressed.connect(_take.bind(i)); b.mouse_entered.connect(func() -> void: pick = i; _mark()); holder.add_child(b); _buttons.append(b)
	add_child(p); panel = p; _mark(); Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	while pick < opts.size() - 1 and opts[pick].get("off", false): pick += 1
	_mark()

func _mark() -> void:
	for i in _buttons.size(): _buttons[i].add_theme_color_override("font_color", YELLOW if i == pick else CREAM)

func _take(i: int) -> void:
	if i >= options.size() or options[i].get("off", false): return
	Sound.ui("tick", -14.0)
	var fn: Callable = options[i].get("fn", Callable())
	if not options[i].get("keep", false): close()
	if fn.is_valid(): fn.call()

func close(tell := true) -> void:
	if panel: panel.queue_free(); panel = null; options = []; _buttons = []
	if tell: closed.emit()

func busy() -> bool:
	return panel != null

func _input(e: InputEvent) -> void:
	if panel == null: return
	if e.is_action_pressed("ui_down") and _buttons: _go(1); get_viewport().set_input_as_handled()
	elif e.is_action_pressed("ui_up") and _buttons: _go(-1); get_viewport().set_input_as_handled()
	elif e.is_action_pressed("ui_accept"):
		if _buttons: _take(pick)
		elif can_close: close()
		get_viewport().set_input_as_handled()
	elif e.is_action_pressed("ui_cancel"):
		if can_close: close()
		get_viewport().set_input_as_handled()
	elif e is InputEventKey and e.pressed and not e.echo and e.physical_keycode >= KEY_1 and e.physical_keycode <= KEY_9 and _buttons: _take(e.physical_keycode - KEY_1); get_viewport().set_input_as_handled()
	elif _buttons.is_empty() and can_close and e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT: close(); get_viewport().set_input_as_handled()

func _go(d: int) -> void:
	for k in options.size():
		pick = posmod(pick + d, options.size())
		if not options[pick].get("off", false): break
	_mark()

## --- paper ---
func sheet(w: float, h: float, c := PAPER) -> VBoxContainer:
	close(false); can_close = true
	var root_ := Control.new(); root_.set_anchors_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new(); shade.color = Color(0, 0, 0, .55); shade.set_anchors_preset(Control.PRESET_FULL_RECT); shade.mouse_filter = Control.MOUSE_FILTER_IGNORE; root_.add_child(shade)
	var p := PanelContainer.new(); var sb := StyleBoxFlat.new(); sb.bg_color = c; sb.set_content_margin_all(30); sb.shadow_color = Color(0, 0, 0, .6); sb.shadow_size = 18; p.add_theme_stylebox_override("panel", sb); p.custom_minimum_size = Vector2(w, h); p.set_anchors_preset(Control.PRESET_CENTER); p.offset_left = -w * .5; p.offset_right = w * .5; p.offset_top = -h * .5; p.offset_bottom = h * .5; p.grow_vertical = Control.GROW_DIRECTION_BOTH; p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_.add_child(p); var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 8); p.add_child(v)
	add_child(root_); panel = root_; root_.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return v

func newspaper(e: Dictionary) -> void:
	var v := sheet(780, 610)
	var t := text(v, "THE BEACH EXAMINER", 44, INK, false); t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var d := text(v, "%s   ·   %s, %d°F   ·   25 cents" % [e.date, e.weather.capitalize(), e.temp], 15, INK); d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rule(v)
	var h := text(v, e.headline, 58 if e.get("big", false) and e.headline.length() < 22 else 46 if e.get("big", false) else 32, INK); h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rule(v)
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 22); row.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(row)
	var sketch: Dictionary = e.sketch
	var n: int = 2 if sketch.has("face") else 3
	var lead: Array = e.stories.duplicate(); lead.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x.title == e.headline and y.title != e.headline)
	for i in mini(n, lead.size()):
		var c := VBoxContainer.new(); c.size_flags_horizontal = Control.SIZE_EXPAND_FILL; row.add_child(c); text(c, lead[i].title, 19, INK); text(c, lead[i].body, 15, Color(INK, .86))
	if sketch.has("face"):
		var f := Face.new(); f.face = sketch.face; f.beliefs = sketch.beliefs; f.custom_minimum_size = Vector2(220, 270); row.add_child(f)

	_rule(v)
	var foot := HBoxContainer.new(); foot.add_theme_constant_override("separation", 22); v.add_child(foot)
	var k: int = str(e.date).hash()
	for a: Array in [["CLASSIFIED", ADS[k % ADS.size()] + "\n" + ADS[(k / 7 + 3) % ADS.size()]], ["TIDES", "High %d:%02d AM, %d:%02d PM. Swimmers should mind the flags." % [4 + k % 6, k % 60, 4 + k % 6, (k + 25) % 60]], ["LETTERS", LETTERS[k % LETTERS.size()]]]:
		var c := VBoxContainer.new(); c.size_flags_horizontal = Control.SIZE_EXPAND_FILL; foot.add_child(c); text(c, a[0], 15, INK); text(c, a[1], 14, Color(INK, .8))

const ADS := ["ROOM, clean, quiet man. $55 wk. No cooking.", "TYPEWRITER, electric, sticks on E. $20.", "LOST parrot, answers to Admiral. Reward.", "NIGHT CLERK wanted, references not needed.", "SEDAN, 1974, runs. Must see. Must sell.", "PIANO lessons, all ages, patient teacher.", "ICEBOX, works. You carry. $15.", "GUITAR, five strings. Best offer.", "SEAMSTRESS, weddings, fast."]
const LETTERS := ["\"Paint the hotels if you like. Some of us still live in them.\" B.K., Collins Ave.", "\"The street light at 10th has been out since April. I write every week.\" R.O.", "\"To whoever returned my wallet: there are good people here.\" M.V.", "\"Is the music on Washington Avenue legal at that volume?\" Mrs. D.L."]

func _rule(v: Control) -> void:
	var r := ColorRect.new(); r.color = INK; r.custom_minimum_size.y = 2; v.add_child(r)

func notebook(title: String, sections: Array) -> void:
	var v := sheet(640, 120, Color("cfc7a6"))
	text(v, title, 29, INK); _rule(v)
	for s: Array in sections:
		if s[0] != "": text(v, s[0], 20, Color("6a2a22"))
		text(v, s[1], 17, INK)

func map_sheet(sim: CitySim) -> void:
	var v := sheet(700, 640, Color("d8cfae")); text(v, "South Beach  ·  street map", 24, INK)
	var m := StreetMap.new(); m.sim = sim; m.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(m)

func notice(sketch: Dictionary) -> void:
	var v := sheet(420, 560); var t := text(v, "SEEN THIS MAN?", 34, INK, false); t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var c := CenterContainer.new(); v.add_child(c); var f := Face.new(); f.face = sketch.face; f.beliefs = sketch.beliefs; f.custom_minimum_size = Vector2(300, 370); c.add_child(f)
	var l := text(v, "Beach Police, 555-0142. You need not give your name.", 17, INK); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func file(title: String, body: Array) -> void:
	var v := sheet(900, 650, Color("cbbd94")); text(v, title, 29, INK); _rule(v)
	var sc := ScrollContainer.new(); sc.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(sc)
	var c := VBoxContainer.new(); c.size_flags_horizontal = Control.SIZE_EXPAND_FILL; sc.add_child(c)
	for s: Array in body: text(c, s[0], int(s[1]), Color("6a2a22") if s[1] > 18 else INK)

class Face extends Control:
	## A police sketch drawn from what witnesses agreed on, right or wrong.
	var face: Array = [.5, .5, .5, .5]
	var beliefs := {}
	func _top(a: String) -> int: return beliefs[a].find(beliefs[a].max()) if beliefs.has(a) else 0
	func _draw() -> void:
		var c := Color("2a2520"); var s := size; var m := Vector2(s.x * .5, s.y * .5); var w := s.x * (.27 + .08 * float(face[0])); var h := s.y * .33
		draw_rect(Rect2(Vector2.ZERO, s), Color("c6bd9f")); draw_rect(Rect2(Vector2.ZERO, s), c, false, 2)
		var o := PackedVector2Array()
		for i in 33: var a := TAU * i / 32.0; o.append(m + Vector2(cos(a) * w * (1.0 - .22 * maxf(0.0, sin(a)) * (1.2 - float(face[1]))), sin(a) * h))
		draw_polyline(o, c, 2.5)
		var r := RandomNumberGenerator.new(); r.seed = int(float(face[2]) * 999)
		for e: float in [-1.0, 1.0]:
			var x := m + Vector2(e * w * (.40 + .12 * float(face[2])), -h * .10)
			draw_arc(x, 9, PI, TAU, 10, c, 2); draw_circle(x + Vector2(0, -1), 3.4, c); draw_line(x + Vector2(-14, -15 - 4 * e * float(face[3])), x + Vector2(14, -15 + 4 * e * float(face[3])), c, 4)
			if _top("glasses") == 1: draw_rect(Rect2(x - Vector2(18, 12), Vector2(36, 24)), c, false, 2)
		draw_polyline([m + Vector2(-2, -h * .05), m + Vector2(-9 - 6 * float(face[3]), h * .28), m + Vector2(8, h * .30)], c, 2)
		draw_line(m + Vector2(-w * .4, h * .52), m + Vector2(w * .4, h * .50), c, 3)
		var dark := _top("hair") < 2
		for i in 90 if dark else 46: var a := r.randf_range(PI * 1.05, PI * 1.95); var q := m + Vector2(cos(a) * w * 1.03, sin(a) * h * 1.02); draw_line(q, q + Vector2(r.randf_range(-12, 12), r.randf_range(-16, 14)), c, 1.6)
		if _top("beard") == 1: for i in 120: var a := r.randf_range(.18, PI - .18); var q := m + Vector2(cos(a) * w * r.randf_range(.55, .95), sin(a) * h * r.randf_range(.62, .98)); draw_line(q, q + Vector2(r.randf_range(-3, 3), r.randf_range(4, 9)), c, 1.2)
		for i in 26: var y := s.y * .80 + i * 2.0; draw_line(Vector2(s.x * .12 + i * .6, y), Vector2(s.x * .88 - i * .3, y + 2), Color(c, .10), 1)

## The wall calendar, days going by on it, and what he wrote on them.
var cal: Almanac
func almanac(sim: CitySim) -> Almanac:
	close(false); cal = Almanac.new(); cal.sim = sim; cal.from = sim.clock.day_index(); cal.lines = sim.years.diary.size(); cal.set_anchors_preset(Control.PRESET_FULL_RECT); cal.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(cal)
	return cal

func almanac_off() -> void:
	if cal: cal.queue_free(); cal = null

class Almanac extends Control:
	const PICS := [["1b2f4a", "e7e2d2", "SNOWBIRDS WELCOME"], ["5a2f3d", "f0c9b8", "BE MINE AT THE BEACH"], ["2f5a4a", "d8e6b0", "EVERYTHING GROWS"], ["31607a", "f3e3a8", "HIGH TIDE, LOW PRICES"], ["7a3f2a", "f2b880", "MANGO SEASON"], ["2b4d66", "f7e7b5", "HURRICANE SEASON: ARE YOU READY?"], ["7c2430", "f4efe0", "LET FREEDOM RING"], ["8a4a20", "ffd28a", "HOT ENOUGH?"], ["3b3f5c", "c8d0e0", "BOARD UP EARLY"], ["2a2038", "f08a30", "TRICK OR TREAT"], ["5b3a22", "e8c890", "GIVE THANKS"], ["143528", "e8e0c8", "SEASON'S GREETINGS"]]
	var sim: CitySim; var from := 0; var lines := 0; var why := ""
	func _process(_d: float) -> void: queue_redraw()
	func _draw() -> void:
		var f := (get_parent() as Hud).serif; var dt := sim.clock.date(); var ink := Color("2a2520"); var w := 420.0; var h := 560.0; var o := Vector2(size.x * .30 - w * .5, size.y * .5 - h * .5); var pic: Array = PICS[dt.month - 1]
		draw_rect(Rect2(Vector2.ZERO, size), Color("0c0a0c")); draw_rect(Rect2(o + Vector2(7, 9), Vector2(w, h)), Color(0, 0, 0, .5)); draw_rect(Rect2(o, Vector2(w, h)), Color("ddd3b8"))
		var pr := Rect2(o + Vector2(16, 16), Vector2(w - 32, 190)); draw_rect(pr, Color(pic[0]))
		draw_circle(pr.position + Vector2(290, 74 + 8 * sin(dt.month)), 34, Color(pic[1])); for i in 6: draw_rect(Rect2(pr.position + Vector2(0, 118 + i * 12), Vector2(pr.size.x, 5)), Color(pic[1], .10 + .05 * i))
		for k in 3:  # palms, as a printer in Hialeah sees them
			var b := pr.position + Vector2(50 + k * 38, 190 - k * 8); var t := b + Vector2(12 + k * 3, -104 + k * 14); draw_line(b, t, Color(0, 0, 0, .75), 5)
			for q in 7: var a := -PI * q / 6.0; draw_line(t, t + Vector2(cos(a) * 32, sin(a) * 13 + 11), Color(0, 0, 0, .75), 4)
		draw_string(f, pr.position + Vector2(0, 180), pic[2], HORIZONTAL_ALIGNMENT_CENTER, pr.size.x, 15, Color(pic[1]))
		draw_string(f, o + Vector2(0, 240), "%s %d" % [SimClock.MONTHS[dt.month].to_upper(), dt.year], HORIZONTAL_ALIGNMENT_CENTER, w, 28, ink)
		var first := posmod(dt.weekday - (dt.day - 1), 7); var n: int = 28 + (1 if dt.year % 4 == 0 else 0) if dt.month == 2 else 30 if dt.month in [4, 6, 9, 11] else 31; var cw := (w - 40) / 7.0; var today := sim.clock.day_index()
		for i in 7: draw_string(f, o + Vector2(20 + i * cw, 264), "SMTWTFS"[i], HORIZONTAL_ALIGNMENT_CENTER, cw, 13, Color("8a2a22") if i == 0 else ink)
		for d in range(1, n + 1):
			var c := first + d - 1; var at := o + Vector2(20 + (c % 7) * cw, 272 + (c / 7) * 44.0); draw_rect(Rect2(at, Vector2(cw, 44)), Color(ink, .35), false, 1.0)
			draw_string(f, at + Vector2(5, 18), str(d), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("8a2a22") if c % 7 == 0 or SimClock.HOLIDAYS.has("%d-%d" % [dt.month, d]) else ink)
			var day: int = today + d - dt.day
			if day < today and day >= 0: draw_line(at + Vector2(9, 11), at + Vector2(cw - 10, 38), Color("7a1f1c", .8 if day >= from else .4), 2.5); draw_line(at + Vector2(cw - 9, 12), at + Vector2(10, 37), Color("7a1f1c", .8 if day >= from else .4), 2.5)
			elif day == today: draw_arc(at + Vector2(cw * .5, 22), 20, 0, TAU, 24, Color("7a1f1c"), 2.0)
		draw_string(f, o + Vector2(0, h - 9), "Compliments of BISCAYNE HARDWARE. Keys cut.", HORIZONTAL_ALIGNMENT_CENTER, w, 13, Color(ink, .7))
		# The spiral pad beside it.
		var y := size.y - 90.0; var x := size.x * .54; var ww := size.x * .40
		var l: Array = sim.years.diary.slice(lines)
		if why != "": y -= _write(f, why, Vector2(x, y), ww, Color("f2e6c0")) + 16.0
		for i in range(l.size() - 1, -1, -1):
			if y < 90.0: break
			y -= _write(f, l[i].date + ".  " + l[i].text, Vector2(x, y), ww, Color("cfc3a2", clampf((y - 60.0) / 260.0, .15, 1.0))) + 14.0
		draw_string(f, Vector2(x, 60), "%s" % ["Day %d" % (today + 1)], HORIZONTAL_ALIGNMENT_LEFT, ww, 17, Color("8a7f66"))
	func _write(f: Font, s: String, at: Vector2, w: float, c: Color) -> float:
		var h := f.get_multiline_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, w, 20).y
		draw_multiline_string(f, at + Vector2(0, -h + 18), s, HORIZONTAL_ALIGNMENT_LEFT, w, 20, -1, c); return h

class StreetMap extends Control:
	## The folding map from the glove box: the whole city, and what he has pencilled on it.
	var sim: CitySim
	func _p(x: float, z: float) -> Vector2: return Vector2((x - CityMap.WEST) / (175.0 - CityMap.WEST) * size.x, (z - CityMap.NORTH) / (CityMap.SOUTH - CityMap.NORTH) * size.y)
	func _r(x0: float, z0: float, x1: float, z1: float, c: Color) -> void: draw_rect(Rect2(_p(x0, z0), _p(x1, z1) - _p(x0, z0)), c)
	func _draw() -> void:
		var f := get_theme_default_font(); var ink := Color("4a4034"); var sea := Color("8fb4bc"); var road := Color("f2ecd6"); var N := CityMap.NORTH; var S := CityMap.SOUTH
		_r(-640, N, -396, S, sea); _r(CityMap.WEST, 241, -640, 281, sea); _r(158, N, 175, S, sea); _r(-396, N, 158, -40, sea); _r(-396, 372, 158, S, sea)
		_r(106, -40, 158, 372, Color("e6d8a4")); _r(89, -40, 106, 372, Color("a9bd8a")); _r(-682, N, -640, 236, Color("a9bd8a")); _r(CityData.RAIL_X - 9, N, CityData.RAIL_X + 9, S, Color("b8b0a0"))
		for a in CityMap.AVENUES: draw_line(_p(a.x, a.z0 - 14), _p(a.x, a.z1 + 14), road, 9 if a.lanes > 1 else 6)
		for s in CityMap.STREETS: draw_line(_p(s.x0, s.z), _p(s.x1, s.z), road, 5)
		for b in sim.map.buildings:
			var home: bool = b.id == sim.player.home; var job: bool = b.id == sim.player.job_b; var known: bool = b.kind in ["police", "hotel", "depot", "church"]
			var q := _p(b.rect.position.x, b.rect.position.y); draw_rect(Rect2(q, _p(b.rect.end.x, b.rect.end.y) - q), Color("b0563a") if home else Color("3f6f8a") if job else Color("a89a70") if known else Color("c8bc98") if b.kind != "apts" else Color("d4caac"))
			if home or job or b.kind in ["police", "depot"]: var t: String = "HOME" if home else "WORK" if job else b.name; draw_string(f, q + Vector2(-2, -3), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("8a2a1c") if home else Color("24506a") if job else ink)
		for a in CityMap.AVENUES: draw_set_transform(_p(a.x, a.z0 + (24 if a.x > -640 else 60)) + Vector2(4, 0), PI * .5); draw_string(f, Vector2.ZERO, a.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, ink)
		draw_set_transform(Vector2.ZERO)
		for s in CityMap.STREETS: draw_string(f, _p(s.x0 + (6 if s.x0 < -1000 else 118), s.z) + Vector2(0, 3), s.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, ink)
		for a: Array in CityData.AREAS: if a[0] not in ["Alton Road", "the Causeway", "the River"]: draw_string(f, _p((a[1] + a[2]) * .5 - 40, clampf((a[3] + a[4]) * .5, N + 20, S - 20) + 24), (a[0] as String).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(ink, .55))
		draw_string(f, _p(-560, 60), "BISCAYNE BAY", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("4a7078")); draw_string(f, _p(-1010, 268), "MIAMI RIVER", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("4a7078"))
		var c := _p(sim.player.car_pos.x, sim.player.car_pos.z); draw_circle(c, 4, Color("2a2a2a")); draw_string(f, c + Vector2(6, 4), "car", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ink)
		draw_string(f, Vector2(4, size.y - 4), "You know roughly where you are: %s, %s." % [sim.map.street_name_at(sim.player.pos), CityMap.area_at(sim.player.pos)], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, ink)
