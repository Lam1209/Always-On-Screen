


#import <UIKit/UIKit.h>
#import <dlfcn.h>
#import <notify.h>
#import "SDDate.h"


@interface CSProminentSubtitleDateView : UIView
@property (nonatomic, retain) NSDate *date;
@property (nonatomic, retain) NSDateFormatter *formatter;
- (void)_updateLabel;
@end


@interface SBFLockScreenDateSubtitleDateView : UIView
@property (nonatomic, retain) NSDate *date;
- (void)_updateDateLabelForCompact;
@end

@interface SBFLockScreenDateView : UIView
@property (nonatomic, retain) NSDate *date;
@end

static BOOL gEnabled = YES;
static SDLanguage gLanguage = SDLanguageSystem;
static NSHashTable<UIView *> *gViews;  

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
		if (classicClock && [clock isKindOfClass:classicClock]) {  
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


#include <objc/message.h>
#if defined(__clang__)
#if __has_feature(objc_arc)
#define _LOGOS_SELF_TYPE_NORMAL __unsafe_unretained
#define _LOGOS_SELF_TYPE_INIT __attribute__((ns_consumed))
#define _LOGOS_SELF_CONST const
#define _LOGOS_RETURN_RETAINED __attribute__((ns_returns_retained))
#else
#define _LOGOS_SELF_TYPE_NORMAL
#define _LOGOS_SELF_TYPE_INIT
#define _LOGOS_SELF_CONST
#define _LOGOS_RETURN_RETAINED
#endif
#else
#define _LOGOS_SELF_TYPE_NORMAL
#define _LOGOS_SELF_TYPE_INIT
#define _LOGOS_SELF_CONST
#define _LOGOS_RETURN_RETAINED
#endif

__attribute__((unused)) static void _logos_register_hook(Class _class, SEL _cmd, IMP _new, IMP *_old) {
unsigned int _count, _i;
Class _searchedClass = _class;
Method *_methods;
while (_searchedClass) {
_methods = class_copyMethodList(_searchedClass, &_count);
for (_i = 0; _i < _count; _i++) {
if (method_getName(_methods[_i]) == _cmd) {
if (_class == _searchedClass) {
*_old = method_setImplementation(_methods[_i], _new);
} else {
*_old = method_getImplementation(_methods[_i]);
class_addMethod(_class, _cmd, _new, method_getTypeEncoding(_methods[_i]));
}
free(_methods);
return;
}
}
free(_methods);
_searchedClass = class_getSuperclass(_searchedClass);
}
}
@class CSProminentSubtitleDateView; @class SBFLockScreenDateSubtitleDateView; 



static Class _logos_superclass$Prominent$CSProminentSubtitleDateView; static NSString * (*_logos_orig$Prominent$CSProminentSubtitleDateView$_dateString)(_LOGOS_SELF_TYPE_NORMAL CSProminentSubtitleDateView* _LOGOS_SELF_CONST, SEL);


static NSString * _logos_method$Prominent$CSProminentSubtitleDateView$_dateString(_LOGOS_SELF_TYPE_NORMAL CSProminentSubtitleDateView* _LOGOS_SELF_CONST __unused self, SEL __unused _cmd) {
	NSString *original = _logos_orig$Prominent$CSProminentSubtitleDateView$_dateString(self, _cmd);
	[gViews addObject:self];
	if (!gEnabled || !original.length) return original;
	return SDShortDate(self.date, self.formatter.timeZone, gLanguage) ?: original;
}




static Class _logos_superclass$Classic$SBFLockScreenDateSubtitleDateView; static void (*_logos_orig$Classic$SBFLockScreenDateSubtitleDateView$setString$)(_LOGOS_SELF_TYPE_NORMAL SBFLockScreenDateSubtitleDateView* _LOGOS_SELF_CONST, SEL, NSString *);


static void _logos_method$Classic$SBFLockScreenDateSubtitleDateView$setString$(_LOGOS_SELF_TYPE_NORMAL SBFLockScreenDateSubtitleDateView* _LOGOS_SELF_CONST __unused self, SEL __unused _cmd, NSString * string) {
	[gViews addObject:self];
	NSString *text = gEnabled && string.length ? SDShortDate(self.date, nil, gLanguage) : nil;
	_logos_orig$Classic$SBFLockScreenDateSubtitleDateView$setString$(self, _cmd, text ?: string);
}




static __attribute__((constructor)) void _logosLocalCtor_d89c9af8(int __attribute__((__unused__)) argc, char __attribute__((__unused__)) **argv, char __attribute__((__unused__)) **envp) { if (![[NSProcessInfo processInfo].processName isEqualToString:@"SpringBoard"]) return;
	gViews = [NSHashTable weakObjectsHashTable];
	SDLoad();
	dlopen("/System/Library/PrivateFrameworks/CoverSheetKit.framework/CoverSheetKit", RTLD_LAZY);  
	Class prominent = objc_getClass("CSProminentSubtitleDateView");
	if ([prominent instancesRespondToSelector:@selector(_dateString)]) {Class _logos_class$Prominent$CSProminentSubtitleDateView = objc_getClass("CSProminentSubtitleDateView"); _logos_superclass$Prominent$CSProminentSubtitleDateView = class_getSuperclass(_logos_class$Prominent$CSProminentSubtitleDateView); { _logos_register_hook(_logos_class$Prominent$CSProminentSubtitleDateView, @selector(_dateString), (IMP)&_logos_method$Prominent$CSProminentSubtitleDateView$_dateString, (IMP *)&_logos_orig$Prominent$CSProminentSubtitleDateView$_dateString);}}
	if (objc_getClass("SBFLockScreenDateSubtitleDateView")) {Class _logos_class$Classic$SBFLockScreenDateSubtitleDateView = objc_getClass("SBFLockScreenDateSubtitleDateView"); _logos_superclass$Classic$SBFLockScreenDateSubtitleDateView = class_getSuperclass(_logos_class$Classic$SBFLockScreenDateSubtitleDateView); { _logos_register_hook(_logos_class$Classic$SBFLockScreenDateSubtitleDateView, @selector(setString:), (IMP)&_logos_method$Classic$SBFLockScreenDateSubtitleDateView$setString$, (IMP *)&_logos_orig$Classic$SBFLockScreenDateSubtitleDateView$setString$);}}
	static int token;
	notify_register_dispatch(SD_RELOAD, &token, dispatch_get_main_queue(), ^(int t) {
		SDLoad();
		SDRefresh();
	});
}
