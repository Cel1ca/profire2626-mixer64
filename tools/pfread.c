// WARNING: when this exits, the driver restarts its audio engine and players fall silent (see NOTE.md). Not while music plays.
// pfread: READ-ONLY dump of the ProFire 2626's DICE registers (never writes to the device)
#include <CoreFoundation/CoreFoundation.h>
#include <IOKit/IOKitLib.h>
#include <IOKit/IOCFPlugIn.h>
#include <IOKit/firewire/IOFireWireLib.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
static IOFireWireLibDeviceRef dev; static io_object_t svc;
static IOReturn rd(uint32_t lo, void *buf, uint32_t len){
  for(uint32_t o=0;o<len;){
    UInt32 n=len-o>512?512:len-o; FWAddress a; memset(&a,0,sizeof a); a.addressHi=0xffff; a.addressLo=lo+o;
    IOReturn r=(*dev)->Read(dev,svc,&a,(char*)buf+o,&n,kFWDontFailOnReset,0);
    if(r) return r; if(!n) return kIOReturnUnderrun; o+=n; }
  return 0; }
static void dump(const char*name,uint32_t lo,uint32_t quads,uint32_t cols){
  uint32_t *b=calloc(quads,4); IOReturn r=rd(lo,b,quads*4);
  printf("[%s] 0x%08x quads=%u rc=0x%x\n",name,lo,quads,r);
  if(!r) for(uint32_t i=0;i<quads;i++) printf("%s%08x%s",i%cols?"":"  ",OSSwapBigToHostInt32(b[i]),(i%cols==cols-1||i==quads-1)?"\n":" ");
  free(b); }
int main(void){
  setvbuf(stdout,0,_IOLBF,0);
  io_iterator_t it; IOServiceGetMatchingServices(kIOMasterPortDefault,IOServiceMatching("IOFireWireDevice"),&it);
  io_object_t s; while((s=IOIteratorNext(it))){ CFStringRef n=IORegistryEntryCreateCFProperty(s,CFSTR("FireWire Product Name"),0,0);
    if(n&&CFStringHasPrefix(n,CFSTR("ProFire 2626"))){svc=s;break;} IOObjectRelease(s);}
  if(!svc){puts("ProFire 2626 not on the bus");return 2;}
  IOCFPlugInInterface **pi; SInt32 sc; IOReturn r=IOCreatePlugInInterfaceForService(svc,kIOFireWireLibTypeID,kIOCFPlugInInterfaceID,&pi,&sc);
  if(r){printf("plugin rc=0x%x\n",r);return 3;}
  (*pi)->QueryInterface(pi,CFUUIDGetUUIDBytes(kIOFireWireDeviceInterfaceID),(void**)&dev);
  if(!dev){puts("no device interface");return 4;}
  r=(*dev)->Open(dev); printf("open rc=0x%x\n",r); int opened=!r;
  uint32_t g[10],e[18];
  if((r=rd(0xe0000000,g,sizeof g))){printf("read driver space rc=0x%x\n",r);goto out;}
  dump("driver offsets",0xe0000000,10,2);
  dump("global",0xe0000000+4*OSSwapBigToHostInt32(g[0]),OSSwapBigToHostInt32(g[1])&0x3ff,8);
  dump("tx",0xe0000000+4*OSSwapBigToHostInt32(g[2]),8,8);
  dump("rx",0xe0000000+4*OSSwapBigToHostInt32(g[4]),8,8);
  if((r=rd(0xe0200000,e,sizeof e))){printf("read control space rc=0x%x\n",r);goto out;}
  static const char*nm[]={"capability","command","mixer","peak","new routing","new stream cfg","current cfg","standalone","application"};
  for(int i=0;i<9;i++){ uint32_t o=OSSwapBigToHostInt32(e[2*i]),z=OSSwapBigToHostInt32(e[2*i+1]); printf("section %-15s offset=%u quads=%u\n",nm[i],o,z);
    if(o>0x40000||z>0x1000) {puts("  implausible, skipped");continue;}
    dump(nm[i],0xe0200000+4*o+(i==2?4:0),i==2?288:(i==6?z:z>256?256:z),i==2?18:8);}
out: if(opened)(*dev)->Close(dev); return r!=0; }
