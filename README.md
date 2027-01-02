# Always On Screen

> **Đã chuyển nhà.** Mã nguồn và bản mới của Always On Screen, Short Date và Lock Recorder nằm ở [Lam1209/lam1209.github.io](https://github.com/Lam1209/lam1209.github.io). Nguồn Sileo mới: **https://lam1209.github.io**. Mã ở repo này dừng ở Always On Screen 2.6.0, Short Date 1.0.0 và Lock Recorder 1.0.0.

Mã nguồn tweak **Always On Screen**: Always-On Display cho iPhone trên iOS 15 và 16, kể cả máy có nút Home. Có hai bản: **RootHide** và **rootless**.

Tác giả: **Law**. Made with Claude.

*English: see [below](#english).*

Repo này còn có hai tweak riêng, chung một nguồn Sileo, cài cái nào tùy bạn:

- **[Short Date](ShortDate)**: viết ngắn ngày trên màn hình khóa như iOS 26.
- **[Lock Recorder](LockRecorder)**: quay màn hình không dừng khi khóa máy, quay được cả AOD.

Có hai kiểu, chọn trong **Cài đặt → Always On Screen**:

- **Giống Apple** (mặc định): khi khóa máy, hình nền chìm vào đen, còn đồng hồ, ngày và widget thật của màn hình khóa lùi rất nhẹ và ở lại. Khóa từ Màn hình chính thì biểu tượng vừa mất là đồng hồ hiện ngay rồi chìm dần xuống. Trong Cài đặt có thể cho hình nền ở lại thay cho nền đen, với thanh chỉnh độ mờ và độ sáng riêng, hoặc cho hình nền lùi nhẹ cùng đồng hồ và widget rồi zoom về cỡ ban đầu lúc mở máy. Đồng hồ do tweak khác vẽ, như Liquid (Gl)ass, cũng được giữ.
- **Tối giản**: đồng hồ mảnh, ngày và phần trăm pin trên nền đen.

Nút nguồn, nút Home, Face ID, Touch ID, mật khẩu và chạm để đánh thức vẫn là cơ chế gốc của iOS.

## Cài đặt

Cần có: iOS 15 hoặc 16 đang jailbreak, **ElleKit** và **PreferenceLoader** cài từ Sileo.

Cách dễ nhất là thêm repo vào Sileo, sau này có bản mới Sileo tự báo:

1. Mở https://lam1209.github.io/Always-On-Screen/ trên iPhone, bấm **Thêm repo vào Sileo**. Hoặc trong Sileo, chọn **Nguồn**, bấm dấu **+** rồi dán địa chỉ đó.
2. Tìm **Always On Screen** trong Sileo → cài → **Respring**.
3. Vào **Cài đặt → Always On Screen** để chỉnh.

Nguồn cũ `lam1209.github.io/Always-X` không dùng được nữa: xóa nó trong Sileo rồi thêm https://lam1209.github.io/Always-On-Screen/. Cài đặt giữ nguyên.

Hoặc cài bằng file:

1. Mở **Releases** của repo này và tải đúng một file về ứng dụng Tệp:
   - `Always-On-Screen_..._RootHide.deb`: Dopamine bản RootHide.
   - `Always-On-Screen_..._Rootless.deb`: Dopamine, palera1n rootless.
2. Trong Tệp, giữ vào file `.deb` → **Chia sẻ** → chọn **Sileo** → cài → **Respring**.
3. Vào **Cài đặt → Always On Screen** để chỉnh.
4. Máy có Face ID: vào **Cài đặt → Trợ năng → Cảm ứng** và bật **Chạm để đánh thức**. Máy có nút Home không có tính năng này, bấm nút Home hoặc nút nguồn để mở.

Không dùng chung với tweak AOD khác. Sileo sẽ đề nghị gỡ NativeAOD và ForceAOD khi cài; các tweak như SimpleAOD thì bạn tự gỡ. Nếu AOD gốc của Apple vẫn đang bật, tweak tự nhường và không hiện gì.

## Nút trong Trung tâm điều khiển

Nút bật/tắt AOD, dùng chung công tắc với trang Cài đặt. iOS không tự nạp nút của bên thứ ba nên cần CCSupport:

1. Cài **CCSupport** trong Sileo. RootHide: có trong nguồn `roothide.github.io`. Rootless: nguồn của opa334.
2. Respring, rồi vào **Cài đặt → Trung tâm điều khiển** và thêm **Always On Screen**.

Không có CCSupport thì tweak vẫn chạy bình thường, chỉ không có nút.

## Máy nào dùng được

| Máy | iOS | Tình trạng |
| --- | --- | --- |
| iPhone X | 16.7.16, RootHide | đã chạy thật |
| Máy khác trên iOS 16 | 16.x | chung mã với iPhone X, chưa ai thử |
| Máy trên iOS 15, gồm iPhone 6s, SE, 7, 8 có nút Home | 15.x | mới thử trong iOS Simulator của Apple (iPhone 8, iOS 15.5), chưa ai thử trên máy thật |

- **Màn hình LCD** (iPhone 6s, SE, 7, 8, XR, 11): cả tấm nền phải sáng khi AOD hiện, nên nền đen hơi ánh xám và tốn pin hơn máy OLED. Nên kéo **Độ sáng AOD** xuống thấp hoặc đặt thời lượng.
- iOS 15 không có widget trên màn hình khóa, nên AOD chỉ có đồng hồ và ngày, cộng thông báo và nhạc nếu bật.
- palera1n kiểu rootful chưa có gói riêng.
- iPhone 14 Pro và 14 Pro Max đã có sẵn AOD nên không cần tweak này.

## Tiết kiệm pin

Màn hình còn sáng thì máy không ngủ sâu được, nên AOD luôn tốn pin hơn tắt hẳn màn hình. Tweak cố để chip được nghỉ nhiều nhất trong lúc đó:

- Đổi giờ và dịch pixel làm chung một lần mỗi phút. Riêng khi **Dịch chuyển mỗi** đặt 30 giây thì chip phải thức thêm.
- Pocket Mode chờ iOS báo máy bị che, không tự đo mỗi giây. Máy nào iOS không báo được thì dùng cảm biến tiệm cận, và 4 giây một lần xem máy có úp mặt không.
- Đang phát nhạc thì thời gian bài hát vẽ lại mỗi giây một lần.

Trong **Cài đặt → Always On Screen**, mục **Tiết kiệm pin** có:

- **Nguồn điện thấp khi có AOD**: AOD hiện được 1 phút thì Chế độ nguồn điện thấp của iOS tự bật, mở máy hoặc cắm sạc thì trả lại như cũ. Trong lúc đó, iPhone tạm ngừng tìm nạp email và làm mới ứng dụng trong nền, “Hey Siri” có thể không nghe và đồng hồ AOD có thể tối hơn một chút. Bạn đã tự bật chế độ này từ trước thì tweak không đụng tới.
- **Tắt AOD ban đêm**: trong khung giờ đã chọn, khóa máy thì màn hình tắt hẳn như bình thường. Mặc định từ 23 giờ đến 6 giờ.
- **AOD gần nhất**: thời lượng và số pin hao của lần AOD gần nhất, tính khi AOD hiện từ 10 phút trở lên và máy không sạc. Đó là số hao của cả máy, không riêng AOD.

Kéo **Độ sáng AOD** xuống thấp hoặc giảm **Thời gian hiện AOD** cũng đỡ tốn pin. Phần tiết kiệm pin của bản 2.4.0 chưa được đo trên máy thật, nên ở đây không ghi con số nào.

**Vì sao tweak không tắt bớt nhân của chip?** iOS tự ngắt điện những nhân đang rảnh, nên tắt nhân bằng tay gần như không tiết kiệm thêm. Muốn làm việc đó phải can thiệp vào kernel của iOS, sai một chút là treo máy. Chế độ nguồn điện thấp là cách an toàn hơn: iOS tự giảm tốc độ chip và bớt việc chạy nền.

## Tự build trên GitHub, chỉ dùng iPhone

Mỗi lần sửa một file rồi bấm **Commit changes**, GitHub tự build lại. Không cần máy tính.

1. Mở repo bằng Safari, đăng nhập GitHub.
2. Chọn file cần sửa (ví dụ `Tweak.x`) → biểu tượng bút chì → sửa → **Commit changes**.
3. Vào thẻ **Actions**, đợi lần chạy mới nhất có dấu tích xanh (vài phút).
4. Vào **Releases**, tải file `.deb` của lần build đó rồi cài như trên.

Sửa trên nhánh khác `main` thì GitHub chỉ build thử, không đưa lên Releases.

Muốn build lại mà không sửa gì: **Actions → Build Always On Screen → Run workflow**.
Không thấy nút: bấm **aA** cạnh thanh địa chỉ → **Yêu cầu trang web cho máy tính**.

### Dựng lại từ một repo trống

1. Tạo repo mới, tích **Add a README file**.
2. Tải mã nguồn: https://github.com/Lam1209/Always-On-Screen/archive/refs/heads/main.zip rồi mở `https://github.com/TÊN-BẠN/TÊN-REPO/upload/main`, tải file `.zip` đó lên và bấm **Commit changes**.
3. Mở `https://github.com/TÊN-BẠN/TÊN-REPO/new/main?filename=.github/workflows/build.yml`, dán nội dung file `build.yml` rồi bấm **Commit changes**. GitHub tự giải nén và build.

## Cấu trúc

```
Makefile                     cấu hình build; mặc định là RootHide, thêm THEOS_PACKAGE_SCHEME=rootless cho bản kia
control                      thông tin gói .deb và số phiên bản
AOD.plist                    chỉ nạp vào com.apple.springboard
Tweak.x                      toàn bộ phần AOD
Prefs/                       mục Always On Screen trong ứng dụng Cài đặt
  Makefile, Info.plist, Root.plist, entry.plist
  AODRootListController.h/.m
  icon*.png
Toggle/                      nút bật/tắt trong Trung tâm điều khiển (cần CCSupport)
CHANGELOG.md                 thay đổi của từng bản, hiện trong Sileo
repo/                        repo Sileo: build.py dựng trang, index.html, phần mô tả, biểu tượng
.github/workflows/build.yml  tự build hai bản trên macOS và đưa lên Releases
.github/workflows/sileo.yml  đưa bản phát hành mới nhất lên repo Sileo
```

## Khi có sự cố

- **SpringBoard khởi động lại và báo Safe Mode:** tweak đang được tắt tạm. Mở Sileo, gỡ **Always On Screen**, rồi respring.
- **Không vào được màn hình chính:** respring trong lúc giữ nút **Tăng âm lượng** để vào Safe Mode, rồi gỡ như trên.
- **Vẫn không được:** khởi động lại máy. Máy trở về trạng thái chưa jailbreak, không tweak nào chạy. Mở Dopamine, tắt **Tweak Injection**, jailbreak lại rồi gỡ Always On Screen.
- **AOD không hiện hoặc chạy sai:** khóa máy cho lỗi xảy ra, mở lại, vào **Cài đặt → Always On Screen → Xuất nhật ký chẩn đoán (.txt)** rồi lưu hoặc gửi file đó. Nhật ký chỉ có thời điểm, trạng thái và tên lớp giao diện, không có nội dung thông báo.

## Tweak hoạt động thế nào

1. iOS báo sắp tắt màn hình. Tweak giữ tấm nền sáng ở mức AOD thay vì để nó tối hẳn, nên không có nhịp tối nào.
2. Một cửa sổ đen hiện dần ngay phía sau cửa sổ màn hình khóa thật. Mọi nhánh giao diện không chứa đồng hồ hay widget được làm mờ về 0.
3. Hàng widget được giữ nguyên cả khung hiệu ứng của nó, và iOS được báo là màn hình vẫn bật để không gỡ nội dung widget.
4. Phần ẩn/hiện và phóng dùng animation đè lên, không sửa thuộc tính của iOS. Khi mở máy chỉ cần gỡ ra là màn hình khóa về đúng như cũ.
5. Với iOS, màn hình vẫn đang "tắt", nên khóa máy, Face ID, Touch ID và chạm để đánh thức không bị đụng tới.
6. Khóa từ Màn hình chính: bình thường iOS tắt hẳn màn hình rồi mới khóa máy và dựng màn hình khóa. Trên iOS 16, tweak nhờ chính bộ điều phối của iOS khóa máy sớm hơn, đúng bước mà AOD gốc của Apple dùng. Trên iOS 15, quãng tắt màn hình được rút từ 0,185 giây xuống 0,08 giây.
7. iOS 15 ngắt tấm nền bằng một hàm C, nên riêng iOS 15 cần hook hàm `BKSDisplayServicesSetScreenBlanked`. Nếu không hook được, AOD vẫn hiện nhưng có một nhịp tối khi khóa máy.

## Cần biết

- Kiểu Giống Apple: widget vẫn hoạt động như khi màn hình khóa đang sáng. Thông báo và trình phát nhạc bị ẩn; bật **Hiện cả thông báo và nhạc** nếu muốn giữ.
- Độ sáng AOD tính theo phần trăm độ sáng hiện tại của máy, có mức sàn để ban đêm vẫn đọc được. Mặc định 12%; muốn dịu như AOD gốc của Apple thì kéo xuống khoảng 4%.
- Các máy này không có tấm nền tần số quét 1 Hz như máy có AOD của Apple, nên AOD tốn pin hơn các máy đó.
- Trong túi quá 1 phút, máy được ngủ hẳn để đỡ tốn pin. Lấy máy ra, AOD hiện lại ở lần máy thức kế tiếp.
- Tweak không dùng đường dẫn cố định. Nhật ký chỉ nằm trong RAM, và chỉ được ghi ra file `.txt` tạm khi bạn bấm xuất.

## English

**Always On Screen** is an always-on display tweak for iPhones on iOS 15 and 16, including models with a Home button, for RootHide and rootless jailbreaks. When you lock the phone, the wallpaper fades to black while the real Lock Screen clock, date and widgets step back slightly and stay visible. Optionally, the wallpaper can stay with adjustable blur and brightness, or sink gently together with the clock and zoom back when you wake the phone. A minimal clock style is also included. The buttons, Face ID, Touch ID, tap to wake and the passcode stay stock.

Add https://lam1209.github.io/Always-On-Screen/ to Sileo, or download one `.deb` from **Releases** (`RootHide` or `Rootless`), open it in Sileo, install and respring. Settings are in **Settings → Always On Screen** (in Vietnamese). Requires ElleKit and PreferenceLoader. Do not use it together with NativeAOD, ForceAOD or another always-on tweak.

The old Sileo source `lam1209.github.io/Always-X` no longer works: remove it and add the address above. Your settings are kept.

To save battery, the tweak wakes the chip once a minute to update the clock, and Pocket Mode waits for iOS instead of polling every second. Optional settings turn on iOS Low Power Mode while the display is on, keep the screen off during night hours, and show how much battery the last session used. The battery changes in 2.4.0 have not been measured on a real phone. The tweak does not switch off CPU cores: iOS already cuts power to idle cores, and doing it by hand needs kernel changes that can hang the phone.

Tested on an iPhone X running iOS 16.7.16 with RootHide. iOS 15 has only been tested in Apple's iOS Simulator (iPhone 8, iOS 15.5), not on a real device. The rootless package and the arm64e slice (iPhone XS and later) build from the same source but have not been tested on a device yet. On LCD iPhones the whole backlight stays on, so black looks slightly gray and battery use is higher.
