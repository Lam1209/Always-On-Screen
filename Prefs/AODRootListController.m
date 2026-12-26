#import "AODRootListController.h"
#import <FrontBoardServices/FBSSystemService.h>
#import <SpringBoardServices/SBSRelaunchAction.h>
#import <UIKit/UIKit.h>
#import <notify.h>
#import <spawn.h>
#import <roothide.h>

extern char **environ;

@implementation AODRootListController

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

- (void)copyLog {
	notify_post("com.aodx.tweak/copylog");
	UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Đã chép nhật ký"
		message:@"Dán (Paste) vào ghi chú hoặc tin nhắn để xem. Nếu dán ra không có gì, tweak chưa được nạp: hãy Respring rồi thử lại."
		preferredStyle:UIAlertControllerStyleAlert];
	[alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
	[self presentViewController:alert animated:YES completion:nil];
}

@end
