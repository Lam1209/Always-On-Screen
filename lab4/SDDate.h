// Viết ngày ngắn như iOS 26: "Sat Sep 20", "Th 7 20 thg 9". Dùng chung cho màn hình khóa và trang Cài đặt.
#import <Foundation/Foundation.h>

#define SD_DOMAIN CFSTR("com.law.shortdate")
#define SD_RELOAD "com.law.shortdate/reload"

typedef NS_ENUM(NSInteger, SDLanguage) { SDLanguageSystem, SDLanguageVietnamese, SDLanguageEnglish };

static inline NSLocale *SDLocale(SDLanguage language) {
	if (language == SDLanguageVietnamese) return [NSLocale localeWithLocaleIdentifier:@"vi_VN"];
	if (language == SDLanguageEnglish) return [NSLocale localeWithLocaleIdentifier:@"en_US"];
	return [NSLocale currentLocale];
}

// Thứ tự ngày, tháng theo đúng ngôn ngữ và vùng của máy; iOS 26 chỉ bỏ thêm dấu phẩy. Chỉ gọi từ luồng chính.
static inline NSString *SDShortDate(NSDate *date, NSTimeZone *zone, SDLanguage language) {
	static NSDateFormatter *formatter;
	if (!date) return nil;
	if (!formatter) formatter = [NSDateFormatter new];
	NSLocale *locale = SDLocale(language);
	if (![formatter.locale isEqual:locale] || !formatter.dateFormat.length) {
		formatter.locale = locale;
		[formatter setLocalizedDateFormatFromTemplate:@"EEEdMMM"];
	}
	formatter.timeZone = zone ?: [NSTimeZone localTimeZone];
	NSString *text = [formatter stringFromDate:date];
	return [[text componentsSeparatedByCharactersInSet:[NSCharacterSet characterSetWithCharactersInString:@",،、"]] componentsJoinedByString:@""];
}
