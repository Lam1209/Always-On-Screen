



#import <AVFoundation/AVFoundation.h>
#import <Photos/Photos.h>
#import <UIKit/UIKit.h>
#import <notify.h>
#import <objc/runtime.h>
#import "LRCapture.h"
#import "LRShared.h"

extern int IOPMAssertionCreateWithName(CFStringRef type, uint32_t level, CFStringRef name, uint32_t *assertionID);
extern int IOPMAssertionRelease(uint32_t assertionID);

@interface CALayer (LRPrivate)
@property unsigned int disableUpdateMask;
@end

static const int kCountdown = 3;                       
static const CGFloat kPillLevel = 100010.0;            
static const unsigned int kNotInCaptures = 0x12;       
static const unsigned long long kLowSpace = 400000000; 
static BOOL gPasscodeVisible = NO;

#pragma mark - Chấm đỏ


@interface LRPillWindow : UIWindow
@end

@implementation LRPillWindow
+ (BOOL)_isSecure { return YES; }
- (BOOL)_shouldCreateContextAsSecure { return YES; }
- (BOOL)_canBecomeKeyWindow { return NO; }
- (BOOL)_canAffectStatusBarAppearance { return NO; }
@end

@interface LRPillController : UIViewController
@end

@implementation LRPillController
- (BOOL)_canShowWhileLocked { return YES; }
- (BOOL)shouldAutorotate { return NO; }
- (UIInterfaceOrientationMask)supportedInterfaceOrientations { return UIInterfaceOrientationMaskPortrait; }
@end

@interface LRPill : NSObject
@property (nonatomic, copy) void (^tapped)(void);
- (void)show:(NSString *)text color:(UIColor *)color;
- (void)hide;
@end

@implementation LRPill {
	LRPillWindow *_window;
	UILabel *_label;
}

- (void)build {
	UIScreen *screen = [UIScreen mainScreen];
	UIWindowScene *scene = nil;
	Class systemScene = objc_getClass("SBWindowScene");
	for (UIScene *candidate in [UIApplication sharedApplication].connectedScenes) {
		if (![candidate isKindOfClass:[UIWindowScene class]] || ((UIWindowScene *)candidate).screen != screen) continue;
		scene = (UIWindowScene *)candidate;
		if (systemScene && [candidate isKindOfClass:systemScene]) break;
	}
	_window = scene ? [[LRPillWindow alloc] initWithWindowScene:scene] : [[LRPillWindow alloc] initWithFrame:CGRectZero];
	_window.windowLevel = kPillLevel;
	_window.backgroundColor = [UIColor clearColor];
	_window.layer.disableUpdateMask = kNotInCaptures;
	LRPillController *controller = [LRPillController new];
	_label = [UILabel new];
	_label.textAlignment = NSTextAlignmentCenter;
	_label.textColor = [UIColor whiteColor];
	_label.font = [UIFont monospacedDigitSystemFontOfSize:13.0 weight:UIFontWeightSemibold];
	_label.clipsToBounds = YES;
	_label.userInteractionEnabled = YES;
	_label.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
	_label.isAccessibilityElement = YES;
	_label.accessibilityTraits = UIAccessibilityTraitButton;
	[_label addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(tap)]];
	controller.view = _label;
	_window.rootViewController = controller;
}

- (void)tap {
	if (self.tapped) self.tapped();
}

- (void)show:(NSString *)text color:(UIColor *)color {
	if (!_window) [self build];
	_label.text = text;
	_label.backgroundColor = color;
	
	BOOL notch = [UIScreen mainScreen].bounds.size.height / [UIScreen mainScreen].bounds.size.width > 2.0;
	CGFloat height = notch ? 22.0 : 18.0, width = MAX(ceil([_label sizeThatFits:CGSizeMake(300.0, height)].width) + 18.0, notch ? 58.0 : 50.0);
	_window.frame = CGRectMake(notch ? 14.0 : 6.0, notch ? 12.0 : 1.0, width, height);
	_label.frame = _window.bounds;
	_label.layer.cornerRadius = height / 2.0;
	_window.hidden = NO;
}

- (void)hide {
	_window.hidden = YES;
	_window = nil;
	_label = nil;
}

@end

#pragma mark - Lưu vào Ảnh

static NSString *LRFolder(void) {
	return [NSHomeDirectory() stringByAppendingPathComponent:@"Media/LockRecorder"];
}

static NSArray<NSURL *> *LRWaitingVideos(void) {
	NSArray *files = [[NSFileManager defaultManager] contentsOfDirectoryAtURL:[NSURL fileURLWithPath:LRFolder()] includingPropertiesForKeys:nil options:0 error:nil];
	return [[files filteredArrayUsingPredicate:[NSPredicate predicateWithFormat:@"pathExtension == 'mov'"]] sortedArrayUsingComparator:^(NSURL *a, NSURL *b) { return [a.path compare:b.path]; }];
}


static BOOL LRMayAddToPhotos(NSInteger *status) {
	*status = [PHPhotoLibrary authorizationStatusForAccessLevel:PHAccessLevelAddOnly];
	if (*status == PHAuthorizationStatusAuthorized) return YES;
	*status = [PHPhotoLibrary authorizationStatusForAccessLevel:PHAccessLevelReadWrite];
	return *status == PHAuthorizationStatusAuthorized;
}

static void LRSaveToPhotos(NSURL *url, void (^done)(NSString *problem)) {
	NSInteger status;
	if (!LRMayAddToPhotos(&status)) {
		done([NSString stringWithFormat:@"không có quyền ghi vào Ảnh (mã %ld)", (long)status]);
		return;
	}
	[[PHPhotoLibrary sharedPhotoLibrary] performChanges:^{
		[[PHAssetCreationRequest creationRequestForAsset] addResourceWithType:PHAssetResourceTypeVideo fileURL:url options:nil];
	} completionHandler:^(BOOL success, NSError *error) {
		if (success) [[NSFileManager defaultManager] removeItemAtURL:url error:nil];
		dispatch_async(dispatch_get_main_queue(), ^{ done(success ? nil : error.localizedDescription ?: @"Ảnh không nhận video"); });
	}];
}

#pragma mark - Điều khiển

@interface LRController : NSObject
@end

@implementation LRController {
	LRPhase _phase;
	LRPill *_pill;
	LRCapture *_capture;
	NSURL *_url;
	NSTimer *_timer;
	NSDate *_began;
	int _remaining, _stateToken, _toggleToken, _rescueToken;
	uint32_t _power;
	BOOL _holdingPower;
}

- (instancetype)init {
	if (!(self = [super init])) return nil;
	_pill = [LRPill new];
	__weak LRController *weakSelf = self;
	_pill.tapped = ^{ [weakSelf toggle]; };
	notify_register_check(LR_STATE, &_stateToken);
	notify_set_state(_stateToken, LRPhaseIdle);
	notify_register_dispatch(LR_TOGGLE, &_toggleToken, dispatch_get_main_queue(), ^(int token) { [weakSelf toggle]; });
	notify_register_dispatch(LR_RESCUE, &_rescueToken, dispatch_get_main_queue(), ^(int token) { [weakSelf rescue]; });
	return self;
}

- (void)enter:(LRPhase)phase {
	_phase = phase;
	notify_set_state(_stateToken, phase);
	notify_post(LR_STATE);
}

- (void)remember:(NSString *)text {
	CFPreferencesSetAppValue(CFSTR("last"), (__bridge CFStringRef)text, LR_DOMAIN);
	CFPreferencesSetAppValue(CFSTR("waiting"), (__bridge CFNumberRef)@(LRWaitingVideos().count), LR_DOMAIN);
	CFPreferencesAppSynchronize(LR_DOMAIN);
}

- (void)toggle {
	if (_phase == LRPhaseIdle) [self countDown];
	else if (_phase == LRPhaseCountdown) [self cancel];
	else if (_phase == LRPhaseRecording) [self finish];
}

- (void)countDown {
	_remaining = kCountdown;
	[self enter:LRPhaseCountdown];
	[_pill show:@(_remaining).stringValue color:[UIColor systemRedColor]];
	_timer = [NSTimer scheduledTimerWithTimeInterval:1.0 target:self selector:@selector(countDownTick) userInfo:nil repeats:YES];
}

- (void)countDownTick {
	if (--_remaining > 0) [_pill show:@(_remaining).stringValue color:[UIColor systemRedColor]];
	else [self begin];
}

- (void)stopTimer {
	[_timer invalidate];
	_timer = nil;
}

- (void)cancel {
	[self stopTimer];
	[_pill hide];
	[self enter:LRPhaseIdle];
}

- (void)begin {
	[self stopTimer];
	NSDateFormatter *name = [NSDateFormatter new];
	name.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
	name.dateFormat = @"yyyy-MM-dd HH.mm.ss";
	[[NSFileManager defaultManager] createDirectoryAtPath:LRFolder() withIntermediateDirectories:YES attributes:@{NSFileProtectionKey: NSFileProtectionNone} error:nil];
	_url = [NSURL fileURLWithPath:[LRFolder() stringByAppendingPathComponent:[[name stringFromDate:[NSDate date]] stringByAppendingPathExtension:@"mov"]]];
	CFPreferencesAppSynchronize(LR_DOMAIN);
	NSInteger rate = [LRPreference(@"rate") integerValue] == 60 ? 60 : 30;
	_capture = [[LRCapture alloc] initWithURL:_url rate:rate];
	_capture.frozen = gPasscodeVisible;
	__weak LRController *weakSelf = self;
	_capture.interrupted = ^{ [weakSelf finish]; };
	_holdingPower = IOPMAssertionCreateWithName(CFSTR("PreventUserIdleSystemSleep"), 255, CFSTR("com.law.lockrecorder"), &_power) == 0;
	_began = [NSDate date];
	[self enter:LRPhaseRecording];
	[_capture start];
	[self tick];
	_timer = [NSTimer scheduledTimerWithTimeInterval:1.0 target:self selector:@selector(tick) userInfo:nil repeats:YES];
}

- (void)tick {
	int seconds = (int)round(-_began.timeIntervalSinceNow);
	[_pill show:[NSString stringWithFormat:@"● %d:%02d", seconds / 60, seconds % 60] color:[UIColor systemRedColor]];
	if (seconds % 5) return;
	NSNumber *space = [[NSFileManager defaultManager] attributesOfFileSystemForPath:LRFolder() error:nil][NSFileSystemFreeSize];
	if (space && space.unsignedLongLongValue < kLowSpace) [self finish];
}

- (void)passcodeChanged {
	_capture.frozen = gPasscodeVisible;
}

- (void)finish {
	if (_phase != LRPhaseRecording) return;
	[self stopTimer];
	[self enter:LRPhaseSaving];
	[_pill show:@"Đang lưu" color:[UIColor systemGrayColor]];
	NSURL *url = _url;
	[_capture stop:^(NSString *report, NSError *error) {
		NSString *broken = error ? [NSString stringWithFormat:@" Dừng giữa chừng: %@ (%@ %ld).", error.localizedDescription, error.domain, (long)error.code] : @"";
		if (![[NSFileManager defaultManager] fileExistsAtPath:url.path]) {
			[self close:[NSString stringWithFormat:@"%@.%@", report, broken] saved:NO];
			return;
		}
		LRSaveToPhotos(url, ^(NSString *problem) {
			NSString *where = problem ? [NSString stringWithFormat:@"Chưa vào được Ảnh: %@. Video nằm ở %@.", problem, LRFolder()] : @"Đã lưu vào Ảnh.";
			[self close:[NSString stringWithFormat:@"%@.%@ %@", report, broken, where] saved:!problem];
		});
	}];
	_capture = nil;
}

- (void)close:(NSString *)summary saved:(BOOL)saved {
	if (_holdingPower) IOPMAssertionRelease(_power);
	_holdingPower = NO;
	[self remember:summary];
	[self enter:LRPhaseIdle];
	[_pill show:saved ? @"Đã lưu vào Ảnh" : @"Chưa lưu được" color:saved ? [UIColor systemGreenColor] : [UIColor systemOrangeColor]];
	dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 3 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
		if (self->_phase == LRPhaseIdle) [self->_pill hide];
	});
}


- (void)rescue {
	if (_phase != LRPhaseIdle) return;
	NSURL *url = LRWaitingVideos().firstObject;
	if (!url) {
		if ([LRPreference(@"waiting") integerValue]) [self remember:LRPreference(@"last") ?: @""];
		return;
	}
	[self enter:LRPhaseSaving];
	LRSaveToPhotos(url, ^(NSString *problem) {
		[self enter:LRPhaseIdle];
		[self remember:problem ? [NSString stringWithFormat:@"Chưa vào được Ảnh: %@. Video nằm ở %@.", problem, LRFolder()] : [NSString stringWithFormat:@"Đã lưu video %@ vào Ảnh.", url.lastPathComponent.stringByDeletingPathExtension]];
		if (!problem) [self rescue];
	});
}

@end

static LRController *gController;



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
@class SpringBoard; @class CSPasscodeViewController; 
static Class _logos_superclass$_ungrouped$CSPasscodeViewController; static void (*_logos_orig$_ungrouped$CSPasscodeViewController$viewWillAppear$)(_LOGOS_SELF_TYPE_NORMAL CSPasscodeViewController* _LOGOS_SELF_CONST, SEL, BOOL);static void (*_logos_orig$_ungrouped$CSPasscodeViewController$viewDidDisappear$)(_LOGOS_SELF_TYPE_NORMAL CSPasscodeViewController* _LOGOS_SELF_CONST, SEL, BOOL);static Class _logos_superclass$_ungrouped$SpringBoard; static void (*_logos_orig$_ungrouped$SpringBoard$applicationDidFinishLaunching$)(_LOGOS_SELF_TYPE_NORMAL SpringBoard* _LOGOS_SELF_CONST, SEL, id);




static void _logos_method$_ungrouped$CSPasscodeViewController$viewWillAppear$(_LOGOS_SELF_TYPE_NORMAL CSPasscodeViewController* _LOGOS_SELF_CONST __unused self, SEL __unused _cmd, BOOL animated) {
	gPasscodeVisible = YES;
	[gController passcodeChanged];
	_logos_orig$_ungrouped$CSPasscodeViewController$viewWillAppear$(self, _cmd, animated);
}

static void _logos_method$_ungrouped$CSPasscodeViewController$viewDidDisappear$(_LOGOS_SELF_TYPE_NORMAL CSPasscodeViewController* _LOGOS_SELF_CONST __unused self, SEL __unused _cmd, BOOL animated) {
	_logos_orig$_ungrouped$CSPasscodeViewController$viewDidDisappear$(self, _cmd, animated);
	gPasscodeVisible = NO;
	[gController passcodeChanged];
}





static void _logos_method$_ungrouped$SpringBoard$applicationDidFinishLaunching$(_LOGOS_SELF_TYPE_NORMAL SpringBoard* _LOGOS_SELF_CONST __unused self, SEL __unused _cmd, id application) {
	_logos_orig$_ungrouped$SpringBoard$applicationDidFinishLaunching$(self, _cmd, application);
	gController = [LRController new];
	dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 30 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ [gController rescue]; });
}


static __attribute__((constructor)) void _logosLocalInit() { if (![[NSProcessInfo processInfo].processName isEqualToString:@"SpringBoard"]) return;
{Class _logos_class$_ungrouped$CSPasscodeViewController = objc_getClass("CSPasscodeViewController"); _logos_superclass$_ungrouped$CSPasscodeViewController = class_getSuperclass(_logos_class$_ungrouped$CSPasscodeViewController); { _logos_register_hook(_logos_class$_ungrouped$CSPasscodeViewController, @selector(viewWillAppear:), (IMP)&_logos_method$_ungrouped$CSPasscodeViewController$viewWillAppear$, (IMP *)&_logos_orig$_ungrouped$CSPasscodeViewController$viewWillAppear$);}{ _logos_register_hook(_logos_class$_ungrouped$CSPasscodeViewController, @selector(viewDidDisappear:), (IMP)&_logos_method$_ungrouped$CSPasscodeViewController$viewDidDisappear$, (IMP *)&_logos_orig$_ungrouped$CSPasscodeViewController$viewDidDisappear$);}Class _logos_class$_ungrouped$SpringBoard = objc_getClass("SpringBoard"); _logos_superclass$_ungrouped$SpringBoard = class_getSuperclass(_logos_class$_ungrouped$SpringBoard); { _logos_register_hook(_logos_class$_ungrouped$SpringBoard, @selector(applicationDidFinishLaunching:), (IMP)&_logos_method$_ungrouped$SpringBoard$applicationDidFinishLaunching$, (IMP *)&_logos_orig$_ungrouped$SpringBoard$applicationDidFinishLaunching$);}} }


void lrGiaMatMa(BOOL co) { gPasscodeVisible = co; [gController passcodeChanged]; }
