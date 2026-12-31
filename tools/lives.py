"""Read what tests/lives.gd printed: how each kind of life ended."""
import re, sys, collections
rows = [re.match(r"LIFE (\w+) seed (\d+) (\w+) day (\d+) kills (\d+) found (\d+) linked (-?\d+) arrests (\d+) asked (\d+) stage (\d) fear ([\d.]+)", l) for l in open(sys.argv[1])]
by = collections.defaultdict(list)
for m in rows:
	if m: by[m[1]].append((m[3], *[int(m[i]) for i in range(4, 11)], float(m[11])))
mid = lambda v: sorted(v)[len(v) // 2] if v else -1
for k, v in by.items():
	c = [r for r in v if r[0] == "caught"]
	print(f"{k:9} {len(v):3} lives  caught {100 * len(c) / len(v):3.0f}%  median day {mid([r[1] for r in c]):4}  kills {sum(r[2] for r in v) / len(v):5.1f}  linked {100 * sum(r[4] >= 0 for r in v) / len(v):3.0f}%  wrong arrests {sum(r[5] for r in v) / len(v):.1f}  fear at the end {sum(r[8] for r in v) / len(v):.2f}")
for l in open(sys.argv[1]):
	if "WRONG" in l or "ERROR" in l: print("  !", l.strip()[:300])
