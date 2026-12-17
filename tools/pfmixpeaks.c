// WARNING: when this exits, the driver restarts its audio engine and players fall silent (see NOTE.md). Not while music plays.
// pfmixpeaks: READ-ONLY, 3 s. As pfpeaks, for the table written by the panel at 44.1 and 48 kHz: mixer inputs at entries 52-69, main mix at 70 and 71.
// Stops at once on a read error or if the card was locked and loses the lock. There is no write call in this file.
#include <CoreAudio/CoreAudio.h>
#include <IOKit/IOKitLib.h>
#include <IOKit/IOCFPlugIn.h>
#include <IOKit/firewire/IOFireWireLib.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>
enum { STATUS = 0xe0000028 + 22*4, PEAKS = 0xe02004e8, N = 72 };
static IOFireWireLibDeviceRef dev; static io_object_t svc;
static FWAddress at(uint32_t lo){FWAddress a; memset(&a,0,sizeof a); a.addressHi=0xffff; a.addressLo=lo; return a;}
static IOReturn grab(void){IOReturn r; for(int i=0;i<100&&(r=(*dev)->Open(dev))==kIOReturnExclusiveAccess;i++)usleep(5000); return r;} // open only during each access: holding it stops the mixer app
static IOReturn status(uint32_t*v){FWAddress a=at(STATUS); UInt32 q=0; IOReturn r=grab(); if(r)return r; r=(*dev)->ReadQuadlet(dev,svc,&a,&q,kFWDontFailOnReset,0); (*dev)->Close(dev); *v=OSSwapBigToHostInt32(q); return r;}
static void audio(void){ AudioObjectID d[128]; UInt32 n=sizeof d; AudioObjectPropertyAddress a={kAudioHardwarePropertyDevices,kAudioObjectPropertyScopeGlobal,0};
  if(AudioObjectGetPropertyData(kAudioObjectSystemObject,&a,0,0,&n,d))return;
  for(UInt32 i=0;i<n/4;i++){CFStringRef s=0; UInt32 k=sizeof s; a.mSelector=kAudioObjectPropertyName; if(AudioObjectGetPropertyData(d[i],&a,0,0,&k,&s)||!s)continue; Boolean y=CFStringHasPrefix(s,CFSTR("ProFire 2626")); CFRelease(s); if(!y)continue;
    UInt32 run=0; Float64 sr=0; k=4; a.mSelector=kAudioDevicePropertyDeviceIsRunningSomewhere; AudioObjectGetPropertyData(d[i],&a,0,0,&k,&run); k=8; a.mSelector=kAudioDevicePropertyNominalSampleRate; AudioObjectGetPropertyData(d[i],&a,0,0,&k,&sr); printf("audio running=%u rate=%.0f\n",run,sr);} }
int main(void){ setvbuf(stdout,0,_IOLBF,0); audio();
  io_iterator_t it; if(IOServiceGetMatchingServices(kIOMasterPortDefault,IOServiceMatching("IOFireWireDevice"),&it))return 1; io_object_t s;
  while((s=IOIteratorNext(it))){CFStringRef n=IORegistryEntryCreateCFProperty(s,CFSTR("FireWire Product Name"),0,0); if(n&&CFStringHasPrefix(n,CFSTR("ProFire 2626"))){svc=s;break;} IOObjectRelease(s);}
  if(!svc){puts("ProFire 2626 not on the bus");return 2;}
  IOCFPlugInInterface**pi; SInt32 sc; if(IOCreatePlugInInterfaceForService(svc,kIOFireWireLibTypeID,kIOCFPlugInInterfaceID,&pi,&sc))return 3;
  (*pi)->QueryInterface(pi,CFUUIDGetUUIDBytes(kIOFireWireDeviceInterfaceID),(void**)&dev); if(!dev)return 4; IOReturn r;
  uint32_t first=0,v=0,max[N]={0}; int polls=0,rc=0; r=status(&first); printf("lock before: %08x rc=0x%x\n",first,r); int was=(first&0xc0)==0xc0; if(r)rc=6;
  for(int i=0;i<15&&!rc;i++){ uint32_t b[N]; UInt32 n=sizeof b; FWAddress a=at(PEAKS); r=grab(); if(!r){r=(*dev)->Read(dev,svc,&a,b,&n,kFWDontFailOnReset,0); (*dev)->Close(dev);} if(r||n!=sizeof b){printf("peak read rc=0x%x n=%u\n",r,(unsigned)n);rc=7;break;}
    polls++; for(int k=0;k<N;k++){b[k]=OSSwapBigToHostInt32(b[k]); if(b[k]>>16>max[k]>>16)max[k]=b[k];}
    if(i%5==4){ r=status(&v); printf("%4.1f s lock %08x  mix1-8",(i+1)*.2,v); for(int k=52;k<60;k++)printf(" %03x",b[k]>>16); printf("  mix17 mix18 mainL mainR"); for(int k=68;k<72;k++)printf(" %03x",b[k]>>16); puts(""); if(r||(was&&(v&0xc0)!=0xc0)){puts("STOP: lock lost or read error");rc=8;} }
    usleep(200000); }
  status(&v); printf("lock after:  %08x, %d peak reads\nmax words:",v,polls); for(int k=0;k<N;k++)printf("%s%08x",k%8?" ":"\n  ",max[k]); puts(""); audio(); return rc; }
