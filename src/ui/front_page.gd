class_name FrontPage
extends RefCounted
## The Beach Examiner, laid out like something printed overnight: a banner, one story that matters, a picture in dots, thin columns.

const INK := Color("26211c")

static func lay(hud: Hud, e: Dictionary, m: Media, onto: VBoxContainer = null) -> void:
	var v: VBoxContainer = onto if onto else hud.sheet(980, 660); v.add_theme_constant_override("separation", 5); var big: bool = e.get("big", false)
	var top := HBoxContainer.new(); v.add_child(top)
	_ear(hud, top, "%s\n%d° today" % [str(e.weather).capitalize(), e.temp])
	var t := hud.text(top, "THE BEACH EXAMINER", 46, INK, false); t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ear(hud, top, "Reward stands\nat $%d" % m.reward if m and m.reward > 0 and m.stage >= 2 else "Final\nedition")
	_rule(v, 1); var d := HBoxContainer.new(); v.add_child(d)
	for q: Array in [["Vol. LXI  No. %d" % (110 + int(e.day)), HORIZONTAL_ALIGNMENT_LEFT], [str(e.date), HORIZONTAL_ALIGNMENT_CENTER], ["25 cents", HORIZONTAL_ALIGNMENT_RIGHT]]: var l := hud.text(d, q[0], 14, INK, false); l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; l.horizontal_alignment = q[1]
	_rule(v, 3)
	var list: Array = e.stories.duplicate(); var lead: Dictionary = list[0]
	for s: Dictionary in list: if s.title == e.headline: lead = s
	list.erase(lead)
	var len_ := str(e.headline).length()
	var h := hud.text(v, e.headline, (74 if len_ < 20 else 54 if len_ < 30 else 42) if big else 36 if len_ < 44 else 30, INK); h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; h.add_theme_constant_override("line_spacing", -8)
	_rule(v, 1)
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 12); row.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(row)
	var small := ["Police blotter", "Classified", "Sport", "In the courts", "Letters"]; var news: Array = list.filter(func(s: Dictionary) -> bool: return s.title not in small); var bits: Array = list.filter(func(s: Dictionary) -> bool: return s.title in small)
	# The story, under its picture.
	var a := _column(row, 2.15); var pic := Halftone.new(); pic.what = e.get("photo", {"k": "sea", "seed": e.day}); pic.media = m; pic.custom_minimum_size = Vector2(0, 218)
	if e.sketch.has("face"):
		var two := HBoxContainer.new(); two.add_theme_constant_override("separation", 10); a.add_child(two); pic.size_flags_horizontal = Control.SIZE_EXPAND_FILL; two.add_child(pic)
		var f := Hud.Face.new(); f.face = e.sketch.face; f.beliefs = e.sketch.beliefs; f.custom_minimum_size = Vector2(176, 218); two.add_child(f)
	else: a.add_child(pic)
	var cap := hud.text(a, pic.caption(), 12, Color(INK, .75)); cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_body(hud, a, lead.body, 19); _more(a, 5.2, 2); hud.text(a, "Continued on %d" % (4 + int(e.day) % 9), 12, Color(INK, .7)); _bar(row)
	var b := _column(row, 1.25)
	for i in mini(3, news.size()):
		if i: _rule(b, 1)
		hud.text(b, news[i].title, 22 if i == 0 else 18, INK).add_theme_constant_override("line_spacing", -4); _body(hud, b, news[i].body, 16); if i == 0: _more(b, 4.6, 1, 46.0)
	if news.is_empty():
		hud.text(b, "At the pictures", 22, INK); var k := int(e.day)
		for i in 4: var f: Array = FILMS[(k / 7 + i * 4) % FILMS.size()]; hud.text(b, "%s (%s)" % [f[0], f[1]], 16, INK).add_theme_constant_override("line_spacing", -3); hud.text(b, "%s  %d:15, %d:%02d, %d:%02d" % [["Lyric", "Cinema 4", "Trail Drive-in", "Bayside"][i], 2 + i % 2, 4 + i % 2, 10 * ((k / 7 + i) % 6), 7 + i % 3, 10 * ((k / 7 + i * 2) % 6)], 13, Color(INK, .8))
		_more(b, 4.6, 1)
	else: _more(b, 4.6, 1, 20.0)
	_advert(hud, b, ADS[(int(e.day) * 7 + 3) % ADS.size()])
	_bar(row); var c := _column(row, 1.0)
	if bits.is_empty() or bits.size() < 2: bits.append({"title": "Tides", "body": "High %d:%02d a.m., %d:%02d p.m. Swimmers should mind the flags." % [4 + int(e.day) % 6, int(e.day) * 50 % 60, 4 + int(e.day) % 6, (int(e.day) * 50 + 25) % 60]})
	for i in mini(3, bits.size()):
		if i: _rule(c, 1)
		var l := hud.text(c, str(bits[i].title).to_upper(), 14, INK); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _body(hud, c, str(bits[i].body).get_slice(" —", 0), 14)
		if " —" in str(bits[i].body): hud.text(c, "— " + str(bits[i].body).get_slice(" —", 1), 13, Color(INK, .8)).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_more(c, 4.2, 1)

## The same page on paper that can be held: set once, then it is a picture.
static func press(hud: Hud, e: Dictionary, m: Media) -> SubViewport:
	var w := SubViewport.new(); w.size = Vector2i(1040, 700); w.disable_3d = true; w.render_target_update_mode = SubViewport.UPDATE_ONCE
	var p := PanelContainer.new(); var sb := StyleBoxFlat.new(); sb.bg_color = Hud.PAPER; sb.set_content_margin_all(26); p.add_theme_stylebox_override("panel", sb); p.size = Vector2(1040, 700); w.add_child(p)
	var v := VBoxContainer.new(); p.add_child(v); lay(hud, e, m, v); return w

static func _ear(hud: Hud, p: Control, t: String) -> void:
	var b := PanelContainer.new(); var s := StyleBoxFlat.new(); s.bg_color = Color.TRANSPARENT; s.border_color = Color(INK, .7); s.set_border_width_all(1); s.set_content_margin_all(5); b.add_theme_stylebox_override("panel", s); b.custom_minimum_size = Vector2(112, 46); b.size_flags_vertical = Control.SIZE_SHRINK_CENTER; p.add_child(b)
	var l := hud.text(b, t, 13, INK, false); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; l.add_theme_constant_override("line_spacing", -1)
static func _rule(v: Control, h: int) -> void: var r := ColorRect.new(); r.color = Color(INK, .85); r.custom_minimum_size.y = h; v.add_child(r)
static func _bar(v: Control) -> void: var r := ColorRect.new(); r.color = Color(INK, .45); r.custom_minimum_size.x = 1; v.add_child(r)
static func _column(row: Control, w: float) -> VBoxContainer: var c := VBoxContainer.new(); c.size_flags_horizontal = Control.SIZE_EXPAND_FILL; c.size_flags_stretch_ratio = w; c.custom_minimum_size.x = 100; c.clip_contents = true; c.add_theme_constant_override("separation", 4); row.add_child(c); return c
static func _body(hud: Hud, p: Control, t: String, size: int) -> void: var l := hud.text(p, t, size, Color(INK, .92)); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_FILL; l.add_theme_constant_override("line_spacing", -1)

## Print too small to read. It is most of any newspaper.
static func _more(p: Control, line: float, cols: int, least := 14.0) -> void: var g := Small.new(); g.line = line; g.cols = cols; g.size_flags_vertical = Control.SIZE_EXPAND_FILL; g.custom_minimum_size.y = least; p.add_child(g)
class Small extends Control:
	var line := 5.0; var cols := 1
	func _draw() -> void:
		var r := RandomNumberGenerator.new(); r.seed = int(global_position.x * 3.0 + size.y); var w := (size.x - 10.0 * (cols - 1)) / cols; var ink := Color(FrontPage.INK, .52); var h := line * .42
		for c in cols:
			var y := 2.0; var left := r.randi_range(3, 8)
			while y + h < size.y:
				var x := c * (w + 10.0) + (8.0 if left == 0 else 0.0); left -= 1; var to := c * (w + 10.0) + w * (r.randf_range(.3, .8) if left < 0 else 1.0)
				while x < to - 2.0: var n := minf(r.randf_range(4.0, 17.0), to - x); draw_rect(Rect2(x, y, n, h), ink); x += n + 2.6
				if left < 0: left = r.randi_range(3, 8)
				y += line

const FILMS := [["The Long Wet Summer", "drama"], ["Night School II", "horror"], ["Cadet Trouble", "comedy"], ["Harbor Heat", "police"], ["My Aunt the Spy", "comedy"], ["Steel Meridian", "action"], ["Love, Longitude", "romance"], ["The Last Roller Rink", "dance"], ["Ninja Accountant", "action"], ["Somebody's Upstairs", "horror"], ["Pelican Summer", "family"], ["A Room in Lisbon", "subtitles"], ["Overdrawn", "comedy"], ["Moon Unit Seven", "space"], ["The Widow's Boat", "drama"]]
const ADS := [["MATTRESS KING", "He is always lying down", "Flagler at 7th"], ["THE CORALINA", "Dine by the water. Dance by mistake.", "Ocean Drive"], ["ZENTRONIC", "A picture so clear you will tidy up", "Color sets from $219"], ["SUNSET TRAVEL", "Reno, 4 nights, or anywhere else", "Ask for Lorraine"], ["DR. PELL, DENTIST", "It will not be as bad as you think", "Saturdays free"],
	["OCHO CIGARS", "Rolled in the window since 1961", "Calle Ocho"], ["COOL-AIRE", "Window units installed today", "It is ninety out there"], ["WATERBED WAREHOUSE", "Ground-floor tenants welcome", "Alton Road"], ["MERCADO SAN LAZARO", "Plantains 6 for $1. Pork, Friday", "Open Sunday"], ["PASTEL TUXEDO", "Rent the jacket. Keep the evening.", "Proms, weddings, court"],
	["FIRST GULF SAVINGS", "8 1/2% and a toaster", "Brickell"], ["CLUB NEON FLAMINGO", "Ladies free. Gentlemen, eventually.", "Till five"], ["BAY MARINE", "Hulls scraped. No questions.", "On the river"], ["VIDEO PALACE", "2 tapes, 2 nights, $5. Be kind.", "Washington Ave."], ["SENORA ALBA", "Hems, zippers, wedding gowns let out", "Upstairs"], ["CITRUS BELT MOTORS", "Nobody walks away. Nobody can.", "On the Trail"]]
static func _advert(hud: Hud, p: Control, a: Array) -> void:
	var b := PanelContainer.new(); var s := StyleBoxFlat.new(); s.bg_color = Color(INK, .08); s.border_color = INK; s.set_border_width_all(2); s.set_content_margin_all(7); b.add_theme_stylebox_override("panel", s); p.add_child(b); var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 0); b.add_child(v)
	for q: Array in [[a[0], 21], [a[1], 14], [a[2], 12]]: var l := hud.text(v, q[0], q[1], INK); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

## A newspaper photograph: dots, and not many of them.
class Halftone extends Control:
	var what := {}; var media: Media
	func caption() -> String:
		match what.get("k", ""):
			"victim": return "%s, %d. The family gave this picture." % [what.name, what.age]
			"map": return "Where they were found. Examiner drawing."
			"candles": return "Last night, near where it happened. Staff photo."
			"street": return ["Officers near the scene before dawn. Staff photo.", "The block, afterwards. Staff photo.", "Nobody would give a name. Staff photo."][int(what.get("seed", 0)) % 3]
		return ["The bay, yesterday. Staff photo.", "Noon, from the seawall. Staff photo.", "A quiet day on the water. Staff photo."][int(what.get("seed", 0)) % 3]
	static func _in(p: Vector2, c: Vector2, r: Vector2) -> float: var q := (p - c) / r; return clampf((1.0 - q.length()) * 7.0, 0.0, 1.0)
	func _value(p: Vector2, r: Array) -> float:  # 0 black .. 1 paper; p is 0..1 down and (aspect) across
		var asp := size.x / size.y
		match what.get("k", ""):
			"victim":
				var c := Vector2(asp * .5, .46); var hair: float = [.10, .24, .66, .60, .8][int(what.get("hair", 0))]; var skin: float = what.get("tone", .7); var woman: bool = what.get("sex", 0) == 1
				var g := .52 + .20 * p.y - .10 * absf(p.x - c.x); var shade := clampf((c.x - p.x) * 1.4 + .12, -.16, .2)
				g = lerpf(g, .30 + .1 * float(r[0]), _in(p, Vector2(c.x, 1.18), Vector2(.52, .40))); g = lerpf(g, skin - .16, _in(p, c + Vector2(0, .27), Vector2(.105, .2)))
				if woman: g = lerpf(g, hair, _in(p, c + Vector2(0, .05), Vector2(.255, .345)))
				g = lerpf(g, skin + shade, _in(p, c, Vector2(.175, .245)))
				if int(what.get("hair", 0)) < 4: g = lerpf(g, hair + shade * .3, _in(p, c + Vector2(.02, -.175), Vector2(.20, .115)))
				for e: float in [-1.0, 1.0]: g = lerpf(g, .16, _in(p, c + Vector2(e * .07, -.025), Vector2(.030, .015))); g = lerpf(g, .28, _in(p, c + Vector2(e * .07, -.068), Vector2(.044, .010)))
				g = lerpf(g, skin - .22, _in(p, c + Vector2(.012, .055), Vector2(.018, .035))); g = lerpf(g, .30, _in(p, c + Vector2(0, .125), Vector2(.066, .013))); return g
			"candles":
				var g := .10; for k in 13: var q := Vector2(float(r[k]) * asp, .45 + .5 * float(r[k + 13])); g += .10 / (1.0 + 340.0 * (p - q).length_squared()) + (.9 if (p - q).length() < .014 else 0.0)
				for k in 6: g = lerpf(g, .05, _in(p, Vector2(asp * (.08 + .17 * k), .36 + .05 * float(r[k])), Vector2(.055, .075))); g = lerpf(g, .07, _in(p, Vector2(asp * (.08 + .17 * k), .66 + .05 * float(r[k])), Vector2(.11, .26)))
				return g
			"street":
				var g := .74 - .35 * p.y
				for k in 5:
					var x0 := asp * k * .2; var hgt: float = .16 + .34 * float(r[k])
					if p.x > x0 and p.x < x0 + asp * .195 and p.y > hgt and p.y < .78: g = .34 + .26 * float(r[k + 5]); if fmod(p.x - x0, .13) > .04 and fmod(p.x - x0, .13) < .095 and fmod(p.y - hgt, .15) > .05 and fmod(p.y - hgt, .15) < .115: g = .13 if int(p.x * 9.0 + p.y * 31.0) % 4 else .92
				if p.y > .78: g = .40 - .2 * (p.y - .78)
				var car := Vector2(asp * .64, .82); if absf(p.x - car.x) < .30 and absf(p.y - car.y) < .055: g = .86 if absf(p.x - car.x) < .11 else .12
				if absf(p.x - car.x) < .15 - (car.y - .055 - p.y) * .5 and p.y > car.y - .12 and p.y < car.y - .05: g = .22
				if absf(p.x - car.x) < .05 and p.y > car.y - .145 and p.y <= car.y - .118: g = .95
				for e: float in [-1.0, 1.0]: g = lerpf(g, .05, _in(p, car + Vector2(e * .18, .06), Vector2(.05, .05)))
				for k in 3: var m := Vector2(asp * (.12 + .10 * k), .74); g = lerpf(g, .08, _in(p, m, Vector2(.045, .15))); g = lerpf(g, .12, _in(p, m - Vector2(0, .17), Vector2(.028, .038)))
				if absf(p.y - .80 - .02 * sin(p.x * 3.0)) < .009 and p.x < asp * .48: g = .95
				return g
			"map": return 1.0
		var g := .92 - .30 * p.y if p.y < .52 else .46 + .16 * sin(p.y * 90.0 + sin(p.x * 9.0) * 2.0) * (p.y - .4)
		g = lerpf(g, 1.0, _in(p, Vector2(asp * (.2 + .5 * float(r[0])), .20), Vector2(.09, .09))); for k in 4: g = lerpf(g, .97, .6 * _in(p, Vector2(asp * float(r[k + 1]), .12 + .16 * float(r[k + 5])), Vector2(.26, .035)))
		var s := Vector2(asp * (.3 + .4 * float(r[9])), .53); if p.y < s.y and p.y > s.y - .30 and p.x > s.x and p.x < s.x + (p.y - s.y + .30) * .5: g = .98
		if absf(p.x - s.x - .02) < .17 and p.y > s.y - .01 and p.y < s.y + .03: g = .10
		var t := Vector2(asp * .9, .30); if absf(p.x - t.x + (p.y - t.y) * .12) < .014 and p.y > t.y: g = .08
		for k in 7: var a := -PI * k / 6.0 + .12; var d := Vector2(cos(a), sin(a) * .55 + .28) * .21; var l := (p - t).dot(d) / d.length_squared(); if l > 0.0 and l < 1.0 and (p - t - d * l).length() < .016 * (1.2 - l): g = .08
		return g
	func _draw() -> void:
		var ink := Color("26211c"); draw_rect(Rect2(Vector2.ZERO, size), Color("d2c9ac"))
		if what.get("k", "") == "map" and media: _where(ink); draw_rect(Rect2(Vector2.ZERO, size), ink, false, 1.0); return
		var r := []; var rr := RandomNumberGenerator.new(); rr.seed = int(what.get("seed", 1)) * 7 + 3; for k in 40: r.append(rr.randf())
		var c := 3.6; var y := 0; var pts := PackedVector2Array()
		while y * c * .5 < size.y:
			var x := .5 * (y % 2)
			while x * c < size.x:
				var q := Vector2(x * c, y * c * .5); var k := 1.0 - clampf(_value(q / size.y, r) + (rr.randf() - .5) * .10, 0.0, 1.0)
				if k > .04: draw_rect(Rect2(q - Vector2.ONE * c * .5 * sqrt(k), Vector2.ONE * c * sqrt(k)), ink)
				x += 1.0
			y += 1
		draw_rect(Rect2(Vector2.ZERO, size), ink, false, 1.0)
	func _where(ink: Color) -> void:
		var P := func(x: float, z: float) -> Vector2: return Vector2((x - CityMap.WEST) / (175.0 - CityMap.WEST) * size.x, (z - CityMap.NORTH) / (CityMap.SOUTH - CityMap.NORTH) * size.y)
		for q: Rect2 in [Rect2(-640, CityMap.NORTH, 244, 776), Rect2(CityMap.WEST, 241, 531, 40), Rect2(158, CityMap.NORTH, 17, 776), Rect2(-396, -146, 486, 25), Rect2(-396, 474, 571, 74)]:
			var a: Vector2 = P.call(q.position.x, q.position.y); var b: Vector2 = P.call(q.end.x, q.end.y); var y := a.y; while y < b.y: draw_line(Vector2(a.x, y), Vector2(b.x, y), Color(ink, .35), 1.0); y += 3.0
		for a in CityMap.AVENUES: draw_line(P.call(a.x, a.z0), P.call(a.x, a.z1), Color(ink, .4), 1.0)
		for s in CityMap.STREETS: draw_line(P.call(s.x0, s.z), P.call(s.x1, s.z), Color(ink, .4), 1.0)
		var i := 0
		for v: Dictionary in media.toll.slice(-14):
			i += 1; var p: Vector2 = P.call(v.pos.x, v.pos.z); for e: float in [-1.0, 1.0]: draw_line(p + Vector2(-6, -6 * e), p + Vector2(6, 6 * e), ink, 3.0)
			draw_string(get_theme_default_font(), p + Vector2(8, -4), str(i), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ink)
		draw_string(get_theme_default_font(), P.call(-590, 60), "THE BAY", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(ink, .8))
