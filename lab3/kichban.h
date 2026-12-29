// Các kịch bản cho phần mới của bản 2.4.0. Mỗi phép kiểm tra ghi một dòng "KT|đạt|..." hoặc "KT|HỎNG|...".
static void KT(BOOL ok, NSString *f, ...) { va_list a; va_start(a, f); NSString *s = [[NSString alloc] initWithFormat:f arguments:a]; va_end(a); L(@"KT|%@|%@", ok ? @"đạt" : @"HỎNG", s); }
static double choNen(double max, BOOL (^dk)(float muc)) { double b = now(); while (now() - b < max) { if (dk(realGet())) return now() - b; usleep(8000); } return -1; }
static void xemNen(double giay, float *thap, float *cao) { double b = now(); *thap = 9; *cao = -1; while (now() - b < giay) { float f = tamNenNgat ? 0 : realGet(); if (f < *thap) *thap = f; if (f > *cao) *cao = f; usleep(8000); } }
static id giaTri(NSString *k) { CFPreferencesAppSynchronize(CFSTR("com.aodx.tweak")); return CFBridgingRelease(CFPreferencesCopyAppValue((__bridge CFStringRef)k, CFSTR("com.aodx.tweak"))); }
static NSString *moiCaiDat(void) { CFPreferencesAppSynchronize(CFSTR("com.aodx.tweak")); NSDictionary *d = CFBridgingRelease(CFPreferencesCopyMultiple(NULL, CFSTR("com.aodx.tweak"), kCFPreferencesCurrentUser, kCFPreferencesAnyHost)); return [[d description] stringByReplacingOccurrencesOfString:@"\n" withString:@" "]; }
static BOOL nenSang(void) { return !tamNenNgat && realGet() > 0.05f; }
static BOOL nenToi(void) { return tamNenNgat || realGet() <= 0.001f; }
#define MACDINH @"enabled": @1, @"notifications": @1, @"pocketMode": @1, @"saver": @0, @"nightOff": @0, @"duration": @0, @"pixelShift": @1, @"shiftInterval": @60, @"lowBatteryOff": @1
static NSDictionary *cung(NSDictionary *them) { NSMutableDictionary *d = [@{MACDINH} mutableCopy]; [d addEntriesFromDictionary:them]; return d; }

// ---- Pocket Mode với bộ nhận biết túi quần của iOS (như iPhone X của chủ máy)
static void kbTui(void) {
	moMay(); caiDat(@{MACDINH}); BOOL (*che)(long long) = dlsym(RTLD_DEFAULT, "SBPocketStateIsInPocketOrObscuredScreen"); NSMutableString *s = [NSMutableString string]; for (long long i = 0; i < 9; i++) [s appendFormat:@" %lld:%d", i, che ? che(i) : -1]; L(@"trạng thái túi nào tính là bị che:%@", s);
	chinh(^{ datTui(0); }); yen(60); double d; float t, c; int g0;
	khoa(YES); cho(6); g0 = mauGiaToc;
	chinh(^{ datTui(1); }); d = choNen(8, ^(float f) { return nenToi(); }); KT(d >= 0.3 && d <= 3.0, @"cho vào túi: tấm nền tối sau %.2f giây (cần dưới 3)", d); cho(1.5); KT(state() == 3, @"trạng thái khi bị che = %ld (cần 3)", (long)state()); chinh(^{ shot(@"tui-1-che"); });
	chinh(^{ datTui(0); }); d = choNen(4, ^(float f) { return nenSang(); }); KT(d >= 0 && d < 0.4, @"lấy ra khỏi túi: sáng lại sau %.2f giây", d); cho(2); KT(state() == 2 && nenSang(), @"sau khi lấy ra: trạng thái %ld, tấm nền %.3f", (long)state(), realGet()); chinh(^{ shot(@"tui-2-lay-ra"); });
	chinh(^{ datTui(1); }); cho(0.45); chinh(^{ datTui(0); }); xemNen(3.5, &t, &c); KT(t > 0.05, @"che thoáng qua 0,45 giây: tấm nền thấp nhất %.3f (không được chớp tối)", t);
	for (int i = 0; i < 6; i++) { chinh(^{ datTui(1); }); cho(0.3); chinh(^{ datTui(0); }); cho(0.3); } cho(1.5); KT(state() == 2 && nenSang(), @"che và bỏ che liên tục 6 lần: trạng thái %ld, tấm nền %.3f", (long)state(), realGet());
	chinh(^{ datTui(1); }); cho(0.9); chinh(^{ datTui(3); }); d = choNen(4, ^(float f) { return nenToi(); }); KT(d >= 0, @"đổi từ túi quần sang úp mặt khi đang chờ: tối sau %.2f giây nữa", d); cho(1); chinh(^{ datTui(0); }); cho(2);
	KT(mauGiaToc == g0, @"có bộ nhận biết túi quần thì gia tốc kế phải nghỉ: %d mẫu", mauGiaToc - g0);
	moMay(); chinh(^{ datTui(1); }); cho(1); khoa(YES); d = choNen(8, ^(float f) { return nenToi(); }); KT(d >= 0 && d <= 4.0, @"máy đã nằm trong túi từ trước: tối sau %.2f giây kể từ lúc AOD hiện", d); cho(2); chinh(^{ L(@"@@@@ NÚT NGUỒN khi đang bị che"); nutNguon(); }); cho(2.5); KT(screenOn() && state() == 0 && realGet() > 0.9, @"bấm nút nguồn khi bị che: bật=%d trạng thái %ld tấm nền %.3f", screenOn(), (long)state(), realGet());
	chinh(^{ datTui(0); }); khoa(YES); cho(4); chinh(^{ datTui(1); }); cho(66); KT(!dangGiuNguon, @"nằm trong túi hơn 1 phút: thả cho máy ngủ (đang giữ nguồn=%d)", dangGiuNguon); chinh(^{ datTui(0); }); d = choNen(4, ^(float f) { return nenSang(); }); KT(d >= 0 && d < 0.6 && dangGiuNguon, @"lấy ra sau hơn 1 phút: sáng lại sau %.2f giây, giữ nguồn=%d", d, dangGiuNguon);
	cho(2); chinh(^{ shot(@"tui-3-sau-1-phut"); }); moMay(); caiDat(@{@"pocketMode": @0}); khoa(YES); cho(2); chinh(^{ datTui(1); }); cho(3.5); KT(nenSang(), @"Pocket Mode tắt: vào túi vẫn sáng (tấm nền %.3f)", realGet()); chinh(^{ datTui(0); }); moMay(); caiDat(@{MACDINH}); report(@"nhatky-tui.txt"); }

// ---- Pocket Mode trên máy không có bộ nhận biết túi quần: tiệm cận và gia tốc kế
static void datTiemCan(BOOL gan) { id m = msg([UIApplication sharedApplication], "proximitySensorManager"); SEL s = sel_registerName("_setObjectInProximity:"), b = sel_registerName("proximitySensorManager:objectWithinProximityDidChange:"); L(@"@@@@ TIỆM CẬN -> %d", gan); if ([m respondsToSelector:s]) ((void (*)(id, SEL, BOOL))objc_msgSend)(m, s, gan); else L(@"!!!! không đặt được tiệm cận %@", m);
	Ivar v = class_getInstanceVariable([m class], "_observers"); NSHashTable *o = v ? object_getIvar(m, v) : nil; int n = 0; for (id x in o.allObjects) if ([x respondsToSelector:b]) { n++; ((void (*)(id, SEL, id, BOOL))objc_msgSend)(x, b, m, gan); }
	static BOOL xem; if (!xem) { xem = YES; L(@"  người nghe tiệm cận: %@", [[o.allObjects valueForKey:@"class"] componentsJoinedByString:@", "]); } if (!n) L(@"!!!! không ai nghe tiệm cận"); }
static void kbTiemCan(void) {
	moMay(); caiDat(@{MACDINH}); yen(60); double d; float t, c; khoa(YES); cho(6);
	chinh(^{ datTiemCan(YES); }); d = choNen(8, ^(float f) { return nenToi(); }); KT(d >= 0.3 && d <= 3.0, @"tiệm cận che: tối sau %.2f giây", d); cho(1.5); KT(state() == 3, @"trạng thái khi bị che = %ld", (long)state());
	chinh(^{ datTiemCan(NO); }); d = choNen(4, ^(float f) { return nenSang(); }); KT(d >= 0 && d < 1.3, @"bỏ che: sáng lại sau %.2f giây", d); cho(2); KT(!screenOn() && state() == 2, @"bỏ che không được làm sáng cả máy: bật=%d trạng thái %ld", screenOn(), (long)state());
	chinh(^{ datTiemCan(YES); }); cho(0.45); chinh(^{ datTiemCan(NO); }); xemNen(3.5, &t, &c); KT(t > 0.05, @"che thoáng qua: tấm nền thấp nhất %.3f", t);
	int g0 = mauGiaToc; double b = now(); cho(20); L(@"gia tốc kế: %.1f mẫu mỗi phút", (mauGiaToc - g0) * 60 / (now() - b));
	giaTocZ = 0.99; L(@"@@@@ ÚP MẶT"); d = choNen(14, ^(float f) { return nenToi(); }); KT(d >= 0, @"úp mặt xuống bàn: tối sau %.2f giây", d); cho(1); giaTocZ = -0.98; L(@"@@@@ LẬT LẠI"); d = choNen(9, ^(float f) { return nenSang(); }); KT(d >= 0, @"lật lại: sáng sau %.2f giây", d);
	moMay(); chinh(^{ datTiemCan(NO); }); cho(1); KT(screenOn() && realGet() > 0.9, @"sau cùng máy sáng bình thường: %.3f", realGet()); report(@"nhatky-tiemcan.txt"); }

// ---- Chế độ nguồn điện thấp. "tkpin" thay phần trả lời của iOS (máy giả lập không có powerd); trạng thái nằm trong tệp để qua được một lần respring.
static BOOL tkBat(void) { return [[NSFileManager defaultManager] fileExistsAtPath:[dir stringByAppendingPathComponent:@"tkpin"]]; }
static volatile int tkLenh; static double tkTre = 0.1;
static void tkDat(BOOL b, NSString *ai) { NSString *p = [dir stringByAppendingPathComponent:@"tkpin"]; if (b == tkBat()) return; if (b) [@"" writeToFile:p atomically:YES encoding:NSUTF8StringEncoding error:nil]; else [[NSFileManager defaultManager] removeItemAtPath:p error:nil]; L(@"@@@@ NGUỒN ĐIỆN THẤP -> %d (%@)", b, ai);
	dispatch_async(dispatch_get_global_queue(0, 0), ^{ [[NSNotificationCenter defaultCenter] postNotificationName:NSProcessInfoPowerStateDidChangeNotification object:nil]; }); }
static void gaTietKiem(void) { Class c = objc_getClass("_PMLowPowerMode"); if (!c) { dlopen("/System/Library/PrivateFrameworks/LowPowerMode.framework/LowPowerMode", RTLD_NOW); c = objc_getClass("_PMLowPowerMode"); L(@"nạp thêm LowPowerMode: %@", c); }
	void (^ghi)(NSString *, long long, NSString *) = ^(NSString *h, long long m, NSString *n) { tkLenh++; L(@"TKPIN %@ %lld nguồn=%@ luồng chính=%d", h, m, n, [NSThread isMainThread]); };
	thay(c, "getPowerMode", ^long long(id s) { L(@"TKPIN hỏi trạng thái, luồng chính=%d", [NSThread isMainThread]); return tkBat(); });
	thay(c, "setPowerMode:fromSource:", ^BOOL(id s, long long m, NSString *n) { ghi(@"đặt (chờ)", m, n); [NSThread sleepForTimeInterval:tkTre]; tkDat(m > 0, @"tweak"); return YES; });
	thay(c, "setPowerMode:fromSource:withCompletion:", ^(id s, long long m, NSString *n, void (^k)(BOOL, NSError *)) { ghi(@"đặt (không chờ)", m, n); void (^kk)(BOOL, NSError *) = [k copy]; dispatch_after(dispatch_time(DISPATCH_TIME_NOW, tkTre * NSEC_PER_SEC), dispatch_get_global_queue(0, 0), ^{ tkDat(m > 0, @"tweak"); if (kk) kk(YES, nil); }); });
	thay(object_getClass([NSProcessInfo processInfo]), "isLowPowerModeEnabled", ^BOOL(id s) { return tkBat(); }); }
static double choTK(BOOL bat, double max) { double b = now(); while (now() - b < max) { if (tkBat() == bat) return now() - b; usleep(20000); } return -1; }
static void kbTietKiem(void) { // bật ở lần đổi phút đầu tiên sau khi AOD hiện đủ 60 giây, tức là sau 60 đến 120 giây
	double d; int n; moMay(); caiDat(cung(@{@"saver": @1})); yen(60); tkDat(NO, @"chuẩn bị"); cho(1);
	n = tkLenh; khoa(YES); cho(20); chinh(^{ nutNguon(); }); cho(3); KT(tkLenh == n && !tkBat(), @"AOD hiện 20 giây rồi mở máy: không đụng tới Chế độ nguồn điện thấp (%d lệnh)", tkLenh - n);
	khoa(YES); d = choTK(YES, 130); KT(d >= 55 && d <= 123, @"bật Chế độ nguồn điện thấp sau %.1f giây", d); cho(3); KT(tkBat() && nenSang(), @"đang tiết kiệm mà AOD vẫn hiện: %.3f", realGet()); chinh(^{ shot(@"tk-1-aod"); });
	chinh(^{ nutNguon(); }); d = choTK(NO, 6); KT(d >= 0 && d < 1.3, @"mở máy: tắt Chế độ nguồn điện thấp sau %.2f giây", d); cho(3); KT(!tkBat() && realGet() > 0.9, @"sau khi mở máy vẫn tắt, tấm nền %.3f", realGet());
	tkDat(YES, @"chủ máy bật từ trước"); cho(1); n = tkLenh; khoa(YES); cho(125); chinh(^{ nutNguon(); }); cho(3); KT(tkLenh == n && tkBat(), @"chủ máy bật từ trước: tweak không đụng tới (%d lệnh, đang bật=%d)", tkLenh - n, tkBat()); tkDat(NO, @"chủ máy tắt"); cho(1);
	chinh(^{ datPin(0.8, 2); }); n = tkLenh; khoa(YES); cho(125); KT(tkLenh == n && !tkBat(), @"đang sạc: không bật (%d lệnh)", tkLenh - n); chinh(^{ datPin(0.8, 1); }); d = choTK(YES, 130); L(@"rút sạc giữa phiên: bật tiết kiệm sau %.0f giây (-1 = không bật)", d);
	if (d >= 0) { cho(1); chinh(^{ datPin(0.8, 2); }); d = choTK(NO, 5); KT(d >= 0 && d < 2, @"cắm sạc khi đang tiết kiệm: tắt sau %.2f giây", d); chinh(^{ datPin(0.8, 1); }); } chinh(^{ nutNguon(); }); cho(3); KT(!tkBat(), @"mở máy sau khi cắm và rút sạc: đang bật=%d", tkBat());
	khoa(YES); choTK(YES, 130); cho(2); tkDat(NO, @"chủ máy tắt trong lúc AOD"); cho(1); tkDat(YES, @"chủ máy bật lại trong lúc AOD"); cho(1); n = tkLenh; chinh(^{ nutNguon(); }); cho(3); KT(tkBat() && tkLenh == n, @"chủ máy tự tắt rồi bật lại trong lúc AOD: để nguyên (%d lệnh, đang bật=%d)", tkLenh - n, tkBat()); tkDat(NO, @"dọn"); cho(1);
	caiDat(@{@"duration": @140}); khoa(YES); d = choTK(YES, 130); choNen(100, ^(float f) { return nenToi(); }); cho(2); KT(d >= 0 && !tkBat(), @"AOD tự tắt vì hết thời lượng: trước đó đã bật (sau %.0f giây), sau đó bật=%d", d, tkBat()); caiDat(@{@"duration": @0}); moMay();
	khoa(YES); choTK(YES, 130); cho(1); L(@"cài đặt còn nhớ: %@", moiCaiDat()); caiDat(@{@"saver": @0}); cho(2); L(@"tắt mục tiết kiệm trong lúc AOD: đang bật=%d", tkBat()); chinh(^{ nutNguon(); }); cho(3); KT(!tkBat(), @"mở máy sau khi tắt mục tiết kiệm: đang bật=%d", tkBat());
	moMay(); caiDat(@{@"saver": @1}); khoa(YES); d = choTK(YES, 130); cho(2); report(@"nhatky-tietkiem.txt"); KT(tkBat(), @"trước khi respring: đang bật=%d", tkBat()); }
static void kbRespring(void) { if (tkBat()) { L(@"@@@@ RESPRING, cài đặt: %@", moiCaiDat()); [@"" writeToFile:[dir stringByAppendingPathComponent:@"respring"] atomically:YES encoding:NSUTF8StringEncoding error:nil]; cho(0.5); exit(0); } else L(@"không respring được vì tiết kiệm pin chưa bật"); }
static void kbSauRespring(void) { double d = choTK(NO, 20); KT(!tkBat(), @"SpringBoard khởi động lại: Chế độ nguồn điện thấp được trả lại lúc %.1f giây (đang bật=%d)", now() - t0, tkBat()); L(@"cài đặt còn nhớ: %@", moiCaiDat());
	tkDat(YES, @"chủ máy bật"); cho(3); KT(tkBat(), @"sau respring chủ máy tự bật: tweak không tắt (đang bật=%d)", tkBat()); tkDat(NO, @"dọn"); }

// ---- Khung giờ đêm. Đổi múi giờ của riêng SpringBoard để tới đúng giờ cần thử.
static void datGio(int gio, int phut) { time_t s = time(NULL); int utc = (int)(s / 60 % 1440), lech = ((gio * 60 + phut - utc) % 1440 + 1440) % 1440; if (lech > 840) lech -= 1440; char z[40]; snprintf(z, sizeof z, "THU%c%02d:%02d", lech >= 0 ? '-' : '+', abs(lech) / 60, abs(lech) % 60); setenv("TZ", z, 1); tzset(); [NSTimeZone resetSystemTimeZone]; [NSTimeZone setDefaultTimeZone:[NSTimeZone timeZoneForSecondsFromGMT:lech * 60]];
	NSDateComponents *k = [[NSCalendar currentCalendar] components:NSCalendarUnitHour | NSCalendarUnitMinute | NSCalendarUnitSecond fromDate:[NSDate date]]; L(@"@@@@ GIỜ ĐỊA PHƯƠNG %02ld:%02ld:%02ld (múi giờ %s)", (long)k.hour, (long)k.minute, (long)k.second, z); }
static void kbDem(void) {
	moMay(); struct { int tu, den, gio; BOOL hien; } ca[] = { {23, 6, 23, NO}, {23, 6, 2, NO}, {23, 6, 5, NO}, {23, 6, 6, YES}, {23, 6, 22, YES}, {1, 5, 3, NO}, {1, 5, 5, YES}, {1, 5, 0, YES}, {7, 7, 7, YES} };
	for (int i = 0; i < 9; i++) { int g = ca[i].gio; chinh(^{ datGio(g, 30); }); caiDat(cung(@{@"nightOff": @1, @"nightFrom": @(ca[i].tu), @"nightTo": @(ca[i].den)})); chinh(^{ nutNguon(); }); cho(4); BOOL hien = state() == 2 && nenSang(), tat = state() == 0 && nenToi(); KT(ca[i].hien ? hien : tat, @"giờ đêm %d-%d, lúc %d giờ 30: AOD %@ (trạng thái %ld, tấm nền %.3f%@)", ca[i].tu, ca[i].den, g, hien ? @"hiện" : @"không hiện", (long)state(), realGet(), tamNenNgat ? @" ngắt" : @""); if (!ca[i].hien) KT(!dangGiuNguon, @"  không hiện AOD thì không giữ máy thức (%d)", dangGiuNguon); moMay(); }
	chinh(^{ datGio(3, 30); }); caiDat(cung(@{@"nightOff": @0, @"nightFrom": @1, @"nightTo": @5})); khoa(YES); cho(1); KT(state() == 2 && nenSang(), @"tắt mục giờ đêm: AOD vẫn hiện lúc 3 giờ 30"); moMay();
	chinh(^{ datGio(22, 58); }); caiDat(cung(@{@"nightOff": @1, @"nightFrom": @23, @"nightTo": @6})); khoa(YES); double b = now(); double d = choNen(200, ^(float f) { return nenToi(); }); __block NSString *l = nil; chinh(^{ NSDateComponents *k = [[NSCalendar currentCalendar] components:NSCalendarUnitHour | NSCalendarUnitMinute | NSCalendarUnitSecond fromDate:[NSDate date]]; l = [NSString stringWithFormat:@"%02ld:%02ld:%02ld", (long)k.hour, (long)k.minute, (long)k.second]; });
	KT(d > 0 && [l hasPrefix:@"23:00"], @"AOD đang hiện lúc 22:58 tự tắt lúc %@ (sau %.0f giây)", l, now() - b); cho(2); KT(state() == 0 && !dangGiuNguon, @"sau khi tự tắt: trạng thái %ld, giữ nguồn=%d", (long)state(), dangGiuNguon); chinh(^{ nutNguon(); }); cho(3); KT(screenOn() && realGet() > 0.9, @"mở máy trong giờ đêm: tấm nền %.3f", realGet()); chinh(^{ shot(@"dem-mo-may"); });
	chinh(^{ unsetenv("TZ"); tzset(); [NSTimeZone resetSystemTimeZone]; [NSTimeZone setDefaultTimeZone:[NSTimeZone systemTimeZone]]; }); caiDat(@{MACDINH}); report(@"nhatky-dem.txt"); }

// ---- Phiên AOD dài hơn 10 phút: số liệu ghi lại, dòng "AOD gần nhất" trong Cài đặt, và tiêu thụ đo trong cả phiên
static void kbPhien(void) {
	moMay(); caiDat(cung(@{@"lastSession": [NSNull null]})); chinh(^{ datPin(0.80, 1); }); dungLuongPin = 2000; yen(120); khoa(YES); cho(8); choDenGiay(8); Mau *a = layMau(NO); cho(300); chinh(^{ datPin(0.78, 1); }); cho(300); Mau *b = layMau(YES); inMau(@"AOD hiện, 10 phút", a, b); dungLuongPin = 1969; chinh(^{ datPin(0.76, 1); shot(@"phien-aod"); }); cho(3);
	chinh(^{ nutNguon(); }); double t = now(); id l = nil; while (now() - t < 15 && !(l = giaTri(@"lastSession"))) usleep(100000); L(@"lastSession sau %.1f giây: %@", now() - t, l); KT([l isKindOfClass:[NSString class]] && [l containsString:@"10 phút"] && [l containsString:@"4%"], @"dòng AOD gần nhất: \"%@\" (cần 10 phút, hao 4%%, 31 mAh trong 10 phút)", l); cho(3); report(@"nhatky-phien.txt"); }

// ---- Những lúc AOD không được hiện: máy phải nghỉ thật, không lặp lệnh ngắt tấm nền, và lần khóa sau AOD vẫn hiện
static int lanGoi(NSString *ham) { @synchronized(dem) { return dem[ham].intValue; } }
static void nghiThat(NSString *khi, double giay) { TienTrinh a, b; docTienTrinh(getpid(), &a); int g = lanGoi(@"screenTurnedOff"), n = soLanNgat; cho(giay); docTienTrinh(getpid(), &b); g = lanGoi(@"screenTurnedOff") - g; n = soLanNgat - n; double cpu = (b.cpu - a.cpu) / 1e6 / giay / 10, ram = ((double)b.ram - (double)a.ram) / 1048576;
	KT(g < 20 && n < 20 && cpu < 6, @"%@: trong %.0f giây screenTurnedOff chạy %d lần, lệnh ngắt tấm nền %d lần, SpringBoard dùng %.2f%% CPU, RAM %+.1f MB", khi, giay, g, n, cpu, ram); KT(state() == 0 && nenToi() && !dangGiuNguon, @"  %@: màn hình tối hẳn, máy được ngủ (AOD=%ld tấm nền %.3f giữ nguồn=%d)", khi, (long)state(), realGet(), dangGiuNguon); }
static void hienLai(NSString *khi) { moMay(); caiDat(cung(@{})); chinh(^{ datPin(0.8, 1); }); double d = khoa(YES); cho(2); KT(d >= 0 && state() == 2 && nenSang() && fabsf(realGet() - 0.12f) < 0.03f, @"  sau đó (%@) lần khóa kế tiếp AOD hiện bình thường: %.2f giây, tấm nền %.3f", khi, d, realGet()); moMay(); KT(screenOn() && realGet() > 0.9, @"  mở máy sáng bình thường: %.3f", realGet()); }
static void kbNghi(void) {
	moMay(); caiDat(cung(@{})); yen(60); caiDat(@{@"enabled": @0}); chinh(^{ nutNguon(); }); cho(3); nghiThat(@"tắt trong Cài đặt", 65); hienLai(@"bật lại trong Cài đặt");
	caiDat(cung(@{@"duration": @15})); khoa(YES); double b = now(); double d = choNen(40, ^(float f) { return nenToi(); }); KT(d > 10 && d < 20, @"thời lượng 15 giây: tối sau %.1f giây", now() - b); cho(1.5); nghiThat(@"hết thời lượng", 40); hienLai(@"sau khi hết thời lượng");
	__block int h = 0; chinh(^{ h = (int)[[NSCalendar currentCalendar] component:NSCalendarUnitHour fromDate:[NSDate date]]; }); caiDat(cung(@{@"nightOff": @1, @"nightFrom": @(h), @"nightTo": @((h + 2) % 24)})); chinh(^{ nutNguon(); }); cho(3); nghiThat(@"giờ nghỉ đêm", 65); hienLai(@"hết giờ nghỉ đêm");
	chinh(^{ datPin(0.15, 1); }); chinh(^{ nutNguon(); }); cho(3); nghiThat(@"pin 15%", 40); chinh(^{ datPin(0.15, 2); }); cho(2); L(@"cắm sạc khi pin 15%%, màn hình đang tắt: AOD=%ld tấm nền %.3f", (long)state(), realGet()); hienLai(@"pin đầy lại");
	khoa(YES); cho(3); chinh(^{ datPin(0.15, 1); }); d = choNen(6, ^(float f) { return nenToi(); }); KT(d >= 0, @"pin tụt dưới 20%% khi AOD đang hiện: tối sau %.2f giây", d); cho(2); nghiThat(@"pin yếu giữa phiên", 30); hienLai(@"pin đầy lại lần hai");
	khoa(YES); cho(2); caiDat(@{@"enabled": @0}); cho(2); nghiThat(@"tắt trong Cài đặt khi AOD đang hiện", 30); hienLai(@"bật lại lần hai"); report(@"nhatky-nghi.txt"); }

// ---- Bấm nút dồn dập, đổi túi quần, sạc, thông báo ngẫu nhiên; sau đó máy phải về đúng nếp
static void kiemTraCuoi(NSString *khi) { cho(5); __block BOOL on = NO; chinh(^{ on = screenOn(); if (!on) nutNguon(); }); cho(3.5);
	chinh(^{ int n = 0, m = 0; for (UIWindow *w in allWindows()) if ([w isKindOfClass:objc_getClass("AODWindow")]) n++; UIViewController *c = msg(shared("SBLockScreenManager"), "coverSheetViewController"); for (NSString *k in c.viewIfLoaded.window.layer.animationKeys) if ([k hasPrefix:@"aodx"]) m++; double cap = c.viewIfLoaded.window.windowLevel;
		KT(screenOn() && state() == 0 && realGet() > 0.9 && !tamNenNgat && n == 0 && m == 0 && cap < 90000 && !dangGiuNguon, @"%@: máy sáng bình thường (bật=%d AOD=%ld tấm nền=%.3f%@, cửa sổ đen còn lại=%d, hiệu ứng còn lại=%d, mức cửa sổ khóa=%.0f, giữ nguồn=%d)", khi, screenOn(), (long)state(), realGet(), tamNenNgat ? @" NGẮT" : @"", n, m, cap, dangGiuNguon); });
	chinh(^{ nutNguon(); }); cho(6); KT(state() == 2 && nenSang() && fabsf(realGet() - 0.12f) < 0.03f, @"%@: khóa lại thì AOD hiện (AOD=%ld tấm nền=%.3f)", khi, (long)state(), realGet()); }
static void kbBao(void) {
	int hat = atoi(getenv("AODX_HAT") ?: "1"); moMay(); caiDat(cung(@{@"saver": @(coGiaLap(@"tkpin"))})); yen(60); srandom(hat); chupLoat = NO;
	for (int dot = 0; dot < 4; dot++) { int n = 25 + random() % 15; L(@"đợt %d: %d thao tác", dot, n); for (int i = 0; i < n; i++) { int k = random() % 12; double nghi = (random() % 100) < 60 ? 0.05 + (random() % 60) / 100.0 : 0.5 + (random() % 250) / 100.0; __block NSString *v = nil;
			chinh(^{ if (k < 6) { v = @"nguồn"; nutNguon(); } else if (k < 8) { v = @"home"; nutHome(); } else if (k == 8 && coGiaLap(@"tui")) { int x = random() % 4; v = [NSString stringWithFormat:@"túi %d", x]; datTui(x); } else if (k == 9 && coGiaLap(@"pin")) { int x = 1 + random() % 2; v = [NSString stringWithFormat:@"sạc %d", x]; datPin(0.8, x); } else if (k == 10) { v = @"mở khóa"; if (screenOn()) unlock(); } else v = @"chờ"; });
			L(@"  %@, nghỉ %.2f", v, nghi); cho(nghi); }
		chinh(^{ if (coGiaLap(@"tui")) datTui(0); if (coGiaLap(@"pin")) datPin(0.8, 1); }); kiemTraCuoi([NSString stringWithFormat:@"sau đợt bấm nút %d", dot]); if (coGiaLap(@"tkpin")) { chinh(^{ nutNguon(); }); cho(3); KT(!tkBat(), @"  Chế độ nguồn điện thấp đã trả lại (đang bật=%d)", tkBat()); } moMay(); }
	chupLoat = YES; report(@"nhatky-bao.txt"); }

// ---- Rò bộ nhớ: khóa rồi mở nhiều lần, xem RAM và nhờ công cụ leaks/heap của macOS
static double ramMB(void) { TienTrinh t; return docTienTrinh(getpid(), &t) ? t.ram / 1048576.0 : 0; }
static void kbRo(void) { chupLoat = NO; moMay(); caiDat(@{MACDINH}); yen(60); for (int i = 0; i < 5; i++) { khoa(YES); cho(1.6); chinh(^{ nutNguon(); }); cho(1.6); } cho(3); double r0 = ramMB(); L(@"RAM lúc đầu %.1f MB", r0); nho(@"nho_heap truoc", 120);
	for (int v = 0; v < 4; v++) { for (int i = 0; i < 12; i++) { khoa(YES); cho(1.6); chinh(^{ nutNguon(); }); cho(1.6); } cho(3); L(@"RAM sau %d lần khóa và mở: %.1f MB (+%.1f)", (v + 1) * 12, ramMB(), ramMB() - r0); } nho(@"nho_heap sau", 120); chupLoat = YES; report(@"nhatky-ro.txt"); }

static NSDictionary *kichBanThem(void) { BOOL sau = [[NSFileManager defaultManager] fileExistsAtPath:[dir stringByAppendingPathComponent:@"respring"]]; if (sau) return @{@"tietkiem": ^{ }, @"respring": ^{ }, @"saurespring": ^{ kbSauRespring(); }};
	return @{@"tui": ^{ kbTui(); }, @"tiemcan": ^{ kbTiemCan(); }, @"tietkiem": ^{ kbTietKiem(); }, @"respring": ^{ kbRespring(); }, @"saurespring": ^{ }, @"dem": ^{ kbDem(); }, @"phien": ^{ kbPhien(); }, @"nghi": ^{ kbNghi(); }, @"bao": ^{ kbBao(); }, @"ro": ^{ kbRo(); }}; }
