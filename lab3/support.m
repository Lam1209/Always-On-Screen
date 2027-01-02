// Phần thay thế cho ElleKit và IOKit khi chạy tweak trong SpringBoard của iOS Simulator, cộng các kịch bản thử.
// Biến môi trường: AODX_DIR = thư mục kết quả, AODX_KICHBAN = các kịch bản cách nhau bằng dấu phẩy,
// AODX_GIALAP = phần cứng giả lập (tui = bộ nhận biết túi quần của iOS, giatoc = gia tốc kế, pin = pin và sạc, tkpin = Chế độ nguồn điện thấp).
#import <UIKit/UIKit.h>
#import <CoreMotion/CoreMotion.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <dlfcn.h>
#import <notify.h>
#import <mach/mach.h>
#import <mach/mach_time.h>
#import <sys/time.h>
#import <sys/resource.h>
#include <stdio.h>
#include <string.h>

static FILE *out; static double t0; static NSString *dir; static BOOL inSpringBoard;
static double now(void) { struct timeval t; gettimeofday(&t, NULL); return t.tv_sec + t.tv_usec / 1e6; }
static void L(NSString *f, ...) { if (!out) return; va_list a; va_start(a, f); NSString *s = [[NSString alloc] initWithFormat:f arguments:a]; va_end(a);
	@synchronized([NSObject class]) { fprintf(out, "%9.3f %c %s\n", now() - t0, [NSThread isMainThread] ? ' ' : '*', s.UTF8String); fflush(out); } }

#pragma mark - IOKit

static volatile BOOL dangGiuNguon; static volatile int soLanGiu;
int IOPMAssertionCreateWithName(CFStringRef t, uint32_t l, CFStringRef n, uint32_t *i) { L(@"nguồn: giữ máy thức"); dangGiuNguon = YES; soLanGiu++; *i = 7; return 0; }
int IOPMAssertionRelease(uint32_t i) { L(@"nguồn: thả"); dangGiuNguon = NO; return 0; }
// Dung lượng pin thô (mAh) mà bản 2.4.0 đọc qua IOKit.
static volatile int dungLuongPin = 2000;
CFMutableDictionaryRef IOServiceMatching(const char *n) { L(@"IOKit: tìm %s", n); return CFDictionaryCreateMutable(NULL, 0, &kCFTypeDictionaryKeyCallBacks, &kCFTypeDictionaryValueCallBacks); }
uint32_t IOServiceGetMatchingService(uint32_t port, CFDictionaryRef d) { if (d) CFRelease(d); return 77; }
CFTypeRef IORegistryEntryCreateCFProperty(uint32_t e, CFStringRef k, CFAllocatorRef a, uint32_t o) { int v = dungLuongPin; BOOL co = CFEqual(k, CFSTR("AppleRawCurrentCapacity")); L(@"IOKit: đọc %@ -> %@", k, co ? @(v) : @"không có"); return co ? CFNumberCreate(NULL, kCFNumberIntType, &v) : NULL; }
int IOObjectRelease(uint32_t o) { return 0; }

#pragma mark - Thay hàm bằng cơ chế interpose của dyld, để kiểm tra được cả đường hook hàm C của iOS 15

extern float BKSHIDServicesGetBacklightFactor(void); extern void BKSDisplayServicesSetScreenBlanked(bool); extern void BKSDisplayServicesWillUnblank(void);
extern void BKSHIDServicesSetBacklightFactorWithFadeDuration(float, double, long, long, long, long); extern void BKSHIDServicesSetBacklightFactorWithFadeDurationSilently(float, double, long, long, long, long);
static float (*replGet)(void); static void (*replBlank)(bool); static volatile BOOL tamNenNgat; static volatile int soLenhTamNen;
static float realGet(void) { return BKSHIDServicesGetBacklightFactor(); }
static volatile int soLanNgat;
static void realBlank(bool b) { static int giong; if (b != tamNenNgat) giong = 0; if (++giong <= 20) L(@"      TẤM NỀN %@%@", b ? @"NGẮT" : @"nối", giong == 20 ? @" (từ đây thôi ghi các lần giống nhau)" : @""); tamNenNgat = b; soLenhTamNen++; if (b) soLanNgat++; BKSDisplayServicesSetScreenBlanked(b); }
static float myGet(void) { return replGet ? replGet() : realGet(); }
static void myBlank(bool b) { if (replBlank) replBlank(b); else realBlank(b); }
static void mySet(float f, double d, long a, long b, long c, long e) { L(@"      TẤM NỀN hệ số %.3f (d=%.3f/%.3f x0=%ld x1=%ld x2=%ld)", f, d, (double)*(float *)&d, a, b, c); soLenhTamNen++; BKSHIDServicesSetBacklightFactorWithFadeDuration(f, d, a, b, c, e); }
static void mySetS(float f, double d, long a, long b, long c, long e) { L(@"      TẤM NỀN hệ số %.3f im lặng (d=%.3f/%.3f x0=%ld x1=%ld x2=%ld)", f, d, (double)*(float *)&d, a, b, c); soLenhTamNen++; BKSHIDServicesSetBacklightFactorWithFadeDurationSilently(f, d, a, b, c, e); }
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

#pragma mark - Gọi nhanh vào SpringBoard

static id msg(id o, const char *sel) { SEL s = sel_registerName(sel); return [o respondsToSelector:s] ? ((id (*)(id, SEL))objc_msgSend)(o, s) : nil; }
static BOOL msgb(id o, const char *sel) { SEL s = sel_registerName(sel); return [o respondsToSelector:s] ? ((BOOL (*)(id, SEL))objc_msgSend)(o, s) : NO; }
static id shared(const char *c) { return msg(objc_getClass(c), "sharedInstance"); }
static IMP thay(Class c, const char *sel, id khoi) { // thay một phương thức bằng khối, trả về bản gốc
	SEL s = sel_registerName(sel); Method m = c ? class_getInstanceMethod(c, s) : NULL; if (!m) { L(@"(không có %@ %s)", c, sel); return NULL; }
	IMP cu = method_getImplementation(m), moi = imp_implementationWithBlock(khoi);
	if (!class_addMethod(c, s, moi, method_getTypeEncoding(m))) method_setImplementation(m, moi);
	return cu;
}
static id manager(void) { return msg(objc_getClass("AODManager"), "shared"); }
static NSInteger state(void) { id m = manager(); return m ? ((NSInteger (*)(id, SEL))objc_msgSend)(m, sel_registerName("state")) : -1; }
static BOOL screenOn(void) { return msgb(shared("SBBacklightController"), "screenIsOn"); }
static BOOL locked(void) { return msgb(shared("SBLockScreenManager"), "isUILocked"); }

#pragma mark - Chụp và ghi lại

static void grab(NSString *n) { // chụp cả màn hình như máy chủ hiển thị đang vẽ, gọi được từ luồng nào cũng được
	static UIImage *(*create)(void); if (!create) create = dlsym(RTLD_DEFAULT, "_UICreateScreenUIImage"); if (!create) { L(@"!!!! không có hàm chụp"); return; }
	@autoreleasepool { UIImage *i = create(); CGImageRef g = i.CGImage; if (!g) { L(@"!!!! chụp hỏng"); return; } size_t w = 260, h = CGImageGetHeight(g) * w / CGImageGetWidth(g);
		CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB(); CGContextRef c = CGBitmapContextCreate(NULL, w, h, 8, 0, cs, kCGImageAlphaNoneSkipLast); CGContextSetInterpolationQuality(c, kCGInterpolationMedium); CGContextDrawImage(c, CGRectMake(0, 0, w, h), g);
		CGImageRef small = CGBitmapContextCreateImage(c); [UIImageJPEGRepresentation([UIImage imageWithCGImage:small], 0.8) writeToFile:[dir stringByAppendingPathComponent:[n stringByAppendingString:@".jpg"]] atomically:YES];
		CGImageRelease(small); CGContextRelease(c); CGColorSpaceRelease(cs); } }
static void shot(NSString *n) { double t = now(); grab(n); L(@"--- chụp %@ (%.0f ms)", n, (now() - t) * 1000); }
static void burst(NSString *n, double seconds) { double begin = now(); dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{ int k = 0; while (now() - begin < seconds) { double t = now() - begin; grab([NSString stringWithFormat:@"%@-%05.0f", n, t * 1000]); k++; usleep(25000); } L(@"--- loạt %@: %d ảnh", n, k); }); }
static NSString *tinhTrang(void) { UIViewController *c = msg(shared("SBLockScreenManager"), "coverSheetViewController"); UIWindow *w = c.viewIfLoaded.window;
	return [NSString stringWithFormat:@"AOD=%ld khóa=%d bật=%d cửa sổ khóa ẩn=%d mức=%.0f tấm nền=%.3f%@", (long)state(), locked(), screenOn(), !w || w.hidden, w.windowLevel, realGet(), tamNenNgat ? @" NGẮT" : @""]; }
static void say(NSString *why) { L(@"== %@: %@", why, tinhTrang()); }
static void watch(double t, NSString *last) {
	NSString *s = tinhTrang(), *k = [s componentsSeparatedByString:@" tấm nền="][0]; if (![k isEqual:last]) L(@"~ %@", s);
	if (now() < t) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 8 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{ watch(t, k); });
}
static BOOL chupLoat = YES;
static void nutNguon(void) { ((void (*)(id, SEL))objc_msgSend)([UIApplication sharedApplication], sel_registerName("_simulateLockButtonPress")); }
static void nutHome(void) { ((void (*)(id, SEL, id))objc_msgSend)([UIApplication sharedApplication], sel_registerName("_simulateHomeButtonPressWithCompletion:"), nil); }
static void press(NSString *why) { say(why); if (chupLoat) { burst([why stringByReplacingOccurrencesOfString:@" " withString:@"_"], [@(getenv("AODX_LOAT") ?: "2.6") doubleValue]); watch(now() + 2, nil); } L(@"@@@@ NÚT NGUỒN (%@)", why); nutNguon(); }
static void home(NSString *why) { say(why); if (chupLoat) { burst([why stringByReplacingOccurrencesOfString:@" " withString:@"_"], [@(getenv("AODX_LOAT") ?: "2.6") doubleValue]); watch(now() + 2, nil); } L(@"@@@@ NÚT HOME (%@)", why); nutHome(); }
static void unlock(void) { L(@"@@@@ mở khóa"); ((BOOL (*)(id, SEL, int, id))objc_msgSend)(shared("SBLockScreenManager"), sel_registerName("unlockUIFromSource:withOptions:"), 17, nil); }
static void report(NSString *name) { NSString *r = msg(manager(), "report"); [r writeToFile:[dir stringByAppendingPathComponent:name] atomically:YES encoding:NSUTF8StringEncoding error:nil]; }
static void tree(UIView *v, int d, int *left) { if (d > 22 || --*left < 0) return; CGRect f = v.frame; UIResponder *r = v.nextResponder;
	L(@"%*s%@ a=%.2f%@ (%.0f,%.0f %.0fx%.0f)%@%@", d * 2, "", [v class], v.alpha, v.hidden ? @" HIDDEN" : @"", f.origin.x, f.origin.y, f.size.width, f.size.height, [r isKindOfClass:[UIViewController class]] ? [NSString stringWithFormat:@" <%@>", [r class]] : @"", v.layer.animationKeys.count ? [NSString stringWithFormat:@" [%@]", [v.layer.animationKeys componentsJoinedByString:@","]] : @"");
	for (UIView *s in v.subviews) tree(s, d + 1, left); }
static NSArray *allWindows(void) { return ((id (*)(id, SEL, BOOL, BOOL))objc_msgSend)([UIWindow class], sel_registerName("allWindowsIncludingInternalWindows:onlyVisibleWindows:"), YES, YES); }
static void windows(NSString *why) { L(@"######## cửa sổ: %@", why); for (UIWindow *w in allWindows()) L(@"  %@ mức %.2f a=%.2f %@", [w class], w.windowLevel, w.alpha, [w.windowScene class]); }
static void dump(NSString *why) { L(@"######## %@", why); say(why); int left = 260; UIViewController *c = msg(shared("SBLockScreenManager"), "coverSheetViewController"); UIView *root = c.viewIfLoaded.window ?: c.viewIfLoaded; if (root) tree(root, 0, &left); windows(why); }
static UIView *tim(UIView *v, const char *cls) { if ([v isKindOfClass:objc_getClass(cls)]) return v; for (UIView *s in v.subviews) { UIView *r = tim(s, cls); if (r) return r; } return nil; }

#pragma mark - Chạy tuần tự trên một luồng riêng

static void chinh(dispatch_block_t b) { dispatch_sync(dispatch_get_main_queue(), ^{ @try { b(); } @catch (id e) { L(@"LỖI %@", e); } }); }
static void cho(double s) { [NSThread sleepForTimeInterval:s]; }
static double choToi(double max, BOOL (^dk)(void)) { double b = now(); __block BOOL ok = NO; while (now() - b < max) { chinh(^{ ok = dk(); }); if (ok) return now() - b; usleep(15000); } return -1; }
static BOOL nho(NSString *lenh, double max) { // nhờ máy chủ làm giúp một việc rồi đợi trả lời
	static int so; int n = ++so; NSString *tl = [dir stringByAppendingPathComponent:[NSString stringWithFormat:@"tl-%d", n]];
	[[NSString stringWithFormat:@"%d %@", n, lenh] writeToFile:[dir stringByAppendingPathComponent:@"ask"] atomically:YES encoding:NSUTF8StringEncoding error:nil]; L(@"--- nhờ máy chủ: %@", lenh);
	double b = now(); while (now() - b < max) { if ([[NSFileManager defaultManager] fileExistsAtPath:tl]) { L(@"--- máy chủ đã làm: %@ (%.1f giây)", lenh, now() - b); return YES; } usleep(100000); } L(@"!!!! máy chủ không trả lời: %@", lenh); return NO; }
static void caiDat(NSDictionary *d) { for (NSString *k in d) CFPreferencesSetAppValue((__bridge CFStringRef)k, d[k] == [NSNull null] ? NULL : (__bridge CFPropertyListRef)d[k], CFSTR("com.aodx.tweak"));
	CFPreferencesAppSynchronize(CFSTR("com.aodx.tweak")); notify_post("com.aodx.tweak/reload"); L(@"cài đặt: %@", [[d description] stringByReplacingOccurrencesOfString:@"\n" withString:@" "]); cho(0.3); }

#pragma mark - Phần cứng giả lập

static BOOL coGiaLap(NSString *n) { static NSSet *s; if (!s) s = [NSSet setWithArray:[@(getenv("AODX_GIALAP") ?: "") componentsSeparatedByString:@","]]; return [s containsObject:n]; }

// Bộ nhận biết túi quần: máy giả lập có đủ lớp SBPocketStateMonitor nhưng Core Motion báo là không có phần cứng. Trạng thái mới được đưa vào
// đúng cửa mà Core Motion vẫn gọi, nên từ đó trở đi là mã thật của SpringBoard.
static void datTui(long long s) { id m = shared("SBPocketStateMonitor"); SEL f = sel_registerName("pocketStateManager:didUpdateState:"); L(@"@@@@ TÚI QUẦN -> %lld (%@)", s, [m class]); if ([m respondsToSelector:f]) ((void (*)(id, SEL, id, long long))objc_msgSend)(m, f, nil, s); else L(@"!!!! không đưa được trạng thái túi quần"); }

// Gia tốc kế: mỗi mẫu là một lần đánh thức SpringBoard, như trên máy thật.
@interface GiaToc : NSObject @end
@implementation GiaToc - (CMAcceleration)acceleration { extern double giaTocZ; return (CMAcceleration){0.02, 0.01, giaTocZ}; } @end
double giaTocZ = -0.98; static int mauGiaToc; static const void *kHen = &kHen;
static void gaGiaToc(void) { Class c = [CMMotionManager class];
	thay(c, "isAccelerometerAvailable", ^BOOL(id s) { return YES; });
	thay(c, "isAccelerometerActive", ^BOOL(id s) { return objc_getAssociatedObject(s, kHen) != nil; });
	thay(c, "startAccelerometerUpdates", ^(CMMotionManager *s) { if (objc_getAssociatedObject(s, kHen)) return; double k = s.accelerometerUpdateInterval > 0 ? s.accelerometerUpdateInterval : 0.01; L(@"gia tốc kế: bật, %.2f giây một mẫu", k);
		dispatch_source_t h = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0)); dispatch_source_set_timer(h, dispatch_time(DISPATCH_TIME_NOW, k * NSEC_PER_SEC), k * NSEC_PER_SEC, 0);
		dispatch_source_set_event_handler(h, ^{ mauGiaToc++; }); dispatch_resume(h); objc_setAssociatedObject(s, kHen, h, OBJC_ASSOCIATION_RETAIN); });
	thay(c, "stopAccelerometerUpdates", ^(CMMotionManager *s) { dispatch_source_t h = objc_getAssociatedObject(s, kHen); if (h) { dispatch_source_cancel(h); L(@"gia tốc kế: tắt"); } objc_setAssociatedObject(s, kHen, nil, OBJC_ASSOCIATION_RETAIN); });
	thay(c, "accelerometerData", ^id(id s) { return objc_getAssociatedObject(s, kHen) ? [GiaToc new] : nil; }); }

static float mucPin = 0.8; static NSInteger trangThaiPin = 1; // 1 = đang dùng pin, 2 = đang sạc, 3 = đầy
static void gaPin(void) { Class c = [UIDevice class]; thay(c, "batteryLevel", ^float(id s) { return mucPin; }); thay(c, "batteryState", ^NSInteger(id s) { return trangThaiPin; }); }
static void datPin(float m, NSInteger t) { L(@"@@@@ PIN %.0f%% trạng thái %ld", m * 100, (long)t); BOOL a = mucPin != m, b = trangThaiPin != t; mucPin = m; trangThaiPin = t; NSNotificationCenter *n = [NSNotificationCenter defaultCenter];
	if (a) [n postNotificationName:UIDeviceBatteryLevelDidChangeNotification object:[UIDevice currentDevice]]; if (b) [n postNotificationName:UIDeviceBatteryStateDidChangeNotification object:[UIDevice currentDevice]]; }

static void gaTietKiem(void);
static void giaLap(void) {
	if (coGiaLap(@"tui")) thay(object_getClass(objc_getClass("CMPocketStateManager")), "isPocketStateAvailable", ^BOOL(id s) { return YES; });
	if (coGiaLap(@"giatoc")) gaGiaToc();
	if (coGiaLap(@"pin")) gaPin();
	if (coGiaLap(@"tkpin")) gaTietKiem();
}

#pragma mark - Đo điện

typedef struct { uint64_t cpu, idle, intr, lenh, chuky, nangluong, ram; } TienTrinh; // cpu tính bằng nano giây
static BOOL docTienTrinh(pid_t pid, TienTrinh *o) { static int (*f)(int, int, void *); static mach_timebase_info_data_t tb; if (!f) { f = dlsym(RTLD_DEFAULT, "proc_pid_rusage"); mach_timebase_info(&tb); if (!f) L(@"!!!! không có proc_pid_rusage"); }
	struct rusage_info_v4 r; memset(&r, 0, sizeof r); if (!f || f(pid, RUSAGE_INFO_V4, &r) != 0) return NO;
	o->cpu = (r.ri_user_time + r.ri_system_time) * tb.numer / tb.denom; o->idle = r.ri_pkg_idle_wkups; o->intr = r.ri_interrupt_wkups; o->lenh = r.ri_instructions; o->chuky = r.ri_cycles; o->nangluong = r.ri_billed_energy; o->ram = r.ri_phys_footprint; return YES; }
static NSDictionary<NSNumber *, NSArray *> *docMoiTienTrinh(void) { // mọi tiến trình khác của máy giả lập: pid -> (tên, số đo)
	static int (*list)(uint32_t, uint32_t, void *, int); static int (*path)(int, void *, uint32_t); if (!list) { list = dlsym(RTLD_DEFAULT, "proc_listpids"); path = dlsym(RTLD_DEFAULT, "proc_pidpath"); } if (!list || !path) return @{};
	NSMutableDictionary *d = [NSMutableDictionary dictionary]; int pids[4096]; int n = list(1, 0, pids, sizeof pids) / (int)sizeof(int); char p[4096];
	for (int i = 0; i < n; i++) { if (pids[i] <= 0 || pids[i] == getpid() || path(pids[i], p, sizeof p) <= 0) continue; if (!strstr(p, "RuntimeRoot") && !strstr(p, "CoreSimulator/Devices")) continue;
		TienTrinh t; if (docTienTrinh(pids[i], &t)) d[@(pids[i])] = @[@(p).lastPathComponent, [NSData dataWithBytes:&t length:sizeof t]]; }
	return d; }
static uint32_t soKhung(void) { static uint32_t (*f)(mach_port_t); static BOOL xem; if (!xem) { xem = YES; f = dlsym(RTLD_DEFAULT, "CARenderServerGetFrameCounter"); if (!f) L(@"!!!! không có CARenderServerGetFrameCounter"); } return f ? f(0) : 0; }

// Mỗi lần luồng chính tỉnh dậy: lúc nào, làm việc bao lâu.
static volatile uint32_t soLanTinh; static double luc[16384]; static float lam[16384];
static void theoDoiLuongChinh(void) { CFRunLoopObserverRef o = CFRunLoopObserverCreateWithHandler(NULL, kCFRunLoopAfterWaiting | kCFRunLoopBeforeWaiting, true, 0, ^(CFRunLoopObserverRef ob, CFRunLoopActivity a) {
	if (a == kCFRunLoopAfterWaiting) { uint32_t i = soLanTinh % 16384; luc[i] = now(); lam[i] = 0; soLanTinh++; } else if (soLanTinh) { uint32_t i = (soLanTinh - 1) % 16384; if (lam[i] == 0) lam[i] = now() - luc[i]; } });
	CFRunLoopAddObserver(CFRunLoopGetMain(), o, kCFRunLoopCommonModes); }

// Đếm số lần chạy của mọi hàm không tham số trong hai lớp chính của tweak.
static NSMutableDictionary<NSString *, NSNumber *> *dem;
static void demHam(const char *cls) { Class c = objc_getClass(cls); unsigned n = 0; Method *m = class_copyMethodList(c, &n); if (!dem) dem = [NSMutableDictionary dictionary];
	for (unsigned i = 0; i < n; i++) { const char *t = method_getTypeEncoding(m[i]), *s = sel_getName(method_getName(m[i])); if (strcmp(t, "v16@0:8") || s[0] == '.' || !strcmp(s, "dealloc")) continue; IMP cu = method_getImplementation(m[i]); SEL sel = method_getName(m[i]); NSString *k = @(s);
		method_setImplementation(m[i], imp_implementationWithBlock(^(id me) { @synchronized(dem) { dem[k] = @(dem[k].intValue + 1); } ((void (*)(id, SEL))cu)(me, sel); })); } free(m); }

@interface Mau : NSObject { @public double t; uint32_t khung, tinh; TienTrinh toi; double cpu2; struct task_power_info nguon; NSDictionary *khac, *ham; int giaToc, lenhNen; } @end
@implementation Mau @end
static Mau *layMau(BOOL cuoi) { Mau *m = [Mau new]; if (!cuoi) m->khac = docMoiTienTrinh();
	@synchronized(dem) { m->ham = [dem copy]; } m->giaToc = mauGiaToc; m->lenhNen = soLenhTamNen; m->khung = soKhung(); m->tinh = soLanTinh; struct rusage u; getrusage(RUSAGE_SELF, &u); m->cpu2 = u.ru_utime.tv_sec + u.ru_stime.tv_sec + (u.ru_utime.tv_usec + u.ru_stime.tv_usec) / 1e6;
	mach_msg_type_number_t c = TASK_POWER_INFO_COUNT; task_info(mach_task_self(), TASK_POWER_INFO, (task_info_t)&m->nguon, &c); docTienTrinh(getpid(), &m->toi); m->t = now(); if (cuoi) m->khac = docMoiTienTrinh(); return m; }
static void inMau(NSString *nhan, Mau *a, Mau *b) { double s = b->t - a->t, k = 60.0 / s; __block double cpuKhac = 0, thucKhac = 0; NSMutableArray *ds = [NSMutableArray array]; __block double bb = 0, bbThuc = 0;
	[b->khac enumerateKeysAndObjectsUsingBlock:^(NSNumber *pid, NSArray *v, BOOL *stop) { TienTrinh y, x; memset(&x, 0, sizeof x); [v[1] getBytes:&y length:sizeof y]; NSArray *cu = a->khac[pid]; if (cu) [cu[1] getBytes:&x length:sizeof x]; double cpu = (y.cpu - x.cpu) / 1e6 * k, th = (y.idle - x.idle + y.intr - x.intr) * k;
		cpuKhac += cpu; thucKhac += th; if ([v[0] isEqual:@"backboardd"]) { bb = cpu; bbThuc = th; } if (cpu > 0.5 || th > 2) [ds addObject:@[@(cpu), @(th), v[0]]]; }];
	[ds sortUsingComparator:^NSComparisonResult(NSArray *x, NSArray *y) { return [y[0] compare:x[0]]; }];
	L(@"ĐO|%@|giây=%.1f|khung/phút=%.1f|SB cpu ms/phút=%.1f|SB cpu(getrusage) ms/phút=%.1f|SB idle-wakeup/phút=%.1f|SB interrupt-wakeup/phút=%.1f|SB timer-wakeup/phút=%.1f|luồng chính tỉnh/phút=%.1f|lệnh máy triệu/phút=%.1f|năng lượng mJ/phút=%.2f|backboardd cpu ms/phút=%.1f|backboardd wakeup/phút=%.1f|mọi tiến trình khác cpu ms/phút=%.1f|mọi tiến trình khác wakeup/phút=%.1f|gia tốc mẫu/phút=%.1f|lệnh tấm nền=%d|RAM MB=%.1f", nhan, s,
		(b->khung - a->khung) * k, (b->toi.cpu - a->toi.cpu) / 1e6 * k, (b->cpu2 - a->cpu2) * 1000 * k, (b->toi.idle - a->toi.idle) * k, (b->toi.intr - a->toi.intr) * k, (b->nguon.task_timer_wakeups_bin_1 + b->nguon.task_timer_wakeups_bin_2 - a->nguon.task_timer_wakeups_bin_1 - a->nguon.task_timer_wakeups_bin_2) * k,
		(b->tinh - a->tinh) * k, (b->toi.lenh - a->toi.lenh) / 1e6 * k, (b->toi.nangluong - a->toi.nangluong) / 1e6 * k, bb, bbThuc, cpuKhac, thucKhac, (b->giaToc - a->giaToc) * k, b->lenhNen - a->lenhNen, b->toi.ram / 1048576.0);
	NSMutableArray *h = [NSMutableArray array]; for (NSString *q in [b->ham.allKeys sortedArrayUsingSelector:@selector(compare:)]) { int d = b->ham[q] ? [b->ham[q] intValue] - [a->ham[q] intValue] : 0; if (d) [h addObject:[NSString stringWithFormat:@"%@ %d", q, d]]; } L(@"   hàm của tweak đã chạy: %@", h.count ? [h componentsJoinedByString:@", "] : @"không có");
	NSMutableArray *t = [NSMutableArray array]; for (NSArray *q in ds) { if (t.count >= 12) break; [t addObject:[NSString stringWithFormat:@"%@ %.1f ms/%.0f lần", q[2], [q[0] doubleValue], [q[1] doubleValue]]]; } L(@"   tiến trình khác (mỗi phút): %@", [t componentsJoinedByString:@", "]);
	NSMutableString *w = [NSMutableString string]; uint32_t from = b->tinh - a->tinh > 16000 ? b->tinh - 16000 : a->tinh; int in = 0; double tong = 0; for (uint32_t i = from; i < b->tinh; i++) { tong += lam[i % 16384]; if (lam[i % 16384] > 0.0015 && in++ < 60) [w appendFormat:@" %.2f(%.1f)", luc[i % 16384] - a->t, lam[i % 16384] * 1000]; } L(@"   luồng chính bận %.1f ms/phút; các lần quá 1,5 ms, giây(ms):%@", tong * 1000 * k, w); }
static void choDenGiay(double giay) { double g = fmod(now(), 60.0), d = giay - g; if (d < 0) d += 60; cho(d); } // chờ tới giây thứ mấy của phút, để lần đo nào cũng chứa số lần đổi phút như nhau
static void doDien(NSString *nhan, double giay) { chinh(^{ say([@"trước khi đo: " stringByAppendingString:nhan]); }); cho(1); Mau *a = layMau(NO); cho(giay); Mau *b = layMau(YES); inMau(nhan, a, b); chinh(^{ say([@"sau khi đo: " stringByAppendingString:nhan]); }); }
static double cpuSB(void) { TienTrinh t; return docTienTrinh(getpid(), &t) ? t.cpu / 1e9 : 0; }
static void yen(double max) { double b = now(); int c = 0; while (now() - b < max && c < 3) { double x = cpuSB(); cho(5); double u = (cpuSB() - x) / 5; c = u < 0.03 ? c + 1 : 0; L(@"... SpringBoard dùng %.1f%% CPU", u * 100); } L(@"đã yên sau %.0f giây", now() - b); }
static void dongThoiGianKhung(NSString *nhan, double giay) { NSMutableString *s = [NSMutableString string]; double b = now(); uint32_t c = soKhung(); int n = 0; while (now() - b < giay) { usleep(100000); uint32_t k = soKhung(); if (k != c && n++ < 400) [s appendFormat:@" %.1f(+%u)", fmod(now(), 60), k - c]; c = k; } L(@"KHUNG|%@|giây trong phút(số khung vẽ thêm):%@", nhan, s); }

#pragma mark - Kịch bản

static void moMay(void) { chinh(^{ if (!screenOn()) nutNguon(); }); cho(2); chinh(^{ unlock(); }); double d = choToi(8, ^{ return (BOOL)!locked(); }); L(@"đã mở khóa sau %.2f giây", d); cho(3); }
static double khoa(BOOL coAOD) { chinh(^{ L(@"@@@@ NÚT NGUỒN"); nutNguon(); }); double d = coAOD ? choToi(10, ^{ return (BOOL)(state() == 2); }) : choToi(10, ^{ return (BOOL)(!screenOn() && locked()); }); L(@"%@ sau %.2f giây", coAOD ? @"AOD hiện" : @"màn hình tắt", d); return d; }

// Chờ cả máy giả lập yên, không chỉ SpringBoard: iOS vừa dựng xong thì các dịch vụ nền của nó còn bận nhiều phút.
static double cpuCaMay(void) { double t = 0; NSDictionary *d = docMoiTienTrinh(); for (NSArray *v in d.allValues) { TienTrinh x; [v[1] getBytes:&x length:sizeof x]; t += x.cpu / 1e9; } return t + cpuSB(); }
static void yenCaMay(double max) { double b = now(); int c = 0; while (now() - b < max && c < 2) { double x = cpuCaMay(); cho(10); double u = (cpuCaMay() - x) / 10; c = u < 0.25 ? c + 1 : 0; L(@"... cả máy giả lập dùng %.0f%% CPU", u * 100); } L(@"cả máy yên sau %.0f giây", now() - b); }

// So sánh ba trạng thái: AOD hiện, khóa máy với tweak đã tắt (AODX_BO_TAT: bỏ qua, vì bản 2.3.0 bị lặp vô hạn ở đây), AOD hiện nhưng không có Pocket Mode.
static void kbNguon(void) {
	double dai = atof(getenv("AODX_GIAY") ?: "120"); moMay(); caiDat(@{@"enabled": @1, @"notifications": @1, @"pocketMode": @1}); yenCaMay(300);
	khoa(YES); cho(8); choDenGiay(8); doDien(@"AOD hiện", dai); chinh(^{ shot(@"nguon-aod"); }); moMay();
	if (!getenv("AODX_BO_TAT")) { caiDat(@{@"enabled": @0}); khoa(NO); cho(8); choDenGiay(8); doDien(@"khóa máy, tweak tắt", dai); moMay(); }
	caiDat(@{@"enabled": @1, @"pocketMode": @0}); khoa(YES); cho(8); choDenGiay(8); doDien(@"AOD hiện, không Pocket Mode", 60); dongThoiGianKhung(@"AOD hiện", 62); moMay(); caiDat(@{@"pocketMode": @1}); report(@"nhatky-nguon.txt"); }

static void kbNhac(void) { // trình phát nhạc trên màn hình khóa trong lúc AOD hiện
	moMay(); caiDat(@{@"enabled": @1, @"notifications": @1, @"pocketMode": @1}); nho(@"nhac", 90); cho(8); chinh(^{ shot(@"nhac-1-app"); nutHome(); }); cho(3);
	chinh(^{ nutNguon(); }); cho(4); chinh(^{ nutNguon(); }); cho(4); chinh(^{ shot(@"nhac-2-man-hinh-khoa"); UIViewController *c = msg(shared("SBLockScreenManager"), "coverSheetViewController"); UIView *v = tim(c.viewIfLoaded.window, "MRUNowPlayingView") ?: tim(c.viewIfLoaded.window, "MRUCoverSheetView"); int left = 120; L(@"trình phát nhạc: %@", v); if (v) tree(v, 0, &left); });
	yen(60); khoa(YES); cho(6); chinh(^{ shot(@"nhac-3-aod"); UIViewController *c = msg(shared("SBLockScreenManager"), "coverSheetViewController"); id v = tim(c.viewIfLoaded.window, "MRUNowPlayingTimeControlsView"); CADisplayLink *k = [v respondsToSelector:sel_registerName("displayLink")] ? msg(v, "displayLink") : nil;
		L(@"đồng hồ bài hát %@: display link %@ tạm dừng=%d nhịp=%ld", [v class], k, k.paused, (long)k.preferredFramesPerSecond); if (v) { int left = 40; tree(v, 0, &left); } });
	choDenGiay(8); doDien(@"AOD hiện + đang phát nhạc", 60); chinh(^{ shot(@"nhac-4-aod"); }); dongThoiGianKhung(@"AOD + nhạc", 12); cho(3); chinh(^{ shot(@"nhac-5-aod"); });
	moMay(); chinh(^{ UIViewController *c = msg(shared("SBLockScreenManager"), "coverSheetViewController"); id v = tim(c.viewIfLoaded.window, "MRUNowPlayingTimeControlsView"); CADisplayLink *k = [v respondsToSelector:sel_registerName("displayLink")] ? msg(v, "displayLink") : nil; L(@"sau khi mở máy: display link %@ tạm dừng=%d nhịp=%ld", k, k.paused, (long)k.preferredFramesPerSecond); });
	if (!getenv("AODX_BO_TAT")) { caiDat(@{@"enabled": @0}); khoa(NO); cho(8); choDenGiay(8); doDien(@"khóa máy, tweak tắt + đang phát nhạc", 60); moMay(); } caiDat(@{@"enabled": @1}); nho(@"dungnhac", 20); report(@"nhatky-nhac.txt"); }

static void lietKe(const char *ten) { Class c = objc_getClass(ten); L(@"######## lớp %s: %@, nằm ở %s", ten, c, c ? class_getImageName(c) : "-"); if (!c) return;
	for (int meta = 1; meta >= 0; meta--) { unsigned n = 0; Method *m = class_copyMethodList(meta ? object_getClass(c) : c, &n); for (unsigned i = 0; i < n; i++) L(@"  %c%s  %s", meta ? '+' : '-', sel_getName(method_getName(m[i])), method_getTypeEncoding(m[i])); free(m); } }
extern const char *_protocol_getMethodTypeEncoding(Protocol *p, SEL sel, BOOL batBuoc, BOOL cuaDoiTuong);
static void giaoThuc(Protocol *p) { if (!p) return; L(@"  giao thức %s", protocol_getName(p)); for (int bb = 1; bb >= 0; bb--) for (int dt = 1; dt >= 0; dt--) { unsigned n = 0; struct objc_method_description *d = protocol_copyMethodDescriptionList(p, bb, dt, &n); for (unsigned i = 0; i < n; i++) L(@"    %c%s (%s) %s | kiểu đầy đủ: %s", dt ? '-' : '+', sel_getName(d[i].name), bb ? "bắt buộc" : "tùy chọn", d[i].types, _protocol_getMethodTypeEncoding(p, d[i].name, bb, dt) ?: "-"); free(d); } }
// Bộ đếm khung hình chạy 1 lần mỗi giây rồi trả lại nhịp cũ có đúng không
@interface DemNhip : NSObject { @public int n; } - (void)nhip:(CADisplayLink *)l; @end
@implementation DemNhip - (void)nhip:(CADisplayLink *)l { n++; } @end
static void kbNhip(void) { DemNhip *d = [DemNhip new]; __block CADisplayLink *l; __block CAFrameRateRange cu; __block int bao = 0; void (^dem1)(NSString *, double) = ^(NSString *k, double s) { chinh(^{ d->n = 0; }); cho(s); chinh(^{ bao = d->n; }); L(@"bộ đếm khung hình, %@: %d nhịp trong %.0f giây", k, bao, s); };
	chinh(^{ l = [CADisplayLink displayLinkWithTarget:d selector:@selector(nhip:)]; [l addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes]; cu = l.preferredFrameRateRange; L(@"nhịp mặc định %.0f-%.0f (%.0f)", cu.minimum, cu.maximum, cu.preferred); }); dem1(@"mặc định", 2);
	chinh(^{ l.preferredFrameRateRange = CAFrameRateRangeMake(1, 1, 1); CAFrameRateRange r = l.preferredFrameRateRange; L(@"đặt 1 lần mỗi giây -> %.0f-%.0f (%.0f)", r.minimum, r.maximum, r.preferred); }); dem1(@"1 lần mỗi giây", 5); L(@"KT|%@|đặt 1 lần mỗi giây: %d nhịp trong 5 giây", bao >= 4 && bao <= 6 ? @"đạt" : @"HỎNG", bao);
	chinh(^{ l.preferredFrameRateRange = cu; }); dem1(@"trả lại nhịp cũ", 2); L(@"KT|%@|trả lại nhịp cũ: %d nhịp trong 2 giây", bao > 40 ? @"đạt" : @"HỎNG", bao); chinh(^{ [l invalidate]; }); }

static void kbDoPM(void) { // _PMLowPowerMode có thật sự trả lời không
	chinh(^{ L(@"lớp có sẵn khi chưa nạp gì thêm: %@", objc_getClass("_PMLowPowerMode")); });
	const char *hang[] = {"kPMLPMSourceControlCenter", "kPMLPMSourceLostMode", "kPMLPMSourceReenableBulletin", "kPMLPMSourceSettings", "kPMLPMSourceSiri", "kPMLPMSourceSpringBoardAlert", "kPMLPMSourceSystemDisable", "kPMLPMSourceWorkouts", "kPMLowPowerModeServiceName"};
	for (int i = 0; i < 9; i++) { void **p = dlsym(RTLD_DEFAULT, hang[i]); L(@"  %s = %@", hang[i], p ? (__bridge id)*p : @"(không có)"); }
	lietKe("_PMLowPowerMode"); Protocol *pr = objc_getProtocol("_PMLowPowerModeProtocol"); L(@"giao thức XPC: %@", pr); if (pr) for (int q = 0; q < 2; q++) { unsigned n = 0; struct objc_method_description *d = protocol_copyMethodDescriptionList(pr, q, YES, &n); for (unsigned i = 0; i < n; i++) L(@"  %s %s (%d)", sel_getName(d[i].name), d[i].types, q); free(d); }
	lietKe("SBPocketStateMonitor"); lietKe("CMPocketStateManager"); lietKe("MRUNowPlayingTimeControlsView"); lietKe("SBDefaultProximityBacklightPolicy"); lietKe("SBProximitySensorManager");
	{ unsigned n = 0; Class c = objc_getClass("_PMLowPowerMode"); Protocol * __unsafe_unretained *p = class_copyProtocolList(c, &n); L(@"_PMLowPowerMode theo %u giao thức", n); for (unsigned i = 0; i < n; i++) giaoThuc(p[i]); free(p); giaoThuc(objc_getProtocol("_PMLowPowerModeProtocol")); giaoThuc(objc_getProtocol("_PMLowPowerModeProtocolInternal"));
		Method m = class_getInstanceMethod(c, sel_registerName("setPowerMode:fromSource:")); L(@"-setPowerMode:fromSource: %s", m ? method_getTypeEncoding(m) : "không có"); m = class_getInstanceMethod(c, sel_registerName("setPowerMode:fromSource:withCompletion:")); L(@"-setPowerMode:fromSource:withCompletion: %s", m ? method_getTypeEncoding(m) : "không có"); }
	id n = [[NSNotificationCenter defaultCenter] addObserverForName:NSProcessInfoPowerStateDidChangeNotification object:nil queue:nil usingBlock:^(NSNotification *x) { L(@">>>> NSProcessInfoPowerStateDidChange: lowPowerModeEnabled=%d", [NSProcessInfo processInfo].lowPowerModeEnabled); }];
	int tk = 0; notify_register_dispatch("com.apple.system.lowpowermode", &tk, dispatch_get_global_queue(0, 0), ^(int t) { uint64_t s = 9; notify_get_state(t, &s); L(@">>>> notify com.apple.system.lowpowermode = %llu", s); }); uint64_t s0 = 9; notify_get_state(tk, &s0); L(@"notify com.apple.system.lowpowermode lúc đầu = %llu", s0);
	id pm = shared("_PMLowPowerMode"); L(@"sharedInstance = %@, lowPowerModeEnabled = %d", pm, [NSProcessInfo processInfo].lowPowerModeEnabled); if (!pm) return;
	SEL get = sel_registerName("getPowerMode"), set = sel_registerName("setPowerMode:fromSource:"), setc = sel_registerName("setPowerMode:fromSource:withCompletion:"); double b = now();
	if ([pm respondsToSelector:get]) { long long v = ((long long (*)(id, SEL))objc_msgSend)(pm, get); L(@"getPowerMode = %lld (%.3f giây)", v, now() - b); } else L(@"không có getPowerMode");
	for (int bat = 1; bat >= 0; bat--) {
		if ([pm respondsToSelector:set]) { b = now(); BOOL ok = ((BOOL (*)(id, SEL, long long, id))objc_msgSend)(pm, set, bat, @"SpringBoard"); L(@"setPowerMode:%d fromSource: -> %d (%.3f giây)", bat, ok, now() - b); } else L(@"không có setPowerMode:fromSource:"); cho(2);
		L(@"  sau 2 giây: lowPowerModeEnabled=%d getPowerMode=%lld", [NSProcessInfo processInfo].lowPowerModeEnabled, [pm respondsToSelector:get] ? ((long long (*)(id, SEL))objc_msgSend)(pm, get) : -1); }
	for (int bat = 1; bat >= 0; bat--) {
		if ([pm respondsToSelector:setc]) { b = now(); double c = b; ((void (*)(id, SEL, long long, id, id))objc_msgSend)(pm, setc, bat, @"SpringBoard", ^(BOOL ok, NSError *e) { L(@"  trả lời sau %.3f giây: ok=%d lỗi=%@", now() - c, ok, e); }); L(@"setPowerMode:%d fromSource:withCompletion: trả về sau %.3f giây", bat, now() - b); } else L(@"không có setPowerMode:fromSource:withCompletion:"); cho(3);
		L(@"  sau 3 giây: lowPowerModeEnabled=%d", [NSProcessInfo processInfo].lowPowerModeEnabled); }
	uint64_t s1 = 9; int r1 = notify_set_state(tk, 1), r2 = notify_post("com.apple.system.lowpowermode"); cho(1); notify_get_state(tk, &s1); L(@"tự đặt trạng thái notify (%d/%d) -> %llu, lowPowerModeEnabled=%d", r1, r2, s1, [NSProcessInfo processInfo].lowPowerModeEnabled); notify_set_state(tk, 0); notify_post("com.apple.system.lowpowermode"); cho(1); L(@"trả lại: lowPowerModeEnabled=%d", [NSProcessInfo processInfo].lowPowerModeEnabled);
	[[NSNotificationCenter defaultCenter] removeObserver:n]; }

static void openSettings(void) { dispatch_async(dispatch_get_global_queue(0, 0), ^{ id w = msg(objc_getClass("LSApplicationWorkspace"), "defaultWorkspace"); BOOL ok = ((BOOL (*)(id, SEL, id))objc_msgSend)(w, sel_registerName("openApplicationWithBundleID:"), @"com.apple.Preferences"); L(@"mở Cài đặt: %d", ok); }); }
static void darkClock(BOOL dark) { UIView *d = msg(msg(shared("SBLockScreenManager"), "coverSheetViewController"), "dateView"); Class s = objc_getClass("_UILegibilitySettings"); if (![d respondsToSelector:sel_registerName("setLegibilitySettings:")]) return;
	id v = ((id (*)(id, SEL, long long))objc_msgSend)([s alloc], sel_registerName("initWithStyle:"), dark ? 2 : 1); ((void (*)(id, SEL, id))objc_msgSend)(d, sel_registerName("setLegibilitySettings:"), v); L(@"đổi kiểu chữ đồng hồ: %@", v); }
static void go(NSArray *steps, NSUInteger i, dispatch_semaphore_t xong) { if (i >= steps.count) { dispatch_semaphore_signal(xong); return; }
	dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)([steps[i][0] doubleValue] * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ @try { ((dispatch_block_t)steps[i][1])(); } @catch (id e) { L(@"LỖI %@", e); } go(steps, i + 1, xong); }); }
static void kbHinh(void) { // trình tự nhìn bằng mắt, giống hệt các lượt thử trước để so sánh
	caiDat(@{@"enabled": @1, @"notifications": @1, @"pocketMode": @1}); nho(@"quay", 60);
	NSArray *steps = @[
		@[@1, ^{ unlock(); }],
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
		@[@1, ^{ dispatch_async(dispatch_get_global_queue(0, 0), ^{ nho(@"push", 20); }); }],
		@[@6, ^{ say(@"có thông báo"); shot(@"12-thong-bao"); }],
		@[@8, ^{ if (screenOn()) press(@"13 tắt khi có thông báo"); }],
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
		@[@4, ^{ windows(@"Màn hình chính"); shot(@"22-home"); press(@"23 khóa từ Màn hình chính lần ba"); }],
		@[@4, ^{ shot(@"24-aod-lan-ba"); press(@"25 mở máy ngay"); }],
		@[@0.25, ^{ press(@"26 tắt ngay khi vừa mở"); }],
		@[@4, ^{ say(@"AOD sau khi bật tắt nhanh"); shot(@"27-aod-sau-bat-tat"); press(@"28 mở máy"); }],
		@[@3, ^{ shot(@"29-man-hinh-khoa"); unlock(); }],
		@[@3, ^{ shot(@"30-home"); L(@"hết"); }],
	];
	dispatch_semaphore_t xong = dispatch_semaphore_create(0); dispatch_async(dispatch_get_main_queue(), ^{ go(steps, 0, xong); }); dispatch_semaphore_wait(xong, DISPATCH_TIME_FOREVER); nho(@"ngungquay", 60); report(@"nhatky-hinh.txt"); }

#include "kichban.h"

static void tepTrong(NSString *n) { [@"" writeToFile:[dir stringByAppendingPathComponent:n] atomically:YES encoding:NSUTF8StringEncoding error:nil]; }
static void chayKichBan(void) {
	NSDictionary *moi = @{@"nguon": ^{ kbNguon(); }, @"nhac": ^{ kbNhac(); }, @"dopm": ^{ kbDoPM(); }, @"nhip": ^{ kbNhip(); }, @"hinh": ^{ kbHinh(); }}; NSMutableDictionary *bang = [moi mutableCopy]; [bang addEntriesFromDictionary:kichBanThem()];
	for (NSString *k in [@(getenv("AODX_KICHBAN") ?: "hinh") componentsSeparatedByString:@","]) { dispatch_block_t b = bang[k]; L(@"################ kịch bản %@%@", k, b ? @"" : @": không có"); if (b) @try { b(); } @catch (id e) { L(@"LỖI %@", e); } }
	L(@"################ hết"); report(@"nhatky.txt"); tepTrong(@"done"); }

__attribute__((constructor)) static void start(void) {
	inSpringBoard = [[NSProcessInfo processInfo].processName isEqualToString:@"SpringBoard"]; if (!inSpringBoard) return;
	dir = @(getenv("AODX_DIR") ?: "/tmp/aodx"); t0 = now(); out = fopen([dir stringByAppendingPathComponent:@"trace.txt"].UTF8String, "a");
	L(@"SpringBoard khởi động, iOS %@ %s, giờ %@", [NSProcessInfo processInfo].operatingSystemVersionString, getenv("SIMULATOR_DEVICE_NAME") ?: "", [NSDate date]);
	if ([[NSFileManager defaultManager] fileExistsAtPath:[dir stringByAppendingPathComponent:@"dachay"]]) { L(@"!!!! SpringBoard đã khởi động lại giữa chừng"); if (!getenv("AODX_CHORESPRING")) { report(@"nhatky.txt"); tepTrong(@"done"); return; } }
	giaLap();
	dispatch_async(dispatch_get_main_queue(), ^{ theoDoiLuongChinh(); demHam("AODManager"); demHam("AODStage");
		dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{ NSThread *t = [[NSThread alloc] initWithBlock:^{ cho(atof(getenv("AODX_CHO") ?: "25")); tepTrong(@"dachay"); chayKichBan(); }]; t.name = @"thu nghiem"; t.stackSize = 4 << 20; [t start]; }); });
}

__attribute__((weak)) void lrGiaMatMa(BOOL co) {}  // chỉ có thật trong bản thử của Lock Recorder
