# Always X

Mã nguồn tweak **AOD X**: Always-On Display cho iPhone màn hình OLED trên iOS 16. Có hai bản: **RootHide** và **rootless**.

Tác giả: **Law**. Made with Claude.

*English: see [below](#english).*

Có hai kiểu, chọn trong **Cài đặt → AOD X**:

- **Giống Apple** (mặc định): khi khóa máy, hình nền chìm vào đen, còn đồng hồ, ngày và widget thật của màn hình khóa lùi rất nhẹ và ở lại. Khóa từ Màn hình chính thì mọi thứ mờ đi, đồng hồ hiện lên sáng rõ, rồi mới dịu xuống mức AOD. Đồng hồ do tweak khác vẽ, như Liquid (Gl)ass, cũng được giữ.
- **Tối giản**: đồng hồ mảnh, ngày và phần trăm pin trên nền đen.

Chạm để đánh thức, nút nguồn, Face ID và mật khẩu vẫn là cơ chế gốc của iOS.

## Cài đặt

Cần có: iOS 16 đang jailbreak, **ElleKit** và **PreferenceLoader** cài từ Sileo.

Cách dễ nhất là thêm repo vào Sileo, sau này có bản mới Sileo tự báo:

1. Mở https://lam1209.github.io/Always-X/ trên iPhone, bấm **Thêm repo vào Sileo**. Hoặc trong Sileo, chọn **Nguồn**, bấm dấu **+** rồi dán địa chỉ đó.
2. Tìm **AOD X** trong Sileo → cài → **Respring**.
3. Vào **Cài đặt → AOD X** để chỉnh.

Hoặc cài bằng file:

1. Mở **Releases** của repo này và tải đúng một file về ứng dụng Tệp:
   - `AOD-X_..._RootHide.deb`: Dopamine bản RootHide.
   - `AOD-X_..._Rootless.deb`: Dopamine, palera1n rootless.
2. Trong Tệp, giữ vào file `.deb` → **Chia sẻ** → chọn **Sileo** → cài → **Respring**.
3. Vào **Cài đặt → AOD X** để chỉnh.
4. Vào **Cài đặt → Trợ năng → Cảm ứng** và bật **Chạm để đánh thức**.

Không dùng chung với tweak AOD khác. Sileo sẽ đề nghị gỡ NativeAOD và ForceAOD khi cài; các tweak như SimpleAOD thì bạn tự gỡ. Nếu AOD gốc của Apple vẫn đang bật, AOD X tự nhường và không hiện gì.

**Đã chạy thật trên:** iPhone X, iOS 16.7.16, RootHide. Bản rootless và phần cho iPhone XS trở lên được build từ cùng mã nguồn nhưng chưa có ai thử. iPhone 14 Pro đã có sẵn AOD nên không cần tweak này.

## Tự build trên GitHub, chỉ dùng iPhone

Mỗi lần sửa một file rồi bấm **Commit changes**, GitHub tự build lại. Không cần máy tính.

1. Mở repo bằng Safari, đăng nhập GitHub.
2. Chọn file cần sửa (ví dụ `Tweak.x`) → biểu tượng bút chì → sửa → **Commit changes**.
3. Vào thẻ **Actions**, đợi lần chạy mới nhất có dấu tích xanh (vài phút).
4. Vào **Releases**, tải file `.deb` của lần build đó rồi cài như trên.

Sửa trên nhánh khác `main` thì GitHub chỉ build thử, không đưa lên Releases.

Muốn build lại mà không sửa gì: **Actions → Build AOD X → Run workflow**.
Không thấy nút: bấm **aA** cạnh thanh địa chỉ → **Yêu cầu trang web cho máy tính**.

### Dựng lại từ một repo trống

1. Tạo repo mới, tích **Add a README file**.
2. Mở `https://github.com/TÊN-BẠN/TÊN-REPO/upload/main`, tải lên `AODX-source.zip` rồi bấm **Commit changes**.
3. Mở `https://github.com/TÊN-BẠN/TÊN-REPO/new/main?filename=.github/workflows/build.yml`, dán nội dung file `build.yml` rồi bấm **Commit changes**. GitHub tự giải nén và build.

## Cấu trúc

```
Makefile                     cấu hình build; mặc định là RootHide, thêm THEOS_PACKAGE_SCHEME=rootless cho bản kia
control                      thông tin gói .deb và số phiên bản
AOD.plist                    chỉ nạp vào com.apple.springboard
Tweak.x                      toàn bộ phần AOD
Prefs/                       mục AOD X trong ứng dụng Cài đặt
  Makefile, Info.plist, Root.plist, entry.plist
  AODRootListController.h/.m
  icon*.png
CHANGELOG.md                 thay đổi của từng bản, hiện trong Sileo
repo/                        repo Sileo: build.py dựng trang, index.html, phần mô tả, biểu tượng
.github/workflows/build.yml  tự build hai bản trên macOS và đưa lên Releases
.github/workflows/sileo.yml  đưa bản phát hành mới nhất lên repo Sileo
```

## Khi có sự cố

- **SpringBoard khởi động lại và báo Safe Mode:** tweak đang được tắt tạm. Mở Sileo, gỡ **AOD X**, rồi respring.
- **Không vào được màn hình chính:** respring trong lúc giữ nút **Tăng âm lượng** để vào Safe Mode, rồi gỡ như trên.
- **Vẫn không được:** khởi động lại máy. Máy trở về trạng thái chưa jailbreak, không tweak nào chạy. Mở Dopamine, tắt **Tweak Injection**, jailbreak lại rồi gỡ AOD X.
- **AOD không hiện hoặc chạy sai:** khóa máy cho lỗi xảy ra, mở lại, vào **Cài đặt → AOD X → Xuất nhật ký chẩn đoán (.txt)** rồi lưu hoặc gửi file đó. Nhật ký chỉ có thời điểm, trạng thái và tên lớp giao diện, không có nội dung thông báo.

## Bản 2 hoạt động thế nào

1. iOS báo sắp tắt màn hình. Tweak giữ tấm nền sáng ở mức AOD thay vì để nó tối hẳn, nên không có nhịp tối nào.
2. Một cửa sổ đen hiện dần ngay phía sau cửa sổ màn hình khóa thật. Mọi nhánh giao diện không chứa đồng hồ hay widget được làm mờ về 0.
3. Hàng widget được giữ nguyên cả khung hiệu ứng của nó, và iOS được báo là màn hình vẫn bật để không gỡ nội dung widget.
4. Phần ẩn/hiện và phóng dùng animation đè lên, không sửa thuộc tính của iOS. Khi mở máy chỉ cần gỡ ra là màn hình khóa về đúng như cũ.
5. Với iOS, màn hình vẫn đang "tắt", nên khóa máy, Face ID và chạm để đánh thức không bị đụng tới.

## Cần biết

- Kiểu Giống Apple: widget vẫn hoạt động như khi màn hình khóa đang sáng. Thông báo và trình phát nhạc bị ẩn; bật **Hiện cả thông báo và nhạc** nếu muốn giữ.
- Độ sáng AOD tính theo phần trăm độ sáng hiện tại của máy, có mức sàn để ban đêm vẫn đọc được. Mặc định 12%; muốn dịu như AOD gốc của Apple thì kéo xuống khoảng 4%.
- iPhone X không có tấm nền tần số quét 1 Hz như các máy có AOD của Apple, nên AOD tốn pin hơn các máy đó.
- Trong túi quá 1 phút, máy được ngủ hẳn để đỡ tốn pin. Lấy máy ra, AOD hiện lại ở lần máy thức kế tiếp.
- Tweak không dùng đường dẫn cố định. Nhật ký chỉ nằm trong RAM, và chỉ được ghi ra file `.txt` tạm khi bạn bấm xuất.

## English

**AOD X** is an always-on display tweak for OLED iPhones on iOS 16, for RootHide and rootless jailbreaks. When you lock the phone, the wallpaper fades to black while the real Lock Screen clock, date and widgets step back slightly and stay visible. A minimal clock style is also included. Tap to wake, the side button, Face ID and the passcode stay stock.

Add https://lam1209.github.io/Always-X/ to Sileo, or download one `.deb` from **Releases** (`RootHide` or `Rootless`), open it in Sileo, install and respring. Settings are in **Settings → AOD X** (in Vietnamese). Requires ElleKit and PreferenceLoader. Do not use it together with NativeAOD, ForceAOD or another always-on tweak.

Tested on an iPhone X running iOS 16.7.16 with RootHide. The rootless package and the arm64e slice (iPhone XS and later) build from the same source but have not been tested on a device yet.
