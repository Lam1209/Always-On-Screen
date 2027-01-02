// Những tên dùng chung giữa bộ quay (SpringBoard), nút trong Trung tâm điều khiển và trang Cài đặt.
#import <Foundation/Foundation.h>

#define LR_DOMAIN CFSTR("com.law.lockrecorder")
#define LR_TOGGLE "com.law.lockrecorder/toggle"  // bắt đầu hoặc dừng quay
#define LR_RESCUE "com.law.lockrecorder/rescue"  // lưu lại những video chưa vào được Ảnh
#define LR_STATE "com.law.lockrecorder/state"    // kèm một số LRPhase, mỗi khi bộ quay đổi trạng thái

typedef NS_ENUM(uint64_t, LRPhase) { LRPhaseIdle, LRPhaseCountdown, LRPhaseRecording, LRPhaseSaving };

static inline id LRPreference(NSString *key) {
	return CFBridgingRelease(CFPreferencesCopyAppValue((__bridge CFStringRef)key, LR_DOMAIN));
}
