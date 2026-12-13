# NGU-08 — Master Test Plan

| Trường | Nội dung |
|---|---|
| Issue | NGU-08 |
| Tài liệu | Master Test Plan |
| Trạng thái | Draft |
| Ngày cập nhật | 12/12/2026 |
| Nhánh | `docs/ngu-08-test-plan` |
| Phụ thuộc | PROJ-01 #42 |

## 1. Mục tiêu

Tài liệu này lập kế hoạch kiểm thử cho ứng dụng học từ vựng tiếng Anh và luyện nói. Nội dung bao gồm các chức năng cần kiểm tra, cách kiểm tra, môi trường thực hiện và kết quả mong đợi.

Các mục tiêu chính:

- Kiểm tra đăng nhập và quản lý tài khoản.
- Kiểm tra chức năng nhận dạng văn bản từ hình ảnh (OCR).
- Kiểm tra quản lý từ vựng và nội dung học tập.
- Kiểm tra thuật toán ôn tập và đồng bộ dữ liệu.
- Kiểm tra giao diện và các luồng sử dụng.
- Kiểm tra chức năng AI hội thoại và tạo nội dung học tập.
- Kiểm tra nhận dạng giọng nói (STT) và tổng hợp giọng nói (TTS).
- Phát hiện lỗi và kiểm tra lại sau khi sửa.

## 2. Phạm vi kiểm thử

### 2.1. Các chức năng cần kiểm tra

- Đăng nhập, đăng xuất và phân quyền người dùng.
- OCR: tải ảnh, kiểm tra định dạng, dung lượng và kết quả nhận dạng.
- Từ vựng: thêm, xem, sửa và xóa từ.
- Ôn tập: chấm điểm, tính lịch ôn và lưu lịch sử.
- Đồng bộ dữ liệu khi mất mạng và khi có mạng trở lại.
- Giao diện, điều hướng và các trạng thái hiển thị.
- AI: giải thích từ vựng, tạo câu ví dụ và hội thoại.
- Speaking: ghi âm, nhận dạng giọng nói và hiển thị kết quả.
- Bảo mật dữ liệu và hiệu năng ứng dụng.

### 2.2. Tình trạng hiện tại

Một số chức năng vẫn đang trong quá trình phát triển nên chưa thể kiểm thử đầy đủ.

Role-play đã PASS nghiệm thu trực tiếp trên Supabase development, gồm preview, tạo phiên, 10 lượt chat Gemini, report, history và kiểm tra cách ly/xóa theo chủ sở hữu; dữ liệu test đã được xóa. Sau tối ưu, mẫu chat 10 lượt mới nhất có median 2,65 giây, p95/max 5,25 giây; report mất 2,79 giây, đạt mục tiêu 3 giây trong mẫu này. Chat p95 chưa đạt mục tiêu và cần thêm đo đạc; baseline trước tối ưu là median/p95 3,4/4,6 giây và report 5,8 giây. Người dùng xác nhận đã thử trên thiết bị Android thật: nghe được TTS, dùng microphone và nhận nội dung thoại. Lượt kiểm tra trước trên Android 17 emulator cũng xác nhận TTS hoàn tất và dừng khi rời màn hình. Chưa ghi nhận thiết bị/phiên bản Android, ca từ chối quyền hoặc mất mạng; STT Web/iOS chưa hỗ trợ. Điểm Speaking là độ khớp transcript, không phải đánh giá ngữ âm chuyên sâu.

Các nội dung chưa hoàn thành vẫn được đưa vào kế hoạch để nhóm có thể kiểm thử khi chức năng được triển khai.

## 3. Chiến lược kiểm thử

### 3.1. Các cấp độ kiểm thử

| Cấp độ | Nội dung |
|---|---|
| Unit Test | Kiểm tra từng hàm và thành phần riêng lẻ. |
| Integration Test | Kiểm tra sự phối hợp giữa các module, API và cơ sở dữ liệu. |
| API Test | Kiểm tra request, response, mã HTTP và xử lý lỗi. |
| UI Test | Kiểm tra giao diện và thao tác người dùng. |
| System Test | Kiểm tra các chức năng khi chạy trên toàn ứng dụng. |
| Security Test | Kiểm tra đăng nhập, phân quyền và dữ liệu đầu vào. |
| Performance Test | Kiểm tra thời gian phản hồi và khả năng xử lý tải. |

### 3.2. Cách kiểm thử

- Kiểm tra đầu vào và kết quả đầu ra theo yêu cầu.
- Kiểm tra dữ liệu ở mức thấp nhất và cao nhất được phép.
- Thử các trường hợp thiếu dữ liệu hoặc nhập sai định dạng.
- Kiểm tra lại những chức năng liên quan sau khi sửa lỗi.
- Thực hiện các thao tác theo luồng sử dụng thông thường của người dùng.

### 3.3. Trạng thái kiểm thử

Bảng trường hợp kiểm thử tại mục 7 gồm mã, nội dung, kết quả mong đợi và mức ưu tiên. Khi thực hiện, cần ghi thêm điều kiện, các bước kiểm tra, kết quả thực tế, trạng thái và bằng chứng kiểm thử vào bảng theo dõi hoặc issue tương ứng.

Sử dụng các trạng thái sau:

| Trạng thái | Ý nghĩa |
|---|---|
| Planned | Đã lên kế hoạch, chưa thực hiện. |
| Pass | Kết quả thực tế đúng như mong đợi. |
| Fail | Kết quả thực tế không đúng như mong đợi. |
| Blocked | Chưa thể thực hiện do thiếu điều kiện hoặc chức năng phụ thuộc. |

## 4. Môi trường kiểm thử

| Thành phần | Môi trường |
|---|---|
| Backend | NestJS 11, Node.js 22–24 |
| Frontend | Flutter, Dart SDK từ 3.13.2 |
| Cơ sở dữ liệu | PostgreSQL |
| Xác thực | Supabase Auth |
| Giao tiếp | HTTP/REST API |
| Kiểm thử backend | Node.js test runner |
| Kiểm thử Flutter | Flutter Test |
| Hệ điều hành | Linux và các nền tảng dự án hỗ trợ |
| Kết nối mạng | Có mạng và mất mạng |

Khi thực hiện kiểm thử, cần ghi lại phiên bản phần mềm, thiết bị, cấu hình và commit đang sử dụng.

## 5. Dữ liệu kiểm thử

Chuẩn bị các nhóm dữ liệu sau:

- Tài khoản hợp lệ và tài khoản không hợp lệ.
- Ảnh JPEG, PNG, WebP, ảnh bị lỗi và ảnh vượt giới hạn dung lượng.
- Từ vựng tiếng Anh, tiếng Việt và từ có ký tự đặc biệt.
- Bản ghi ôn tập với nhiều mức điểm khác nhau.
- Dữ liệu trùng lặp, thiếu trường hoặc sai định dạng.
- Nội dung hội thoại và bản chép lời mẫu.
- Dữ liệu âm thanh để kiểm tra STT/TTS khi các chức năng này được tích hợp.

Không sử dụng tài khoản hoặc thông tin cá nhân thật làm dữ liệu kiểm thử.

## 6. Điều kiện bắt đầu và kết thúc

### 6.1. Điều kiện bắt đầu

- Mã nguồn đã được chuẩn bị.
- Môi trường và các dịch vụ cần thiết đã sẵn sàng.
- Dữ liệu kiểm thử đã được chuẩn bị.
- Các trường hợp kiểm thử đã được rà soát.
- Người thực hiện nắm được các bước và kết quả mong đợi.

### 6.2. Điều kiện kết thúc

- Các trường hợp kiểm thử đã được thực hiện hoặc ghi rõ lý do chưa thực hiện.
- Kết quả kiểm thử đã được cập nhật.
- Các lỗi phát hiện đã được ghi nhận và phân loại.
- Lỗi nghiêm trọng đã được xử lý hoặc có hướng giải quyết.
- Báo cáo kết quả kiểm thử đã được cập nhật.

## 7. Danh sách trường hợp kiểm thử

### 7.1. Đăng nhập và tài khoản (AUTH)

| ID | Nội dung kiểm thử | Kết quả mong đợi | Ưu tiên |
|---|---|---|---|
| AUTH-01 | Đăng nhập bằng tài khoản hợp lệ | Đăng nhập thành công và chuyển đến màn hình chính. | High |
| AUTH-02 | Đăng nhập với mật khẩu sai | Hiển thị thông báo lỗi. | High |
| AUTH-03 | Đăng nhập với email không tồn tại | Không cho phép đăng nhập. | High |
| AUTH-04 | Để trống email | Hiển thị yêu cầu nhập email. | Medium |
| AUTH-05 | Để trống mật khẩu | Hiển thị yêu cầu nhập mật khẩu. | Medium |
| AUTH-06 | Nhập email sai định dạng | Hiển thị thông báo email không hợp lệ. | Medium |
| AUTH-07 | Đăng xuất khỏi tài khoản | Xóa trạng thái đăng nhập và quay về màn hình đăng nhập. | High |
| AUTH-08 | Truy cập API cần đăng nhập khi chưa có token | Server trả về HTTP 401. | High |

### 7.2. Nhận dạng văn bản từ hình ảnh (OCR)

| ID | Nội dung kiểm thử | Kết quả mong đợi | Ưu tiên |
|---|---|---|---|
| OCR-01 | Gửi ảnh JPEG hợp lệ | Server nhận ảnh và trả về kết quả OCR. | High |
| OCR-02 | Gửi ảnh PNG hợp lệ | Server nhận ảnh và trả về kết quả OCR. | High |
| OCR-03 | Gửi ảnh WebP hợp lệ | Server nhận ảnh và trả về kết quả OCR. | High |
| OCR-04 | Gửi ảnh chứa văn bản tiếng Anh và tiếng Việt | Nhận dạng được nội dung văn bản. | High |
| OCR-05 | Gửi ảnh không chứa văn bản | Trả về kết quả rỗng và không phát sinh lỗi xử lý. | Medium |
| OCR-06 | Không gửi trường image | Server trả về HTTP 400. | High |
| OCR-07 | Gửi tệp không phải hình ảnh | Server từ chối dữ liệu không hợp lệ. | High |
| OCR-08 | Gửi ảnh có kích thước vượt 16 triệu điểm ảnh | Server từ chối ảnh và trả về lỗi phù hợp. | High |
| OCR-09 | Gửi ảnh vượt dung lượng 10 MiB | Server trả về HTTP 413. | High |
| OCR-10 | Gửi nhiều tệp ảnh trong cùng request | Server trả về HTTP 400. | Medium |
| OCR-11 | Gửi request không có token hợp lệ | Server trả về HTTP 401. | High |
| OCR-12 | Gửi request khi vượt giới hạn sử dụng | Server trả về HTTP 429. | High |

### 7.3. Quản lý từ vựng (VOC)

| ID | Nội dung kiểm thử | Kết quả mong đợi | Ưu tiên |
|---|---|---|---|
| VOC-01 | Thêm thẻ với bộ thẻ, từ và nghĩa hợp lệ | Thẻ được lưu thành công. | High |
| VOC-02 | Thêm thẻ thiếu bộ thẻ hoặc nghĩa | API từ chối dữ liệu thiếu trường bắt buộc và không tạo thẻ. | High |
| VOC-03 | Để trống tên từ | Không cho phép lưu dữ liệu thiếu tên từ. | High |
| VOC-04 | Sửa thông tin từ vựng | Thông tin mới được cập nhật. | High |
| VOC-05 | Xóa từ vựng | Thẻ được đánh dấu xóa mềm và không còn xuất hiện trong danh sách. | High |
| VOC-06 | Xem chi tiết từ vựng | Hiển thị đầy đủ thông tin đã lưu. | Medium |
| VOC-07 | Tìm kiếm từ vựng tồn tại | Hiển thị từ phù hợp với nội dung tìm kiếm. | High |
| VOC-08 | Tìm kiếm từ không tồn tại | Hiển thị trạng thái không có kết quả. | Medium |
| VOC-09 | Thêm từ đã có trong bộ thẻ nhưng khác ngữ cảnh | Thẻ mới vẫn được lưu bằng ID riêng; không áp dụng ràng buộc duy nhất theo từ. | Medium |
| VOC-10 | Nhập từ có ký tự đặc biệt | Dữ liệu được xử lý đúng, không gây lỗi. | Medium |

### 7.4. Ôn tập và tiến độ học tập (REV)

| ID | Nội dung kiểm thử | Kết quả mong đợi | Ưu tiên |
|---|---|---|---|
| REV-01 | Chấm điểm câu trả lời với mức 0 | Lần ôn được ghi nhận là không thành công. | High |
| REV-02 | Chấm điểm câu trả lời với mức 2 | Số lần lặp đặt lại 0, khoảng ôn tiếp theo là 1 ngày và EF được giữ nguyên. | High |
| REV-03 | Chấm điểm câu trả lời với mức 3 | Lần ôn được ghi nhận là thành công. | High |
| REV-04 | Chấm điểm câu trả lời với mức 5 | Hệ số và khoảng cách ôn được cập nhật đúng. | High |
| REV-05 | Ôn tập lần đầu thành công | Khoảng cách ôn tiếp theo là 1 ngày. | High |
| REV-06 | Ôn tập lần thứ hai thành công | Khoảng cách ôn tiếp theo là 6 ngày. | High |
| REV-07 | Ôn tập thất bại sau nhiều lần thành công | Số lần lặp được đặt lại và lịch ôn chuyển về 1 ngày. | High |
| REV-08 | Hệ số dễ bị giảm qua nhiều lần trả lời sai | Hệ số không thấp hơn 1.3. | Medium |
| REV-09 | Gửi lại cùng một sự kiện ôn tập | Hệ thống trả về kết quả đã ghi nhận, không tạo bản ghi mới. | High |
| REV-10 | Dùng lại mã sự kiện với nội dung khác | Server trả về HTTP 409. | High |
| REV-11 | Lấy danh sách từ cần ôn trong ngày | Chỉ hiển thị các từ đến hạn theo múi giờ tài khoản. | High |
| REV-12 | Lấy tiến độ sau khi ôn tập | Số liệu tiến độ phản ánh kết quả đã lưu. | Medium |

### 7.5. Đồng bộ dữ liệu (SYNC)

| ID | Nội dung kiểm thử | Kết quả mong đợi | Ưu tiên |
|---|---|---|---|
| SYNC-01 | Tạo dữ liệu khi thiết bị có mạng | Dữ liệu được lưu và đồng bộ thành công. | High |
| SYNC-02 | Tạo dữ liệu khi thiết bị mất mạng | Dữ liệu được giữ lại để đồng bộ sau. | High |
| SYNC-03 | Kết nối mạng trở lại | Dữ liệu đang chờ được gửi lên server. | High |
| SYNC-04 | Đồng bộ cùng một dữ liệu nhiều lần | Không tạo dữ liệu trùng lặp. | High |
| SYNC-05 | Đồng bộ khi server tạm thời không phản hồi | Hệ thống giữ dữ liệu và có thể thử lại. | High |
| SYNC-06 | Đồng bộ nhiều bản ghi liên tiếp | Các bản ghi được xử lý đầy đủ. | Medium |
| SYNC-07 | Đồng bộ dữ liệu có xung đột | Xử lý theo quy tắc giải quyết xung đột của ứng dụng. | High |
| SYNC-08 | Đăng xuất khi còn dữ liệu chờ đồng bộ | Worker đồng bộ dừng; dữ liệu chờ vẫn thuộc vùng lưu trữ của tài khoản cũ, không chuyển sang tài khoản khác hoặc tự ý bị xóa. | High |

### 7.6. Giao diện người dùng (UI)

| ID | Nội dung kiểm thử | Kết quả mong đợi | Ưu tiên |
|---|---|---|---|
| UI-01 | Mở ứng dụng lần đầu | Hiển thị đúng màn hình khởi động. | Medium |
| UI-02 | Điều hướng giữa các màn hình chính | Mở đúng màn hình được chọn. | High |
| UI-03 | Mở màn hình khi chưa có dữ liệu | Hiển thị trạng thái trống phù hợp. | Medium |
| UI-04 | Mở màn hình khi dữ liệu đang tải | Hiển thị trạng thái tải. | Medium |
| UI-05 | Xảy ra lỗi khi tải dữ liệu | Hiển thị thông báo lỗi phù hợp. | High |
| UI-06 | Nhập nội dung vào ô văn bản | Nội dung được hiển thị chính xác. | Medium |
| UI-07 | Nhấn nút gửi khi chưa nhập nội dung | Không gửi dữ liệu rỗng. | Medium |
| UI-08 | Thu nhỏ và mở lại ứng dụng | Giao diện hoạt động bình thường, không mất trạng thái cần thiết. | Medium |

### 7.7. Chức năng AI (AI)

Các trường hợp AI được chia thành phần có thể kiểm tra trên giao diện hiện tại và phần cần thực hiện sau khi tích hợp dịch vụ.

| ID | Nội dung kiểm thử | Kết quả mong đợi | Ưu tiên |
|---|---|---|---|
| AI-01 | Mở màn hình Role-play | Hiển thị nội dung hội thoại mẫu. | Medium |
| AI-02 | Chọn một câu trả lời gợi ý | Nội dung được đưa vào ô nhập hoặc gửi theo thiết kế. | Medium |
| AI-03 | Gửi tin nhắn trong Role-play | Tin nhắn xuất hiện trong danh sách hội thoại. | High |
| AI-04 | Nhận câu trả lời mẫu từ Role-play | Nội dung trả lời được hiển thị đúng. | Medium |
| AI-05 | Mở màn hình Speaking | Hiển thị câu luyện nói được cung cấp. | Medium |
| AI-06 | Bắt đầu và kết thúc thao tác ghi âm trên giao diện mẫu | Trạng thái giao diện thay đổi đúng; không xem đây là kiểm thử thu âm hoặc nhận dạng giọng nói thực tế. | Medium |
| AI-07 | Hiển thị bản chép lời mẫu | Nội dung và kết quả so khớp từ được hiển thị đúng. | Medium |
| AI-08 | Gửi yêu cầu giải thích từ vựng đến dịch vụ AI | Chờ tích hợp dịch vụ AI phía Backend; sau tích hợp, kiểm tra cấu trúc và nội dung phản hồi. | High |
| AI-09 | Yêu cầu AI tạo câu ví dụ | Chờ tích hợp dịch vụ AI phía Backend; sau tích hợp, kiểm tra cấu trúc và nội dung danh sách câu ví dụ. | High |
| AI-10 | Thực hiện hội thoại với dịch vụ AI | Chờ tích hợp dịch vụ AI phía Backend; sau tích hợp, kiểm tra phản hồi và xử lý lỗi khi dịch vụ không khả dụng. | High |

### 7.8. Bảo mật (SEC)

| ID | Nội dung kiểm thử | Kết quả mong đợi | Ưu tiên |
|---|---|---|---|
| SEC-01 | Gửi request với access token đã hết hạn | Server từ chối truy cập và trả về HTTP 401. | High |
| SEC-02 | Gửi request với token không hợp lệ | Server từ chối truy cập. | High |
| SEC-03 | Người dùng truy cập dữ liệu của tài khoản khác | Server không trả về dữ liệu trái quyền. | Critical |
| SEC-04 | Gửi dữ liệu chứa ký tự hoặc nội dung bất thường | Server kiểm tra và xử lý đầu vào an toàn. | High |
| SEC-05 | Kiểm tra thông tin nhạy cảm trong log | Không ghi lại mật khẩu, token hoặc nội dung riêng tư không cần thiết. | High |

### 7.9. Hiệu năng (PERF)

| ID | Nội dung kiểm thử | Kết quả mong đợi | Ưu tiên |
|---|---|---|---|
| PERF-01 | Gửi request API thông thường | Thời gian phản hồi dưới 500 ms trong môi trường kiểm thử cục bộ. | Medium |
| PERF-02 | Gửi nhiều request trong thời gian ngắn | Server giới hạn request đúng cấu hình, không bị treo hoặc dừng hoạt động. | High |
| PERF-03 | Xử lý ảnh OCR hợp lệ | Hoàn thành xử lý trong giới hạn thời gian đã cấu hình. | High |
| PERF-04 | Thao tác với bộ dữ liệu học tập lớn | Không xảy ra lỗi và giao diện vẫn phản hồi bình thường. | Medium |

**Tổng số: 77 trường hợp kiểm thử.**

| Nhóm | Số lượng |
|---|---:|
| AUTH | 8 |
| OCR | 12 |
| VOC | 10 |
| REV | 12 |
| SYNC | 8 |
| UI | 8 |
| AI | 10 |
| SEC | 5 |
| PERF | 4 |
| **Tổng** | **77** |

Trạng thái ban đầu của các trường hợp kiểm thử: Planned.

## 8. Ma trận liên kết chức năng

| Nhóm chức năng | Mã kiểm thử | Tài liệu liên quan |
|---|---|---|
| Xác thực | AUTH-01 đến AUTH-08 | `docs/cam/cam-07-auth.md` |
| OCR | OCR-01 đến OCR-12 | `docs/cam/cam-13-ocr.md` |
| Từ vựng | VOC-01 đến VOC-10 | `docs/cam/data-requirements.md` |
| Ôn tập | REV-01 đến REV-12 | `docs/cam/cam-06-progress.md` |
| Đồng bộ | SYNC-01 đến SYNC-08 | `docs/cam/cam-09-10-sync.md` |
| Giao diện | UI-01 đến UI-08 | `docs/design/user-flows.md` |
| AI | AI-01 đến AI-10 | `docs/ai-specification.md` |
| Bảo mật | SEC-01 đến SEC-05 | `docs/cam/cam-07-auth.md`, `docs/cam/cam-09-10-sync.md` |
| Hiệu năng | PERF-01 đến PERF-04 | `docs/cam/data-requirements.md`, `docs/cam/cam-13-ocr.md` |

## 9. Quản lý lỗi

### 9.1. Mức độ nghiêm trọng

| Mức độ | Mô tả |
|---|---|
| Critical | Lỗi nghiêm trọng khiến ứng dụng không thể sử dụng hoặc làm lộ dữ liệu. |
| High | Lỗi ảnh hưởng đến chức năng chính hoặc khiến người dùng không thể hoàn thành thao tác quan trọng. |
| Medium | Lỗi ảnh hưởng đến một phần chức năng nhưng vẫn có cách tiếp tục sử dụng. |
| Low | Lỗi giao diện, hiển thị hoặc sai lệch nhỏ, không ảnh hưởng đáng kể đến chức năng. |

### 9.2. Quy trình xử lý lỗi

1. Ghi nhận lỗi và các bước tái hiện.
2. Đính kèm kết quả thực tế và kết quả mong đợi.
3. Phân loại mức độ nghiêm trọng.
4. Giao lỗi cho người phụ trách.
5. Sửa lỗi và cập nhật trạng thái.
6. Kiểm thử lại chức năng đã sửa.
7. Kiểm tra các chức năng liên quan để tránh phát sinh lỗi mới.

## 10. Lệnh thực hiện kiểm thử

### 10.1. Backend

Chạy tại thư mục `app/backend`:

```bash
npm test
npm run test:postgres
npm run test:ocr
```

Lưu ý: `test:postgres` yêu cầu PostgreSQL cục bộ đang hoạt động; `test:ocr` yêu cầu môi trường OCR đã được cấu hình.

### 10.2. Flutter

Chạy tại thư mục `app/frontend/flutter_app`:

```bash
flutter test
```

## 11. Theo dõi thực hiện kiểm thử

Ban đầu, các trường hợp tại mục 7 có trạng thái Planned. Sau mỗi lần thực hiện, cập nhật kết quả thực tế và trạng thái.

| Thông tin | Nội dung cần ghi |
|---|---|
| Mã trường hợp | Mã tương ứng tại mục 7 |
| Người thực hiện | Thành viên phụ trách |
| Ngày thực hiện | Ngày kiểm thử |
| Commit | Mã commit của phiên bản được kiểm thử |
| Điều kiện và các bước | Môi trường, dữ liệu và thao tác đã thực hiện |
| Kết quả thực tế | Phản hồi hoặc hành vi quan sát được |
| Trạng thái | Pass, Fail hoặc Blocked |
| Bằng chứng | Log, ảnh chụp hoặc liên kết issue |

Trường hợp Fail cần được ghi nhận theo quy trình quản lý lỗi tại mục 9. Trường hợp Blocked cần nêu rõ điều kiện còn thiếu.

## 12. Tài liệu tham khảo

- `docs/cam/cam-07-auth.md` — xác thực và quản lý tài khoản.
- `docs/cam/cam-13-ocr.md` — yêu cầu và API OCR.
- `docs/cam/data-requirements.md` — yêu cầu dữ liệu.
- `docs/cam/cam-06-progress.md` — quy tắc ôn tập và tiến độ.
- `docs/cam/cam-08-10-offline.md` — dữ liệu cục bộ và xử lý ngoại tuyến.
- `docs/cam/cam-09-10-sync.md` — API đồng bộ.
- `docs/cam/cam-11-testing.md` — kết quả kiểm thử Backend.
- `docs/design/user-flows.md` — luồng sử dụng.
- `docs/ai-specification.md` — yêu cầu chức năng AI.
- `docs/cam/api-contract.md` — hợp đồng API.

## 13. Kết quả kiểm thử đã thực hiện

### 13.1. Flutter Test

| Trường | Kết quả |
|---|---|
| Lệnh | `flutter test` |
| Thư mục | `app/frontend/flutter_app` |
| Ngày thực hiện | 12/12/2026 |
| Tổng số bài kiểm thử | 48 |
| Thành công | 48 |
| Thất bại | 0 |
| Trạng thái | Pass |

**Kết quả:** Tất cả 48 bài kiểm thử Flutter đều thành công.

Flutter thông báo có 29 gói có phiên bản mới hơn nhưng chưa tương thích với các ràng buộc phiên bản hiện tại. Cảnh báo này không ảnh hưởng đến kết quả kiểm thử.

### 13.2. Backend Test

| Trường | Kết quả |
|---|---|
| Lệnh | `npm test` |
| Thư mục | `app/backend` |
| Ngày thực hiện | 12/12/2026 |
| Tổng số bài kiểm thử | 97 |
| Thành công | 97 |
| Thất bại | 0 |
| Trạng thái | Pass |

**Kết quả:** Lệnh `npm test` đã biên dịch TypeScript thành công trước khi chạy toàn bộ 97 bài kiểm thử Backend; tất cả đều thành công.

### 13.3. Tổng hợp

| Bộ kiểm thử | Thành công | Thất bại |
|---|---:|---:|
| Flutter | 48 | 0 |
| Backend | 97 | 0 |
| **Tổng cộng** | **145** | **0** |

**Kết quả chung:** 145/145 bài kiểm thử tự động đã thành công.

Các trường hợp kiểm thử chức năng tại mục 7 sẽ được cập nhật kết quả trong quá trình kiểm thử.
