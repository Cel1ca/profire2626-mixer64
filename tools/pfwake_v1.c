// pfwake: if the ProFire 2626 is not locked to the Mac's audio streams, restart them.
//   pfwake status   read lock status only
//   pfwake hog      restart the streams without a rate change (exclusive access taken, then released)
// Reads one DICE register (GLOBAL_EXTENDED_STATUS). Never writes to the card's registers.
#include <CoreAudio/CoreAudio.h>
#include <CoreFoundation/CoreFoundation.h>
#include <IOKit/IOKitLib.h>
#include <IOKit/IOCFPlugIn.h>
#include <IOKit/firewire/IOFireWireLib.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>
#define SYS kAudioObjectSystemObject
static AudioObjectPropertyAddress A(UInt32 s){AudioObjectPropertyAddress a={s,kAudioObjectPropertyScopeGlobal,0};return a;}
static OSStatus get(AudioObjectID o,UInt32 s,void*p,UInt32 n){AudioObjectPropertyAddress a=A(s);return AudioObjectGetPropertyData(o,&a,0,0,&n,p);}
static OSStatus set(AudioObjectID o,UInt32 s,const void*p,UInt32 n){AudioObjectPropertyAddress a=A(s);return AudioObjectSetPropertyData(o,&a,0,0,n,p);}
static AudioObjectID find(void){
  AudioObjectID d[128]; UInt32 n=sizeof d; AudioObjectPropertyAddress a=A(kAudioHardwarePropertyDevices);
  if(AudioObjectGetPropertyData(SYS,&a,0,0,&n,d))return 0;
  for(UInt32 i=0;i<n/4;i++){CFStringRef s=0; if(!get(d[i],kAudioObjectPropertyName,&s,sizeof s)&&s){Boolean y=CFStringHasPrefix(s,CFSTR("ProFire 2626"));CFRelease(s);if(y)return d[i];}}
  return 0;}
static int ext(uint32_t*v){ // 0 = ok
  io_iterator_t it; if(IOServiceGetMatchingServices(kIOMasterPortDefault,IOServiceMatching("IOFireWireDevice"),&it))return 1;
  io_object_t s,f=0; while((s=IOIteratorNext(it))){CFStringRef n=IORegistryEntryCreateCFProperty(s,CFSTR("FireWire Product Name"),0,0);
    if(n&&CFStringHasPrefix(n,CFSTR("ProFire 2626")))f=s; else IOObjectRelease(s); if(n)CFRelease(n); if(f)break;} IOObjectRelease(it);
  if(!f)return 2; IOCFPlugInInterface**pi=0;SInt32 sc; if(IOCreatePlugInInterfaceForService(f,kIOFireWireLibTypeID,kIOCFPlugInInterfaceID,&pi,&sc))return 3;
  IOFireWireLibDeviceRef d=0; (*pi)->QueryInterface(pi,CFUUIDGetUUIDBytes(kIOFireWireDeviceInterfaceID),(void**)&d); int rc=4;
  if(d){ if(!(*d)->Open(d)){ FWAddress a; memset(&a,0,sizeof a); a.addressHi=0xffff; a.addressLo=0xe0000028+22*4; UInt32 q;
      if(!(*d)->ReadQuadlet(d,f,&a,&q,kFWDontFailOnReset,0)){*v=OSSwapBigToHostInt32(q);rc=0;} (*d)->Close(d);} (*d)->Release(d);}
  IODestroyPlugInInterface(pi); IOObjectRelease(f); return rc;}
static void show(AudioObjectID d,const char*w){uint32_t v=0;int r=ext(&v);UInt32 run=9;Float64 sr=0;pid_t h=-2;get(d,kAudioDevicePropertyDeviceIsRunningSomewhere,&run,4);get(d,kAudioDevicePropertyNominalSampleRate,&sr,8);get(d,kAudioDevicePropertyHogMode,&h,4);
  printf("%-12s ext=%08x(rc %d) locked=%s running=%u rate=%.0f hog=%d\n",w,v,r,(v&0xc0)==0xc0?"yes":"NO",run,sr,h);}
int main(int c,char**v){
  setvbuf(stdout,0,_IOLBF,0); AudioObjectID d=find(); if(!d){puts("ProFire not found");return 2;}
  show(d,"now"); if(c<2||strcmp(v[1],"hog"))return 0;
  static const UInt32 def[3]={kAudioHardwarePropertyDefaultOutputDevice,kAudioHardwarePropertyDefaultSystemOutputDevice,kAudioHardwarePropertyDefaultInputDevice}; AudioObjectID o[3]={0};
  for(int i=0;i<3;i++)get(SYS,def[i],&o[i],4);
  pid_t p=getpid(); OSStatus r=set(d,kAudioDevicePropertyHogMode,&p,4); printf("take hog rc=%d\n",(int)r);
  usleep(1500000); show(d,"exclusive");
  p=-1; r=set(d,kAudioDevicePropertyHogMode,&p,4); printf("release rc=%d\n",(int)r); usleep(700000);
  for(int i=0;i<3;i++){AudioObjectID n=0;get(SYS,def[i],&n,4);if(n!=o[i]&&o[i]){r=set(SYS,def[i],&o[i],4);printf("default %d had moved to %u, restored rc=%d\n",i,n,(int)r);}}
  usleep(1500000); show(d,"released"); return 0;}
