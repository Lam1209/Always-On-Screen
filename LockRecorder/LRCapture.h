#import <Foundation/Foundation.h>

// Chép màn hình thành một file phim. Mọi việc chạy trên một hàng đợi riêng, luồng chính của SpringBoard không phải chờ.
@interface LRCapture : NSObject
@property (atomic) BOOL frozen;  // giữ nguyên hình trước đó, dùng lúc đang nhập mật mã
@property (nonatomic, copy) void (^interrupted)(void);  // gọi trên luồng chính khi bộ ghi phim hỏng giữa chừng
- (instancetype)initWithURL:(NSURL *)url rate:(NSInteger)rate;
- (void)start;
- (void)stop:(void (^)(NSString *report, NSError *error))done;  // gọi lại trên luồng chính
@end
