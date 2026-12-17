#import "MXFireWirePort.h"
#import <CoreAudio/CoreAudio.h>
#import <IOKit/IOKitLib.h>
#import <IOKit/IOCFPlugIn.h>
#import <IOKit/firewire/IOFireWireLib.h>
@implementation MXFireWirePort { IOFireWireLibDeviceRef dev; io_object_t svc; AudioObjectID audio; AudioObjectPropertyListenerBlock listener; }
static const AudioObjectPropertyAddress kRate = {kAudioDevicePropertyNominalSampleRate, kAudioObjectPropertyScopeGlobal, 0};
+ (instancetype)port { MXFireWirePort *p = [self new]; return [p connect] ? p : nil; }
- (BOOL)connect {
    io_iterator_t it; if (IOServiceGetMatchingServices(kIOMasterPortDefault, IOServiceMatching("IOFireWireDevice"), &it)) return NO; io_object_t o;
    while (!svc && (o = IOIteratorNext(it))) { NSString *n = CFBridgingRelease(IORegistryEntryCreateCFProperty(o, CFSTR("FireWire Product Name"), 0, 0)); if ([n isKindOfClass:NSString.class] && [n hasPrefix:@"ProFire 2626"]) svc = o; else IOObjectRelease(o); } IOObjectRelease(it); if (!svc) return NO;
    IOCFPlugInInterface **pi = NULL; SInt32 sc; if (IOCreatePlugInInterfaceForService(svc, kIOFireWireLibTypeID, kIOCFPlugInInterfaceID, &pi, &sc) || !pi) return NO; (*pi)->QueryInterface(pi, CFUUIDGetUUIDBytes(kIOFireWireDeviceInterfaceID), (void **)&dev); if (!dev) return NO;
    AudioObjectID d[128]; UInt32 n = sizeof d; AudioObjectPropertyAddress a = {kAudioHardwarePropertyDevices, kAudioObjectPropertyScopeGlobal, 0}; if (!AudioObjectGetPropertyData(kAudioObjectSystemObject, &a, 0, 0, &n, d)) for (UInt32 i = 0; i < n / 4 && !audio; i++) { CFStringRef s = NULL; UInt32 k = sizeof s; a.mSelector = kAudioObjectPropertyName; if (!AudioObjectGetPropertyData(d[i], &a, 0, 0, &k, &s) && [CFBridgingRelease(s) hasPrefix:@"ProFire 2626"]) audio = d[i]; }
    if (!audio) return NO; __weak typeof(self) me = self; listener = ^(UInt32 c, const AudioObjectPropertyAddress *x) { if (me.rateChanged) me.rateChanged(me.sampleRate); }; AudioObjectAddPropertyListenerBlock(audio, &kRate, dispatch_get_main_queue(), listener); return YES;
}
- (void)dealloc { if (listener) AudioObjectRemovePropertyListenerBlock(audio, &kRate, dispatch_get_main_queue(), listener); if (dev) (*dev)->Release(dev); if (svc) IOObjectRelease(svc); }
- (int)sampleRate { Float64 r = 0; UInt32 n = sizeof r; AudioObjectGetPropertyData(audio, &kRate, 0, 0, &n, &r); return (int)r; }
- (void)setSampleRate:(int)r { Float64 f = r; if (r != self.sampleRate) AudioObjectSetPropertyData(audio, &kRate, 0, 0, sizeof f, &f); }
- (IOReturn)transfer:(uint32_t *)q count:(int)n at:(uint32_t)lo write:(BOOL)w { // opened and closed around every access, like the original
    IOReturn r = (*dev)->Open(dev); if (r) return r;
    for (int o = 0; o < n && !r;) { UInt32 k = MIN(128, n - o) * 4, want = k; FWAddress a; memset(&a, 0, sizeof a); a.addressHi = 0xffff; a.addressLo = lo + o * 4; r = w ? (*dev)->Write(dev, svc, &a, q + o, &k, kFWDontFailOnReset, 0) : (*dev)->Read(dev, svc, &a, q + o, &k, kFWDontFailOnReset, 0); if (!r && k != want) r = kIOReturnUnderrun; o += want / 4; }
    (*dev)->Close(dev); return r;
}
- (BOOL)readQuads:(uint32_t *)q count:(int)n at:(uint32_t)a { if (n < 1 || [self transfer:q count:n at:a write:NO]) return NO; for (int i = 0; i < n; i++) q[i] = OSSwapBigToHostInt32(q[i]); return YES; }
- (BOOL)writeQuads:(const uint32_t *)q count:(int)n at:(uint32_t)a { // last barrier: only these places, and only the three "load router" commands. Never firmware, clock or stream registers.
    enum { E = 0xe0200000 }; if (a == E + 4 * 23 ? n != 1 || (q[0] != 0x80010001 && q[0] != 0x80020001 && q[0] != 0x80040001) : !((a == E + 4 * 26 && n == 288) || (a == E + 4 * 442 && n > 1 && n <= 129) || (a == E + 4 * 6985 && n == 5) || (a == E + 4 * 7001 && n == 4))) { NSLog(@"refused write of %d at %08x", n, a); return NO; }
    uint32_t b[288]; for (int i = 0; i < n; i++) b[i] = OSSwapHostToBigInt32(q[i]); return [self transfer:b count:n at:a write:YES] == 0;
}
- (BOOL)rebuildStreams:(NSArray<NSData *> *)c {
    for (NSData *d in c) { const uint32_t *q = d.bytes; if (d.length != 0x438) return NO; for (int i = 0; i < 2; i++) if (OSSwapBigToHostInt32(q[i]) - 1 > 1) return NO; for (int i = 0; i < 4; i++) if (OSSwapBigToHostInt32(q[2 + 67 * i]) > 16 || OSSwapBigToHostInt32(q[3 + 67 * i]) > 16) return NO; } // the driver's own limits
    if (c.count != 3) return NO; io_service_t s = IOServiceGetMatchingService(kIOMasterPortDefault, IOServiceMatching("com_m_audio_FW2626AudioDevice")); if (!s) return NO; kern_return_t r = IORegistryEntrySetCFProperty(s, CFSTR("MADICENewStreamConfig"), (__bridge CFArrayRef)c); IOObjectRelease(s); return r == 0;
}
@end
