#import "MXCard.h"
void MXPanGains(int pan, float *l, float *r) { // equal power; pan is limited to -127...127
    if (pan > 127) pan = 127; if (pan < -127) pan = -127;
    double a = (pan + 127.0) / 254.0 * M_PI_2; *l = 20 * log10(cos(a)); *r = 20 * log10(sin(a));
}
uint16_t MXCoefficient(float dB) { return -84.0f > dB || isnan(dB) ? 0 : (uint16_t)MIN(65535LL, (long long)(16384.0 * pow(10, dB / 20.0))); }
uint16_t MXCoefficientStep(uint16_t n, uint16_t t) { int s = n; if (t > s) s = MIN(s + 0x400, t); else if (t < s) s = MAX(s - 0x400, t); return s; }

void MXMixerCoefficients(MXDevice *d, uint16_t c[kMXMixerOutputs][kMXMixerInputs]) {
    memset(c, 0, sizeof(uint16_t) * kMXMixerOutputs * kMXMixerInputs);
    NSArray *pairs = d.settings[@"channelPairs"]; NSDictionary *m = d.settings[@"masterMixPair"], *g = d.general; BOOL anySolo = NO;
    for (NSDictionary *p in pairs) anySolo |= [p[@"soloL"] boolValue] || [p[@"soloR"] boolValue];
    for (int ch = 0; ch < (int)pairs.count * 2 && ch < kMXMixerInputs; ch++) {
        NSDictionary *p = pairs[ch / 2]; NSString *s = ch & 1 ? @"R" : @"L"; id (^v)(NSString *) = ^id(NSString *k) { return p[[k stringByAppendingString:s]]; };
        float gl, gr; MXPanGains([v(@"pan") intValue], &gl, &gr);
        if (![v(@"mute") boolValue] && (!anySolo || [v(@"solo") boolValue])) {
            float f = [v(@"level") floatValue];
            c[0][ch] = [m[@"muteL"] boolValue] ? 0 : MXCoefficient([m[@"levelL"] floatValue] + f + gl);
            c[1][ch] = [m[@"muteR"] boolValue] ? 0 : MXCoefficient([m[@"levelR"] floatValue] + f + gr);
        }
        for (int a = 1; a <= 7; a++) { // Aux sends ignore the channel's fader, mute and solo
            if ([g[[NSString stringWithFormat:@"auxMute%d", a]] boolValue]) continue;
            float f = [p[[NSString stringWithFormat:@"aux%d%@", a, s]] intValue]; c[2 * a][ch] = MXCoefficient(f + gl); c[2 * a + 1][ch] = MXCoefficient(f + gr);
        }
    }
}

// Source maps copied from the original: first, last, block, first channel. Blocks: 0 S/PDIF, 1 ADAT, 2 mixer, 5 analog, 11 and 12 the two streams from the Mac, 15 nothing.
typedef struct { int first, last, block, channel; } Map;
static const Map kInputs[] = {{1,8,5,0},{9,24,1,0},{25,26,0,0},{27,28,0,6},{29,44,11,0},{45,54,12,0},{0}};                                          // single channels
static const Map kOut48[] = {{1,4,5,0},{5,12,1,0},{13,13,0,0},{14,14,0,3},{15,22,11,0},{23,27,12,0},{35,35,2,0},{28,34,2,1},{0}};                  // pairs
static const Map kOut96[] = {{1,4,5,0},{5,6,1,0},{9,10,1,2},{13,13,0,0},{14,14,0,3},{15,22,11,0},{23,27,12,0},{35,35,2,0},{28,34,2,1},{0}};
static const Map kOut192[] = {{1,4,5,0},{5,5,1,0},{9,9,1,1},{13,13,0,0},{14,14,0,3},{15,22,11,0},{23,27,12,0},{35,35,2,0},{28,34,2,1},{0}};
static BOOL lookUp(const Map *m, int i, int *block, int *ch) { for (; m->first; m++) if (i >= m->first && i <= m->last) { *block = m->block; *ch = m->channel + i - m->first; return YES; } return NO; }
static int adatChannels(int rate) { return rate > 96000 ? 2 : rate > 48000 ? 4 : 8; }
static void add(MXRouterTable *t, int sb, int sc, int db, int dc) { if (t->count < kMXRouterMax) t->entry[t->count++] = sb << 12 | (sc & 15) << 8 | db << 4 | dc; }
static void addOutput(MXRouterTable *t, MXDevice *d, int rate, int outPair, int db, int dc) {
    int src = [d.general[[NSString stringWithFormat:@"outputRoutingPair%d", outPair]] intValue], b = 15, c = 0;
    if ([d isValidMixPointPair:src forRate:rate]) {
        if (!lookUp(rate > 96000 ? kOut192 : rate > 48000 ? kOut96 : kOut48, src, &b, &c)) { b = 15; c = 15; } // "None"
        else if (b == 11 || b == 12) b = src > (rate <= 96000 ? 22 : 18) ? 12 : 11;
    }
    uint32_t e = b << 12 | c << 9 | db << 4 | dc; if (t->count + 2 > kMXRouterMax) return;
    t->entry[t->count++] = e; t->entry[t->count++] = e | 0x101;
}
MXRouterTable MXRouterTableForRate(MXDevice *d, int rate) {
    MXRouterTable t; memset(&t, 0, sizeof t); NSDictionary *g = d.general; BOOL spdif = [g[@"opticalPortBMode"] boolValue]; int n = adatChannels(rate), room = rate <= 96000 ? 16 : 8;
    // 1. inputs to the Mac, in the order chosen in Settings, filling the first stream and then the second
    const int block[4] = {5, 1, spdif ? 0 : 1, 0}, first[4] = {0, 0, spdif ? 6 : n, 0};
    int cnt[4] = {8, n, spdif ? 2 : n, 2}; NSArray *on = @[@"activeInputsAnalog", @"activeInputsOpticalPortA", @"activeInputsOpticalPortB", @"activeInputsCoaxSPDIF"];
    for (int i = 0; i < 4; i++) if (![g[on[i]] boolValue]) cnt[i] = 0;
    int db = 11, dc = 0;
    for (NSNumber *o in g[@"inputChannelOrdering"]) { int k = o.intValue; if (k < 0 || k > 3) continue;
        for (int i = 0; i < cnt[k]; i++) { add(&t, block[k], first[k] + i, db, dc++); if (db == 11) t.tx0 = dc; else t.tx1 = dc; if (dc >= room && db == 11) { db = 12; dc = 0; } } }
    // 2. outputs of the card
    for (int i = 0; i < 4; i++) addOutput(&t, d, rate, 1 + i, 5, 2 * i);
    for (int i = 0; i < n; i += 2) addOutput(&t, d, rate, 5 + i / 2, 1, i);
    if (spdif) addOutput(&t, d, rate, 14, 0, 6); else for (int i = 0; i < n; i += 2) addOutput(&t, d, rate, 9 + i / 2, 1, n + i);
    addOutput(&t, d, rate, 13, 0, 0);
    // 3. mixer inputs, then the main mix to nowhere, so that its level can be metered
    t.firstMixerEntry = t.count; int in = 0;
    for (NSDictionary *p in d.settings[@"channelPairs"]) for (NSString *k in @[@"mixerSourceL", @"mixerSourceR"]) {
        int s = [p[k] intValue], b = 15, c = 0; if (![d isValidMixPointPair:(s - 1) / 2 + 1 forRate:rate]) s = 0;
        if (s > 0 && lookUp(kInputs, s, &b, &c)) { if (b == 1 && s > 16) c -= rate > 96000 ? 6 : rate > 48000 ? 4 : 0; } else { b = 15; c = 0; }
        if (in < 18) add(&t, b, c, in < 16 ? 2 : 3, in % 16); in++;
    }
    add(&t, 2, 0, 15, 0); add(&t, 2, 1, 15, 1);
    // 4. channels played by the Mac, split over two streams
    int most = rate > 96000 ? 14 : rate > 48000 ? (spdif ? 16 : 18) : spdif ? 20 : 26, sw = MIN([g[@"activeSoftwareReturns"] intValue], most); t.rx0 = MIN(sw, room); t.rx1 = sw - t.rx0;
    return t;
}
NSString *MXCardDescription(MXDevice *d) {
    NSMutableString *s = [NSMutableString string]; uint16_t c[kMXMixerOutputs][kMXMixerInputs]; MXMixerCoefficients(d, c);
    for (int o = 0; o < kMXMixerOutputs; o++) { [s appendFormat:@"mixer out %2d ", o]; for (int i = 0; i < kMXMixerInputs; i++) [s appendFormat:@" %04x", c[o][i]]; [s appendString:@"\n"]; }
    for (NSNumber *r in @[@44100, @88200, @176400]) { MXRouterTable t = MXRouterTableForRate(d, r.intValue); [s appendFormat:@"router %@: %d entries, to Mac %d+%d, from Mac %d+%d, mixer inputs from entry %d", r, t.count, t.tx0, t.tx1, t.rx0, t.rx1, t.firstMixerEntry]; for (int i = 0; i < t.count; i++) [s appendFormat:@"%@%04x", i % 16 ? @" " : @"\n  ", t.entry[i]]; [s appendString:@"\n"]; }
    return s;
}
