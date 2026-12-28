#line 1 "/tmp/T220.x"


















#import <UIKit/UIKit.h>
#import <CoreMotion/CoreMotion.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#import <sys/utsname.h>
#import <notify.h>
#import <os/lock.h>
#import <dlfcn.h>
#import <math.h>

#pragma mark - API riêng của iOS

@interface SpringBoard : UIApplication
- (id)proximitySensorManager;
@end

@interface SBBacklightController : NSObject
+ (instancetype)sharedInstance;
- (void)addObserver:(id)observer;
- (BOOL)screenIsOn;
@end

@interface SBLockScreenManager : NSObject
+ (instancetype)sharedInstance;
- (BOOL)isUILocked;
- (UIViewController *)coverSheetViewController;
- (id)lockScreenEnvironment;
@end


@interface SBFLockScreenDateView : UIView
- (void)setDate:(NSDate *)date;
@end

@interface SBFLockScreenDateViewController : UIViewController
- (void)updateTimeNow;
@end

@interface CSProminentDisplayViewController : UIViewController
- (void)setDisplayDate:(NSDate *)date;
@end


@interface CSComplicationContainerViewController : UIViewController
- (void)setScreenOff:(BOOL)off;
@end

@interface UIWindow (AODPrivate)
+ (NSArray<UIWindow *> *)allWindowsIncludingInternalWindows:(BOOL)internal onlyVisibleWindows:(BOOL)visible;
@end

@interface TUCallCenter : NSObject
+ (instancetype)sharedInstance;
- (NSUInteger)currentCallCount;
@end

@interface CMPocketStateManager : NSObject
+ (BOOL)isPocketStateAvailable;
@end

@interface SBPocketStateMonitor : NSObject
+ (instancetype)sharedInstance;
- (void)addObserver:(id)observer;
- (void)removeObserver:(id)observer;
- (long long)pocketState;
@end

@interface SBProximitySensorManager : NSObject
- (void)client:(id)client wantsProximityDetectionEnabled:(BOOL)enabled;
- (BOOL)isObjectInProximity;
@end

@interface SBHIDUISensorModeController : NSObject
- (void)_reevaluateLockStateForSource:(long long)source;
@end


extern int IOPMAssertionCreateWithName(CFStringRef type, uint32_t level, CFStringRef name, uint32_t *assertionID);
extern int IOPMAssertionRelease(uint32_t assertionID);

#pragma mark - Nhật ký trong RAM (tối đa 150 dòng, chỉ ghi sự kiện)

#ifndef AOD_VERSION
#define AOD_VERSION "không rõ"
#endif
#if defined(THEOS_PACKAGE_SCHEME_ROOTHIDE)
#define AOD_FLAVOR "RootHide"
#elif defined(THEOS_PACKAGE_SCHEME_ROOTLESS)
#define AOD_FLAVOR "rootless"
#else
#define AOD_FLAVOR "khác"
#endif

static NSMutableArray<NSString *> *gLog;
static os_unfair_lock gLogLock = OS_UNFAIR_LOCK_INIT;

static void AODLog(NSString *format, ...) NS_FORMAT_FUNCTION(1, 2);
static void AODLog(NSString *format, ...) {
	va_list args;
	va_start(args, format);
	NSString *line = [[NSString alloc] initWithFormat:format arguments:args];
	va_end(args);

	static NSDateFormatter *clock;
	os_unfair_lock_lock(&gLogLock);
	if (!clock) {
		clock = [NSDateFormatter new];
		clock.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
		clock.dateFormat = @"HH:mm:ss.SSS";
		gLog = [NSMutableArray arrayWithCapacity:150];
	}
	if (gLog.count >= 150) [gLog removeObjectsInRange:NSMakeRange(0, 50)];
	[gLog addObject:[NSString stringWithFormat:@"%@  %@", [clock stringFromDate:[NSDate date]], line]];
	os_unfair_lock_unlock(&gLogLock);
}

static NSString *AODLogText(void) {
	os_unfair_lock_lock(&gLogLock);
	NSString *text = [gLog componentsJoinedByString:@"\n"] ?: @"";
	os_unfair_lock_unlock(&gLogLock);
	return text;
}

#pragma mark - Cài đặt

static NSString *const kDomain = @"com.aodx.tweak";

typedef NS_ENUM(NSInteger, AODStyle) {
	AODStyleApple = 0,   
	AODStyleMinimal = 1  
};

static struct {
	BOOL enabled;
	AODStyle style;
	BOOL notifications;       
	NSInteger timeFormat;     
	float brightness;         
	NSInteger duration;       
	BOOL lowBatteryOff;       
	BOOL pixelShift;
	float shiftRange;         
	NSInteger shiftInterval;  
	BOOL pocketMode;
} P;

static double AODPreference(NSString *key, double fallback, double min, double max) {
	id value = CFBridgingRelease(CFPreferencesCopyAppValue((__bridge CFStringRef)key, (__bridge CFStringRef)kDomain));
	double number = [value respondsToSelector:@selector(doubleValue)] ? [value doubleValue] : fallback;
	return MAX(min, MIN(max, number));
}

static void AODLoadPreferences(void) {
	CFPreferencesAppSynchronize((__bridge CFStringRef)kDomain);
	P.enabled       = AODPreference(@"enabled", 1, 0, 1) > 0;
	P.style         = (AODStyle)AODPreference(@"style", 0, 0, 1);
	P.notifications = AODPreference(@"notifications", 0, 0, 1) > 0;
	P.timeFormat    = (NSInteger)AODPreference(@"timeFormat", 0, 0, 2);
	P.brightness    = (float)AODPreference(@"brightness", 12, 1, 40);
	P.duration      = (NSInteger)AODPreference(@"duration", 0, 0, 3600);
	P.lowBatteryOff = AODPreference(@"lowBatteryOff", 1, 0, 1) > 0;
	P.pixelShift    = AODPreference(@"pixelShift", 1, 0, 1) > 0;
	P.shiftRange    = (float)AODPreference(@"shiftRange", 12, 2, 40);
	P.shiftInterval = (NSInteger)AODPreference(@"shiftInterval", 60, 15, 3600);
	P.pocketMode    = AODPreference(@"pocketMode", 1, 0, 1) > 0;
}

#pragma mark - Điều khiển tấm nền (BackBoardServices)




typedef void (*AODSetFactor)(float factor, float duration, int flag0, int flag1);

static struct {
	void (*willUnblank)(void);
	void (*setBlanked)(bool blanked);
	AODSetFactor setFactor;
	AODSetFactor setFactorSilently;
	float (*getFactor)(void);
	float (*getBrightness)(void);
	bool (*objectNear)(void);
	BOOL (*stateIsActive)(long long backlightState);
	BOOL (*pocketStateIsObscured)(long long pocketState);
	bool (*gestalt)(CFStringRef question);
} Sys;



static BOOL gUseSilentSetter = NO;

static void AODResolveSymbols(void) {
	Sys.willUnblank       = dlsym(RTLD_DEFAULT, "BKSDisplayServicesWillUnblank");
	Sys.setBlanked        = dlsym(RTLD_DEFAULT, "BKSDisplayServicesSetScreenBlanked");
	Sys.setFactor         = dlsym(RTLD_DEFAULT, "BKSHIDServicesSetBacklightFactorWithFadeDuration");
	Sys.setFactorSilently = dlsym(RTLD_DEFAULT, "BKSHIDServicesSetBacklightFactorWithFadeDurationSilently");
	Sys.getFactor         = dlsym(RTLD_DEFAULT, "BKSHIDServicesGetBacklightFactor");
	Sys.getBrightness     = dlsym(RTLD_DEFAULT, "BKSDisplayBrightnessGetCurrent");
	Sys.objectNear        = dlsym(RTLD_DEFAULT, "BKSHIDServicesGetObjectWithinProximity");
	Sys.stateIsActive     = dlsym(RTLD_DEFAULT, "SBBacklightStateIsActive");
	Sys.pocketStateIsObscured = dlsym(RTLD_DEFAULT, "SBPocketStateIsInPocketOrObscuredScreen");
	Sys.gestalt           = dlsym(RTLD_DEFAULT, "MGGetBoolAnswer");
	gUseSilentSetter = Sys.setFactorSilently != NULL;
}

static BOOL AODPanelAvailable(void) {
	return Sys.setBlanked && Sys.setFactor;
}



static float AODPanelFactor(void) {
	float level = Sys.getBrightness ? Sys.getBrightness() : (float)[UIScreen mainScreen].brightness;
	float floorFactor = powf(300.0f, -MAX(0.0f, MIN(1.0f, level)));
	return MIN(1.0f, MAX(P.brightness / 100.0f, floorFactor));
}

static void AODSetPanelFactor(float factor, float fade) {
	if (gUseSilentSetter) Sys.setFactorSilently(factor, fade, 1, 1);
	else Sys.setFactor(factor, fade, 0, 0);
}

static void AODPanelOn(float factor, float fade) {
	if (Sys.willUnblank) Sys.willUnblank();
	Sys.setBlanked(false);
	AODSetPanelFactor(factor, fade);
}

static BOOL AODPanelIsDim(void) {
	return Sys.getFactor && Sys.getFactor() < 0.9f;
}


static BOOL *AODBoolIvar(id object, const char *name) {
	Ivar ivar = class_getInstanceVariable(object_getClass(object), name);
	const char *type = ivar ? ivar_getTypeEncoding(ivar) : NULL;
	if (!type || (type[0] != 'B' && type[0] != 'c')) return NULL;
	return (BOOL *)((uint8_t *)(__bridge void *)object + ivar_getOffset(ivar));
}

static id AODObjectIvar(id object, const char *name) {
	Ivar ivar = object ? class_getInstanceVariable(object_getClass(object), name) : NULL;
	const char *type = ivar ? ivar_getTypeEncoding(ivar) : NULL;
	return type && type[0] == '@' ? object_getIvar(object, ivar) : nil;
}

#pragma mark - Giữ tấm nền sáng trong lúc iOS tắt máy


static volatile BOOL gKeepPanelLit = NO;
static volatile float gPanelFactor = 0.2f;


static void AODReclaimPanel(float fade) {
	if (gKeepPanelLit) AODSetPanelFactor(gPanelFactor, fade);
}



static BOOL AODHoldBlank(id provider) {
	if (!gKeepPanelLit) return NO;
	BOOL *blanked = AODBoolIvar(provider, "_lock_caBlanked");
	if (!blanked) return NO;
	*blanked = YES;
	AODLog(@"iOS ngắt tấm nền: giữ lại");
	return YES;
}

#pragma mark - Trạng thái máy

static SBBacklightController *AODBacklight(void) {
	Class cls = objc_getClass("SBBacklightController");
	return [cls respondsToSelector:@selector(sharedInstance)] ? [cls sharedInstance] : nil;
}

static BOOL AODScreenIsOn(void) {
	SBBacklightController *backlight = AODBacklight();
	return [backlight respondsToSelector:@selector(screenIsOn)] && [backlight screenIsOn];
}

static BOOL AODStateIsOn(long long state) {
	return Sys.stateIsActive ? Sys.stateIsActive(state) : (state == 1 || state == 2);
}



static BOOL AODNativeIsSupported(void) {
	return Sys.gestalt && (Sys.gestalt(CFSTR("DeviceSupportsAlwaysOnTime")) || Sys.gestalt(CFSTR("DeviceSupportsAlwaysOnDisplay")));
}

static BOOL AODStateIsNativeAOD(long long state) {
	return state == 3 && AODNativeIsSupported();
}

static BOOL AODDeviceIsLocked(void) {
	Class cls = objc_getClass("SBLockScreenManager");
	SBLockScreenManager *manager = [cls respondsToSelector:@selector(sharedInstance)] ? [cls sharedInstance] : nil;
	return [manager respondsToSelector:@selector(isUILocked)] && [manager isUILocked];
}

static BOOL AODCallIsActive(void) {
	Class cls = objc_getClass("TUCallCenter");
	TUCallCenter *center = [cls respondsToSelector:@selector(sharedInstance)] ? [cls sharedInstance] : nil;
	return [center respondsToSelector:@selector(currentCallCount)] && [center currentCallCount] > 0;
}

static BOOL AODIsCharging(void) {
	UIDeviceBatteryState state = [UIDevice currentDevice].batteryState;
	return state == UIDeviceBatteryStateCharging || state == UIDeviceBatteryStateFull;
}

static BOOL AODBatteryIsTooLow(void) {
	float level = [UIDevice currentDevice].batteryLevel;
	return P.lowBatteryOff && !AODIsCharging() && level >= 0.0f && level < 0.20f;
}

#pragma mark - Mặt đồng hồ

@interface AODFaceView : UIView
- (void)refresh;
- (void)shift;
- (void)resetShift;
@end

@implementation AODFaceView {
	UIStackView *_stack;
	UILabel *_time, *_date, *_battery;
	UIImageView *_batteryIcon, *_boltIcon;
	NSDateFormatter *_timeFormatter, *_dateFormatter;
	NSInteger _dx, _dy;
}

- (instancetype)initWithFrame:(CGRect)frame {
	if (!(self = [super initWithFrame:frame])) return nil;
	self.userInteractionEnabled = NO;

	NSLocale *locale = [NSLocale autoupdatingCurrentLocale];
	NSString *hourPattern = [NSDateFormatter dateFormatFromTemplate:@"j" options:0 locale:locale];
	NSCharacterSet *dayPeriod = [NSCharacterSet characterSetWithCharactersInString:@"abB"];
	BOOL phoneUses12Hour = [hourPattern rangeOfCharacterFromSet:dayPeriod].location != NSNotFound;
	BOOL use12Hour = P.timeFormat == 2 || (P.timeFormat == 0 && phoneUses12Hour);
	_timeFormatter = [NSDateFormatter new];
	_timeFormatter.locale = locale;
	_timeFormatter.dateFormat = use12Hour ? @"h:mm" : @"HH:mm";
	_dateFormatter = [NSDateFormatter new];
	_dateFormatter.locale = locale;
	[_dateFormatter setLocalizedDateFormatFromTemplate:@"EEEEdMMMM"];

	
	_date = [self labelWithFont:[UIFont systemFontOfSize:19 weight:UIFontWeightRegular] white:0.72];
	_time = [self labelWithFont:[UIFont monospacedDigitSystemFontOfSize:86 weight:UIFontWeightThin] white:0.92];
	_battery = [self labelWithFont:[UIFont monospacedDigitSystemFontOfSize:16 weight:UIFontWeightRegular] white:0.62];
	_batteryIcon = [self iconWithWhite:0.62];
	_boltIcon = [self iconWithWhite:0.62];
	_boltIcon.image = [self symbol:@"bolt.fill" size:12];

	UIStackView *batteryRow = [[UIStackView alloc] initWithArrangedSubviews:@[_batteryIcon, _battery, _boltIcon]];
	batteryRow.axis = UILayoutConstraintAxisHorizontal;
	batteryRow.alignment = UIStackViewAlignmentCenter;
	batteryRow.spacing = 6;

	_stack = [[UIStackView alloc] initWithArrangedSubviews:@[_date, _time, batteryRow]];
	_stack.axis = UILayoutConstraintAxisVertical;
	_stack.alignment = UIStackViewAlignmentCenter;
	_stack.spacing = 2;
	_stack.translatesAutoresizingMaskIntoConstraints = NO;
	[self addSubview:_stack];
	[NSLayoutConstraint activateConstraints:@[
		[_stack.centerXAnchor constraintEqualToAnchor:self.centerXAnchor],
		[_stack.centerYAnchor constraintEqualToAnchor:self.topAnchor constant:frame.size.height * 0.34]
	]];
	return self;
}

- (UILabel *)labelWithFont:(UIFont *)font white:(CGFloat)white {
	UILabel *label = [UILabel new];
	label.font = font;
	label.textColor = [UIColor colorWithWhite:white alpha:1.0];
	label.textAlignment = NSTextAlignmentCenter;
	return label;
}

- (UIImageView *)iconWithWhite:(CGFloat)white {
	UIImageView *view = [UIImageView new];
	view.tintColor = [UIColor colorWithWhite:white alpha:1.0];
	return view;
}

- (UIImage *)symbol:(NSString *)name size:(CGFloat)size {
	UIImageSymbolConfiguration *config = [UIImageSymbolConfiguration configurationWithPointSize:size weight:UIImageSymbolWeightLight];
	return [UIImage systemImageNamed:name withConfiguration:config];
}

- (void)setText:(NSString *)text forLabel:(UILabel *)label {
	if (![label.text isEqualToString:text]) label.text = text;
}

- (void)refresh {
	NSDate *now = [NSDate date];
	[self setText:[_timeFormatter stringFromDate:now] forLabel:_time];
	[self setText:[_dateFormatter stringFromDate:now] forLabel:_date];

	float level = [UIDevice currentDevice].batteryLevel;
	NSInteger percent = level < 0.0f ? -1 : lroundf(level * 100.0f);
	NSString *text = percent < 0 ? @"" : [NSString stringWithFormat:@"%ld%%", (long)percent];
	if (![_battery.text isEqualToString:text]) {
		_battery.text = text;
		NSString *symbol = percent > 87 ? @"battery.100" : percent > 62 ? @"battery.75" : percent > 37 ? @"battery.50" : percent > 10 ? @"battery.25" : @"battery.0";
		_batteryIcon.image = [self symbol:symbol size:17];
	}
	BOOL charging = AODIsCharging();
	if (_boltIcon.hidden == charging) _boltIcon.hidden = !charging;
}


- (void)shift {
	[self layoutIfNeeded];
	CGFloat scale = [UIScreen mainScreen].scale;
	UIEdgeInsets safe = self.safeAreaInsets;
	CGSize size = _stack.bounds.size;
	CGFloat roomX = (self.bounds.size.width - size.width) / 2.0 - 8.0;
	CGFloat roomY = _stack.center.y - size.height / 2.0 - safe.top - 8.0;
	NSInteger rangeX = MAX(1, MIN((NSInteger)lroundf(P.shiftRange), (NSInteger)(roomX * scale)));
	NSInteger rangeY = MAX(1, MIN((NSInteger)lroundf(P.shiftRange), (NSInteger)(roomY * scale)));

	NSInteger dx = 0, dy = 0;
	do {
		dx = (NSInteger)arc4random_uniform((uint32_t)(2 * rangeX + 1)) - rangeX;
		dy = (NSInteger)arc4random_uniform((uint32_t)(2 * rangeY + 1)) - rangeY;
	} while (dx == _dx && dy == _dy);
	_dx = dx;
	_dy = dy;
	_stack.transform = CGAffineTransformMakeTranslation(dx / scale, dy / scale);
}

- (void)resetShift {
	_dx = _dy = 0;
	_stack.transform = CGAffineTransformIdentity;
}

@end

@interface AODViewController : UIViewController
@end

@implementation AODViewController
- (BOOL)_canShowWhileLocked { return YES; }
- (BOOL)prefersStatusBarHidden { return YES; }
- (BOOL)shouldAutorotate { return NO; }
- (UIInterfaceOrientationMask)supportedInterfaceOrientations { return UIInterfaceOrientationMaskPortrait; }
@end



@interface AODWindow : UIWindow
@end

@implementation AODWindow
+ (BOOL)_isSecure { return YES; }
- (BOOL)_shouldCreateContextAsSecure { return YES; }
- (BOOL)_canBecomeKeyWindow { return NO; }
- (BOOL)_canAffectStatusBarAppearance { return NO; }
- (BOOL)_ignoresHitTest { return YES; }
@end

#pragma mark - Màn hình khóa thật trên nền đen (kiểu Giống Apple)

static const CGFloat kBlackLevel = 99999.0;   
static const CGFloat kCoverLevel = 100000.0;  
static const CGFloat kClockZoom = 0.97;        
static const CFTimeInterval kSinkTime = 0.5;   
static const CFTimeInterval kFrontTime = 0.2;  
static const CFTimeInterval kClockTime = 0.2;  

static NSString *const kHide = @"aodx.hide", *const kShow = @"aodx.show", *const kZoom = @"aodx.zoom";

static CABasicAnimation *AODAnimation(NSString *keyPath, id from, id to, CFTimeInterval duration) {
	CABasicAnimation *animation = [CABasicAnimation animationWithKeyPath:keyPath];
	animation.fromValue = from;
	animation.toValue = to;
	animation.duration = MAX(duration, 0.001);
	animation.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut];
	return animation;
}



static void AODHold(CALayer *layer, NSString *key, NSString *keyPath, id from, id to, CFTimeInterval duration) {
	CABasicAnimation *animation = AODAnimation(keyPath, from, to, duration);
	animation.fillMode = kCAFillModeForwards;
	animation.removedOnCompletion = NO;
	[layer addAnimation:animation forKey:key];
}

static void AODRelease(CALayer *layer, NSString *key, NSString *keyPath, CFTimeInterval duration) {
	if (![layer animationForKey:key]) return;
	id from = [(layer.presentationLayer ?: layer) valueForKeyPath:keyPath];
	[layer removeAnimationForKey:key];
	if (duration > 0.0) [layer addAnimation:AODAnimation(keyPath, from, nil, duration) forKey:key];
}


static id AODPart(id owner, SEL getter, const char *ivar, Class expected) {
	id part = nil;
	if ([owner respondsToSelector:getter]) part = ((id (*)(id, SEL))[owner methodForSelector:getter])(owner, getter);
	if (!part) part = AODObjectIvar(owner, ivar);
	return [part isKindOfClass:expected] ? part : nil;
}


static UIViewController *AODCoverSheet(void) {
	Class cls = objc_getClass("SBLockScreenManager");
	id manager = [cls respondsToSelector:@selector(sharedInstance)] ? [cls sharedInstance] : nil;
	UIViewController *cover = AODPart(manager, @selector(coverSheetViewController), "_coverSheetViewController", [UIViewController class]);
	if (cover) return cover;
	id environment = AODPart(manager, @selector(lockScreenEnvironment), "_lockScreenEnvironment", [NSObject class]);
	return AODPart(environment, @selector(rootViewController), "_rootViewController", [UIViewController class]);
}


static UIView *AODClockView(void) {
	UIViewController *cover = AODCoverSheet();
	UIView *clock = AODPart(cover, @selector(dateView), "_dateView", [UIView class]);
	return clock ?: AODPart(cover.viewIfLoaded, @selector(dateView), "_dateView", [UIView class]);
}

static UIViewController *AODClockDisplay(void) {
	return AODPart(AODClockView(), @selector(prominentDisplayViewController), "_prominentDisplayViewController", [UIViewController class]);
}

#pragma mark - Widget của màn hình khóa




static BOOL gKeepWidgets = NO;
static BOOL gAdjustingWidgets = NO;  
static const void *kWidgetsWantedOff = &kWidgetsWantedOff;


static BOOL AODWidgetsShouldTurnOff(id container, BOOL off) {
	if (!gAdjustingWidgets) objc_setAssociatedObject(container, kWidgetsWantedOff, @(off), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
	return off && !gKeepWidgets;
}


static NSArray<CSComplicationContainerViewController *> *AODWidgetContainers(void) {
	Class cls = objc_getClass("CSComplicationContainerViewController");
	NSMutableArray *containers = [NSMutableArray array];
	if (!cls || ![cls instancesRespondToSelector:@selector(setScreenOff:)]) return containers;
	const char *names[] = { "_complicationContainerViewController", "_inlineComplicationContainerViewController", "_landscapeInlineComplicationContainerViewController" };
	UIViewController *cover = AODCoverSheet();
	for (size_t i = 0; i < sizeof(names) / sizeof(names[0]); i++) {
		id container = AODObjectIvar(cover, names[i]);
		if ([container isKindOfClass:cls]) [containers addObject:container];
	}
	return containers;
}

static void AODTurnWidgets(BOOL off) {
	gAdjustingWidgets = YES;
	for (CSComplicationContainerViewController *container in AODWidgetContainers()) {
		BOOL *isOff = AODBoolIvar(container, "_screenOff");
		if (!isOff || *isOff == off) continue;
		
		if (off && ![objc_getAssociatedObject(container, kWidgetsWantedOff) boolValue]) continue;
		if (!off) objc_setAssociatedObject(container, kWidgetsWantedOff, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
		[container setScreenOff:off];
		AODLog(@"widget: %@", off ? @"trả về trạng thái tắt" : @"bật lại nội dung");
	}
	gAdjustingWidgets = NO;
}

@interface AODStage : NSObject
@property (nonatomic, readonly) BOOL raised;
- (void)keepWidgets;
- (void)restWidgets;
- (BOOL)raiseFromLockScreen:(BOOL)fromLockScreen;
- (void)hold;
- (void)updateClock;
- (void)shift;
- (void)hideUntilRaised;
- (void)stopWaiting;
- (void)stepBack;
- (void)lowerForWake;
- (void)lowerSilently;
- (void)recordLayout;
- (NSString *)layoutDescription;
@end

@implementation AODStage {
	__weak UIWindow *_coverWindow;
	CGFloat _originalLevel;
	NSHashTable<CALayer *> *_hiddenLayers, *_shownLayers;
	NSHashTable<UIView *> *_unhiddenViews;
	BOOL _lowering, _waiting;
	CADisplayLink *_wakeLink;
	CFTimeInterval _wakeStart;
	NSUInteger _generation;
	NSInteger _dx, _dy;
	NSString *_lastLayout;
}

- (instancetype)init {
	if (!(self = [super init])) return nil;
	_hiddenLayers = [NSHashTable weakObjectsHashTable];
	_shownLayers = [NSHashTable weakObjectsHashTable];
	_unhiddenViews = [NSHashTable weakObjectsHashTable];
	return self;
}

#pragma mark Widget

- (void)keepWidgets {
	gKeepWidgets = YES;
	AODTurnWidgets(NO);
}


- (void)restWidgets {
	if (!gKeepWidgets) return;
	gKeepWidgets = NO;
	AODTurnWidgets(YES);
}

#pragma mark Đưa lên


- (void)hideUntilRaised {
	UIWindow *window = AODCoverSheet().viewIfLoaded.window;
	if (_raised || !window) return;
	_coverWindow = window;
	_waiting = YES;
	AODHold(window.layer, kShow, @"opacity", @0, @0, 0.0);
}

- (void)stopWaiting {
	if (!_waiting) return;
	_waiting = NO;
	if (!_raised) [_coverWindow.layer removeAnimationForKey:kShow];
}


- (void)stepBack {
	CALayer *layer = _coverWindow.layer;
	if (_raised && ![layer animationForKey:kZoom]) AODHold(layer, kZoom, @"transform.scale", @1, @(kClockZoom), kSinkTime);
}


- (BOOL)raiseFromLockScreen:(BOOL)fromLockScreen {
	[self finishLowering];
	if (_raised) return YES;
	UIWindow *window = AODCoverSheet().viewIfLoaded.window;
	if (!window || window.hidden || !self.viewsToKeep.count) return NO;

	[self stopWaiting];
	_raised = YES;
	_coverWindow = window;
	_originalLevel = window.windowLevel;
	[self keepWidgets];
	_dx = _dy = 0;
	[self updateClock];
	[self holdWithFade:fromLockScreen ? 0.25 : 0.0];

	
	if (fromLockScreen) AODHold(window.layer, kShow, @"opacity", @1, @1, 0.0);
	else AODHold(window.layer, kShow, @"opacity", @0, @1, kClockTime);
	window.windowLevel = kCoverLevel;
	return YES;
}




- (UIView *)wholeEffectAround:(UIView *)view {
	Class vibrancy = objc_getClass("BSUIVibrancyEffectView");
	UIView *stop = AODCoverSheet().viewIfLoaded, *whole = view;
	for (UIView *parent = view.superview; parent && parent != stop; parent = parent.superview) {
		if ((vibrancy && [parent isKindOfClass:vibrancy]) || [parent isKindOfClass:[UIVisualEffectView class]]) whole = parent;
	}
	return whole;
}


- (NSArray<UIView *> *)viewsToKeep {
	UIViewController *cover = AODCoverSheet();
	UIWindow *window = cover.viewIfLoaded.window;
	NSMutableArray<UIView *> *views = [NSMutableArray array];
	void (^keep)(UIView *) = ^(UIView *view) {
		if (view && window && view.window == window && ![views containsObject:view]) [views addObject:view];
	};
	keep(AODClockView());
	if (!views.count) return views;
	UIViewController *widgets = AODPart(cover, @selector(complicationContainerViewController), "_complicationContainerViewController", [UIViewController class]);
	keep([self wholeEffectAround:widgets.viewIfLoaded]);
	if (P.notifications) {
		UIViewController *list = AODPart(cover, @selector(mainPageContentViewController), "_mainPageContentViewController", [UIViewController class]);
		keep(list.viewIfLoaded);
	}
	return views;
}

#pragma mark Giữ nguyên



- (void)hold {
	UIWindow *window = _coverWindow;
	if (!_raised || !window) return;
	if (gKeepWidgets) AODTurnWidgets(NO);
	if (window.windowLevel != kCoverLevel) {
		AODLog(@"iOS đổi mức cửa sổ màn hình khóa thành %.0f, đưa lên lại", window.windowLevel);
		_originalLevel = window.windowLevel;
		window.windowLevel = kCoverLevel;
	}
	[self holdWithFade:0.0];
	[self keepVisible:window.layer];
}

- (void)holdWithFade:(CFTimeInterval)fade {
	UIWindow *window = _coverWindow;
	NSArray<UIView *> *kept = self.viewsToKeep;
	if (!window || !kept.count) return;

	NSMutableArray<CALayer *> *unwanted = [NSMutableArray array];
	[self collectBranchesIn:window without:kept into:unwanted];
	for (CALayer *layer in unwanted) {
		if ([layer animationForKey:kHide]) continue;
		CGFloat opacity = (layer.presentationLayer ?: layer).opacity;
		AODHold(layer, kHide, @"opacity", @(opacity), @0, fade);
		[_hiddenLayers addObject:layer];
	}
	for (UIView *view in kept) {
		for (UIView *parent = view; parent; parent = parent.superview) {
			if (parent.hidden) {
				parent.hidden = NO;
				[_unhiddenViews addObject:parent];
			}
			if (parent != window) [self keepVisible:parent.layer];
		}
	}

	
	UIView *display = AODClockDisplay().viewIfLoaded;
	UIView *timeView = AODPart(display, @selector(timeView), "_timeView", [UIView class]);
	if (timeView) [self keepVisible:timeView.layer];
	
	UIView *dateLine = AODPart(display, @selector(subtitleView), "_subtitleView", [UIView class]);
	BOOL replaced = AODObjectIvar(display, "_customSubtitleView") || AODObjectIvar(display, "_transientSubtitleView");
	if (dateLine && !replaced) [self keepVisible:dateLine.layer];
}



- (void)collectBranchesIn:(UIView *)parent without:(NSArray<UIView *> *)kept into:(NSMutableArray<CALayer *> *)unwanted {
	for (UIView *view in parent.subviews) {
		if ([kept containsObject:view]) continue;
		BOOL containsKept = NO;
		for (UIView *wanted in kept) {
			if ([wanted isDescendantOfView:view]) { containsKept = YES; break; }
		}
		if (containsKept) [self collectBranchesIn:view without:kept into:unwanted];
		else [unwanted addObject:view.layer];
	}
}


- (void)keepVisible:(CALayer *)layer {
	if ([layer animationForKey:kHide]) {
		[layer removeAnimationForKey:kHide];
		[_hiddenLayers removeObject:layer];
	}
	if ([layer.animationKeys.lastObject isEqualToString:kShow]) return;
	AODHold(layer, kShow, @"opacity", @1, @1, 0.0);
	[_shownLayers addObject:layer];
}


- (void)updateClock {
	NSDate *now = [NSDate date];
	id controller = AODPart(AODCoverSheet(), @selector(dateViewController), "_dateViewController", [UIViewController class]);
	if ([controller respondsToSelector:@selector(updateTimeNow)]) [controller updateTimeNow];
	id clock = AODClockView();
	if ([clock respondsToSelector:@selector(setDate:)]) [clock setDate:now];
	id display = AODClockDisplay();
	if ([display respondsToSelector:@selector(setDisplayDate:)]) [display setDisplayDate:now];
}


- (void)shift {
	if (!_raised) return;
	NSInteger range = MAX(1, (NSInteger)lroundf(P.shiftRange));
	NSInteger dx = 0, dy = 0;
	do {
		dx = (NSInteger)arc4random_uniform((uint32_t)(2 * range + 1)) - range;
		dy = (NSInteger)arc4random_uniform((uint32_t)(2 * range + 1)) - range;
	} while (dx == _dx && dy == _dy);
	_dx = dx;
	_dy = dy;
	CGFloat scale = [UIScreen mainScreen].scale;
	_coverWindow.layer.sublayerTransform = CATransform3DMakeTranslation(dx / scale, dy / scale, 0.0);
}

#pragma mark Trả lại


- (void)lowerForWake {
	gKeepWidgets = NO;  
	[self stopWaiting];
	if (!_raised) return;
	_raised = NO;
	_lowering = YES;
	[self updateClock];
	for (CALayer *layer in _hiddenLayers.allObjects) AODRelease(layer, kHide, @"opacity", 0.25);
	[_hiddenLayers removeAllObjects];
	AODRelease(_coverWindow.layer, kZoom, @"transform.scale", 0.35);

	CALayer *root = _coverWindow.layer;
	if (_dx || _dy) {
		id from = [root valueForKeyPath:@"sublayerTransform"];
		root.sublayerTransform = CATransform3DIdentity;
		[root addAnimation:AODAnimation(@"sublayerTransform", from, nil, 0.2) forKey:@"aodx.shift"];
	}

	_wakeStart = CACurrentMediaTime();
	_wakeLink = [CADisplayLink displayLinkWithTarget:self selector:@selector(wakeTick)];
	[_wakeLink addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
	NSUInteger generation = _generation;
	dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.8 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
		if (self->_generation == generation) [self finishLowering];
	});
}



- (void)wakeTick {
	CFTimeInterval elapsed = CACurrentMediaTime() - _wakeStart;
	if (elapsed >= 0.6) return [self finishLowering];
	if (elapsed >= 0.3) [self restoreLevel];
	for (CALayer *layer in _shownLayers.allObjects) [self keepVisible:layer];
}

- (void)finishLowering {
	if (!_lowering) return;
	_lowering = NO;
	_generation++;
	[self restoreLevel];
	[self releaseShownLayers];
	[_unhiddenViews removeAllObjects];
}


- (void)lowerSilently {
	[self finishLowering];
	[self stopWaiting];
	[self restWidgets];
	if (!_raised) return;
	_raised = NO;
	for (CALayer *layer in _hiddenLayers.allObjects) [layer removeAnimationForKey:kHide];
	[_hiddenLayers removeAllObjects];
	[self releaseShownLayers];
	for (UIView *view in _unhiddenViews.allObjects) view.hidden = YES;
	[_unhiddenViews removeAllObjects];
	[_coverWindow.layer removeAnimationForKey:kZoom];
	_coverWindow.layer.sublayerTransform = CATransform3DIdentity;
	[self restoreLevel];
}

- (void)releaseShownLayers {
	[_wakeLink invalidate];
	_wakeLink = nil;
	for (CALayer *layer in _shownLayers.allObjects) [layer removeAnimationForKey:kShow];
	[_shownLayers removeAllObjects];
	[_coverWindow.layer removeAnimationForKey:kShow];
}

- (void)restoreLevel {
	UIWindow *window = _coverWindow;
	if (window.windowLevel == kCoverLevel) window.windowLevel = _originalLevel;
}

#pragma mark Chẩn đoán


- (void)recordLayout {
	NSMutableArray<NSString *> *lines = [NSMutableArray array];
	if ([UIWindow respondsToSelector:@selector(allWindowsIncludingInternalWindows:onlyVisibleWindows:)]) {
		for (UIWindow *window in [UIWindow allWindowsIncludingInternalWindows:YES onlyVisibleWindows:YES]) {
			[lines addObject:[NSString stringWithFormat:@"cửa sổ %@ mức %.0f mờ %.2f", [window class], window.windowLevel, window.alpha]];
		}
	}
	if (_coverWindow) [self describe:_coverWindow depth:0 into:lines];
	_lastLayout = [lines componentsJoinedByString:@"\n"];
}

- (void)describe:(UIView *)view depth:(NSInteger)depth into:(NSMutableArray<NSString *> *)lines {
	if (depth > 14 || lines.count >= 170) return;
	BOOL hiddenByTweak = [view.layer animationForKey:kHide] != nil;
	BOOL shownByTweak = [view.layer animationForKey:kShow] != nil;
	CGRect frame = view.frame;
	NSString *indent = [@"" stringByPaddingToLength:(NSUInteger)depth withString:@" " startingAtIndex:0];
	[lines addObject:[NSString stringWithFormat:@"%@%@ %.2f%@%@ (%.0f,%.0f %.0fx%.0f)", indent, [view class], view.alpha,
		view.hidden ? @" hidden" : @"", hiddenByTweak ? @" [ẩn]" : shownByTweak ? @" [giữ]" : @"",
		frame.origin.x, frame.origin.y, frame.size.width, frame.size.height]];
	if (hiddenByTweak) return;
	for (UIView *subview in view.subviews) [self describe:subview depth:depth + 1 into:lines];
}

- (NSString *)layoutDescription {
	if (_raised) [self recordLayout];
	return _lastLayout ?: @"(chưa có)";
}

@end

#pragma mark - Bộ điều phối

typedef NS_ENUM(NSInteger, AODState) {
	AODStateIdle = 0,  
	AODStatePending,   
	AODStateShowing,   
	AODStateCovered,   
	AODStateClosing    
};

static BOOL gProximityGuardInstalled = NO;
static NSString *AODInstallBacklightHooks(void);
static BOOL AODInstallWidgetHook(void);

@interface AODManager : NSObject
@property (nonatomic, readonly) AODState state;
@property (nonatomic, readonly) BOOL ownsProximity;
+ (instancetype)shared;
- (void)start;
- (void)checkWake;
- (void)displayModeChanged;
- (void)preferencesChanged;
- (void)sendReport;
- (void)copyLog;
@end


static void AODDisplayModeChanged(long long mode, double duration) {
	if (!gKeepPanelLit) return;
	AODLog(@"iOS đổi chế độ tấm nền -> %lld trong %.2fs: giữ mức AOD", mode, duration);
	AODReclaimPanel(gPanelFactor > 0.5f ? 0.03f : 0.4f);
	dispatch_async(dispatch_get_main_queue(), ^{
		[[AODManager shared] displayModeChanged];
	});
}

@implementation AODManager {
	AODWindow *_window;        
	AODFaceView *_face;        
	AODStage *_stage;          
	NSTimer *_clockTimer, *_sensorTimer, *_stopTimer, *_napTimer;
	NSUInteger _session;       
	NSUInteger _attempts;
	NSUInteger _relights;      
	CFAbsoluteTime _relitAt;   
	CFAbsoluteTime _turningOffSince;  
	BOOL _touchedPanel;        
	BOOL _seamless;            
	BOOL _sinkPending;         
	CFAbsoluteTime _clockAt;   
	AODWindow *_front;         
	NSHashTable<CALayer *> *_frontLayers;
	BOOL _nativeAOD;           
	uint32_t _powerAssertion;
	BOOL _holdingPower;
	CFAbsoluteTime _lastShift;
	CFAbsoluteTime _lockedAt;  
	int _blankToken, _lockToken;

	CMMotionManager *_motion;
	SBPocketStateMonitor *_pocketMonitor;
	SBProximitySensorManager *_proximity;
	NSUInteger _coveredSamples;
}

+ (instancetype)shared {
	static AODManager *instance;
	static dispatch_once_t once;
	dispatch_once(&once, ^{ instance = [AODManager new]; });
	return instance;
}

- (BOOL)ownsProximity {
	return _proximity != nil;
}

- (void)onMain:(dispatch_block_t)work {
	if ([NSThread isMainThread]) work();
	else dispatch_async(dispatch_get_main_queue(), work);
}


- (void)after:(NSTimeInterval)delay run:(dispatch_block_t)work {
	NSUInteger session = _session;
	dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delay * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
		if (self->_session == session) work();
	});
}


- (BOOL)systemIsOn {
	if (_turningOffSince > 0 && CFAbsoluteTimeGetCurrent() - _turningOffSince < 3.0) return NO;
	return AODScreenIsOn();
}

#pragma mark Khởi động

- (void)start {
	AODResolveSymbols();
	AODLoadPreferences();
	[UIDevice currentDevice].batteryMonitoringEnabled = YES;
	_stage = [AODStage new];
	NSString *hooks = AODInstallBacklightHooks();
	_seamless = [hooks isEqualToString:@"1/1"];
	BOOL widgets = AODInstallWidgetHook();

	SBBacklightController *backlight = AODBacklight();
	BOOL observing = [backlight respondsToSelector:@selector(addObserver:)];
	if (observing) [backlight addObserver:self];

	
	__weak AODManager *weakSelf = self;
	notify_register_dispatch("com.apple.springboard.hasBlankedScreen", &_blankToken, dispatch_get_main_queue(), ^(int token) {
		uint64_t blanked = 0;
		notify_get_state(token, &blanked);
		if (blanked) [weakSelf screenTurnedOff];
		else [weakSelf checkWake];
	});

	notify_register_dispatch("com.apple.springboard.lockstate", &_lockToken, dispatch_get_main_queue(), ^(int token) {
		[weakSelf lockStateChanged:token];
	});
	[self lockStateChanged:_lockToken];

	NSNotificationCenter *center = [NSNotificationCenter defaultCenter];
	[center addObserver:self selector:@selector(batteryChanged) name:UIDeviceBatteryLevelDidChangeNotification object:nil];
	[center addObserver:self selector:@selector(batteryChanged) name:UIDeviceBatteryStateDidChangeNotification object:nil];

	AODLog(@"khởi động: backlight=%d quan sát=%d tấm nền=%d hook=%@ widget=%d", backlight != nil, observing, AODPanelAvailable(), hooks, widgets);
}

#pragma mark iOS báo màn hình bật/tắt

- (void)backlightController:(id)controller willTransitionToBacklightState:(long long)state source:(long long)source {
	[self onMain:^{
		if (AODStateIsOn(state)) [self screenTurnedOn];
		else if (AODStateIsNativeAOD(state)) [self nativeAODStarted];
		else [self screenWillTurnOff];
	}];
}

- (void)backlightController:(id)controller didTransitionToBacklightState:(long long)state source:(long long)source {
	[self onMain:^{
		AODLog(@"iOS: màn hình -> %lld (nguồn %lld)", state, source);
		self->_turningOffSince = 0;
		if (AODStateIsOn(state)) [self screenTurnedOn];
		else if (AODStateIsNativeAOD(state)) [self nativeAODStarted];
		else [self screenTurnedOff];
	}];
}



- (void)nativeAODStarted {
	if (!_nativeAOD) AODLog(@"AOD gốc của Apple đang chạy: nhường");
	_nativeAOD = YES;
	if (_state != AODStateIdle) [self removeOverlay];
}


- (void)checkWake {
	if (_state == AODStateIdle && !_touchedPanel) return;
	[self after:0.1 run:^{
		if (AODScreenIsOn()) [self screenTurnedOn];
	}];
}



- (void)displayModeChanged {
	[self reclaimPanelForAWhile];
	[self after:0.1 run:^{
		if ([self systemIsOn]) [self screenTurnedOn];
	}];
	for (NSNumber *delay in @[@0.5, @1.2]) {
		[self after:delay.doubleValue run:^{
			if (self->_state == AODStateShowing) [self->_stage hold];
		}];
	}
}

- (NSString *)reasonToStayOff {
	if (!P.enabled) return @"đã tắt trong Cài đặt";
	if (_nativeAOD) return @"AOD gốc của Apple đang lo phần này";
	if (!AODPanelAvailable()) return @"không điều khiển được tấm nền";
	if (AODCallIsActive()) return @"đang có cuộc gọi";
	if (AODBatteryIsTooLow()) return @"pin dưới 20%";
	return nil;
}

- (void)lockStateChanged:(int)token {
	uint64_t locked = 0;
	notify_get_state(token, &locked);
	if (!locked) _lockedAt = 0;
	else if (_lockedAt == 0) _lockedAt = CFAbsoluteTimeGetCurrent();
}



- (BOOL)wasOnLockScreen {
	return AODDeviceIsLocked() && _lockedAt > 0 && CFAbsoluteTimeGetCurrent() - _lockedAt > 0.4;
}


- (void)screenWillTurnOff {
	if (_state != AODStateIdle) return;
	_session++;  
	if ([self reasonToStayOff]) return;
	if (Sys.objectNear && Sys.objectNear()) return;  
	_turningOffSince = CFAbsoluteTimeGetCurrent();
	[self enterPending];
	if (P.style == AODStyleApple) [_stage keepWidgets];  

	if (P.style == AODStyleApple && _seamless && ![self wasOnLockScreen]) {
		
		_sinkPending = YES;
		gPanelFactor = MAX(AODPanelFactor(), Sys.getFactor ? Sys.getFactor() : 1.0f);  
		[self keepPanelLit];
		[self showBlackWindowWithFade:-1.0];
		[self fadeFrontAway];
		[_stage hideUntilRaised];
		[self after:kFrontTime * 0.6 run:^{ [self revealClock]; }];
		[self after:0.8 run:^{ [self sink]; }];
	} else {
		
		[self keepPanelLit];
		[self showBlackWindowWithFade:kSinkTime];
		if (P.style == AODStyleApple && [self wasOnLockScreen] && [_stage raiseFromLockScreen:YES]) [_stage stepBack];
	}
	[self reclaimPanelForAWhile];
	[self after:0.35 run:^{ [self tryToShow]; }];
}

#pragma mark Khóa máy từ Màn hình chính hoặc từ trong ứng dụng

- (NSArray<UIWindow *> *)frontWindows {
	NSMutableArray *front = [NSMutableArray array];
	if (![UIWindow respondsToSelector:@selector(allWindowsIncludingInternalWindows:onlyVisibleWindows:)]) return front;
	UIWindow *lockScreen = AODCoverSheet().viewIfLoaded.window;
	for (UIWindow *window in [UIWindow allWindowsIncludingInternalWindows:YES onlyVisibleWindows:YES]) {
		if (window == lockScreen || [window isKindOfClass:[AODWindow class]] || [NSStringFromClass([window class]) containsString:@"Wallpaper"]) continue;
		[front addObject:window];
	}
	return front;
}




- (void)fadeFrontAway {
	_frontLayers = [NSHashTable weakObjectsHashTable];
	CGRect bounds = [UIScreen mainScreen].bounds;
	UIView *copy = [[UIScreen mainScreen] snapshotViewAfterScreenUpdates:NO];
	if (copy && fabs(copy.bounds.size.width - bounds.size.width) < 1.0 && fabs(copy.bounds.size.height - bounds.size.height) < 1.0) {
		AODWindow *front = [self windowWithColor:[UIColor clearColor] level:kBlackLevel - 1.0];
		copy.frame = bounds;
		[front.rootViewController.view addSubview:copy];
		front.hidden = NO;
		_front = front;
		[UIView animateWithDuration:kFrontTime animations:^{ copy.alpha = 0.0; } completion:^(BOOL finished) {
			front.hidden = YES;
			if (self->_front == front) self->_front = nil;
		}];
	}
	for (UIWindow *window in [self frontWindows]) {
		AODHold(window.layer, @"aodx.front", @"opacity", @(window.layer.opacity), @0, kFrontTime);
		[_frontLayers addObject:window.layer];
	}
}


- (void)restoreFront {
	for (CALayer *layer in _frontLayers.allObjects) [layer removeAnimationForKey:@"aodx.front"];
	_frontLayers = nil;
	_front.hidden = YES;
	_front = nil;
	_sinkPending = NO;
	[_stage stopWaiting];
}


- (void)revealClock {
	if (_state != AODStatePending || _stage.raised) return;
	if (AODDeviceIsLocked() && [_stage raiseFromLockScreen:NO]) {
		_clockAt = CFAbsoluteTimeGetCurrent();
		AODLog(@"khóa từ ngoài màn hình khóa: đồng hồ hiện sau %.2fs", _clockAt - _turningOffSince);
		return;
	}
	[self after:0.03 run:^{ [self revealClock]; }];
}


- (void)sink {
	if (!_sinkPending) return;
	_sinkPending = NO;
	[self keepPanelLit];
	AODReclaimPanel(kSinkTime);
	[_stage stepBack];
	AODWindow *window = _window;
	[UIView animateWithDuration:kSinkTime animations:^{ window.alpha = 1.0; } completion:^(BOOL finished) {
		if (self->_window == window) [self restoreFront];
	}];
}

#pragma mark iOS đã tắt hoặc bật xong

- (void)screenTurnedOff {
	if (_state == AODStateShowing) {
		
		[self lightPanelWithFade:0.3f];
		[self after:1.2 run:^{ [self verifyPanel]; }];
	} else if (_state == AODStatePending && gKeepPanelLit) {
		
		[self lightPanelWithFade:0.2f];
	} else if (_state == AODStateIdle) {
		NSString *reason = [self reasonToStayOff];
		if (reason) {
			AODLog(@"không hiện AOD: %@", reason);
			if (Sys.setBlanked && !_nativeAOD && !AODScreenIsOn()) Sys.setBlanked(true);  
			return;
		}
		[self enterPending];
		[self after:0.35 run:^{ [self tryToShow]; }];
	}
}

- (void)enterPending {
	_state = AODStatePending;
	_session++;
	_attempts = 0;
	_relights = 0;
	[self holdPower];
}

- (void)screenTurnedOn {
	_turningOffSince = 0;
	_nativeAOD = NO;
	if (_state != AODStateIdle) [self removeOverlay];
	if (!_touchedPanel) return;
	_touchedPanel = NO;

	
	
	[self after:0.35 run:^{
		if (!AODScreenIsOn() || !AODPanelIsDim() || fabsf(Sys.getFactor() - gPanelFactor) > 0.02f) return;
		AODLog(@"nâng sáng thay iOS");
		AODPanelOn(1.0f, 0.2f);
	}];

	
	
	[self after:1.0 run:^{
		if (!AODScreenIsOn()) {
			
			if (self->_state == AODStateIdle) [self screenTurnedOff];
			return;
		}
		if (!AODPanelIsDim()) return Sys.setBlanked(false);
		[self after:0.6 run:^{
			if (!AODScreenIsOn() || !AODPanelIsDim()) return;
			AODLog(@"cứu hộ: tấm nền mới sáng %.2f, đưa về 1.0", Sys.getFactor());
			AODPanelOn(1.0f, 0.2f);
		}];
	}];
}

#pragma mark Hiện / ẩn AOD

- (void)tryToShow {
	if (_state != AODStatePending) return;
	BOOL screenIsOn = AODScreenIsOn();
	if (screenIsOn && !gKeepPanelLit) return [self cancelPending:@"màn hình đã bật lại"];

	
	BOOL ready = !screenIsOn && AODDeviceIsLocked();
	if (ready && P.style == AODStyleApple && !_stage.raised && _attempts < 14) ready = [_stage raiseFromLockScreen:NO];
	if (!ready) {
		if (++_attempts < 24) return [self after:0.1 run:^{ [self tryToShow]; }];
		if (screenIsOn) {
			AODLog(@"iOS không tắt màn hình nữa");
			return [self screenTurnedOn];
		}
		return [self cancelPending:@"máy chưa khóa"];
	}
	NSString *reason = [self reasonToStayOff];
	if (reason) return [self cancelPending:reason];
	[self show];
}

- (void)cancelPending:(NSString *)reason {
	if (gKeepPanelLit) return [self stop:reason];
	AODLog(@"không hiện AOD: %@", reason);
	_state = AODStateIdle;
	_session++;
	[self restoreFront];
	[_stage lowerSilently];
	[self releasePower];
}

- (void)show {
	BOOL panelIsLit = gKeepPanelLit;
	_state = AODStateShowing;
	_session++;
	_relights = 0;
	if (!_window) [self showBlackWindowWithFade:0.0];
	if (!_stage.raised) [self showFaceAnimated:panelIsLit];
	[self refreshContent];
	_lastShift = CFAbsoluteTimeGetCurrent();
	if (P.pixelShift) [self shiftContent];
	[CATransaction flush];

	if (_sinkPending) {
		
		NSTimeInterval left = _stage.raised ? MAX(0.0, _clockAt + kClockTime + 0.08 - CFAbsoluteTimeGetCurrent()) : 0.0;
		[self after:left run:^{ [self sink]; }];
	} else {
		[_stage stepBack];
	}
	[self keepPanelLit];
	if (panelIsLit) AODReclaimPanel(0.3f);
	else [self after:0.12 run:^{ [self lightPanelWithFade:0.6f]; }];  
	[self after:0.5 run:^{ [self->_stage hold]; }];
	[self after:1.2 run:^{
		[self sink];
		[self->_stage hold];
		[self->_stage recordLayout];
		[self verifyPanel];
	}];

	[self scheduleClock];
	[self startSensors];
	if (P.duration > 0) {
		_stopTimer = [NSTimer scheduledTimerWithTimeInterval:P.duration target:self selector:@selector(durationElapsed) userInfo:nil repeats:NO];
	}
	AODLog(@"hiện AOD: %@, %@, hệ số sáng %.3f, thời lượng %lds", _stage.raised ? @"màn hình khóa thật" : @"đồng hồ tối giản",
		panelIsLit ? @"liền mạch" : @"bật lại sau khi tắt", gPanelFactor, (long)P.duration);
}

- (AODWindow *)windowWithColor:(UIColor *)color level:(CGFloat)level {
	UIScreen *screen = [UIScreen mainScreen];
	UIWindowScene *scene = nil;
	Class systemScene = objc_getClass("SBWindowScene");
	for (UIScene *candidate in [UIApplication sharedApplication].connectedScenes) {
		if (![candidate isKindOfClass:[UIWindowScene class]] || ((UIWindowScene *)candidate).screen != screen) continue;
		scene = (UIWindowScene *)candidate;
		if (systemScene && [candidate isKindOfClass:systemScene]) break;
	}
	AODWindow *window = scene ? [[AODWindow alloc] initWithWindowScene:scene] : [[AODWindow alloc] initWithFrame:screen.bounds];
	window.frame = screen.bounds;
	window.windowLevel = level;
	window.backgroundColor = color;
	window.userInteractionEnabled = NO;
	AODViewController *controller = [AODViewController new];
	controller.view.backgroundColor = color;
	window.rootViewController = controller;
	return window;
}


- (void)showBlackWindowWithFade:(NSTimeInterval)fade {
	AODWindow *window = [self windowWithColor:[UIColor blackColor] level:kBlackLevel];
	_window = window;
	window.alpha = fade == 0.0 ? 1.0 : 0.0;
	window.hidden = NO;
	if (fade > 0.0) [UIView animateWithDuration:fade animations:^{ window.alpha = 1.0; } completion:nil];
}

- (void)showFaceAnimated:(BOOL)animated {
	if (P.style == AODStyleApple) AODLog(@"chưa lấy được màn hình khóa thật, dùng đồng hồ tối giản");
	UIView *root = _window.rootViewController.view;
	AODFaceView *face = [[AODFaceView alloc] initWithFrame:[UIScreen mainScreen].bounds];
	face.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
	[root addSubview:face];
	_face = face;
	if (!animated) return;
	face.alpha = 0.0;
	[UIView animateWithDuration:0.3 animations:^{ face.alpha = 1.0; } completion:nil];
}

- (void)refreshContent {
	[_face refresh];
	if (!_stage.raised) return;
	[_stage updateClock];
	[_stage hold];
}

- (void)shiftContent {
	[_face shift];
	[_stage shift];
}


- (void)removeOverlay {
	BOOL visible = _state != AODStateCovered && gKeepPanelLit;
	gKeepPanelLit = NO;
	_state = AODStateIdle;
	_session++;
	[self stopTimers];
	[self stopSensors];
	AODWindow *window = _window;
	_window = nil;
	_face = nil;
	[self restoreFront];
	if (visible) {
		[UIView animateWithDuration:0.2 animations:^{
			window.alpha = 0.0;
		} completion:^(BOOL finished) {
			window.hidden = YES;
		}];
	} else {
		window.hidden = YES;
	}
	[_stage lowerForWake];
	[self releasePower];
	AODLog(@"trả lại màn hình khóa gốc");
}


- (void)stop:(NSString *)reason {
	if (_state == AODStateIdle || _state == AODStateClosing) return;
	if ([self systemIsOn]) return [self screenTurnedOn];
	if (_state == AODStatePending && !gKeepPanelLit) return [self cancelPending:reason];
	AODLog(@"tắt AOD: %@", reason);
	_state = AODStateClosing;
	[self stopTimers];
	[self stopSensors];
	[self holdPower];  
	[self darkenPanelThen:^{
		self->_state = AODStateIdle;
		self->_window.hidden = YES;
		self->_window = nil;
		self->_face = nil;
		[self restoreFront];
		[self->_stage lowerSilently];
		[self releasePower];
	}];
}

- (void)durationElapsed {
	[self stop:@"hết thời lượng"];
}

#pragma mark Tấm nền


- (void)keepPanelLit {
	_touchedPanel = YES;
	if (!_sinkPending) gPanelFactor = AODPanelFactor();  
	gKeepPanelLit = YES;
}



- (void)reclaimPanelForAWhile {
	NSArray *delays = _sinkPending ? @[@0.0, @0.02, @0.05, @0.1, @0.15, @0.2, @0.3] : @[@0.05, @0.15, @0.35];
	for (NSNumber *delay in delays) {
		dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delay.doubleValue * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
			AODReclaimPanel(self->_sinkPending ? 0.03f : 0.35f);  
		});
	}
}

- (void)lightPanelWithFade:(float)fade {
	if ([self systemIsOn]) return [self screenTurnedOn];
	[self keepPanelLit];
	AODPanelOn(gPanelFactor, fade);
}


- (void)darkenPanelThen:(dispatch_block_t)completion {
	_session++;
	_touchedPanel = YES;
	gKeepPanelLit = NO;
	AODSetPanelFactor(0.0f, 0.3f);
	[self after:0.45 run:^{
		if ([self systemIsOn]) return [self screenTurnedOn];
		Sys.setBlanked(true);
		if (completion) completion();
	}];
}



- (void)verifyPanel {
	if (_state != AODStateShowing) return;
	if ([self systemIsOn]) return [self screenTurnedOn];
	Sys.setBlanked(false);
	if (!Sys.getFactor) return;
	float factor = Sys.getFactor();
	AODLog(@"tấm nền: hệ số thực tế %.3f (mong muốn %.3f)", factor, gPanelFactor);
	if (factor > 0.0f || _relights >= 3) return;
	if (CFAbsoluteTimeGetCurrent() - _relitAt < 0.4) return;  
	_relitAt = CFAbsoluteTimeGetCurrent();
	if (++_relights >= 2 && Sys.setFactorSilently) {
		gUseSilentSetter = !gUseSilentSetter;
		AODLog(@"đổi sang hàm đặt độ sáng thứ %d", gUseSilentSetter ? 2 : 1);
	}
	[self lightPanelWithFade:0.0f];
	[self after:0.5 run:^{ [self verifyPanel]; }];
}

#pragma mark Đồng hồ và chống lưu ảnh


- (void)scheduleClock {
	CFAbsoluteTime now = CFAbsoluteTimeGetCurrent();
	CFAbsoluteTime next = (floor(now / 60.0) + 1.0) * 60.0;
	if (P.pixelShift) next = MIN(next, MAX(now + 1.0, _lastShift + P.shiftInterval));
	NSDate *fire = [NSDate dateWithTimeIntervalSinceReferenceDate:next + 0.05];
	[_clockTimer invalidate];
	_clockTimer = [[NSTimer alloc] initWithFireDate:fire interval:0 target:self selector:@selector(clockTick) userInfo:nil repeats:NO];
	_clockTimer.tolerance = 0.2;
	[[NSRunLoop mainRunLoop] addTimer:_clockTimer forMode:NSRunLoopCommonModes];
}

- (void)clockTick {
	if (_state != AODStateShowing && _state != AODStateCovered) return;
	if ([self systemIsOn]) return [self screenTurnedOn];
	if (_state == AODStateShowing) {
		[self refreshContent];
		CFAbsoluteTime now = CFAbsoluteTimeGetCurrent();
		if (P.pixelShift && now - _lastShift >= P.shiftInterval - 0.5) {
			_lastShift = now;
			[self shiftContent];
		}
		
		float wanted = AODPanelFactor();
		if (fabsf(wanted - gPanelFactor) > 0.1f * gPanelFactor || (Sys.getFactor && Sys.getFactor() <= 0.0f)) {
			[self lightPanelWithFade:1.0f];
		}
	}
	[self scheduleClock];
}

- (void)batteryChanged {
	if (_state != AODStateShowing && _state != AODStateCovered) return;
	if (AODBatteryIsTooLow()) [self stop:@"pin dưới 20%"];
	else [_face refresh];
}

#pragma mark Túi quần / úp mặt

- (void)startSensors {
	_coveredSamples = 0;
	if (!P.pocketMode) return;

	
	Class pocketManager = objc_getClass("CMPocketStateManager");
	Class pocketMonitor = objc_getClass("SBPocketStateMonitor");
	BOOL pocketAvailable = [pocketManager respondsToSelector:@selector(isPocketStateAvailable)] && [pocketManager isPocketStateAvailable];
	if (pocketAvailable && [pocketMonitor respondsToSelector:@selector(sharedInstance)]) {
		SBPocketStateMonitor *monitor = [pocketMonitor sharedInstance];
		if ([monitor respondsToSelector:@selector(addObserver:)] && [monitor respondsToSelector:@selector(removeObserver:)] && [monitor respondsToSelector:@selector(pocketState)]) {
			_pocketMonitor = monitor;
			[monitor addObserver:self];
		}
	}

	
	if (!_pocketMonitor) [self startProximity];

	
	_motion = [CMMotionManager new];
	if (_motion.accelerometerAvailable) {
		_motion.accelerometerUpdateInterval = 1.0;
		[_motion startAccelerometerUpdates];
	}

	_sensorTimer = [NSTimer scheduledTimerWithTimeInterval:1.0 target:self selector:@selector(sensorTick) userInfo:nil repeats:YES];
	_sensorTimer.tolerance = 0.2;
	AODLog(@"Pocket Mode: iOS=%d tiệm cận=%d gia tốc=%d", _pocketMonitor != nil, _proximity != nil, _motion.accelerometerActive);
}

- (void)stopSensors {
	[_sensorTimer invalidate];
	_sensorTimer = nil;
	[_motion stopAccelerometerUpdates];
	_motion = nil;
	[_pocketMonitor removeObserver:self];
	_pocketMonitor = nil;
	[self stopProximity];
}

- (void)pocketStateMonitor:(id)monitor pocketStateDidChangeFrom:(long long)oldState to:(long long)newState {
	dispatch_async(dispatch_get_main_queue(), ^{
		AODLog(@"trạng thái túi: %lld -> %lld", oldState, newState);
		[self sensorTick];
	});
}

- (void)sensorTick {
	if (_state != AODStateShowing && _state != AODStateCovered) return;
	if ([self systemIsOn]) return [self screenTurnedOn];

	BOOL pocket = NO, near = NO, faceDown = NO;
	if (_pocketMonitor) {
		long long state = [_pocketMonitor pocketState];
		pocket = Sys.pocketStateIsObscured ? Sys.pocketStateIsObscured(state) : (state >= 1 && state <= 3);
	}
	if (_proximity) near = [_proximity isObjectInProximity] || (Sys.objectNear && Sys.objectNear());
	CMAccelerometerData *data = _motion.accelerometerData;
	if (data) faceDown = data.acceleration.z > 0.80;

	
	if (!(pocket || near || faceDown)) {
		_coveredSamples = 0;
		if (_state == AODStateCovered) [self uncover];
	} else if (++_coveredSamples >= 2 && _state == AODStateShowing) {
		AODLog(@"bị che: túi=%d tiệm cận=%d úp mặt=%d", pocket, near, faceDown);
		[self cover];
	}
}

- (void)cover {
	_state = AODStateCovered;
	[self sink];
	[_stage restWidgets];
	[self darkenPanelThen:nil];
	
	_napTimer = [NSTimer scheduledTimerWithTimeInterval:60.0 target:self selector:@selector(releasePower) userInfo:nil repeats:NO];
}

- (void)uncover {
	_state = AODStateShowing;
	_session++;
	_relights = 0;
	[_napTimer invalidate];
	_napTimer = nil;
	[self holdPower];
	if (_stage.raised) [_stage keepWidgets];
	[self refreshContent];
	[self lightPanelWithFade:0.4f];
	[self after:1.0 run:^{ [self verifyPanel]; }];
	[self scheduleClock];
	AODLog(@"hết bị che, hiện lại AOD");
}

#pragma mark Cảm biến tiệm cận

- (void)startProximity {
	SpringBoard *app = (SpringBoard *)[UIApplication sharedApplication];
	if (!gProximityGuardInstalled || ![app respondsToSelector:@selector(proximitySensorManager)]) return;
	SBProximitySensorManager *manager = [app proximitySensorManager];
	if (![manager respondsToSelector:@selector(client:wantsProximityDetectionEnabled:)] || ![manager respondsToSelector:@selector(isObjectInProximity)]) return;
	_proximity = manager;
	[manager client:self wantsProximityDetectionEnabled:YES];
	[self setProximitySuspended:NO];
}

- (void)stopProximity {
	if (!_proximity) return;
	if (!AODScreenIsOn()) [self setProximitySuspended:YES];
	[_proximity client:self wantsProximityDetectionEnabled:NO];
	_proximity = nil;
}



- (void)setProximitySuspended:(BOOL)suspended {
	id assertion = AODObjectIvar(AODBacklight(), "_currentHIDUISensorModeAssertion");
	Class assertionClass = objc_getClass("SBHIDUISensorModeAssertion");
	if (!assertionClass || ![assertion isKindOfClass:assertionClass]) return;

	BOOL *flag = AODBoolIvar(assertion, "_suspendProximitySensor");
	SBHIDUISensorModeController *controller = AODObjectIvar(assertion, "_sensorModeController");
	if (!flag || ![controller respondsToSelector:@selector(_reevaluateLockStateForSource:)]) return;
	if (*flag == suspended) return;
	*flag = suspended;
	[controller _reevaluateLockStateForSource:0];
}

#pragma mark Dọn dẹp và nguồn điện

- (void)stopTimers {
	[_clockTimer invalidate];
	[_stopTimer invalidate];
	[_napTimer invalidate];
	_clockTimer = _stopTimer = _napTimer = nil;
}

- (void)holdPower {
	if (_holdingPower) return;
	_holdingPower = IOPMAssertionCreateWithName(CFSTR("PreventUserIdleSystemSleep"), 255, CFSTR("com.aodx.tweak"), &_powerAssertion) == 0;
}

- (void)releasePower {
	if (!_holdingPower) return;
	IOPMAssertionRelease(_powerAssertion);
	_holdingPower = NO;
}

#pragma mark Lệnh từ app Cài đặt

- (void)preferencesChanged {
	AODLoadPreferences();
	if (!P.enabled) [self stop:@"đã tắt trong Cài đặt"];
}

- (NSString *)report {
	struct utsname machine = {0};
	uname(&machine);
	NSMutableString *report = [NSMutableString stringWithFormat:@"AOD X " AOD_VERSION " " AOD_FLAVOR " - %s - iOS %@ - trạng thái %ld\n",
		machine.machine, [UIDevice currentDevice].systemVersion, (long)_state];
	[report appendFormat:@"API: blank=%d unblank=%d hệ số=%d/%d đọc=%d sáng=%d trạng thái=%d túi=%d tiệm cận=%d AOD gốc=%d\n",
		Sys.setBlanked != NULL, Sys.willUnblank != NULL, Sys.setFactor != NULL, Sys.setFactorSilently != NULL, Sys.getFactor != NULL,
		Sys.getBrightness != NULL, Sys.stateIsActive != NULL, Sys.pocketStateIsObscured != NULL, gProximityGuardInstalled, AODNativeIsSupported()];
	[report appendFormat:@"Cài đặt: bật=%d kiểu=%ld thông báo=%d sáng=%.0f%% thời lượng=%ld pin yếu=%d dịch=%d/%.0fpx/%lds túi=%d\n\n",
		P.enabled, (long)P.style, P.notifications, P.brightness, (long)P.duration, P.lowBatteryOff, P.pixelShift, P.shiftRange, (long)P.shiftInterval, P.pocketMode];
	[report appendString:AODLogText()];
	[report appendFormat:@"\n\nMàn hình khóa lúc hiện AOD gần nhất:\n%@", [_stage layoutDescription]];
	return report;
}



- (void)sendReport {
	CFStringRef domain = (__bridge CFStringRef)kDomain;
	CFPreferencesSetAppValue(CFSTR("report"), (__bridge CFStringRef)[self report], domain);
	CFPreferencesAppSynchronize(domain);
	notify_post("com.aodx.tweak/reportready");
}

- (void)copyLog {
	[UIPasteboard generalPasteboard].string = [self report];
}

@end

#pragma mark - Hook

static void AODPreferencesNotification(CFNotificationCenterRef center, void *observer, CFStringRef name, const void *object, CFDictionaryRef info) {
	[[AODManager shared] preferencesChanged];
}

static void AODReportNotification(CFNotificationCenterRef center, void *observer, CFStringRef name, const void *object, CFDictionaryRef info) {
	[[AODManager shared] sendReport];
}

static void AODCopyLogNotification(CFNotificationCenterRef center, void *observer, CFStringRef name, const void *object, CFDictionaryRef info) {
	[[AODManager shared] copyLog];
}



#include <objc/message.h>
#if defined(__clang__)
#if __has_feature(objc_arc)
#define _LOGOS_SELF_TYPE_NORMAL __unsafe_unretained
#define _LOGOS_SELF_TYPE_INIT __attribute__((ns_consumed))
#define _LOGOS_SELF_CONST const
#define _LOGOS_RETURN_RETAINED __attribute__((ns_returns_retained))
#else
#define _LOGOS_SELF_TYPE_NORMAL
#define _LOGOS_SELF_TYPE_INIT
#define _LOGOS_SELF_CONST
#define _LOGOS_RETURN_RETAINED
#endif
#else
#define _LOGOS_SELF_TYPE_NORMAL
#define _LOGOS_SELF_TYPE_INIT
#define _LOGOS_SELF_CONST
#define _LOGOS_RETURN_RETAINED
#endif

__attribute__((unused)) static void _logos_register_hook(Class _class, SEL _cmd, IMP _new, IMP *_old) {
unsigned int _count, _i;
Class _searchedClass = _class;
Method *_methods;
while (_searchedClass) {
_methods = class_copyMethodList(_searchedClass, &_count);
for (_i = 0; _i < _count; _i++) {
if (method_getName(_methods[_i]) == _cmd) {
if (_class == _searchedClass) {
*_old = method_setImplementation(_methods[_i], _new);
} else {
*_old = method_getImplementation(_methods[_i]);
class_addMethod(_class, _cmd, _new, method_getTypeEncoding(_methods[_i]));
}
free(_methods);
return;
}
}
free(_methods);
_searchedClass = class_getSuperclass(_searchedClass);
}
}
@class SpringBoard; @class SBBacklightController; @class CSComplicationContainerViewController; @class SBDefaultProximityBacklightPolicy; @class BLSHBacklightOSInterfaceProvider; 


#line 1777 "/tmp/T220.x"
static Class _logos_superclass$BacklightBlank$BLSHBacklightOSInterfaceProvider; static void (*_logos_orig$BacklightBlank$BLSHBacklightOSInterfaceProvider$setCABlanked$)(_LOGOS_SELF_TYPE_NORMAL BLSHBacklightOSInterfaceProvider* _LOGOS_SELF_CONST, SEL, BOOL);

static void _logos_method$BacklightBlank$BLSHBacklightOSInterfaceProvider$setCABlanked$(_LOGOS_SELF_TYPE_NORMAL BLSHBacklightOSInterfaceProvider* _LOGOS_SELF_CONST __unused self, SEL __unused _cmd, BOOL blanked) {
	if (blanked && AODHoldBlank(self)) return;
	_logos_orig$BacklightBlank$BLSHBacklightOSInterfaceProvider$setCABlanked$(self, _cmd, blanked);
}



static Class _logos_superclass$BacklightMode$BLSHBacklightOSInterfaceProvider; static void (*_logos_orig$BacklightMode$BLSHBacklightOSInterfaceProvider$transitionToDisplayMode$withDuration$)(_LOGOS_SELF_TYPE_NORMAL BLSHBacklightOSInterfaceProvider* _LOGOS_SELF_CONST, SEL, long long, double);

static void _logos_method$BacklightMode$BLSHBacklightOSInterfaceProvider$transitionToDisplayMode$withDuration$(_LOGOS_SELF_TYPE_NORMAL BLSHBacklightOSInterfaceProvider* _LOGOS_SELF_CONST __unused self, SEL __unused _cmd, long long mode, double duration) {
	_logos_orig$BacklightMode$BLSHBacklightOSInterfaceProvider$transitionToDisplayMode$withDuration$(self, _cmd, mode, duration);
	AODDisplayModeChanged(mode, duration);
}




static Class _logos_superclass$Widgets$CSComplicationContainerViewController; static void (*_logos_orig$Widgets$CSComplicationContainerViewController$setScreenOff$)(_LOGOS_SELF_TYPE_NORMAL CSComplicationContainerViewController* _LOGOS_SELF_CONST, SEL, BOOL);

static void _logos_method$Widgets$CSComplicationContainerViewController$setScreenOff$(_LOGOS_SELF_TYPE_NORMAL CSComplicationContainerViewController* _LOGOS_SELF_CONST __unused self, SEL __unused _cmd, BOOL off) {
	_logos_orig$Widgets$CSComplicationContainerViewController$setScreenOff$(self, _cmd, AODWidgetsShouldTurnOff(self, off));
}



static BOOL AODInstallWidgetHook(void) {
	Class container = objc_getClass("CSComplicationContainerViewController");
	if (!container || !class_getInstanceMethod(container, @selector(setScreenOff:))) return NO;
	{Class _logos_class$Widgets$CSComplicationContainerViewController = objc_getClass("CSComplicationContainerViewController"); _logos_superclass$Widgets$CSComplicationContainerViewController = class_getSuperclass(_logos_class$Widgets$CSComplicationContainerViewController); { _logos_register_hook(_logos_class$Widgets$CSComplicationContainerViewController, @selector(setScreenOff:), (IMP)&_logos_method$Widgets$CSComplicationContainerViewController$setScreenOff$, (IMP *)&_logos_orig$Widgets$CSComplicationContainerViewController$setScreenOff$);}}
	return YES;
}

static NSString *AODInstallBacklightHooks(void) {
	Class provider = objc_getClass("BLSHBacklightOSInterfaceProvider");
	BOOL blank = provider && class_getInstanceMethod(provider, @selector(setCABlanked:));
	BOOL mode = provider && class_getInstanceMethod(provider, @selector(transitionToDisplayMode:withDuration:));
	if (blank) {Class _logos_class$BacklightBlank$BLSHBacklightOSInterfaceProvider = objc_getClass("BLSHBacklightOSInterfaceProvider"); _logos_superclass$BacklightBlank$BLSHBacklightOSInterfaceProvider = class_getSuperclass(_logos_class$BacklightBlank$BLSHBacklightOSInterfaceProvider); { _logos_register_hook(_logos_class$BacklightBlank$BLSHBacklightOSInterfaceProvider, @selector(setCABlanked:), (IMP)&_logos_method$BacklightBlank$BLSHBacklightOSInterfaceProvider$setCABlanked$, (IMP *)&_logos_orig$BacklightBlank$BLSHBacklightOSInterfaceProvider$setCABlanked$);}}
	if (mode) {Class _logos_class$BacklightMode$BLSHBacklightOSInterfaceProvider = objc_getClass("BLSHBacklightOSInterfaceProvider"); _logos_superclass$BacklightMode$BLSHBacklightOSInterfaceProvider = class_getSuperclass(_logos_class$BacklightMode$BLSHBacklightOSInterfaceProvider); { _logos_register_hook(_logos_class$BacklightMode$BLSHBacklightOSInterfaceProvider, @selector(transitionToDisplayMode:withDuration:), (IMP)&_logos_method$BacklightMode$BLSHBacklightOSInterfaceProvider$transitionToDisplayMode$withDuration$, (IMP *)&_logos_orig$BacklightMode$BLSHBacklightOSInterfaceProvider$transitionToDisplayMode$withDuration$);}}
	return [NSString stringWithFormat:@"%d/%d", blank, mode];
}

static Class _logos_superclass$Core$SpringBoard; static void (*_logos_orig$Core$SpringBoard$applicationDidFinishLaunching$)(_LOGOS_SELF_TYPE_NORMAL SpringBoard* _LOGOS_SELF_CONST, SEL, id);static Class _logos_superclass$Core$SBBacklightController; static void (*_logos_orig$Core$SBBacklightController$turnOnScreenFullyWithBacklightSource$)(_LOGOS_SELF_TYPE_NORMAL SBBacklightController* _LOGOS_SELF_CONST, SEL, long long);



static void _logos_method$Core$SpringBoard$applicationDidFinishLaunching$(_LOGOS_SELF_TYPE_NORMAL SpringBoard* _LOGOS_SELF_CONST __unused self, SEL __unused _cmd, id application) {
	_logos_orig$Core$SpringBoard$applicationDidFinishLaunching$(self, _cmd, application);
	dispatch_async(dispatch_get_main_queue(), ^{
		[[AODManager shared] start];
	});
}





static void _logos_method$Core$SBBacklightController$turnOnScreenFullyWithBacklightSource$(_LOGOS_SELF_TYPE_NORMAL SBBacklightController* _LOGOS_SELF_CONST __unused self, SEL __unused _cmd, long long source) {
	_logos_orig$Core$SBBacklightController$turnOnScreenFullyWithBacklightSource$(self, _cmd, source);
	[[AODManager shared] checkWake];
}






static Class _logos_superclass$ProximityGuard$SBDefaultProximityBacklightPolicy; static void (*_logos_orig$ProximityGuard$SBDefaultProximityBacklightPolicy$proximitySensorManager$objectWithinProximityDidChange$)(_LOGOS_SELF_TYPE_NORMAL SBDefaultProximityBacklightPolicy* _LOGOS_SELF_CONST, SEL, id, BOOL);



static void _logos_method$ProximityGuard$SBDefaultProximityBacklightPolicy$proximitySensorManager$objectWithinProximityDidChange$(_LOGOS_SELF_TYPE_NORMAL SBDefaultProximityBacklightPolicy* _LOGOS_SELF_CONST __unused self, SEL __unused _cmd, id manager, BOOL near) {
	if ([AODManager shared].ownsProximity) return;
	_logos_orig$ProximityGuard$SBDefaultProximityBacklightPolicy$proximitySensorManager$objectWithinProximityDidChange$(self, _cmd, manager, near);
}





static __attribute__((constructor)) void _logosLocalCtor_9ec72032(int __attribute__((__unused__)) argc, char __attribute__((__unused__)) **argv, char __attribute__((__unused__)) **envp) { if (![[NSProcessInfo processInfo].processName isEqualToString:@"SpringBoard"]) return;
	@autoreleasepool {
		NSOperatingSystemVersion iOS16 = {16, 0, 0};
		if (![[NSProcessInfo processInfo] isOperatingSystemAtLeastVersion:iOS16]) return;

		{Class _logos_class$Core$SpringBoard = objc_getClass("SpringBoard"); _logos_superclass$Core$SpringBoard = class_getSuperclass(_logos_class$Core$SpringBoard); { _logos_register_hook(_logos_class$Core$SpringBoard, @selector(applicationDidFinishLaunching:), (IMP)&_logos_method$Core$SpringBoard$applicationDidFinishLaunching$, (IMP *)&_logos_orig$Core$SpringBoard$applicationDidFinishLaunching$);}Class _logos_class$Core$SBBacklightController = objc_getClass("SBBacklightController"); _logos_superclass$Core$SBBacklightController = class_getSuperclass(_logos_class$Core$SBBacklightController); { _logos_register_hook(_logos_class$Core$SBBacklightController, @selector(turnOnScreenFullyWithBacklightSource:), (IMP)&_logos_method$Core$SBBacklightController$turnOnScreenFullyWithBacklightSource$, (IMP *)&_logos_orig$Core$SBBacklightController$turnOnScreenFullyWithBacklightSource$);}}

		Class policy = objc_getClass("SBDefaultProximityBacklightPolicy");
		if (policy && class_getInstanceMethod(policy, @selector(proximitySensorManager:objectWithinProximityDidChange:))) {
			{Class _logos_class$ProximityGuard$SBDefaultProximityBacklightPolicy = objc_getClass("SBDefaultProximityBacklightPolicy"); _logos_superclass$ProximityGuard$SBDefaultProximityBacklightPolicy = class_getSuperclass(_logos_class$ProximityGuard$SBDefaultProximityBacklightPolicy); { _logos_register_hook(_logos_class$ProximityGuard$SBDefaultProximityBacklightPolicy, @selector(proximitySensorManager:objectWithinProximityDidChange:), (IMP)&_logos_method$ProximityGuard$SBDefaultProximityBacklightPolicy$proximitySensorManager$objectWithinProximityDidChange$, (IMP *)&_logos_orig$ProximityGuard$SBDefaultProximityBacklightPolicy$proximitySensorManager$objectWithinProximityDidChange$);}}
			gProximityGuardInstalled = YES;
		}

		CFNotificationCenterRef darwin = CFNotificationCenterGetDarwinNotifyCenter();
		CFNotificationCenterAddObserver(darwin, NULL, AODPreferencesNotification, CFSTR("com.aodx.tweak/reload"), NULL, CFNotificationSuspensionBehaviorCoalesce);
		CFNotificationCenterAddObserver(darwin, NULL, AODReportNotification, CFSTR("com.aodx.tweak/report"), NULL, CFNotificationSuspensionBehaviorCoalesce);
		CFNotificationCenterAddObserver(darwin, NULL, AODCopyLogNotification, CFSTR("com.aodx.tweak/copylog"), NULL, CFNotificationSuspensionBehaviorCoalesce);
	}
}
