// Short Date: dòng ngày trên đồng hồ ở màn hình khóa viết ngắn như iOS 26. Chỉ đổi chuỗi chữ đúng lúc iOS dựng nó, không
// đụng tới phông, màu, vị trí hay lịch âm, nên không có gì chạy thêm ngoài lúc ngày được viết lại.
#import <UIKit/UIKit.h>
#import <dlfcn.h>
#import <notify.h>
#import <objc/runtime.h>
#import "SDDate.h"

// iOS 16
@interface CSProminentSubtitleDateView : UIView
@property (nonatomic, retain) NSDate *date;
@property (nonatomic, retain) NSDateFormatter *formatter;
- (void)_updateLabel;
@end

// iOS 15
@interface SBFLockScreenDateSubtitleDateView : UIView
@property (nonatomic, retain) NSDate *date;
- (void)_updateDateLabelForCompact;
@end

@interface SBFLockScreenDateView : UIView
@property (nonatomic, retain) NSDate *date;
@end

static BOOL gEnabled = YES;
static SDLanguage gLanguage = SDLanguageSystem;
static NSHashTable<UIView *> *gViews;  // các dòng ngày đang có, để đổi cài đặt là thấy ngay

static void SDLoad(void) {
	CFPreferencesAppSynchronize(SD_DOMAIN);
	id enabled = CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("enabled"), SD_DOMAIN));
	id language = CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("language"), SD_DOMAIN));
	gEnabled = [enabled respondsToSelector:@selector(boolValue)] ? [enabled boolValue] : YES;
	gLanguage = [language respondsToSelector:@selector(integerValue)] ? [language integerValue] : SDLanguageSystem;
}

static void SDRefresh(void) {
	Class classicClock = objc_getClass("SBFLockScreenDateView");
	for (UIView *view in gViews.allObjects) {
		UIView *clock = view.superview;
		if ([view respondsToSelector:@selector(_updateLabel)]) [(CSProminentSubtitleDateView *)view _updateLabel];
		if ([view respondsToSelector:@selector(_updateDateLabelForCompact)]) [(SBFLockScreenDateSubtitleDateView *)view _updateDateLabelForCompact];
		if (classicClock && [clock isKindOfClass:classicClock]) {  // iOS 15 chỉ tính lại bề ngang của dòng ngày khi được đưa một ngày khác
			NSDate *date = [(SBFLockScreenDateView *)clock date];
			if (date) {
				[(SBFLockScreenDateView *)clock setDate:[date dateByAddingTimeInterval:0.5]];
				[(SBFLockScreenDateView *)clock setDate:date];
			}
		}
		[view setNeedsLayout];
		[clock setNeedsLayout];
	}
}

%group Prominent
%hook CSProminentSubtitleDateView

- (NSString *)_dateString {
	NSString *original = %orig;
	[gViews addObject:self];
	if (!gEnabled || !original.length) return original;
	return SDShortDate(self.date, self.formatter.timeZone, gLanguage) ?: original;
}

%end
%end

%group Classic
%hook SBFLockScreenDateSubtitleDateView

- (void)setString:(NSString *)string {
	[gViews addObject:self];
	NSString *text = gEnabled && string.length ? SDShortDate(self.date, nil, gLanguage) : nil;
	%orig(text ?: string);
}

%end
%end

%ctor {
	gViews = [NSHashTable weakObjectsHashTable];
	SDLoad();
	dlopen("/System/Library/PrivateFrameworks/CoverSheetKit.framework/CoverSheetKit", RTLD_LAZY);  // phòng khi tweak được nạp trước
	Class prominent = objc_getClass("CSProminentSubtitleDateView");
	if ([prominent instancesRespondToSelector:@selector(_dateString)]) %init(Prominent);
	if (objc_getClass("SBFLockScreenDateSubtitleDateView")) %init(Classic);
	static int token;
	notify_register_dispatch(SD_RELOAD, &token, dispatch_get_main_queue(), ^(int t) {
		SDLoad();
		SDRefresh();
	});
}
