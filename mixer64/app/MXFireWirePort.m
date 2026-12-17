#import "MXFireWirePort.h"
#import <CoreAudio/CoreAudio.h>
#import <IOKit/IOKitLib.h>
#import <IOKit/IOCFPlugIn.h>
#import <IOKit/firewire/IOFireWireLib.h>
@implementation MXFireWirePort { IOFireWireLibDeviceRef dev; io_object_t svc; AudioObjectID audio; AudioObjectPropertyListenerBlock listener; }
static const AudioObjectPropertyAddress kClock = {kAudioDevicePropertyClockSource, kAudioObjectPropertyScopeGlobal, 0}, kRate = {kAudioDevicePropertyNominalSampleRate, kAudioObjectPropertyScopeGlobal, 0};
+ (instancetype)port { MXFireWirePort *p = [self new]; return [p connect] ? p : nil; }
- (BOOL)connect {
    io_iterator_t it; if (IOServiceGetMatchingServices(kIOMasterPortDefault, IOServiceMatching("IOFireWireDevice"), &it)) return NO; io_object_t o;
    while (!svc && (o = IOIteratorNext(it))) { NSString *n = CFBridgingRelease(IORegistryEntryCreateCFProperty(o, CFSTR("FireWire Product Name"), 0, 0)); if ([n isKindOfClass:NSString.class] && [n hasPrefix:@"ProFire 2626"]) svc = o; else IOObjectRelease(o); } IOObjectRelease(it); if (!svc) return NO;
    IOCFPlugInInterface **pi = NULL; SInt32 sc; if (IOCreatePlugInInterfaceForService(svc, kIOFireWireLibTypeID, kIOCFPlugInInterfaceID, &pi, &sc) || !pi) return NO; (*pi)->QueryInterface(pi, CFUUIDGetUUIDBytes(kIOFireWireDeviceInterfaceID), (void **)&dev); if (!dev) return NO;
    AudioObjectID d[128]; UInt32 n = sizeof d; AudioObjectPropertyAddress a = {kAudioHardwarePropertyDevices, kAudioObjectPropertyScopeGlobal, 0}; if (!AudioObjectGetPropertyData(kAudioObjectSystemObject, &a, 0, 0, &n, d)) for (UInt32 i = 0; i < n / 4 && !audio; i++) { CFStringRef s = NULL; UInt32 k = sizeof s; a.mSelector = kAudioObjectPropertyName; if (!AudioObjectGetPropertyData(d[i], &a, 0, 0, &k, &s) && [CFBridgingRelease(s) hasPrefix:@"ProFire 2626"]) audio = d[i]; }
    if (!audio) return NO; __weak typeof(self) me = self; listener = ^(UInt32 c, const AudioObjectPropertyAddress *x) { if (me.rateChanged) me.rateChanged(me.sampleRate); }; AudioObjectAddPropertyListenerBlock(audio, &kRate, dispatch_get_main_queue(), listener); AudioObjectAddPropertyListenerBlock(audio, &kClock, dispatch_get_main_queue(), listener); return YES;
}
- (void)dealloc { if (listener) { AudioObjectRemovePropertyListenerBlock(audio, &kRate, dispatch_get_main_queue(), listener); AudioObjectRemovePropertyListenerBlock(audio, &kClock, dispatch_get_main_queue(), listener); } if (dev) (*dev)->Release(dev); if (svc) IOObjectRelease(svc); }
- (int)sampleRate { Float64 r = 0; UInt32 n = sizeof r; AudioObjectGetPropertyData(audio, &kRate, 0, 0, &n, &r); return (int)r; }
- (void)setSampleRate:(int)r { Float64 f = r; if (r != self.sampleRate) AudioObjectSetPropertyData(audio, &kRate, 0, 0, sizeof f, &f); }
- (int)clockSource { UInt32 c = 12, n = sizeof c; AudioObjectGetPropertyData(audio, &kClock, 0, 0, &n, &c); return c; }
- (void)setClockSource:(int)c { UInt32 x = c; if (c != self.clockSource) AudioObjectSetPropertyData(audio, &kClock, 0, 0, sizeof x, &x); }
- (BOOL)initialized { io_service_t s = IOServiceGetMatchingService(kIOMasterPortDefault, IOServiceMatching("com_m_audio_FW2626AudioDevice")); if (!s) return NO; id v = CFBridgingRelease(IORegistryEntryCreateCFProperty(s, CFSTR("MADeviceInitialized"), 0, 0)); IOObjectRelease(s); return v != nil; }
- (BOOL)markInitialized { io_service_t s = IOServiceGetMatchingService(kIOMasterPortDefault, IOServiceMatching("com_m_audio_FW2626AudioDevice")); if (!s) return NO; io_connect_t c; kern_return_t r = IOServiceOpen(s, mach_task_self(), 0, &c); IOObjectRelease(s); if (r) return NO; r = IOConnectCallScalarMethod(c, 507, NULL, 0, NULL, NULL); IOServiceClose(c); return r == 0; }
- (BOOL)setDriverProperty:(id)v forKey:(NSString *)k { io_service_t s = IOServiceGetMatchingService(kIOMasterPortDefault, IOServiceMatching("com_m_audio_FW2626AudioDevice")); if (!s) return NO; kern_return_t r = IORegistryEntrySetCFProperty(s, (__bridge CFStringRef)k, (__bridge CFTypeRef)v); IOObjectRelease(s); return r == 0; }
- (BOOL)readSync:(uint32_t *)e status:(uint32_t *)st { uint32_t o[10]; if (![self readQuads:o count:10 at:0xe0000000] || o[0] > 0x1000 || o[6] > 0x1000 || o[7] != 4) return NO; return [self readQuads:e count:4 at:0xe0000000 + 4 * o[6]] && [self readQuads:st count:1 at:0xe0000000 + 4 * o[0] + 0x54]; }
- (IOReturn)transfer:(uint32_t *)q count:(int)n at:(uint32_t)lo write:(BOOL)w { // opened and closed around every access, like the original
    IOReturn r; NSDate *end = [NSDate dateWithTimeIntervalSinceNow:_patience]; while ((r = (*dev)->Open(dev)) == kIOReturnExclusiveAccess && end.timeIntervalSinceNow > 0) usleep(10000);
    _busy = r == kIOReturnExclusiveAccess; if (r) { if (!_busy) NSLog(@"open: 0x%x", r); return r; }
    for (int o = 0; o < n && !r;) { UInt32 k = MIN(128, n - o) * 4, want = k; FWAddress a; memset(&a, 0, sizeof a); a.addressHi = 0xffff; a.addressLo = lo + o * 4; r = w ? (*dev)->Write(dev, svc, &a, q + o, &k, kFWDontFailOnReset, 0) : (*dev)->Read(dev, svc, &a, q + o, &k, kFWDontFailOnReset, 0); if (!r && k != want) r = kIOReturnUnderrun; o += want / 4; }
    (*dev)->Close(dev); if (r) NSLog(@"%s %08x: 0x%x", w ? "write" : "read", lo, r); return r;
}
- (BOOL)readQuads:(uint32_t *)q count:(int)n at:(uint32_t)a { if (n < 1 || [self transfer:q count:n at:a write:NO]) return NO; for (int i = 0; i < n; i++) q[i] = OSSwapBigToHostInt32(q[i]); return YES; }
- (BOOL)writeQuads:(const uint32_t *)q count:(int)n at:(uint32_t)a { // last barrier: only these places, and only the three "load router" commands. Never firmware, clock or stream registers.
    enum { E = 0xe0200000 }; if (a == E + 4 * 23 ? n != 1 || (q[0] != 0x80010001 && q[0] != 0x80020001 && q[0] != 0x80040001) : !((a == E + 4 * 26 && n == 288) || (a == E + 4 * 442 && n > 1 && n <= 129) || (a == E + 4 * 6985 && n == 5) || (a == E + 4 * 7001 && n == 4))) { NSLog(@"refused write of %d at %08x", n, a); return NO; }
    uint32_t b[288]; for (int i = 0; i < n; i++) b[i] = OSSwapHostToBigInt32(q[i]); return [self transfer:b count:n at:a write:YES] == 0;
}
- (BOOL)rebuildStreams:(NSArray<NSData *> *)c {
    for (NSData *d in c) { const uint32_t *q = d.bytes; if (d.length != 0x438) return NO; for (int i = 0; i < 2; i++) if (OSSwapBigToHostInt32(q[i]) - 1 > 1) return NO; for (int i = 0; i < 4; i++) if (OSSwapBigToHostInt32(q[2 + 67 * i]) > 16 || OSSwapBigToHostInt32(q[3 + 67 * i]) > 16) return NO; } // the driver's own limits
    return c.count == 3 && [self setDriverProperty:c forKey:@"MADICENewStreamConfig"];
}
@end
