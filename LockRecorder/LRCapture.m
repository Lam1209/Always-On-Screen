#import "LRCapture.h"
#import <AVFoundation/AVFoundation.h>
#import <IOSurface/IOSurfaceRef.h>
#import <QuartzCore/QuartzCore.h>
#import <UIKit/UIKit.h>

// Chụp đúng những gì đang hiện trên màn hình, kể cả hiệu ứng đang chạy dở và màn hình khóa. iOS không dừng các hàm này khi
// khóa máy như với trình quay có sẵn.
extern void CARenderServerRenderDisplay(mach_port_t port, CFStringRef display, IOSurfaceRef surface, int x, int y);
extern CFIndex CARenderServerGetDirtyFrameCount(mach_port_t port);
extern uint32_t CARenderServerGetFrameCounter(mach_port_t port);

static const CFTimeInterval kLongestReuse = 0.25;  // màn hình đứng yên vẫn chụp lại sau chừng này, phòng khi bộ đếm của iOS sót

@implementation LRCapture {
	NSURL *_url;
	int32_t _rate;
	dispatch_queue_t _queue;
	dispatch_source_t _timer;
	AVAssetWriter *_writer;
	AVAssetWriterInput *_input;
	AVAssetWriterInputPixelBufferAdaptor *_adaptor;
	size_t _width, _height;
	CVPixelBufferRef _frame;
	CFTimeInterval _startTime, _lastRender, _renderTime;
	CFIndex _lastDirty;
	uint32_t _lastShown;
	int64_t _lastIndex;
	NSInteger _written, _rendered, _busy;
	NSError *_error;
}

- (instancetype)initWithURL:(NSURL *)url rate:(NSInteger)rate {
	if (!(self = [super init])) return nil;
	_url = url;
	_rate = (int32_t)rate;
	_lastIndex = -1;
	_queue = dispatch_queue_create("com.law.lockrecorder.capture", dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_SERIAL, QOS_CLASS_USER_INITIATED, 0));
	return self;
}

- (void)dealloc {
	CVPixelBufferRelease(_frame);
}

- (void)start {
	CGSize pixels = [UIScreen mainScreen].nativeBounds.size;
	dispatch_async(_queue, ^{
		// Phim H.264 cần số điểm ảnh chẵn: iPhone X rộng 1125 thì bỏ cột ngoài cùng, hình vẫn nét nguyên.
		self->_width = (size_t)pixels.width & ~(size_t)1;
		self->_height = (size_t)pixels.height & ~(size_t)1;
		if (![self openWriter]) {
			[self fail:self->_writer.error];
			return;
		}
		self->_timer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, self->_queue);
		dispatch_source_set_timer(self->_timer, DISPATCH_TIME_NOW, NSEC_PER_SEC / self->_rate, NSEC_PER_MSEC / 2);
		__weak LRCapture *weakSelf = self;
		dispatch_source_set_event_handler(self->_timer, ^{ @autoreleasepool { [weakSelf tick]; } });
		dispatch_resume(self->_timer);
	});
}

- (BOOL)openWriter {
	NSError *error;
	_writer = [[AVAssetWriter alloc] initWithURL:_url fileType:AVFileTypeQuickTimeMovie error:&error];
	if (!_writer) {
		_error = error;
		return NO;
	}
	_writer.movieFragmentInterval = CMTimeMake(5, 1);  // mất điện hay respring giữa chừng thì phần đã quay vẫn xem được
	double bits = (double)_width * _height * _rate * (_rate > 30 ? 0.13 : 0.18);
	NSDictionary *settings = @{
		AVVideoCodecKey: AVVideoCodecTypeH264,
		AVVideoWidthKey: @(_width),
		AVVideoHeightKey: @(_height),
		AVVideoColorPropertiesKey: @{AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2, AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_709_2,
			AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2},
		AVVideoCompressionPropertiesKey: @{AVVideoAverageBitRateKey: @(bits), AVVideoExpectedSourceFrameRateKey: @(_rate),
			AVVideoMaxKeyFrameIntervalDurationKey: @2, AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel, AVVideoAllowFrameReorderingKey: @NO},
	};
	_input = [[AVAssetWriterInput alloc] initWithMediaType:AVMediaTypeVideo outputSettings:settings];
	_input.expectsMediaDataInRealTime = YES;
	_adaptor = [[AVAssetWriterInputPixelBufferAdaptor alloc] initWithAssetWriterInput:_input sourcePixelBufferAttributes:@{
		(id)kCVPixelBufferPixelFormatTypeKey: @(kCVPixelFormatType_32BGRA),
		(id)kCVPixelBufferWidthKey: @(_width),
		(id)kCVPixelBufferHeightKey: @(_height),
		(id)kCVPixelBufferBytesPerRowAlignmentKey: @64,
		(id)kCVPixelBufferIOSurfacePropertiesKey: @{},
	}];
	if (![_writer canAddInput:_input]) return NO;
	[_writer addInput:_input];
	if (![_writer startWriting]) return NO;
	[_writer startSessionAtSourceTime:kCMTimeZero];
	return YES;
}

- (void)tick {
	if (!_timer) return;
	if (_writer.status != AVAssetWriterStatusWriting) {
		[self fail:_writer.error];
		return;
	}
	CFTimeInterval now = CACurrentMediaTime();
	if (!_startTime) _startTime = now;
	int64_t index = llround((now - _startTime) * _rate);
	if (index <= _lastIndex) return;
	if (!_input.readyForMoreMediaData) {
		_busy++;
		return;
	}
	[self renderAt:now];
	if (!_frame) return;
	if (![_adaptor appendPixelBuffer:_frame withPresentationTime:CMTimeMake(index, _rate)]) {
		[self fail:_writer.error];
		return;
	}
	_lastIndex = index;
	_written++;
}

// Màn hình không đổi thì dùng lại hình vừa chụp cho đỡ tốn pin.
- (void)renderAt:(CFTimeInterval)now {
	if (self.frozen) return;
	CFIndex dirty = CARenderServerGetDirtyFrameCount(MACH_PORT_NULL);
	uint32_t shown = CARenderServerGetFrameCounter(MACH_PORT_NULL);
	if (_frame && dirty == _lastDirty && shown == _lastShown && now - _lastRender < kLongestReuse) return;
	CVPixelBufferRef frame = NULL;
	if (CVPixelBufferPoolCreatePixelBuffer(NULL, _adaptor.pixelBufferPool, &frame) != kCVReturnSuccess || !frame) return;
	CARenderServerRenderDisplay(MACH_PORT_NULL, CFSTR("LCD"), CVPixelBufferGetIOSurface(frame), 0, 0);
	CVBufferSetAttachment(frame, kCVImageBufferColorPrimariesKey, kCVImageBufferColorPrimaries_ITU_R_709_2, kCVAttachmentMode_ShouldPropagate);
	CVBufferSetAttachment(frame, kCVImageBufferTransferFunctionKey, kCVImageBufferTransferFunction_ITU_R_709_2, kCVAttachmentMode_ShouldPropagate);
	CVPixelBufferRelease(_frame);
	_frame = frame;
	_lastDirty = dirty;
	_lastShown = shown;
	_lastRender = now;
	_renderTime += CACurrentMediaTime() - now;
	_rendered++;
}

- (void)closeTimer {
	if (_timer) dispatch_source_cancel(_timer);
	_timer = nil;
}

- (void)fail:(NSError *)error {
	[self closeTimer];
	if (!_error) _error = error ?: [NSError errorWithDomain:@"com.law.lockrecorder" code:1 userInfo:@{NSLocalizedDescriptionKey: @"không mở được bộ ghi phim"}];
	dispatch_async(dispatch_get_main_queue(), ^{ if (self.interrupted) self.interrupted(); });
}

- (void)stop:(void (^)(NSString *, NSError *))done {
	dispatch_async(_queue, ^{
		[self closeTimer];
		void (^finish)(void) = ^{
			NSString *report = [self report];
			NSError *error = self->_error ?: (self->_writer.status == AVAssetWriterStatusCompleted ? nil : self->_writer.error);
			dispatch_async(dispatch_get_main_queue(), ^{ done(report, error); });
		};
		if (self->_writer.status != AVAssetWriterStatusWriting) {
			finish();
			return;
		}
		if (!self->_written) {
			self->_error = [NSError errorWithDomain:@"com.law.lockrecorder" code:2 userInfo:@{NSLocalizedDescriptionKey: @"chưa chụp được hình nào"}];
			[self->_writer cancelWriting];
			finish();
			return;
		}
		[self->_input markAsFinished];
		[self->_writer endSessionAtSourceTime:CMTimeMake(self->_lastIndex + 1, self->_rate)];
		[self->_writer finishWritingWithCompletionHandler:finish];
	});
}

- (NSString *)report {
	double seconds = (_lastIndex + 1) / (double)_rate;
	return [NSString stringWithFormat:@"Dài %d:%02d, khổ %zu × %zu, %.1f hình mỗi giây, chụp mới %ld hình mất %.0f ms mỗi hình, bỏ %ld hình", (int)seconds / 60, (int)seconds % 60, _width, _height,
		seconds > 0 ? _written / seconds : 0, (long)_rendered, _rendered ? _renderTime / _rendered * 1000 : 0, (long)_busy];
}

@end
