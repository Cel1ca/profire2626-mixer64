// pfstall [seconds]: counts the audio callbacks of the default output each second while playing silence. No FireWire access, safe while music plays.
#include <CoreAudio/CoreAudio.h>
#include <stdio.h>
#include <stdlib.h>
#include <time.h>
#include <unistd.h>
static volatile int n; static volatile double st;
static OSStatus cb(AudioObjectID d,const AudioTimeStamp*a,const AudioBufferList*i,const AudioTimeStamp*b,AudioBufferList*o,const AudioTimeStamp*t,void*u){n++;st=t->mSampleTime;return 0;}
int main(int c,char**v){int secs=c>1?atoi(v[1]):10;setvbuf(stdout,0,_IOLBF,0);AudioObjectID d=0;UInt32 k=4;AudioObjectPropertyAddress a={kAudioHardwarePropertyDefaultOutputDevice,kAudioObjectPropertyScopeGlobal,0};AudioObjectGetPropertyData(1,&a,0,0,&k,&d);
AudioDeviceIOProcID p;AudioDeviceCreateIOProcID(d,cb,0,&p);OSStatus r=AudioDeviceStart(d,p);printf("start rc=%d\n",(int)r);int last=0;double ls=0;
for(int i=0;i<secs;i++){sleep(1);time_t t=time(0);struct tm*m=localtime(&t);printf("%02d:%02d:%02d callbacks %d samples %.0f%s\n",m->tm_hour,m->tm_min,m->tm_sec,n-last,ls?st-ls:0,n==last?"  STALLED":"");last=n;ls=st;}
AudioDeviceStop(d,p);AudioDeviceDestroyIOProcID(d,p);return 0;}
