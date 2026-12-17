// pfagent: 64-bit stand-in for the stream-setup step of M-Audio's "ProFire Agent".
//   pfagent check   validate the embedded configuration; contacts nothing
//   pfagent apply   hand it to the driver, which rebuilds its streams at the current sample rate
#include <CoreFoundation/CoreFoundation.h>
#include <IOKit/IOKitLib.h>
#include <stdio.h>
#include <string.h>
#include "cfg.h"
static uint32_t be(const unsigned char*p){return (uint32_t)p[0]<<24|p[1]<<16|p[2]<<8|p[3];}
static int check(const char*n,const unsigned char*c,unsigned want){ // same limits as ValidateStreamConfigFromUserspace
  unsigned tx=be(c),rx=be(c+4),in=0,out=0; if(tx-1>1||rx-1>1)return 0;
  for(int i=0;i<4;i++){const unsigned char*q=c+8+i*268; unsigned a=be(q),m=be(q+4); if(a>16||m>16)return 0; if(i<(int)tx)in+=a; else out+=a;
    char s[257]; for(int k=0;k<256;k++)s[k]=q[8+(k&~3)+3-(k&3)]; s[256]=0; printf("  %s %s%d audio=%u midi=%u %.40s\n",n,i<2?"tx":"rx",i&1,a,m,s);}
  printf("  %s: %u in, %u out (expected %u)\n",n,in,out,want); return in==want&&out==want;}
int main(int c,char**v){
  if(c<2)return 64; int ok=check("low",cfg_low,26)&check("mid",cfg_mid,18)&check("high",cfg_high,14); puts(ok?"configuration valid":"INVALID"); if(!ok)return 1;
  if(strcmp(v[1],"apply"))return 0;
  io_service_t s=IOServiceGetMatchingService(kIOMasterPortDefault,IOServiceMatching("com_m_audio_FW2626AudioDevice")); if(!s){puts("driver instance not found");return 2;}
  CFDataRef d[3]={CFDataCreate(0,cfg_low,0x438),CFDataCreate(0,cfg_mid,0x438),CFDataCreate(0,cfg_high,0x438)};
  CFArrayRef a=CFArrayCreate(0,(const void**)d,3,&kCFTypeArrayCallBacks);
  kern_return_t r=IORegistryEntrySetCFProperty(s,CFSTR("MADICENewStreamConfig"),a); printf("apply rc=0x%x\n",r); return r!=0;}
