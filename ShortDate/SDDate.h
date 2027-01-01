// Viết ngày ngắn như iOS 26: "Sat Sep 20", "Th 7, 20 thg 9". Dùng chung cho màn hình khóa và trang Cài đặt.
#import <Foundation/Foundation.h>

#define SD_DOMAIN CFSTR("com.law.shortdate")
#define SD_RELOAD "com.law.shortdate/reload"

typedef NS_ENUM(NSInteger, SDLanguage) { SDLanguageSystem, SDLanguageVietnamese, SDLanguageEnglish };

static inline NSLocale *SDLocale(SDLanguage language) {
	if (language == SDLanguageVietnamese) return [NSLocale localeWithLocaleIdentifier:@"vi_VN"];
	if (language == SDLanguageEnglish) return [NSLocale localeWithLocaleIdentifier:@"en_US"];
	return [NSLocale currentLocale];
}

// Những dấu iOS 26 bỏ khỏi dòng ngày. Chép theo bảng DATE_FORMAT_CHARACTERS_TO_OMIT của CoverSheetKit trong iOS 26.2: phần lớn
// ngôn ngữ bỏ dấu phẩy ("Sat Sep 20"), còn tiếng Việt thì giữ ("Th 7, 20 thg 9").
static inline NSString *SDOmittedCharacters(NSLocale *locale) {
	NSString *language = locale.languageCode, *all = locale.localeIdentifier;
	if ([language isEqualToString:@"vi"] || [language isEqualToString:@"it"]) return @"";
	if ([language isEqualToString:@"zh"]) {
		BOOL traditional = [all containsString:@"Hant"] || [all containsString:@"HK"] || [all containsString:@"TW"] || [all containsString:@"MO"];
		return traditional ? @"" : @" ";
	}
	if ([language isEqualToString:@"ja"]) return @"、";
	if ([language isEqualToString:@"ar"] || [language isEqualToString:@"ur"]) return @"،";
	return @"\u200f,";
}

// Thứ tự ngày, tháng theo ngôn ngữ và vùng, do iOS quyết định. Chỉ gọi từ luồng chính.
static inline NSString *SDShortDate(NSDate *date, NSTimeZone *zone, SDLanguage language) {
	static NSDateFormatter *formatter;
	if (!date) return nil;
	NSLocale *locale = SDLocale(language);
	if (!formatter || ![formatter.locale isEqual:locale]) {
		formatter = [NSDateFormatter new];
		formatter.locale = locale;
		formatter.formattingContext = NSFormattingContextBeginningOfSentence;  // tiếng Pháp: "Ven. 1 janv."
		[formatter setLocalizedDateFormatFromTemplate:@"EEE MMM d"];
		NSCharacterSet *omitted = [NSCharacterSet characterSetWithCharactersInString:SDOmittedCharacters(locale)];
		formatter.dateFormat = [[formatter.dateFormat componentsSeparatedByCharactersInSet:omitted] componentsJoinedByString:@""];
	}
	formatter.timeZone = zone ?: [NSTimeZone localTimeZone];
	return [formatter stringFromDate:date];
}
