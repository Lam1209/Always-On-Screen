# Short Date

Ngày trên màn hình khóa viết ngắn như iOS 26: "Saturday, September 20" thành **"Sat Sep 20"**, "Thứ Bảy, 20 tháng 9" thành **"Th 7, 20 thg 9"**. Cho iOS 15 và 16, có bản RootHide và rootless.

Tác giả: **Law**. Made with Claude.

- Cài từ nguồn Sileo https://lam1209.github.io/Always-On-Screen/, tìm **Short Date**, rồi respring.
- Chỉnh trong **Cài đặt → Short Date**: bật/tắt, và chọn ngôn ngữ của ngày (theo máy, tiếng Việt, tiếng Anh).

## Cách làm

- iOS 16: `CSProminentSubtitleDateView` hỏi chuỗi ngày qua `_dateString`. iOS 15: `SBFLockScreenDateSubtitleDateView` nhận chuỗi qua `setString:`. Tweak thay đúng chuỗi đó, không đụng tới phông, màu, vị trí hay lịch âm.
- Mẫu ngày là `EEE MMM d` theo ngôn ngữ và vùng của máy, rồi bỏ những dấu mà iOS 26.2 bỏ (bảng trong `SDDate.h`).
- Mới thử trong iOS Simulator của Apple (iOS 16.4 và 15.5), chưa chạy trên máy thật.
