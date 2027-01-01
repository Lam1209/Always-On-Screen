#import <Preferences/PSListController.h>
#import <Preferences/PSSpecifier.h>
#import <UIKit/UIKit.h>
#import "SDDate.h"

@interface SDRootListController : PSListController
@end

@implementation SDRootListController

- (NSMutableArray *)specifiers {
	if (!_specifiers) _specifiers = [self loadSpecifiersFromPlistName:@"Root" target:self];
	return _specifiers;
}

- (void)setPreferenceValue:(id)value specifier:(PSSpecifier *)specifier {
	[super setPreferenceValue:value specifier:specifier];
	[self reloadSpecifierID:@"sample"];
}

// Hàng "Hôm nay": đúng chữ sẽ hiện trên màn hình khóa.
- (NSString *)sample:(PSSpecifier *)specifier {
	CFPreferencesAppSynchronize(SD_DOMAIN);
	id enabled = CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("enabled"), SD_DOMAIN));
	id language = CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("language"), SD_DOMAIN));
	if (enabled && ![enabled boolValue]) return @"Đang tắt";
	return SDShortDate([NSDate date], nil, [language integerValue]);
}

@end
