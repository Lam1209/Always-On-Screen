#import <Preferences/PSListController.h>
#import <Preferences/PSSpecifier.h>
#import <UIKit/UIKit.h>
#import <notify.h>
#import "LRShared.h"

@interface LRRootListController : PSListController
@end

@implementation LRRootListController {
	int _token;
}

- (NSMutableArray *)specifiers {
	if (!_specifiers) {
		NSMutableArray *all = [self loadSpecifiersFromPlistName:@"Root" target:self];
		CFPreferencesAppSynchronize(LR_DOMAIN);
		for (PSSpecifier *specifier in all) {
			if ([specifier.identifier isEqualToString:@"toggle"]) specifier.name = self.toggleTitle;
			if ([specifier.identifier isEqualToString:@"lastGroup"]) [specifier setProperty:LRPreference(@"last") ?: @"Chưa quay lần nào." forKey:@"footerText"];
		}
		_specifiers = all;
	}
	return _specifiers;
}

- (void)viewDidLoad {
	[super viewDidLoad];
	__weak LRRootListController *weakSelf = self;
	notify_register_dispatch(LR_STATE, &_token, dispatch_get_main_queue(), ^(int token) { [weakSelf reloadSpecifiers]; });
}

- (void)dealloc {
	if (_token) notify_cancel(_token);
}

- (NSString *)toggleTitle {
	static int token = -1;
	uint64_t phase = LRPhaseIdle;
	if (token == -1) notify_register_check(LR_STATE, &token);
	notify_get_state(token, &phase);
	return phase == LRPhaseIdle ? @"Bắt đầu quay" : phase == LRPhaseSaving ? @"Đang lưu video" : @"Dừng quay";
}

- (void)toggleRecording {
	notify_post(LR_TOGGLE);
}

- (void)rescue {
	notify_post(LR_RESCUE);
}

- (NSString *)waiting:(PSSpecifier *)specifier {
	return [NSString stringWithFormat:@"%ld", (long)[LRPreference(@"waiting") integerValue]];
}

@end
