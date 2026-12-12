# BÁO CÁO KIỂM THỬ NGU-09
## Kiểm thử các tính năng cốt lõi của ứng dụng

**Dự án:** English Vocabulary Learning App and AI-Powered Speaking Practice
**Issue:** NGU-09 – #38
**Ngày kiểm thử:** 12/12/2026
**Nhánh:** `feature/ngu-09-core-testing`
**Trạng thái:** Báo cáo kết quả kiểm thử

---

## 1. Mục tiêu

Kiểm tra các tính năng cốt lõi của ứng dụng, bao gồm:

- Đăng nhập và xác thực người dùng.
- Quét ảnh và nhận diện văn bản (OCR).
- Quản lý và tìm kiếm từ vựng.
- Ôn tập cách quãng theo thuật toán SM-2.
- Luyện nói, nhận dạng giọng nói và phát âm thanh.
- Kiểm tra khả năng vận hành của giao diện Flutter và backend.

## 2. Môi trường kiểm thử

- Frontend: Flutter.
- Backend: NestJS, Node.js và TypeScript.
- Cơ sở dữ liệu kiểm thử: PGlite.
- Bộ kiểm thử: Flutter Test và Node.js Test Runner.
- OCR: Tesseract Native và Tesseract WASM.
- Kiểm thử giao diện: dữ liệu SQLite trong bộ nhớ và các dịch vụ giả lập.

## 3. Kết quả chạy bộ kiểm thử tự động

### 3.1. Frontend Flutter

| Nội dung | Kết quả |
|---|---:|
| Bài kiểm thử thành công | 48 |
| Bài kiểm thử thất bại | 0 |
| Phân tích mã nguồn | Không có lỗi |

Lệnh thực hiện:

```bash
flutter test --no-pub
flutter analyze --no-pub
```

Kết quả: 48/48 bài kiểm thử thành công. Flutter Analyze không phát hiện vấn đề.

### 3.2. Backend

| Nội dung | Kết quả |
|---|---:|
| Bài kiểm thử thành công | 97 |
| Bài kiểm thử thất bại | 0 |
| Bài kiểm thử bị bỏ qua | 0 |

Lệnh thực hiện:

```bash
trash-put dist && npm test
```

Kết quả: 97/97 bài kiểm thử thành công.

Việc làm sạch thư mục `dist` giúp loại bỏ kết quả kiểm thử cũ không còn tương ứng với mã nguồn hiện tại.

## 4. Kết quả kiểm thử theo chức năng

### 4.1. Xác thực người dùng

**Kết quả: Đạt ở mức kiểm thử backend.**

Đã kiểm tra:
- Xác minh JWT và chữ ký.
- Kiểm tra thời hạn, issuer, audience và quyền truy cập.
- Đăng ký, đăng nhập, làm mới phiên và đăng xuất qua API.
- Kiểm tra CAPTCHA, xác nhận email và khôi phục mật khẩu.
- Kiểm tra giới hạn yêu cầu và xử lý lỗi.
- Ngăn chặn giả mạo thông tin người dùng và địa chỉ chuyển hướng.

Giới hạn: Các bài kiểm thử API sử dụng máy chủ giả lập nên chưa chắc toàn bộ quy trình đăng nhập và duy trì phiên với Supabase thật đã đảm bảo.

### 4.2. OCR

**Kết quả: Đạt ở mức kiểm thử tự động backend; độ chính xác thực tế trên nhiều điều kiện ảnh vẫn chưa rõ.**

Đã kiểm tra:
- Nhận ảnh PNG, JPEG và WebP.
- Kiểm tra định dạng, dung lượng và giới hạn số điểm ảnh.
- Xử lý hướng ảnh EXIF.
- Tái tạo câu và tọa độ từ kết quả nhận dạng.
- Phát hiện ngôn ngữ tiếng Anh và tiếng Việt.
- Kiểm tra giới hạn sử dụng và xử lý yêu cầu đồng thời.
- Xử lý lỗi, thời hạn chờ và khởi động lại bộ nhận dạng.
- Kiểm tra nhận dạng bằng ảnh mẫu với WASM.

Giới hạn:
- Bài kiểm thử API sử dụng bộ nhận dạng giả lập.
- Chưa kiểm tra có hệ thống ảnh chụp trong nhiều điều kiện ánh sáng, kiểu chữ và chất lượng khác nhau.
- Kiểm thử giao diện Flutter mới chỉ kiểm luồng thao tác với kết quả mẫu chứ chưa chắc chắn về toàn bộ quy trình chụp ảnh và nhận dạng thực tế.

### 4.3. Quản lý từ vựng

**Kết quả: Đạt ở mức kiểm thử backend; giao diện Flutter còn cần kiểm thử thêm.**

Đã kiểm tra:
- Tạo, đọc, cập nhật và xóa bộ từ, thẻ từ.
- Quản lý nhãn và trạng thái yêu thích.
- Tìm kiếm không phân biệt chữ hoa, chữ thường.
- Tìm kiếm tiếng Việt có dấu và Unicode.
- Lọc theo bộ từ, nhãn và trạng thái yêu thích.
- Phân trang và sắp xếp.
- Xử lý từ trùng nhưng khác nghĩa hoặc ngữ cảnh.
- Kiểm soát quyền sở hữu dữ liệu.
- Hoàn tác giao dịch khi thao tác hàng loạt thất bại.

Giới hạn: Bài kiểm thử Flutter hiện kiểm tra thêm, xem và xóa thẻ từ chứ chưa cho thấy đầy đủ thao tác sửa, tìm kiếm và lọc trên giao diện.

### 4.4. Ôn tập cách quãng

**Kết quả: Đạt ở mức kiểm thử thuật toán và backend.**

Đã kiểm tra:
- Sáu mức đánh giá từ 0 đến 5.
- Hệ số dễ và khoảng cách giữa các lần ôn.
- Đặt lại chu kỳ khi người học không nhớ từ.
- Xử lý sự kiện ôn tập đến muộn.
- Tính toán theo múi giờ, ngày nhuận và chuyển đổi giờ mùa hè.
- Lịch sử ôn tập, thống kê tiến độ và chuỗi ngày học.
- Chống ghi nhận sự kiện trùng.
- Tính toàn vẹn giao dịch và phân quyền dữ liệu.

Giới hạn: Bài kiểm thử Flutter đảm bảo luồng ôn tập trên giao diện nhưng chưa cho thấy đầy đủ việc hiển thị và tính toán ngày ôn tiếp theo trong mọi tình huống.

### 4.5. Luyện nói và AI Roleplay

**Kết quả: Cần xác nhận thêm hoạt động thực tế.**

Bài kiểm thử Flutter hiện có xác minh một số thao tác giao diện:
- Chọn tình huống hội thoại.
- Chọn câu trả lời mẫu.
- Bắt đầu và dừng ghi âm.
- Mở kết quả đánh giá.

Giới hạn:
- Chưa kiểm chứng chất lượng thu âm từ microphone.
- Chưa kiểm tra độ chính xác nhận dạng giọng nói (STT).
- Chưa kiểm tra chất lượng phát âm thanh (TTS).
- Chưa xác minh hội thoại Gemini thực tế trong lần kiểm thử này.

Các thao tác giao diện sử dụng dữ liệu phản hồi tĩnh và cần phải kiểm thử dịch vụ thực tế.

## 5. Bảng tổng hợp kết quả

| Hạng mục | Kết quả |
|---|---|
| Flutter tự động | Pass (48/48) |
| Flutter Analyze | Pass |
| Backend tự động | Pass (97/97) |
| Xác thực backend | Pass (kiểm thử máy chủ giả lập) |
| OCR backend | Pass (kiểm thử bộ nhận dạng giả lập và ảnh mẫu) |
| Quản lý từ vựng backend | Pass |
| Thuật toán SM-2 và Progress API | Pass |
| Luồng OCR Flutter | Partial |
| Luồng từ vựng Flutter | Partial |
| Luồng ôn tập Flutter | Partial |
| Speaking và STT | Not tested (thực tế) |
| TTS | Not tested |
| Gemini Roleplay thực tế | Not tested |

**Lưu ý:** 48 bài kiểm thử Flutter và 97 bài kiểm thử backend mới là số lượng bài kiểm thử tự động đã chạy, có thể vẫn cần kiểm thử thêm.

## 6. Các vấn đề và phần việc còn lại

1. Kiểm thử OCR bằng ảnh chụp thực tế với nhiều điều kiện ánh sáng và phông chữ.
2. Kiểm tra đầy đủ thao tác sửa, tìm kiếm và lọc từ vựng trên Flutter.
3. Xác minh ngày ôn tiếp theo được hiển thị đúng trên giao diện.
4. Kiểm thử microphone và nhận dạng giọng nói thực tế.
5. Kiểm thử phát âm thanh TTS.
6. Xác minh hội thoại Gemini với dịch vụ thực tế.
7. Hoàn thành các trường hợp kiểm thử chức năng quan trọng trong NGU-08 và ghi nhận kết quả riêng.
8. Theo dõi, ghi nhận và xử lý các lỗi P0/Blocker nếu phát hiện trong những đợt kiểm thử tiếp theo.

## 7. Kết luận

Trong đợt kiểm thử ngày 12/12/2026, bộ kiểm thử tự động của frontend và backend đều hoàn thành thành công: Flutter đạt 48/48 bài kiểm thử, backend đạt 97/97 bài kiểm thử và Flutter Analyze không phát hiện lỗi.

Các chức năng quản lý từ vựng, xác thực, OCR và thuật toán ôn tập đã được kiểm thử backend tương đối đầy đủ. Nhưng một số chức năng vẫn mới được kiểm tra ở mức giao diện hoặc sử dụng dịch vụ giả lập.

Cần phải hoàn thiện kiểm thử thực tế cho OCR trong nhiều điều kiện, STT, TTS và Gemini để đảm bảo toàn bộ luồng học tập từ quét ảnh đến luyện nói đã đáp ứng đầy đủ tiêu chí nghiệm thu NGU-09.

**Đề xuất:** Tiếp tục kiểm thử tích hợp thực tế, ghi nhận kết quả cho từng trường hợp kiểm thử trong NGU-08 và chỉ xác nhận hoàn thành NGU-09 sau khi các tiêu chí nghiệm thu quan trọng đã được bảo đảm.

---

**Người thực hiện:** Nhóm kiểm thử dự án
**Tài liệu liên quan:** NGU-08 Test Plan và các tài liệu CAM về xác thực, OCR, tiến độ học tập và đồng bộ dữ liệu.
