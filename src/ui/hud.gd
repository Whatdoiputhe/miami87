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
var hand := Label.new()      ## what he is holding and what can be done with it
var _near: TextureRect       ## the newspaper, held up close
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
	_label(hand, 16, CREAM); hand.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT); hand.offset_left = -330; hand.offset_top = -150; hand.offset_right = -34; hand.offset_bottom = -30; hand.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM; hand.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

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

## Held up to the eyes while he goes on walking. Nothing stops for it.
func up_close(t: Texture2D) -> void:
	if t == null:
		if _near: _near.queue_free(); _near = null
		return
	if _near == null: _near = TextureRect.new(); _near.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; _near.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; _near.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); _near.offset_left = 120; _near.offset_right = -120; _near.offset_top = 14; _near.offset_bottom = -34; _near.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(_near); move_child(_near, 1)
	_near.texture = t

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

func newspaper(e: Dictionary, m: Media = null) -> void: FrontPage.lay(self, e, m)

func _rule(v: Control) -> void:
	var r := ColorRect.new(); r.color = INK; r.custom_minimum_size.y = 2; v.add_child(r)

func notebook(title: String, sections: Array) -> void:
	var v := sheet(640, 120, Color("cfc7a6"))
	text(v, title, 29, INK); _rule(v)
	for s: Array in sections:
		if s[0] != "": text(v, s[0], 20, Color("6a2a22"))
		text(v, s[1], 17, INK)

func map_sheet(sim: CitySim) -> void:
	var v := sheet(1220, 676, Color("ddd4b4")); v.add_theme_constant_override("separation", 4)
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
	var _r := RandomNumberGenerator.new(); var _u := 1.0; var _o := Vector2.ZERO
	func _pt(x: float, y: float) -> Vector2: return _o + Vector2(x, y) * _u
	## A pencil line is several lines that nearly agree.
	func _line(pts: Array, w: float, a := .8, passes := 2) -> void:
		for k in passes:
			var o := PackedVector2Array()
			for q: Vector2 in pts: o.append(_pt(q.x + _r.randf_range(-.9, .9), q.y + _r.randf_range(-.9, .9)))
			if o.size() > 1: draw_polyline(o, Color("2a2520", a * (1.0 if k == 0 else .55)), maxf(1.0, w * _u), true)
	func _curve(a: Vector2, b: Vector2, bow: Vector2, n := 9) -> Array:
		var o := []; for i in n + 1: var t := float(i) / n; o.append(a.lerp(b, t) + bow * 4.0 * t * (1.0 - t))
		return o
	func _hatch(at: Vector2, r: Vector2, n: int, dir: Vector2, a := .3) -> void:
		for i in n: var q := at + Vector2(_r.randf_range(-1, 1) * r.x, _r.randf_range(-1, 1) * r.y); var d := dir * _r.randf_range(.6, 1.2); draw_line(_pt(q.x - d.x, q.y - d.y), _pt(q.x + d.x, q.y + d.y), Color("2a2520", a * _r.randf_range(.6, 1.1)), maxf(1.0, 1.1 * _u), true)
	func _draw() -> void:  # drawn in a space 300 by 370 with the middle of the face at 0, 0
		var ink := Color("2a2520"); _u = minf(size.x / 300.0, size.y / 370.0); _o = Vector2(size.x * .5, size.y * .47); _r.seed = int(float(face[2]) * 9999) + 7
		draw_rect(Rect2(Vector2.ZERO, size), Color("cdc4a8")); draw_rect(Rect2(Vector2.ZERO, size), ink, false, 2)
		var f0 := float(face[0]); var f1 := float(face[1]); var f2 := float(face[2]); var f3 := float(face[3])
		var w := 66.0 + 14.0 * f0; var jaw := .86 + .30 * f1; var h := 104.0; var dark := _top("hair") < 2; var beard := _top("beard") == 1; var specs := _top("glasses") == 1
		# Neck, collar, shoulders: he has never been seen in a tie.
		for e: float in [-1.0, 1.0]:
			_line(_curve(Vector2(e * w * .58, 78), Vector2(e * w * .66, 132), Vector2(-e * 4, 0)), 1.6); _line(_curve(Vector2(e * w * .66, 128), Vector2(e * 142, 168), Vector2(e * 6, -7)), 1.8); _line([Vector2(e * w * .62, 124), Vector2(e * 14, 168)], 1.5); _line([Vector2(e * w * .62, 124), Vector2(e * w * .95, 150), Vector2(e * 30, 176)], 1.2, .6)
			_hatch(Vector2(e * w * .42, 108), Vector2(14, 16), 26, Vector2(5, -7), .34)
			# Ears.
			_line(_curve(Vector2(e * w * 1.0, -18), Vector2(e * w * .95, 26), Vector2(e * 15, -2)), 1.6); _line(_curve(Vector2(e * (w * 1.0 + 6), -8), Vector2(e * (w + 2), 14), Vector2(e * 3, 0)), 1.0, .5, 1)
		# The outline, wider at the cheek than the chin.
		var ring := []
		for i in 41:
			var a := TAU * i / 40.0 - PI * .5; var y := sin(a) * h; var x := cos(a) * w; if y > 0.0: x *= lerpf(1.0, jaw, smoothstep(0.0, .9, y / h)); x = clampf(x, -w, w); y *= 1.0 - .06 * f1 * smoothstep(.5, 1.0, sin(a))
			ring.append(Vector2(x, y))
		var skin := PackedVector2Array(); for q: Vector2 in ring: skin.append(_pt(q.x, q.y))
		draw_colored_polygon(skin.slice(0, 40), Color("d6ceb4")); _line(ring, 2.0, .85, 3)
		for e: float in [-1.0, 1.0]:  # shade: under the cheekbone, the temple, the jaw
			_hatch(Vector2(e * w * .72, 34), Vector2(11, 20), 26, Vector2(4, -8), .22); _hatch(Vector2(e * w * .84, -30), Vector2(7, 18), 16, Vector2(3, -7), .2); if e > 0.0: _hatch(Vector2(w * .60, 62), Vector2(18, 16), 30, Vector2(5, -7), .24)
			# Eyes.
			var x := e * (w * .44 + 3.0 * f2); var y := -10.0; var tired := 2.0 + 3.0 * f3; var ew := 14.0
			_line(_curve(Vector2(x - ew, y + 1), Vector2(x + ew, y + 1), Vector2(0, -7.5)), 2.4, .95, 2); _line(_curve(Vector2(x - ew + 2, y + 2), Vector2(x + ew - 1, y + 2), Vector2(0, 5.5)), 1.1, .6, 1); _line(_curve(Vector2(x - ew + 1, y - 6), Vector2(x + ew - 1, y - 6), Vector2(0, -5.5)), 1.0, .5, 1)
			draw_circle(_pt(x + 1, y - .5), 6.0 * _u, Color(ink, .62)); draw_circle(_pt(x + 1, y - .5), 3.0 * _u, ink); draw_circle(_pt(x + 3, y - 2.6), 1.3 * _u, Color("e4dec8")); _line(_curve(Vector2(x - 11, y + 10), Vector2(x + 11, y + 10), Vector2(0, tired)), 1.0, .45, 1)
			for i in 22: var t := i / 21.0; var bx := x - e * 17.0 + e * 36.0 * t; var by := y - 19.0 - 5.0 * sin(t * PI) + (1.0 - t) * 4.0 * f3; _line([Vector2(bx, by + 2.5), Vector2(bx + e * 5.0, by - 2.5 + 3.0 * t)], 1.5, .75, 1)
			if specs: _line(_curve(Vector2(x - 21, y - 4), Vector2(x + 21, y - 4), Vector2(0, -8)) + _curve(Vector2(x + 21, y - 4), Vector2(x + 17, y + 13), Vector2(1, 1), 4) + _curve(Vector2(x + 17, y + 13), Vector2(x - 17, y + 13), Vector2(0, 4)) + _curve(Vector2(x - 17, y + 13), Vector2(x - 21, y - 4), Vector2(-1, 1), 4), 2.4, .95, 2); _line([Vector2(x + e * 21, y - 5), Vector2(e * w * .98, y - 9)], 2.2, .9, 1)
		if specs: _line(_curve(Vector2(-w * .44 + 18, -14), Vector2(w * .44 - 18, -14), Vector2(0, -4)), 2.2, .95, 1)
		# Nose: one side of it, as everybody draws them.
		var nw := 9.0 + 5.0 * f3; _line(_curve(Vector2(-5, -8), Vector2(-7, 24), Vector2(-1.5, 0)), 1.1, .5, 1); _line([Vector2(-7, 22), Vector2(-nw - 2, 29), Vector2(-nw + 1, 34), Vector2(-4, 33), Vector2(0, 36), Vector2(5, 33), Vector2(nw, 34), Vector2(nw + 2, 28)], 1.6, .85, 2); _hatch(Vector2(7, 14), Vector2(4, 16), 14, Vector2(2, -6), .25)
		for e: float in [-1.0, 1.0]: _line(_curve(Vector2(e * (nw + 5), 30), Vector2(e * 27, 56), Vector2(e * 3, -2)), 1.0, .45, 1)
		# Mouth, shut.
		var mw := 21.0 + 7.0 * f0; _line(_curve(Vector2(-mw, 56), Vector2(mw, 55), Vector2(0, 2)), 2.2, .95, 2); _line([Vector2(-mw * .8, 53), Vector2(-5, 49), Vector2(0, 51), Vector2(5, 49), Vector2(mw * .8, 53)], 1.1, .55, 1); _line(_curve(Vector2(-mw * .6, 62), Vector2(mw * .6, 62), Vector2(0, 3.5)), 1.1, .5, 1); _hatch(Vector2(0, 69), Vector2(11, 2.5), 10, Vector2(4, 0), .28); _line(_curve(Vector2(-12, 84), Vector2(12, 84), Vector2(0, -3)), 1.0, .4, 1)
		# Hair: a cap of it, then the comb, from a parting on one side.
		var part_ := (-.38 if f2 < .5 else .38) * w; var low := -h * (.62 - .10 * f1); var tall := h * (1.14 + .07 * f3); var cap := PackedVector2Array(); var rim := []
		for i in 25: var a := PI + PI * i / 24.0; cap.append(_pt(cos(a) * w * 1.07, sin(a) * tall)); rim.append(Vector2(cos(a) * w * 1.07 + _r.randf_range(-2, 2), sin(a) * tall + _r.randf_range(-2, 2)))
		for q: Array in [[w * 1.0, 2.0], [w * .93, -26.0], [w * .80, -48.0], [w * .45, low - 2.0], [0.0, low - 6.0], [-w * .45, low - 2.0], [-w * .80, -48.0], [-w * .93, -26.0], [-w * 1.0, 2.0]]: cap.append(_pt(q[0], q[1]))
		draw_colored_polygon(cap, Color("d6ceb4")); draw_colored_polygon(cap, Color(ink, .50 if dark else .10)); _line(rim, 1.8, .7, 2)
		for i in 420 if dark else 210:
			var a := _r.randf_range(PI * 1.01, PI * 1.99); var x := cos(a) * w * 1.04; var top_ := sin(a) * tall; var y := lerpf(top_, maxf(top_, low - 4.0 if absf(x) < w * .5 else lerpf(low, 0.0, (absf(x) / w - .5) * 2.0)), _r.randf()); var away := signf(x - part_)
			_line([Vector2(x, y), Vector2(x + away * 7.0, y + 1.0 + absf(x - part_) * .07), Vector2(x + away * 12.0 * (1.0 - .6 * absf(x) / w), y + 5.0 + absf(x - part_) * .16)], 1.4, .75 if dark else .42, 1)
		_line([Vector2(part_, -tall * .93), Vector2(part_ * .9, low - 4.0)], 1.6, .5, 1)
		for e: float in [-1.0, 1.0]: for i in 26: var y := _r.randf_range(-42, 4); _line([Vector2(e * (w * 1.0 - _r.randf_range(0, 7)), y), Vector2(e * (w * .99 - _r.randf_range(0, 5)), y + 8)], 1.3, .7 if dark else .36, 1)
		if beard:
			for i in 420:
				var a := _r.randf_range(.02, PI - .02); var k := _r.randf_range(.56, 1.03); var q := Vector2(cos(a) * w * lerpf(1.0, jaw, smoothstep(0.0, .9, sin(a))) * k, sin(a) * h * k); if q.y < 38.0 and absf(q.x) < w * .72 or absf(q.y - 57.0) < 8.0 and absf(q.x) < mw: continue
				_line([q, q + Vector2(q.x * .05, _r.randf_range(5, 11))], 1.2, .62 if dark else .4, 1)
			for i in 60: var x := _r.randf_range(-1, 1) * mw; _line([Vector2(x, 42), Vector2(x * 1.12, 49 + absf(x) * .10)], 1.3, .65 if dark else .4, 1)
		# The artist's number, and where the eraser went.
		draw_rect(Rect2(_pt(-128, 120), Vector2(60, 5) * _u), Color("d6ceb4", .5)); draw_rect(Rect2(_pt(82, -148), Vector2(5, 60) * _u), Color("d6ceb4", .4))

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
	var k := 1.0; var off := Vector2.ZERO
	const TOP := 40.0; const FOOT := 34.0
	func _p(x: float, z: float) -> Vector2: return off + Vector2(x - CityMap.WEST, z - CityMap.NORTH) * k
	func _r(x0: float, z0: float, x1: float, z1: float, c: Color) -> void: draw_rect(Rect2(_p(x0, z0), _p(x1, z1) - _p(x0, z0)), c)
	func _word(f: Font, at: Vector2, t: String, px: int, c: Color, halo := true) -> void:
		var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x; at.x = clampf(at.x - w * .5, 2.0, size.x - w - 2.0)
		if halo: draw_string_outline(f, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 4, Color("ece4c8"))
		draw_string(f, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, c)
	func _pencil(at: Vector2, r: float, c: Color) -> void:  # nobody draws a round circle in a car
		var o := PackedVector2Array(); var s := hash(at) % 100 * .1
		for i in 26: var a := TAU * 1.12 * i / 25.0 + s; o.append(at + Vector2(cos(a), sin(a) * .86) * (r + sin(a * 2.0 + s) * 1.6 + i * .06))
		draw_polyline(o, c, 1.8, true)
	func _draw() -> void:
		var f := get_theme_default_font(); var ink := Color("4a4034"); var sea := Color("9dbfc4"); var road := Color("fbf6e4"); var land := Color("e4d9b6"); var green := Color("b4c594"); var edge := Color("b9ab84"); var N := CityMap.NORTH; var S := CityMap.SOUTH; var W := CityMap.WEST
		k = minf(size.x / (175.0 - W), (size.y - TOP - FOOT) / (S - N)); off = Vector2((size.x - (175.0 - W) * k) * .5, TOP + (size.y - TOP - FOOT - (S - N) * k) * .5)
		_r(W, N, 175, S, land)
		_r(-640, N, -396, S, sea); _r(W, 241, -640, 281, sea); _r(158, N, 175, S, sea); _r(-396, N, 158, -146, Color(land, .8)); _r(-396, -146, 90, -121, sea); _r(-396, 474, 158, S, sea)
		for i in 70: var y := lerpf(N, S, hash(i * 7) % 997 / 997.0); var x := lerpf(-632, -418, hash(i * 31 + 5) % 991 / 991.0); draw_line(_p(x, y), _p(x + 14, y), Color("86acb2"), 1.0)
		_r(106, N, 158, 474, Color("efe2b4")); _r(89, -121, 106, 474, green); _r(-396, 448, 106, 474, green); _r(-682, N, -640, 236, green)
		var known := {"police": "Beach Police", "hotel": "", "depot": "Bus Depot", "church": "", "bank": "", "clinic": "Clinic", "gas": "Gas", "gym": "", "office": ""}
		for b in sim.map.buildings:
			if b.has("tower") or b.has("on"): continue
			var q := _p(b.rect.position.x, b.rect.position.y); draw_rect(Rect2(q, _p(b.rect.end.x, b.rect.end.y) - q), Color("a88a6a") if b.kind in ["police", "church", "depot", "clinic"] else Color("c9b893") if known.has(b.kind) else Color("d3c69f") if b.kind != "apts" else Color("dccfa9"))
		for pass_ in 2:
			for s in CityMap.STREETS: draw_line(_p(s.x0, s.z), _p(s.x1, s.z), edge if pass_ == 0 else road, 7.5 if pass_ == 0 else 5.5)
			for a in CityMap.AVENUES: draw_line(_p(a.x, a.z0), _p(a.x, a.z1), edge if pass_ == 0 else Color("f3dc9a") if a.lanes > 1 else road, (12.0 if a.lanes > 1 else 7.5) - pass_ * 2.0)
		var rx := CityData.RAIL_X; draw_line(_p(rx, N), _p(rx, S), Color("8f8672"), 9.0); draw_line(_p(rx, N), _p(rx, S), Color("e9a45e"), 6.0); draw_line(_p(rx, N), _p(rx, S), Color("8f8672"), 1.0)
		var last := -1e9; var row := 0
		for s: Array in _sorted(CityMap.AVENUES): 
			var a: Dictionary = s[1]; var x := _p(a.x, 0).x; row = (row + 1) % 3 if x - last < 70.0 else 0; last = x
			draw_set_transform(Vector2(x + 3.5, _p(0, a.z0 + 20.0 + row * 74.0).y), PI * .5); draw_string(f, Vector2.ZERO, a.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, ink); draw_set_transform(Vector2.ZERO)
		var used := []
		for s in CityMap.STREETS:
			var at := _p(36.0 if s.x1 > 60.0 else -520.0 if s.name == "the Causeway" else -735.0, s.z) + Vector2(0, 3.5)
			_word(f, at, s.name, 10, ink, false)
			if s.x1 > 60.0: _word(f, _p(-235, s.z) + Vector2(0, 3.5), s.name, 10, ink, false)
			elif s.x0 < -900.0: _word(f, _p(-985, s.z) + Vector2(0, 3.5), s.name, 10, ink, false)
		for a: Array in CityData.AREAS:
			if a[0] in ["Alton Road", "the Causeway", "the River"]: continue
			var c: Vector2 = {"South Beach": Vector2(22, 285), "Flamingo": Vector2(-235, 168), "Overtown": Vector2(-1000, -52), "Downtown": Vector2(-735, 78), "Little Havana": Vector2(-1000, 365), "Brickell": Vector2(-745, 380)}.get(a[0], Vector2(clampf((maxf(a[1], W) + a[2]) * .5, W + 60, 90), clampf((maxf(a[3], N) + minf(a[4], S)) * .5, N + 30, S - 20))); _word(f, _p(c.x, c.y), (a[0] as String).to_upper(), 17, Color("7a4a3a"))
		_word(f, _p(-520, 190), "BISCAYNE BAY", 17, Color("4a7078"), false); _word(f, _p(-960, 264), "MIAMI RIVER", 11, Color("4a7078"), false)
		for b in sim.map.buildings: if b.kind in ["police", "depot", "clinic"]: _word(f, _p(b.rect.get_center().x, b.rect.position.y) - Vector2(0, 3), b.name, 10, Color("5a2a20")); used.append(b.id)
		# What the printer did not put there.
		var pen := Color(.16, .15, .19, .82); var blue := Color(.12, .19, .42, .85); var p := sim.player
		for w: Array in [[p.home, "home"], [p.job_b, "work"]]:
			if w[0] >= 0: var c := _p(sim.map.buildings[w[0]].rect.get_center().x, sim.map.buildings[w[0]].rect.get_center().y); _pencil(c, 15.0, blue); _word(f, c + Vector2(30, -12), w[1], 14, blue)
		for w: int in ([p.job_b] if not p.fired and sim.map.building_at(p.pos) != p.job_b else []):  # the way he walks it
			var from := CityMap.ground(p.pos); var bi := sim.map.building_at(from); if bi >= 0: from = sim.map.buildings[bi].outside
			var was := _p(from.x, from.z); var run := 0.0
			for q: Vector3 in sim.map.route(from, sim.map.buildings[w].outside):
				var z := _p(q.x, q.z); var n := int(was.distance_to(z) / 5.0)
				for i in n: run += 1.0; if int(run) % 2 == 0: draw_line(was.lerp(z, float(i) / n), was.lerp(z, float(i + 1) / n), blue, 1.8)
				if n > 0: was = z
		var me := CityMap.ground(p.pos); var mine := _p(me.x, me.z); draw_circle(mine, 4.0, Color(.62, .12, .1, .9)); draw_arc(mine, 8.0, 0, TAU, 20, Color(.62, .12, .1, .8), 1.6, true); _word(f, mine + Vector2(-22, 14), "me", 13, Color(.62, .12, .1))
		var car := _p(p.car_pos.x, p.car_pos.z); draw_line(car + Vector2(-5, -4), car + Vector2(5, 4), pen, 1.8); draw_line(car + Vector2(5, -4), car + Vector2(-5, 4), pen, 1.8); _word(f, car + Vector2(16, 12), "car", 12, pen)
		for i: Dictionary in sim.cases.incidents:
			if i.get("found", false) is bool and i.get("found", false) or i.reported >= 0.0:
				if i.victim >= 0 and not sim.people[i.victim].alive: var c := _p(i.pos.x, i.pos.z); draw_circle(c, 3.0, Color(.55, .1, .08, .8))  # as printed in the paper
		for x in range(1, 6): var at := size.x * x / 6.0; draw_line(Vector2(at, 0), Vector2(at, size.y), Color(.25, .2, .1, .13), 2.0); draw_line(Vector2(at + 2, 0), Vector2(at + 2, size.y), Color(1, 1, .9, .22), 2.0)
		draw_line(Vector2(0, size.y * .5), Vector2(size.x, size.y * .5), Color(.25, .2, .1, .13), 2.0); draw_line(Vector2(0, size.y * .5 + 2), Vector2(size.x, size.y * .5 + 2), Color(1, 1, .9, .22), 2.0)
		draw_string(f, Vector2(2, 24), "GREATER MIAMI & THE BEACHES", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, ink); draw_string(f, Vector2(size.x - 250, 22), "Compliments of Biscay Gas  ·  1986", HORIZONTAL_ALIGNMENT_RIGHT, 248, 14, Color(ink, .8))
		var n := Vector2(size.x - 24, _p(0, N).y + 34); draw_line(n, n - Vector2(0, 22), ink, 2.0); draw_line(n - Vector2(0, 22), n + Vector2(-5, -13), ink, 2.0); draw_line(n - Vector2(0, 22), n + Vector2(5, -13), ink, 2.0); draw_string(f, n + Vector2(-5, 14), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, ink)
		draw_string(f, Vector2(4, size.y - 8), "By the street signs: %s, %s." % [sim.map.street_name_at(p.pos), CityMap.area_at(p.pos)], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, ink)
	func _sorted(l: Array) -> Array: var o := l.map(func(a: Dictionary) -> Array: return [a.x, a]); o.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0]); return o
