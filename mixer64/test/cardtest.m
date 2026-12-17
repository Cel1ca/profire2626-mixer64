// Offline checks of MXCard. Usage: cardtest "M-Audio ProFire.app" snapshot.txt   Never touches the card.
#import "../src/MXCard.h"
extern NSBundle *MXResourceBundle;
static int bad; static void check(const char *n, BOOL ok) { printf("%s %s\n", ok ? "ok  " : "FAIL", n); bad += !ok; }
static int from(MXRouterTable *t, int dest) { for (int i = 0; i < t->count; i++) if ((t->entry[i] & 0xff) == dest) return t->entry[i] >> 8; return -1; }
int main(int c, char **v) { @autoreleasepool {
    if (c < 3) return 2; MXResourceBundle = [NSBundle bundleWithPath:@(v[1])]; MXDevice *d = [[MXDevice alloc] initWithModel:@"ProFire 2626"]; NSMutableDictionary *g = d.general; NSArray *pr = d.settings[@"channelPairs"]; id p = pr[0], m = d.settings[@"masterMixPair"];
    printf("%s", MXCardDescription(d).UTF8String);
    uint16_t k[kMXMixerOutputs][kMXMixerInputs]; check("0 dB is 16384", MXCoefficient(0) == 16384); check("below -84 dB is 0, -84 is not", !MXCoefficient(-84.1f) && MXCoefficient(-84) == 1); check("too loud is limited", MXCoefficient(40) == 65535);
    float l, r; MXPanGains(0, &l, &r); check("centre pan is -3 dB on both sides", fabs(l + 3.01) < .01 && fabs(r + 3.01) < .01); MXPanGains(-127, &l, &r); check("full left: 0 dB and silence", l == 0 && MXCoefficient(r) == 0); MXPanGains(127, &l, &r); check("full right: silence and 0 dB", MXCoefficient(l) == 0 && r == 0);
    int s = 0, n = 0; while (s != 16384 && n < 99) { s = MXCoefficientStep(s, 16384); n++; } check("silence to 0 dB in 16 steps", n == 16);
    [p setValue:@-10 forKey:@"levelL"]; [m setValue:@-5 forKey:@"levelL"]; [p setValue:@-127 forKey:@"panL"]; MXMixerCoefficients(d, k); check("channel and master levels add up", k[0][0] == MXCoefficient(-15) && k[1][0] == 0);
    [p setValue:@-6 forKey:@"aux3L"]; MXMixerCoefficients(d, k); check("Aux 3 goes to mixer outputs 6 and 7", k[6][0] == MXCoefficient(-6) && k[7][0] == 0);
    [p setValue:@1 forKey:@"muteL"]; MXMixerCoefficients(d, k); check("mute silences the main mix, not the Aux", k[0][0] == 0 && k[6][0]); [p setValue:@0 forKey:@"muteL"];
    [pr[1] setValue:@1 forKey:@"soloL"]; MXMixerCoefficients(d, k); check("solo silences the others only", k[0][0] == 0 && k[0][2] && !k[0][3]); [p setValue:@1 forKey:@"soloL"]; [p setValue:@1 forKey:@"muteL"]; MXMixerCoefficients(d, k); check("mute wins over solo", k[0][0] == 0);
    [g setValue:@1 forKey:@"auxMute3"]; MXMixerCoefficients(d, k); check("Aux mute", k[6][0] == 0);
    // the table the card held while it was working (its own power-up table): the codes for the same cable must match
    NSString *t = [NSString stringWithContentsOfFile:@(v[2]) encoding:NSISOLatin1StringEncoding error:NULL]; NSMutableArray *e = [NSMutableArray array]; NSScanner *sc = [NSScanner scannerWithString:[[t componentsSeparatedByString:@"stream cfg"][0] componentsSeparatedByString:@"rc=0x0\n"].lastObject]; unsigned x; while ([sc scanHexInt:&x]) [e addObject:@(x)];
    d = [[MXDevice alloc] initWithModel:@"ProFire 2626"]; g = d.general; MXRouterTable a = MXRouterTableForRate(d, 44100); NSMutableDictionary *snap = [NSMutableDictionary dictionary]; for (NSNumber *q in e) if (!snap[@(q.intValue & 255)]) snap[@(q.intValue & 255)] = @(q.intValue >> 8);
    printf("card snapshot: %lu entries. Destinations where the settings ask for something else (dest: card, factory settings):\n ", (unsigned long)e.count); int same = 0; for (int i = 0; i < a.count; i++) { int dst = a.entry[i] & 255, src = a.entry[i] >> 8; NSNumber *q = snap[@(dst)]; if (q && q.intValue == src) same++; else printf(" %02x:%s,%02x", dst, q ? [NSString stringWithFormat:@"%02x", q.intValue].UTF8String : "-", src); } printf("\n  same %d of %d\n", same, a.count);
    for (int i = 1; i <= 4; i++) [g setValue:@(14 + i) forKey:[NSString stringWithFormat:@"outputRoutingPair%d", i]]; a = MXRouterTableForRate(d, 44100); BOOL ok = YES; for (int i = 0; i < 8; i++) ok &= from(&a, 0x50 + i) == [snap[@(0x50 + i)] intValue]; check("software returns 1-8 to the analog outputs: same codes as the card", ok && e.count == 96);
    ok = YES; for (int i = 0; i < 8; i++) ok &= from(&a, 0xb0 + i) == [snap[@(0xb0 + i)] intValue]; check("analog inputs to the Mac: same codes as the card", ok);
    for (NSNumber *rate in @[@44100, @88200, @176400]) for (NSNumber *md in @[@0, @1]) { [g setValue:md forKey:@"opticalPortBMode"]; a = MXRouterTableForRate(d, rate.intValue); NSMutableSet *u = [NSMutableSet set]; for (int i = 0; i < a.count; i++) [u addObject:@(a.entry[i] & 255)]; check([NSString stringWithFormat:@"%@ Hz, port B mode %@: no destination twice, %d entries", rate, md, a.count].UTF8String, (int)u.count == a.count && a.count <= kMXRouterMax); }
    puts(bad ? "FAILED" : "all passed"); return bad; } }
