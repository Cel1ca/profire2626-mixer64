#import <Cocoa/Cocoa.h>
#import <objc/runtime.h>
#include "classes.h"
static id undef(id s,SEL c,id k){return nil;} static void setundef(id s,SEL c,id v,id k){ if([v isKindOfClass:NSView.class])objc_setAssociatedObject(s,sel_registerName([k UTF8String]),v,OBJC_ASSOCIATION_RETAIN);} 
static Class make(const char*n,int depth){ Class c=objc_getClass(n); if(c||depth>9)return c; const char*s=0; for(size_t i=0;i<sizeof CL/sizeof*CL;i++)if(!strcmp(CL[i][0],n))s=CL[i][1]; if(!s)return nil;
  Class p=objc_getClass(s); if(!p)p=make(s,depth+1); if(!p){printf("no superclass %s for %s\n",s,n);p=NSObject.class;} c=objc_allocateClassPair(p,n,0); class_addMethod(c,@selector(valueForUndefinedKey:),(IMP)undef,"@@:@"); class_addMethod(c,@selector(setValue:forUndefinedKey:),(IMP)setundef,"v@:@@"); objc_registerClassPair(c); return c;}
static int count(NSView*v){int n=1;for(NSView*s in v.subviews)n+=count(s);return n;}
int main(int c,char**v){@autoreleasepool{[NSApplication sharedApplication];[NSApp setActivationPolicy:NSApplicationActivationPolicyProhibited];
  for(size_t i=0;i<sizeof CL/sizeof*CL;i++)make(CL[i][0],0);
  [NSValueTransformer setValueTransformer:[[objc_getClass("MXDisplayNameForSampleRateTransformer") alloc]init] forName:@"DisplayNameForSampleRate"];
  NSBundle*b=[NSBundle bundleWithPath:@(v[1])];
  for(int i=3;i<c;i++){@try{ NSString*n=@(v[i]); NSData*d=[NSData dataWithContentsOfFile:[b pathForResource:n ofType:@"nib"]]; NSNib*nib=[[NSNib alloc]initWithNibData:d bundle:b];
      Class oc=objc_getClass(strstr(v[i],"Mixer")&&!strstr(v[i],"Master")?"MXMixerControllerProFire2626":strstr(v[i],"Stereo")?"MXChannelStripController":strstr(v[i],"Master")?"MXMasterCartridgeController":strstr(v[i],"Label")?"MXLabelCartridgeController":strstr(v[i],"Router")?"MXRouterController":strstr(v[i],"Hardware")?"MXHardwareSettingsController":"MXPanelWindowController");
      NSArray*top=nil; BOOL ok=[nib instantiateWithOwner:[[oc alloc]init] topLevelObjects:&top]; printf("%-22s load=%s top=%lu\n",v[i],ok?"OK":"FAILED",top.count);
      for(id o in top){ NSView*w=[o isKindOfClass:NSWindow.class]?[o contentView]:[o isKindOfClass:NSView.class]?o:nil; if(!w)continue; NSRect r=w.bounds; printf("   %s %.0fx%.0f views=%d\n",object_getClassName(w),r.size.width,r.size.height,count(w));
        if(r.size.width<1||r.size.height<1)continue; NSBitmapImageRep*rep=[w bitmapImageRepForCachingDisplayInRect:r]; [w cacheDisplayInRect:r toBitmapImageRep:rep]; [[rep representationUsingType:NSBitmapImageFileTypePNG properties:@{}] writeToFile:[NSString stringWithFormat:@"%s/%@.png",v[2],n] atomically:YES]; }
    }@catch(NSException*e){printf("%-22s EXCEPTION %s: %.200s\n",v[i],e.name.UTF8String,e.reason.UTF8String);}}
}return 0;}
