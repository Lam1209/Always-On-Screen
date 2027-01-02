// Mở thẳng trang Cài đặt của tweak trong app Cài đặt của giả lập, như khi bấm vào hàng của nó.
#import <UIKit/UIKit.h>
#import <objc/message.h>
static UINavigationController *timNav(UIViewController *c) { if ([c isKindOfClass:[UINavigationController class]]) return (id)c; for (UIViewController *x in c.childViewControllers) { UINavigationController *r = timNav(x); if (r) return r; } return c.presentedViewController ? timNav(c.presentedViewController) : nil; }
static void ghi(NSString *s) { FILE *f = fopen([@(getenv("TRANG_DIR")) stringByAppendingPathComponent:@"trang.txt"].UTF8String, "a"); fprintf(f, "%s\n", s.UTF8String); fclose(f); }
static void chuTrong(UIView *v) { if ([v isKindOfClass:[UILabel class]] && [(UILabel *)v text].length && !v.hidden) ghi([@"  " stringByAppendingString:[(UILabel *)v text]]); for (UIView *s in v.subviews) chuTrong(s); }
__attribute__((constructor)) static void mo(void) { if (![[NSProcessInfo processInfo].processName isEqualToString:@"Preferences"]) return; ghi(@"Preferences đã nạp");
	dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 6 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ @try { UIWindow *w = nil; for (UIScene *s in [UIApplication sharedApplication].connectedScenes) if ([s isKindOfClass:[UIWindowScene class]]) for (UIWindow *x in ((UIWindowScene *)s).windows) if (x.rootViewController) w = w ?: x;
		UINavigationController *nav = timNav(w.rootViewController); Class c = NSClassFromString(@(getenv("TRANG_LOP"))); id p = [c new]; ghi([NSString stringWithFormat:@"nav %@ trang %@ bundle %@", nav, p, [NSBundle bundleForClass:c].bundlePath]);
		id sp = ((id (*)(id, SEL, id, id, SEL, SEL, Class, long, Class))objc_msgSend)(NSClassFromString(@"PSSpecifier"), sel_registerName("preferenceSpecifierNamed:target:set:get:detail:cell:edit:"), @"Thử", nil, nil, nil, c, 1, nil);
		if ([p respondsToSelector:sel_registerName("setSpecifier:")]) ((void (*)(id, SEL, id))objc_msgSend)(p, sel_registerName("setSpecifier:"), sp); if ([p respondsToSelector:sel_registerName("setRootController:")]) ((void (*)(id, SEL, id))objc_msgSend)(p, sel_registerName("setRootController:"), [nav.topViewController respondsToSelector:sel_registerName("rootController")] ? ((id (*)(id, SEL))objc_msgSend)(nav.topViewController, sel_registerName("rootController")) : nil); if ([p respondsToSelector:sel_registerName("setParentController:")]) ((void (*)(id, SEL, id))objc_msgSend)(p, sel_registerName("setParentController:"), nav.topViewController);
		[nav pushViewController:p animated:NO];
		dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 3 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ ghi(@"chữ trên trang:"); chuTrong([(UIViewController *)p view]); ghi(@"xong"); });
	} @catch (id e) { ghi([NSString stringWithFormat:@"LỖI %@", e]); } }); }
