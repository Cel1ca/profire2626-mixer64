// Second write test: puts the card's mixer in the signal path for about 12 s, then always puts the old table back.
// Usage: cardroute --dry snapshot.txt | cardroute --write backup.txt
// Change made: outputs 1/2 take the main mix instead of Mac channels 1/2, and the mixer gets Mac channels 1/2 on inputs 17/18. Everything else in the
// table stays as found; inputs 1-16 get nothing, so no microphone can reach the speakers. Writes: mixer coefficients, "new routing", command
// "load router, 44.1/48 kHz table". Never: clock, streams, firmware. In the middle the level goes to -12 dB for 3 s: that must be heard.
#import "../src/MXCard.h"
#import <IOKit/IOKitLib.h>
#import <IOKit/IOCFPlugIn.h>
#import <IOKit/firewire/IOFireWireLib.h>
#import <signal.h>
static IOFireWireLibDeviceRef dev; static io_object_t svc; static volatile sig_atomic_t quit; static void onSignal(int s) { quit = 1; }
enum { EAP = 0xe0200000, LOCK = 0xe0000028 + 22 * 4, COMMAND = EAP + 23 * 4, MIXER = EAP + 25 * 4 + 4, PEAKS = EAP + 314 * 4, NEWROUTE = EAP + 442 * 4, ACTIVE = 0xe0200d24, Q = 288 };
static FWAddress at(uint32_t lo) { FWAddress a; memset(&a, 0, sizeof a); a.addressHi = 0xffff; a.addressLo = lo; return a; }
static IOReturn rd(uint32_t lo, uint32_t *b, int quads) { for (int o = 0; o < quads;) { UInt32 n = MIN(128, quads - o) * 4, w = n; FWAddress a = at(lo + o * 4); IOReturn r = (*dev)->Read(dev, svc, &a, b + o, &n, kFWDontFailOnReset, 0); if (r || n != w) return r ?: kIOReturnUnderrun; o += n / 4; } for (int i = 0; i < quads; i++) b[i] = OSSwapBigToHostInt32(b[i]); return 0; }
static IOReturn wr(uint32_t lo, const uint32_t *v, int quads) { // only these three places can ever be written
    if (!((lo == COMMAND && quads == 1 && v[0] == 0x80010001) || (lo == NEWROUTE && quads <= 129) || (lo == MIXER && quads == Q))) return kIOReturnNotPermitted;
    uint32_t b[Q]; for (int i = 0; i < quads; i++) b[i] = OSSwapHostToBigInt32(v[i]); for (int o = 0; o < quads;) { UInt32 n = MIN(128, quads - o) * 4, w = n; FWAddress a = at(lo + o * 4); IOReturn r = (*dev)->Write(dev, svc, &a, b + o, &n, kFWDontFailOnReset, 0); if (r || n != w) return r ?: kIOReturnUnderrun; o += n / 4; } return 0; }
static int plan(const uint32_t *old, uint32_t *t) { // tables are count + entries; returns 0 if the old one is not the one expected
    int n = old[0], found = 0; if (n < 1 || n > 108) return 0; memcpy(t, old, 4 * (n + 1));
    for (int i = 1; i <= n; i++) { int sb = t[i] >> 12 & 15, db = t[i] >> 4 & 15, d = t[i] & 255; if (t[i] >> 16) t[i] &= 0xffff; if (sb == 2 || db == 2 || db == 3) return 0; if (d == 0x50 && (t[i] >> 8 & 255) == 0xb0) { t[i] = 0x2050; found++; } if (d == 0x51 && (t[i] >> 8 & 255) == 0xb1) { t[i] = 0x2151; found++; } }
    if (found != 2) return 0; for (int i = 0; i < 16; i++) t[++n] = (i & 1 ? 0xf100 : 0xf000) | 0x20 | i; t[++n] = 0xb030; t[++n] = 0xb131; t[++n] = 0x20f0; t[++n] = 0x21f1; t[0] = n; return n; }
static IOReturn load(const uint32_t *t) { // write, read back, only then activate; wait for the card to finish
    uint32_t b[129], c[2] = {0x80010001, 0}; int n = t[0] + 1; IOReturn r = wr(NEWROUTE, t, n); if (r || (r = rd(NEWROUTE, b, n))) return r; if (memcmp(b, t, 4 * n)) return kIOReturnIOError; if ((r = wr(COMMAND, c, 1))) return r;
    for (int i = 0; i < 40; i++) { usleep(50000); if (!rd(COMMAND, c, 2) && !(c[0] >> 31)) { printf("  table of %u entries loaded, result %08x\n", t[0], c[1]); if (rd(ACTIVE, b, n)) return kIOReturnIOError; for (int k = 0; k < n; k++) if ((b[k] & 0xffff) != t[k]) return kIOReturnIOError; return c[1] ? kIOReturnError : 0; } } return kIOReturnTimeout; }
static IOReturn ramp(uint32_t *now, int target) { for (;;) { uint32_t v = MXCoefficientStep(now[16], target); BOOL same = v == now[16] && v == now[18 + 17]; now[16] = now[18 + 17] = v; IOReturn r = same ? 0 : wr(MIXER, now, Q); if (r || same) return r; usleep(20000); } }
static BOOL watch(const char *what, int first, double secs) { uint32_t l = 0, p[2], out[2], m[4] = {0}; for (int i = 0; i < secs * 5 && !quit; i++) { if (rd(PEAKS + 4 * (first - 1 + 16), p, 2) || rd(PEAKS + 4 * (first - 1 + 18), out, 2)) return NO; for (int k = 0; k < 2; k++) { m[k] = MAX(m[k], p[k] >> 16); m[2 + k] = MAX(m[2 + k], out[k] >> 16); } usleep(200000); } IOReturn r = rd(LOCK, &l, 1); printf("%-9s max peak: mixer in 17/18 %03x %03x, main mix %03x %03x, lock %08x\n", what, m[0], m[1], m[2], m[3], l); return !r && (l & 0xc0) == 0xc0 && !quit; }
int main(int c, char **v) { @autoreleasepool { setvbuf(stdout, 0, _IOLBF, 0); if (c < 3) return 2; uint32_t old[129] = {0}, t[129] = {0}, s[18], l = 0, coef[Q], now[Q] = {0};
    if (!strcmp(v[1], "--dry")) { NSString *f = [NSString stringWithContentsOfFile:@(v[2]) encoding:NSISOLatin1StringEncoding error:NULL]; NSScanner *sc = [NSScanner scannerWithString:[[f componentsSeparatedByString:@"stream cfg"][0] componentsSeparatedByString:@"rc=0x0\n"].lastObject]; unsigned x; while (old[0] < 52 && [sc scanHexInt:&x]) old[++old[0]] = x;
        int n = plan(old, t); printf("dry run: %u entries become %d; changed or added:", old[0], n); for (int i = 1; i <= n; i++) if (i > (int)old[0] || t[i] != old[i]) printf(" %04x", t[i]); puts(""); old[27] = 0xc050; printf("unexpected table refused: %s\n", plan(old, t) ? "NO" : "yes"); uint32_t z = 0; printf("write elsewhere refused: %s\n", wr(0xe0000000, &z, 1) == kIOReturnNotPermitted ? "yes" : "NO"); return 0; }
    if (strcmp(v[1], "--write")) return 2; signal(SIGINT, onSignal); signal(SIGTERM, onSignal); signal(SIGHUP, onSignal); signal(SIGALRM, onSignal); signal(SIGPIPE, SIG_IGN);
    io_iterator_t it; IOServiceGetMatchingServices(kIOMasterPortDefault, IOServiceMatching("IOFireWireDevice"), &it); io_object_t o; while ((o = IOIteratorNext(it))) { NSString *n = CFBridgingRelease(IORegistryEntryCreateCFProperty(o, CFSTR("FireWire Product Name"), 0, 0)); if ([n hasPrefix:@"ProFire 2626"]) { svc = o; break; } IOObjectRelease(o); } if (!svc) { puts("card not found"); return 3; }
    IOCFPlugInInterface **pi; SInt32 sc; if (IOCreatePlugInInterfaceForService(svc, kIOFireWireLibTypeID, kIOCFPlugInInterfaceID, &pi, &sc)) return 3; (*pi)->QueryInterface(pi, CFUUIDGetUUIDBytes(kIOFireWireDeviceInterfaceID), (void **)&dev); if (!dev || (*dev)->Open(dev)) { puts("cannot open"); return 3; }
    int rc = 4; do { uint32_t rate = 0;
        if (rd(EAP, s, 18) || s[2] != 23 || s[4] != 25 || s[6] != 314 || s[8] != 442 || s[9] != 129 || s[12] != 841) { puts("REFUSED: unexpected section table"); break; }
        if (rd(0xe0000028 + 23 * 4, &rate, 1) || (rate != 44100 && rate != 48000)) { printf("REFUSED: rate %u\n", rate); break; } if (rd(LOCK, &l, 1) || (l & 0xc0) != 0xc0) { printf("REFUSED: not locked (%08x)\n", l); break; }
        if (rd(ACTIVE, old, 129)) { puts("REFUSED: read error"); break; } for (int i = 1; i < 129; i++) old[i] &= 0xffff; if (!plan(old, t)) { puts("REFUSED: the active table is not the expected one"); break; } if (rd(MIXER, coef, Q)) break;
        NSMutableString *b = [NSMutableString stringWithFormat:@"active low table, %u entries\n", old[0]]; for (uint32_t i = 1; i <= old[0]; i++) [b appendFormat:@"%04x%@", old[i], i % 16 ? @" " : @"\n"]; [b appendString:@"\nmixer\n"]; for (int i = 0; i < Q; i++) [b appendFormat:@"%04x%@", coef[i], i % 18 == 17 ? @"\n" : @" "]; if (![b writeToFile:@(v[2]) atomically:YES encoding:NSUTF8StringEncoding error:NULL]) { puts("REFUSED: no backup"); break; }
        now[16] = now[18 + 17] = 0x4000; int f = old[0] + 1; rc = 0; IOReturn r = wr(MIXER, now, Q); if (!r) r = load(t); printf("mixer in the path: rc=0x%x\n", r);
        if (r || !watch("0 dB", f, 4) || ramp(now, MXCoefficient(-12)) || !watch("-12 dB", f, 3) || ramp(now, 0x4000) || !watch("0 dB", f, 3)) { puts("problem or stop request: going back"); rc = 5; }
        for (int i = 0; i < 3; i++) { r = load(old); if (!r) break; usleep(300000); } IOReturn q = wr(MIXER, coef, Q); rd(LOCK, &l, 1); printf("RESTORED: table rc=0x%x, levels rc=0x%x, lock %08x\n", r, q, l); if (r || q) rc = 6;
    } while (0); (*dev)->Close(dev); return rc; } }
