// Máy dò: chạy bên trong SpringBoard của iOS Simulator, ghi lại trình tự khóa/mở máy và cấu trúc màn hình khóa.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <dlfcn.h>
#import <sys/time.h>
#include <stdio.h>

static double gShort; static FILE *out; static double t0; static NSString *dir;
static double now(void) { struct timeval t; gettimeofday(&t, NULL); return t.tv_sec + t.tv_usec / 1e6; }
static void L(NSString *f, ...) { va_list a; va_start(a, f); NSString *s = [[NSString alloc] initWithFormat:f arguments:a]; va_end(a);
	@synchronized([NSObject class]) { fprintf(out, "%9.3f %c %s\n", now() - t0, [NSThread isMainThread] ? ' ' : '*', s.UTF8String); fflush(out); } }
static void shot(NSString *name) { [@"" writeToFile:[dir stringByAppendingPathComponent:[@"want-" stringByAppendingString:name]] atomically:YES encoding:NSUTF8StringEncoding error:nil]; L(@"--- chụp %@", name); }

#define SWZ(cls, meta, sel, RET, ARGS, CALL, FMT, ...) do { Class c = objc_getClass(cls); if (meta && c) c = object_getClass(c); Method m = c ? class_getInstanceMethod(c, NSSelectorFromString(@sel)) : NULL; \
	if (!m) { L(@"(không có %s %s)", cls, sel); break; } SEL s = method_getName(m); __block IMP orig = NULL; \
	IMP n = imp_implementationWithBlock(^RET ARGS { L(@"> %s " FMT, cls, ##__VA_ARGS__); return ((RET (*) CALL)orig) }); orig = class_replaceMethod(c, s, n, method_getTypeEncoding(m)); if (!orig) orig = method_getImplementation(m); } while (0)

// Viết tay từng kiểu chữ ký cho chắc.
typedef void (^VB)(void);
static IMP install(const char *cls, BOOL meta, const char *sel, id block) {
	Class c = objc_getClass(cls); if (meta && c) c = object_getClass(c);
	SEL s = sel_registerName(sel); Method m = c ? class_getInstanceMethod(c, s) : NULL;
	if (!m) { L(@"(không có %c[%s %s])", meta ? '+' : '-', cls, sel); return NULL; }
	IMP old = method_getImplementation(m); IMP n = imp_implementationWithBlock(block);
	if (!class_addMethod(c, s, n, method_getTypeEncoding(m))) method_setImplementation(m, n);
	return old;
}
#define H0(cls, sel) do { static IMP o; o = install(cls, NO, sel, ^(id self) { L(@"> %s %s", cls, sel); ((void (*)(id, SEL))o)(self, sel_registerName(sel)); L(@"< %s", sel); }); } while (0)
#define H0B(cls, sel) do { static IMP o; o = install(cls, NO, sel, ^BOOL(id self) { L(@"> %s %s", cls, sel); BOOL r = ((BOOL (*)(id, SEL))o)(self, sel_registerName(sel)); L(@"< %s = %d", sel, r); return r; }); } while (0)
#define H0D(cls, sel) do { static IMP o; o = install(cls, NO, sel, ^double(id self) { double r = ((double (*)(id, SEL))o)(self, sel_registerName(sel)); L(@"> %s %s = %.3f", cls, sel, r); return r; }); } while (0)
#define HB(cls, sel) do { static IMP o; o = install(cls, NO, sel, ^(id self, BOOL a) { L(@"> %s %s %d", cls, sel, a); ((void (*)(id, SEL, BOOL))o)(self, sel_registerName(sel), a); L(@"< %s", sel); }); } while (0)
#define HQ(cls, sel) do { static IMP o; o = install(cls, NO, sel, ^(id self, long long a) { L(@"> %s %s %lld", cls, sel, a); ((void (*)(id, SEL, long long))o)(self, sel_registerName(sel), a); L(@"< %s", sel); }); } while (0)
#define HO(cls, sel) do { static IMP o; o = install(cls, NO, sel, ^(id self, id a) { L(@"> %s %s %@", cls, sel, [a isKindOfClass:[NSNotification class]] ? [NSString stringWithFormat:@"%@ %@", [a name], [a userInfo]] : [a description]); ((void (*)(id, SEL, id))o)(self, sel_registerName(sel), a); L(@"< %s", sel); }); } while (0)

static void hooks(void) {
	const char *B = "SBBacklightController", *W = "SBScreenWakeAnimationController", *K = "SBLockScreenManager", *S = "SBSleepWakeHardwareButtonInteraction", *C = "SBScreenSleepCoordinator";
	{ static IMP o; o = install(B, NO, "_animateBacklightToFactor:duration:source:silently:completion:", ^(id self, float f, double d, long long s, BOOL q, id c) { L(@"> _animateBacklightToFactor %.3f trong %.3f nguồn %lld im=%d", f, d, s, q); ((void (*)(id, SEL, float, double, long long, BOOL, id))o)(self, sel_registerName("_animateBacklightToFactor:duration:source:silently:completion:"), f, d, s, q, c); L(@"< _animateBacklightToFactor"); }); }
	{ static IMP o; o = install(B, NO, "_notifyObserversWillAnimateToFactor:source:", ^(id self, float f, long long s) { L(@"> báo SẮP đổi sáng %.3f nguồn %lld", f, s); ((void (*)(id, SEL, float, long long))o)(self, sel_registerName("_notifyObserversWillAnimateToFactor:source:"), f, s); L(@"< báo SẮP xong"); }); }
	{ static IMP o; o = install(B, NO, "_notifyObserversDidAnimateToFactor:source:", ^(id self, float f, long long s) { L(@"> báo ĐÃ đổi sáng %.3f nguồn %lld", f, s); ((void (*)(id, SEL, float, long long))o)(self, sel_registerName("_notifyObserversDidAnimateToFactor:source:"), f, s); L(@"< báo ĐÃ xong"); }); }
	{ static IMP o; o = install(B, NO, "_notifyObserversWillTransitionToBacklightState:source:", ^(id self, long long f, long long s) { L(@"> báo SẮP trạng thái %lld nguồn %lld", f, s); ((void (*)(id, SEL, long long, long long))o)(self, sel_registerName("_notifyObserversWillTransitionToBacklightState:source:"), f, s); L(@"< báo SẮP trạng thái xong"); }); }
	{ static IMP o; o = install(B, NO, "_notifyObserversDidTransitionToBacklightState:source:", ^(id self, long long f, long long s) { L(@"> báo ĐÃ trạng thái %lld nguồn %lld", f, s); ((void (*)(id, SEL, long long, long long))o)(self, sel_registerName("_notifyObserversDidTransitionToBacklightState:source:"), f, s); L(@"< báo ĐÃ trạng thái xong"); }); }
	{ static IMP o; o = install(B, NO, "_suspendProxAndMultitouch:source:", ^(id self, BOOL f, long long s) { L(@"> _suspendProxAndMultitouch %d nguồn %lld", f, s); ((void (*)(id, SEL, BOOL, long long))o)(self, sel_registerName("_suspendProxAndMultitouch:source:"), f, s); }); }
	{ static IMP o; o = install(B, NO, "_startFadeOutAnimationFromLockSource:", ^(id self, int s) { L(@"> _startFadeOutAnimationFromLockSource %d", s); ((void (*)(id, SEL, int))o)(self, sel_registerName("_startFadeOutAnimationFromLockSource:"), s); L(@"< _startFadeOut"); }); }
	HQ(B, "turnOnScreenFullyWithBacklightSource:"); HQ(B, "_undimFromSource:"); HO(B, "_performDeferredBacklightRampWorkWithInfo:"); H0(B, "_deferredScreenUnblankDone");
	{ static IMP o; o = install(W, NO, "sleepForSource:target:completion:", ^(id self, long long s, id t, id c) { L(@"> sleepForSource %lld target %@", s, [t class]); ((void (*)(id, SEL, long long, id, id))o)(self, sel_registerName("sleepForSource:target:completion:"), s, t, c); L(@"< sleepForSource"); }); }
	{ static IMP o; o = install(W, NO, "_startWakeAnimationsForWaking:animationSettings:", ^(id self, BOOL w, id s) { L(@"> _startWakeAnimationsForWaking %d %@", w, s); ((void (*)(id, SEL, BOOL, id))o)(self, sel_registerName("_startWakeAnimationsForWaking:animationSettings:"), w, s); L(@"< _startWakeAnimations"); }); }
	{ static IMP o; o = install(W, NO, "_runCompletionHandlerForWake:reason:", ^(id self, BOOL w, id s) { L(@"> _runCompletionHandlerForWake %d %@", w, s); ((void (*)(id, SEL, BOOL, id))o)(self, sel_registerName("_runCompletionHandlerForWake:reason:"), w, s); L(@"< _runCompletionHandler"); }); }
	{ static IMP o; o = install(W, YES, "backlightFadeDurationForSource:isWake:", ^double(id self, long long s, BOOL w) { double r = ((double (*)(id, SEL, long long, BOOL))o)(self, sel_registerName("backlightFadeDurationForSource:isWake:"), s, w); if (gShort > 0 && !w) r = gShort; L(@"> +backlightFadeDuration nguồn %lld wake=%d = %.3f", s, w, r); return r; }); }
	HB(W, "_handleAnimationCompletionIfNecessaryForWaking:");
	{ static IMP o; o = install("SBBacklightPlatformProvider", NO, "backlightFadeOutDuration", ^double(id self) { double r = ((double (*)(id, SEL))o)(self, sel_registerName("backlightFadeOutDuration")); if (gShort > 0) r = gShort; L(@"> backlightFadeOutDuration = %.3f", r); return r; }); } H0D("SBBacklightPlatformProvider", "backlightFadeInDuration");
	{ static IMP o; o = install("BLSHBacklightOSInterfaceProvider", NO, "transitionToDisplayMode:withDuration:", ^(id self, long long m, double d) { L(@"> transitionToDisplayMode %lld trong %.3f", m, d); ((void (*)(id, SEL, long long, double))o)(self, sel_registerName("transitionToDisplayMode:withDuration:"), m, d); L(@"< transitionToDisplayMode"); }); }
	HB("BLSHBacklightOSInterfaceProvider", "setCABlanked:");
	{ static IMP o; o = install(K, NO, "lockUIFromSource:withOptions:completion:", ^(id self, int s, id op, id c) { L(@"> lockUIFromSource %d %@", s, op); ((void (*)(id, SEL, int, id, id))o)(self, sel_registerName("lockUIFromSource:withOptions:completion:"), s, op, c); L(@"< lockUIFromSource"); }); }
	HB(K, "_setUILocked:"); HB(K, "_reallySetUILocked:"); HO(K, "_handleBacklightDidTurnOff:"); HO(K, "_handleBacklightLevelWillChange:"); HO(K, "_lockScreenDimmed:");
	H0(S, "_performSleep"); H0(S, "_performWake"); H0B(S, "consumeInitialPressDown"); H0B(S, "consumeSinglePressUp");
	{ static IMP o; o = install("SBCoverSheetPresentationManager", NO, "setCoverSheetPresented:animated:withCompletion:", ^(id self, BOOL p, BOOL a, id c) { L(@"> setCoverSheetPresented %d animated %d", p, a); ((void (*)(id, SEL, BOOL, BOOL, id))o)(self, sel_registerName("setCoverSheetPresented:animated:withCompletion:"), p, a, c); L(@"< setCoverSheetPresented"); }); }
	{ static IMP o; o = install(C, NO, "sleepAndLockUIFromSource:lockOptions:completion:", ^(id self, int s, id op, id c) { L(@"> sleepAndLockUIFromSource %d %@", s, op); ((void (*)(id, SEL, int, id, id))o)(self, sel_registerName("sleepAndLockUIFromSource:lockOptions:completion:"), s, op, c); L(@"< sleepAndLockUIFromSource"); }); }
	H0(C, "_performLock"); 
	{ static IMP o; o = install(C, NO, "_setTransitionWindowVisible:animated:completion:", ^(id self, BOOL v, BOOL a, id c) { L(@"> _setTransitionWindowVisible %d animated %d", v, a); ((void (*)(id, SEL, BOOL, BOOL, id))o)(self, sel_registerName("_setTransitionWindowVisible:animated:completion:"), v, a, c); }); }
	{ static IMP o; o = install("CSCoverSheetViewController", NO, "setInScreenOffMode:forAutoUnlock:fromUnlockSource:", ^(id self, BOOL f, BOOL u, int s) { L(@"> setInScreenOffMode %d auto=%d nguồn %d", f, u, s); ((void (*)(id, SEL, BOOL, BOOL, int))o)(self, sel_registerName("setInScreenOffMode:forAutoUnlock:fromUnlockSource:"), f, u, s); L(@"< setInScreenOffMode"); }); }
	HB("SBFLockScreenDateViewController", "setScreenOff:"); HB("MRUNowPlayingViewController", "setOnScreen:"); HB("MRUNowPlayingViewController", "setDimmed:"); HB("CSComplicationContainerViewController", "setScreenOff:");
}

static id msg(id o, const char *sel) { SEL s = sel_registerName(sel); return [o respondsToSelector:s] ? ((id (*)(id, SEL))objc_msgSend)(o, s) : nil; }
static BOOL msgb(id o, const char *sel) { SEL s = sel_registerName(sel); return [o respondsToSelector:s] ? ((BOOL (*)(id, SEL))objc_msgSend)(o, s) : NO; }
static id shared(const char *c) { return msg(objc_getClass(c), "sharedInstance"); }
static float (*getFactor)(void);

static void state(NSString *why) {
	id b = shared("SBBacklightController"), k = shared("SBLockScreenManager");
	double f = -1; if ([b respondsToSelector:sel_registerName("backlightFactor")]) f = ((double (*)(id, SEL))objc_msgSend)(b, sel_registerName("backlightFactor"));
	long long st = -1; if ([b respondsToSelector:sel_registerName("backlightState")]) st = ((long long (*)(id, SEL))objc_msgSend)(b, sel_registerName("backlightState"));
	L(@"== %@: screenIsOn=%d dim=%d backlightFactor=%.3f state=%lld BKS=%.3f khóa=%d", why, msgb(b, "screenIsOn"), msgb(b, "screenIsDim"), f, st, getFactor ? getFactor() : -1.0f, msgb(k, "isUILocked"));
}
static void tree(UIView *v, int d, int *left) {
	if (d > 16 || --*left < 0) return;
	CGRect f = v.frame; UIResponder *r = v.nextResponder;
	NSString *own = [r isKindOfClass:[UIViewController class]] ? [NSString stringWithFormat:@" <%@>", [r class]] : @"";
	NSString *fx = v.layer.compositingFilter || v.layer.filters.count ? [NSString stringWithFormat:@" {%@ %@}", v.layer.compositingFilter ?: @"", [[v.layer.filters valueForKey:@"description"] componentsJoinedByString:@","]] : @"";
	L(@"%*s%@ a=%.2f%@ (%.0f,%.0f %.0fx%.0f)%@%@%@", d * 2, "", [v class], v.alpha, v.hidden ? @" HIDDEN" : @"", f.origin.x, f.origin.y, f.size.width, f.size.height, own, fx, v.layer.animationKeys.count ? [NSString stringWithFormat:@" anim[%@]", [v.layer.animationKeys componentsJoinedByString:@","]] : @"");
	for (UIView *s in v.subviews) tree(s, d + 1, left);
}
static void dump(NSString *why) {
	L(@"######## %@", why); state(why);
	SEL all = sel_registerName("allWindowsIncludingInternalWindows:onlyVisibleWindows:");
	NSArray *ws = ((id (*)(id, SEL, BOOL, BOOL))objc_msgSend)([UIWindow class], all, YES, NO);
	for (UIWindow *w in ws) L(@"cửa sổ %@ mức %.0f a=%.2f%@ scene=%@", [w class], w.windowLevel, w.alpha, w.hidden ? @" HIDDEN" : @"", [w.windowScene class]);
	UIViewController *c = msg(shared("SBLockScreenManager"), "coverSheetViewController");
	int left = 170; UIView *root = c.viewIfLoaded.window ?: c.viewIfLoaded; if (root) tree(root, 0, &left);
}
static void watch(double t, NSString *last) {
	id k = shared("SBLockScreenManager"); UIViewController *c = msg(k, "coverSheetViewController"); UIWindow *w = c.viewIfLoaded.window; UIView *d = msg(c, "dateView");
	CGRect f = w ? [d convertRect:d.bounds toView:w] : CGRectZero;
	NSString *s = [NSString stringWithFormat:@"màn hình khóa: khóa=%d cửa sổ=%@ ẩn=%d mức=%.0f đồng hồ trong cửa sổ=%d y=%.0f a=%.2f on=%d", msgb(k, "isUILocked"), [w class], w.hidden, w.windowLevel, d.window == w && w, f.origin.y, d.alpha, msgb(shared("SBBacklightController"), "screenIsOn")];
	if (![s isEqual:last]) L(@"~ %@", s);
	if (now() < t) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 10 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{ watch(t, s); });
}
static void press(NSString *why) { watch(now() + 1.5, nil); state(why); L(@"@@@@ NHẤN NÚT NGUỒN (%@)", why); ((void (*)(id, SEL))objc_msgSend)([UIApplication sharedApplication], sel_registerName("_simulateLockButtonPress")); }
static void after(double d, dispatch_block_t b) { dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(d * NSEC_PER_SEC)), dispatch_get_main_queue(), b); }
static void go(double at, NSArray *steps, NSUInteger i) { if (i >= steps.count) { [@"xong" writeToFile:[dir stringByAppendingPathComponent:@"done"] atomically:YES encoding:NSUTF8StringEncoding error:nil]; return; }
	NSArray *s = steps[i]; after([s[0] doubleValue], ^{ @try { ((dispatch_block_t)s[1])(); } @catch (id e) { L(@"LỖI %@", e); } go(0, steps, i + 1); }); }

__attribute__((constructor)) static void start(void) {
	if (![[NSProcessInfo processInfo].processName isEqualToString:@"SpringBoard"]) return;
	dir = @(getenv("AODX_DIR") ?: "/tmp/aodx"); t0 = now();
	out = fopen([dir stringByAppendingPathComponent:@"trace.txt"].UTF8String, "a"); if (!out) return;
	L(@"SpringBoard khởi động, iOS %@ %s", [NSProcessInfo processInfo].operatingSystemVersionString, getenv("SIMULATOR_DEVICE_NAME") ?: "");
	getFactor = dlsym(RTLD_DEFAULT, "BKSHIDServicesGetBacklightFactor");
	after(1.0, ^{ hooks(); });
	go(0, @[
		@[@25, ^{ dump(@"sau khi khởi động"); shot(@"0-khoi-dong"); }],
		@[@3, ^{ id k = shared("SBLockScreenManager"); L(@"mở khóa"); ((BOOL (*)(id, SEL, int, id))objc_msgSend)(k, sel_registerName("unlockUIFromSource:withOptions:"), 17, nil); }],
		@[@5, ^{ dump(@"Màn hình chính"); shot(@"1-home"); }],
		@[@3, ^{ press(@"từ Màn hình chính"); }],
		@[@0.1, ^{ state(@"+0.1"); }], @[@0.1, ^{ state(@"+0.2"); }], @[@0.2, ^{ state(@"+0.4"); }], @[@0.4, ^{ state(@"+0.8"); }],
		@[@4, ^{ dump(@"đã tắt, khóa từ Màn hình chính"); shot(@"2-tat-tu-home"); }],
		@[@3, ^{ press(@"bật lại"); }],
		@[@4, ^{ dump(@"màn hình khóa sáng"); shot(@"3-khoa-sang"); }],
		@[@3, ^{ press(@"từ màn hình khóa"); }],
		@[@0.1, ^{ state(@"+0.1"); }], @[@0.1, ^{ state(@"+0.2"); }], @[@0.2, ^{ state(@"+0.4"); }],
		@[@4, ^{ dump(@"đã tắt, từ màn hình khóa"); shot(@"4-tat-tu-khoa"); }],
		@[@3, ^{ L(@"@@@@ NHẤN HOME"); ((void (*)(id, SEL, id))objc_msgSend)([UIApplication sharedApplication], sel_registerName("_simulateHomeButtonPressWithCompletion:"), nil); }],
		@[@4, ^{ state(@"sau nút Home"); shot(@"5-sau-nut-home"); }],
		@[@2, ^{ L(@"mở khóa lần 2"); ((BOOL (*)(id, SEL, int, id))objc_msgSend)(shared("SBLockScreenManager"), sel_registerName("unlockUIFromSource:withOptions:"), 17, nil); }],
		@[@4, ^{ gShort = 0.03; press(@"từ Màn hình chính, iOS tắt nhanh 0.03s"); }],
		@[@4, ^{ gShort = 0; dump(@"đã tắt sau khi rút ngắn"); shot(@"6-tat-nhanh"); }],
		// Thử như AOD: màn hình đã tắt với iOS, bật lại tấm nền bằng hàm riêng
		@[@2, ^{ void (*unblank)(void) = dlsym(RTLD_DEFAULT, "BKSDisplayServicesWillUnblank"); void (*blank)(bool) = dlsym(RTLD_DEFAULT, "BKSDisplayServicesSetScreenBlanked"); void (*quiet)(float, float, int, int) = dlsym(RTLD_DEFAULT, "BKSHIDServicesSetBacklightFactorWithFadeDurationSilently"); void (*loud)(float, float, int, int) = dlsym(RTLD_DEFAULT, "BKSHIDServicesSetBacklightFactorWithFadeDuration");
			L(@"@@@@ bật tấm nền kiểu AOD: %p %p %p %p", unblank, blank, quiet, loud); if (unblank) unblank(); if (blank) blank(false); if (quiet) quiet(0.12f, 0.1f, 1, 1); state(@"ngay sau"); }],
		@[@1.5, ^{ state(@"AOD thử"); shot(@"7-aod-thu"); }],
		@[@3, ^{ press(@"nhấn nguồn khi AOD thử đang hiện"); }],
		@[@4, ^{ state(@"sau khi nhấn"); shot(@"8-sau-nhan"); }],
		@[@2, ^{ L(@"mở khóa lần 3"); ((BOOL (*)(id, SEL, int, id))objc_msgSend)(shared("SBLockScreenManager"), sel_registerName("unlockUIFromSource:withOptions:"), 17, nil); }],
		@[@4, ^{ id w = shared("SBScreenWakeAnimationController"), d = msg(w, "delegate"); L(@"bộ điều phối ngủ: %@", d); press(@"từ Màn hình chính, khóa sớm bằng _performLock"); if ([d respondsToSelector:sel_registerName("_performLock")]) after(0.12, ^{ L(@"@@@@ _performLock sớm"); ((void (*)(id, SEL))objc_msgSend)(d, sel_registerName("_performLock")); L(@"@@@@ _performLock xong"); }); }],
		@[@4, ^{ dump(@"đã tắt sau khi khóa sớm"); shot(@"9-khoa-som"); }],
		@[@2, ^{ L(@"hết"); }],
	], 0);
}
