//
//  AOD X - Always-On Display cho iPhone X (A11, OLED) - iOS 16.x - RootHide
//
//  Cách hoạt động
//    1. Khi bạn khóa máy, iOS tắt màn hình, khóa máy và dừng Face ID đúng như bình thường.
//    2. iOS tắt xong, tweak đặt một cửa sổ đen tuyệt đối (#000000) có đồng hồ lên trên cùng,
//       rồi chỉ bật lại TẤM NỀN ở mức sáng thấp. Với iOS, màn hình vẫn đang "tắt".
//    3. Chạm để đánh thức, nút nguồn, nhấc máy, thông báo, cuộc gọi, báo thức và Face ID đều là
//       cơ chế gốc của iOS. Khi iOS bật màn hình, tweak gỡ lớp phủ để lộ màn hình khóa gốc.
//
//  Mọi API riêng của Apple đều được kiểm tra tồn tại trước khi gọi. Thiếu API nào thì phần đó
//  tự bỏ qua. Tweak không dùng đường dẫn cố định: cài đặt đọc qua CFPreferences, nhật ký nằm
//  trong RAM.
//

#import <UIKit/UIKit.h>
#import <CoreMotion/CoreMotion.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#import <notify.h>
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

// IOKit: giữ chip xử lý thức trong lúc AOD hiển thị (nếu máy ngủ sâu thì tấm nền cũng tắt).
extern int IOPMAssertionCreateWithName(CFStringRef type, uint32_t level, CFStringRef name, uint32_t *assertionID);
extern int IOPMAssertionRelease(uint32_t assertionID);

#pragma mark - Nhật ký trong RAM (tối đa 150 dòng, chỉ ghi sự kiện)

static NSMutableArray<NSString *> *gLog;

static void AODLog(NSString *format, ...) NS_FORMAT_FUNCTION(1, 2);
static void AODLog(NSString *format, ...) {
	static NSDateFormatter *clock;
	if (!clock) {
		clock = [NSDateFormatter new];
		clock.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
		clock.dateFormat = @"HH:mm:ss.SSS";
		gLog = [NSMutableArray arrayWithCapacity:150];
	}
	va_list args;
	va_start(args, format);
	NSString *line = [[NSString alloc] initWithFormat:format arguments:args];
	va_end(args);
	if (gLog.count >= 150) [gLog removeObjectsInRange:NSMakeRange(0, 50)];
	[gLog addObject:[NSString stringWithFormat:@"%@  %@", [clock stringFromDate:[NSDate date]], line]];
}

#pragma mark - Cài đặt

static NSString *const kDomain = @"com.aodx.tweak";

static struct {
	BOOL enabled;
	NSInteger timeFormat;     // 0 = theo máy, 1 = 24 giờ, 2 = 12 giờ
	float brightness;         // 1...40 (% độ sáng hiện tại của máy)
	NSInteger duration;       // giây, 0 = luôn bật
	BOOL lowBatteryOff;       // tắt khi pin dưới 20%
	BOOL pixelShift;
	float shiftRange;         // khoảng dịch tối đa, tính bằng pixel
	NSInteger shiftInterval;  // giây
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

// Hàm đặt mức sáng nhận (float hệ số, thời gian mờ dần, cờ). Kiểu của "thời gian" khác nhau giữa
// các đời iOS (int hoặc float), nên truyền cả hai cách: s0/s1 cho số thực, w0/w1 cho số nguyên.
// Theo quy ước gọi hàm của arm64, bản nào cũng nhận đúng hệ số; sai kiểu thì thời gian mờ = 0.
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
} Sys;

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
}

static BOOL AODPanelAvailable(void) {
	return Sys.setBlanked && Sys.setFactor;
}

// Độ sáng AOD = % độ sáng hiện tại của máy, nhưng không để chữ tối hơn mức thấp nhất mà tấm nền
// vẫn hiển thị bình thường (nếu không, ban đêm khi máy tự giảm sáng sẽ không nhìn thấy gì).
static float AODPanelFactor(void) {
	float level = Sys.getBrightness ? Sys.getBrightness() : (float)[UIScreen mainScreen].brightness;
	float floorFactor = powf(300.0f, -MAX(0.0f, MIN(1.0f, level)));
	return MIN(1.0f, MAX(P.brightness / 100.0f, floorFactor));
}

// iOS có hai hàm đặt hệ số sáng. Mặc định dùng hàm thường; nếu đo thấy nó không có tác dụng trên
// máy này thì chuyển hẳn sang hàm "silently".
static BOOL gUseSilentSetter = NO;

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
	self.backgroundColor = [UIColor blackColor];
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

	// Nét chữ mảnh: ít điểm ảnh sáng hơn, đỡ tốn pin và đỡ lưu ảnh.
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

// Dịch cả cụm đồng hồ sang vị trí ngẫu nhiên mới, luôn nằm trong vùng an toàn của màn hình.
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

// Cửa sổ "secure" mới được vẽ khi máy đang khóa. Cửa sổ không nhận chạm: mọi lần chạm vẫn đi
// thẳng tới cơ chế chạm để đánh thức của iOS.
@interface AODWindow : UIWindow
@end

@implementation AODWindow
+ (BOOL)_isSecure { return YES; }
- (BOOL)_shouldCreateContextAsSecure { return YES; }
- (BOOL)_canBecomeKeyWindow { return NO; }
- (BOOL)_canAffectStatusBarAppearance { return NO; }
- (BOOL)_ignoresHitTest { return YES; }
@end

#pragma mark - Bộ điều phối

typedef NS_ENUM(NSInteger, AODState) {
	AODStateIdle = 0,  // không hoạt động
	AODStatePending,   // iOS vừa tắt màn hình, đang chờ khóa máy xong
	AODStateShowing,   // AOD đang hiển thị
	AODStateCovered,   // trong túi hoặc úp mặt: tấm nền tắt hẳn
	AODStateClosing    // đang mờ dần về đen để kết thúc AOD
};

static BOOL gProximityGuardInstalled = NO;

@interface AODManager : NSObject
@property (nonatomic, readonly) AODState state;
@property (nonatomic, readonly) BOOL ownsProximity;
+ (instancetype)shared;
- (void)start;
- (void)checkWake;
- (void)preferencesChanged;
- (void)copyLog;
@end

@implementation AODManager {
	AODWindow *_window;
	AODFaceView *_face;
	NSTimer *_clockTimer, *_sensorTimer, *_stopTimer, *_napTimer;
	NSUInteger _session;       // tăng mỗi khi đổi trạng thái, để các khối trễ cũ tự hủy
	NSUInteger _attempts;
	NSUInteger _relights;      // số lần phải bật lại tấm nền trong phiên hiện tại
	BOOL _touchedPanel;        // tweak đã can thiệp tấm nền kể từ lần iOS bật màn hình gần nhất
	uint32_t _powerAssertion;
	BOOL _holdingPower;
	CFAbsoluteTime _lastShift;
	float _currentFactor;
	int _blankToken;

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

// Chạy sau "delay" giây; tự hủy nếu phiên AOD đã đổi trong lúc chờ.
- (void)after:(NSTimeInterval)delay run:(dispatch_block_t)work {
	NSUInteger session = _session;
	dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delay * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
		if (self->_session == session) work();
	});
}

#pragma mark Khởi động

- (void)start {
	AODResolveSymbols();
	AODLoadPreferences();
	[UIDevice currentDevice].batteryMonitoringEnabled = YES;

	SBBacklightController *backlight = AODBacklight();
	BOOL observing = [backlight respondsToSelector:@selector(addObserver:)];
	if (observing) [backlight addObserver:self];

	// Đường báo dự phòng khi iOS đổi giao thức quan sát ở trên.
	__weak AODManager *weakSelf = self;
	notify_register_dispatch("com.apple.springboard.hasBlankedScreen", &_blankToken, dispatch_get_main_queue(), ^(int token) {
		uint64_t blanked = 0;
		notify_get_state(token, &blanked);
		if (blanked) [weakSelf screenTurnedOff];
		else [weakSelf checkWake];
	});

	NSNotificationCenter *center = [NSNotificationCenter defaultCenter];
	[center addObserver:self selector:@selector(batteryChanged) name:UIDeviceBatteryLevelDidChangeNotification object:nil];
	[center addObserver:self selector:@selector(batteryChanged) name:UIDeviceBatteryStateDidChangeNotification object:nil];

	AODLog(@"khởi động: backlight=%d quan sát=%d tấm nền=%d", backlight != nil, observing, AODPanelAvailable());
}

#pragma mark iOS báo màn hình bật/tắt

- (void)backlightController:(id)controller willTransitionToBacklightState:(long long)state source:(long long)source {
	[self onMain:^{
		if (AODStateIsOn(state)) [self screenTurnedOn];
	}];
}

- (void)backlightController:(id)controller didTransitionToBacklightState:(long long)state source:(long long)source {
	[self onMain:^{
		AODLog(@"iOS: màn hình -> %lld (nguồn %lld)", state, source);
		if (AODStateIsOn(state)) [self screenTurnedOn];
		else [self screenTurnedOff];
	}];
}

// Gọi sau khi iOS yêu cầu bật màn hình, phòng khi không nhận được báo hiệu ở trên.
- (void)checkWake {
	if (_state == AODStateIdle && !_touchedPanel) return;
	[self after:0.1 run:^{
		if (AODScreenIsOn()) [self screenTurnedOn];
	}];
}

- (void)screenTurnedOff {
	if (_state == AODStateShowing) {
		// iOS vừa tắt tấm nền thêm lần nữa trong lúc AOD đang hiện.
		[self lightPanelWithFade:0.3f];
		[self after:1.2 run:^{ [self verifyPanel]; }];
		return;
	}
	if (_state != AODStateIdle || !P.enabled || !AODPanelAvailable() || AODCallIsActive()) return;
	_state = AODStatePending;
	_session++;
	_attempts = 0;
	[self holdPower];
	[self after:0.35 run:^{ [self tryToShow]; }];
}

- (void)screenTurnedOn {
	if (_state != AODStateIdle) [self removeOverlay];
	if (!_touchedPanel) return;
	_touchedPanel = NO;

	// Lưới an toàn: iOS đã bật màn hình thì tấm nền phải sáng bình thường. Chỉ can thiệp khi hai lần
	// đo cách nhau 0,6 giây đều thấy tối, để không phá hiệu ứng mờ dần của chính iOS.
	[self after:1.0 run:^{
		if (!AODScreenIsOn()) return;
		Sys.setBlanked(false);
		if (!AODPanelIsDim()) return;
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
	if (AODScreenIsOn()) return [self cancelPending:@"màn hình đã bật lại"];
	if (!AODDeviceIsLocked()) {
		if (++_attempts >= 8) return [self cancelPending:@"máy chưa khóa"];
		return [self after:0.25 run:^{ [self tryToShow]; }];
	}
	if (AODCallIsActive()) return [self cancelPending:@"đang có cuộc gọi"];
	if (AODBatteryIsTooLow()) return [self cancelPending:@"pin dưới 20%"];
	[self show];
}

- (void)cancelPending:(NSString *)reason {
	AODLog(@"không hiện AOD: %@", reason);
	_state = AODStateIdle;
	_session++;
	[self releasePower];
}

- (void)show {
	_state = AODStateShowing;
	_session++;
	_relights = 0;
	[self buildWindow];
	[_face refresh];
	_lastShift = CFAbsoluteTimeGetCurrent();
	if (P.pixelShift) [_face shift];
	_window.hidden = NO;
	[CATransaction flush];

	// Đợi lớp phủ được vẽ xong rồi mới bật tấm nền, tránh lóe màn hình khóa.
	[self after:0.12 run:^{ [self lightPanelWithFade:0.6f]; }];
	[self after:1.2 run:^{ [self verifyPanel]; }];

	[self scheduleClock];
	[self startSensors];
	if (P.duration > 0) {
		_stopTimer = [NSTimer scheduledTimerWithTimeInterval:P.duration target:self selector:@selector(durationElapsed) userInfo:nil repeats:NO];
	}
	AODLog(@"hiện AOD: hệ số sáng %.3f, thời lượng %lds", AODPanelFactor(), (long)P.duration);
}

- (void)buildWindow {
	UIScreen *screen = [UIScreen mainScreen];
	UIWindowScene *scene = nil;
	Class systemScene = objc_getClass("SBWindowScene");
	for (UIScene *candidate in [UIApplication sharedApplication].connectedScenes) {
		if (![candidate isKindOfClass:[UIWindowScene class]] || ((UIWindowScene *)candidate).screen != screen) continue;
		scene = (UIWindowScene *)candidate;
		if (systemScene && [candidate isKindOfClass:systemScene]) break;
	}
	_window = scene ? [[AODWindow alloc] initWithWindowScene:scene] : [[AODWindow alloc] initWithFrame:screen.bounds];
	_window.frame = screen.bounds;
	_window.windowLevel = 100000.0;
	_window.backgroundColor = [UIColor blackColor];
	_window.userInteractionEnabled = NO;

	AODViewController *controller = [AODViewController new];
	_face = [[AODFaceView alloc] initWithFrame:screen.bounds];
	_face.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
	controller.view = _face;
	_window.rootViewController = controller;
}

// iOS đang bật màn hình: gỡ lớp phủ, không đụng tới tấm nền nữa.
- (void)removeOverlay {
	BOOL visible = _state == AODStateShowing || _state == AODStateClosing;
	_state = AODStateIdle;
	_session++;
	[self stopTimers];
	[self stopSensors];
	AODWindow *window = _window;
	_window = nil;
	_face = nil;
	if (visible) {
		[UIView animateWithDuration:0.25 animations:^{
			window.alpha = 0.0;
		} completion:^(BOOL finished) {
			window.hidden = YES;
		}];
	} else {
		window.hidden = YES;
	}
	[self releasePower];
	AODLog(@"trả lại màn hình khóa gốc");
}

// Tắt AOD khi iOS vẫn đang ở trạng thái tắt màn hình (hết giờ, pin yếu, tắt trong Cài đặt).
- (void)stop:(NSString *)reason {
	if (_state == AODStateIdle || _state == AODStateClosing) return;
	if (AODScreenIsOn()) return [self screenTurnedOn];
	if (_state == AODStatePending) return [self cancelPending:reason];
	AODLog(@"tắt AOD: %@", reason);
	_state = AODStateClosing;
	[self stopTimers];
	[self stopSensors];
	[self holdPower];  // giữ máy thức thêm nửa giây để tắt tấm nền cho trọn vẹn
	[self darkenPanelThen:^{
		self->_state = AODStateIdle;
		self->_window.hidden = YES;
		self->_window = nil;
		self->_face = nil;
		[self releasePower];
	}];
}

- (void)durationElapsed {
	[self stop:@"hết thời lượng"];
}

#pragma mark Tấm nền

- (void)lightPanelWithFade:(float)fade {
	if (AODScreenIsOn()) return [self screenTurnedOn];
	_touchedPanel = YES;
	_currentFactor = AODPanelFactor();
	AODPanelOn(_currentFactor, fade);
}

// Mờ dần về đen rồi ngắt tín hiệu hiển thị. Nếu iOS bật màn hình trong lúc đó thì tự hủy.
- (void)darkenPanelThen:(dispatch_block_t)completion {
	_session++;
	_touchedPanel = YES;
	AODSetPanelFactor(0.0f, 0.3f);
	[self after:0.45 run:^{
		if (AODScreenIsOn()) return [self screenTurnedOn];
		Sys.setBlanked(true);
		if (completion) completion();
	}];
}

// Sau khi bật khoảng 1 giây, hỏi lại iOS xem tấm nền có sáng thật không. Chưa sáng thì bật lại;
// vẫn không được thì đổi sang hàm đặt độ sáng còn lại.
- (void)verifyPanel {
	if (_state != AODStateShowing) return;
	if (AODScreenIsOn()) return [self screenTurnedOn];
	Sys.setBlanked(false);
	if (!Sys.getFactor) return;
	float factor = Sys.getFactor();
	AODLog(@"tấm nền: hệ số thực tế %.3f (mong muốn %.3f)", factor, _currentFactor);
	if (factor > 0.0f || _relights >= 3) return;
	if (++_relights >= 2 && Sys.setFactorSilently) {
		gUseSilentSetter = !gUseSilentSetter;
		AODLog(@"đổi sang hàm đặt độ sáng thứ %d", gUseSilentSetter ? 2 : 1);
	}
	[self lightPanelWithFade:0.0f];
	[self after:0.5 run:^{ [self verifyPanel]; }];
}

#pragma mark Đồng hồ và chống lưu ảnh

// Một bộ hẹn giờ duy nhất: thức dậy đúng lúc đổi phút hoặc đến hạn dịch pixel.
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
	if (AODScreenIsOn()) return [self screenTurnedOn];
	if (_state == AODStateShowing) {
		[_face refresh];
		CFAbsoluteTime now = CFAbsoluteTimeGetCurrent();
		if (P.pixelShift && now - _lastShift >= P.shiftInterval - 0.5) {
			_lastShift = now;
			[_face shift];
		}
		// Cập nhật theo độ sáng tự động của iOS, và phòng khi tấm nền bị tắt giữa chừng.
		float wanted = AODPanelFactor();
		if (fabsf(wanted - _currentFactor) > 0.1f * _currentFactor || (Sys.getFactor && Sys.getFactor() <= 0.0f)) {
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

	// Nguồn 1: bộ nhận biết túi quần của iOS (kết hợp tiệm cận và chuyển động).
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

	// Nguồn 2: đọc thẳng cảm biến tiệm cận, chỉ dùng khi máy không có nguồn 1.
	if (!_pocketMonitor) [self startProximity];

	// Nguồn 3: gia tốc kế, nhận biết úp mặt xuống bàn.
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
	if (AODScreenIsOn()) return [self screenTurnedOn];

	BOOL pocket = NO, near = NO, faceDown = NO;
	if (_pocketMonitor) {
		long long state = [_pocketMonitor pocketState];
		pocket = Sys.pocketStateIsObscured ? Sys.pocketStateIsObscured(state) : (state >= 1 && state <= 3);
	}
	if (_proximity) near = [_proximity isObjectInProximity] || (Sys.objectNear && Sys.objectNear());
	CMAccelerometerData *data = _motion.accelerometerData;
	if (data) faceDown = data.acceleration.z > 0.80;

	// Cần 2 lần đo liên tiếp mới tắt để không chớp; bỏ che thì bật lại ngay.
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
	[self darkenPanelThen:nil];
	// Che quá 1 phút thì cho máy ngủ hẳn để tiết kiệm pin.
	_napTimer = [NSTimer scheduledTimerWithTimeInterval:60.0 target:self selector:@selector(releasePower) userInfo:nil repeats:NO];
}

- (void)uncover {
	_state = AODStateShowing;
	_session++;
	_relights = 0;
	[_napTimer invalidate];
	_napTimer = nil;
	[self holdPower];
	[_face refresh];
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

// Khi màn hình tắt, iOS tạm ngưng cảm biến tiệm cận bằng một cờ trong "assertion" hiện hành.
// Chỉ đổi đúng cờ đó rồi nhờ iOS tính lại; chế độ chạm để đánh thức giữ nguyên.
- (void)setProximitySuspended:(BOOL)suspended {
	SBBacklightController *backlight = AODBacklight();
	Ivar current = class_getInstanceVariable(object_getClass(backlight), "_currentHIDUISensorModeAssertion");
	id assertion = current ? object_getIvar(backlight, current) : nil;
	Class assertionClass = objc_getClass("SBHIDUISensorModeAssertion");
	if (!assertionClass || ![assertion isKindOfClass:assertionClass]) return;

	Ivar flag = class_getInstanceVariable(assertionClass, "_suspendProximitySensor");
	Ivar owner = class_getInstanceVariable(assertionClass, "_sensorModeController");
	const char *type = flag ? ivar_getTypeEncoding(flag) : NULL;
	if (!type || (type[0] != 'B' && type[0] != 'c') || !owner) return;
	SBHIDUISensorModeController *controller = object_getIvar(assertion, owner);
	if (![controller respondsToSelector:@selector(_reevaluateLockStateForSource:)]) return;

	BOOL *value = (BOOL *)((uint8_t *)(__bridge void *)assertion + ivar_getOffset(flag));
	if (*value == suspended) return;
	*value = suspended;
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

- (void)copyLog {
	NSMutableString *report = [NSMutableString stringWithFormat:@"AOD X 1.0.0 - iOS %@ - trạng thái %ld\n", [UIDevice currentDevice].systemVersion, (long)_state];
	[report appendFormat:@"API: blank=%d unblank=%d hệ số=%d/%d đọc=%d sáng=%d trạng thái=%d túi=%d tiệm cận=%d\n",
		Sys.setBlanked != NULL, Sys.willUnblank != NULL, Sys.setFactor != NULL, Sys.setFactorSilently != NULL, Sys.getFactor != NULL,
		Sys.getBrightness != NULL, Sys.stateIsActive != NULL, Sys.pocketStateIsObscured != NULL, gProximityGuardInstalled];
	[report appendFormat:@"Cài đặt: bật=%d sáng=%.0f%% thời lượng=%ld pin yếu=%d dịch=%d/%.0fpx/%lds túi=%d\n\n",
		P.enabled, P.brightness, (long)P.duration, P.lowBatteryOff, P.pixelShift, P.shiftRange, (long)P.shiftInterval, P.pocketMode];
	[report appendString:[gLog componentsJoinedByString:@"\n"] ?: @""];
	[UIPasteboard generalPasteboard].string = report;
}

@end

#pragma mark - Hook

static void AODPreferencesNotification(CFNotificationCenterRef center, void *observer, CFStringRef name, const void *object, CFDictionaryRef info) {
	[[AODManager shared] preferencesChanged];
}

static void AODCopyLogNotification(CFNotificationCenterRef center, void *observer, CFStringRef name, const void *object, CFDictionaryRef info) {
	[[AODManager shared] copyLog];
}

%group Core

%hook SpringBoard

- (void)applicationDidFinishLaunching:(id)application {
	%orig;
	dispatch_async(dispatch_get_main_queue(), ^{
		[[AODManager shared] start];
	});
}

%end

%hook SBBacklightController

- (void)turnOnScreenFullyWithBacklightSource:(long long)source {
	%orig;
	[[AODManager shared] checkWake];
}

%end

%end

// Trong lúc AOD chạy, không để cảm biến tiệm cận tự bật sáng cả màn hình khi rút máy khỏi túi.
%group ProximityGuard

%hook SBDefaultProximityBacklightPolicy

- (void)proximitySensorManager:(id)manager objectWithinProximityDidChange:(BOOL)near {
	if ([AODManager shared].ownsProximity) return;
	%orig;
}

%end

%end

%ctor {
	@autoreleasepool {
		NSOperatingSystemVersion iOS16 = {16, 0, 0};
		if (![[NSProcessInfo processInfo] isOperatingSystemAtLeastVersion:iOS16]) return;

		%init(Core);

		Class policy = objc_getClass("SBDefaultProximityBacklightPolicy");
		if (policy && class_getInstanceMethod(policy, @selector(proximitySensorManager:objectWithinProximityDidChange:))) {
			%init(ProximityGuard);
			gProximityGuardInstalled = YES;
		}

		CFNotificationCenterRef darwin = CFNotificationCenterGetDarwinNotifyCenter();
		CFNotificationCenterAddObserver(darwin, NULL, AODPreferencesNotification, CFSTR("com.aodx.tweak/reload"), NULL, CFNotificationSuspensionBehaviorCoalesce);
		CFNotificationCenterAddObserver(darwin, NULL, AODCopyLogNotification, CFSTR("com.aodx.tweak/copylog"), NULL, CFNotificationSuspensionBehaviorCoalesce);
	}
}
