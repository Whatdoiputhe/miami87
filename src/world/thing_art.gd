class_name ThingArt
extends RefCounted
## What a hand can hold, standing as it would on a table, with the origin where the hand goes. Bottom is Goods.rest below it.

static var _made := {}
static func mesh(k: String) -> Mesh:
	if not _made.has(k): _made[k] = _make(k)
	return _made[k]

## How far in front of the palm the middle of the thing is, and how it is turned when a hanging hand carries it.
const GIRTH := {"coffee": .038, "empty cup": .038, "soda": .033, "empty can": .033, "beer": .031, "empty bottle": .031, "liquor": .034, "chips": .03, "bleach": .0, "sandwich": .04, "aspirin": .02, "camera": .05, "umbrella": .012, "flashlight": .018, "purse": .0, "bag": .0, "silverware": .03, "drill": .02, "rags": .03, "gloves": .025, "bandage": .03}
const FLAT := ["newspaper", "magazine", "book", "record"]  ## carried on edge
const HANG := ["purse", "bag", "bleach"]                   ## carried by a handle, arm straight

static func _make(k: String) -> Mesh:
	var s := Shape.new(); var m := "trimmat"; var T := func(h: String, q := 1.0) -> Color: return Shape.tint(h, q)
	var y: float = -Goods.of(k).rest; var V := func(a: float, b: float, c: float) -> Vector3: return Vector3(a, b, c)
	match k:
		"coffee", "empty cup":
			s.rod(m, V.call(0, y, 0), V.call(0, .052, 0), .028, .040, 12, T.call("e6e0d0")); s.rod(m, V.call(0, -.018, 0), V.call(0, .022, 0), .0346, .0382, 12, T.call("2a5a8a"), false); s.rod(m, V.call(0, -.002, 0), V.call(0, .008, 0), .0362, .0374, 12, T.call("c8a050"), false)
			s.rod(m, V.call(0, .050, 0), V.call(0, .056, 0), .042, .041, 12, T.call("e6e0d0"), false); s.rod(m, V.call(0, .0525, 0), V.call(0, .0535, 0), .037, .037, 12, T.call("2a1408" if k == "coffee" else "b8a890"))
		"soda", "empty can":
			s.rod(m, V.call(0, y, 0), V.call(0, .052, 0), .032, .033, 12, T.call("b03028")); s.rod(m, V.call(0, -.03, 0), V.call(0, .02, 0), .0336, .0336, 12, T.call("e8e2d2"), false); s.rod(m, V.call(0, -.016, 0), V.call(0, .008, 0), .034, .034, 12, T.call("e0a030"), false); s.rod("chrome", V.call(0, .052, 0), V.call(0, .060, 0), .033, .027, 12, T.call("b8bcc0")); s.box("chrome", V.call(0, .062, .008), Vector3(.012, .002, .02), T.call("9a9ea2"))
		"beer", "empty bottle":
			s.rod(m, V.call(0, y, 0), V.call(0, .03, 0), .030, .030, 12, T.call("7a4018", 1.1)); s.rod(m, V.call(0, .03, 0), V.call(0, .075, 0), .030, .013, 12, T.call("7a4018", 1.1), false); s.rod(m, V.call(0, .075, 0), V.call(0, .125, 0), .013, .012, 10, T.call("7a4018", 1.1)); s.rod(m, V.call(0, -.055, 0), V.call(0, .012, 0), .0308, .0308, 12, T.call("d8c080"), false); s.rod(m, V.call(0, -.03, 0), V.call(0, -.012, 0), .0312, .0312, 12, T.call("8a2a20"), false)
		"liquor":
			s.box(m, V.call(0, -.02, 0), Vector3(.075, .14, .034), T.call("8a4a18", .8)); s.box(m, V.call(0, -.025, .018), Vector3(.06, .08, .002), T.call("e8dcb8"), "zZ"); s.box(m, V.call(0, -.02, .0195), Vector3(.045, .02, .002), T.call("7a2018"), "zZ"); s.rod(m, V.call(0, .05, 0), V.call(0, .085, 0), .013, .012, 9, T.call("8a4a18", .8)); s.rod(m, V.call(0, .080, 0), V.call(0, .100, 0), .014, .014, 9, T.call("1c1a18"))
		"sandwich":
			s.rod(m, V.call(0, 0, -.095), V.call(0, 0, .06), .030, .030, 10, T.call("d8b070")); s.box(m, V.call(0, .0, -.0975), Vector3(.05, .010, .004), T.call("c86a5a")); s.box(m, V.call(0, .012, -.0975), Vector3(.045, .006, .004), T.call("e8d070")); s.rod(m, V.call(0, 0, -.02), V.call(0, 0, .085), .033, .034, 10, T.call("e8e4d8"))
		"candy bar": s.box(m, V.call(0, 0, 0), Vector3(.045, .022, .13), T.call("7a2a1c")); s.box(m, V.call(0, .0115, 0), Vector3(.034, .001, .08), T.call("f0d060"), "Y")
		"chips": s.box(m, V.call(0, 0, 0), Vector3(.13, .15, .045), T.call("d8a020")); s.box(m, V.call(0, .01, .0235), Vector3(.10, .05, .002), T.call("b02a20"), "zZ"); s.box(m, V.call(0, .01, -.0235), Vector3(.10, .05, .002), T.call("b02a20"), "zZ"); for e: float in [-1.0, 1.0]: s.box(m, V.call(0, e * .078, 0), Vector3(.13, .014, .006), T.call("e8c060"))
		"cigarettes": s.box(m, V.call(0, 0, 0), Vector3(.055, .022, .088), T.call("e8e4d8")); s.box(m, V.call(0, 0, .012), Vector3(.0555, .0225, .05), T.call("a82a24")); s.box(m, V.call(0, 0, -.045), Vector3(.05, .018, .004), T.call("c8b070"))
		"bandage": s.box(m, V.call(0, 0, 0), Vector3(.075, .055, .10), T.call("e8e4dc")); s.box(m, V.call(0, .028, 0), Vector3(.012, .001, .034), T.call("b02a24"), "Y"); s.box(m, V.call(0, .0285, 0), Vector3(.034, .001, .012), T.call("b02a24"), "Y")
		"aspirin": s.rod(m, V.call(0, y, 0), V.call(0, .02, 0), .020, .020, 10, T.call("e8e4d0")); s.rod(m, V.call(0, .02, 0), V.call(0, .036, 0), .019, .019, 10, T.call("c83028")); s.rod(m, V.call(0, -.02, 0), V.call(0, .008, 0), .0205, .0205, 10, T.call("d8a030"), false)
		"rags": for q: Array in [[0.0, -.006, 0.0, .15, .11], [.02, .006, .01, .12, .13], [-.02, .014, -.01, .09, .08]]: s.box("fabric", V.call(q[0], q[1], q[2]), Vector3(q[3], .016, q[4]), T.call("c8bca4"))
		"bleach":
			s.box(m, V.call(0, -.05, 0), Vector3(.12, .18, .085), T.call("e4e6e2")); s.box(m, V.call(0, -.06, .0435), Vector3(.10, .10, .002), T.call("2a5aa0"), "zZ"); s.box(m, V.call(0, -.05, .045), Vector3(.08, .03, .002), T.call("e8d040"), "zZ"); s.rod(m, V.call(-.02, .04, 0), V.call(-.02, .085, 0), .018, .015, 8, T.call("2a5aa0")); s.rod(m, V.call(.055, .055, 0), V.call(.055, -.03, 0), .010, .010, 6, T.call("e4e6e2")); s.rod(m, V.call(-.01, .055, 0), V.call(.055, .055, 0), .010, .010, 6, T.call("e4e6e2"))
		"gloves": for e: float in [0.0, 1.0]: s.box(m, V.call(.012 * e, -.008 + .016 * e, .01 * e), Vector3(.10, .015, .13), T.call("a8824a")); s.box(m, V.call(.012 * e, -.008 + .016 * e, .09 + .01 * e), Vector3(.085, .017, .05), T.call("c0a878")); for f in 4: s.rod(m, V.call(-.036 + .024 * f + .012 * e, -.008 + .016 * e, -.06), V.call(-.036 + .024 * f + .012 * e, -.008 + .016 * e, -.125), .010, .009, 6, T.call("a8824a"))
		"umbrella": s.rod(m, V.call(0, 0, .10), V.call(0, 0, -.52), .010, .004, 6, T.call("8a8c90")); s.rod("fabric", V.call(0, 0, .02), V.call(0, 0, -.46), .026, .010, 8, T.call("1e2024")); s.rod(m, V.call(0, 0, .02), V.call(0, 0, .14), .013, .013, 8, T.call("3a2616"))
		"flashlight": s.rod(m, V.call(0, 0, .09), V.call(0, 0, -.06), .017, .017, 10, T.call("26282a")); s.rod(m, V.call(0, 0, -.06), V.call(0, 0, -.10), .018, .028, 10, T.call("26282a")); s.rod(m, V.call(0, 0, -.10), V.call(0, 0, -.108), .027, .027, 10, T.call("e8e4c8")); s.box(m, V.call(0, .018, -.02), Vector3(.01, .006, .025), T.call("b03028"))
		"newspaper":
			for q: Array in [[0.0, 0.0, "d2ccba"], [.004, .006, "c4bea8"], [-.003, .011, "d6d0be"]]: s.box(m, V.call(q[0], -.006 + q[1], 0), Vector3(.17, .006, .30), T.call(q[2]))
			s.box(m, V.call(0, .0085, -.10), Vector3(.13, .0006, .025), T.call("2a2826"), "Y")
			s.box(m, V.call(-.03, .0085, -.02), Vector3(.075, .0006, .085), T.call("6a6660"), "Y")
			for k2 in 7: s.box(m, V.call(.045, .0085, -.055 + k2 * .013), Vector3(.05, .0006, .005), T.call("8a867a"), "Y"); s.box(m, V.call(0, .0085, .045 + k2 * .013), Vector3(.14, .0006, .005), T.call("8a867a"), "Y")
		"magazine": s.box(m, V.call(0, 0, 0), Vector3(.20, .007, .27), T.call("d8386a")); s.box(m, V.call(0, .004, -.10), Vector3(.17, .0006, .045), T.call("f4ecd0"), "Y"); s.box(m, V.call(.01, .004, .03), Vector3(.12, .0006, .16), T.call("48a8b0"), "Y"); s.box(m, V.call(.01, .0045, .0), Vector3(.06, .0006, .06), T.call("e8b890"), "Y")
		"book":
			s.box(m, V.call(0, 0, 0), Vector3(.105, .024, .165), T.call("e8dfc8"))
			for e: float in [-1.0, 1.0]: s.box(m, V.call(0, e * .0125, 0), Vector3(.108, .002, .168), T.call("2c4a34"))
			s.box(m, V.call(-.054, 0, 0), Vector3(.002, .026, .168), T.call("2c4a34"))
			s.box(m, V.call(0, .014, -.03), Vector3(.08, .0006, .03), T.call("e0c050"), "Y")
		"record": s.box(m, V.call(0, 0, 0), Vector3(.31, .005, .31), T.call("20303c")); s.rod(m, V.call(0, .0026, .02), V.call(0, .0034, .02), .10, .10, 20, T.call("d86a30")); s.rod(m, V.call(0, .0032, .02), V.call(0, .0040, .02), .06, .06, 16, T.call("e8c060")); s.box(m, V.call(0, .003, -.12), Vector3(.26, .0006, .035), T.call("e8e0c8"), "Y")
		"wallet": s.box(m, V.call(0, 0, 0), Vector3(.095, .020, .115), T.call("3a2214")); s.box(m, V.call(.045, 0, 0), Vector3(.006, .010, .105), T.call("8a9a78"))
		"purse": s.box(m, V.call(0, -.02, 0), Vector3(.27, .19, .09), T.call("7a2a34")); s.box(m, V.call(0, .035, .047), Vector3(.27, .09, .006), T.call("8a323e")); s.box("chrome", V.call(0, .0, .052), Vector3(.035, .022, .006), T.call("d8b060")); s.tube(m, [Vector3(-.12, .07, 0), Vector3(-.07, .20, 0), Vector3(.07, .20, 0), Vector3(.12, .07, 0)], .008, T.call("7a2a34"))
		"watch", "gold watch":
			var c := "b8bcc0" if k == "watch" else "d8b050"; for q in 10: var a := TAU * q / 10.0; var a2 := TAU * (q + 1) / 10.0; s.rod("chrome" if k != "watch" else m, V.call(cos(a) * .028, 0, sin(a) * .028), V.call(cos(a2) * .028, 0, sin(a2) * .028), .006, .006, 5, T.call(c if k != "watch" else "2a2018"))
			s.rod("chrome", V.call(0, 0, -.027), V.call(0, 0, -.038), .018, .018, 14, T.call(c)); s.rod(m, V.call(0, 0, -.038), V.call(0, 0, -.0385), .015, .015, 14, T.call("ece6d2"))
		"ring":
			for q in 12: var a := TAU * q / 12.0; var a2 := TAU * (q + 1) / 12.0; s.rod("chrome", V.call(cos(a) * .010, 0, sin(a) * .010), V.call(cos(a2) * .010, 0, sin(a2) * .010), .0022, .0022, 5, T.call("e0b850"))
			s.box("chrome", V.call(0, 0, -.013), Vector3(.006, .006, .005), T.call("e8f0f4"))
		"necklace":
			for q in 22: var a := TAU * q / 22.0; s.box("chrome", V.call(cos(a) * .045, -.004 + .002 * sin(a * 5.0), sin(a) * .06), Vector3(.007, .003, .007), T.call("e0b850"))
			s.box("chrome", V.call(0, 0, .068), Vector3(.012, .004, .016), T.call("5a90a8"))
		"earrings": for e: float in [-1.0, 1.0]: s.box("chrome", V.call(e * .012, 0, 0), Vector3(.009, .006, .009), T.call("e0b850")); s.box("chrome", V.call(e * .012, 0, .012), Vector3(.007, .005, .012), T.call("b8d8d0"))
		"silverware": s.rod("fabric", V.call(0, 0, -.12), V.call(0, 0, .12), .032, .032, 9, T.call("5a2a3a")); s.rod("fabric", V.call(0, 0, -.01), V.call(0, 0, .01), .034, .034, 9, T.call("c8b070")); for q in 5: s.rod("chrome", V.call(-.018 + .009 * q, .006 * (q % 2), -.12), V.call(-.018 + .009 * q, .006 * (q % 2), -.155), .004, .006, 5, T.call("c8ccd0"))
		"camera": s.box(m, V.call(0, -.005, 0), Vector3(.14, .085, .045), T.call("1e1e20")); s.box("chrome", V.call(0, .042, 0), Vector3(.13, .015, .040), T.call("b8bcc0")); s.box("chrome", V.call(0, .056, .0), Vector3(.045, .022, .038), T.call("b8bcc0")); s.rod(m, V.call(0, -.005, -.02), V.call(0, -.005, -.065), .032, .030, 14, T.call("18181a")); s.rod("chrome", V.call(0, -.005, -.066), V.call(0, -.005, -.067), .022, .022, 12, T.call("3a4a68"))
		"cassette player": s.box(m, V.call(0, 0, 0), Vector3(.09, .035, .125), T.call("3a5a88")); s.box("chrome", V.call(0, .018, .01), Vector3(.07, .002, .06), T.call("2a2c30")); s.box(m, V.call(.0, .018, -.045), Vector3(.05, .002, .012), T.call("e8d8a0")); s.tube(m, [Vector3(0, .01, -.06), Vector3(-.05, .02, -.10), Vector3(-.03, .0, -.05), Vector3(.05, .015, -.02)], .002, T.call("1a1a1a"))
		"radio": s.box(m, V.call(0, 0, 0), Vector3(.34, .18, .13), T.call("7a4a28")); s.box(m, V.call(-.05, 0, -.066), Vector3(.20, .13, .002), T.call("c8b080"), "zZ"); s.rod(m, V.call(.11, .02, -.066), V.call(.11, .02, -.076), .034, .034, 12, T.call("e8d8a0")); s.rod("chrome", V.call(.11, -.05, -.066), V.call(.11, -.05, -.08), .013, .013, 8, T.call("c8b070"))
		"stereo":
			s.box(m, V.call(0, 0, 0), Vector3(.44, .16, .32), T.call("b0b2b0"))
			s.box(m, V.call(-.06, .03, -.161), Vector3(.26, .05, .002), T.call("20302a"), "zZ")
			for q in 4: s.rod("chrome", V.call(-.15 + q * .09, -.04, -.16), V.call(-.15 + q * .09, -.04, -.18), .016, .016, 10, T.call("8a8e92"))
			s.rod(m, V.call(0, .08, 0), V.call(0, .09, 0), .14, .14, 18, T.call("1a1a1c"))
		"television":
			s.box(m, V.call(0, 0, 0), Vector3(.52, .40, .36), T.call("4a2e1a"))
			s.box(m, V.call(-.05, .01, -.182), Vector3(.36, .30, .004), T.call("1a2226"), "zZ")
			s.box(m, V.call(.19, .01, -.182), Vector3(.09, .32, .004), T.call("8a8478"), "zZ")
			for q in 2: s.rod("chrome", V.call(.19, .08 - q * .08, -.182), V.call(.19, .08 - q * .08, -.20), .022, .022, 10, T.call("c0c0b8"))
			s.tube("chrome", [Vector3(-.16, .40, 0), Vector3(0, .21, 0), Vector3(.18, .42, 0)], .004, T.call("c0c0c0"))
		"video recorder": s.box(m, V.call(0, 0, 0), Vector3(.43, .13, .34), T.call("b4b6b4")); s.box(m, V.call(-.08, .02, -.171), Vector3(.20, .04, .002), T.call("1c1c1e"), "zZ"); s.box(m, V.call(.11, .02, -.171), Vector3(.10, .03, .002), T.call("30c0a0", .7), "zZ"); for q in 5: s.box(m, V.call(-.15 + q * .05, -.035, -.172), Vector3(.04, .018, .008), T.call("3a3c3e"))
		"typewriter": s.box(m, V.call(0, -.02, 0), Vector3(.36, .11, .34), T.call("4a6a68")); s.box(m, V.call(0, .05, .08), Vector3(.32, .06, .12), T.call("3e5a58")); s.rod(m, V.call(-.20, .09, .08), V.call(.20, .09, .08), .022, .022, 10, T.call("1a1a1a")); for r_ in 3: for q in 9: s.rod(m, V.call(-.13 + q * .032 + r_ * .008, .035 - r_ * .004, -.06 - r_ * .035), V.call(-.13 + q * .032 + r_ * .008, .045 - r_ * .004, -.06 - r_ * .035), .010, .010, 6, T.call("e8e2d0"))
		"drill": s.rod(m, V.call(0, .05, .08), V.call(0, .05, -.08), .034, .030, 10, T.call("3a6a4a")); s.rod("chrome", V.call(0, .05, -.08), V.call(0, .05, -.13), .018, .013, 8, T.call("8a8e92")); s.rod("chrome", V.call(0, .05, -.13), V.call(0, .05, -.21), .004, .003, 5, T.call("a8acb0")); s.box(m, V.call(0, -.02, .05), Vector3(.034, .11, .045), T.call("2c5038")); s.box(m, V.call(0, .005, .02), Vector3(.012, .03, .012), T.call("1a1a1a"))
		"bag": s.box("fabric", V.call(0, -.02, 0), Vector3(.28, .28, .16), T.call("a8845a")); s.box("fabric", V.call(.02, .13, .01), Vector3(.22, .06, .10), T.call("5a6a80")); for e: float in [-1.0, 1.0]: s.tube(m, [Vector3(-.06, .11, e * .07), Vector3(-.04, .20, e * .02), Vector3(.04, .20, e * .02), Vector3(.06, .11, e * .07)], .004, T.call("8a6a44"))
		"knife": s.rod(m, V.call(0, 0, .06), V.call(0, 0, -.06), .012, .013, 7, T.call("3a2416")); s.box("chrome", V.call(0, 0, -.14), Vector3(.024, .004, .16), T.call("c8ccd0"))
		"hammer": s.rod(m, V.call(0, 0, .10), V.call(0, 0, -.20), .014, .012, 7, T.call("8a6038")); s.rod("chrome", V.call(-.055, 0, -.21), V.call(.055, 0, -.21), .016, .014, 8, T.call("6a6e72"))
		"pistol": s.box(m, V.call(.03, 0, .03), Vector3(.10, .026, .04), T.call("3a2a20")); s.box(m, V.call(-.02, 0, -.04), Vector3(.034, .026, .18), T.call("26282c"))
		_: s.box(m, V.call(0, 0, 0), Vector3(.09, .05, .12), T.call("8a7a60"))
	return s.mesh()
