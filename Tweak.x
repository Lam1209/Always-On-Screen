//
//  Always On Screen - Always-On Display cho iPhone - iOS 15 và 16 - RootHide và rootless
//
//  Kiểu "Giống Apple" (mặc định)
//    1. iOS bắt đầu tắt màn hình: tweak giữ tấm nền sáng ở mức AOD, không để nó tối đi nhịp nào.
//    2. Một cửa sổ đen tuyệt đối (#000000) hiện dần ngay phía sau màn hình khóa thật. Hình nền chìm
//       vào đen, còn đồng hồ, ngày, widget thật lùi rất nhẹ và ở lại, kể cả đồng hồ do tweak khác
//       vẽ. Khóa từ Màn hình chính: biểu tượng vừa mất là đồng hồ hiện lên và chìm vào đen cùng lúc.
//       Nếu được bật trong Cài đặt, hình nền ở lại thật mờ thay cho nền đen, hoặc lùi nhẹ cùng đồng hồ.
//    3. iOS bật màn hình: nền đen tan đi, hình nền hiện lại.
//  Kiểu "Tối giản": đồng hồ mảnh, ngày và phần trăm pin do tweak tự vẽ trên nền đen.
//
//  Với iOS, màn hình vẫn đang "tắt". Khóa máy, Face ID, chạm để đánh thức, nút nguồn, nhấc máy,
//  thông báo, cuộc gọi và báo thức đều là cơ chế gốc.
//
//  Tiết kiệm pin: AOD đứng yên thì không vẽ lại và không hỏi cảm biến, mỗi phút máy chỉ thức dậy một lần để đổi giờ. Nếu
//  được bật trong Cài đặt, tweak nhờ Chế độ nguồn điện thấp của iOS trong lúc AOD hiện và trả lại như cũ khi mở máy.
//
//  Mọi API riêng của Apple đều được kiểm tra tồn tại trước khi gọi. Thiếu API nào thì phần đó tự
//  bỏ qua. Tweak không dùng đường dẫn cố định: cài đặt đọc qua CFPreferences, nhật ký nằm trong RAM.
//

#import <UIKit/UIKit.h>
#import <CoreMotion/CoreMotion.h>
#import <QuartzCore/QuartzCore.h>
#import <Accelerate/Accelerate.h>
#import <objc/runtime.h>
#import <mach/mach.h>
#import <sys/resource.h>
#import <sys/utsname.h>
#import <notify.h>
#import <os/lock.h>
#import <dlfcn.h>
#import <math.h>

#pragma mark - API riêng của iOS

@interface SpringBoard : UIApplication
- (id)_accessibilityFrontMostApplication;
- (id)proximitySensorManager;
@end

@interface SBBacklightController : NSObject
+ (instancetype)sharedInstance;
- (void)addObserver:(id)observer;
- (BOOL)screenIsOn;
- (long long)backlightState;  // từ iOS 16
@end

// Điều khiển hiệu ứng lúc màn hình tắt và bật.
@interface SBScreenWakeAnimationController : NSObject
+ (instancetype)sharedInstance;
- (BOOL)isSleepAnimationInProgress;
- (id)delegate;  // iOS 16: SBScreenSleepCoordinator
@end

@interface SBScreenSleepCoordinator : NSObject
- (void)_performLock;
@end

@interface SBLockScreenManager : NSObject
+ (instancetype)sharedInstance;
- (BOOL)isUILocked;
- (UIViewController *)coverSheetViewController;
- (id)lockScreenEnvironment;
@end

// Đồng hồ của màn hình khóa: ba lớp này đều có thể được yêu cầu cập nhật giờ.
@interface _UILegibilitySettings : NSObject
- (UIColor *)primaryColor;
@end

@interface SBFLockScreenDateView : UIView
- (void)setDate:(NSDate *)date;
- (UIColor *)textColor;
- (void)setTextColor:(UIColor *)color;
- (_UILegibilitySettings *)legibilitySettings;
@end

@interface SBFLockScreenDateViewController : UIViewController
- (void)updateTimeNow;
@end

@interface CSProminentDisplayViewController : UIViewController
- (void)setDisplayDate:(NSDate *)date;
@end

// Trình phát nhạc.
@interface MRUNowPlayingViewController : UIViewController
- (void)setOnScreen:(BOOL)onScreen;
- (void)setDimmed:(BOOL)dimmed;
@end

// Khung của một "hoạt động trực tiếp" trên màn hình khóa. Từ iOS 16.1, trình phát nhạc cũng là một hoạt động trực tiếp.
@interface CSActivityItemViewController : UIViewController
- (void)setScreenOn:(BOOL)on;
@end

// Khung chứa hàng widget của màn hình khóa.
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

// iOS 16: SBHIDUISensorModeController. iOS 15: SBHIDInterface.
@interface SBHIDUISensorModeController : NSObject
- (void)_reevaluateLockStateForSource:(long long)source;
@end

// IOKit: giữ chip xử lý thức trong lúc AOD hiển thị (nếu máy ngủ sâu thì tấm nền cũng tắt).
extern int IOPMAssertionCreateWithName(CFStringRef type, uint32_t level, CFStringRef name, uint32_t *assertionID);
extern int IOPMAssertionRelease(uint32_t assertionID);

// IOKit: đọc lượng điện còn trong pin (mAh).
extern CFMutableDictionaryRef IOServiceMatching(const char *name) CF_RETURNS_RETAINED;
extern uint32_t IOServiceGetMatchingService(uint32_t port, CFDictionaryRef CF_RELEASES_ARGUMENT matching);
extern CFTypeRef IORegistryEntryCreateCFProperty(uint32_t entry, CFStringRef key, CFAllocatorRef allocator, uint32_t options) CF_RETURNS_RETAINED;
extern int IOObjectRelease(uint32_t object);

// LowPowerMode.framework: tweak liên kết kiểu "weak" trong Makefile, nên iOS tự nạp nó cùng tweak, thiếu cũng không sao.
// Không rõ chắc kiểu trả về của lệnh thứ nhất, nên lệnh có được nhận hay không thì xem lại qua NSProcessInfo. Khối
// completion phải khai báo đúng kiểu, vì iOS kiểm tra kiểu đó khi gửi lệnh sang tiến trình khác.
@interface _PMLowPowerMode : NSObject
+ (instancetype)sharedInstance;
- (void)setPowerMode:(long long)mode fromSource:(NSString *)source;
- (void)setPowerMode:(long long)mode fromSource:(NSString *)source withCompletion:(void (^)(BOOL done, NSError *error))completion;
@end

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
	AODStyleApple = 0,   // giữ đồng hồ và widget thật của màn hình khóa
	AODStyleMinimal = 1  // đồng hồ do tweak vẽ
};

static struct {
	BOOL enabled;
	AODStyle style;
	BOOL notifications;       // kiểu Giống Apple: giữ cả danh sách thông báo và trình phát nhạc
	BOOL wallpaperBlur;       // kiểu Giống Apple: hình nền ở lại trong AOD và được làm mờ, thay cho nền đen
	float wallpaperSoftness;  // 0...100 (mờ nhẹ -> mờ nặng)
	float wallpaperLight;     // 10...70 (% độ sáng hiện tại của máy, dùng khi hình nền ở lại)
	BOOL wallpaperSink;       // kiểu Giống Apple: hình nền lùi nhẹ cùng đồng hồ lúc chìm, mở máy thì trở lại cùng đồng hồ
	NSInteger timeFormat;     // kiểu Tối giản: 0 = theo máy, 1 = 24 giờ, 2 = 12 giờ
	float brightness;         // 1...40 (% độ sáng hiện tại của máy)
	NSInteger duration;       // giây, 0 = luôn bật
	BOOL lowBatteryOff;       // tắt khi pin dưới 20%
	BOOL pixelShift;
	float shiftRange;         // khoảng dịch tối đa, tính bằng pixel
	NSInteger shiftInterval;  // giây
	BOOL pocketMode;
	BOOL saver;               // bật Chế độ nguồn điện thấp của iOS trong lúc AOD hiện
	BOOL nightOff;            // không hiện AOD trong giờ nghỉ đêm
	NSInteger nightFrom;      // giờ nghỉ đêm bắt đầu và kết thúc (0...23), có thể vắt qua nửa đêm
	NSInteger nightTo;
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
	P.wallpaperBlur  = AODPreference(@"wallpaperBlur", 0, 0, 1) > 0;
	P.wallpaperSoftness = (float)AODPreference(@"wallpaperSoftness", 25, 0, 100);
	P.wallpaperLight = (float)AODPreference(@"wallpaperLight", 35, 10, 70);
	P.wallpaperSink  = AODPreference(@"wallpaperSink", 0, 0, 1) > 0;
	P.timeFormat    = (NSInteger)AODPreference(@"timeFormat", 0, 0, 2);
	P.brightness    = (float)AODPreference(@"brightness", 12, 1, 40);
	P.duration      = (NSInteger)AODPreference(@"duration", 0, 0, 3600);
	P.lowBatteryOff = AODPreference(@"lowBatteryOff", 1, 0, 1) > 0;
	P.pixelShift    = AODPreference(@"pixelShift", 1, 0, 1) > 0;
	P.shiftRange    = (float)AODPreference(@"shiftRange", 12, 2, 40);
	P.shiftInterval = (NSInteger)AODPreference(@"shiftInterval", 60, 15, 3600);
	P.pocketMode    = AODPreference(@"pocketMode", 1, 0, 1) > 0;
	P.saver         = AODPreference(@"saver", 0, 0, 1) > 0;
	P.nightOff      = AODPreference(@"nightOff", 0, 0, 1) > 0;
	P.nightFrom     = (NSInteger)AODPreference(@"nightFrom", 23, 0, 23);
	P.nightTo       = (NSInteger)AODPreference(@"nightTo", 6, 0, 23);
}

// value = nil: xóa mục đó.
static void AODStorePreference(NSString *key, id value) {
	CFPreferencesSetAppValue((__bridge CFStringRef)key, (__bridge CFPropertyListRef)value, (__bridge CFStringRef)kDomain);
	CFPreferencesAppSynchronize((__bridge CFStringRef)kDomain);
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
	bool (*gestalt)(CFStringRef question);
} Sys;

// iOS có hai hàm đặt hệ số sáng. Đo trên iPhone X chạy 16.7.16: lúc iOS đang tắt màn hình, chỉ hàm
// "silently" có tác dụng, nên dùng nó trước. Máy nào đo thấy không ăn thì tự đổi sang hàm kia.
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

// Độ sáng AOD = % độ sáng hiện tại của máy, nhưng không để chữ tối hơn mức thấp nhất mà tấm nền
// vẫn hiển thị bình thường (nếu không, ban đêm khi máy tự giảm sáng sẽ không nhìn thấy gì).
static BOOL gWallpaperStays = NO;  // hình nền đang ở lại trong AOD: mức sáng đủ đọc chữ trắng thì hình nền chỉ như một màn đen

static float AODPanelFactor(void) {
	float level = Sys.getBrightness ? Sys.getBrightness() : (float)[UIScreen mainScreen].brightness;
	float floorFactor = powf(300.0f, -MAX(0.0f, MIN(1.0f, level)));
	float wanted = gWallpaperStays ? MAX(P.brightness, P.wallpaperLight) : P.brightness;
	return MIN(1.0f, MAX(wanted / 100.0f, floorFactor));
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

// Con trỏ tới một biến BOOL riêng của đối tượng; NULL nếu bản iOS này không có hoặc đổi kiểu.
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

// Phần này được gọi từ hook ở cuối file, có thể trên luồng khác luồng chính.
static volatile BOOL gKeepPanelLit = NO;
static volatile float gPanelFactor = 0.2f;
static volatile float gPanelFade = 0.4f;  // thời gian để tấm nền về mức trên khi iOS vừa ra lệnh khác

// iOS mất 0,185 giây để tắt màn hình rồi mới khóa máy. Khóa từ Màn hình chính thì nền đen của tweak đã che dần mọi
// thứ, nên iOS 15 được rút ngắn quãng đó để đồng hồ hiện ngay khi biểu tượng vừa mất. Các bước của iOS giữ nguyên.
// Không rút ngắn hơn nữa: vừa tắt xong màn hình là iOS 15 bỏ ngay hình nền, nên lúc đó nền đen phải gần kín rồi.
static const double kQuickSleep = 0.08;
static volatile BOOL gQuickSleep = NO;

static double AODSleepDuration(double duration) {
	return gQuickSleep ? MIN(duration, kQuickSleep) : duration;
}

// iOS 15 ngắt tấm nền bằng một hàm C (hook ở cuối file). iOS 15 tự nhớ là màn hình đang tắt chứ không hỏi lại tấm
// nền, nên chỉ cần bỏ qua lệnh ngắt.
static void (*gSystemSetBlanked)(bool blanked) = NULL;

static void AODBlankFromSystem(bool blanked) {
	if (blanked && gKeepPanelLit) AODLog(@"iOS ngắt tấm nền: giữ lại");
	else if (gSystemSetBlanked) gSystemSetBlanked(blanked);
}

// iOS 15 mở máy theo hai bước: đặt tấm nền ở mức gần như tắt, vài phần trăm giây sau mới nâng sáng. AOD đang hiện thì
// giữ nguyên mức AOD tới lúc nâng sáng, để đồng hồ không chớp tối. level: mức AOD ngay trước lệnh của iOS, 0 = không có AOD.
static void AODSkipWakeDip(float factor, float level) {
	if (factor > 0.0f && factor < 0.05f && level > factor) AODSetPanelFactor(level, 0.0f);
}

// iOS vừa ra lệnh làm tối tấm nền: đặt lại mức AOD ngay sau lệnh đó, trước khi tấm nền kịp tối.
static void AODReclaimPanel(float fade) {
	if (gKeepPanelLit) AODSetPanelFactor(gPanelFactor, fade);
}

// iOS muốn ngắt tín hiệu hiển thị. Ghi nhận như đã ngắt để iOS làm tiếp các bước của nó, nhưng không
// ngắt thật. Trả về NO nếu phải để iOS tự làm.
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

// AOD gốc của Apple có được mở trên máy này không. iPhone X vốn không có, nhưng các tweak như NativeAOD
// hay ForceAOD mở được nó.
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

// Bình thường iOS 16 tắt hẳn tấm nền rồi mới khóa máy. Khi AOD gốc của Apple chạy thì chính bộ điều phối này khóa máy
// sớm hơn, ngay khi màn hình đã được che đen, rồi bỏ qua lần khóa sau đó (_didLock). Tweak dùng lại đúng bước ấy.
// Trả về nil nếu iOS không có bước này, không phải đang tắt máy, hoặc đã khóa rồi.
static SBScreenSleepCoordinator *AODSleepCoordinator(void) {
	Class cls = objc_getClass("SBScreenWakeAnimationController");
	SBScreenWakeAnimationController *controller = [cls respondsToSelector:@selector(sharedInstance)] ? [cls sharedInstance] : nil;
	if (![controller respondsToSelector:@selector(delegate)] || ![controller respondsToSelector:@selector(isSleepAnimationInProgress)]) return nil;
	SBScreenSleepCoordinator *coordinator = [controller delegate];
	BOOL *didLock = coordinator ? AODBoolIvar(coordinator, "_didLock") : NULL;
	if (!didLock || *didLock || ![coordinator respondsToSelector:@selector(_performLock)]) return nil;
	return [controller isSleepAnimationInProgress] ? coordinator : nil;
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

// Tính theo giờ trên đồng hồ của máy. Hai mốc giờ bằng nhau nghĩa là không dùng.
static BOOL AODIsNight(void) {
	if (!P.nightOff || P.nightFrom == P.nightTo) return NO;
	NSInteger hour = [[NSCalendar currentCalendar] component:NSCalendarUnitHour fromDate:[NSDate date]];
	if (P.nightFrom < P.nightTo) return hour >= P.nightFrom && hour < P.nightTo;
	return hour >= P.nightFrom || hour < P.nightTo;
}

#pragma mark - Chế độ nguồn điện thấp của iOS

// Tweak không tự tắt nhân CPU: nhân nào rảnh thì iOS đã tự ngắt điện, còn tắt cứng thì dễ làm treo máy. Chế độ nguồn điện
// thấp là cách của chính Apple để CPU chạy nhẹ lại và hoãn các việc chạy nền.
static BOOL AODLowPowerIsOn(void) {
	return [NSProcessInfo processInfo].lowPowerModeEnabled;
}

// Các lệnh chạy lần lượt trên một hàng đợi riêng: luồng chính không phải chờ, và lệnh tắt không bao giờ vượt lên trước lệnh bật.
static dispatch_queue_t AODSaverQueue(void) {
	static dispatch_queue_t queue;
	static dispatch_once_t once;
	dispatch_once(&once, ^{ queue = dispatch_queue_create("com.aodx.tweak.saver", DISPATCH_QUEUE_SERIAL); });
	return queue;
}

static void AODSetLowPower(BOOL on) {
	dispatch_async(AODSaverQueue(), ^{
		if (on) AODStorePreference(@"saverOn", @YES);  // ghi nhớ trước khi bật, phòng khi respring giữa chừng
		Class cls = objc_getClass("_PMLowPowerMode");
		_PMLowPowerMode *control = [cls respondsToSelector:@selector(sharedInstance)] ? [cls sharedInstance] : nil;
		if ([control respondsToSelector:@selector(setPowerMode:fromSource:)]) {
			[control setPowerMode:on fromSource:@"SpringBoard"];
		} else if ([control respondsToSelector:@selector(setPowerMode:fromSource:withCompletion:)]) {
			[control setPowerMode:on fromSource:@"SpringBoard" withCompletion:^(BOOL done, NSError *error) {}];
		}
	});
}

#pragma mark - Đo lượng pin đã dùng

// Chỉ đọc vài con số có sẵn ở đầu và cuối mỗi phiên AOD, không đo định kỳ.
typedef struct {
	CFAbsoluteTime time;  // 0 = chưa đo
	float percent;        // 0...1, âm = không rõ
	double charge;        // mAh còn trong pin, 0 = máy không cho đọc
	double cpu;           // số giây CPU mà SpringBoard đã dùng
	uint64_t wakeups;     // số lần SpringBoard đánh thức CPU
} AODMeter;

static AODMeter AODReadMeter(void) {
	AODMeter meter = {0};
	meter.time = CFAbsoluteTimeGetCurrent();
	meter.percent = [UIDevice currentDevice].batteryLevel;
	struct rusage usage = {0};
	getrusage(RUSAGE_SELF, &usage);
	meter.cpu = usage.ru_utime.tv_sec + usage.ru_stime.tv_sec + (usage.ru_utime.tv_usec + usage.ru_stime.tv_usec) / 1e6;
	task_power_info_data_t power = {0};
	mach_msg_type_number_t count = TASK_POWER_INFO_COUNT;
	if (task_info(mach_task_self(), TASK_POWER_INFO, (task_info_t)&power, &count) == KERN_SUCCESS) meter.wakeups = power.task_interrupt_wakeups;
	return meter;
}

static double AODBatteryCharge(void) {
	uint32_t battery = IOServiceGetMatchingService(0, IOServiceMatching("IOPMPowerSource"));
	if (!battery) return 0.0;
	id charge = CFBridgingRelease(IORegistryEntryCreateCFProperty(battery, CFSTR("AppleRawCurrentCapacity"), kCFAllocatorDefault, 0));
	IOObjectRelease(battery);
	return [charge isKindOfClass:[NSNumber class]] ? [charge doubleValue] : 0.0;
}

static NSString *AODDurationText(double seconds) {
	long minutes = (long)(seconds / 60.0);
	if (minutes < 1) return [NSString stringWithFormat:@"%.0f giây", seconds];
	if (minutes < 60) return [NSString stringWithFormat:@"%ld phút", minutes];
	NSString *hours = [NSString stringWithFormat:@"%ld giờ", minutes / 60];
	return minutes % 60 ? [hours stringByAppendingFormat:@" %ld phút", minutes % 60] : hours;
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

#pragma mark - Màn hình khóa thật trên nền đen (kiểu Giống Apple)

static const CGFloat kBlackLevel = 99999.0;   // cửa sổ đen: trên mọi cửa sổ khác của iOS
static const CGFloat kCoverLevel = 100000.0;  // màn hình khóa: ngay trên cửa sổ đen
static const CGFloat kClockZoom = 0.97;        // cụm đồng hồ lùi rất nhẹ khi màn hình chìm vào đen
static CFTimeInterval gSinkTime = 0.5;         // tắt từ màn hình khóa: mọi thứ sau đồng hồ chìm vào đen
static BOOL gWallpaperVanishes = NO;           // iOS 15: hình nền bị gỡ đi khi mở ứng dụng và khi tắt màn hình
static const CFTimeInterval kFrontTime = 0.2;  // khóa từ Màn hình chính: thời gian tối đa để mọi thứ mờ hết
static const CFTimeInterval kReturnTime = 0.35; // mở máy: cụm đồng hồ trở lại cỡ cũ
static const CFTimeInterval kReturnWithWallpaper = 0.45; // như trên, khi cả hình nền cùng trở lại: lâu hơn một chút để kịp thấy
static const CFTimeInterval kClockTime = 0.45; // khóa từ Màn hình chính: đồng hồ vừa hiện thì cả cụm chìm xuống trong chừng này

static NSString *const kHide = @"aodx.hide", *const kShow = @"aodx.show", *const kZoom = @"aodx.zoom";

static void AODReturnWallpaper(CGFloat zoom, CGPoint offset, UIImage *edge, CFTimeInterval duration);

static CABasicAnimation *AODAnimation(NSString *keyPath, id from, id to, CFTimeInterval duration) {
	CABasicAnimation *animation = [CABasicAnimation animationWithKeyPath:keyPath];
	animation.fromValue = from;
	animation.toValue = to;
	animation.duration = MAX(duration, 0.001);
	animation.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut];
	return animation;
}

// Ghi đè thứ người dùng nhìn thấy bằng một animation đứng yên, không sửa thuộc tính thật của lớp.
// iOS vẫn làm việc bình thường, và chỉ cần gỡ animation là lớp đó trở lại đúng như iOS muốn.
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

// Mở máy: một lớp đi từ cỡ và chỗ lúc AOD về cỡ và chỗ thật của nó.
static void AODReturnLayer(CALayer *layer, CGFloat zoom, CGFloat x, CGFloat y, CFTimeInterval duration) {
	[layer addAnimation:AODAnimation(@"transform.scale", @(zoom), nil, duration) forKey:kZoom];
	[layer addAnimation:AODAnimation(@"transform.translation.x", @(x), nil, duration) forKey:@"aodx.x"];
	[layer addAnimation:AODAnimation(@"transform.translation.y", @(y), nil, duration) forKey:@"aodx.y"];
}

// Lấy một thành phần bằng phương thức; bản iOS không có phương thức đó thì đọc thẳng biến.
static id AODPart(id owner, SEL getter, const char *ivar, Class expected) {
	id part = nil;
	if ([owner respondsToSelector:getter]) part = ((id (*)(id, SEL))[owner methodForSelector:getter])(owner, getter);
	if (!part) part = AODObjectIvar(owner, ivar);
	return [part isKindOfClass:expected] ? part : nil;
}

// Bộ điều khiển màn hình khóa của iOS (CSCoverSheetViewController).
static UIViewController *AODCoverSheet(void) {
	Class cls = objc_getClass("SBLockScreenManager");
	id manager = [cls respondsToSelector:@selector(sharedInstance)] ? [cls sharedInstance] : nil;
	UIViewController *cover = AODPart(manager, @selector(coverSheetViewController), "_coverSheetViewController", [UIViewController class]);
	if (cover) return cover;
	id environment = AODPart(manager, @selector(lockScreenEnvironment), "_lockScreenEnvironment", [NSObject class]);
	return AODPart(environment, @selector(rootViewController), "_rootViewController", [UIViewController class]);
}

// Đồng hồ (SBFLockScreenDateView), gồm ngày, giờ, widget dòng trên và cả đồng hồ do tweak khác gắn vào.
static UIView *AODClockView(void) {
	UIViewController *cover = AODCoverSheet();
	UIView *clock = AODPart(cover, @selector(dateView), "_dateView", [UIView class]);
	return clock ?: AODPart(cover.viewIfLoaded, @selector(dateView), "_dateView", [UIView class]);
}

static UIViewController *AODClockDisplay(void) {
	return AODPart(AODClockView(), @selector(prominentDisplayViewController), "_prominentDisplayViewController", [UIViewController class]);
}

#pragma mark - Widget của màn hình khóa

// Khi màn hình tắt, iOS báo "screenOff" cho khung chứa widget và khung này gỡ nội dung của từng widget.
// Trong lúc AOD hiện màn hình khóa thật, khung được báo là màn hình vẫn bật. Điều iOS thật sự muốn được
// ghi lại để trả về đúng như thế khi AOD kết thúc.
static BOOL gKeepWidgets = NO;
static BOOL gAdjustingWidgets = NO;  // lệnh đang chạy là của tweak, không phải của iOS
static const void *kWidgetsWantedOff = &kWidgetsWantedOff;

// Gọi từ hook của -setScreenOff:. Trả về giá trị sẽ đưa cho iOS.
static BOOL AODWidgetsShouldTurnOff(id container, BOOL off) {
	if (!gAdjustingWidgets) objc_setAssociatedObject(container, kWidgetsWantedOff, @(off), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
	return off && !gKeepWidgets;
}

// Hàng widget dưới đồng hồ, và widget một dòng cạnh ngày (dọc, ngang).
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
		// Lúc tắt: chỉ tắt nếu chính iOS đã muốn thế. Lúc bật: ghi nhớ là iOS đang để tắt.
		if (off && ![objc_getAssociatedObject(container, kWidgetsWantedOff) boolValue]) continue;
		if (!off) objc_setAssociatedObject(container, kWidgetsWantedOff, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
		[container setScreenOff:off];
		AODLog(@"widget: %@", off ? @"trả về trạng thái tắt" : @"bật lại nội dung");
	}
	gAdjustingWidgets = NO;
}

#pragma mark - Trình phát nhạc của màn hình khóa

// Khi màn hình tắt, trình phát nhạc cũng ngừng hoạt động (onScreen = NO) hoặc chuyển sang kiểu rút gọn
// (dimmed = YES): mất phần thời gian, và nếu khóa từ Màn hình chính thì chỉ còn cái khung vì nội dung chưa
// được nạp. Cách giữ giống hệt phần widget: trong lúc AOD hiện, trình phát được báo là màn hình vẫn bật, còn
// điều iOS thật sự muốn được ghi lại để trả về đúng như thế.
static const void *kMusicWantedOff = &kMusicWantedOff;
static const void *kMusicWantedDim = &kMusicWantedDim;

// Vùng chứa thông báo và trình phát nhạc.
static UIView *AODMusicArea(void) {
	if (!P.notifications) return nil;
	UIViewController *list = AODPart(AODCoverSheet(), @selector(mainPageContentViewController), "_mainPageContentViewController", [UIViewController class]);
	return list.viewIfLoaded;
}

// Gọi từ hook của -setOnScreen: và -setDimmed:. asleep là điều iOS muốn, trả về điều sẽ đưa cho trình phát.
// Chỉ áp dụng cho trình phát trên màn hình khóa, không đụng tới Trung tâm điều khiển.
static BOOL AODMusicShouldSleep(UIViewController *player, const void *wanted, BOOL asleep) {
	if (!gAdjustingWidgets) objc_setAssociatedObject(player, wanted, @(asleep), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
	if (!asleep || !gKeepWidgets) return asleep;
	UIView *area = AODMusicArea();
	return !(area && [player.viewIfLoaded isDescendantOfView:area]);
}

static MRUNowPlayingViewController *AODMusicPlayerIn(UIView *view, Class cls, NSInteger depth) {
	UIResponder *owner = view.nextResponder;
	if ([owner isKindOfClass:cls]) return (MRUNowPlayingViewController *)owner;
	if (depth <= 0) return nil;
	for (UIView *subview in view.subviews) {
		MRUNowPlayingViewController *player = AODMusicPlayerIn(subview, cls, depth - 1);
		if (player) return player;
	}
	return nil;
}

static MRUNowPlayingViewController *AODMusicPlayer(void) {
	Class cls = objc_getClass("MRUNowPlayingViewController");
	UIView *area = cls ? AODMusicArea() : nil;
	return area ? AODMusicPlayerIn(area, cls, 24) : nil;
}

// Từ iOS 16.1, trình phát nhạc của màn hình khóa do một tiến trình khác vẽ, SpringBoard chỉ giữ cái khung. Màn hình tắt thì
// khung báo tiến trình kia ngừng vẽ: khóa từ Màn hình chính chỉ còn khung trống, khóa từ màn hình khóa thì mất tên ca sĩ và
// thời gian. Cách giữ vẫn thế: trong lúc AOD hiện, khung được báo là màn hình vẫn bật.
static const void *kActivityWantedOff = &kActivityWantedOff;

static NSHashTable<CSActivityItemViewController *> *AODActivities(void) {
	static NSHashTable *activities;
	if (!activities) activities = [NSHashTable weakObjectsHashTable];
	return activities;
}

// Gọi từ hook của -setScreenOn:. Trả về giá trị sẽ đưa cho iOS.
static BOOL AODActivityShouldStayOn(CSActivityItemViewController *activity, BOOL on) {
	[AODActivities() addObject:activity];
	if (!gAdjustingWidgets) objc_setAssociatedObject(activity, kActivityWantedOff, @(!on), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
	return on || (gKeepWidgets && P.notifications);
}

static void AODTurnActivities(BOOL off) {
	if (!off && !P.notifications) return;
	for (CSActivityItemViewController *activity in AODActivities().allObjects) {
		BOOL *isOn = AODBoolIvar(activity, "_screenOn");
		if (!isOn || *isOn == !off) continue;
		// Lúc tắt: chỉ tắt nếu chính iOS đã muốn thế. Lúc bật: ghi nhớ là iOS đang để tắt.
		if (off && ![objc_getAssociatedObject(activity, kActivityWantedOff) boolValue]) continue;
		if (!off) objc_setAssociatedObject(activity, kActivityWantedOff, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
		gAdjustingWidgets = YES;
		[activity setScreenOn:!off];
		gAdjustingWidgets = NO;
		AODLog(@"hoạt động trực tiếp: %@", off ? @"trả về trạng thái tắt" : @"bật lại nội dung");
	}
}

static void AODTurnMusic(BOOL off) {
	AODTurnActivities(off);
	MRUNowPlayingViewController *player = AODMusicPlayer();
	if (!player) return;
	const struct { const char *ivar; const void *wanted; SEL setter; BOOL asleep; } flags[] = {
		{ "_onScreen", kMusicWantedOff, @selector(setOnScreen:), NO },
		{ "_dimmed", kMusicWantedDim, @selector(setDimmed:), YES },
	};
	for (size_t i = 0; i < sizeof(flags) / sizeof(flags[0]); i++) {
		BOOL *value = AODBoolIvar(player, flags[i].ivar);
		if (!value || ![player respondsToSelector:flags[i].setter]) continue;
		BOOL sleeping = (*value == flags[i].asleep);
		if (sleeping == off) continue;
		// Lúc tắt: chỉ tắt nếu chính iOS đã muốn thế. Lúc bật: ghi nhớ là iOS đang để tắt.
		if (off && ![objc_getAssociatedObject(player, flags[i].wanted) boolValue]) continue;
		if (!off) objc_setAssociatedObject(player, flags[i].wanted, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
		gAdjustingWidgets = YES;
		BOOL newValue = off ? flags[i].asleep : !flags[i].asleep;
		if (i == 0) [player setOnScreen:newValue];
		else [player setDimmed:newValue];
		gAdjustingWidgets = NO;
		AODLog(@"trình phát nhạc: %s -> %d", flags[i].ivar, newValue);
	}
}

// Phần thời gian của bài hát tự vẽ lại theo từng khung hình của màn hình (60 lần mỗi giây), trong khi chữ trên đó mỗi
// giây mới đổi một lần. Lúc AOD hiện thì cho nó chạy đúng 1 lần mỗi giây, AOD hết thì trả lại nhịp cũ.
static __weak CADisplayLink *gMusicLink;  // bộ đếm khung hình đang bị làm chậm
static CAFrameRateRange gMusicRate;       // nhịp cũ của nó

static UIView *AODSubviewOfClass(UIView *view, Class cls, NSInteger depth) {
	if ([view isKindOfClass:cls]) return view;
	if (depth <= 0) return nil;
	for (UIView *subview in view.subviews) {
		UIView *found = AODSubviewOfClass(subview, cls, depth - 1);
		if (found) return found;
	}
	return nil;
}

static void AODRestoreMusicRate(void) {
	gMusicLink.preferredFrameRateRange = gMusicRate;
	gMusicLink = nil;
}

// Được gọi lại mỗi phút, vì iOS có thể tạo bộ đếm mới khi đổi bài hoặc khi nhạc bắt đầu phát giữa chừng.
static void AODSlowMusicRate(void) {
	Class cls = objc_getClass("MRUNowPlayingTimeControlsView");
	UIView *timeView = cls ? AODSubviewOfClass(AODMusicPlayer().viewIfLoaded, cls, 12) : nil;
	CADisplayLink *link = AODPart(timeView, @selector(displayLink), "_displayLink", [CADisplayLink class]);
	if (!link || link.preferredFrameRateRange.preferred == 1.0f) return;
	AODRestoreMusicRate();
	gMusicLink = link;
	gMusicRate = link.preferredFrameRateRange;
	link.preferredFrameRateRange = CAFrameRateRangeMake(1.0f, 1.0f, 1.0f);
	AODLog(@"trình phát nhạc: phần thời gian vẽ 1 lần mỗi giây");
}

@interface AODStage : NSObject
@property (nonatomic, readonly) BOOL raised;
@property (nonatomic, readonly) CGPoint offset;  // độ dịch chống lưu ảnh hiện tại
@property (nonatomic, readonly) CGFloat coverLevel;  // mức thật của cửa sổ màn hình khóa
@property (nonatomic) BOOL wallpaperStays;  // hình nền đang hiện trong AOD: mở máy không được tối đi nhịp nào
@property (nonatomic, strong) UIImage *wallpaperEdge;  // khác nil: hình nền đã chìm theo đồng hồ, mở máy thì cho nó trở lại cùng lúc
- (void)keepWidgets;
- (void)restWidgets;
- (BOOL)raiseFromLockScreen:(BOOL)fromLockScreen;
- (void)hold;
- (void)updateClock;
- (void)shift;
- (void)stepBackWithin:(CFTimeInterval)duration;
- (void)lowerForWake;
- (void)lowerSilently;
- (void)recordLayout;
- (NSString *)layoutDescription;
@end

@implementation AODStage {
	__weak UIWindow *_coverWindow;
	__weak SBFLockScreenDateView *_whiteClock;  // đồng hồ đang được đổi sang chữ trắng
	UIColor *_clockColor;                       // màu chữ trước đó, nil = theo hình nền
	CGFloat _originalLevel;
	NSHashTable<CALayer *> *_hiddenLayers, *_shownLayers;
	NSHashTable<UIView *> *_unhiddenViews;
	__weak UIVisualEffectView *_wakeEffect;  // lớp iOS dùng để cho màn hình khóa sáng dần từ đen
	BOOL _lowering;
	CADisplayLink *_wakeLink;
	CFTimeInterval _wakeStart;
	NSUInteger _generation;
	NSInteger _dx, _dy;
	NSString *_lastLayout;
}

- (CGFloat)coverLevel {
	return _originalLevel;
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
	AODTurnMusic(NO);
}

// Màn hình vẫn tắt nhưng AOD không hiện nữa: để widget nghỉ như iOS muốn.
- (void)restWidgets {
	AODRestoreMusicRate();
	if (!gKeepWidgets) return;
	gKeepWidgets = NO;
	AODTurnWidgets(YES);
	AODTurnMusic(YES);
}

#pragma mark Đưa lên

// Cả cụm đồng hồ, ngày, widget, thông báo lùi nhẹ ra xa, rồi giữ nguyên cỡ đó tới khi mở máy.
- (void)stepBackWithin:(CFTimeInterval)duration {
	CALayer *layer = _coverWindow.layer;
	if (_raised && ![layer animationForKey:kZoom]) AODHold(layer, kZoom, @"transform.scale", @1, @(kClockZoom), duration);
}

// Trả về NO nếu màn hình khóa chưa sẵn sàng (chưa được dựng xong, hoặc bản iOS này khác cấu trúc).
- (BOOL)raiseFromLockScreen:(BOOL)fromLockScreen {
	[self finishLowering];
	if (_raised) return YES;
	UIWindow *window = AODCoverSheet().viewIfLoaded.window;
	if (!window || window.hidden || !self.viewsToKeep.count) return NO;

	_raised = YES;
	_coverWindow = window;
	_originalLevel = window.windowLevel;
	[self keepWidgets];
	_dx = _dy = 0;
	_offset = CGPointZero;
	[self updateClock];
	[self holdWithFade:fromLockScreen ? 0.25 : 0.0];

	// Đồng hồ hiện ngay ở mức sáng đầy đủ, dù khóa từ màn hình khóa hay từ Màn hình chính; phần còn lại mới chìm vào đen sau đó.
	AODHold(window.layer, kShow, @"opacity", @1, @1, 0.0);
	window.windowLevel = kCoverLevel;
	return YES;
}

// Khung hiệu ứng của iOS vẽ nội dung qua chính lớp nền của nó: nội dung chỉ là mặt nạ (độ mờ 0), phần
// nhìn thấy là lớp nền. Vì vậy phải giữ nguyên cả khung, không tách riêng nội dung bên trong ra. Hàng
// widget nằm trong khung như thế, cả ở vị trí gốc lẫn khi Liquid (Gl)ass đưa nó xuống đáy màn hình.
- (UIView *)wholeEffectAround:(UIView *)view {
	Class vibrancy = objc_getClass("BSUIVibrancyEffectView");
	UIView *stop = AODCoverSheet().viewIfLoaded, *whole = view;
	for (UIView *parent = view.superview; parent && parent != stop; parent = parent.superview) {
		if ((vibrancy && [parent isKindOfClass:vibrancy]) || [parent isKindOfClass:[UIVisualEffectView class]]) whole = parent;
	}
	return whole;
}

// Đồng hồ, hàng widget, và danh sách thông báo nếu được bật trong Cài đặt.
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

// iOS có thể thêm hoặc ẩn/hiện các phần của màn hình khóa sau khi tắt màn hình, nên hàm này được gọi
// lại vài lần. Phần nào đã xử lý rồi thì bỏ qua.
- (void)hold {
	UIWindow *window = _coverWindow;
	if (!_raised || !window) return;
	if (gKeepWidgets) {
		AODTurnWidgets(NO);
		AODTurnMusic(NO);
		AODSlowMusicRate();
	}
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

	// Bên trong đồng hồ, iOS chỉnh độ mờ của riêng phần giờ và phần ngày. iOS 15 chưa có khung riêng cho hai
	// phần này, chúng nằm ngay trong đồng hồ.
	UIView *display = AODClockDisplay().viewIfLoaded ?: AODClockView();
	UIView *timeView = AODPart(display, @selector(timeView), "_timeView", [UIView class]) ?: AODObjectIvar(display, "_timeLabel");
	if (timeView) [self keepVisible:timeView.layer];
	// Dòng ngày: bỏ qua nếu iOS đang tạm thay nó bằng dòng khác (ví dụ "80% đã sạc").
	UIView *dateLine = AODPart(display, @selector(subtitleView), "_subtitleView", [UIView class]) ?: AODObjectIvar(display, "_dateSubtitleView");
	BOOL replaced = AODObjectIvar(display, "_customSubtitleView") || AODObjectIvar(display, "_transientSubtitleView");
	if (dateLine && !replaced) [self keepVisible:dateLine.layer];
	[self whitenClock];
}

// Hình nền sáng thì iOS 15 vẽ đồng hồ bằng chữ tối, trên nền đen sẽ không thấy gì. Trong lúc AOD hiện, chữ được
// đổi sang trắng rồi trả lại đúng màu cũ khi mở máy.
- (void)whitenClock {
	SBFLockScreenDateView *clock = (SBFLockScreenDateView *)AODClockView();
	if (_whiteClock || AODClockDisplay() || ![clock respondsToSelector:@selector(textColor)] || ![clock respondsToSelector:@selector(setTextColor:)] || ![clock respondsToSelector:@selector(legibilitySettings)]) return;
	UIColor *color = [clock textColor] ?: [[clock legibilitySettings] primaryColor];
	CGFloat red = 1.0, green = 1.0, blue = 1.0;
	if (![color getRed:&red green:&green blue:&blue alpha:NULL] || 0.3 * red + 0.59 * green + 0.11 * blue > 0.5) return;
	_whiteClock = clock;
	_clockColor = [clock textColor];
	[clock setTextColor:[UIColor whiteColor]];
}

- (void)restoreClockColor {
	[_whiteClock setTextColor:_clockColor];
	_whiteClock = nil;
	_clockColor = nil;
}

// Duyệt từ cửa sổ xuống: nhánh nào không chứa thứ cần giữ thì ẩn cả nhánh (nút đèn pin, camera, thanh
// Home, ổ khóa, hình nền phụ...). Cách này không phụ thuộc tên của từng thành phần.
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

// Animation thêm sau cùng sẽ quyết định kết quả, nên thêm lại nếu iOS vừa chèn animation của nó.
- (void)keepVisible:(CALayer *)layer {
	if ([layer animationForKey:kHide]) {
		[layer removeAnimationForKey:kHide];
		[_hiddenLayers removeObject:layer];
	}
	if ([layer.animationKeys.lastObject isEqualToString:kShow]) return;
	AODHold(layer, kShow, @"opacity", @1, @1, 0.0);
	[_shownLayers addObject:layer];
}

// iOS ngừng cập nhật đồng hồ khi màn hình tắt, nên tweak nhờ chính đồng hồ đó cập nhật mỗi phút.
- (void)updateClock {
	NSDate *now = [NSDate date];
	id controller = AODPart(AODCoverSheet(), @selector(dateViewController), "_dateViewController", [UIViewController class]);
	if ([controller respondsToSelector:@selector(updateTimeNow)]) [controller updateTimeNow];
	id clock = AODClockView();
	if ([clock respondsToSelector:@selector(setDate:)]) [clock setDate:now];
	id display = AODClockDisplay();
	if ([display respondsToSelector:@selector(setDisplayDate:)]) [display setDisplayDate:now];
}

// Chống lưu ảnh: dịch cả cụm vài pixel. "sublayerTransform" của cửa sổ không được iOS dùng tới.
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
	_offset = CGPointMake(dx / scale, dy / scale);
	_coverWindow.layer.sublayerTransform = CATransform3DMakeTranslation(_offset.x, _offset.y, 0.0);
}

#pragma mark Trả lại

// iOS đang bật màn hình: các phần đã ẩn hiện dần trở lại.
- (void)lowerForWake {
	AODRestoreMusicRate();
	gKeepWidgets = NO;  // iOS sắp tự báo cho widget là màn hình đã bật
	if (!_raised) return;
	_raised = NO;
	_lowering = YES;
	[self restoreClockColor];
	[self updateClock];

	[self returnFromDistance];
	for (CALayer *layer in _hiddenLayers.allObjects) {
		UIVisualEffectView *effect = (UIVisualEffectView *)layer.delegate;
		if (_wallpaperStays && [effect isKindOfClass:[UIVisualEffectView class]] && CGSizeEqualToSize(effect.bounds.size, _coverWindow.bounds.size)) {
			_wakeEffect = effect;  // hình nền đang sáng sẵn, nên giữ lớp này ẩn tới khi iOS làm xong hiệu ứng
			continue;
		}
		AODRelease(layer, kHide, @"opacity", _wallpaperStays ? 0.4 : 0.25);
	}
	[_hiddenLayers removeAllObjects];

	_wakeStart = CACurrentMediaTime();
	_wakeLink = [CADisplayLink displayLinkWithTarget:self selector:@selector(wakeTick)];
	[_wakeLink addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
	NSUInteger generation = _generation;
	dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.8 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
		if (self->_generation == generation) [self finishLowering];
	});
}

// Mở máy: cụm đồng hồ trở lại cỡ và chỗ cũ. Trong AOD thì cả cửa sổ cùng lùi, nhưng lúc này chỉ những gì đang hiện được
// chuyển động, vì trong cửa sổ còn có lớp hiệu ứng mở máy của iOS: nó phải phủ kín màn hình ngay từ đầu, nếu không quanh
// mép sẽ lộ một viền sáng.
- (void)returnFromDistance {
	UIWindow *window = _coverWindow;
	CALayer *root = window.layer;
	CGFloat zoom = [root animationForKey:kZoom] ? [[(root.presentationLayer ?: root) valueForKeyPath:@"transform.scale"] doubleValue] : 1.0;
	CGFloat dx = root.sublayerTransform.m41, dy = root.sublayerTransform.m42;
	CFTimeInterval duration = _wallpaperEdge ? kReturnWithWallpaper : kReturnTime;
	[root removeAnimationForKey:kZoom];
	root.sublayerTransform = CATransform3DIdentity;

	NSMutableSet<UIView *> *parts = [NSMutableSet set];
	for (UIView *view in self.viewsToKeep) [parts addObject:[self movablePartAround:view]];
	CGPoint middle = CGPointMake(CGRectGetMidX(window.bounds), CGRectGetMidY(window.bounds));
	for (UIView *part in parts) {
		CGPoint center = [part.superview convertPoint:part.center toView:window];
		CGFloat x = (zoom - 1.0) * (center.x - middle.x) + zoom * dx, y = (zoom - 1.0) * (center.y - middle.y) + zoom * dy;
		AODReturnLayer(part.layer, zoom, x, y, duration);
	}
	if (_wallpaperEdge) AODReturnWallpaper(zoom, CGPointMake(zoom * dx, zoom * dy), _wallpaperEdge, duration);
}

// Phần lớn nhất quanh view mà bên trong không có lớp nền nào của iOS đang bị ẩn.
- (UIView *)movablePartAround:(UIView *)view {
	UIWindow *window = _coverWindow;
	for (UIView *parent = view.superview; parent && parent != window; parent = parent.superview) {
		for (UIView *sibling in parent.subviews) {
			if (CGSizeEqualToSize(sibling.bounds.size, window.bounds.size) && [_hiddenLayers containsObject:sibling.layer]) return view;
		}
		view = parent;
	}
	return view;
}

// Mỗi lần mở máy, iOS cho đồng hồ mờ dần hiện ra. Đồng hồ đang hiện sẵn, nên giữ nó đứng yên trong lúc
// đó cho khỏi chớp.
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
	AODRelease(_wakeEffect.layer, kHide, @"opacity", _wakeEffect.effect ? 0.2 : 0.0);
	_wakeEffect = nil;
	[self restoreLevel];
	[self releaseShownLayers];
	[_unhiddenViews removeAllObjects];
}

// Kết thúc AOD khi màn hình vẫn tắt: trả mọi thứ về ngay, không cần hiệu ứng.
- (void)lowerSilently {
	[self finishLowering];
	[self restWidgets];
	if (!_raised) return;
	_raised = NO;
	[self restoreClockColor];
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

// Ghi lại cấu trúc màn hình khóa (chỉ tên lớp, độ mờ và vị trí, không có nội dung) để tìm lỗi từ xa.
- (void)recordLayout {
	NSMutableArray<NSString *> *lines = [NSMutableArray array];
	if ([UIWindow respondsToSelector:@selector(allWindowsIncludingInternalWindows:onlyVisibleWindows:)]) {
		for (UIWindow *window in [UIWindow allWindowsIncludingInternalWindows:YES onlyVisibleWindows:YES]) {
			[lines addObject:[NSString stringWithFormat:@"cửa sổ %@ mức %.0f mờ %.2f", [window class], window.windowLevel, window.alpha]];
		}
	}
	MRUNowPlayingViewController *player = AODMusicPlayer();
	BOOL *onScreen = player ? AODBoolIvar(player, "_onScreen") : NULL, *dimmed = player ? AODBoolIvar(player, "_dimmed") : NULL;
	[lines addObject:[NSString stringWithFormat:@"trình phát nhạc %@ onScreen=%d dimmed=%d", player ? @"có" : @"không có", onScreen ? *onScreen : -1, dimmed ? *dimmed : -1]];
	for (CSActivityItemViewController *activity in AODActivities().allObjects) {
		BOOL *isOn = AODBoolIvar(activity, "_screenOn");
		[lines addObject:[NSString stringWithFormat:@"hoạt động trực tiếp screenOn=%d trong cây=%d", isOn ? *isOn : -1, activity.viewIfLoaded.window != nil]];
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

#pragma mark - Hình nền trong AOD

// Cửa sổ hình nền của iOS: iOS 15 dùng _SBWallpaperWindow, iOS 16 dùng _SBWallpaperSecureWindow.
static UIWindow *AODWallpaperWindow(void) {
	if (![UIWindow respondsToSelector:@selector(allWindowsIncludingInternalWindows:onlyVisibleWindows:)]) return nil;
	UIWindow *found = nil;
	for (UIWindow *window in [UIWindow allWindowsIncludingInternalWindows:YES onlyVisibleWindows:YES]) {
		if (window.screen != [UIScreen mainScreen] || ![NSStringFromClass([window class]) containsString:@"Wallpaper"]) continue;
		if (!found || window.windowLevel > found.windowLevel) found = window;
	}
	return found;
}

static CGContextRef AODCreateBitmap(size_t width, size_t height) {
	CGColorSpaceRef space = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
	CGContextRef context = CGBitmapContextCreate(NULL, width, height, 8, 0, space, (CGBitmapInfo)kCGImageAlphaPremultipliedFirst | kCGBitmapByteOrder32Little);
	CGColorSpaceRelease(space);
	if (context) CGContextSetInterpolationQuality(context, kCGInterpolationMedium);
	return context;
}

// Chụp không được thì iOS trả về ảnh đen tuyền.
static BOOL AODImageIsBlack(UIImage *image) {
	CGContextRef context = AODCreateBitmap(24, 48);
	if (!context) return YES;
	CGContextDrawImage(context, CGRectMake(0.0, 0.0, 24.0, 48.0), image.CGImage);
	const uint8_t *pixels = CGBitmapContextGetData(context);
	size_t stride = CGBitmapContextGetBytesPerRow(context);
	BOOL black = YES;
	for (size_t y = 0; y < 48 && black; y++) {
		for (size_t x = 0; x < 24 && black; x++) {
			const uint8_t *pixel = pixels + y * stride + x * 4;
			black = pixel[0] < 10 && pixel[1] < 10 && pixel[2] < 10;
		}
	}
	CGContextRelease(context);
	return black;
}

// Làm mờ kiểu Gauss bằng ba lượt làm mờ kiểu hộp. radius tính bằng điểm ảnh. Cỡ hộp phải là số lẻ, nên pha hai cỡ liền nhau
// để thanh trượt nhích chút nào thì độ mờ đổi chút đó.
static BOOL AODBlurBitmap(CGContextRef context, double radius) {
	size_t height = CGBitmapContextGetHeight(context), stride = CGBitmapContextGetBytesPerRow(context);
	vImage_Buffer source = { CGBitmapContextGetData(context), height, CGBitmapContextGetWidth(context), stride }, target = source;
	target.data = malloc(stride * height);
	if (!target.data) return NO;
	void *spare = target.data;
	uint32_t box = (uint32_t)floor(sqrt(4.0 * radius * radius + 1.0));
	if (box % 2 == 0) box--;
	long smaller = lround((12.0 * radius * radius - 3.0 * box * box - 12.0 * box - 9.0) / (-4.0 * box - 4.0));
	for (long pass = 0; pass < 3; pass++) {
		uint32_t kernel = pass < smaller ? box : box + 2;
		if (kernel < 3) continue;
		vImageBoxConvolve_ARGB8888(&source, &target, NULL, 0, 0, kernel, kernel, NULL, kvImageEdgeExtend);
		vImage_Buffer swap = source;
		source = target;
		target = swap;
	}
	if (source.data == spare) memcpy(target.data, source.data, stride * height);
	free(spare);
	return YES;
}

static const CGFloat kPaperMargin = 30.0;  // ảnh rộng hơn màn hình chừng này mỗi bên, để lùi và dịch chống lưu ảnh mà không hở mép

// Ảnh để bày ra, có thêm lề là các điểm ở mép ảnh kéo dài ra ngoài: cả ảnh lùi lại thì quanh màn hình không hở, còn phần giữa
// vẫn khớp từng điểm với hình nền thật. blur tính bằng điểm, 0 là giữ nét. Làm mờ một lần rồi dùng ảnh tĩnh, không dùng lớp
// kính mờ của iOS: lớp đó phải tính lại mỗi khi màn hình vẽ.
static UIImage *AODPaperImage(UIImage *image, CGFloat blur, CGFloat scale) {
	size_t margin = (size_t)lround(kPaperMargin * scale), width = (size_t)lround(image.size.width * scale), height = (size_t)lround(image.size.height * scale);
	size_t columns = width + 2 * margin, rows = height + 2 * margin;
	CGContextRef context = width > 0 && height > 0 ? AODCreateBitmap(columns, rows) : NULL;
	if (!context) return nil;
	CGContextDrawImage(context, CGRectMake(margin, margin, width, height), image.CGImage);
	uint8_t *pixels = CGBitmapContextGetData(context);
	size_t stride = CGBitmapContextGetBytesPerRow(context);
	for (size_t y = margin; y < margin + height; y++) {
		uint32_t *line = (uint32_t *)(pixels + y * stride);
		for (size_t x = 0; x < margin; x++) {
			line[x] = line[margin];
			line[columns - 1 - x] = line[margin + width - 1];
		}
	}
	for (size_t y = 0; y < margin; y++) {
		memcpy(pixels + y * stride, pixels + margin * stride, stride);
		memcpy(pixels + (rows - 1 - y) * stride, pixels + (margin + height - 1) * stride, stride);
	}
	UIImage *result = nil;
	if (blur <= 0.0 || AODBlurBitmap(context, blur * scale)) {
		CGImageRef picture = CGBitmapContextCreateImage(context);
		if (picture) result = [UIImage imageWithCGImage:picture];
		CGImageRelease(picture);
	}
	CGContextRelease(context);
	return result;
}

// Tìm theo tên lớp của view, hoặc của view controller giữ nó.
static UIView *AODFindView(UIView *view, NSString *name, BOOL visible, NSInteger depth) {
	if (visible && (view.hidden || view.alpha < 0.01)) return nil;
	UIResponder *owner = view.nextResponder;
	if ([NSStringFromClass([view class]) isEqualToString:name]) return view;
	if ([owner isKindOfClass:[UIViewController class]] && [NSStringFromClass([owner class]) isEqualToString:name]) return view;
	if (depth <= 0) return nil;
	for (UIView *subview in view.subviews) {
		UIView *found = AODFindView(subview, name, visible, depth - 1);
		if (found) return found;
	}
	return nil;
}

// iOS 16 tách phần nổi của hình nền (chủ thể đứng trước đồng hồ) ra một lớp riêng, ở màn hình khóa thì cửa sổ của màn
// hình khóa chiếu lớp đó lên nên ảnh chụp cửa sổ hình nền bị thiếu. Bản gốc vẫn nằm ẩn trong cửa sổ hình nền, vẽ thêm từ đó.
static UIView *AODFloatingWallpaper(UIWindow *wallpaper) {
	UIWindow *cover = AODCoverSheet().viewIfLoaded.window;
	if (!cover || cover == wallpaper || !AODFindView(cover, @"PBUIPosterFloatingLayerReplica", YES, 8)) return nil;
	return AODFindView(wallpaper, @"PBUIPosterFloatingView", NO, 14);
}

static UIImage *AODDrawWallpaper(UIView *view, UIView *floating, CGFloat scale) {
	UIGraphicsImageRendererFormat *format = [UIGraphicsImageRendererFormat preferredFormat];
	format.opaque = YES;
	format.scale = scale;
	format.preferredRange = UIGraphicsImageRendererFormatRangeStandard;
	UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:view.bounds.size format:format];
	UIImage *image = [renderer imageWithActions:^(UIGraphicsImageRendererContext *context) {
		[view drawViewHierarchyInRect:view.bounds afterScreenUpdates:NO];
		[floating drawViewHierarchyInRect:[floating convertRect:floating.bounds toView:view] afterScreenUpdates:NO];
	}];
	return AODImageIsBlack(image) ? nil : image;
}

static BOOL AODAppIsOpen(void) {
	SpringBoard *board = (SpringBoard *)[UIApplication sharedApplication];
	return [board respondsToSelector:@selector(_accessibilityFrontMostApplication)] && [board _accessibilityFrontMostApplication];
}

// iOS 16 luôn giữ sẵn một ảnh của hình nền màn hình khóa, đủ cả phần nổi. Ở Màn hình chính và trong ứng dụng thì phải dùng ảnh
// này: lúc đó iOS phóng hình nền to thêm vài phần trăm, chụp lại thì lệch cỡ với màn hình khóa.
static UIImage *AODLockWallpaperPicture(UIWindow *wallpaper, CGFloat scale) {
	UIView *lock = AODFindView(wallpaper, @"PBUIPosterLockViewController", NO, 8);
	UIView *holder = lock ? AODFindView(lock, @"PBUISnapshotReplicaView", NO, 4) : nil;
	UIImage *picture = nil;
	for (UIImageView *view in holder.subviews) {
		if ([view isKindOfClass:[UIImageView class]] && view.image) picture = view.image;
	}
	CGSize size = wallpaper.bounds.size;
	if (!picture || fabs(picture.size.width / picture.size.height - size.width / size.height) > 0.01) return nil;
	UIGraphicsImageRendererFormat *format = [UIGraphicsImageRendererFormat preferredFormat];
	format.opaque = YES;
	format.scale = scale;
	format.preferredRange = UIGraphicsImageRendererFormatRangeStandard;
	UIImage *image = [[[UIGraphicsImageRenderer alloc] initWithSize:size format:format] imageWithActions:^(UIGraphicsImageRendererContext *context) {
		[picture drawInRect:(CGRect){ CGPointZero, size }];
	}];
	return AODImageIsBlack(image) ? nil : image;
}

// Lấy ảnh hình nền. locked: phải là hình nền của màn hình khóa, kể cả khi đang hiện hình nền của Màn hình chính.
static UIImage *AODWallpaperImage(BOOL locked, CGFloat scale) {
	UIWindow *window = AODWallpaperWindow();
	if (!window) {
		AODLog(@"hình nền: không thấy cửa sổ hình nền");
		return nil;
	}
	CFTimeInterval start = CACurrentMediaTime();
	NSString *source = @"ảnh iOS giữ sẵn";
	UIImage *image = locked && !AODDeviceIsLocked() ? AODLockWallpaperPicture(window, scale) : nil;
	if (!image) {
		UIView *floating = AODFloatingWallpaper(window);
		image = AODDrawWallpaper(window, floating, scale);
		source = floating ? @"cửa sổ hình nền + phần nổi" : @"cửa sổ hình nền";
	}
	if (gWallpaperVanishes && P.wallpaperBlur) {
		// Đang mở ứng dụng thì không có gì để chụp: dùng lại ảnh của lần trước.
		static UIImage *last = nil;
		if (image) {
			last = image;
		} else if (AODAppIsOpen()) {
			image = last;
			source = @"lần trước";
		}
	}
	AODLog(@"hình nền: %@ từ %@, cỡ %.2f, %.0f ms", image ? @"lấy" : @"ảnh đen", source, scale, (CACurrentMediaTime() - start) * 1000.0);
	return image;
}

// Hình nền nằm ngay sau đồng hồ, trong cửa sổ đen của tweak. Đây là ảnh chụp, vì hình nền thật có thể bị iOS gỡ đi lúc nào
// không hay khi màn hình đã tắt.
@interface AODPaperView : UIView
+ (instancetype)paperWithFrame:(CGRect)frame;
@property (nonatomic, readonly) BOOL stays;  // ở lại trong AOD, không chìm hẳn vào đen
@property (nonatomic, readonly) UIImage *edge;  // hình nền của màn hình khóa có thêm lề, để lót quanh mép lúc mở máy
- (void)sinkWithin:(CFTimeInterval)duration;
- (void)riseWithin:(CFTimeInterval)duration;
- (void)moveBy:(CGPoint)offset;
@end

// Thanh trượt từ mờ nhẹ tới mờ nặng: nửa đầu đổi rất từ tốn, vì mờ nhẹ là chỗ mắt dễ nhận ra khác biệt nhất.
static CGFloat AODPaperBlur(void) {
	return 1.2 + 11.8 * pow(P.wallpaperSoftness / 100.0, 1.5);
}

// Hình nền tối hơn đồng hồ một chút để chữ vẫn nổi. Ánh sáng giảm bao nhiêu phần thì giá trị màu chỉ giảm theo căn 2,2, như
// cách màn hình đổi màu thành ánh sáng. Không tính điều này thì "30%" trên giấy chỉ còn 7% trên màn hình.
static CGFloat AODPaperShade(void) {
	CGFloat light = 0.55 * MIN(1.0, P.wallpaperLight / MAX(P.wallpaperLight, P.brightness));
	return 1.0 - pow(light, 1.0 / 2.2);
}

@implementation AODPaperView {
	UIImageView *_picture;
	UIView *_shade;
	BOOL _rising;
}

+ (instancetype)paperWithFrame:(CGRect)frame {
	if (!P.wallpaperBlur && !P.wallpaperSink) return nil;
	CFTimeInterval start = CACurrentMediaTime();
	// Ảnh càng mờ thì càng ít chi tiết nhỏ nên vẽ càng bé, vừa nhanh vừa nhẹ bộ nhớ. Ảnh nét chỉ hiện nửa giây lúc chìm. Luôn
	// chụp ở cỡ chẵn: cỡ lẻ thì hàng điểm ảnh ngoài cùng chỉ được vẽ một phần, thành vệt tối ở mép.
	CGFloat blur = P.wallpaperBlur ? AODPaperBlur() : 0.0;
	CGFloat scale = blur >= 6.0 ? 0.5 : blur >= 2.0 ? 1.0 : MIN(2.0, [UIScreen mainScreen].scale);
	UIImage *image = AODWallpaperImage(P.wallpaperBlur, MAX(1.0, scale)), *picture = image ? AODPaperImage(image, blur, scale) : nil;
	if (!picture) return nil;
	AODPaperView *paper = [[self alloc] initWithFrame:frame picture:picture];
	if (!paper->_stays && P.wallpaperSink) {
		// Chìm hẳn vào đen: chỉ giữ một bản nhỏ cho lúc mở máy. Khóa từ Màn hình chính thì bản đó phải là hình nền màn hình khóa.
		UIImage *lock = AODDeviceIsLocked() ? image : AODWallpaperImage(YES, 1.0) ?: image;
		paper->_edge = AODPaperImage(lock, 0.0, 1.0);
	}
	AODLog(@"hình nền: mờ %.1f điểm, xong sau %.0f ms", blur, (CACurrentMediaTime() - start) * 1000.0);
	return paper;
}

- (instancetype)initWithFrame:(CGRect)frame picture:(UIImage *)picture {
	if (!(self = [super initWithFrame:frame])) return nil;
	_stays = P.wallpaperBlur;
	self.userInteractionEnabled = NO;
	self.clipsToBounds = YES;
	_picture = [[UIImageView alloc] initWithImage:picture];
	_picture.frame = CGRectInset(self.bounds, -kPaperMargin, -kPaperMargin);
	[self addSubview:_picture];
	if (_stays) _edge = picture;
	_shade = [[UIView alloc] initWithFrame:self.bounds];
	_shade.backgroundColor = [UIColor blackColor];
	_shade.alpha = 0.0;
	[self addSubview:_shade];
	return self;
}

- (void)sinkWithin:(CFTimeInterval)duration {
	[UIView animateWithDuration:duration delay:0.0 options:UIViewAnimationOptionCurveEaseInOut animations:^{
		if (P.wallpaperSink) self->_picture.transform = CGAffineTransformMakeScale(kClockZoom, kClockZoom);
		self->_shade.alpha = self->_stays ? AODPaperShade() : 1.0;
	} completion:^(BOOL finished) {
		if (!self->_stays && !self->_rising) self->_picture.image = nil;  // đã đen hẳn, trả lại bộ nhớ của ảnh
	}];
}

- (void)riseWithin:(CFTimeInterval)duration {
	_rising = YES;
	[UIView animateWithDuration:duration delay:0.0 options:UIViewAnimationOptionCurveEaseInOut | UIViewAnimationOptionBeginFromCurrentState animations:^{
		self->_picture.transform = CGAffineTransformIdentity;
		self->_picture.center = CGPointMake(CGRectGetMidX(self.bounds), CGRectGetMidY(self.bounds));
		if (self->_stays) self->_shade.alpha = 0.0;
	} completion:nil];
}

- (void)moveBy:(CGPoint)offset {
	if (_stays) _picture.center = CGPointMake(CGRectGetMidX(self.bounds) + offset.x, CGRectGetMidY(self.bounds) + offset.y);
}

@end

// Mở máy: hình nền thật của iOS đi từ cỡ đã chìm về cỡ ban đầu, cùng lúc và cùng nhịp với đồng hồ. Chỉ thêm animation rồi
// thôi, không sửa gì của iOS. Hình nền đang nhỏ hơn màn hình nên lót thêm ảnh có lề ở dưới, nếu không quanh mép sẽ hở ra.
static void AODReturnWallpaper(CGFloat zoom, CGPoint offset, UIImage *edge, CFTimeInterval duration) {
	UIWindow *window = AODWallpaperWindow();
	if (!window || zoom > 0.999) return;
	static __weak UIView *previous = nil;
	[previous removeFromSuperview];
	UIImageView *border = [[UIImageView alloc] initWithImage:edge];
	border.frame = CGRectInset(window.bounds, -kPaperMargin, -kPaperMargin);
	border.userInteractionEnabled = NO;
	[window insertSubview:border atIndex:0];
	previous = border;

	CGPoint middle = CGPointMake(CGRectGetMidX(window.bounds), CGRectGetMidY(window.bounds));
	for (UIView *view in window.subviews) {
		CGFloat x = (zoom - 1.0) * (view.center.x - middle.x) + offset.x, y = (zoom - 1.0) * (view.center.y - middle.y) + offset.y;
		AODReturnLayer(view.layer, zoom, x, y, duration);
	}
	// Phần nổi của hình nền nằm trong cửa sổ của màn hình khóa, không đi theo cửa sổ hình nền.
	UIView *floating = AODFindView(AODCoverSheet().viewIfLoaded.window, @"PBUIPosterFloatingLayerReplica", NO, 8);
	AODReturnLayer(floating.layer, zoom, offset.x, offset.y, duration);
	dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((duration + 0.1) * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
		[border removeFromSuperview];
	});
}

#pragma mark - Bộ điều phối

typedef NS_ENUM(NSInteger, AODState) {
	AODStateIdle = 0,  // không hoạt động
	AODStatePending,   // iOS đang tắt màn hình, chờ khóa máy xong
	AODStateShowing,   // AOD đang hiển thị
	AODStateCovered,   // trong túi hoặc úp mặt: tấm nền tắt hẳn
	AODStateClosing    // đang mờ dần về đen để kết thúc AOD
};

static BOOL gProximityGuardInstalled = NO;
static NSString *AODInstallBacklightHooks(BOOL *seamless);
static BOOL AODInstallWidgetHook(void);
static int AODInstallMusicHook(void);

@interface AODManager : NSObject
@property (nonatomic, readonly) AODState state;
@property (nonatomic, readonly) BOOL ownsProximity;
+ (instancetype)shared;
- (void)start;
- (void)prepareForSleep;
- (void)checkWake;
- (void)displayModeChanged;
- (void)proximityChanged;
- (void)preferencesChanged;
- (void)sendReport;
- (void)copyLog;
@end

// iOS vừa đổi chế độ tấm nền (gọi từ hook ở cuối file, ngay sau khi iOS ra lệnh).
static void AODDisplayModeChanged(long long mode, double duration) {
	if (!gKeepPanelLit) return;
	AODLog(@"iOS đổi chế độ tấm nền -> %lld trong %.2fs: giữ mức AOD", mode, duration);
	AODReclaimPanel(gPanelFade);
	dispatch_async(dispatch_get_main_queue(), ^{
		[[AODManager shared] displayModeChanged];
	});
}

@implementation AODManager {
	AODWindow *_window;        // nền đen
	AODPaperView *_paper;      // hình nền, nằm trên nền đen; nil = nền đen
	__weak AODWindow *_leaving;  // cửa sổ đen của lần AOD vừa xong, đang mờ dần đi
	AODFaceView *_face;        // đồng hồ tối giản, nằm trên nền đen
	AODStage *_stage;          // màn hình khóa thật, nằm trên nền đen
	NSTimer *_clockTimer, *_stopTimer, *_napTimer;
	NSTimer *_coverTimer;      // đang bị che, chờ đủ 1 giây mới tắt tấm nền
	NSTimer *_faceDownTimer;   // chỉ dùng cho máy không có bộ nhận biết túi quần của iOS
	NSUInteger _session;       // tăng mỗi khi đổi trạng thái, để các khối trễ cũ tự hủy
	NSUInteger _attempts;
	NSUInteger _relights;      // số lần phải bật lại tấm nền trong phiên hiện tại
	CFAbsoluteTime _relitAt;   // lần bật lại gần nhất
	CFAbsoluteTime _pendingSince;     // lúc bắt đầu chờ iOS khóa máy
	CFAbsoluteTime _turningOffSince;  // iOS báo sắp tắt màn hình nhưng chưa tắt xong; 0 = không
	BOOL _touchedPanel;        // tweak đã can thiệp tấm nền kể từ lần iOS bật màn hình gần nhất
	BOOL _restUntilWake;       // lần tắt màn hình này đã xử lý xong: nghỉ hẳn cho tới khi màn hình bật lại
	BOOL _seamless;            // giữ được tấm nền sáng suốt lúc iOS tắt máy
	BOOL _sinkPending;         // khóa từ ngoài màn hình khóa: tấm nền còn sáng như cũ, chờ đồng hồ để dịu xuống
	BOOL _nativeAOD;           // AOD gốc của Apple đã chạy kể từ lần bật màn hình gần nhất
	uint32_t _powerAssertion;
	BOOL _holdingPower;
	CFAbsoluteTime _lastShift;
	CFAbsoluteTime _lockedAt;  // lúc iOS báo đã khóa máy; 0 = đang mở khóa
	int _blankToken, _lockToken;

	AODMeter _began;           // số đo lúc bắt đầu phiên AOD
	BOOL _charged;             // phiên này có lúc cắm sạc
	CFAbsoluteTime _steadySince;  // AOD hiện liền mạch, không cắm sạc, từ lúc nào
	BOOL _saverOn;             // chính tweak đã bật Chế độ nguồn điện thấp và chưa trả lại
	BOOL _saverSeen;           // đã thấy iOS bật thật
	BOOL _saverTried;          // phiên này đã thử một lần, không bật thêm nữa

	CMMotionManager *_motion;
	SBPocketStateMonitor *_pocketMonitor;
	SBProximitySensorManager *_proximity;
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

// Trong lúc iOS đang tắt dở, "screenIsOn" của nó vẫn là YES, nên khi đó chưa tính là đang bật.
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
	NSString *hooks = AODInstallBacklightHooks(&_seamless);
	BOOL widgets = AODInstallWidgetHook();
	int music = AODInstallMusicHook();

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

	notify_register_dispatch("com.apple.springboard.lockstate", &_lockToken, dispatch_get_main_queue(), ^(int token) {
		[weakSelf lockStateChanged:token];
	});
	[self lockStateChanged:_lockToken];

	NSNotificationCenter *center = [NSNotificationCenter defaultCenter];
	[center addObserver:self selector:@selector(batteryChanged) name:UIDeviceBatteryLevelDidChangeNotification object:nil];
	[center addObserver:self selector:@selector(batteryChanged) name:UIDeviceBatteryStateDidChangeNotification object:nil];
	BOOL lowPower = AODLowPowerIsOn();  // phải hỏi một lần trước thì iOS mới gửi thông báo bên dưới
	[center addObserver:self selector:@selector(lowPowerChanged) name:NSProcessInfoPowerStateDidChangeNotification object:nil];
	if (AODPreference(@"saverOn", 0, 0, 1) > 0) {
		// SpringBoard đã khởi động lại trong lúc tweak còn bật Chế độ nguồn điện thấp.
		_saverOn = _saverSeen = YES;
		if (lowPower) [self endSaver];
		else [self forgetSaver];
	}

	AODLog(@"khởi động: backlight=%d quan sát=%d tấm nền=%d hook=%@ widget=%d nhạc=%d/3", backlight != nil, observing, AODPanelAvailable(), hooks, widgets, music);
}

#pragma mark iOS báo màn hình bật/tắt

// iOS 15 báo bằng hệ số sáng của tấm nền, iOS 16 báo bằng trạng thái (bên dưới). iOS 16 vẫn gọi cả hai kiểu.
- (BOOL)systemReportsStates {
	return [AODBacklight() respondsToSelector:@selector(backlightState)];
}

- (void)backlightController:(id)controller willAnimateBacklightToFactor:(float)factor source:(long long)source {
	if ([self systemReportsStates]) return;
	[self onMain:^{
		if (factor > 0.0f) [self screenTurnedOn];
		else [self screenWillTurnOff];
	}];
}

- (void)backlightController:(id)controller didAnimateBacklightToFactor:(float)factor source:(long long)source {
	if ([self systemReportsStates]) return;
	[self onMain:^{
		AODLog(@"iOS: màn hình -> hệ số %.2f (nguồn %lld)", factor, source);
		self->_turningOffSince = 0;
		if (factor > 0.0f) [self screenTurnedOn];
		else [self screenTurnedOff];
	}];
}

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

// AOD gốc của Apple đang chạy vì có tweak khác mở nó: nhường hẳn cho tới lần bật màn hình kế tiếp,
// không đụng vào tấm nền hay màn hình khóa.
- (void)nativeAODStarted {
	if (!_nativeAOD) AODLog(@"AOD gốc của Apple đang chạy: nhường");
	_nativeAOD = YES;
	if (_state != AODStateIdle) [self removeOverlay];
}

// Gọi sau khi iOS yêu cầu bật màn hình, phòng khi không nhận được báo hiệu ở trên.
- (void)checkWake {
	if (_state == AODStateIdle && !_touchedPanel && !_restUntilWake) return;
	[self after:0.1 run:^{
		if (AODScreenIsOn()) [self screenTurnedOn];
	}];
}

// iOS vừa ra lệnh cho tấm nền trong lúc AOD đang chạy: giữ mức sáng, xem có phải iOS đang bật màn hình
// không, rồi giữ lại đồng hồ và widget phòng khi iOS vừa dựng lại màn hình khóa.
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
	if (AODIsNight()) return @"đang trong giờ nghỉ đêm";
	return nil;
}

- (void)lockStateChanged:(int)token {
	uint64_t locked = 0;
	notify_get_state(token, &locked);
	if (!locked) {
		_lockedAt = 0;
		if (_leaving.windowLevel < kBlackLevel) _leaving.hidden = YES;  // mở khóa ngay khi vừa sáng: đừng để hình nền AOD lưu lại trên Màn hình chính
	} else if (_lockedAt == 0) {
		_lockedAt = CFAbsoluteTimeGetCurrent();
	}
}

// Khi khóa máy từ trong ứng dụng, iOS có thể khóa xong ngay trước lúc báo tắt màn hình. Chỉ coi là
// đang ở màn hình khóa nếu máy đã khóa từ trước đó một lúc.
- (BOOL)wasOnLockScreen {
	return AODDeviceIsLocked() && _lockedAt > 0 && CFAbsoluteTimeGetCurrent() - _lockedAt > 0.4;
}

// iOS bắt đầu tắt màn hình. Vào AOD ngay từ đây để tấm nền không tối đi nhịp nào.
- (void)screenWillTurnOff {
	if (_state != AODStateIdle) return;
	if (AODScreenIsOn()) _restUntilWake = NO;  // đang bật thật, nên đây là một lần tắt mới
	else if (_restUntilWake) return;
	_session++;  // hủy lưới an toàn của lần bật trước nếu nó còn đang chờ
	if ([self reasonToStayOff]) return;
	if (Sys.objectNear && Sys.objectNear()) return;  // đang áp máy vào tai: để iOS tắt thật
	BOOL fromLockScreen = [self wasOnLockScreen];
	_turningOffSince = CFAbsoluteTimeGetCurrent();
	[self enterPending];
	if (P.style == AODStyleApple) [_stage keepWidgets];  // trước khi iOS kịp gỡ nội dung widget

	if (P.style == AODStyleApple && _seamless && !fromLockScreen) {
		// Ở Màn hình chính hoặc trong ứng dụng: mọi thứ mờ đi, iOS khóa máy ngay lúc đó nên màn hình khóa hiện ra bên
		// dưới, rồi đồng hồ sáng lên đúng lúc hình nền chìm vào đen. Tweak chỉ thêm cửa sổ đen của mình, không đụng
		// vào cửa sổ nào của iOS.
		_sinkPending = YES;
		gQuickSleep = !AODSleepCoordinator();  // không nhờ iOS khóa sớm được thì rút ngắn lúc iOS tắt màn hình
		gPanelFactor = MAX(AODPanelFactor(), Sys.getFactor ? Sys.getFactor() : 1.0f);  // giữ độ sáng đang có
		gPanelFade = 0.03f;
		[self keepPanelLit];
		// Có hình nền thì biểu tượng tan đi trên chính hình nền đó, không qua quãng đen nào.
		AODPaperView *paper = [AODPaperView paperWithFrame:[UIScreen mainScreen].bounds];
		[self showBlackWindowWithFade:kFrontTime];
		[self layPaper:paper];
		[self after:0.03 run:^{
			[CATransaction flush];  // nền đen phải tới nơi trước khi iOS chiếm luồng chính
			[AODSleepCoordinator() _performLock];
			[self tryToShow];
		}];
		[self after:0.9 run:^{ [self sink]; }];
	} else {
		// Ở màn hình khóa: đồng hồ và widget ở lại, mọi thứ phía sau chìm vào đen.
		gPanelFade = 0.4f;
		[self keepPanelLit];
		AODPaperView *paper = P.style == AODStyleApple && fromLockScreen ? [AODPaperView paperWithFrame:[UIScreen mainScreen].bounds] : nil;
		// Ảnh chụp giống thứ đang hiện, nên thay vào thật nhanh rồi cho chính ảnh đó chìm.
		[self showBlackWindowWithFade:paper ? gSinkTime * 0.4 : gSinkTime];
		[self layPaper:paper];
		[paper sinkWithin:gSinkTime];
		if (P.style == AODStyleApple && fromLockScreen && [_stage raiseFromLockScreen:YES]) [_stage stepBackWithin:gSinkTime];
		// Vừa mở máy đã tắt lại ngay: iOS cho đồng hồ mờ đi giữa chừng, nên giữ lại vài lần trong lúc chờ.
		for (NSNumber *delay in @[@0.02, @0.06, @0.12, @0.2]) [self after:delay.doubleValue run:^{ [self->_stage hold]; }];
	}
	[self reclaimPanelForAWhile];
	if (!_sinkPending) [self after:0.35 run:^{ [self tryToShow]; }];
}

// iOS 15 quyết định thời gian tắt màn hình trước khi báo cho ai biết, nên phải hỏi trước lúc đó.
- (void)prepareForSleep {
	gQuickSleep = _state == AODStateIdle && P.style == AODStyleApple && _seamless && ![self reasonToStayOff] && ![self wasOnLockScreen];
}

// Khóa từ ngoài màn hình khóa: đồng hồ vừa hiện lên thì tấm nền cũng hạ xuống mức AOD, cả cụm lùi nhẹ.
- (void)sink {
	if (!_sinkPending) return;
	_sinkPending = NO;
	if (_state != AODStatePending && _state != AODStateShowing) return;
	[self keepPanelLit];
	gPanelFade = kClockTime;
	AODReclaimPanel(gPanelFade);
	[_stage stepBackWithin:kClockTime];
	AODWindow *window = _window;
	[UIView animateWithDuration:kFrontTime delay:0.0 options:UIViewAnimationOptionBeginFromCurrentState animations:^{ window.alpha = 1.0; } completion:nil];
	if (_paper) [_paper sinkWithin:kClockTime];
	else [self raisePaperLate];
}

// Lúc đầu chưa chụp được hình nền (ví dụ iOS giấu nó đi sau ứng dụng), hoặc màn hình đã tắt hẳn rồi AOD mới hiện: nền
// đang đen, nên hình nền mờ dần hiện ra, ở sẵn mức sáng cuối cùng.
- (void)raisePaperLate {
	if (_paper || !_stage.raised || !P.wallpaperBlur || gWallpaperVanishes) return;
	AODPaperView *paper = [AODPaperView paperWithFrame:[UIScreen mainScreen].bounds];
	if (!paper) return;
	[self layPaper:paper];
	AODReclaimPanel(kClockTime);
	[paper sinkWithin:0.0];
	paper.alpha = 0.0;
	[UIView animateWithDuration:kClockTime delay:0.0 options:UIViewAnimationOptionCurveEaseInOut animations:^{ paper.alpha = 1.0; } completion:nil];
}

- (void)layPaper:(AODPaperView *)paper {
	[_paper removeFromSuperview];
	_paper = paper;
	UIView *root = _window.rootViewController.view;
	if (paper) [root insertSubview:paper atIndex:0];
	_window.layer.allowsGroupOpacity = paper != nil;  // mờ dần cả khối: nền đen ở sau hình nền không lộ ra làm tối nửa chừng
	[paper moveBy:_stage.offset];
	gWallpaperStays = paper.stays;
	if (gKeepPanelLit && !_sinkPending) gPanelFactor = AODPanelFactor();
}

#pragma mark iOS đã tắt hoặc bật xong

- (void)screenTurnedOff {
	gQuickSleep = NO;
	if (_state == AODStateShowing) {
		// AOD hiện trước khi iOS tắt xong, hoặc iOS vừa tắt tấm nền thêm lần nữa.
		[self keepProximityAwake];
		[self lightPanelWithFade:kClockTime];
		[self after:1.2 run:^{ [self verifyPanel]; }];
	} else if (_state == AODStatePending && gKeepPanelLit) {
		// Đường liền mạch: tấm nền vẫn sáng. Bật lại cho chắc, phòng khi iOS ngắt bằng cách khác.
		[self lightPanelWithFade:0.2f];
	} else if (_state == AODStateIdle && !_restUntilWake) {
		NSString *reason = [self reasonToStayOff];
		if (reason) {
			AODLog(@"không hiện AOD: %@", reason);
			// Chỉ làm một lần: mỗi lệnh ngắt tấm nền lại khiến iOS báo "đã tắt màn hình" thêm lần nữa, tức là gọi lại
			// đúng hàm này. Không chặn thì thành vòng lặp vô tận, CPU chạy hết cỡ suốt lúc máy đang khóa.
			_restUntilWake = YES;
			if (Sys.setBlanked && !_nativeAOD && !AODScreenIsOn()) Sys.setBlanked(true);  // chắc chắn là tắt hẳn
			return;
		}
		[self enterPending];
		[self after:0.35 run:^{ [self tryToShow]; }];
	}
}

- (void)enterPending {
	_state = AODStatePending;
	_session++;
	_pendingSince = CFAbsoluteTimeGetCurrent();
	_attempts = 0;
	_relights = 0;
	[self holdPower];
}

- (void)screenTurnedOn {
	gQuickSleep = NO;
	_turningOffSince = 0;
	_nativeAOD = NO;
	_restUntilWake = NO;
	if (_state != AODStateIdle) [self removeOverlay];
	if (!_touchedPanel) return;
	_touchedPanel = NO;

	// Nếu sau 0,35 giây tấm nền vẫn nằm yên đúng mức AOD, nghĩa là lệnh nâng sáng của iOS đã bị lệnh
	// giữ mức AOD đè mất: nâng sáng thay iOS.
	[self after:0.35 run:^{
		if (!AODScreenIsOn() || !AODPanelIsDim() || fabsf(Sys.getFactor() - gPanelFactor) > 0.02f) return;
		AODLog(@"nâng sáng thay iOS");
		AODPanelOn(1.0f, 0.2f);
	}];

	// Lưới an toàn: iOS đã bật màn hình thì tấm nền phải sáng bình thường. Chỉ can thiệp khi hai lần
	// đo cách nhau 0,6 giây đều thấy tối, để không phá hiệu ứng mờ dần của chính iOS.
	[self after:1.0 run:^{
		if (!AODScreenIsOn()) {
			// iOS đã tắt lại ngay trong lúc tweak trả màn hình: xử lý như vừa nhận tin tắt màn hình.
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

	// Chờ iOS tắt màn hình và khóa máy xong, rồi chờ màn hình khóa được dựng xong.
	BOOL ready = !screenIsOn && AODDeviceIsLocked();
	if (ready && P.style == AODStyleApple && !_stage.raised && _attempts < 70) ready = [_stage raiseFromLockScreen:NO];
	if (!ready) {
		if (++_attempts < 120) return [self after:0.02 run:^{ [self tryToShow]; }];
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
	_sinkPending = NO;
	gWallpaperStays = NO;
	[_stage lowerSilently];
	[self releasePower];
}

- (void)show {
	BOOL panelIsLit = gKeepPanelLit;
	_state = AODStateShowing;
	_session++;
	_relights = 0;
	if (!_window) [self showBlackWindowWithFade:0.0];
	if (!_stage.raised) {
		[self showFaceAnimated:panelIsLit];
		[_stage restWidgets];  // màn hình khóa thật bị che hết, nên widget và nhạc ở dưới được nghỉ
	}
	[self refreshContent];
	_lastShift = CFAbsoluteTimeGetCurrent();
	if (P.pixelShift) [self shiftContent];
	[CATransaction flush];

	if (_sinkPending) {
		AODLog(@"khóa từ ngoài màn hình khóa: đồng hồ hiện sau %.2fs", CFAbsoluteTimeGetCurrent() - _pendingSince);
		[self sink];
	} else {
		[self raisePaperLate];
		[_stage stepBackWithin:gSinkTime];
		[self keepPanelLit];
		if (panelIsLit) AODReclaimPanel(0.3f);
	}
	if (!panelIsLit) [self after:0.12 run:^{ [self lightPanelWithFade:0.6f]; }];  // đợi nền đen được vẽ xong rồi mới bật
	for (NSNumber *delay in @[@0.12, @0.5]) [self after:delay.doubleValue run:^{ [self->_stage hold]; }];
	[self after:1.2 run:^{
		[self sink];
		[self->_stage hold];
		[self->_stage recordLayout];
		[self verifyPanel];
		[self checkCover];  // máy có thể đã nằm trong túi từ trước
	}];

	[self scheduleClock];
	[self startSensors];
	if (P.duration > 0) {
		_stopTimer = [NSTimer scheduledTimerWithTimeInterval:P.duration target:self selector:@selector(durationElapsed) userInfo:nil repeats:NO];
	}
	_steadySince = CFAbsoluteTimeGetCurrent();
	_saverTried = NO;
	_charged = AODIsCharging();
	_began = AODReadMeter();
	_began.charge = AODBatteryCharge();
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
	window.alpha = fade > 0.0 ? 0.0 : 1.0;
	window.hidden = NO;
	if (fade <= 0.0) return;
	UIViewAnimationOptions curve = _sinkPending ? UIViewAnimationOptionCurveEaseOut : UIViewAnimationOptionCurveEaseInOut;
	[UIView animateWithDuration:fade delay:0.0 options:curve animations:^{ window.alpha = 1.0; } completion:nil];
}

- (void)showFaceAnimated:(BOOL)animated {
	if (P.style == AODStyleApple) AODLog(@"chưa lấy được màn hình khóa thật, dùng đồng hồ tối giản");
	[self layPaper:nil];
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
	[_paper moveBy:_stage.offset];
}

// iOS đang bật màn hình: gỡ nền đen và trả lại màn hình khóa, không đụng tới tấm nền nữa.
- (void)removeOverlay {
	BOOL visible = _state != AODStateCovered && gKeepPanelLit;
	gKeepPanelLit = NO;
	_state = AODStateIdle;
	_session++;
	[self stopTimers];
	[self stopSensors];
	[self endSaver];
	[self reportSessionAfter:2.0];  // chờ hiệu ứng mở máy chạy xong
	AODWindow *window = _window;
	AODPaperView *paper = _paper;
	_window = nil;
	_paper = nil;
	_face = nil;
	_sinkPending = NO;
	gWallpaperStays = NO;
	_stage.wallpaperEdge = P.wallpaperSink ? paper.edge : nil;
	_stage.wallpaperStays = visible && paper.stays && _stage.raised;
	if (visible) {
		[paper riseWithin:P.wallpaperSink ? kReturnWithWallpaper : kReturnTime];
		// Hình nền ở lại thì từ ảnh mờ chuyển dần sang hình nền thật, lâu hơn, nên cửa sổ này phải xuống dưới màn hình khóa:
		// lát nữa màn hình khóa trở về mức cũ mà cửa sổ này còn ở trên thì nó che mất đồng hồ.
		if (_stage.wallpaperStays) window.windowLevel = _stage.coverLevel - 1.0;
		_leaving = window;
		[UIView animateWithDuration:_stage.wallpaperStays ? 0.3 : 0.2 delay:_stage.wallpaperStays ? 0.1 : 0.0 options:UIViewAnimationOptionCurveEaseInOut animations:^{
			window.alpha = 0.0;
		} completion:^(BOOL finished) {
			window.hidden = YES;
		}];
	} else {
		window.hidden = YES;
	}
	[_stage lowerForWake];
	_stage.wallpaperEdge = nil;
	[self releasePower];
	AODLog(@"trả lại màn hình khóa gốc");
}

// Tắt AOD khi iOS vẫn đang ở trạng thái tắt màn hình (hết giờ, pin yếu, tắt trong Cài đặt).
- (void)stop:(NSString *)reason {
	if (_state == AODStateIdle || _state == AODStateClosing) return;
	if ([self systemIsOn]) return [self screenTurnedOn];
	if (_state == AODStatePending && !gKeepPanelLit) return [self cancelPending:reason];
	AODLog(@"tắt AOD: %@", reason);
	if (_state != AODStatePending) _restUntilWake = YES;  // AOD đã hiện xong phần của nó, đừng để iOS báo tắt lần nữa làm nó hiện lại
	_state = AODStateClosing;
	[self stopTimers];
	[self stopSensors];
	[self endSaver];
	[self reportSessionAfter:0.0];  // làm ngay, vì máy sắp ngủ
	[self holdPower];  // giữ máy thức thêm nửa giây để tắt tấm nền cho trọn vẹn
	[self darkenPanelThen:^{
		self->_state = AODStateIdle;
		self->_window.hidden = YES;
		self->_window = nil;
		self->_paper = nil;
		self->_face = nil;
		self->_sinkPending = NO;
		gWallpaperStays = NO;
		[self->_stage lowerSilently];
		[self releasePower];
	}];
}

- (void)durationElapsed {
	[self stop:@"hết thời lượng"];
}

#pragma mark Tấm nền

// Từ đây, mọi lệnh làm tối hoặc ngắt tấm nền của iOS đều được đưa về mức sáng AOD.
- (void)keepPanelLit {
	_touchedPanel = YES;
	if (!_sinkPending) gPanelFactor = AODPanelFactor();  // chưa chìm thì giữ nguyên độ sáng đang có
	gKeepPanelLit = YES;
}

// Lệnh làm tối của iOS có thể tới nơi trễ hơn lệnh của tweak vài phần trăm giây, nên đặt lại vài lần.
// Tấm nền đang trên đường giảm từ sáng xuống mức AOD, nên việc này không nhìn thấy được.
- (void)reclaimPanelForAWhile {
	// Khóa từ Màn hình chính: iOS chiếm luồng chính trong lúc khóa máy, nên đặt lại từ luồng khác.
	BOOL quick = _sinkPending;
	NSArray *delays = quick ? @[@0.0, @0.01, @0.02, @0.03, @0.04, @0.05, @0.07, @0.1, @0.15, @0.2, @0.3] : @[@0.05, @0.15, @0.35];
	for (NSNumber *delay in delays) {
		dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delay.doubleValue * NSEC_PER_SEC)), quick ? dispatch_get_global_queue(QOS_CLASS_USER_INTERACTIVE, 0) : dispatch_get_main_queue(), ^{
			if (!quick || self->_sinkPending) AODReclaimPanel(gPanelFade);
		});
	}
}

- (void)lightPanelWithFade:(float)fade {
	if ([self systemIsOn]) return [self screenTurnedOn];
	[self keepPanelLit];
	AODPanelOn(gPanelFactor, fade);
}

// Mờ dần về đen rồi ngắt tín hiệu hiển thị. Nếu iOS bật màn hình trong lúc đó thì tự hủy.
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

// Sau khi bật khoảng 1 giây, hỏi lại iOS xem tấm nền có sáng thật không. Chưa sáng thì bật lại;
// vẫn không được thì đổi sang hàm đặt độ sáng còn lại.
- (void)verifyPanel {
	if (_state != AODStateShowing) return;
	if ([self systemIsOn]) return [self screenTurnedOn];
	Sys.setBlanked(false);
	if (!Sys.getFactor) return;
	float factor = Sys.getFactor();
	AODLog(@"tấm nền: hệ số thực tế %.3f (mong muốn %.3f)", factor, gPanelFactor);
	if (factor > 0.0f || _relights >= 3) return;
	if (CFAbsoluteTimeGetCurrent() - _relitAt < 0.4) return;  // lần bật lại trước chưa kịp có tác dụng
	_relitAt = CFAbsoluteTimeGetCurrent();
	if (++_relights >= 2 && Sys.setFactorSilently) {
		gUseSilentSetter = !gUseSilentSetter;
		AODLog(@"đổi sang hàm đặt độ sáng thứ %d", gUseSilentSetter ? 2 : 1);
	}
	[self lightPanelWithFade:0.0f];
	[self after:0.5 run:^{ [self verifyPanel]; }];
}

#pragma mark Đồng hồ và chống lưu ảnh

// Khoảng cách giữa hai nhịp hẹn giờ. Đổi phút và dịch pixel làm chung một nhịp, nên mỗi phút máy chỉ phải thức dậy một
// lần. Chỉ khi người dùng chọn dịch nhanh hơn 1 phút thì mỗi phút mới được chia thành vài nhịp đều nhau.
- (CFTimeInterval)clockStep {
	return P.pixelShift && P.shiftInterval < 60 ? P.shiftInterval : 60.0;
}

- (void)scheduleClock {
	CFAbsoluteTime now = CFAbsoluteTimeGetCurrent(), minute = floor(now / 60.0) * 60.0;
	CFTimeInterval step = [self clockStep];
	CFAbsoluteTime next = MIN(minute + 60.0, minute + (floor((now - minute) / step) + 1.0) * step);
	NSDate *fire = [NSDate dateWithTimeIntervalSinceReferenceDate:next + 0.05];
	[_clockTimer invalidate];
	_clockTimer = [[NSTimer alloc] initWithFireDate:fire interval:0 target:self selector:@selector(clockTick) userInfo:nil repeats:NO];
	_clockTimer.tolerance = 0.5;  // cho iOS gộp chung với việc khác của nó
	[[NSRunLoop mainRunLoop] addTimer:_clockTimer forMode:NSRunLoopCommonModes];
}

- (void)clockTick {
	if (_state != AODStateShowing && _state != AODStateCovered) return;
	if ([self systemIsOn]) return [self screenTurnedOn];
	if (AODIsNight()) return [self stop:@"tới giờ nghỉ đêm"];
	if (_state == AODStateShowing) {
		[self startSaver];
		[self refreshContent];
		CFAbsoluteTime now = CFAbsoluteTimeGetCurrent();
		if (P.pixelShift && now - _lastShift >= P.shiftInterval - [self clockStep] / 2.0) {  // nhịp nào gần hạn nhất thì dịch
			_lastShift = now;
			[self shiftContent];
		}
		// Cập nhật theo độ sáng tự động của iOS, và phòng khi tấm nền bị tắt giữa chừng.
		float wanted = AODPanelFactor();
		if (fabsf(wanted - gPanelFactor) > 0.1f * gPanelFactor || (Sys.getFactor && Sys.getFactor() <= 0.0f)) {
			[self lightPanelWithFade:1.0f];
		}
	}
	[self scheduleClock];
	[self keepProximityAwake];
	[self checkCover];  // phòng khi cảm biến báo thiếu một lần
}

- (void)batteryChanged {
	if (_state != AODStateShowing && _state != AODStateCovered) return;
	if (AODBatteryIsTooLow()) return [self stop:@"pin dưới 20%"];
	[_face refresh];
	if (!AODIsCharging()) return;
	_charged = YES;
	_steadySince = CFAbsoluteTimeGetCurrent();
	if (!_saverOn) return;
	_saverTried = NO;  // rút sạc ra thì được bật lại
	[self endSaver];
}

#pragma mark Tiết kiệm pin

// Gọi ở nhịp mỗi phút. AOD hiện đủ 1 phút mới bật, để những lần khóa máy chốc lát không làm cả máy đổi chế độ.
- (void)startSaver {
	if (_saverOn) {
		_saverSeen = AODLowPowerIsOn();
		if (_saverSeen) return;
		AODLog(@"iOS không giữ Chế độ nguồn điện thấp: thôi");
		return [self forgetSaver];
	}
	if (!P.saver || _saverTried || AODIsCharging() || !objc_getClass("_PMLowPowerMode")) return;
	if (CFAbsoluteTimeGetCurrent() - _steadySince < 60.0) return;
	_saverTried = YES;
	if (AODLowPowerIsOn()) return;  // người dùng đã tự bật: không đụng tới
	_saverOn = YES;
	_saverSeen = NO;
	AODLog(@"bật Chế độ nguồn điện thấp");
	AODSetLowPower(YES);
}

// Mở máy, AOD kết thúc hoặc bắt đầu sạc: trả Chế độ nguồn điện thấp về như cũ.
- (void)endSaver {
	[self endSaverTrying:5];
}

- (void)endSaverTrying:(NSInteger)tries {
	if (!_saverOn) return;
	AODSetLowPower(NO);
	dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)NSEC_PER_SEC), dispatch_get_main_queue(), ^{
		if (!self->_saverOn) return;
		if (!AODLowPowerIsOn()) return [self forgetSaver];
		AODLog(@"iOS chưa tắt Chế độ nguồn điện thấp: %@", tries > 1 ? @"nhắc lại" : @"để lần sau");
		if (tries > 1) [self endSaverTrying:tries - 1];
	});
}

// Từ đây chế độ đó là của người dùng, tweak không đụng tới nữa.
- (void)forgetSaver {
	_saverOn = NO;
	dispatch_async(AODSaverQueue(), ^{ AODStorePreference(@"saverOn", nil); });
}

// iOS báo chế độ nguồn vừa đổi, có thể trên luồng khác. Đã thấy bật mà giờ tắt, dù do tweak hay do ai khác, thì coi như đã trả lại.
- (void)lowPowerChanged {
	[self onMain:^{
		if (!self->_saverOn) return;
		if (AODLowPowerIsOn()) {
			self->_saverSeen = YES;
		} else if (self->_saverSeen) {
			AODLog(@"Chế độ nguồn điện thấp đã tắt");
			[self forgetSaver];
		}
	}];
}

// Ghi vào nhật ký phiên AOD vừa xong dài bao lâu và hao bao nhiêu pin.
- (void)reportSessionAfter:(NSTimeInterval)delay {
	if (_began.time <= 0) return;
	AODMeter began = _began, ended = AODReadMeter();
	BOOL charged = _charged;
	_began.time = 0;
	dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delay * NSEC_PER_SEC)), dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
		double seconds = ended.time - began.time, charge = AODBatteryCharge();
		double used = began.charge > 0.0 && charge > 0.0 ? began.charge - charge : -1.0;
		NSString *duration = AODDurationText(seconds);
		AODLog(@"phiên AOD: %@%@, pin %.0f%% -> %.0f%%, hao %@, SpringBoard dùng %.1f giây CPU và thức %llu lần", duration, charged ? @" (có sạc)" : @"",
			began.percent * 100.0f, ended.percent * 100.0f, used >= 0.0 ? [NSString stringWithFormat:@"%.0f mAh", used] : @"không rõ mAh",
			ended.cpu - began.cpu, (unsigned long long)(ended.wakeups - began.wakeups));

		// Trang Cài đặt chỉ hiện phiên đủ dài và không cắm sạc, vì phiên ngắn không nói lên điều gì.
		if (seconds < 600.0 || charged || began.percent < 0.0f || ended.percent < 0.0f) return;
		long percent = lroundf((began.percent - ended.percent) * 100.0f);
		NSString *summary = [NSString stringWithFormat:@"%@, hao %@ pin", duration, percent > 0 ? [NSString stringWithFormat:@"%ld%%", percent] : @"chưa tới 1%"];
		// Máy chỉ báo tròn từng mAh, nên hao ít quá thì chia ra mỗi giờ sẽ sai nhiều: bỏ qua.
		if (used >= 10.0) summary = [summary stringByAppendingFormat:@" (%.0f mAh mỗi giờ)", used * 3600.0 / seconds];
		AODStorePreference(@"lastSession", summary);
	});
}

#pragma mark Túi quần / úp mặt

// Pocket Mode không hỏi cảm biến định kỳ: cảm biến tự báo khi có thay đổi, nên lúc máy nằm yên thì CPU được nghỉ.
- (void)startSensors {
	if (!P.pocketMode) return;

	// Nguồn 1: bộ nhận biết túi quần của iOS (kết hợp tiệm cận và chuyển động), biết cả lúc máy úp mặt.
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

	if (!_pocketMonitor) {
		// Nguồn 2: cảm biến tiệm cận, báo thay đổi qua hook ở cuối file.
		[self startProximity];

		// Nguồn 3: gia tốc kế, nhận biết úp mặt xuống bàn. Nguồn này không tự báo nên phải hỏi, 4 giây một lần.
		_motion = [CMMotionManager new];
		if (_motion.accelerometerAvailable) {
			_motion.accelerometerUpdateInterval = 4.0;
			[_motion startAccelerometerUpdates];
			_faceDownTimer = [NSTimer scheduledTimerWithTimeInterval:4.0 target:self selector:@selector(checkCover) userInfo:nil repeats:YES];
			_faceDownTimer.tolerance = 1.5;
		}
	}
	AODLog(@"Pocket Mode: iOS=%d tiệm cận=%d gia tốc=%d", _pocketMonitor != nil, _proximity != nil, _motion.accelerometerActive);
}

- (void)stopSensors {
	[_coverTimer invalidate];
	[_faceDownTimer invalidate];
	_coverTimer = _faceDownTimer = nil;
	[_motion stopAccelerometerUpdates];
	_motion = nil;
	[_pocketMonitor removeObserver:self];
	_pocketMonitor = nil;
	[self stopProximity];
}

- (void)pocketStateMonitor:(id)monitor pocketStateDidChangeFrom:(long long)oldState to:(long long)newState {
	dispatch_async(dispatch_get_main_queue(), ^{
		AODLog(@"trạng thái túi: %lld -> %lld", oldState, newState);
		[self checkCover];
	});
}

- (void)proximityChanged {
	dispatch_async(dispatch_get_main_queue(), ^{
		[self checkCover];
	});
}

// Thứ đang che màn hình, mô tả ngắn cho nhật ký; nil = không bị che.
- (NSString *)currentCover {
	if (_pocketMonitor) {
		long long state = [_pocketMonitor pocketState];
		BOOL covered = Sys.pocketStateIsObscured ? Sys.pocketStateIsObscured(state) : (state >= 1 && state <= 3);
		return covered ? [NSString stringWithFormat:@"túi=%lld", state] : nil;
	}
	if (_proximity && ([_proximity isObjectInProximity] || (Sys.objectNear && Sys.objectNear()))) return @"tiệm cận";
	return _motion.accelerometerData.acceleration.z > 0.80 ? @"úp mặt" : nil;
}

// Bị che liền 1 giây mới tắt tấm nền để không chớp; bỏ che thì bật lại ngay.
- (void)checkCover {
	if (_state != AODStateShowing && _state != AODStateCovered) return;
	if ([self systemIsOn]) return [self screenTurnedOn];
	if (![self currentCover]) {
		[_coverTimer invalidate];
		_coverTimer = nil;
		if (_state == AODStateCovered) [self uncover];
	} else if (_state == AODStateShowing && !_coverTimer) {
		_coverTimer = [NSTimer scheduledTimerWithTimeInterval:1.0 target:self selector:@selector(coverHeld) userInfo:nil repeats:NO];
		_coverTimer.tolerance = 0.2;
	}
}

- (void)coverHeld {
	_coverTimer = nil;
	NSString *what = [self currentCover];
	if (_state != AODStateShowing || !what) return;
	if ([self systemIsOn]) return [self screenTurnedOn];
	AODLog(@"bị che: %@", what);
	[self cover];
}

- (void)cover {
	_state = AODStateCovered;
	[self sink];
	[_stage restWidgets];
	[self darkenPanelThen:nil];
	// Che quá 1 phút thì cho máy ngủ hẳn để tiết kiệm pin.
	_napTimer = [NSTimer scheduledTimerWithTimeInterval:60.0 target:self selector:@selector(releasePower) userInfo:nil repeats:NO];
}

- (void)uncover {
	if (AODIsNight()) return [self stop:@"tới giờ nghỉ đêm"];
	_state = AODStateShowing;
	_session++;
	_relights = 0;
	_steadySince = CFAbsoluteTimeGetCurrent();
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
	[self keepProximityAwake];
}

// Tắt xong màn hình, iOS có thể thay "assertion" mới với cờ tạm ngưng bật lại, nên phải xem lại vài lần.
- (void)keepProximityAwake {
	if (_proximity) [self setProximitySuspended:NO];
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
	// iOS 16: SBHIDUISensorModeAssertion. iOS 15: SBHIDUILockAssertion.
	id assertion = AODObjectIvar(AODBacklight(), "_currentHIDUISensorModeAssertion") ?: AODObjectIvar(AODBacklight(), "_currentHIDUILockAssertion");
	if (!assertion) return;

	BOOL *flag = AODBoolIvar(assertion, "_suspendProximitySensor");
	SBHIDUISensorModeController *controller = AODObjectIvar(assertion, "_sensorModeController") ?: AODObjectIvar(assertion, "_HIDInterface");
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
	if (!P.saver) [self endSaver];
}

- (NSString *)report {
	struct utsname machine = {0};
	uname(&machine);
	NSMutableString *report = [NSMutableString stringWithFormat:@"Always On Screen " AOD_VERSION " " AOD_FLAVOR " - %s - iOS %@ - trạng thái %ld\n",
		machine.machine, [UIDevice currentDevice].systemVersion, (long)_state];
	[report appendFormat:@"API: blank=%d unblank=%d hệ số=%d/%d đọc=%d sáng=%d trạng thái=%d túi=%d tiệm cận=%d AOD gốc=%d nguồn thấp=%d\n",
		Sys.setBlanked != NULL, Sys.willUnblank != NULL, Sys.setFactor != NULL, Sys.setFactorSilently != NULL, Sys.getFactor != NULL,
		Sys.getBrightness != NULL, Sys.stateIsActive != NULL, Sys.pocketStateIsObscured != NULL, gProximityGuardInstalled, AODNativeIsSupported(), objc_getClass("_PMLowPowerMode") != Nil];
	[report appendFormat:@"Hình nền: làm mờ=%d mức mờ=%.0f sáng=%.0f%% chìm=%d\n", P.wallpaperBlur, P.wallpaperSoftness, P.wallpaperLight, P.wallpaperSink];
	[report appendFormat:@"Cài đặt: bật=%d kiểu=%ld thông báo=%d sáng=%.0f%% thời lượng=%ld pin yếu=%d dịch=%d/%.0fpx/%lds túi=%d nguồn thấp=%d nghỉ đêm=%d/%ld-%ld giờ\n\n",
		P.enabled, (long)P.style, P.notifications, P.brightness, (long)P.duration, P.lowBatteryOff, P.pixelShift, P.shiftRange, (long)P.shiftInterval, P.pocketMode,
		P.saver, P.nightOff, (long)P.nightFrom, (long)P.nightTo];
	[report appendString:AODLogText()];
	[report appendFormat:@"\n\nMàn hình khóa lúc hiện AOD gần nhất:\n%@", [_stage layoutDescription]];
	return report;
}

// App Cài đặt không đọc được RAM của SpringBoard, nên nhật ký được chuyển qua CFPreferences. App Cài đặt
// ghi nó ra file .txt để chia sẻ rồi xóa ngay khỏi phần cài đặt.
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

// Tấm nền: chỉ giữ sáng khi AOD đang chạy (gKeepPanelLit), còn lại để iOS làm như bình thường.
%group BacklightBlank
%hook BLSHBacklightOSInterfaceProvider
- (void)setCABlanked:(BOOL)blanked {
	if (blanked && AODHoldBlank(self)) return;
	%orig;
}
%end
%end

%group BacklightMode
%hook BLSHBacklightOSInterfaceProvider
- (void)transitionToDisplayMode:(long long)mode withDuration:(double)duration {
	%orig;
	AODDisplayModeChanged(mode, duration);
}
%end
%end

%group QuickSleep
%hook SBBacklightPlatformProvider
- (double)backlightFadeOutDuration {
	return AODSleepDuration(%orig);
}
%end
%end

// iOS 15 không có lớp nào ở trên: SBBacklightController ra lệnh cho tấm nền.
%group Backlight15
%hook SBBacklightController
- (void)_animateBacklightToFactor:(float)factor duration:(double)duration source:(long long)source silently:(BOOL)silently completion:(id)completion {
	BOOL off = factor <= 0.0f;
	float level = gKeepPanelLit ? gPanelFactor : 0.0f;
	if (off) [[AODManager shared] prepareForSleep];
	%orig(factor, off ? AODSleepDuration(duration) : duration, source, silently, completion);
	if (off) AODDisplayModeChanged(0, duration);
	else AODSkipWakeDip(factor, level);
}
%end
%end

// Widget: xem phần "Widget của màn hình khóa".
%group Widgets
%hook CSComplicationContainerViewController
- (void)setScreenOff:(BOOL)off {
	%orig(AODWidgetsShouldTurnOff(self, off));
}
%end
%end

%group Music
%hook MRUNowPlayingViewController
- (void)setOnScreen:(BOOL)onScreen {
	%orig(!AODMusicShouldSleep(self, kMusicWantedOff, !onScreen));
}
%end
%end

%group MusicDim
%hook MRUNowPlayingViewController
- (void)setDimmed:(BOOL)dimmed {
	%orig(AODMusicShouldSleep(self, kMusicWantedDim, dimmed));
}
%end
%end

%group Activities
%hook CSActivityItemViewController
- (void)setScreenOn:(BOOL)on {
	%orig(AODActivityShouldStayOn(self, on));
}
%end
%end

// Trả về số hook đặt được (0 đến 3).
static int AODInstallMusicHook(void) {
	Class player = objc_getClass("MRUNowPlayingViewController");
	int count = 0;
	if (player && class_getInstanceMethod(player, @selector(setOnScreen:))) {
		%init(Music);
		count++;
	}
	if (player && class_getInstanceMethod(player, @selector(setDimmed:))) {
		%init(MusicDim);
		count++;
	}
	Class activity = objc_getClass("CSActivityItemViewController");
	if (activity && class_getInstanceMethod(activity, @selector(setScreenOn:))) {
		%init(Activities);
		count++;
	}
	return count;
}

static BOOL AODInstallWidgetHook(void) {
	Class container = objc_getClass("CSComplicationContainerViewController");
	if (!container || !class_getInstanceMethod(container, @selector(setScreenOff:))) return NO;
	%init(Widgets);
	return YES;
}

// Hook một hàm C của iOS. Chỉ iOS 15 cần, vì ở đó việc ngắt tấm nền không đi qua phương thức nào.
static BOOL AODHookFunction(const char *name, void *replacement, void **original) {
	void (*hook)(void *symbol, void *replacement, void **original) = dlsym(RTLD_DEFAULT, "MSHookFunction");
	void *symbol = dlsym(RTLD_DEFAULT, name);
	if (!hook || !symbol) return NO;
	hook(symbol, replacement, original);
	return *original != NULL;
}

// Trả về mô tả ngắn cho nhật ký. seamless = giữ được tấm nền sáng suốt lúc iOS tắt máy.
static NSString *AODInstallBacklightHooks(BOOL *seamless) {
	Class provider = objc_getClass("BLSHBacklightOSInterfaceProvider"), controller = objc_getClass("SBBacklightController");
	if (provider) {
		BOOL blank = class_getInstanceMethod(provider, @selector(setCABlanked:)) != NULL;
		BOOL mode = class_getInstanceMethod(provider, @selector(transitionToDisplayMode:withDuration:)) != NULL;
		Class platform = objc_getClass("SBBacklightPlatformProvider");
		BOOL quick = platform && class_getInstanceMethod(platform, @selector(backlightFadeOutDuration)) != NULL;
		if (blank) %init(BacklightBlank);
		if (mode) %init(BacklightMode);
		if (quick) %init(QuickSleep);
		*seamless = blank && mode;
		return [NSString stringWithFormat:@"%d/%d/%d", blank, mode, quick];
	}

	BOOL animate = class_getInstanceMethod(controller, @selector(_animateBacklightToFactor:duration:source:silently:completion:)) != NULL;
	BOOL blank = animate && AODHookFunction("BKSDisplayServicesSetScreenBlanked", (void *)AODBlankFromSystem, (void **)&gSystemSetBlanked);
	if (animate) %init(Backlight15);
	if (blank) Sys.setBlanked = gSystemSetBlanked;  // tweak luôn gọi thẳng bản gốc
	gWallpaperVanishes = YES;
	gSinkTime = 0.2;  // iOS 15 bỏ hẳn hình nền ngay khi tắt xong màn hình, nên phải chìm hết trước lúc đó
	*seamless = blank;
	return [NSString stringWithFormat:@"%d/%d kiểu iOS 15", blank, animate];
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
	if ([AODManager shared].ownsProximity) return [[AODManager shared] proximityChanged];
	%orig;
}

%end

%end

%ctor {
	@autoreleasepool {
		NSOperatingSystemVersion iOS15 = {15, 0, 0};
		if (![[NSProcessInfo processInfo] isOperatingSystemAtLeastVersion:iOS15]) return;

		%init(Core);

		Class policy = objc_getClass("SBDefaultProximityBacklightPolicy");
		if (policy && class_getInstanceMethod(policy, @selector(proximitySensorManager:objectWithinProximityDidChange:))) {
			%init(ProximityGuard);
			gProximityGuardInstalled = YES;
		}

		CFNotificationCenterRef darwin = CFNotificationCenterGetDarwinNotifyCenter();
		CFNotificationCenterAddObserver(darwin, NULL, AODPreferencesNotification, CFSTR("com.aodx.tweak/reload"), NULL, CFNotificationSuspensionBehaviorCoalesce);
		CFNotificationCenterAddObserver(darwin, NULL, AODReportNotification, CFSTR("com.aodx.tweak/report"), NULL, CFNotificationSuspensionBehaviorCoalesce);
		CFNotificationCenterAddObserver(darwin, NULL, AODCopyLogNotification, CFSTR("com.aodx.tweak/copylog"), NULL, CFNotificationSuspensionBehaviorCoalesce);
	}
}
