# Lock Recorder

Quay màn hình không dừng khi khóa máy, quay được cả màn hình khóa và Always-On Display. Cho iOS 15 và 16, có bản RootHide và rootless.

Tác giả: **Law**. Made with Claude.

- Cài từ nguồn Sileo https://lam1209.github.io/Always-On-Screen/, tìm **Lock Recorder**, rồi respring.
- Bắt đầu quay trong **Cài đặt → Lock Recorder**, hoặc bằng nút trong Trung tâm điều khiển (cần CCSupport). Chạm vào chấm đỏ để dừng. Video tự vào Ảnh.

## Cách làm

- Bộ quay chạy trong SpringBoard: chụp màn hình bằng `CARenderServerRenderDisplay`, ghi H.264 bằng `AVAssetWriter` trên một hàng đợi riêng (`LRCapture.m`). Màn hình đứng yên thì dùng lại hình vừa chụp.
- Chấm đỏ có số giây luôn hiện lúc đang quay và không tắt đi được. Nó chỉ bị bỏ khỏi video nhờ `disableUpdateMask`.
- Video đang quay nằm ở `/var/mobile/Media/LockRecorder`, lưu vào Ảnh xong thì xóa. Respring giữa chừng thì phần đã quay được lưu sau khi máy chạy lại.
- Mới thử trong iOS Simulator của Apple (iOS 16.4), chưa chạy trên máy thật và chưa thử trên iOS 15.
