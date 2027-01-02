#import <UIKit/UIKit.h>

// Bảng màu xanh biển của trang Cài đặt.
UIColor *AODSeaPage(void);    // nền trang
UIColor *AODSeaHigh(void);    // mặt nước ở đầu trang, sau điện thoại
UIColor *AODSeaCell(void);    // nền của từng hàng
UIColor *AODSeaAccent(void);  // công tắc, thanh trượt, nút
UIColor *AODSeaText(void);    // tên nhóm
UIColor *AODSeaSubtext(void); // chữ giải thích

// Phần đầu trang: một chiếc điện thoại thu nhỏ vào và ra AOD theo đúng các mục đang chọn.
@interface AODPreviewHeader : UIView
@property (nonatomic, copy) id (^valueForKey)(NSString *key);
- (instancetype)initWithScreenHeight:(CGFloat)height;
@property (nonatomic, readonly) CGFloat fullHeight, compactHeight;
@property (nonatomic) CGFloat topInset;  // phần nằm dưới thanh tiêu đề, chỉ có màu nền
- (void)reload;                                        // đọc lại mọi mục, không diễn lại
- (void)settingChanged:(NSString *)key;                // vừa đổi một mục: diễn lại để thấy khác biệt
- (void)dragValue:(float)value forKey:(NSString *)key;  // đang kéo thanh trượt
- (void)start;
- (void)stop;
@end
