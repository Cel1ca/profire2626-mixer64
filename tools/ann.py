# annotate i386 disassembly: resolve cfstrings / selectors / class refs / floats used as immediates
import sys,re,struct
binp,asm,out=sys.argv[1:4]
b=open(binp,'rb').read()
ncmds=struct.unpack_from('<I',b,16)[0]; o=28; segs=[]; secs=[]
for _ in range(ncmds):
    c,sz=struct.unpack_from('<II',b,o)
    if c==1:
        va,vs,fo,fs=struct.unpack_from('<4I',b,o+24); n=struct.unpack_from('<I',b,o+48)[0]; segs.append((va,vs,fo,fs))
        for i in range(n):
            q=o+56+i*68
            secs.append((b[q:q+16].rstrip(b'\0').decode(),)+struct.unpack_from('<3I',b,q+32))
    o+=sz
def off(a):
    for va,vs,fo,fs in segs:
        if va<=a<va+fs: return a-va+fo
def sec(a):
    for s,va,sz,fo in secs:
        if va<=a<va+sz: return s
def cstr(a):
    p=off(a)
    if p is None: return None
    e=b.index(b'\0',p); t=b[p:e]
    try: t=t.decode()
    except: return None
    return t if t.isprintable() else None
def u32(a):
    p=off(a); return struct.unpack_from('<I',b,p)[0] if p is not None else None
def desc(a):
    s=sec(a)
    if not s or s in('__text','__pagezero'): return None
    if s=='__cfstring':
        base=[x for x in secs if x[0]==s][0][1]; a=base+(a-base)//16*16
        return '@"%s"'%cstr(u32(a+8))
    if s=='__message_refs': return 'SEL(%s)'%cstr(u32(a))
    if s=='__cls_refs': return 'CLS(%s)'%cstr(u32(a))
    if s in('__cstring','__objc_methname'): return repr(cstr(a))
    if s in('__literal4',): return 'f32=%r'%struct.unpack_from('<f',b,off(a))[0]
    if s in('__literal8',): return 'f64=%r'%struct.unpack_from('<d',b,off(a))[0]
    if s in('__const','__literal16'):
        p=off(a); return '%s u32=%s f64=%r f32=%r'%(s,' '.join('%x'%x for x in struct.unpack_from('<4I',b,p)),struct.unpack_from('<d',b,p)[0],struct.unpack_from('<f',b,p)[0])
    if s=='__instance_vars': return 'IVAR'
    return s
with open(out,'w') as f:
    for l in open(asm,errors='replace'):
        l=l.rstrip('\n'); core=l.split('##')[0].rstrip()
        n=[]
        for h in re.findall(r'(?<![\w-])\$?0x([0-9a-f]{4,8})\b',core.split('\t',1)[-1]):
            if re.search(r'\t(call|j)',core): continue
            d=desc(int(h,16))
            if d and d not in n: n.append(d)
        keep=l.split('##',1)[1].strip() if '##' in l and not l.split('##',1)[1].strip().startswith('imm =') else ''
        f.write(core+('   ; '+' '.join(n+([keep] if keep else [])) if n or keep else '')+'\n')
