// pfwake: if the ProFire 2626 is not locked to the Mac's audio streams, restart them.
//   pfwake status   read lock status only
//   pfwake auto     at login: select the card, check the lock, repair only if needed
//   pfwake test48   exercise the 48 kHz step once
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
#include <time.h>
#include <math.h>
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

static const UInt32 DEF[3]={kAudioHardwarePropertyDefaultOutputDevice,kAudioHardwarePropertyDefaultSystemOutputDevice,kAudioHardwarePropertyDefaultInputDevice};
static void say(const char*m){char t[32];time_t n=time(0);strftime(t,sizeof t,"%F %T",localtime(&n));printf("%s  %s\n",t,m);}
static OSStatus silence(AudioObjectID d,const AudioTimeStamp*n,const AudioBufferList*i,const AudioTimeStamp*it,AudioBufferList*o,const AudioTimeStamp*ot,void*u){
  for(UInt32 k=0;o&&k<o->mNumberBuffers;k++)memset(o->mBuffers[k].mData,0,o->mBuffers[k].mDataByteSize); return 0;}
static AudioDeviceIOProcID io; 
static void start(AudioObjectID d){ if(!io&&AudioDeviceCreateIOProcID(d,silence,0,&io))io=0; OSStatus r=io?AudioDeviceStart(d,io):-1; if(r)printf("  start rc=%d\n",(int)r);}
static void stop(AudioObjectID d){ if(io){AudioDeviceStop(d,io);AudioDeviceDestroyIOProcID(d,io);io=0;} }
static int locked(void){ // needs the streams running; up to 3 s to lock. 1 yes, 0 no, -1 unreadable
  uint32_t v=0;int r=1; for(int i=0;i<6;i++){usleep(500000); r=ext(&v); if(!r&&(v&0xc0)==0xc0){printf("  ext=%08x\n",v);return 1;}}
  printf("  ext=%08x rc=%d\n",v,r); return r?-1:0;}
static Float64 rate(AudioObjectID d){Float64 r=0;get(d,kAudioDevicePropertyNominalSampleRate,&r,8);return r;}
static int torate(AudioObjectID d,Float64 want){ for(int t=0;t<3;t++){ if(set(d,kAudioDevicePropertyNominalSampleRate,&want,8))puts("  set rate failed");
    for(int i=0;i<30;i++){usleep(100000); if(fabs(rate(d)-want)<1)break;} usleep(2000000); if(fabs(rate(d)-want)<1)return 1;} return 0;}
static int bounce(AudioObjectID d,Float64 via){ Float64 home=rate(d); if(home!=44100&&home!=48000)home=44100; if(via==home)via=44100;
  printf("  %.0f -> %.0f -> %.0f\n",home,via,home); torate(d,via); int ok=torate(d,home); usleep(1500000); printf("  final rate %.0f\n",rate(d)); return ok;}
static void hog(AudioObjectID d){ AudioObjectID o[3]={0}; for(int i=0;i<3;i++)get(SYS,DEF[i],&o[i],4);
  stop(d); pid_t p=getpid(); OSStatus r=set(d,kAudioDevicePropertyHogMode,&p,4); usleep(1500000); show(d,"  exclusive"); p=-1; OSStatus q=set(d,kAudioDevicePropertyHogMode,&p,4); usleep(700000);
  printf("  hog rc=%d release rc=%d\n",(int)r,(int)q);
  for(int i=0;i<3;i++){AudioObjectID n=0;get(SYS,DEF[i],&n,4);if(n!=o[i]&&o[i])set(SYS,DEF[i],&o[i],4);} start(d);}
int main(int c,char**v){
  setvbuf(stdout,0,_IOLBF,0); const char*m=c>1?v[1]:"status"; int autom=!strcmp(m,"auto");
  AudioObjectID d=find(); for(int i=0;autom&&!d&&i<240;i++){usleep(500000);d=find();}
  if(!d){say("ProFire not found");return autom?0:2;}
  if(!strcmp(m,"status")){show(d,"now");return 0;}
  if(!strcmp(m,"hog")){hog(d);stop(d);show(d,"now");return 0;}
  if(!strcmp(m,"test48")){start(d);say("test 48 kHz step");bounce(d,48000);int k=locked();printf("  locked=%d\n",k);stop(d);return k!=1;}
  if(!autom)return 64;
  say("ProFire found"); OSStatus r=set(SYS,DEF[0],&d,4); if(r)printf("  select output rc=%d\n",(int)r);
  start(d); int k=locked(); if(k==1){say("already locked: nothing to do");stop(d);return 0;}
  if(k<0){say("cannot read the card: leaving it alone");stop(d);return 1;}
  say("NOT locked: step 1, restart without rate change"); hog(d); if((k=locked())==1){say("fixed by step 1");goto done;}
  say("step 2, via 48 kHz"); bounce(d,48000); if((k=locked())==1){say("fixed by step 2");goto done;}
  say("step 3, via 88.2 kHz"); bounce(d,88200); k=locked(); say(k==1?"fixed by step 3":"STILL NOT LOCKED");
done: set(SYS,DEF[0],&d,4); stop(d); return k!=1;}
