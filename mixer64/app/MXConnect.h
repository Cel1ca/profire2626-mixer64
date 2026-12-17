// Connecting to the card: the same code in the control panel and in ProFire Agent, as in the original.
#import "MXFireWirePort.h"
static MXFireWirePort *port; static MXCardLink *card; static BOOL agentMode; static NSTimer *clockTimer;
static void alert(NSString *t, NSString *i) { if (agentMode) { NSLog(@"%@ %@", t, i); return; } NSAlert *a = [NSAlert new]; a.messageText = t; a.informativeText = i; [a runModal]; }
static void nameChannels(MXDevice *d) { NSArray *n = MXChannelNames(d, [d.general[@"sampleRate"] intValue]), *k = @[@"IOAudioEngineChannelNames", @"IOAudioEngineChannelNumberNames", @"IOAudioEngineChannelCategoryNames"]; for (int i = 0; i < 3; i++) if (![port setDriverProperty:n[i] forKey:k[i]]) NSLog(@"%@ refused", k[i]); }
static void watchClock(MXDevice *d) { // the internal clock needs no watching
    [clockTimer invalidate]; clockTimer = nil; BOOL internal = [d.general[@"syncSource"] intValue] == 12; d.syncLocked = internal; if (internal) return; __weak MXDevice *w = d;
    clockTimer = [NSTimer scheduledTimerWithTimeInterval:1 repeats:YES block:^(NSTimer *x) { uint32_t e[4], st; MXDevice *m = w; if (!m || ![port readSync:e status:&st]) return; MXSyncState s = MXReadSync(e, st, [m.general[@"SMUXMode"] intValue], [m.general[@"sampleRate"] intValue]); if (s.tellDriver) [port setDriverProperty:@(s.rate) forKey:@"MAExternalSyncProperty"]; if (s.locked != m.syncLocked) m.syncLocked = s.locked; }];
}
static BOOL connectCard(MXDevice *d, NSString *dir) {
    port = [MXFireWirePort port]; port.patience = 3; card = port ? [[MXCardLink alloc] initWithDevice:d port:port] : nil; NSDictionary *was = [card snapshot]; if (!was) { NSLog(@"no ProFire 2626: the panel works offline"); return NO; }
    NSDateFormatter *f = [NSDateFormatter new]; f.dateFormat = @"yyyyMMdd-HHmmss"; if (!agentMode) [NSFileManager.defaultManager createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil]; NSString *file = [dir stringByAppendingPathComponent:[NSString stringWithFormat:@"card-before-%@.plist", [f stringFromDate:NSDate.date]]];
    if (!agentMode && ![was writeToFile:file atomically:YES]) { alert(@"Cannot save the card's present state.", @"Nothing was sent to it."); return NO; } if (!agentMode) NSLog(@"card state saved in %@", file);
    [d.general setValue:@(port.sampleRate) forKey:@"sampleRate"]; [d.general setValue:@(port.clockSource) forKey:@"syncSource"]; if (![card startIfInitialized:port.initialized mark:^{ return [port markInitialized]; }]) { alert(@"The ProFire 2626 did not accept the settings.", card.failure); return NO; } port.patience = 0; nameChannels(d); watchClock(d);
    __weak MXDevice *w = d; card.failed = ^(NSString *why) { w.settingChanged = nil; dispatch_async(dispatch_get_main_queue(), ^{ alert(@"The ProFire 2626 stopped accepting settings.", why); }); };
    d.settingChanged = ^(NSString *k) {
        if ([k isEqualToString:@"sampleRate"]) dispatch_async(dispatch_get_main_queue(), ^{ port.sampleRate = [w.general[k] intValue]; nameChannels(w); });
        else if ([k isEqualToString:@"syncSource"]) dispatch_async(dispatch_get_main_queue(), ^{ port.clockSource = [w.general[k] intValue]; watchClock(w); });
        else { [card noteChange:k]; if ([k hasPrefix:@"activeInputs"] || [k isEqualToString:@"inputChannelOrdering"] || [k isEqualToString:@"opticalPortBMode"]) dispatch_async(dispatch_get_main_queue(), ^{ nameChannels(w); }); } };
    port.rateChanged = ^(int r) { if (r && r != [w.general[@"sampleRate"] intValue]) [w.general setValue:@(r) forKey:@"sampleRate"]; int c = port.clockSource; if (c != [w.general[@"syncSource"] intValue]) [w.general setValue:@(c) forKey:@"syncSource"]; }; d.rawPeaks = ^NSData *{ return [card peaks]; }; return YES;
}
