// Nút bắt đầu/dừng quay trong Trung tâm điều khiển. Cần CCSupport để iOS nạp nút của bên thứ ba.
#import <ControlCenterUIKit/CCUIToggleModule.h>
#import <UIKit/UIKit.h>
#import <notify.h>
#import "../LRShared.h"

@interface LRToggle : CCUIToggleModule
@end

@implementation LRToggle {
	int _token;
}

- (instancetype)init {
	if (!(self = [super init])) return nil;
	__weak LRToggle *weakSelf = self;
	notify_register_dispatch(LR_STATE, &_token, dispatch_get_main_queue(), ^(int token) { [weakSelf refreshState]; });
	return self;
}

- (void)dealloc {
	notify_cancel(_token);
}

- (BOOL)isSelected {
	uint64_t phase = LRPhaseIdle;
	notify_get_state(_token, &phase);
	return phase == LRPhaseCountdown || phase == LRPhaseRecording;
}

- (void)setSelected:(BOOL)selected {
	if (selected != self.isSelected) notify_post(LR_TOGGLE);
	[self refreshState];
}

- (UIColor *)selectedColor {
	return [UIColor systemRedColor];
}

// Chấm quay nằm trong một chiếc iPhone đang khóa. Vẽ bằng mã nên nét ở mọi cỡ màn hình.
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
			[[UIBezierPath bezierPathWithArcCenter:CGPointMake(10.0, 18.5) radius:4.5 startAngle:0.0 endAngle:2.0 * M_PI clockwise:YES] fill];
			[[UIBezierPath bezierPathWithRoundedRect:CGRectMake(6.0, 7.0, 8.0, 1.75) cornerRadius:0.875] fill];
		}] imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
	});
	return glyph;
}

@end
