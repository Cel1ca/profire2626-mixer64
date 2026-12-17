#import "MXCard.h"
void MXApplicationWords(MXDevice *d, uint32_t w[4]) {
    NSDictionary *g = d.general; memset(w, 0, 16); NSArray *k = @[@"masterVolumeKnobAnalogOut1_2", @"masterVolumeKnobAnalogOut3_4", @"masterVolumeKnobAnalogOut5_6", @"masterVolumeKnobAnalogOut7_8", @"opticalPortBMode"];
    for (int i = 0; i < 5; i++) if ([g[k[i]] intValue]) w[0] |= 1 << i; w[1] = ([g[@"standaloneOpticalPortBMode"] intValue] ? 1 : 0) | ([g[@"standaloneConverterMode"] intValue] ? 0 : 2);
}
void MXStandaloneWords(MXDevice *d, uint32_t w[5]) {
    static const int rates[7] = {32000, 44100, 48000, 88200, 96000, 176400, 192000}; NSDictionary *g = d.general; memset(w, 0, 20); w[0] = [g[@"standaloneSyncSource"] intValue]; w[2] = [g[@"standaloneSMUXMode"] intValue]; w[4] = 1;
    for (int i = 0; i < 7; i++) if (rates[i] == [g[@"standaloneSampleRate"] intValue]) w[4] = i;
}
NSArray<NSDictionary *> *MXChannelNames(MXDevice *d, int rate) {
    NSDictionary *g = d.general; BOOL spdif = [g[@"opticalPortBMode"] boolValue]; int adat = rate > 96000 ? 2 : rate > 48000 ? 4 : 8, n = 1; NSMutableDictionary *full = [NSMutableDictionary dictionary], *num = [NSMutableDictionary dictionary], *cat = [NSMutableDictionary dictionary];
    NSArray *port = @[@"Analog", @"ADAT Port A", spdif ? @"S/PDIF Port B" : @"ADAT Port B", @"S/PDIF Coax"], *on = @[@"activeInputsAnalog", @"activeInputsOpticalPortA", @"activeInputsOpticalPortB", @"activeInputsCoaxSPDIF"]; const int count[4] = {8, adat, spdif ? 2 : adat, 2};
    void (^put)(NSString *, NSString *, int) = ^(NSString *key, NSString *c, int i) { num[key] = [NSString stringWithFormat:@"%d", i]; cat[key] = c; full[key] = [NSString stringWithFormat:@"%@ %d", c, i]; };
    for (NSNumber *o in g[@"inputChannelOrdering"]) { int k = o.intValue; if (k < 0 || k > 3 || ![g[on[k]] boolValue]) continue; for (int i = 1; i <= count[k]; i++) put([NSString stringWithFormat:@"InputChannel%d", n++], [@"Input " stringByAppendingString:port[k]], i); }
    for (int i = 1; i <= 26; i++) put([NSString stringWithFormat:@"OutputChannel%d", i], @"Output SWReturn", i); return @[full, num, cat];
}
MXSyncState MXReadSync(const uint32_t e[4], uint32_t status, int smux, int now) {
    static const int rates[7] = {32000, 44100, 48000, 88200, 96000, 176400, 192000}; BOOL bad = (status & 3) != 1; int r = e[2] <= 6 ? rates[e[2]] : (int)e[2]; // bit 0 source locked, bit 1 rate conflict
    if (e[0] == 5 || e[0] == 6) { int b = e[3], x = smux == 1 ? 2 : smux == 2 ? 4 : b & 0x10 ? (now > 48000 ? 2 : 1) : (b & 12) == 8 ? 4 : (b & 12) == 4 ? 2 : 1; r *= x; } // ADAT carries 88.2 and more as several slower channels
    BOOL known = NO; for (int i = 0; i < 7; i++) known |= r == rates[i]; return (MXSyncState){known && !bad && e[1] != 0, known && (r != now || bad), r};
}
BOOL MXUpdateStreamConfig(uint32_t q[kMXStreamConfigQuads], const MXRouterTable *t) { // the original compares the counts at the places of a 2+2 stream layout
    enum { E = 67 }; if (q[2] == t->tx0 && q[2 + E] == t->tx1 && q[2 + 2 * E] == t->rx0 && q[2 + 3 * E] == t->rx1) return NO;
    int tx = t->tx1 ? 2 : 1; q[0] = tx; q[1] = t->rx1 ? 2 : 1; q[2] = t->tx0; q[3] = 1; if (t->tx1) { q[2 + E] = t->tx1; q[3 + E] = 0; }
    uint32_t *r = q + 2 + tx * E; r[0] = t->rx0; r[1] = 1; if (t->rx1) { r[E] = t->rx1; r[E + 1] = 0; } return YES;
}
enum { EAP = 0xe0200000, EXPANDED = 0x1000 };
@implementation MXCardLink { MXDevice *dev; id<MXCardPort> port; uint32_t sec[18], now[288], target[288]; NSMutableSet *waiting, *late; NSTimer *mover, *again; }
- (uint32_t)section:(int)i { return EAP + 4 * sec[2 * i]; }
- (BOOL)fail:(NSString *)s { if (!_failure) { _failure = [s copy]; NSLog(@"ProFire 2626: %@; nothing more is sent.", s); if (_failed) _failed(s); } return NO; } // after any failure the link only goes quiet, it never guesses
- (BOOL)fail:(NSString *)s resend:(NSString *)what { // a busy card is no failure: the same part is sent again, with the settings of that moment, until it gets through
    if (!port.busy) return [self fail:s]; if (!late) late = [NSMutableSet set]; [late addObject:what]; if (again) return NO; __weak typeof(self) me = self;
    again = [NSTimer timerWithTimeInterval:.25 repeats:YES block:^(NSTimer *t) { MXCardLink *l = me; if (!l) { [t invalidate]; return; } [l sendLate]; if (l->late.count && !l->_failure) return; [t invalidate]; l->again = nil; }]; [NSRunLoop.mainRunLoop addTimer:again forMode:NSRunLoopCommonModes]; return NO;
}
- (void)sendLate { NSSet *w = late.copy; [late removeAllObjects]; if (!_failure && [w containsObject:@"router"]) [self sendRouter]; if (!_failure && [w containsObject:@"application"]) [self sendApplication]; if (!_failure && [w containsObject:@"standalone"]) [self sendStandalone]; }
- (instancetype)initWithDevice:(MXDevice *)d port:(id<MXCardPort>)p {
    if (!(self = [super init])) return nil; dev = d; port = p; static const uint32_t size[9] = {4, 2, 289, 128, 129, 270, 6144, 16, 4};
    if (![p readQuads:sec count:18 at:EAP]) return nil; for (int i = 0; i < 9; i++) if (sec[2 * i + 1] != size[i] || sec[2 * i] < 18 || sec[2 * i] > 0x4000) return nil;
    if (![p readQuads:now count:288 at:[self section:2] + 4]) return nil; for (int i = 0; i < 288; i++) now[i] &= 0xffff; memcpy(target, now, sizeof now); return self;
}
- (BOOL)command:(uint32_t)c { uint32_t r[2], x = 0x80000000 | c; if (![port writeQuads:&x count:1 at:[self section:1]]) return NO; for (int i = 0; i < 40; i++) { if ([port readQuads:r count:2 at:[self section:1]] && !(r[0] >> 31)) return r[1] == 0; usleep(50000); } return NO; }
- (BOOL)sendRouter {
    static const int rates[3] = {44100, 88200, 176400}; NSMutableArray *cfg = [NSMutableArray array]; BOOL rebuild = NO;
    for (int m = 0; m < 3; m++) { MXRouterTable t = MXRouterTableForRate(dev, rates[m]); uint32_t q[kMXStreamConfigQuads], w[129];
        if (![port readQuads:q count:kMXStreamConfigQuads at:[self section:6] + EXPANDED * (2 * m + 1)]) return [self fail:@"cannot read the stream configuration" resend:@"router"]; rebuild |= MXUpdateStreamConfig(q, &t);
        for (int i = 0; i < kMXStreamConfigQuads; i++) q[i] = OSSwapHostToBigInt32(q[i]); [cfg addObject:[NSData dataWithBytes:q length:sizeof q]];
        w[0] = t.count; memcpy(w + 1, t.entry, 4 * t.count); if (![port writeQuads:w count:t.count + 1 at:[self section:4]] || ![self command:0x10000 << m | 1]) return [self fail:@"router table refused" resend:@"router"]; }
    return !rebuild || [port rebuildStreams:cfg] || [self fail:@"the driver refused the new streams"];
}
- (BOOL)sendApplication { uint32_t w[4]; MXApplicationWords(dev, w); return [port writeQuads:w count:4 at:[self section:8]] || [self fail:@"cannot write the application settings" resend:@"application"]; }
- (BOOL)sendStandalone { uint32_t w[5]; MXStandaloneWords(dev, w); return [port writeQuads:w count:5 at:[self section:7]] || [self fail:@"cannot write the standalone settings" resend:@"standalone"]; }
- (void)aimMixer { uint16_t c[kMXMixerOutputs][kMXMixerInputs]; MXMixerCoefficients(dev, c); for (int i = 0; i < 288; i++) target[i] = c[i / 18][i % 18]; }
- (BOOL)mixerStep { if (_failure || !memcmp(now, target, sizeof now)) return NO; uint32_t next[288]; for (int i = 0; i < 288; i++) next[i] = MXCoefficientStep(now[i], target[i]); if (![port writeQuads:next count:288 at:[self section:2] + 4]) return port.busy || [self fail:@"cannot write the mixer levels"]; memcpy(now, next, sizeof now); return memcmp(now, target, sizeof now) != 0; }
- (BOOL)sendEverything { if (_failure) return NO; [self aimMixer]; [self sendRouter]; if (!_failure) [self sendApplication]; if (!_failure) [self sendStandalone]; return !_failure; }
- (BOOL)startIfInitialized:(BOOL)initialized mark:(BOOL (^)(void))mark {
    if (initialized) return !_failure; if (![self sendEverything]) return NO; [self moveLevels]; if (_failure) return NO; if (!mark()) NSLog(@"the driver did not take the initialized mark"); return YES; }
- (void)settingChanged:(NSString *)k { if (_failure) return; BOOL (^starts)(NSArray *) = ^BOOL(NSArray *a) { for (NSString *p in a) if ([k hasPrefix:p]) return YES; return NO; };
    if (starts(@[@"outputRoutingPair", @"activeInputs", @"activeSoftwareReturns", @"inputChannelOrdering", @"mixerSource"])) [self sendRouter];
    else if ([k isEqualToString:@"opticalPortBMode"]) { [self sendApplication]; if (!_failure) [self sendRouter]; }
    else if (starts(@[@"masterVolumeKnob", @"standaloneConverterMode", @"standaloneOpticalPortBMode"])) [self sendApplication];
    else if (starts(@[@"standaloneSampleRate", @"standaloneSMUXMode", @"standaloneSyncSource"])) [self sendStandalone];
    else if (starts(@[@"level", @"mute", @"solo", @"pan", @"aux"])) [self aimMixer]; }
static BOOL any(NSString *k, NSArray *a) { for (NSString *p in a) if ([k hasPrefix:p]) return YES; return NO; }
- (void)noteChange:(NSString *)k {
    if (!waiting) waiting = [NSMutableSet set]; BOOL first = !waiting.count; [waiting addObject:k]; if (!first) return;
    CFRunLoopPerformBlock(CFRunLoopGetMain(), kCFRunLoopCommonModes, ^{ NSSet *all = self->waiting.copy; [self->waiting removeAllObjects]; BOOL routed = NO, aimed = NO;
        for (NSString *x in all) { BOOL r = any(x, @[@"mixerSource", @"outputRoutingPair", @"active", @"inputChannelOrdering"]), l = any(x, @[@"level", @"pan", @"aux", @"mute", @"solo"]); if ((r && routed) || (l && aimed)) continue; routed |= r; aimed |= l; [self settingChanged:x]; }
        [self moveLevels]; }); CFRunLoopWakeUp(CFRunLoopGetMain());
}
- (void)moveLevels { // common modes: the original used a thread of its own, so levels followed the mouse during a drag
    if (mover || ![self mixerStep]) return; __weak typeof(self) me = self;
    mover = [NSTimer timerWithTimeInterval:.01 repeats:YES block:^(NSTimer *t) { MXCardLink *l = me; if (l && [l mixerStep]) return; [t invalidate]; if (l) l->mover = nil; }]; [NSRunLoop.mainRunLoop addTimer:mover forMode:NSRunLoopCommonModes];
}
- (NSDictionary *)snapshot {
    NSData *(^get)(uint32_t, int) = ^NSData *(uint32_t at, int n) { NSMutableData *d = [NSMutableData dataWithLength:4 * n]; return [port readQuads:d.mutableBytes count:n at:at] ? d : nil; }; NSMutableArray *r = [NSMutableArray array], *c = [NSMutableArray array];
    for (int m = 0; m < 3; m++) { uint32_t base = [self section:6] + 2 * EXPANDED * m; NSData *t = get(base, 129), *q = get(base + EXPANDED, kMXStreamConfigQuads); if (!t || !q) return nil; [r addObject:t]; [c addObject:q]; }
    NSData *x = get([self section:2] + 4, 288), *a = get([self section:8], 4), *s = get([self section:7], 5); return x && a && s ? @{@"router": r, @"streams": c, @"mixer": x, @"application": a, @"standalone": s} : nil;
}
- (BOOL)restore:(NSDictionary *)s {
    NSArray *r = s[@"router"], *c = s[@"streams"]; if (r.count != 3 || c.count != 3 || [s[@"mixer"] length] != 1152 || [s[@"application"] length] != 16 || [s[@"standalone"] length] != 20) return NO; NSMutableArray *cfg = [NSMutableArray array]; BOOL rebuild = NO;
    for (int m = 0; m < 3; m++) { if ([r[m] length] != 516 || [c[m] length] != 4 * kMXStreamConfigQuads) return NO; uint32_t t[129], q[kMXStreamConfigQuads]; const uint32_t *old = [c[m] bytes]; memcpy(t, [r[m] bytes], 516); if (t[0] < 1 || t[0] > 128) return NO; for (int i = 1; i < 129; i++) t[i] &= 0xffff;
        if (![port readQuads:q count:kMXStreamConfigQuads at:[self section:6] + EXPANDED * (2 * m + 1)]) return NO; rebuild |= memcmp(q, old, sizeof q) != 0; for (int i = 0; i < kMXStreamConfigQuads; i++) q[i] = OSSwapHostToBigInt32(old[i]); [cfg addObject:[NSData dataWithBytes:q length:sizeof q]];
        if (![port writeQuads:t count:129 at:[self section:4]] || ![self command:0x10000 << m | 1]) return NO; }
    return [port writeQuads:[s[@"application"] bytes] count:4 at:[self section:8]] && [port writeQuads:[s[@"standalone"] bytes] count:5 at:[self section:7]] && [port writeQuads:[s[@"mixer"] bytes] count:288 at:[self section:2] + 4] && (!rebuild || [port rebuildStreams:cfg]);
}
- (NSData *)peaks { if (_failure) return nil; int first = MXRouterTableForRate(dev, [dev.general[@"sampleRate"] intValue]).firstMixerEntry; uint32_t q[20]; if (![port readQuads:q count:20 at:[self section:3] + 4 * first]) return nil; for (int i = 0; i < 20; i++) q[i] = OSSwapHostToBigInt32(q[i]); return [NSData dataWithBytes:q length:sizeof q]; }
@end
