// What the settings mean for the card: mixer coefficients and router tables, computed as the original 1.1.4 panel does.
// Pure calculation: nothing in here opens, reads or writes the card.
#import "MXPanel.h"
enum { kMXMixerInputs = 18, kMXMixerOutputs = 16, kMXRouterMax = 128 };
typedef struct { uint32_t entry[kMXRouterMax]; int count, tx0, tx1, rx0, rx1, firstMixerEntry; } MXRouterTable; // entry = source<<8 | destination, each block<<4 | channel
void MXPanGains(int pan, float *left, float *right);                     // dB
uint16_t MXCoefficient(float dB);                                        // 16384 = 0 dB
void MXMixerCoefficients(MXDevice *d, uint16_t c[kMXMixerOutputs][kMXMixerInputs]);
MXRouterTable MXRouterTableForRate(MXDevice *d, int rate);               // 44100, 88200 or 176400: the card keeps one table for each
uint16_t MXCoefficientStep(uint16_t now, uint16_t target);               // the original moves at most 0x400 per step, to avoid clicks
NSString *MXCardDescription(MXDevice *d);
void MXApplicationWords(MXDevice *d, uint32_t w[4]);                     // volume knob assignment, optical port B, converter mode
void MXStandaloneWords(MXDevice *d, uint32_t w[5]);                      // behaviour without a computer
enum { kMXStreamConfigQuads = 270 };                                     // 0x438 bytes: tx and rx stream counts, then 4 x (audio, midi, 64 of names, ac3)
BOOL MXUpdateStreamConfig(uint32_t q[kMXStreamConfigQuads], const MXRouterTable *t); // YES if the channel counts had to change

NSArray<NSDictionary *> *MXChannelNames(MXDevice *d, int rate);          // full names, numbers, categories, by the driver's keys InputChannel1..., OutputChannel1...
typedef struct { BOOL locked, tellDriver; int rate; } MXSyncState;       // external clock, read once a second
MXSyncState MXReadSync(const uint32_t ext[4], uint32_t globalStatus, int smuxMode, int rateNow); // ext = source, locked, rate index, ADAT user bits

// The card as seen by the link: the real one, or a simulated one in the tests.
@protocol MXCardPort
- (BOOL)readQuads:(uint32_t *)q count:(int)n at:(uint32_t)address; - (BOOL)writeQuads:(const uint32_t *)q count:(int)n at:(uint32_t)address;
- (BOOL)busy; // the last access was turned away because another program had the card open: worth trying again
- (BOOL)rebuildStreams:(NSArray<NSData *> *)configs; // hands the 3 stream configurations to the driver
@end
// Keeps the card equal to the settings, in the original's order: router, application and standalone words at the start, then only what changes.
@interface MXCardLink : NSObject
- (instancetype)initWithDevice:(MXDevice *)d port:(id<MXCardPort>)p; // nil if the card is not laid out as expected. Reads only.
- (BOOL)sendEverything; - (void)settingChanged:(NSString *)key; - (void)moveLevels; - (void)noteChange:(NSString *)key; // collects changes made together, sends them at once and moves the levels, also while the mouse is held down
- (BOOL)startIfInitialized:(BOOL)initialized mark:(BOOL (^)(void))mark; // as panel and Agent do: a card already marked as set up is left alone, otherwise it is set up and then marked
- (BOOL)mixerStep; // YES while levels are still moving; call every 10 ms
- (NSDictionary *)snapshot; - (BOOL)restore:(NSDictionary *)s; // everything this class can change, as it was found
- (NSData *)peaks; @property (nonatomic, copy, readonly) NSString *failure; @property (nonatomic, copy) void (^failed)(NSString *why);
@end
