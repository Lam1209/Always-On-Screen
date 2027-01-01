# Thay đổi

## 2.6.0
- Thêm nút bật/tắt AOD trong Trung tâm điều khiển. Cần cài CCSupport, rồi vào Cài đặt → Trung tâm điều khiển và thêm Always On Screen. Không có CCSupport thì tweak vẫn chạy như trước, chỉ không có nút.

## 2.5.1
- Làm mờ hình nền: hình nền sáng rõ hơn nhiều, không còn tối như tắt máy. Có thanh chỉnh độ sáng riêng, không phụ thuộc Độ sáng AOD.
- Thêm thanh trượt "Độ mờ" từ nhẹ đến nặng, mặc định mờ nhẹ. Mức nặng nhất cũng bớt nhòe hơn trước.
- Hình nền chìm theo đồng hồ: lúc mở máy, hình nền từ cỡ đang chìm zoom về cỡ ban đầu, cùng nhịp với đồng hồ và widget.

## 2.5.0
- Khóa từ Màn hình chính: đồng hồ chìm chậm hơn, êm hơn.
- Thêm "Làm mờ hình nền" trong Cài đặt: hình nền của màn hình khóa ở lại trong AOD, mờ và tối đi, thay cho nền đen. Có thanh chỉnh độ sáng của hình nền. Cách này tốn pin hơn nền đen.
- Thêm "Hình nền chìm theo đồng hồ": lúc khóa máy, hình nền lùi nhẹ cùng đồng hồ và widget.
- Hai mục này mặc định tắt, dùng cho kiểu Giống Apple.

## 2.4.2
- Khóa từ Màn hình chính: đồng hồ hiện ngay ở mức sáng đầy đủ rồi mới chìm vào đen, không còn quãng đen trước khi đồng hồ hiện.

## 2.4.1
- Sửa lỗi thẻ nhạc trong AOD: từ iOS 16.1 trình phát nhạc màn hình khóa do tiến trình khác vẽ, tắt màn thì mất nội dung — khóa từ Màn hình chính chỉ còn khung trống, khóa từ màn hình khóa thì mất tên ca sĩ và thời gian. Nay giữ thẻ nhạc sống trong lúc AOD.

## 2.4.0
- Đổi tên thành Always On Screen. Cài đè lên bản cũ được, cài đặt giữ nguyên.
- Nguồn Sileo cũ lam1209.github.io/Always-X không dùng được nữa: xóa nó rồi thêm https://lam1209.github.io/Always-On-Screen/.
- Để đỡ tốn pin, chip được nghỉ nhiều hơn khi AOD hiện: đổi giờ và dịch pixel làm chung một lần mỗi phút, Pocket Mode chờ iOS báo chứ không tự đo mỗi giây, thời gian bài hát vẽ lại mỗi giây một lần. Các hiệu ứng giữ nguyên.
- Sửa lỗi hao pin nặng: khóa máy mà AOD không hiện (đã tắt trong Cài đặt, pin dưới 20%, đang có cuộc gọi) thì tweak ra lệnh tắt màn hình liên tục, CPU chạy không nghỉ. Nay chỉ ra lệnh một lần.
- Sửa lỗi hết thời lượng đã chọn mà AOD lại tự hiện lên.
- Thêm mục Tiết kiệm pin trong Cài đặt: bật Chế độ nguồn điện thấp của iOS khi AOD hiện, tắt AOD ban đêm theo khung giờ, xem lần AOD gần nhất hao bao nhiêu pin.

## 2.3.0
- Hỗ trợ iOS 15, kể cả máy có nút Home như iPhone 7 và 8.
- Khóa từ Màn hình chính nhanh hơn: biểu tượng vừa mất là đồng hồ hiện lên và chìm vào đen cùng lúc.
- Mở máy từ AOD: hết viền sáng mỏng quanh mép màn hình lúc hình nền hiện trở lại.

## 2.2.1
- Khóa từ Màn hình chính: làm lại theo cách an toàn hơn để tránh vòng xoay lúc tắt máy.
- Trình phát nhạc giữ tên bài, tác giả và thời gian khi AOD hiện.

## 2.2.0
- Khóa máy từ Màn hình chính hoặc ứng dụng: mọi thứ mờ đi, đồng hồ hiện lên, rồi màn hình mới chìm vào đen.
- Hình nền không phóng nữa. Đồng hồ, ngày, widget và thông báo chỉ lùi rất nhẹ.

## 2.1.1
- Khi khóa máy, hình nền tiến lại gần rồi chìm vào đen, còn đồng hồ, ngày và widget lùi ra xa một chút.

## 2.0.3
- Giữ được hàng widget, kể cả khi Liquid (Gl)ass đưa nó xuống đáy màn hình.
- AOD hiện ngay từ lần khóa máy đầu tiên sau khi respring.
- Xuất nhật ký chẩn đoán ra file .txt.
- Thêm bản rootless và hỗ trợ iPhone XS trở lên.

## 2.0.0
- Kiểu "Giống Apple": giữ đồng hồ và widget thật của màn hình khóa trên nền đen.

## 1.0.0
- Bản đầu tiên: đồng hồ tối giản, Pocket Mode, chống lưu ảnh, tự tắt khi pin yếu.
