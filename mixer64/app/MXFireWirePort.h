// The real card: FireWire reads and writes, the driver's stream rebuild, and the sample rate through CoreAudio.
#import "../src/MXCard.h"
@interface MXFireWirePort : NSObject <MXCardPort>
+ (instancetype)port; // nil if no ProFire 2626 is connected
@property (nonatomic) int sampleRate; @property (nonatomic, copy) void (^rateChanged)(int rate); // the rate changed elsewhere, e.g. in Audio MIDI Setup
@end
