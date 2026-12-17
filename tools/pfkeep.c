// pfkeep: holds the ProFire 2626 open with silence so its streams never stop. Changes no settings.
#include <CoreAudio/CoreAudio.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>
static volatile long calls;
static OSStatus cb(AudioObjectID d,const AudioTimeStamp*n,const AudioBufferList*i,const AudioTimeStamp*it,AudioBufferList*o,const AudioTimeStamp*ot,void*u){
  calls++; for(UInt32 k=0;o&&k<o->mNumberBuffers;k++)memset(o->mBuffers[k].mData,0,o->mBuffers[k].mDataByteSize); return 0;}
int main(void){ setvbuf(stdout,0,_IOLBF,0); AudioObjectID d[128],f=0; UInt32 n=sizeof d; AudioObjectPropertyAddress a={kAudioHardwarePropertyDevices,kAudioObjectPropertyScopeGlobal,0};
  if(AudioObjectGetPropertyData(1,&a,0,0,&n,d))return 1; a.mSelector=kAudioObjectPropertyName;
  for(UInt32 i=0;i<n/4&&!f;i++){CFStringRef s=0;UInt32 z=sizeof s;if(!AudioObjectGetPropertyData(d[i],&a,0,0,&z,&s)&&s){if(CFStringHasPrefix(s,CFSTR("ProFire 2626")))f=d[i];CFRelease(s);}}
  if(!f){puts("not found");return 2;} AudioDeviceIOProcID p; OSStatus r=AudioDeviceCreateIOProcID(f,cb,0,&p); if(!r)r=AudioDeviceStart(f,p); printf("start rc=%d\n",(int)r); if(r)return 3;
  long last=-1; for(;;){sleep(2); if((calls==last)!=(last==-2)){} printf("io calls %ld%s\n",calls,calls==last?" STALLED":""); last=calls; if(calls>1000000000)return 0; for(int i=0;i<(calls>20000?29:0);i++)sleep(2);} }
