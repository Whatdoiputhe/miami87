class_name StrokeFont
## Single-line lettering for neon tubes and painted signs. Points are xy digits on a 4 x 6 grid.

const G := {"A": "0004264440|0242", "B": "00063645443303|334241313000", "C": "4536160501103041", "D": "00062644422000", "E": "46060040|0333", "F": "460600|0333", "G": "45361605011030414323", "H": "0006|4046|0343", "I": "2026", "J": "4641301001", "K": "0006|460340", "L": "060040", "M": "0006234640", "N": "00064046", "O": "100105163645413010", "P": "00063645443303", "Q": "100105163645413010|2240", "R": "00063645443303|2340", "S": "4536160504334241301001", "T": "0646|2620", "U": "060110304146", "V": "062046", "W": "0610233046", "X": "0046|0640", "Y": "062346|2320", "Z": "06460040", "0": "100105163645413010", "1": "152620|1030", "2": "05163645440040", "3": "05163645443313|334241301001", "4": "30360242", "5": "4606033342413010", "6": "36160501103041423303", "7": "064610", "8": "13040516364544331302011030414233", "9": "10304145361605041343", "'": "2625", "&": "40051635250201103042", "-": "1333", ".": "2021", "$": "4536160504334241301001|2720", "!": "2622|2120", ":": "2425|2122"}

static func strokes(ch: String) -> Array:
	var out := []
	if not G.has(ch): return out
	for s: String in G[ch].split("|"):
		var line := []
		for i in range(0, s.length() - 1, 2): line.append(Vector2(int(s[i]), int(s[i + 1])))
		out.append(line)
	return out

static func width(text: String, size: float) -> float:
	var w := 0.0
	for ch in text.to_upper(): w += (3.2 if ch in " '.!:I1" else 5.6) * size / 6.0
	return w - 1.6 * size / 6.0

## Draws text centred on at, readable from +Z.
static func draw(s: Shape, mat: String, text: String, at: Vector3, size: float, r: float, col: Color, vertical := false) -> void:
	var k := size / 6.0
	var up := text.to_upper()
	if vertical:
		for i in up.length():
			for l: Array in strokes(up[i]): s.tube(mat, l.map(func(p: Vector2) -> Vector3: return at + Vector3((p.x - 2.0) * k, (up.length() * .5 - i - 1) * size * 1.32 + p.y * k, 0)), r, col)
		return
	var x := -width(text, size) * .5
	for ch in up:
		var narrow: bool = ch in " '.!:I1"
		for l: Array in strokes(ch): s.tube(mat, l.map(func(p: Vector2) -> Vector3: return at + Vector3(x + (p.x - (1.2 if narrow else 0.0)) * k, (p.y - 3.0) * k, 0)), r, col)
		x += (3.2 if narrow else 5.6) * k
