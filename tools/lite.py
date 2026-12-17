# condensed view of annotated i386 Objective-C: one line per call, with stack args; usage: lite.py file 'method prefix' ...
import re,sys
src=open(sys.argv[1]).read().split('\n'); want=sys.argv[2:]
def val(x,reg): 
    x=x.strip(); return reg.get(x,x)
on=False
for l in src:
    if re.match(r'^([-+]\[|_[A-Za-z]|__Z)',l):
        on=any(l.startswith(w) for w in want); reg={}; st={}
        if on: print('\n'+l)
        continue
    if not on or '\t' not in l: continue
    core,_,c=l.partition('   ; '); p=core.split('\t'); a=p[0][-5:]; op=p[1]; ar=p[2] if len(p)>2 else ''
    c=c.strip(); m=re.match(r'^(.*?),\s*((?:-?0x[0-9a-f]+)?\([^)]*\)|%\w+|0x[0-9a-f]+)$',ar)
    tag=None
    for rx in (r'SEL\(([^)]*)\)',r'(CLS\([^)]*\))',r'(@".*?")(?: |$)',r'f32=([-\d.e+]+)'):
        g=re.search(rx,c)
        if g: tag=g.group(1); break
    if 'f64=' in c and op.endswith('sd'): tag=re.search(r'f64=([-\d.e+]+)',c).group(1)
    if op.startswith('call'):
        n=re.sub(r'^(Objc message: |symbol stub for: )','',c) or ar
        ks=sorted((k for k in st),key=lambda k:k); args=[st[k] for k in ks]
        if 'msgSend' in n: print(a,'  [%s %s] %s'%(args[0] if args else '?',args[1] if len(args)>1 else '?',' , '.join(args[2:]))+('  (stret)' if 'stret' in n else ''))
        else: print(a,'  %s(%s)'%(n,' , '.join(args)))
        st={}; reg={k:v for k,v in reg.items() if k in('%ebx','%esi','%edi')}; reg['%eax']='RET@'+a; continue
    if m and (op.startswith('mov') or op.startswith('lea') or op.startswith('cvt') or op.startswith('fst')):
        s,d=m.groups(); v=tag if tag is not None else val(s,reg)
        if op=='leal': v='&'+s
        q=re.match(r'^(0x[0-9a-f]+)?\(%esp\)$',d)
        if q:
            if v.startswith('$0x'):
                h=int(v[1:],16)
                import struct
                f=struct.unpack('<f',struct.pack('<I',h&0xffffffff))[0]
                v=str(h) if h<65536 else ('%g'%f if 1e-4<abs(f)<1e6 else hex(h))
            st[int(q.group(1) or '0',16)]=v
        elif d.startswith('%'): reg[d]=v
        else: print(a,'     %s = %s'%(d,v))
        continue
    if op[0]=='j' or op.startswith('cmp') or op.startswith('test') or op.startswith('ucom') or op.startswith('ret'): print(a,'     %s %s%s'%(op,ar,'   ;'+c if c else '')); continue
    if re.match(r'^(add|sub|mul|div|imul|shl|sar|shr|f(add|sub|mul|div)|and|or|xor|neg|inc|dec|set|cmov|sqrt)',op) and '%esp' not in ar:
        print(a,'     %s %s%s'%(op,ar,'   ;'+(tag or c) if c else ''))
        if m and op.startswith('xor') and m.group(1)==m.group(2): reg[m.group(2)]='0'
