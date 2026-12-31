class_name Population
## Generates residents. Demographic weights follow South Beach's 1980s mix: many retirees,
## long-time residents and recent Cuban arrivals. Behaviour never depends on background.

const FIRST := {"en": [["Harold", "Frank", "Dennis", "Walter", "Ray", "Eddie", "Gary", "Leonard", "Curtis", "Russell", "Morris", "Stan", "Vernon", "Keith", "Howard"], ["Doris", "Linda", "Carol", "Gloria", "Denise", "Shirley", "Paula", "Ruth", "Brenda", "Sheila", "Irene", "Donna", "Estelle", "Tina", "Joyce"]],
	"es": [["Rolando", "Ernesto", "Lázaro", "Jorge", "Orlando", "Raúl", "Osvaldo", "Tomás", "Reinaldo", "Félix"], ["Marisol", "Caridad", "Mercedes", "Lourdes", "Yolanda", "Teresa", "Xiomara", "Ofelia", "Ileana", "Raquel"]],
	"ht": [["Jean-Robert", "Wilner", "Emmanuel", "Fritz", "Yves"], ["Marie-Ange", "Guerda", "Nadège", "Rose", "Yolette"]]}
const LAST := {"en": ["Kessler", "Dorsey", "Whitfield", "Pruitt", "Lindqvist", "Marsh", "Tolliver", "Abrams", "Haskell", "Boyd", "Greer", "Novak", "Feldman", "Langley", "Sutter", "Weiss", "Coates"],
	"es": ["Valdés", "Iglesias", "Quintana", "Perdomo", "Machado", "Fuentes", "Barrios", "Montalvo", "Cárdenas", "Sosa", "Arencibia"], "ht": ["Baptiste", "Desrosiers", "Toussaint", "Laguerre", "Pierre-Louis", "Celestin"]}
const SKIN := {"en": ["e0b08e", "d59f7c", "c98f6c", "7a4c32", "5a3522"], "es": ["d8a57e", "c48a62", "a66d48", "7d5036"], "ht": ["5b3623", "4a2b1c", "6b4129"]}
const HAIR := ["15100e", "3d2617", "a07a48", "a8a39a", "8b8378"]
const TOPS := ["e6e0d0", "24242a", "8e2f2c", "3f6585", "4a6b4c", "d2b45c", "6a4a34", "85858a"]
const TOPS2 := ["7fa3b0", "7a2f3a", "e0d2b0", "d9d2c0", "d9c28a", "a85a3a", "c8a878", "4a4a58"]
const BOTTOMS := ["34343c", "4a5a78", "8f8468", "5c4a3a", "c3b696", "2a3548"]
const BLOOD := {"O+": .38, "A+": .34, "B+": .09, "O-": .07, "A-": .06, "AB+": .03, "B-": .02, "AB-": .01}
## Who is behind the counter: archetype, then shifts as [start hour, hours]. One person each, two for the busy ones.
const STAFF := {"mart": ["clerk", [7, 8], [15, 8]], "diner": ["cook", [6, 8], [17, 8], [11, 8]], "cafe": ["cook", [7, 8], [14, 8.5]], "bar": ["bartender", [15, 7], [20, 7.5]], "club": ["bartender", [20, 8.5], [20, 8.5]], "hotel": ["hotel", [7, 8], [15, 8], [23, 8]],
	"clinic": ["nurse", [7, 8], [15, 8], [23, 8], [8, 9]], "laundry": ["clerk", [9, 9]], "barber": ["clerk", [9, 9.5]], "thrift": ["clerk", [9.5, 10]], "pawn": ["clerk", [9, 10.5]], "hardware": ["clerk", [8.8, 10]], "pharmacy": ["clerk", [9, 10.5]], "records": ["clerk", [10, 10]], "electronics": ["clerk", [9.5, 10]],
	"books": ["clerk", [9.5, 10]], "bank": ["office", [8.7, 8], [8.8, 8], [9, 8]], "depot": ["clerk", [6, 8], [14, 8], [22, 8]], "church": ["pastor", [9, 9]], "garage": ["mechanic", [8, 9], [8.2, 9]], "warehouse": ["labor", [6, 10], [6, 10], [7, 9.5]], "gym": ["trainer", [8, 9], [13, 9]], "gas": ["clerk", [6, 8], [14, 8], [22, 8]],
	"office": ["office", [8.5, 9], [8.7, 9], [9, 8.6]], "police": ["office", [8, 9]]}
const BANDS := {"old": [62, 84], "worker": [24, 58], "young": [20, 30], "family": [28, 56], "poor": [24, 62], "rich": [38, 72], "night": [21, 38], "artist": [22, 48]}
## Work found outside the neighborhood, by kind of household.
const ELSEWHERE := {"worker": ["labor", "labor", "office"], "young": ["student", "nightlife", "labor"], "family": ["office", "labor"], "poor": ["labor", "idle", "idle"], "rich": ["office", "office", "idle"], "night": ["nightlife"], "artist": ["artist", "nightlife"], "old": ["retiree"]}

static func pick(rng: RandomNumberGenerator, w: Dictionary) -> Variant:
	var total := 0.0
	for k in w: total += w[k] if not w[k] is Array else w[k][0]
	var r := rng.randf() * total
	for k in w:
		r -= w[k] if not w[k] is Array else w[k][0]
		if r <= 0.0: return k
	return w.keys()[0]

static func person(rng: RandomNumberGenerator, id: int, age: int, sex: int, lang: String, last := "") -> Npc:
	var n := Npc.new(); n.id = id; n.age = age; n.sex = sex; n.lang = lang
	n.name = "%s %s" % [FIRST[lang][sex][rng.randi() % FIRST[lang][sex].size()], last if last != "" else LAST[lang][rng.randi() % LAST[lang].size()]]
	for t: String in ["bold", "empathy", "suspicion", "social", "civic"]: n.set(t, clampf(rng.randfn(.5, .2), .02, .98))
	n.shift = rng.randf_range(-.33, .33); n.blood_type = pick(rng, BLOOD); n.devout = clampf(rng.randfn(.62 if age > 60 else .4, .25), 0, 1)
	return n

## Who lives together behind one door.
static func household(map: CityMap, rng: RandomNumberGenerator, b: int, u: Dictionary, out: Array[Npc]) -> void:
	var area: String = map.buildings[b].area; var band: Array = BANDS.get(u.taste, [24, 60]); var beds: int = u.beds
	var lang: String = pick(rng, {"Little Havana": {"en": .1, "es": .87, "ht": .03}, "Overtown": {"en": .78, "es": .08, "ht": .14}, "Downtown": {"en": .45, "es": .42, "ht": .13}}.get(area, {"en": .58, "es": .36, "ht": .06}))
	var age := rng.randi_range(band[0], band[1]); var sex := rng.randi() % 2; var a := person(rng, out.size(), age, sex, lang); var group: Array[Npc] = [a]
	if beds > 1 and rng.randf() < (.45 if u.taste in ["poor", "night"] else .72 if u.taste != "young" else .85):
		var last: String = a.name.get_slice(" ", a.name.get_slice_count(" ") - 1)
		if u.taste in ["young", "poor"]: group.append(person(rng, 0, clampi(age + rng.randi_range(-4, 4), 20, 62), rng.randi() % 2, lang)); a.tie = "roommate"; group[1].tie = "roommate"
		else: group.append(person(rng, 0, clampi(age + rng.randi_range(-6, 6), 21, 84), 1 - sex, lang, last)); a.tie = "spouse"; group[1].tie = "spouse"
		if beds > 2 and u.taste == "family" and rng.randf() < .7:
			var grown := age > 44 and rng.randf() < .55; var c := person(rng, 0, rng.randi_range(19, 26) if grown else rng.randi_range(64, 82), rng.randi() % 2, lang, last); c.tie = "child" if grown else "parent"; group.append(c)
	for n in group:
		n.id = out.size(); n.home = b; n.unit = u.id; n.taste = u.taste; n.household = group[0].id; out.append(n)
		for o in group: if o != n and not o.id in n.friends: n.friends.append(o.id)
	for n in group: n.friends.clear(); for o in group: if o != n: n.friends.append(o.id)

static func generate(map: CityMap, rng: RandomNumberGenerator, _count: int, reserved: Dictionary) -> Array[Npc]:
	var out: Array[Npc] = []
	for b in map.buildings:
		for u: Dictionary in b.plan.get("units", []):
			if reserved.get("home") == b.id and reserved.get("unit") == u.id: continue
			if rng.randf() < .07: continue  # for rent
			household(map, rng, b.id, u, out)
		if b.floors > 1 and b.kind == "apts" and b.style in ["walkup", "gallery", "court", "tower", "rooming"]:
			for i in (4 if b.style == "tower" else 2): household(map, rng, b.id, {"id": -1, "taste": "rich" if b.style == "tower" else ["old", "worker", "young"][rng.randi() % 3], "beds": 2}, out)
		if b.kind == "hotel":
			for i in (5 if b.area == "South Beach" else 4):
				var n := person(rng, out.size(), rng.randi_range(22, 66), rng.randi() % 2, pick(rng, {"en": .7, "es": .3})); n.home = b.id; n.job = "tourist"; n.taste = "guest"
				if i > 2: n.age = rng.randi_range(64, 84); n.job = "retiree"; n.taste = "old"
				out.append(n)
	for i in 16:
		var n := person(rng, out.size(), rng.randi_range(30, 65), 0 if rng.randf() < .75 else 1, pick(rng, {"en": .7, "es": .2, "ht": .1})); n.job = "homeless"; n.taste = "street"; out.append(n)
	# Jobs go to whoever lives near them, as they usually do.
	var posts := []
	for b in map.buildings:
		var st: Array = STAFF.get(b.kind, [])
		if st.is_empty(): continue
		var closed := [0, 6] if b.kind in ["office", "bank", "warehouse"] else [0] if b.kind == "garage" else []; var spare := []
		for i in range(1, st.size()):  # five days each; whoever fills in takes the other two
			var week := {}; var off: Array = closed + ([] if closed.size() > 1 else [(b.id + i * 2) % 7] if closed.size() == 1 else [(b.id + i * 2) % 7, (b.id + i * 2 + 1) % 7])
			for d in 7: if not d in off: week[d] = st[i]
			for d: int in off: if not d in closed: spare.append([d, st[i]])
			posts.append([b.id, st[0], week, i])
		while not spare.is_empty() and closed.is_empty() and b.kind not in ["police", "gym", "laundry"]:
			var week := {}
			for e: Array in spare.duplicate(): if not week.has(e[0]) and week.size() < 5: week[e[0]] = e[1]; spare.erase(e)
			posts.append([b.id, st[0], week, 1 if b.kind in ["mart", "hotel", "diner", "clinic"] else 5])
	posts.sort_custom(func(a: Array, z: Array) -> bool: return a[3] < z[3] if a[3] != z[3] else a[0] < z[0])
	for p: Array in posts:
		var best: Npc = null; var s := 1e9; var at: Vector3 = map.buildings[p[0]].door
		for n in out:
			if n.job != "" or n.age > 63 or n.home < 0: continue
			var d: float = map.buildings[n.home].door.distance_to(at) + rng.randf() * 90.0
			if n.taste == "rich": d += 0.0 if p[1] == "office" else 400.0
			if (p[1] == "bartender") != (n.taste == "night"): d += 60.0
			if d < s: s = d; best = n
		if best == null or s > 700.0: continue
		best.job = p[1]; best.work = p[0]; best.week = p[2]
	for n in out: occupy(n, rng)
	var near := {}  # neighbours and coworkers are who people know
	for n in out:
		near.get_or_add("h%d" % n.home, []).append(n.id)
		if n.work >= 0: near.get_or_add("w%d" % n.work, []).append(n.id)
	for n in out:
		var pool: Array = near["h%d" % n.home] + near.get("w%d" % n.work, []) if n.home >= 0 else [rng.randi() % out.size()]
		for k in rng.randi_range(1, 4):
			var o := out[pool[rng.randi() % pool.size()] if rng.randf() < .8 else rng.randi() % out.size()]
			if o != n and not o.id in n.friends: n.friends.append(o.id); if not n.id in o.friends: o.friends.append(n.id)
	return out

## Something to do all day, and clothes for it.
static func occupy(n: Npc, rng: RandomNumberGenerator) -> void:
	if n.job == "":
		if n.age > 63: n.job = "retiree"
		else: var e: Array = ELSEWHERE.get(n.taste, ["labor"]); n.job = e[rng.randi() % e.size()]
		if n.job == "student" and n.age > 27: n.job = "labor"
	if n.work < 0 and n.job in ["office", "labor", "student"]: for d in range(1, 6): n.week[d] = {"office": [8.4, 9.1], "labor": [6.4, 10], "student": [8.2, 5.8]}[n.job]
	dress(n, rng)

static func dress(n: Npc, rng: RandomNumberGenerator) -> void:
	var old := n.age > 61
	var bodies: Array = [["m_guayabera", "m_tee", "m_tee", "m_track", "m_jacket"], ["f_blouse", "f_dress", "f_tee", "f_jacket"]][n.sex]
	match n.job:
		"office": bodies = [["m_suit"], ["f_blouse", "f_dress"]][n.sex]
		"retiree": bodies = [["m_guayabera", "m_guayabera", "m_heavy"], ["f_dress", "f_heavy", "f_blouse"]][n.sex]
		"tourist", "student": bodies = [["m_tank", "m_tee", "m_guayabera"], ["f_tank", "f_dress", "f_tee"]][n.sex]
		"labor", "mechanic", "trainer", "idle": bodies = [["m_tee", "m_tee", "m_tank", "m_track"], ["f_tee", "f_tank", "f_blouse"]][n.sex]
		"pastor": bodies = [["m_suit"], ["f_blouse"]][n.sex]
		"nightlife", "bartender", "artist": bodies = [["m_jacket", "m_suit", "m_guayabera"], ["f_dress", "f_jacket", "f_tank"]][n.sex]
	var body: String = bodies[rng.randi() % bodies.size()]
	if rng.randf() < .16: body = ["m_heavy", "f_heavy"][n.sex]
	var hair := 3 if old and rng.randf() < .8 else int(pick(rng, {0: .5, 1: .4, 2: .12, 3: .03}))
	if n.lang == "ht" and not old: hair = 0
	var heads: Array = [["m_short", "m_short", "m_slick", "m_mullet", "m_beard", "m_glasses", "m_cap"], ["f_long", "f_perm", "f_bob", "f_perm"]][n.sex]
	var skin: String = SKIN[n.lang][rng.randi() % SKIN[n.lang].size()]
	var dark := Color(skin).get_luminance() < .32
	if dark: heads = [["m_short", "m_afro", "m_beard", "m_cap"], ["f_afro", "f_bob", "f_perm"]][n.sex]; hair = 3 if old else 0
	if old: heads = [["m_bald", "m_bald", "m_glasses", "m_short", "m_cap"], ["f_bun", "f_bob", "f_bun"]][n.sex]
	var head: String = heads[rng.randi() % heads.size()]
	var h := clampf(rng.randfn(1.755 if n.sex == 0 else 1.62, .065) - (.03 if old else 0.0), 1.48, 1.96)
	var top := rng.randi_range(0, 7)
	var pattern := 0
	if body in ["m_tee", "m_tank", "f_tee", "f_tank"]: pattern = [0, 0, 1, 1][rng.randi() % 4]
	elif body in ["m_guayabera", "m_heavy", "f_dress", "f_heavy"]: pattern = [0, 0, 2, 3][rng.randi() % 4]
	if body == "m_suit": top = [1, 7, 6, 0][rng.randi() % 4]
	n.look = {"body": body, "head": head, "skin": skin, "hair": HAIR[hair], "top": TOPS[top], "top2": TOPS2[top], "bottom": BOTTOMS[rng.randi() % 6], "shoe": ["1c1815", "3c2a1e", "8a8278"][rng.randi() % 3], "pattern": pattern, "height": h}
	n.attrs = {"sex": n.sex, "height": height_bin(h), "build": 2 if "heavy" in body else (0 if rng.randf() < .3 else 1), "hair": 4 if head == "m_bald" else hair,
		"hairlen": {"f_long": 2, "f_perm": 2, "m_mullet": 1, "f_bob": 1, "m_afro": 1}.get(head, 0), "beard": 1 if head in ["m_beard", "m_slick"] else 0, "glasses": 1 if head in ["m_glasses", "m_bald", "f_bun"] else 0, "top": top, "car": 0,
		"face": [rng.randf(), rng.randf(), rng.randf(), rng.randf()]}

static func height_bin(h: float) -> int:
	return 0 if h < 1.57 else 1 if h < 1.68 else 2 if h < 1.79 else 3 if h < 1.88 else 4

## Hours left of the shift somebody is on, or 0.
static func on_shift(n: Npc, hour: float, day: int) -> float:
	for back in 2:
		var w: Array = n.week.get(posmod(day - back, 7), [])
		if w.is_empty(): continue
		var since: float = hour + 24.0 * back - w[0]
		if since >= 0.0 and since < w[1]: return w[1] - since
	return 0.0

## What someone does at an hour: [activity, hours to spend]. day is the weekday, 0 Sunday.
static func plan(n: Npc, hour: float, weekend: bool, rng: RandomNumberGenerator, outdoors_ok: bool, fear: float, day := 1) -> Array:
	var h := fposmod(hour + n.shift, 24.0); var a := "home"; var d := 1.0
	var bed: float = {"retiree": 21.7, "nightlife": 3.6, "student": .8, "artist": 1.2, "tourist": .6, "homeless": 22.0, "idle": .2}.get(n.job, 23.2); var sleeps := 8.0
	if n.week: # sleep fits around the shift
		var w: Array = n.week.values()[0]
		bed = fposmod(w[0] + w[1] + (1.2 if w[0] >= 18 else 3.0), 24.0) if w[0] >= 12 else fposmod(w[0] - 9.0, 24.0); sleeps = 7.6
	var asleep := fposmod(h - bed, 24.0) < sleeps
	var left := on_shift(n, hour, day)
	if left > 0.0: return ["work" if n.work >= 0 else "away", maxf(.25, minf(left, 2.0))]
	var o: Array
	if n.job == "homeless": o = ["alley"] if h < 7 or h > 22 else ["bench", "stroll", "alley", "bench"]; d = 1.5; asleep = false
	elif asleep: o = ["sleep"]; d = minf(2.0, sleeps - fposmod(h - bed, 24.0) + .2)
	elif day == 0 and h > 9.0 and h < 12.4 and n.devout > .52: o = ["church"]; d = 1.6
	elif h < 9.0: o = ["home", "home", "home", "home", "home", "eat", "stroll"]; d = .8
	elif h > 11.8 and h < 13.4: o = ["eat", "home", "home"]; d = .8
	elif h > 17.6 and h < 19.6: o = ["home", "home", "home", "eat"]; d = 1.3
	else:
		match n.job:
			"retiree": o = ["bench", "stroll", "lobby", "shop", "home", "home", "visit", "domino"] if h < 20.0 else ["home", "home", "home", "stroll"]; d = 1.1
			"tourist": o = ["beach", "beach", "eat", "shop", "stroll"] if h < 17 else ["stroll", "eat", "bar", "lobby", "club" if h > 21 else "stroll"]
			"nightlife": o = ["club", "club", "bar", "visit"] if h >= 21.4 or h < 3.2 else ["beach", "home", "shop", "eat", "stroll", "gym"]; d = 1.5
			"student", "artist": o = ["beach", "records", "home", "visit", "home", "laundry"] if h < 20 else ["home", "bar", "visit", "home", "club" if h > 21 else "stroll"]
			"idle": o = ["home", "stroll", "bench", "domino", "bar" if h > 15 else "home", "visit"]; d = 1.3
			_: o = (["shop", "home", "stroll", "laundry", "beach", "visit", "home", "gym"] if h < 18.0 else ["home", "home", "home", "bar", "visit", "stroll", "home"]); d = 1.2
	a = o[rng.randi() % o.size()]
	if a == "domino" and (n.home < 0 or n.age < 45): a = "bench" if n.age > 60 else "home"
	# The city adapts: rain and fear keep people in, and off their neighbours' doorsteps.
	if a in ["bench", "stroll", "beach", "domino"] and not outdoors_ok: a = "home"
	var night_out := h > 20.5 or h < 5 or fear > .5 and h > 19.0
	if night_out and a in ["stroll", "bar", "club", "eat", "beach", "bench", "domino", "visit", "laundry", "gym"] and rng.randf() < 1.7 * fear * (1.2 - n.bold): a = "home"
	return [a, d * rng.randf_range(.75, 1.25)]
