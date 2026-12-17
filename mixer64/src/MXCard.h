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
