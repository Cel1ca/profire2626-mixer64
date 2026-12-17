// The real card: FireWire reads and writes, the driver's stream rebuild, and the sample rate through CoreAudio.
#import "../src/MXCard.h"
@interface MXFireWirePort : NSObject <MXCardPort>
+ (instancetype)port; // nil if no ProFire 2626 is connected
@property (nonatomic) BOOL busy; @property (nonatomic) float patience; // seconds to wait for another program to let go of the card
@property (nonatomic) int sampleRate, clockSource; @property (nonatomic, copy) void (^rateChanged)(int rate); // rate or clock source changed, e.g. in Audio MIDI Setup
- (BOOL)initialized; - (BOOL)markInitialized; // the driver's MADeviceInitialized flag and its command 507
- (BOOL)setDriverProperty:(id)v forKey:(NSString *)k; - (BOOL)readSync:(uint32_t *)ext status:(uint32_t *)status;
@end
