#import "AODRootListController.h"
#import <FrontBoardServices/FBSSystemService.h>
#import <SpringBoardServices/SBSRelaunchAction.h>
#import <UIKit/UIKit.h>
#import <notify.h>
#import <spawn.h>
#import <roothide.h>

extern char **environ;

static CFStringRef const kDomain = CFSTR("com.aodx.tweak");

@implementation AODRootListController {
	int _reportToken;
	BOOL _listening, _waitingForReport;
}

- (NSMutableArray *)specifiers {
	if (!_specifiers) _specifiers = [self loadSpecifiersFromPlistName:@"Root" target:self];
	return _specifiers;
}

// Cách chính: yêu cầu iOS tự khởi động lại SpringBoard, không cần đường dẫn nào.
- (void)respring {
	SBSRelaunchAction *action = [SBSRelaunchAction actionWithReason:@"RestartRenderServer" options:SBSRelaunchActionOptionsFadeToBlackTransition targetURL:nil];
	if (action) [[FBSSystemService sharedService] sendActions:[NSSet setWithObject:action] withResult:nil];
	[self performSelector:@selector(respringWithCommand) withObject:nil afterDelay:2.0];
}

// Cách dự phòng, chỉ chạy tới nếu sau 2 giây máy chưa respring. jbroot() tự đổi sang đường dẫn
// ngẫu nhiên của RootHide.
- (void)respringWithCommand {
	const char *sbreload[] = { "sbreload", NULL };
	const char *killall[] = { "killall", "-9", "SpringBoard", NULL };
	pid_t pid = 0;
	if (posix_spawn(&pid, jbroot("/usr/bin/sbreload"), NULL, NULL, (char *const *)sbreload, environ) != 0) {
		posix_spawn(&pid, jbroot("/usr/bin/killall"), NULL, NULL, (char *const *)killall, environ);
	}
}

// Nhật ký nằm trong RAM của SpringBoard: nhờ tweak gửi sang, ghi ra một file .txt tạm rồi mở bảng Chia sẻ.
- (void)exportLog {
	if (_waitingForReport) return;
	_waitingForReport = YES;
	if (!_listening) {
		_listening = YES;
		__weak AODRootListController *weakSelf = self;
		notify_register_dispatch("com.aodx.tweak/reportready", &_reportToken, dispatch_get_main_queue(), ^(int token) {
			[weakSelf reportReady];
		});
	}
	notify_post("com.aodx.tweak/report");
	[self performSelector:@selector(reportMissing) withObject:nil afterDelay:2.0];
}

- (void)reportReady {
	if (!_waitingForReport) return;
	CFPreferencesAppSynchronize(kDomain);
	id report = CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("report"), kDomain));
	CFPreferencesSetAppValue(CFSTR("report"), NULL, kDomain);
	CFPreferencesAppSynchronize(kDomain);

	NSURL *file = [[NSURL fileURLWithPath:NSTemporaryDirectory() isDirectory:YES] URLByAppendingPathComponent:@"AOD-X-nhat-ky.txt"];
	if (![report isKindOfClass:[NSString class]] || ![report writeToURL:file atomically:YES encoding:NSUTF8StringEncoding error:NULL]) return;

	_waitingForReport = NO;
	[NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(reportMissing) object:nil];
	UIActivityViewController *share = [[UIActivityViewController alloc] initWithActivityItems:@[file] applicationActivities:nil];
	share.popoverPresentationController.sourceView = self.view;
	share.popoverPresentationController.sourceRect = CGRectMake(CGRectGetMidX(self.view.bounds), CGRectGetMidY(self.view.bounds), 1.0, 1.0);
	[self presentViewController:share animated:YES completion:nil];
}

// Đường dự phòng khi không tạo được file: nhờ tweak chép nhật ký vào bộ nhớ tạm.
- (void)reportMissing {
	if (!_waitingForReport) return;
	_waitingForReport = NO;
	notify_post("com.aodx.tweak/copylog");
	UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Chưa tạo được file"
		message:@"Nhật ký đã được chép vào bộ nhớ tạm. Hãy dán (Paste) vào ghi chú hoặc tin nhắn. Nếu dán ra không có gì, tweak chưa được nạp: hãy Respring rồi thử lại."
		preferredStyle:UIAlertControllerStyleAlert];
	[alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
	[self presentViewController:alert animated:YES completion:nil];
}

- (void)dealloc {
	if (_listening) notify_cancel(_reportToken);
}

@end
