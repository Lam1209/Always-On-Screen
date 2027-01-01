#import "AODRootListController.h"
#import <FrontBoardServices/FBSSystemService.h>
#import <Preferences/PSSpecifier.h>
#import <Preferences/PSTableCell.h>
#import <SpringBoardServices/SBSRelaunchAction.h>
#import <UIKit/UIKit.h>
#import <notify.h>
#import <spawn.h>
#import <roothide.h>

extern char **environ;

static CFStringRef const kDomain = CFSTR("com.aodx.tweak");

// Hàng "AOD gần nhất": nội dung dài hơn một hàng thường nên nằm ở dòng thứ hai, dưới tên hàng.
@interface AODLastSessionCell : PSTableCell
@end

@implementation AODLastSessionCell

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier specifier:(PSSpecifier *)specifier {
	return [super initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:reuseIdentifier specifier:specifier];
}

- (void)refreshCellContentsWithSpecifier:(PSSpecifier *)specifier {
	[super refreshCellContentsWithSpecifier:specifier];
	UILabel *value = self.detailTextLabel;
	value.text = [specifier performGetter];
	value.font = [UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];
	value.textColor = [UIColor secondaryLabelColor];
	value.adjustsFontSizeToFitWidth = YES;  // màn hình hẹp thì chữ nhỏ lại chứ không bị cắt
	value.minimumScaleFactor = 0.7;
}

@end

@implementation AODRootListController {
	int _reportToken;
	BOOL _listening, _waitingForReport;
}

- (NSMutableArray *)specifiers {
	if (!_specifiers) _specifiers = [self loadSpecifiersFromPlistName:@"Root" target:self];
	return _specifiers;
}

- (void)viewDidLoad {
	[super viewDidLoad];
	[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(refreshLastSession) name:UIApplicationDidBecomeActiveNotification object:nil];
	[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(refreshSwitch) name:UIApplicationDidBecomeActiveNotification object:nil];
}

// Nút trong Trung tâm điều khiển đổi cùng công tắc này, và trang này có thể đang mở ở phía dưới.
- (void)refreshSwitch {
	CFPreferencesAppSynchronize(kDomain);
	PSSpecifier *row = [self specifierForID:@"enabled"];
	if (row) [self reloadSpecifier:row];
}

- (void)viewWillAppear:(BOOL)animated {
	[super viewWillAppear:animated];
	[self refreshLastSession];
}

// Tweak ghi lần AOD vừa xong sau khi máy đã mở khoảng 2 giây. Mở máy ra là thấy ngay trang này thì lúc đó chưa có số
// mới, nên đọc lại thêm một lần.
- (void)refreshLastSession {
	[self reloadLastSession];
	[NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(reloadLastSession) object:nil];
	[self performSelector:@selector(reloadLastSession) withObject:nil afterDelay:3.0];
}

- (void)reloadLastSession {
	PSSpecifier *row = [self specifierForID:@"lastSession"];
	if (row) [self reloadSpecifier:row];
}

- (NSString *)lastSession:(PSSpecifier *)specifier {
	CFPreferencesAppSynchronize(kDomain);
	id session = CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("lastSession"), kDomain));
	return [session isKindOfClass:[NSString class]] && [session length] > 0 ? session : @"Chưa có";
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

	NSURL *file = [[NSURL fileURLWithPath:NSTemporaryDirectory() isDirectory:YES] URLByAppendingPathComponent:@"Always-On-Screen-nhat-ky.txt"];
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
