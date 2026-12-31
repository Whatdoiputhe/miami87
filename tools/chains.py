# elif/else after a one-line body that ends in another if: the elif belongs to the inner one
import re,glob,sys
bad=0
for f in glob.glob('src/**/*.gd',recursive=True)+glob.glob('tests/*.gd'):
    L=open(f).read().split('\n')
    for i in range(len(L)-1):
        a=L[i]; j=i+1
        while j<len(L)-1 and (not L[j].strip() or L[j].strip().startswith('#')): j+=1
        b=L[j]
        if not re.match(r'\s*(elif|else)\b',b): continue
        if re.match(r'\s*',a).group()!=re.match(r'\s*',b).group(): continue
        m=re.match(r'\s*(if|elif|for|while)\b',a)
        if not m: continue
        s=re.sub(r'"(\\.|[^"\\])*"','""',a); s=re.sub(r'#.*','',s)
        # depth-0 statements after the first body colon
        d=0; st=False; parts=[]; cur=''
        for ch in s.strip():
            if ch in '([{': d+=1
            if ch in ')]}': d-=1
            if d==0 and ch==':' and not st: st=True; cur=''; continue
            if d==0 and ch==';' : parts.append(cur); cur=''; continue
            cur+=ch
        parts.append(cur)
        body=[p.strip() for p in parts]
        if any(re.match(r'if\b',p) for p in body): print(f'{f}:{i+1}: {a.strip()[:150]}'); bad+=1
# while x: if y: a; step  -- the step only happens when y does
for f in glob.glob('src/**/*.gd',recursive=True)+glob.glob('tests/*.gd'):
    for i,a in enumerate(open(f).read().split('\n')):
        s=re.sub(r'"(\\.|[^"\\])*"','""',a)
        if re.search(r'\bwhile [^:;]*: if [^;]*;',s): print(f'{f}:{i+1}: {a.strip()[:150]}'); bad+=1
print('tangled chains:', bad); sys.exit(bad > 0)
