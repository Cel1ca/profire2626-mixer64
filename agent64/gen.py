import re,struct,sys
t=open(sys.argv[1]).read(); out=['// generated from current-config-good.txt: 3 x DICENewStreamConfigSpace (0x438 bytes, big-endian, names swapped per quadlet)']
for m in('low','mid','high'):
    sec=t.split('== %s router'%m)[1].split('\n== ')[0]
    ntx,nrx=map(int,re.search(r'stream cfg tx=(\d+) rx=(\d+)',sec).groups())
    ent=re.findall(r'^  (tx|rx)(\d) audio=(\d+) midi=(\d+) ac3=(\w+) names=(.*)$',sec,re.M)
    assert (ntx,nrx)==(2,2) and [e[0]+e[1] for e in ent]==['tx0','tx1','rx0','rx1']
    b=struct.pack('>II',ntx,nrx)
    for _,_,a,mi,ac,n in ent:
        n=n.encode(); assert len(n)<256; n=n.ljust(256,b'\0')
        b+=struct.pack('>II',int(a),int(mi))+b''.join(n[i:i+4][::-1] for i in range(0,256,4))+struct.pack('>I',int(ac,16))
    assert len(b)==0x438
    out.append('static const unsigned char cfg_%s[0x438]={%s};'%(m,','.join(map(str,b))))
open(sys.argv[2],'w').write('\n'.join(out)+'\n')
