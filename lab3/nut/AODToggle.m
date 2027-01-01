// Nút bật/tắt Always On Screen trong Trung tâm điều khiển. Nút chạy trong SpringBoard và dùng chung công tắc "Bật AOD" với
// trang Cài đặt: bấm nút thì ghi cài đặt rồi báo cho tweak, đổi trong Cài đặt thì nút đổi theo.
#import <ControlCenterUIKit/CCUIToggleModule.h>
#import <UIKit/UIKit.h>
#import <notify.h>

static CFStringRef const kDomain = CFSTR("com.aodx.tweak");
static const char *const kReload = "com.aodx.tweak/reload";

@interface AODToggle : CCUIToggleModule
@end

@implementation AODToggle {
	int _token;
}

- (instancetype)init {
	if (!(self = [super init])) return nil;
	__weak AODToggle *weakSelf = self;
	notify_register_dispatch(kReload, &_token, dispatch_get_main_queue(), ^(int token) {
		[weakSelf refreshState];
	});
	return self;
}

- (void)dealloc {
	notify_cancel(_token);
}

- (BOOL)isSelected {
	CFPreferencesAppSynchronize(kDomain);
	id value = CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("enabled"), kDomain));
	return [value respondsToSelector:@selector(boolValue)] ? [value boolValue] : YES;
}

- (void)setSelected:(BOOL)selected {
	CFPreferencesSetAppValue(CFSTR("enabled"), selected ? kCFBooleanTrue : kCFBooleanFalse, kDomain);
	CFPreferencesAppSynchronize(kDomain);
	notify_post(kReload);
	[self refreshState];
}

- (UIColor *)selectedColor {
	return [UIColor systemIndigoColor];
}

// Một chiếc iPhone với đồng hồ trên màn hình. Vẽ bằng mã nên nét ở mọi cỡ màn hình.
- (UIImage *)iconGlyph {
	static UIImage *glyph;
	static dispatch_once_t once;
	dispatch_once(&once, ^{
		UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(20.0, 32.0)];
		glyph = [[renderer imageWithActions:^(UIGraphicsImageRendererContext *context) {
			[[UIColor whiteColor] set];
			UIBezierPath *phone = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(1.0, 1.0, 18.0, 30.0) cornerRadius:4.5];
			phone.lineWidth = 2.0;
			[phone stroke];
			UIBezierPath *clock = [UIBezierPath bezierPathWithArcCenter:CGPointMake(10.0, 12.5) radius:4.75 startAngle:0.0 endAngle:2.0 * M_PI clockwise:YES];
			clock.lineWidth = 1.5;
			[clock stroke];
			UIBezierPath *hands = [UIBezierPath bezierPath];
			[hands moveToPoint:CGPointMake(10.0, 9.8)];
			[hands addLineToPoint:CGPointMake(10.0, 12.5)];
			[hands addLineToPoint:CGPointMake(12.0, 13.6)];
			hands.lineWidth = 1.25;
			hands.lineCapStyle = kCGLineCapRound;
			hands.lineJoinStyle = kCGLineJoinRound;
			[hands stroke];
			[[UIBezierPath bezierPathWithRoundedRect:CGRectMake(7.0, 26.0, 6.0, 1.5) cornerRadius:0.75] fill];
		}] imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
	});
	return glyph;
}

@end
