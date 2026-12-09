# Luồng người dùng & Đặc tả tương tác (User Flows) — Lexi

Tài liệu này đặc tả đầy đủ luồng điều hướng (Navigation Flow), quy tắc nút Back, hành động người dùng, Bottom Sheet và Dialog cho toàn bộ ứng dụng **Lexi** sau khi thống nhất các quyết định UX/UI.

---

## 1. Sơ đồ luồng điều hướng tổng thể (Navigation Flow)

```mermaid
flowchart TD
    S01["01 · Splash"] -->|"Lần đầu sử dụng"| S02["02 · Onboarding (3 trang)"]
    S01 -->|"Đã xem Onboarding / Chưa đăng nhập"| S03["03 · Đăng nhập"]
    S01 -->|"Đã có phiên đăng nhập / Guest"| S04

    S02 -->|"Skip"| S04
    S02 -->|"Trang 3: Bắt đầu ngay →"| S03

    S03 -->|"Tạo tài khoản"| S03R["03a · Đăng ký"]
    S03 -->|"Quên mật khẩu?"| S03F["03b · Quên mật khẩu"]
    S03R -->|"Back ← / Đã có tài khoản"| S03
    S03F -->|"Back ←"| S03
    S03 -->|"Đăng nhập thành công / Tiếp tục không cần tài khoản"| S04
    S03R -->|"Đăng ký thành công"| S04

    S04["04 · Home [BottomNav]"] -->|"Hero CTA / Link: Kế hoạch học"| LP["Learning Plan (Full Screen)"]
    LP -->|"Back ←"| S04
    LP -->|"Bước 1: Quét từ mới"| S05
    LP -->|"Bước 2: Ôn tập"| S11
    LP -->|"Bước 3: Luyện nói / AI"| S13
    LP -->|"Bước 4: Kiểm tra lại"| S09

    S04 -->|"Card: Quét văn bản thực tế"| S05["05 · Quét văn bản"]
    S04 -->|"Card: Ôn tập từ vựng"| S11["11 · Ôn tập từ vựng"]
    S04 -->|"Card: Luyện hội thoại với AI"| S15["15 · AI Roleplay"]
    S04 -->|"Link: Xem tất cả / Tab Từ vựng"| S09["09 · Kho từ vựng [BottomNav]"]
    S04 -->|"Word Card gần đây"| S10["10 · Chi tiết thẻ từ"]
    S04 -->|"Tab Cá nhân"| S16["16 · Cá nhân [BottomNav]"]

    S05 -->|"Chụp ● / Chọn ảnh"| S06["06 · OCR Result"]
    S05 -->|"Back ←"| S04
    S06 -->|"Chạm từ highlight"| S07["07 · Chi tiết từ vựng (Bottom Sheet)"]
    S07 -->|"✕ / Vuốt xuống"| S06
    S07 -->|"＋ Lưu vào kho từ vựng"| S08["08 · Tạo / Sửa thẻ từ"]
    S06 -->|"Lưu các từ đã chọn →"| S08
    S06 -->|"Chỉnh sửa văn bản (Inline TextArea)"| S06

    S09 -->|"Empty State CTA: Quét văn bản ngay"| S05
    S09 -->|"＋ Thêm từ mới"| S08
    S09 -->|"Chạm Word Card"| S10
    S10 -->|"Chỉnh sửa thẻ từ"| S08
    S10 -->|"Xóa từ"| DLG_DEL["AlertDialog: Xác nhận xóa"]
    S08 -->|"Lưu thẻ từ"| S09
    S08 -->|"Hủy / Back ← (có check unsaved)"| S09

    S11 -->|"Back ← (có check tiến trình)"| S04
    S11 -->|"Hoàn thành 18 thẻ"| S12["12 · Kết quả ôn tập"]
    S12 -->|"Về trang chủ"| S04
    S12 -->|"Luyện nói"| S13["13 · Luyện nói"]

    S13 -->|"Dừng ghi âm → Hiện nút Xem đánh giá"| S14["14 · Đánh giá luyện nói"]
    S14 -->|"Thử lại"| S13
    S14 -->|"Hoàn thành / Back ←"| S04

    S15 -->|"Back ←"| S04

    S16 -->|"Chỉnh sửa hồ sơ"| EP["Edit Profile (Full Screen)"]
    EP -->|"Back ← (có check unsaved) / Lưu thay đổi"| S16
    S16 -->|"Cài đặt →"| S17["17 · Cài đặt [BottomNav]"]
    S17 -->|"Back ←"| S16
```

---

## 2. Quy tắc điều hướng quay lại (Back Navigation) & Bảo vệ dữ liệu

| Quy tắc | Phạm vi áp dụng | Hành vi chi tiết |
| :--- | :--- | :--- |
| **Không hiện nút Back** | `04 · Home` | Màn hình gốc của ứng dụng; nhấn System Back trên Android có thể thoát app (hoặc xác nhận thoát). |
| **AppBar có nút Back (`←`)** | Tất cả màn hình con (`03a`, `03b`, `05`, `06`, `08`, `10`, `11`, `12`, `13`, `14`, `15`, `17`, `Learning Plan`, `Edit Profile`) | Đảm bảo touch target tối thiểu `44×44dp`. Đồng bộ với nút Back hệ thống Android và thao tác vuốt cạnh (edge swipe) trên iOS. |
| **Màn hình `11 · Ôn tập từ vựng`** | Mở từ `04 · Home` hoặc tab `Ôn tập` | Dùng nút **Back (`←`)**, không dùng nút Đóng (`✕`). Mở từ Home → Back về Home; mở từ tab Ôn tập → Back về màn hình trước đó. |
| **Bottom Sheet (`07`)** | Mở đè lên `06 · OCR Result` | Có nút đóng `close` (`✕`) ở góc phải trên và hỗ trợ vuốt xuống (`enableDrag: true`). |
| **Xác nhận dữ liệu chưa lưu** | `08 · Tạo/Sửa thẻ từ`, `06` (đang ở chế độ sửa văn bản), `Edit Profile`, `11` (đang ôn dở phiên) | Nếu người dùng đã thay đổi dữ liệu/tiến trình chưa lưu và nhấn Back/`Hủy`, hiển thị `AlertDialog`: *"Bạn có thay đổi chưa lưu. Bạn có chắc muốn thoát?"* (`Ở lại` / `Thoát`). |

---

## 3. Chi tiết hành động người dùng theo từng nhóm màn hình

### 3.1. Khởi động & Tài khoản (`01` – `03`)
- **`01 · Splash`:** Kiểm tra trạng thái lần đầu mở app & phiên đăng nhập local.
- **`02 · Onboarding`:** Vuốt ngang `PageView` hoặc nhấn `"Tiếp tục →"` qua 3 trang (`01/03` → `02/03` → `03/03`). Nhấn `"Skip"` bỏ qua ngay sang `04 · Home`.
- **`03 · Auth`:**
  - Nhấn `"Đăng nhập"`: Validate Email & Password; lỗi hiển thị ngay dưới field.
  - Nhấn `"Tạo tài khoản"`: Mở form Đăng ký (`03a`).
  - Nhấn `"Quên mật khẩu?"`: Mở form Quên mật khẩu (`03b`).
  - Nhấn `"Tiếp tục không cần tài khoản"`: Vào chế độ Guest/Local tại `04 · Home`.

### 3.2. Trang chủ, Kế hoạch học & OCR (`04` – `07`, `Learning Plan`)
- **`04 · Home`:**
  - Nhấn `"Xem kế hoạch học"` (trên Hero Card) hoặc link `"Kế hoạch học"`: Mở trang `Learning Plan`.
  - Nhấn Action Card `"Quét văn bản thực tế"` → `05`; `"Ôn tập từ vựng"` → `11`; `"Luyện hội thoại với AI"` → `15`.
  - Nhấn `"Xem tất cả"` → `09`; nhấn Word Card gần đây → `10`.
- **`Learning Plan`:**
  - Hiển thị 4 bước gợi ý (*Quét từ mới, Ôn tập từ vựng, Luyện nói, Kiểm tra lại*).
  - Nhấn vào CTA của từng bước để đi thẳng tới tính năng tương ứng (`05`, `11`, `13`/`15`, `09`). Có thể tick đánh dấu đã hoàn thành bước trong phiên hiện tại.
- **`05 · Quét văn bản`:**
  - Xin quyền Máy ảnh theo ngữ cảnh khi vào màn hình.
  - Nhấn `●` để chụp ảnh và nhận diện OCR → `06`; nhấn `Thư viện ảnh` để chọn ảnh có sẵn; nhấn `Flash` để bật/tắt đèn flash.
- **`06 · OCR Result`:**
  - Chạm từ highlight trong đoạn văn → mở Bottom Sheet `07`.
  - Nhấn chip `✓ Selected` ở danh sách từ đã tách để chọn/bỏ chọn và cập nhật động số lượng `X selected`.
  - Nhấn `"Chỉnh sửa văn bản"` → chuyển đoạn văn trên Card thành `TextArea` kèm 2 nút `"Hủy"` (khôi phục nội dung cũ) và `"Xong"` (lưu nội dung mới).
  - Nhấn `"Lưu các từ đã chọn →"` → mở `08`.
- **`07 · Chi tiết từ vựng (Bottom Sheet)`:**
  - Nhấn `volume_up` để nghe phát âm TTS.
  - Nhấn `"＋ Lưu vào kho từ vựng"` → đóng sheet và mở `08` với thông tin từ được điền sẵn.
  - Nhấn `✕` hoặc vuốt xuống để đóng sheet, quay lại `06`.

### 3.3. Quản lý từ vựng (`08` – `10`)
- **`08 · Tạo / Sửa thẻ từ`:**
  - Nhập/sửa `Từ vựng`, `Nghĩa`, `Phiên âm`, `Ví dụ / Ngữ cảnh`.
  - Nhấn `"Lưu thẻ từ"`: Validate bắt buộc có Từ vựng và Nghĩa → lưu vào Local DB (và xếp hàng đồng bộ) → quay về `09` hoặc `10`.
  - Nhấn `"Hủy"` / Back: Nếu đã sửa dữ liệu, hỏi xác nhận trước khi quay lại màn hình trước đó.
- **`09 · Kho từ vựng`:**
  - Gõ vào ô tìm kiếm hoặc chọn Filter Chip (`Tất cả`, `Mới`, `Đến hạn`, `Đã học`) để lọc danh sách theo thời gian thực.
  - Khi danh sách trống → hiển thị **Empty State** với CTA `"Quét văn bản ngay"` (`→ 05`).
  - Chạm vào một `WordListCard` → mở `10 · Chi tiết thẻ từ`.
  - Nhấn `"＋ Thêm từ mới"` → mở `08`.
- **`10 · Chi tiết thẻ từ`:**
  - Nhấn `volume_up` để phát âm TTS.
  - Nhấn `"Chỉnh sửa thẻ từ"` → mở `08` (chế độ sửa).
  - Nhấn `"Xóa từ"` → mở `AlertDialog` xác nhận xóa (`Hủy` / `Xóa`). Nếu xác nhận `"Xóa"`, xóa khỏi Local DB và quay về `09`.

### 3.4. Ôn tập, Luyện nói & AI Roleplay (`11` – `15`)
- **`11 · Ôn tập từ vựng`:**
  - Chạm Flashcard để lật qua lại mặt trước/sau.
  - Chọn 1 trong 4 mức đánh giá (`Chưa nhớ`, `Khó`, `Tốt`, `Dễ`) để cập nhật lịch SRS và chuyển sang thẻ tiếp theo; thanh `ProgressBar` và `Thẻ X / 18` cập nhật tương ứng.
  - Hoàn thành thẻ cuối cùng → chuyển sang `12 · Kết quả ôn tập`.
- **`12 · Kết quả ôn tập`:**
  - Nhấn `"Về trang chủ"` → `04`; nhấn `"Luyện nói"` → `13`.
- **`13 · Luyện nói`:**
  - Nhấn `"Nghe câu mẫu"` để phát TTS.
  - Nhấn `"Bắt đầu nói"` để xin quyền Micrô (nếu chưa có) và ghi âm + nhận diện giọng nói.
  - Khi nhấn `"Dừng ghi âm"`, hiển thị transcript nhận diện được trong Card `Recognized speech` và **hiển thị nút `"Xem đánh giá"`**.
  - Chỉ khi người dùng nhấn `"Xem đánh giá"` mới chuyển sang `14 · Đánh giá luyện nói`.
- **`14 · Đánh giá luyện nói`:**
  - Xem điểm khớp transcript (`82/100`), đối chiếu từng từ (xanh/đỏ) và gợi ý cải thiện.
  - Nhấn `"Thử lại"` → quay lại `13`; nhấn `"Hoàn thành"` → quay về `04`.
- **`15 · AI Roleplay`:**
  - Chọn chip gợi ý trả lời nhanh hoặc nhập câu trả lời + nhấn `"Gửi"` để chat theo lượt với AI (qua Backend/Edge Function).

### 3.5. Hồ sơ & Hệ thống (`16` – `17`, `Edit Profile`)
- **`16 · Cá nhân`:**
  - Nhấn `"Chỉnh sửa hồ sơ"` → mở trang `Edit Profile`.
  - Nhấn `"Cài đặt"` → mở `17 · Cài đặt`.
- **`Edit Profile`:**
  - Thay đổi tên hiển thị và/hoặc chọn ảnh đại diện mới → nhấn `"Lưu thay đổi"` → cập nhật hồ sơ và quay lại `16`.
  - Nhấn Back khi có thay đổi chưa lưu → hiện `AlertDialog` xác nhận thoát.
- **`17 · Cài đặt`:**
  - Nhấn `"Đồng bộ ngay"` để kích hoạt đồng bộ đám mây và cập nhật trạng thái/thời gian đồng bộ.
