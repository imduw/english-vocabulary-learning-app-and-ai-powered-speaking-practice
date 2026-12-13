# Đặc tả màn hình (Screen Inventory & States) — Lexi

Tài liệu này mô tả chi tiết toàn bộ các màn hình, thành phần UI, Bottom Sheet, Dialog và các trạng thái (`Loading`, `Empty`, `Error`, `Success`) của ứng dụng **Lexi** trên Android và iOS, dựa trên [lexi_uxui_interactive_prototype.html](file:///d:/Dev/Projects/english-vocabulary-learning-app-and-ai-powered-speaking-practice/docs/design/reference/lexi_uxui_interactive_prototype.html) và các quyết định UX/UI đã thống nhất.

---

## 1. Tổng quan cấu trúc & Quy tắc điều hướng

- **Kích thước tham chiếu:** Mobile-first `390 × 844 dp`, tương thích nhiều kích thước điện thoại Android & iOS.
- **Điều hướng chính (Bottom Navigation Bar):** Gồm 4 tab (`Home`, `Từ vựng`, `Ôn tập`, `Cá nhân`), hiển thị ở `04 · Home`, `09 · Kho từ vựng`, `16 · Cá nhân`, `17 · Cài đặt`.
- **Quy tắc nút Back (AppBar & System Back):**
  - `04 · Home`: **Không** hiển thị nút Back.
  - Các màn hình con (`05`, `06`, `08`, `10`, `11`, `12`, `13`, `14`, `15`, `17`, `Learning Plan`, `Edit Profile`, `Register / Forgot Password`): **Có AppBar với nút Back (`←`)**; hỗ trợ nút Back hệ thống trên Android và thao tác vuốt cạnh trên iOS.
  - Bottom Sheet (`07 · Chi tiết từ vựng`): Có nút đóng (`✕`) và hỗ trợ vuốt xuống để đóng.
  - **Bảo vệ dữ liệu chưa lưu:** Khi người dùng đang nhập liệu chưa lưu (tại `08 · Tạo/Sửa thẻ từ`, `06` đang sửa văn bản OCR, `Edit Profile`, hoặc đang có tiến trình ôn tập ở `11`), nhấn Back sẽ hiện `AlertDialog` xác nhận trước khi thoát.
- **Mục Showcase trong Prototype (`00`, `ds`):** Chỉ phục vụ xem bản mẫu HTML, không thuộc luồng người dùng cuối trong Flutter.

---

## 2. Danh sách màn hình & Thành phần UI chi tiết

### Nhóm 1: Khởi động & Tài khoản (`01` – `03`)

#### `01` · Splash (Màn hình khởi động)
- **AppBar:** Không.
- **Thành phần UI:** Logo `L` (`76×76`, radius `26`), wordmark `lexi.`, tagline `"Học từ vựng qua ngữ cảnh."`, thanh `ProgressBar` và dòng trạng thái `"Đang chuẩn bị không gian học tập của bạn…"`.

#### `02` · Onboarding (Giới thiệu ứng dụng — Đủ 3 trang)
- **AppBar:** Nút text `"Skip"` ở góc trên phải (điều hướng thẳng đến `04 · Home` hoặc `03 · Auth` theo luồng khởi tạo).
- **Thành phần UI:** `PageView` 3 trang, mỗi trang gồm khung minh họa (`265px`), badge bước (`01 / 03`, `02 / 03`, `03 / 03`), tiêu đề, mô tả ngắn, chỉ báo 3 chấm và nút CTA toàn chiều rộng (`"Tiếp tục →"` ở trang 1–2, `"Bắt đầu ngay →"` ở trang 3 chuyển sang `03`).
  1. **Trang 01 / 03:** *Học từ thế giới quanh bạn* — Chụp sách, biển báo hay bất kỳ đoạn văn tiếng Anh nào để bắt đầu.
  2. **Trang 02 / 03:** *Lưu từ theo ngữ cảnh thực tế* — Chọn từ trực tiếp từ văn bản quét được và lưu thành Flashcard kèm câu ví dụ.
  3. **Trang 03 / 03:** *Ôn tập thông minh & Luyện nói AI* — Ghi nhớ lâu hơn với Spaced Repetition và thực hành giao tiếp cùng AI.

#### `03` · Authentication (Đăng nhập / Đăng ký / Quên mật khẩu)
- **Chế độ hiển thị (3 trạng thái/luồng):**
  1. **Đăng nhập (Mặc định):** Header `"Welcome back"` / `"Đăng nhập để đồng bộ tiến độ"`, Form Card (`Email`, `Password`, link `"Quên mật khẩu?"`, nút `"Đăng nhập"`, phân cách `"hoặc"`, nút `"Tạo tài khoản"`), ghi chú local MVP và nút `"Tiếp tục không cần tài khoản"` (`→ 04`).
  2. **Đăng ký (Form bổ sung):** AppBar có nút Back quay về Đăng nhập; Form gồm `Họ tên`, `Email`, `Mật khẩu`, `Xác nhận mật khẩu`, nút `"Đăng ký tài khoản"`, link quay lại `"Đã có tài khoản? Đăng nhập"`.
  3. **Quên mật khẩu (Form bổ sung):** AppBar có nút Back quay về Đăng nhập; Form gồm `Email` nhận liên kết khôi phục, nút `"Gửi yêu cầu đặt lại mật khẩu"`, thông báo trạng thái đã gửi.

---

### Nhóm 2: Trang chủ, Kế hoạch học & OCR (`04` – `06`, `Learning Plan`)

#### `04` · Home (Trang chủ)
- **AppBar / Header:** Không có nút Back. Lời chào `"Chào buổi sáng, Alex 👋"` / `"Bạn đã sẵn sàng học thêm hôm nay chưa?"` + `Avatar` bên phải.
- **Hero Card (Đã cập nhật theo quyết định UX/UI):**
  - *Loại bỏ hoàn toàn mục tiêu thời gian / tiến độ phút/ngày.*
  - Tiêu đề: `"Sẵn sàng học hôm nay?"`
  - Mô tả: `"Khám phá từ mới, ôn tập và luyện nói cùng AI."`
  - CTA (`.btn.light`): `"Xem kế hoạch học"` → điều hướng đến màn hình **Learning Plan**.
- **Stat Grid (3 cột):** Tổng từ đã lưu, số từ cần ôn và chuỗi ngày học liên tiếp lấy từ dữ liệu tiến độ; các số trong mockup chỉ là minh họa.
- **Mục `"Bắt đầu học"` + link `"Kế hoạch học"` (mở màn hình Learning Plan):**
  - Action Card 1: Icon `photo_camera` — **Quét văn bản thực tế** (*Học từ hình ảnh hoặc sách*) → `05`.
  - Action Card 2: Icon `psychology` — **Ôn tập từ vựng** (*18 từ đang chờ bạn*) → `11`.
  - Action Card 3 (**Mới bổ sung**): Icon `forum` / `smart_toy` — **Luyện hội thoại với AI** (*Thực hành giao tiếp theo tình huống*) → `15`.
- **Mục `"Từ mới thêm gần đây"` + link `"Xem tất cả"` (`→ 09`):**
  - Word Card gần nhất (`resilient`, phiên âm `/rɪˈzɪl.i.ənt/`, nghĩa `"able to recover quickly"`, tag `"Mới"`). Chạm vào card mở `10 · Chi tiết thẻ từ`.
- **Bottom Nav:** Hiển thị (`Home` active).

#### `Learning Plan` · Kế hoạch học tập (Trang riêng — Mới bổ sung)
- **AppBar:** Có nút Back (`←`) quay về `04 · Home`, tiêu đề `"Kế hoạch học tập"`.
- **Thành phần UI:** Lộ trình 4 bước gợi ý trong phiên học hiện tại (không có biểu đồ, thống kê thời gian, mục tiêu phút/ngày hay chuỗi ngày học). Mỗi bước là một Card gồm Icon Material, tiêu đề, mô tả ngắn, trạng thái đánh dấu hoàn thành trong phiên và nút CTA điều hướng:
  1. **Quét từ mới** (`photo_camera`): *Sử dụng OCR để nhận diện từ vựng từ hình ảnh hoặc văn bản.* → CTA `"Quét ngay"` (`→ 05`).
  2. **Ôn tập từ vựng** (`style` / `psychology`): *Ôn các Flashcard đã lưu và những từ đến hạn.* → CTA `"Ôn tập"` (`→ 11`).
  3. **Luyện nói** (`mic` / `forum`): *Luyện phát âm và thực hành hội thoại với AI.* → 2 CTA hoặc dẫn tới `13 · Luyện nói` / `15 · AI Roleplay`.
  4. **Kiểm tra lại** (`checklist` / `menu_book`): *Xem lại những từ vừa học và củng cố kiến thức.* → CTA `"Mở kho từ"` (`→ 09`).

#### `05` · Quét văn bản (Camera OCR)
- **AppBar:** Có nút Back (`←`), tiêu đề `"Quét văn bản"` / `"Đặt văn bản vào khung hình"`.
- **Thành phần UI:** Khung Camera Preview + viền căn chỉnh `.scan-frame`, hướng dẫn giữ máy ổn định, nút bật/tắt Flash (`flash_on`), nút chọn từ Thư viện ảnh (`photo_library`), nút Chụp tròn (`66×66`).

#### `06` · OCR Result (Kết quả nhận diện)
- **AppBar:** Có nút Back (`←`) quay về `05`. Tiêu đề `"Ôn tập text"` / `"Chạm vào từ bạn muốn lưu"`.
- **Chế độ Xem (Mặc định):**
  - Card `"Văn bản đã nhận diện"` + tag `"98% confidence"` + đoạn văn Georgia serif có các từ highlight chạm được (mở Bottom Sheet `07`).
  - Mục `"Từ đã chọn"` + tag đếm động (`X selected`) + danh sách thẻ từ có chip `✓ Selected` để chọn/bỏ chọn.
  - Nút `"Lưu các từ đã chọn →"` (`→ 08`) và nút `"Chỉnh sửa văn bản"`.
- **Chế độ Chỉnh sửa trực tiếp trên Card (Mới bổ sung):**
  - Khi nhấn `"Chỉnh sửa văn bản"`, nội dung đoạn văn trên Card chuyển thành `TextArea` cho phép sửa trực tiếp.
  - Hiển thị 2 nút `"Hủy"` (khôi phục văn bản trước khi sửa) và `"Xong"` (cập nhật văn bản OCR mới và phân tách lại từ).

---

### Nhóm 3: Từ vựng (`07` – `10`)

#### `07` · Chi tiết từ vựng (Bottom Sheet)
- **Loại hiển thị:** `showModalBottomSheet` mở đè lên `06 · OCR Result`, chiều cao `65–80%` màn hình, bo tròn 2 góc trên (`24px`), có thanh kéo (drag handle) và nút Đóng (`close`), hỗ trợ vuốt xuống để đóng.
- **Thành phần UI:** Tag loại từ (`TÍNH TỪ`), từ vựng (`30px`), phiên âm + nút phát âm (`volume_up`), nghĩa tiếng Việt, định nghĩa tiếng Anh, Card `"Ngữ cảnh gốc"`, nút `"＋ Lưu vào kho từ vựng"` (`→ 08`), nút `"Đóng"` / `"Quay lại văn bản"`.

#### `08` · Tạo / Sửa thẻ từ
- **AppBar:** Có nút Back (`←`) (kiểm tra dữ liệu chưa lưu trước khi thoát). Tiêu đề `"Thẻ từ mới"` hoặc `"Chỉnh sửa thẻ từ"`.
- **Thành phần UI:** 4 trường nhập (`TỪ VỰNG`, `NGHĨA`, `PHIÊN ÂM`, `VÍ DỤ / NGỮ CẢNH`), Card `NGUỒN`, nút `"Lưu thẻ từ"` (lưu local và quay về `09` hoặc `10`), nút `"Hủy"` (quay về màn hình trước đó, có hỏi xác nhận nếu đã sửa dữ liệu).

#### `09` · Kho từ vựng
- **AppBar / Header:** `"Kho từ vựng của tôi"` / `"128 từ trong kho từ vựng"`.
- **Thành phần UI:** Ô tìm kiếm (`search`), 4 Filter Chips (`Tất cả`, `Mới`, `Đến hạn`, `Đã học`) lọc danh sách theo thời gian thực, danh sách `WordListCard` (chạm để mở `10`), nút `"＋ Thêm từ mới"` (`→ 08`).
- **Empty State (Mới bổ sung):** Khi chưa có từ vựng (hoặc không có kết quả phù hợp), hiển thị icon, thông báo rõ ràng và CTA `"Quét văn bản ngay"` (`→ 05`) kèm tùy chọn `"＋ Thêm từ mới"` (`→ 08`).
- **Bottom Nav:** Hiển thị (`Từ vựng` active).

#### `10` · Chi tiết thẻ từ
- **AppBar:** Có nút Back (`←`). Tiêu đề `"Chi tiết từ vựng"` / ngày lưu.
- **Thành phần UI:** Card thông tin từ (Tag trạng thái ôn tập, từ vựng, phiên âm + nút phát âm `volume_up`, nghĩa Việt/Anh), Card `Example`, Card `Learning history` (Lần ôn gần nhất, Lần ôn tiếp theo, Số lần nhớ đúng liên tiếp), nút `"Chỉnh sửa thẻ từ"` (`→ 08`), nút `"Xóa từ"`.
- **Delete Confirmation (`AlertDialog` — Mới bổ sung):** Nhấn `"Xóa từ"` mở `AlertDialog` xác nhận (*"Bạn có chắc muốn xóa từ này?"* với 2 nút `"Hủy"` và `"Xóa"`).

---

### Nhóm 4: Học tập (`11` – `15`)

#### `11` · Ôn tập từ vựng (Flashcard SRS)
- **AppBar:** Có nút **Back (`←`)** (không dùng nút Đóng `✕`). Mở từ Home thì Back về Home; mở từ tab Ôn tập thì Back về màn trước đó. Nếu đang có tiến trình ôn tập chưa lưu, hỏi xác nhận trước khi thoát.
- **Thành phần UI:** Tiến độ `Thẻ X / 18` + `ProgressBar` cập nhật theo tiến độ thực, thẻ `.flash` chạm để lật giữa mặt trước (Từ + Phiên âm) và mặt sau (Nghĩa Anh/Việt), 4 nút đánh giá SRS (`Chưa nhớ`, `Khó`, `Tốt`, `Dễ`).
- **Bottom Nav:** Ẩn để tập trung học.

#### `12` · Kết quả ôn tập
- **AppBar:** Có nút Back (`←`) về Home.
- **Thành phần UI:** Biểu tượng chúc mừng `🎉`, `"Làm tốt lắm!"`, Stat Grid 3 cột (`Số thẻ đã ôn`, `Độ chính xác`, `Thời gian học`), Card `"Tiến độ học tập"`, nút `"Về trang chủ"` (`→ 04`) và nút `"Luyện nói"` (`→ 13`). *(Không thêm lối vào AI Roleplay từ màn này.)*

#### `13` · Luyện nói
- **AppBar:** Có nút Back (`←`). Tiêu đề `"Luyện nói"`.
- **Thành phần UI:** Card câu mẫu (Tag level, câu mẫu, nút `"Nghe câu mẫu"` với icon `volume_up`), khung sóng âm, nút ghi âm (`mic` `"Bắt đầu nói"` / `stop` `"Dừng ghi âm"`), Card `Recognized speech` hiển thị transcript sau khi dừng ghi âm.
- **Nút `"Xem đánh giá"` (Mới bổ sung):** Chỉ xuất hiện/kích hoạt sau khi đã dừng ghi âm và có transcript; nhấn vào mới chuyển sang `14 · Đánh giá luyện nói` (không tự động chuyển).

#### `14` · Đánh giá luyện nói
- **AppBar:** Có nút Back (`←`) về `13`. Tiêu đề `"Kết quả luyện nói"`.
- **Thành phần UI:** Card điểm số (`82/100` + `ProgressBar`), Card `"Đối chiếu từng từ"` (tô xanh từ đúng, đỏ gạch chân từ cần kiểm tra), Card `"Gợi ý cải thiện"`, nút `"Thử lại"` (`→ 13`), nút `"Hoàn thành"` (`→ 04`).

#### `15` · AI Roleplay (Luyện hội thoại với AI)
- **AppBar:** Có nút Back (`←`) về `04 · Home`. Tiêu đề `"Luyện hội thoại với AI"`.
- **Thành phần UI:** Card tình huống (`Tại quán cà phê`), luồng chat bubble (AI trái, User phải), chip gợi ý trả lời nhanh, thanh nhập liệu + nút `"Gửi"`, ghi chú kết nối Internet/Backend.

---

### Nhóm 5: Hồ sơ & Hệ thống (`16` – `17`, `Edit Profile`)

#### `16` · Cá nhân (Hồ sơ)
- **AppBar / Header:** `"Hồ sơ của bạn"` / `"Hành trình học tập của bạn"`.
- **Thành phần UI:** Card hồ sơ (Avatar, tên `Alex Morgan`, ngày tham gia, nút `"Chỉnh sửa hồ sơ"` → mở trang `Edit Profile`), Stat Grid 3 cột (`Từ vựng`, `Thời gian học`, `Streak` từ dữ liệu tiến độ), Card tài khoản (`Cài đặt` → `17`).
- **Bottom Nav:** Hiển thị (`Cá nhân` active).
- **Lưu ý:** Không hiển thị biểu đồ hoạt động học tập, hoạt động trong tuần hay mục tiêu phút/ngày.

#### `Edit Profile` · Chỉnh sửa hồ sơ (Trang riêng — Mới bổ sung)
- **AppBar:** Có nút Back (`←`) về `16`, tiêu đề `"Chỉnh sửa hồ sơ"`. Nếu đã thay đổi tên hoặc ảnh đại diện nhưng chưa lưu, nhấn Back sẽ hiện `AlertDialog` xác nhận thoát.
- **Thành phần UI:** Khu vực chọn/đổi ảnh đại diện (Avatar lớn + nút `"Đổi ảnh đại diện"`), ô nhập `"Tên hiển thị"` (`Alex Morgan`), nút `"Lưu thay đổi"`. Không thêm các trường thông tin không cần thiết.

#### `17` · Cài đặt (Ngoại tuyến & Đồng bộ)
- **AppBar:** Có nút Back (`←`) về `16`. Tiêu đề `"Cài đặt"`.
- **Thành phần UI:** Card `"Ngoại tuyến & đồng bộ"` (trạng thái Offline, thanh dung lượng `72 MB`, `Divider`, trạng thái Cloud Sync, nút `"Đồng bộ ngay"`), Card `"Quyền ứng dụng"` (Máy ảnh, Micrô, Thông báo), ghi chú Offline vs Online.
- **Bottom Nav:** Hiển thị (`Cá nhân` active).

---

## 3. Ma trận trạng thái màn hình (Loading / Empty / Error / Success)

| Nhóm / Màn hình | Loading | Empty | Error | Success |
| :--- | :--- | :--- | :--- | :--- |
| **`01` Splash** | Thanh progress + text khởi tạo | — | Lỗi đọc session local → chuyển về `03` hoặc `04` (Guest) | Chuyển `02` (lần đầu) hoặc `04` / `03` |
| **`03` Auth** | Spinner trong nút khi gọi API đăng nhập / đăng ký / gửi mail | — | Lỗi validate tại field hoặc thông báo sai email/mật khẩu | Điều hướng vào `04 · Home` |
| **`04` Home** | Skeleton/Shimmer cho Stat Grid & Word Card | Chưa có từ gần đây → hiện gợi ý quét từ đầu tiên | Lỗi tải dữ liệu local → hiển thị thông báo + nút thử lại | Hiển thị đủ số liệu & danh sách từ mới |
| **`05` Camera OCR** | Khởi tạo Camera / đang xử lý nhận diện ảnh | Không phát hiện chữ trong ảnh → nhắc chụp lại rõ hơn | Từ chối quyền Máy ảnh → hiện hướng dẫn mở Cài đặt hệ thống | Chuyển sang `06` với văn bản nhận diện |
| **`06` OCR Result** | Đang phân tích từ vựng | Không có từ nào được chọn → disable nút `"Lưu các từ đã chọn"` | Lỗi tra nghĩa từ điển (khi offline) → cho phép lưu từ + tự nhập nghĩa ở `08` | Chọn từ & lưu sang `08` |
| **`08` Tạo/Sửa thẻ** | Đang lưu vào Local DB | — | Validate từ vựng & nghĩa không được để trống (lỗi ngay dưới field) | Toast thành công + quay về `09` / `10` |
| **`09` Kho từ vựng** | Loading danh sách từ | **Empty State:** Chưa có từ nào (hoặc tìm không thấy) + CTA `"Quét văn bản ngay"` | Lỗi đọc Local DB | Hiển thị danh sách thẻ từ đã lọc |
| **`11` Ôn tập SRS** | Đang tải hàng đợi thẻ đến hạn | Không có thẻ đến hạn → thông báo đã hoàn thành hôm nay + CTA về Home | Lỗi lưu lịch ôn | Hoàn tất phiên → chuyển `12` |
| **`13` / `14` Luyện nói** | Đang khởi tạo STT / đang chấm khớp từ | Chưa nói hoặc transcript rỗng → nhắc thử lại, chưa bật nút `"Xem đánh giá"` | Từ chối quyền Micrô hoặc mất mạng (nếu STT cần mạng) | Hiện transcript + nút `"Xem đánh giá"` → `14` |
| **`15` AI Roleplay** | Typing indicator `"AI đang trả lời..."` | Trạng thái mở đầu hội thoại với lời chào của AI | Mất kết nối Internet / lỗi Backend → hiện banner lỗi + nút gửi lại | Hiển thị tin nhắn phản hồi từ AI |
| **`17` Cài đặt** | Trạng thái `"Đang đồng bộ..."` trên nút `"Đồng bộ ngay"` | — | Lỗi đồng bộ đám mây (mất mạng / hết phiên) → tag đỏ + thông báo | Tag xanh dương `"Đã đồng bộ"` + cập nhật thời gian |
