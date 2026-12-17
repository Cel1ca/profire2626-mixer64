// The control panel: settings model, four page controllers, window. No card access in here.
#import "MXTheme.h"
@class MXPanelWindowController;
NSMutableDictionary *MXOutlets(id o);
NSArray *MXSourceKeys(void); // general settings that change which sources exist
@interface MXDevice : NSObject // unknown keys come from the device description
@property (nonatomic, strong) NSDictionary *constants; @property (nonatomic, strong) NSMutableDictionary *settings;
- (instancetype)initWithModel:(NSString *)name; - (NSMutableDictionary *)general; - (BOOL)isValidMixPointPair:(int)i; - (BOOL)isValidMixPointPair:(int)i forRate:(int)rate;
// Saved a moment after every change, like the original. preferencePath nil = never saved (tests).
@property (nonatomic) BOOL syncLocked; @property (nonatomic, copy) void (^settingChanged)(NSString *key); @property (nonatomic, copy) NSData *(^rawPeaks)(void); // 20 or more big-endian peak words, as the card gives them; nil = no card, meters stay dark
- (int)peakInWords:(NSData *)w atIndex:(int)i; // dB, -64...0
@property (nonatomic, copy) NSString *preferencePath; @property (nonatomic, strong) NSUndoManager *undoManager;
- (void)loadPersistentSettings; - (void)savePersistentSettings; - (NSDictionary *)factorySettings; - (void)loadSettings:(NSDictionary *)d;
@end
@interface MXTabItemController : NSResponder
@property (nonatomic, strong) MXDevice *device; @property (nonatomic, weak) MXPanelWindowController *windowController; @property (nonatomic) NSSize idealSize;
- (NSView *)rootView; - (void)loadDevice:(MXDevice *)d; - (void)tabWasSelected:(BOOL)b; - (void)layoutPage;
@end
@interface MXCartridgeController : NSObject
- (NSView *)view; - (NSArray *)auxRowPrefixes; - (void)setAuxRowCount:(int)n; - (void)setMonitorIsQuiet:(NSNumber *)q;
@end
@interface MXCartridgeControllerProFire2626 : MXCartridgeController @end
@interface MXChannelStripController : MXCartridgeControllerProFire2626
- (void)updateLeftPeak:(int)l rightPeak:(int)r; - (void)clearMeters:(BOOL)all;
- (void)setChannelConstants:(NSDictionary *)d; - (void)setChannelSettings:(id)d; - (void)setDeviceSettings:(id)d; - (void)setInputSourcesMenu:(NSMenu *)m; - (void)validateSources:(MXDevice *)d;
@end
@interface MXMasterCartridgeController : MXChannelStripController @end
@interface MXMixerController : MXTabItemController
@property (nonatomic, strong) NSArray<MXCartridgeController *> *cartridges; - (void)updateSolo;
@end
@interface MXMixerControllerProFire2626 : MXMixerController - (int)visibleAuxRowCount; @end
@interface MXPanelWindowController : NSWindowController <NSTabViewDelegate>
@property (nonatomic, strong) MXDevice *device; @property (nonatomic, strong) NSArray<MXTabItemController *> *pages;
+ (instancetype)openWithDevice:(MXDevice *)d; - (NSArray *)loadNib:(NSString *)n owner:(id)o; - (void)updateWindowFrameAnimated:(BOOL)a;
- (NSDictionary *)deviceSettings; // what a .deviceSettings file holds
- (BOOL)setDeviceSettings:(NSDictionary *)d error:(NSString **)title info:(NSString **)info; // refuses files for other devices or newer formats
- (BOOL)loadSettingsFile:(NSURL *)u; - (int)volumeKnobActivePorts; - (void)proposeVolumeKnobStates:(int)to; - (IBAction)revertToFactorySettings:(id)x; - (IBAction)saveDocumentAs:(id)x;
@end
