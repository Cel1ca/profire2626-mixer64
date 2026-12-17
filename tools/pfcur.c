// WARNING: when this exits, the driver restarts its audio engine and players fall silent (see NOTE.md). Not while music plays.
// pfcur: READ-ONLY dump of the active router/stream configs; of the ProFire 2626's DICE registers (never writes to the device)
#include <CoreFoundation/CoreFoundation.h>
#include <IOKit/IOKitLib.h>
#include <IOKit/IOCFPlugIn.h>
#include <IOKit/firewire/IOFireWireLib.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
static IOFireWireLibDeviceRef dev; static io_object_t svc;
static IOReturn rd(uint32_t lo, void *buf, uint32_t len){
  for(uint32_t o=0;o<len;){
    UInt32 n=len-o>512?512:len-o; FWAddress a; memset(&a,0,sizeof a); a.addressHi=0xffff; a.addressLo=lo+o;
    IOReturn r=0; for(int i=0;i<100&&(r=(*dev)->Open(dev))==kIOReturnExclusiveAccess;i++)usleep(5000); if(r)return r; // open only during each access
    r=(*dev)->Read(dev,svc,&a,(char*)buf+o,&n,kFWDontFailOnReset,0); (*dev)->Close(dev);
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
  
  uint32_t g[10],e[18];
  if((r=rd(0xe0000000,g,sizeof g))){printf("read driver space rc=0x%x\n",r);goto out;}
  if((r=rd(0xe0200000,e,sizeof e)))goto out;
  { uint32_t base=0xe0200000+4*OSSwapBigToHostInt32(e[12]); static const char*nm[]={"low","mid","high"};
    for(int m=0;m<3;m++){ uint32_t n=0; if((r=rd(base+0x2000*m,&n,4)))goto out; n=OSSwapBigToHostInt32(n); printf("== %s router entries=%u\n",nm[m],n); if(n>256)n=256;
      dump("router",base+0x2000*m+4,n,8); uint32_t c[2]; if((r=rd(base+0x2000*m+0x1000,c,8)))goto out; uint32_t t=OSSwapBigToHostInt32(c[0]),x=OSSwapBigToHostInt32(c[1]);
      printf("stream cfg tx=%u rx=%u\n",t,x); if(t+x>8)continue; for(uint32_t k=0;k<t+x;k++){uint32_t q[67]; if((r=rd(base+0x2000*m+0x1008+k*268,q,268)))goto out; char nmz[257]; for(int z=0;z<64;z++){uint32_t w=OSSwapBigToHostInt32(q[2+z]);memcpy(nmz+4*z,&w,4);} nmz[256]=0;
        printf("  %s%u audio=%u midi=%u ac3=%08x names=%s\n",k<t?"tx":"rx",k<t?k:k-t,OSSwapBigToHostInt32(q[0]),OSSwapBigToHostInt32(q[1]),OSSwapBigToHostInt32(q[66]),nmz);} } }
out: return r!=0; }
