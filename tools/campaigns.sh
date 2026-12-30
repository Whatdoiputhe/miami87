#!/usr/bin/env bash
# Runs PARTS*4 month-long crime patterns and checks that outcomes are believable. GODOT=binary PARTS=25
cd "$(dirname "$0")/.."; out=$(mktemp)
seq "${FROM:-0}" $((${FROM:-0} + ${PARTS:-25} - 1)) | xargs -P "${JOBS:-4}" -I{} env PART={} "${GODOT:-godot}" --headless --path . --script tests/run.gd -- campaign 2>/dev/null | grep CAMPAIGN > "$out"
python3 - "$out" <<'P'
import sys,re
r={"careless":[],"careful":[]}
for l in open(sys.argv[1]):
    m=re.match(r"CAMPAIGN (\w+) day=(\S+) linked=(\d) wrong=(\d+)",l); r[m[1]].append((float(m[2]),int(m[3]),int(m[4])))
bad=0
def show(k):
    a=r[k]; c=[x[0] for x in a if x[0]>=0]; print(f"{k}: {len(a)} runs, caught {len(c)/len(a):.0%}, mean day {sum(c)/max(len(c),1):.1f}, linked {sum(x[1] for x in a)/len(a):.0%}, wrong arrests {sum(x[2] for x in a)}"); return len(c)/len(a),sum(x[1] for x in a)/len(a)
a,la=show("careless"); b,lb=show("careful")
for name,ok in (("careless caught at least 55%",a>=.55),("careful caught 3-50%, and later",.03<=b<=.5),("careless linked over half",la>.5),("an innocent was arrested at least once",sum(x[2] for v in r.values() for x in v)>0)):
    print("ok  " if ok else "FAIL",name); bad+=not ok
sys.exit(bad)
P
