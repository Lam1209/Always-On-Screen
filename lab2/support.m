// Phần thay thế cho ElleKit và IOKit khi chạy tweak trong SpringBoard của iOS Simulator, cộng kịch bản thử.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <dlfcn.h>
#import <sys/time.h>
#include <stdio.h>
#include <string.h>

static FILE *out; static double t0; static NSString *dir; static BOOL inSpringBoard;
static double now(void) { struct timeval t; gettimeofday(&t, NULL); return t.tv_sec + t.tv_usec / 1e6; }
static void L(NSString *f, ...) { if (!out) return; va_list a; va_start(a, f); NSString *s = [[NSString alloc] initWithFormat:f arguments:a]; va_end(a);
	@synchronized([NSObject class]) { fprintf(out, "%9.3f %c %s\n", now() - t0, [NSThread isMainThread] ? ' ' : '*', s.UTF8String); fflush(out); } }

// ---- IOKit
int IOPMAssertionCreateWithName(CFStringRef t, uint32_t l, CFStringRef n, uint32_t *i) { L(@"nguồn: giữ máy thức"); *i = 7; return 0; }
int IOPMAssertionRelease(uint32_t i) { L(@"nguồn: thả"); return 0; }

// ---- thay hàm bằng cơ chế interpose của dyld, để kiểm tra được cả đường hook hàm C của iOS 15
extern float BKSHIDServicesGetBacklightFactor(void); extern void BKSDisplayServicesSetScreenBlanked(bool); extern void BKSDisplayServicesWillUnblank(void);
typedef void (*Setter)(float, double, long, long, long, long);
extern void BKSHIDServicesSetBacklightFactorWithFadeDuration(float, double, long, long, long, long); extern void BKSHIDServicesSetBacklightFactorWithFadeDurationSilently(float, double, long, long, long, long);
static float (*replGet)(void); static void (*replBlank)(bool);
static float realGet(void) { return BKSHIDServicesGetBacklightFactor(); }
static void realBlank(bool b) { L(@"      TẤM NỀN %@", b ? @"NGẮT" : @"nối"); BKSDisplayServicesSetScreenBlanked(b); }
static float myGet(void) { return replGet ? replGet() : realGet(); }
static void myBlank(bool b) { if (replBlank) replBlank(b); else realBlank(b); }
static void mySet(float f, double d, long a, long b, long c, long e) { L(@"      TẤM NỀN hệ số %.3f (d=%.3f/%.3f x0=%ld x1=%ld x2=%ld)", f, d, (double)*(float *)&d, a, b, c); BKSHIDServicesSetBacklightFactorWithFadeDuration(f, d, a, b, c, e); }
static void mySetS(float f, double d, long a, long b, long c, long e) { L(@"      TẤM NỀN hệ số %.3f im lặng (d=%.3f/%.3f x0=%ld x1=%ld x2=%ld)", f, d, (double)*(float *)&d, a, b, c); BKSHIDServicesSetBacklightFactorWithFadeDurationSilently(f, d, a, b, c, e); }
__attribute__((used, section("__DATA,__interpose"))) static struct { const void *repl, *orig; } interposers[] = {
	{ (const void *)myGet, (const void *)BKSHIDServicesGetBacklightFactor }, { (const void *)myBlank, (const void *)BKSDisplayServicesSetScreenBlanked },
	{ (const void *)mySet, (const void *)BKSHIDServicesSetBacklightFactorWithFadeDuration }, { (const void *)mySetS, (const void *)BKSHIDServicesSetBacklightFactorWithFadeDurationSilently },
};
__attribute__((visibility("default"))) void MSHookFunction(void *symbol, void *replacement, void **original) {
	Dl_info i = {0}; dladdr(symbol, &i); L(@"MSHookFunction %s (%p)", i.dli_sname ?: "?", symbol);
	if (symbol == (void *)myBlank || symbol == (void *)BKSDisplayServicesSetScreenBlanked) { *original = (void *)realBlank; replBlank = replacement; }
	else if (symbol == (void *)myGet || symbol == (void *)BKSHIDServicesGetBacklightFactor) { *original = (void *)realGet; replGet = replacement; }
	else L(@"!!!! không nhận ra hàm cần hook");
}

// ---- kịch bản
static id msg(id o, const char *sel) { SEL s = sel_registerName(sel); return [o respondsToSelector:s] ? ((id (*)(id, SEL))objc_msgSend)(o, s) : nil; }
static BOOL msgb(id o, const char *sel) { SEL s = sel_registerName(sel); return [o respondsToSelector:s] ? ((BOOL (*)(id, SEL))objc_msgSend)(o, s) : NO; }
static id shared(const char *c) { return msg(objc_getClass(c), "sharedInstance"); }
static void grab(NSString *n) { // chụp cả màn hình như máy chủ hiển thị đang vẽ, gọi được từ luồng nào cũng được
	static UIImage *(*create)(void); if (!create) create = dlsym(RTLD_DEFAULT, "_UICreateScreenUIImage"); if (!create) { L(@"!!!! không có hàm chụp"); return; }
	@autoreleasepool { UIImage *i = create(); CGImageRef g = i.CGImage; if (!g) { L(@"!!!! chụp hỏng"); return; } size_t w = 260, h = CGImageGetHeight(g) * w / CGImageGetWidth(g);
		CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB(); CGContextRef c = CGBitmapContextCreate(NULL, w, h, 8, 0, cs, kCGImageAlphaNoneSkipLast); CGContextSetInterpolationQuality(c, kCGInterpolationMedium); CGContextDrawImage(c, CGRectMake(0, 0, w, h), g);
		CGImageRef small = CGBitmapContextCreateImage(c); [UIImageJPEGRepresentation([UIImage imageWithCGImage:small], 0.8) writeToFile:[dir stringByAppendingPathComponent:[n stringByAppendingString:@".jpg"]] atomically:YES];
		CGImageRelease(small); CGContextRelease(c); CGColorSpaceRelease(cs); } }
static void shot(NSString *n) { double t = now(); grab(n); L(@"--- chụp %@ (%.0f ms)", n, (now() - t) * 1000); }
static void burst(NSString *n, double seconds) { double begin = now(); dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{ int k = 0; while (now() - begin < seconds) { double t = now() - begin; grab([NSString stringWithFormat:@"%@-%05.0f", n, t * 1000]); k++; usleep(25000); } L(@"--- loạt %@: %d ảnh", n, k); }); }
static NSInteger state(void) { id m = msg(objc_getClass("AODManager"), "shared"); return m ? ((NSInteger (*)(id, SEL))objc_msgSend)(m, sel_registerName("state")) : -1; }
static void say(NSString *why) { id b = shared("SBBacklightController"), k = shared("SBLockScreenManager"); L(@"== %@: AOD=%ld, iOS thấy màn hình bật=%d, tấm nền thật=%.3f, khóa=%d", why, (long)state(), msgb(b, "screenIsOn"), realGet(), msgb(k, "isUILocked")); }
static void watch(double t, NSString *last) {
	UIViewController *c = msg(shared("SBLockScreenManager"), "coverSheetViewController"); UIWindow *w = c.viewIfLoaded.window;
	NSString *s = [NSString stringWithFormat:@"AOD=%ld khóa=%d bật=%d cửa sổ khóa ẩn=%d mức=%.0f", (long)state(), msgb(shared("SBLockScreenManager"), "isUILocked"), msgb(shared("SBBacklightController"), "screenIsOn"), !w || w.hidden, w.windowLevel];
	if (![s isEqual:last]) L(@"~ %@", s);
	if (now() < t) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 8 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{ watch(t, s); });
}
static void press(NSString *why) { say(why); burst([why stringByReplacingOccurrencesOfString:@" " withString:@"_"], 2.6); watch(now() + 2, nil); L(@"@@@@ NÚT NGUỒN (%@)", why); ((void (*)(id, SEL))objc_msgSend)([UIApplication sharedApplication], sel_registerName("_simulateLockButtonPress")); }
static void home(NSString *why) { if (!msgb(shared("SBBacklightController"), "screenIsOn")) L(@"(màn hình đang tắt)"); say(why); burst([why stringByReplacingOccurrencesOfString:@" " withString:@"_"], 2.6); watch(now() + 2, nil); L(@"@@@@ NÚT HOME (%@)", why); ((void (*)(id, SEL, id))objc_msgSend)([UIApplication sharedApplication], sel_registerName("_simulateHomeButtonPressWithCompletion:"), nil); }
static void unlock(void) { L(@"@@@@ mở khóa"); ((BOOL (*)(id, SEL, int, id))objc_msgSend)(shared("SBLockScreenManager"), sel_registerName("unlockUIFromSource:withOptions:"), 17, nil); }
static void report(NSString *name) { id m = msg(objc_getClass("AODManager"), "shared"); NSString *r = msg(m, "report"); [r writeToFile:[dir stringByAppendingPathComponent:name] atomically:YES encoding:NSUTF8StringEncoding error:nil]; }
static void ask(NSString *what) { [what writeToFile:[dir stringByAppendingPathComponent:@"ask"] atomically:YES encoding:NSUTF8StringEncoding error:nil]; L(@"--- nhờ máy chủ: %@", what); }
static void tree(UIView *v, int d, int *left) { if (d > 18 || --*left < 0) return; CGRect f = v.frame; UIResponder *r = v.nextResponder;
	L(@"%*s%@ a=%.2f%@ (%.0f,%.0f %.0fx%.0f)%@%@", d * 2, "", [v class], v.alpha, v.hidden ? @" HIDDEN" : @"", f.origin.x, f.origin.y, f.size.width, f.size.height, [r isKindOfClass:[UIViewController class]] ? [NSString stringWithFormat:@" <%@>", [r class]] : @"", v.layer.animationKeys.count ? [NSString stringWithFormat:@" [%@]", [v.layer.animationKeys componentsJoinedByString:@","]] : @"");
	for (UIView *s in v.subviews) tree(s, d + 1, left); }
static void dump(NSString *why) { L(@"######## %@", why); say(why); int left = 230; UIViewController *c = msg(shared("SBLockScreenManager"), "coverSheetViewController"); UIView *root = c.viewIfLoaded.window ?: c.viewIfLoaded; if (root) tree(root, 0, &left);
	SEL all = sel_registerName("allWindowsIncludingInternalWindows:onlyVisibleWindows:"); for (UIWindow *w in ((id (*)(id, SEL, BOOL, BOOL))objc_msgSend)([UIWindow class], all, YES, YES)) L(@"cửa sổ %@ mức %.0f a=%.2f", [w class], w.windowLevel, w.alpha); }
static NSMutableArray *hiddenLayers; static UIWindow *floorWindow;
static void hideAll(BOOL hide) { if (hide) { hiddenLayers = [NSMutableArray new]; SEL all = sel_registerName("allWindowsIncludingInternalWindows:onlyVisibleWindows:"); for (UIWindow *w in ((id (*)(id, SEL, BOOL, BOOL))objc_msgSend)([UIWindow class], all, YES, YES)) { w.layer.opacity = 0; [hiddenLayers addObject:w.layer]; } } else { for (CALayer *l in hiddenLayers) l.opacity = 1; hiddenLayers = nil; } L(@"%@ mọi cửa sổ", hide ? @"làm trong suốt" : @"trả lại"); }
static void windows(NSString *why) { L(@"######## cửa sổ: %@", why); SEL all = sel_registerName("allWindowsIncludingInternalWindows:onlyVisibleWindows:"); for (UIWindow *w in ((id (*)(id, SEL, BOOL, BOOL))objc_msgSend)([UIWindow class], all, YES, YES)) L(@"  %@ mức %.2f a=%.2f %@", [w class], w.windowLevel, w.alpha, [w.windowScene class]); }
static void floorOn(double level) { BOOL on = level < 0; if (on) { UIWindowScene *sc = nil; for (UIScene *c in [UIApplication sharedApplication].connectedScenes) if ([c isKindOfClass:objc_getClass("SBWindowScene")] && ((UIWindowScene *)c).screen == [UIScreen mainScreen]) sc = (UIWindowScene *)c;
	floorWindow = [[UIWindow alloc] initWithWindowScene:sc]; floorWindow.frame = [UIScreen mainScreen].bounds; floorWindow.windowLevel = level; floorWindow.backgroundColor = [UIColor blackColor]; floorWindow.rootViewController = [UIViewController new]; floorWindow.hidden = NO; } else { floorWindow.hidden = YES; floorWindow = nil; } L(@"lớp lót %.0f %@", level, on ? floorWindow.windowScene : nil); }
static void openSettings(void) { id w = msg(objc_getClass("LSApplicationWorkspace"), "defaultWorkspace"); BOOL ok = ((BOOL (*)(id, SEL, id))objc_msgSend)(w, sel_registerName("openApplicationWithBundleID:"), @"com.apple.Preferences"); L(@"mở Cài đặt: %d", ok); }
static void go(NSArray *steps, NSUInteger i) { if (i >= steps.count) { report(@"nhatky.txt"); [@"" writeToFile:[dir stringByAppendingPathComponent:@"done"] atomically:YES encoding:NSUTF8StringEncoding error:nil]; return; }
	dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)([steps[i][0] doubleValue] * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ @try { ((dispatch_block_t)steps[i][1])(); } @catch (id e) { L(@"LỖI %@", e); } go(steps, i + 1); }); }
static void darkClock(BOOL dark) { UIView *d = msg(msg(shared("SBLockScreenManager"), "coverSheetViewController"), "dateView"); Class s = objc_getClass("_UILegibilitySettings"); if (![d respondsToSelector:sel_registerName("setLegibilitySettings:")]) return;
	id v = ((id (*)(id, SEL, long long))objc_msgSend)([s alloc], sel_registerName("initWithStyle:"), dark ? 2 : 1); ((void (*)(id, SEL, id))objc_msgSend)(d, sel_registerName("setLegibilitySettings:"), v); L(@"đổi kiểu chữ đồng hồ: %@", v); }

__attribute__((constructor)) static void start(void) {
	inSpringBoard = [[NSProcessInfo processInfo].processName isEqualToString:@"SpringBoard"]; if (!inSpringBoard) return;
	dir = @(getenv("AODX_DIR") ?: "/tmp/aodx"); t0 = now(); out = fopen([dir stringByAppendingPathComponent:@"trace.txt"].UTF8String, "a");
	L(@"SpringBoard khởi động, iOS %@ %s", [NSProcessInfo processInfo].operatingSystemVersionString, getenv("SIMULATOR_DEVICE_NAME") ?: "");
	BOOL again = [[NSFileManager defaultManager] fileExistsAtPath:[dir stringByAppendingPathComponent:@"dachay"]]; if (again) { L(@"!!!! SpringBoard đã khởi động lại giữa chừng"); report(@"nhatky.txt"); [@"" writeToFile:[dir stringByAppendingPathComponent:@"done"] atomically:YES encoding:NSUTF8StringEncoding error:nil]; return; }
	NSArray *steps = @[
		@[@1, ^{ [@"" writeToFile:[dir stringByAppendingPathComponent:@"dachay"] atomically:YES encoding:NSUTF8StringEncoding error:nil]; unlock(); }],
		@[@5, ^{ say(@"Màn hình chính"); shot(@"01-home"); }],
		@[@2, ^{ press(@"02 khóa từ Màn hình chính"); }],
		@[@5, ^{ dump(@"AOD sau khi khóa từ Màn hình chính"); shot(@"03-aod-tu-home"); }],
		@[@2, ^{ press(@"04 mở máy từ AOD"); }],
		@[@4, ^{ dump(@"màn hình khóa sáng"); shot(@"05-man-hinh-khoa"); }],
		@[@1, ^{ press(@"06 tắt từ màn hình khóa"); }],
		@[@5, ^{ say(@"AOD sau khi tắt từ màn hình khóa"); shot(@"07-aod-tu-khoa"); }],
		@[@2, ^{ home(@"08 nút Home khi AOD đang hiện"); }],
		@[@4, ^{ say(@"sau nút Home"); shot(@"09-sau-nut-home"); }],
		@[@1, ^{ unlock(); }],
		@[@4, ^{ press(@"10 khóa từ Màn hình chính lần hai"); }],
		@[@5, ^{ say(@"AOD lần hai"); shot(@"11-aod-lan-hai"); }],
		@[@1, ^{ ask(@"push"); }],
		@[@6, ^{ say(@"có thông báo"); shot(@"12-thong-bao"); }],
		@[@8, ^{ if (msgb(shared("SBBacklightController"), "screenIsOn")) press(@"13 tắt khi có thông báo"); }],
		@[@5, ^{ say(@"AOD có thông báo"); shot(@"14-aod-thong-bao"); }],
		@[@1, ^{ press(@"15 mở máy"); }],
		@[@3, ^{ unlock(); }],
		@[@3, ^{ openSettings(); }],
		@[@6, ^{ say(@"trong ứng dụng"); shot(@"16-ung-dung"); darkClock(YES); }],
		@[@2, ^{ press(@"17 khóa từ trong ứng dụng"); }],
		@[@5, ^{ say(@"AOD sau khi khóa từ ứng dụng"); shot(@"18-aod-tu-ung-dung"); }],
		@[@1, ^{ press(@"19 mở máy"); }],
		@[@4, ^{ say(@"sáng lại"); shot(@"20-sang-lai"); }],
		@[@1, ^{ unlock(); }],
		@[@3, ^{ home(@"21 về Màn hình chính"); }],
		@[@4, ^{ say(@"trước khi thử vòng xoay"); windows(@"Màn hình chính"); shot(@"22-truoc"); floorOn(-3); }],
		@[@1, ^{ shot(@"23-lot-3"); floorOn(1); floorOn(-1000); }],
		@[@1, ^{ shot(@"24-lot-1000"); floorOn(1); floorOn(-9000000); }],
		@[@1, ^{ shot(@"25-lot-9tr"); floorOn(1); hideAll(YES); }],
		@[@1, ^{ shot(@"26-khong-cua-so"); floorOn(-3); }],
		@[@1, ^{ shot(@"27-khong-cua-so-lot-3"); floorOn(1); floorOn(-1000); }],
		@[@1, ^{ shot(@"28-khong-cua-so-lot-1000"); floorOn(1); floorOn(-9000000); }],
		@[@1, ^{ shot(@"29-khong-cua-so-lot-9tr"); floorOn(1); }],
		@[@1, ^{ shot(@"30-khong-cua-so"); floorOn(-9000000); }],
		@[@1, ^{ shot(@"31-khong-cua-so-lot-9tr"); floorOn(1); hideAll(NO); }],
		@[@2, ^{ shot(@"32-tra-lai"); L(@"hết"); }],
	];
	__block int waited = 0; __block void (^wait)(void); wait = ^{ // đợi máy chủ bật ghi hình xong rồi mới bắt đầu
		if (++waited < 520 && !(waited > 50 && [[NSFileManager defaultManager] fileExistsAtPath:[dir stringByAppendingPathComponent:@"go"]])) return dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 500 * NSEC_PER_MSEC), dispatch_get_main_queue(), wait);
		L(@"bắt đầu sau %d nhịp", waited); go(steps, 0); };
	dispatch_async(dispatch_get_main_queue(), wait);
}
