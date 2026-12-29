// Chạy thẳng trên macOS: macOS có cùng LowPowerMode.framework với iOS, nên đọc được kiểu của từng phương thức ở đây.
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <dlfcn.h>
extern const char *_protocol_getMethodTypeEncoding(Protocol *p, SEL sel, BOOL batBuoc, BOOL cuaDoiTuong);
static void giaoThuc(Protocol *p) { if (!p) return; printf("giao thức %s\n", protocol_getName(p)); for (int bb = 1; bb >= 0; bb--) for (int dt = 1; dt >= 0; dt--) { unsigned n = 0; struct objc_method_description *d = protocol_copyMethodDescriptionList(p, bb, dt, &n); for (unsigned i = 0; i < n; i++) printf("  %c%s (%s) %s | đầy đủ: %s\n", dt ? '-' : '+', sel_getName(d[i].name), bb ? "bắt buộc" : "tùy chọn", d[i].types, _protocol_getMethodTypeEncoding(p, d[i].name, bb, dt) ?: "-"); free(d); } }
int main(void) { @autoreleasepool {
	void *h = dlopen("/System/Library/PrivateFrameworks/LowPowerMode.framework/LowPowerMode", RTLD_NOW); printf("nạp LowPowerMode của macOS: %s\n", h ? "được" : dlerror()); Class c = objc_getClass("_PMLowPowerMode"); printf("lớp _PMLowPowerMode: %s\n", c ? class_getImageName(c) : "không có"); if (!c) return 0;
	for (int meta = 1; meta >= 0; meta--) { unsigned n = 0; Method *m = class_copyMethodList(meta ? object_getClass(c) : c, &n); for (unsigned i = 0; i < n; i++) printf("  %c%s  %s\n", meta ? '+' : '-', sel_getName(method_getName(m[i])), method_getTypeEncoding(m[i])); free(m); }
	unsigned n = 0; Protocol * __unsafe_unretained *p = class_copyProtocolList(c, &n); printf("theo %u giao thức\n", n); for (unsigned i = 0; i < n; i++) giaoThuc(p[i]); giaoThuc(objc_getProtocol("_PMLowPowerModeProtocol"));
	const char *hang[] = {"kPMLPMSourceControlCenter", "kPMLPMSourceLostMode", "kPMLPMSourceReenableBulletin", "kPMLPMSourceSettings", "kPMLPMSourceSiri", "kPMLPMSourceSpringBoardAlert", "kPMLPMSourceSystemDisable", "kPMLPMSourceWorkouts", "kPMLowPowerModeServiceName"};
	for (int i = 0; i < 9; i++) { void **q = dlsym(RTLD_DEFAULT, hang[i]); printf("  %s = %s\n", hang[i], q ? [(__bridge id)*q description].UTF8String : "(không có)"); }
	id s = ((id (*)(id, SEL))[c methodForSelector:@selector(sharedInstance)])(c, @selector(sharedInstance)); printf("sharedInstance %s\n", s ? "có" : "không"); SEL g = sel_registerName("getPowerMode"); if ([s respondsToSelector:g]) printf("getPowerMode = %lld\n", ((long long (*)(id, SEL))[s methodForSelector:g])(s, g));
	return 0; } }
