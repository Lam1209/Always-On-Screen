# Always X

Mã nguồn tweak **AOD X**: Always-On Display cho iPhone X (OLED, A11) trên iOS 16, bản RootHide.

Có hai kiểu, chọn trong **Cài đặt → AOD X**:

- **Giống Apple** (mặc định): khi khóa máy, hình nền zoom nhẹ rồi chìm vào đen, còn đồng hồ và widget thật của màn hình khóa được giữ nguyên. Đồng hồ do tweak khác vẽ, như Liquid (Gl)ass, cũng được giữ.
- **Tối giản**: đồng hồ mảnh, ngày và phần trăm pin trên nền đen.

Chạm để đánh thức, nút nguồn, Face ID và mật khẩu vẫn là cơ chế gốc của iOS.

## Cài đặt

Cần có: Dopamine bản RootHide đang jailbreak, **ElleKit** và **PreferenceLoader** cài từ Sileo. Hãy gỡ các tweak AOD khác (NativeAOD, ForceAOD, SimpleAOD...) trước khi dùng. Nếu NativeAOD hoặc ForceAOD vẫn đang bật AOD gốc của Apple, tweak này tự nhường và không hiện gì.

1. Mở **Releases** của repo này, tải file `.deb` mới nhất về ứng dụng Tệp.
2. Trong Tệp, giữ vào file `.deb` → **Chia sẻ** → chọn **Sileo** → cài → **Respring**.
3. Vào **Cài đặt → AOD X** để chỉnh.
4. Vào **Cài đặt → Trợ năng → Cảm ứng** và bật **Chạm để đánh thức**.

## Tự build trên GitHub, chỉ dùng iPhone

Mỗi lần sửa một file rồi bấm **Commit changes**, GitHub tự build lại. Không cần máy tính.

1. Mở repo bằng Safari, đăng nhập GitHub.
2. Chọn file cần sửa (ví dụ `Tweak.x`) → biểu tượng bút chì → sửa → **Commit changes**.
3. Vào thẻ **Actions**, đợi lần chạy mới nhất có dấu tích xanh (vài phút).
4. Vào **Releases**, tải file `.deb` của lần build đó rồi cài như trên.

Muốn build lại mà không sửa gì: **Actions → Build AOD X → Run workflow**.
Không thấy nút: bấm **aA** cạnh thanh địa chỉ → **Yêu cầu trang web cho máy tính**.

### Dựng lại từ một repo trống

1. Tạo repo mới, tích **Add a README file**.
2. Mở `https://github.com/TÊN-BẠN/TÊN-REPO/upload/main`, tải lên `AODX-source.zip` rồi bấm **Commit changes**.
3. Mở `https://github.com/TÊN-BẠN/TÊN-REPO/new/main?filename=.github/workflows/build.yml`, dán nội dung file `build.yml` rồi bấm **Commit changes**. GitHub tự giải nén và build.

## Cấu trúc

```
Makefile                     cấu hình build, THEOS_PACKAGE_SCHEME = roothide
control                      thông tin gói .deb
AOD.plist                    chỉ nạp vào com.apple.springboard
Tweak.x                      toàn bộ phần AOD
Prefs/                       mục AOD X trong ứng dụng Cài đặt
  Makefile, Info.plist, Root.plist, entry.plist
  AODRootListController.h/.m
  icon*.png
.github/workflows/build.yml  tự build và đưa .deb lên Releases
```

## Khi có sự cố

- **SpringBoard khởi động lại và báo Safe Mode:** tweak đang được tắt tạm. Mở Sileo, gỡ **AOD X**, rồi respring.
- **Không vào được màn hình chính:** respring trong lúc giữ nút **Tăng âm lượng** để vào Safe Mode, rồi gỡ như trên.
- **Vẫn không được:** khởi động lại máy. Máy trở về trạng thái chưa jailbreak, không tweak nào chạy. Mở Dopamine, tắt **Tweak Injection**, jailbreak lại rồi gỡ AOD X.
- **AOD không hiện hoặc chạy sai:** khóa máy cho lỗi xảy ra, mở lại, vào **Cài đặt → AOD X → Sao chép nhật ký chẩn đoán** rồi dán ra ghi chú.

## Bản 2 hoạt động thế nào

1. iOS báo sắp tắt màn hình. Tweak giữ tấm nền sáng ở mức AOD thay vì để nó tối hẳn, nên không có nhịp tối nào.
2. Một cửa sổ đen hiện dần ngay phía sau cửa sổ màn hình khóa thật. Mọi nhánh giao diện không chứa đồng hồ hay widget được làm mờ về 0.
3. Phần ẩn/hiện dùng animation đè lên, không sửa thuộc tính của iOS. Khi mở máy chỉ cần gỡ ra là màn hình khóa về đúng như cũ.
4. Với iOS, màn hình vẫn đang "tắt", nên khóa máy, Face ID và chạm để đánh thức không bị đụng tới.

## Cần biết

- Kiểu Giống Apple: widget giữ nội dung lúc khóa máy và cập nhật lại khi mở màn hình. Thông báo và trình phát nhạc bị ẩn; bật **Hiện cả thông báo và nhạc** nếu muốn giữ.
- Độ sáng AOD tính theo phần trăm độ sáng hiện tại của máy, có mức sàn để ban đêm vẫn đọc được. Mặc định 12%; muốn dịu như AOD gốc của Apple thì kéo xuống khoảng 4%.
- iPhone X không có tấm nền tần số quét 1 Hz như các máy có AOD của Apple, nên AOD tốn pin hơn các máy đó.
- Trong túi quá 1 phút, máy được ngủ hẳn để đỡ tốn pin. Lấy máy ra, AOD hiện lại ở lần máy thức kế tiếp.
- Tweak không lưu file nào và không dùng đường dẫn cố định. Nhật ký chỉ nằm trong RAM.
