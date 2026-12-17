// First write test for the card. Usage: cardmix "M-Audio ProFire.app" [--write backup.txt]
// Without --write it only prints what it would send and never opens the card.
// With --write: refuses unless the router sends NO mixer output anywhere audible, saves the old mixer coefficients, writes the factory ones
// (288 quadlets in the mixer section, nothing else), reads them back and checks the lock. It never writes router, clock, streams, commands or firmware.
#import "../src/MXCard.h"
#import <IOKit/IOKitLib.h>
#import <IOKit/IOCFPlugIn.h>
#import <IOKit/firewire/IOFireWireLib.h>
static IOFireWireLibDeviceRef dev; static io_object_t svc;
enum { EAP = 0xe0200000, LOCK = 0xe0000028 + 22 * 4, MIXER = EAP + 25 * 4 + 4, ROUTER = 0xe0200d24, Q = 288 };
static FWAddress at(uint32_t lo) { FWAddress a; memset(&a, 0, sizeof a); a.addressHi = 0xffff; a.addressLo = lo; return a; }
static IOReturn rd(uint32_t lo, uint32_t *b, int quads) { for (int o = 0; o < quads;) { UInt32 n = MIN(128, quads - o) * 4, w = n; FWAddress a = at(lo + o * 4); IOReturn r = (*dev)->Read(dev, svc, &a, b + o, &n, kFWDontFailOnReset, 0); if (r || n != w) return r ?: kIOReturnUnderrun; o += n / 4; } for (int i = 0; i < quads; i++) b[i] = OSSwapBigToHostInt32(b[i]); return 0; }
static IOReturn wrMixer(const uint32_t *v) { uint32_t b[Q]; for (int i = 0; i < Q; i++) b[i] = OSSwapHostToBigInt32(v[i]); for (int o = 0; o < Q;) { UInt32 n = MIN(128, Q - o) * 4, w = n; FWAddress a = at(MIXER + o * 4); IOReturn r = (*dev)->Write(dev, svc, &a, b + o, &n, kFWDontFailOnReset, 0); if (r || n != w) return r ?: kIOReturnUnderrun; o += n / 4; } return 0; }
static int differences(const uint32_t *a, const uint32_t *b) { int n = 0; for (int i = 0; i < Q; i++) n += a[i] != b[i]; return n; }
int main(int c, char **v) { @autoreleasepool { setvbuf(stdout, 0, _IOLBF, 0); if (c < 2) return 2;
    MXResourceBundle = [NSBundle bundleWithPath:@(v[1])]; MXDevice *d = [[MXDevice alloc] initWithModel:@"ProFire 2626"]; if (!d) return 2; uint16_t k[kMXMixerOutputs][kMXMixerInputs]; MXMixerCoefficients(d, k);
    uint32_t want[Q], old[Q], back[Q], s[18], t[129], l0 = 0, l1 = 0; for (int i = 0; i < Q; i++) want[i] = k[i / 18][i % 18];
    if (c < 4 || strcmp(v[2], "--write")) { printf("dry run: would write %d quadlets at %08x-%08x\n", Q, MIXER, MIXER + Q * 4 - 1); for (int i = 0; i < 36; i++) printf("%08x%s", want[i], i % 18 == 17 ? "\n" : " "); return 0; }
    io_iterator_t it; IOServiceGetMatchingServices(kIOMasterPortDefault, IOServiceMatching("IOFireWireDevice"), &it); io_object_t o; while ((o = IOIteratorNext(it))) { NSString *n = CFBridgingRelease(IORegistryEntryCreateCFProperty(o, CFSTR("FireWire Product Name"), 0, 0)); if ([n hasPrefix:@"ProFire 2626"]) { svc = o; break; } IOObjectRelease(o); } if (!svc) { puts("card not found"); return 3; }
    IOCFPlugInInterface **pi; SInt32 sc; if (IOCreatePlugInInterfaceForService(svc, kIOFireWireLibTypeID, kIOCFPlugInInterfaceID, &pi, &sc)) return 3; (*pi)->QueryInterface(pi, CFUUIDGetUUIDBytes(kIOFireWireDeviceInterfaceID), (void **)&dev); if (!dev || (*dev)->Open(dev)) { puts("cannot open"); return 3; }
    int rc = 4; do {
        if (rd(EAP, s, 18) || s[4] != 25 || s[5] != 289 || s[12] != 841) { puts("REFUSED: unexpected section table"); break; }
        if (rd(ROUTER, t, 129) || t[0] == 0 || t[0] > 128) { puts("REFUSED: router table not readable"); break; }
        int heard = 0; for (uint32_t i = 1; i <= t[0]; i++) heard += (t[i] >> 12 & 15) == 2 && (t[i] >> 4 & 15) != 15; printf("router: %u entries, %d mixer outputs going somewhere\n", t[0], heard); if (heard) { puts("REFUSED: the mixer can be heard"); break; }
        if (rd(LOCK, &l0, 1) || rd(MIXER, old, Q)) { puts("REFUSED: read error"); break; }
        NSMutableString *b = [NSMutableString string]; for (int i = 0; i < Q; i++) [b appendFormat:@"%08x%@", old[i], i % 18 == 17 ? @"\n" : @" "]; if (![b writeToFile:@(v[3]) atomically:YES encoding:NSUTF8StringEncoding error:NULL]) { puts("REFUSED: no backup"); break; }
        printf("lock %08x, old values saved, %d differ from the new ones\n", l0, differences(old, want)); IOReturn r = wrMixer(want); printf("write rc=0x%x\n", r); usleep(200000); IOReturn q = rd(MIXER, back, Q); rd(LOCK, &l1, 1);
        printf("read back rc=0x%x, %d differ from what was sent, %d differ from before; lock %08x\n", q, q ? -1 : differences(back, want), q ? -1 : differences(back, old), l1); for (int i = 0; i < 18; i++) printf("%08x ", back[i]); puts(""); rc = r || q ? 5 : 0;
    } while (0); (*dev)->Close(dev); return rc; } }
