// App phát nhạc nhỏ để thử trình phát nhạc trên màn hình khóa. Phát một âm rất khẽ, lặp mãi.
#import <UIKit/UIKit.h>
#import <AVFoundation/AVFoundation.h>
#import <MediaPlayer/MediaPlayer.h>
#import <dlfcn.h>

@interface App : UIResponder <UIApplicationDelegate>
@property (nonatomic, strong) UIWindow *window;
@property (nonatomic, strong) AVAudioPlayer *player;
@property (nonatomic, strong) UILabel *nhan;
@end

@implementation App

static NSData *amThanh(void) { // WAV 16 bit, 1 kênh, 10 giây
	uint32_t rate = 22050, n = rate * 10, bytes = n * 2, riff = 36 + bytes, fmt = 16, br = rate * 2; uint16_t pcm = 1, ch = 1, al = 2, bits = 16; NSMutableData *d = [NSMutableData data];
	[d appendBytes:"RIFF" length:4]; [d appendBytes:&riff length:4]; [d appendBytes:"WAVEfmt " length:8]; [d appendBytes:&fmt length:4]; [d appendBytes:&pcm length:2]; [d appendBytes:&ch length:2]; [d appendBytes:&rate length:4]; [d appendBytes:&br length:4]; [d appendBytes:&al length:2]; [d appendBytes:&bits length:2]; [d appendBytes:"data" length:4]; [d appendBytes:&bytes length:4];
	for (uint32_t i = 0; i < n; i++) { int16_t v = (int16_t)(600 * sin(2 * M_PI * 220 * i / rate)); [d appendBytes:&v length:2]; } return d; }

- (void)noi:(NSString *)s { NSLog(@"nhac: %@", s); self.nhan.text = [NSString stringWithFormat:@"%@\n%@", self.nhan.text ?: @"", s]; [self.nhan.text writeToFile:[NSHomeDirectory() stringByAppendingPathComponent:@"Documents/nhac.txt"] atomically:YES encoding:NSUTF8StringEncoding error:nil]; }

- (BOOL)application:(UIApplication *)app didFinishLaunchingWithOptions:(NSDictionary *)o {
	self.window = [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds]; self.window.rootViewController = [UIViewController new]; self.window.backgroundColor = [UIColor systemIndigoColor];
	self.nhan = [[UILabel alloc] initWithFrame:CGRectInset(self.window.bounds, 20, 60)]; self.nhan.numberOfLines = 0; self.nhan.textColor = [UIColor whiteColor]; [self.window.rootViewController.view addSubview:self.nhan]; [self.window makeKeyAndVisible];
	NSError *e = nil; AVAudioSession *s = [AVAudioSession sharedInstance]; BOOL a = [s setCategory:AVAudioSessionCategoryPlayback error:&e]; BOOL b = [s setActive:YES error:&e]; [self noi:[NSString stringWithFormat:@"phiên âm thanh %d/%d %@", a, b, e]];
	NSURL *u = [NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:@"am.wav"]]; [amThanh() writeToURL:u atomically:YES]; e = nil;
	self.player = [[AVAudioPlayer alloc] initWithContentsOfURL:u error:&e]; self.player.numberOfLoops = -1; self.player.volume = 0.2; BOOL p = [self.player play]; [self noi:[NSString stringWithFormat:@"phát: %d đang phát=%d %@", p, self.player.isPlaying, e]];
	MPRemoteCommandCenter *c = [MPRemoteCommandCenter sharedCommandCenter]; for (MPRemoteCommand *k in @[c.playCommand, c.pauseCommand, c.togglePlayPauseCommand, c.nextTrackCommand, c.previousTrackCommand, c.changePlaybackPositionCommand]) { k.enabled = YES; [k addTargetWithHandler:^MPRemoteCommandHandlerStatus(MPRemoteCommandEvent *ev) { return MPRemoteCommandHandlerStatusSuccess; }]; }
	[app beginReceivingRemoteControlEvents]; [self baiHat]; return YES; }

- (void)baiHat {
	UIGraphicsImageRenderer *r = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(300, 300)]; UIImage *bia = [r imageWithActions:^(UIGraphicsImageRendererContext *x) { [[UIColor systemOrangeColor] setFill]; [x fillRect:CGRectMake(0, 0, 300, 300)]; [[UIColor systemPurpleColor] setFill]; [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(60, 60, 180, 180)] fill]; }];
	MPNowPlayingInfoCenter *i = [MPNowPlayingInfoCenter defaultCenter];
	i.nowPlayingInfo = @{ MPMediaItemPropertyTitle: @"Bài hát thử", MPMediaItemPropertyArtist: @"Ca sĩ thử", MPMediaItemPropertyAlbumTitle: @"Album thử", MPMediaItemPropertyPlaybackDuration: @245, MPNowPlayingInfoPropertyElapsedPlaybackTime: @12, MPNowPlayingInfoPropertyPlaybackRate: @1.0, MPNowPlayingInfoPropertyDefaultPlaybackRate: @1.0,
		MPMediaItemPropertyArtwork: [[MPMediaItemArtwork alloc] initWithBoundsSize:CGSizeMake(300, 300) requestHandler:^UIImage *(CGSize z) { return bia; }] };
	if ([i respondsToSelector:@selector(setPlaybackState:)]) ((void (*)(id, SEL, NSUInteger))[i methodForSelector:@selector(setPlaybackState:)])(i, @selector(setPlaybackState:), 1);
	void (*st)(int, dispatch_queue_t, void (^)(int)) = dlsym(RTLD_DEFAULT, "MRMediaRemoteSetNowPlayingApplicationPlaybackState"); if (st) st(1, dispatch_get_main_queue(), ^(int err) { [self noi:[NSString stringWithFormat:@"trạng thái phát: lỗi %d", err]]; });
	void (*can)(BOOL) = dlsym(RTLD_DEFAULT, "MRMediaRemoteSetCanBeNowPlayingApplication"); if (can) can(YES); [self noi:[NSString stringWithFormat:@"đã báo bài hát (MediaRemote %d/%d)", st != NULL, can != NULL]]; }

@end

int main(int argc, char *argv[]) { @autoreleasepool { return UIApplicationMain(argc, argv, nil, @"App"); } }
