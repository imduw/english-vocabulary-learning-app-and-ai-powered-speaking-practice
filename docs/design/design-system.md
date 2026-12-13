# Hệ thống thiết kế (Design System) — Lexi

Tài liệu này quy định toàn bộ Design Tokens và UI Components cho ứng dụng **Lexi** trên Android và iOS, trích xuất chính xác từ [lexi_uxui_interactive_prototype.html](file:///d:/Dev/Projects/english-vocabulary-learning-app-and-ai-powered-speaking-practice/docs/design/reference/lexi_uxui_interactive_prototype.html) kết hợp các quy chuẩn Material Icons, AppBar, Bottom Sheet và Dialog đã thống nhất.

---

## 1. Bảng màu (Color Palette)

### 1.1. Màu thương hiệu & Màu chính (Brand & Primary)
| Token | Giá trị Hex / Gradient | Vai trò sử dụng |
| :--- | :--- | :--- |
| `--primary` | `#5267E8` | Nút chính, tab active, link, viền focus, progress bar fill, text nhấn mạnh, nút đánh giá `Dễ` |
| `--primary-dark` | `#4054D5` | Trạng thái hover / pressed của Primary Button |
| `--primary-soft` | `#EEF0FF` | Nền `.btn.soft`, nền `.iconbox`, nền `.tag.blue`, nền `.chip.active`, nền `.choice:hover/focus` |
| Brand Logo Gradient | `linear-gradient(135deg, #6478F1, #8B9AFF)` | Nền logo `L` |
| Hero Card Gradient | `linear-gradient(135deg, #5369E9, #8292FF)` | Nền Hero Card ở `04 · Home` |
| Flashcard Gradient | `linear-gradient(145deg, #F0F2FF, #FFFFFF)` | Nền thẻ `.flash` ở `11` (viền `#E1E5FF`) |
| Onboarding Illustration | `linear-gradient(145deg, #E7EAFF, #F7F8FF)` | Khung minh họa ở `02` |
| Scan Area Gradient | `linear-gradient(145deg, #DCE8E2, #F5EAD9)` | Nền vùng camera giả lập `.scan-area` ở `05` |

### 1.2. Màu trung tính (Neutrals & Surfaces)
| Token | Giá trị Hex | Vai trò sử dụng |
| :--- | :--- | :--- |
| `--bg` | `#F4F6FB` | Nền tổng thể Design System |
| Screen Background | `#FBFCFF` | Nền màn hình ứng dụng di động |
| `--surface` | `#FFFFFF` | Nền Card, Input, Bottom Nav, Bottom Sheet, Dialog, Chip mặc định, Chat bubble AI |
| `--ink` | `#182230` | Màu chữ chính (body, heading, label giá trị) |
| Secondary Text | `#536174` | Màu chữ nghĩa (`.meaning`) và `.label` |
| Muted / Secondary | `#687589` | Màu chữ chip, pill |
| `--muted` | `#718096` | Màu chữ phụ (`.kicker`, `.eyebrow`, `.phonetic`, `.note`, `.stat span`) |
| Inactive Tab / Label | `#9AA5B4` | Màu tab Bottom Nav chưa active, chữ phân cách `"hoặc"` |
| `--line` | `#E8EDF3` | Màu viền Card, Input, Chip, Divider (`1px`), Bottom Nav top border |
| Progress Track | `#EDF0F6` | Nền thanh `.progress` |
| Toast / Overlay Dark | `#202938` | Nền Toast thông báo và backdrop mờ cho Modal/Bottom Sheet |

### 1.3. Màu ngữ nghĩa (Semantic Colors)
| Token | Nền (Soft) | Chữ / Nút chính | Vai trò sử dụng |
| :--- | :--- | :--- | :--- |
| Success | `--mint`: `#DFF7EE` (và `#E3F7EF` cho sóng âm khi ghi âm xong) | `--green`: `#16865F` | Tag `Đã học`, `Mới`, `Ready`, `98% confidence`, nút `Tốt` (`11`), chữ đúng (`14`) |
| Warning | `--orange-soft`: `#FFF3DF` | `#B7791F` (text tag), `--orange`: `#F4A340`, `#E8A13D` (nút `Khó`) | Tag `Đến hạn`, `ĐẾN LỊCH ÔN TẬP`, `Không bắt buộc`, nút `Khó` (`11`) |
| Error / Danger | `--red-soft`: `#FFF0F1` | `--red`: `#D95B65` | Tag `Error`, nút `Chưa nhớ` (`11`), nút `Dừng ghi âm` (`13`), nút `Xóa` (`AlertDialog`), chữ sai (`14`), viền lỗi Input |
| Info / Synced | `--primary-soft`: `#EEF0FF` | `--primary`: `#5267E8` | Tag `Đã đồng bộ`, `TÍNH TỪ`, `CHẠM ĐỂ LẬT THẺ`, `LEVEL A2`, `X selected` |

---

## 2. Typography

- **Font chữ chính:** `Inter` (fallback system sans-serif: `ui-sans-serif, system-ui, -apple-system, "Segoe UI", sans-serif`), cỡ cơ sở `14px`, `line-height: 1.5`.
- **Font chữ trích dẫn / văn bản OCR:** `Georgia, serif` (dùng trong `.paper` màn `05`, văn bản OCR màn `06`, ngữ cảnh gốc màn `07`).

| Cấp độ | Kích thước | Độ đậm | Thuộc tính khác | Vị trí xuất hiện |
| :--- | :--- | :--- | :--- | :--- |
| Brand / Display | `34px` / `29px–30px` | `850` / `800` | `letter-spacing: -1.5px` (Splash) | Wordmark `lexi.` (`01`), từ chính (`07`, `10`, `11`) |
| Score Display | `36px` | `850` | `color: #5267E8` | Điểm `82/100` (`14`) |
| Screen Title (`h2`) | `22px`–`27px` | `700`–`800` | `letter-spacing: -0.6px` | `.screen-head h2` (`22px`), Onboarding (`25px`), Kết quả (`27px`) |
| Hero / Stat / Word | `17px`–`20px` | `750`–`800` | `line-height: 1.25` (Hero) | `.hero h3` (`20px`), `.stat strong` (`20px`), `.word` (`17px`), câu mẫu (`19px`, `750`) |
| Section Title | `14px` | `800` | — | `.section-title` |
| Body / Meaning / Input | `12px`–`13px` | `400`–`500` | `line-height: 1.5`–`1.9` | `.meaning`, `.input`, `.choice`, `.bubble`, `.btn` (`12px`, `700`) |
| Caption / Label / Phonetic | `11px`–`12px` | `400`–`700` | — | `.kicker` (`12px`), `.phonetic` (`11px`), `.note` (`11px`), `.label` (`11px`, `700`), `.link` (`11px`, `700`) |
| Tag / Chip / Micro | `9px`–`10px` | `700`–`800` | `white-space: nowrap` | `.tag` (`10px`), `.chip` (`10px`), `.tab` (`9px`) |

---

## 3. Spacing, Border Radius & Shadows

- **Spacing Scale:** `4 / 8 / 12 / 16 / 24 / 32px` (bội số 4/8).
- **Screen Padding:** Trên `17px`, Trái/Phải `20px`, Dưới `82px` (chừa Bottom Nav) hoặc `24px` (không có Bottom Nav).
- **Touch Target tối thiểu:** `44 × 44 dp` cho mọi nút bấm, icon button (Back, Close, TTS, Flash).
- **Border Radius:**
  - `999px` / `50%`: Tag, Chip, Avatar, nút Chụp ảnh (`05`).
  - `22px–26px`: Hero Card (`22px`), Flashcard (`23px`), Bottom Sheet top corners (`24px`), Onboarding illustration (`24px`), Logo Splash (`26px`).
  - `18px–20px`: `.card` (`18px`), `.scan-area` (`20px`), `AlertDialog` (`18px–20px`).
  - `15px–16px`: `.stat` (`15px`), `.bubble` (`15px`), `.meter` (`16px`).
  - `12px–13px`: `.btn`, `.input`, `.choice`, `.iconbox` (`13px`), Toast (`12px`).
  - `7px–9px`: `.paper` (`7px`), `.progress` (`9px`).
- **Shadows & Borders:**
  - Card & Input dùng viền phẳng `1px solid #E8EDF3`.
  - `.divider`: Đường kẻ ngang `1px`, màu `#E8EDF3`, `margin: 14px 0`.
  - Input Focus ring: `0 0 0 3px #5267E81A`.
  - Toast / Bottom Sheet / Dialog elevation nhẹ: `0 8px 25px rgba(0, 0, 0, 0.13)` / `0 18px 55px rgba(26, 38, 70, 0.12)`.

---

## 4. Icons (Quy chuẩn Material Icons / Material Symbols)

Theo nguyên tắc đã thống nhất, **tất cả icon chức năng phải sử dụng Material Icons / Material Symbols** (cả trong Prototype HTML và Flutter). Chỉ giữ emoji cho yếu tố cảm xúc/minh họa (`👋`, `🎉`, `🔥`).

| Chức năng | Tên Material Symbol / Icon | Kích thước đề xuất |
| :--- | :--- | :--- |
| Bottom Nav — Home | `home` | `22px` |
| Bottom Nav — Từ vựng | `menu_book` / `library_books` | `22px` |
| Bottom Nav — Ôn tập | `style` / `psychology` | `22px` |
| Bottom Nav — Cá nhân | `person` | `22px` |
| Quay lại (AppBar Back) | `arrow_back` | `22px` |
| Đóng (Bottom Sheet / Dialog) | `close` | `20px` |
| Quét văn bản (OCR) | `photo_camera` | `20px–22px` |
| Ôn tập từ vựng | `psychology` | `20px–22px` |
| Luyện hội thoại AI | `forum` / `smart_toy` | `20px–22px` |
| Luyện nói / Ghi âm | `mic` (dừng: `stop`) | `18px–20px` |
| Phát âm (TTS) | `volume_up` | `18px` |
| Flash Camera | `flash_on` | `18px` |
| Thư viện ảnh | `photo_library` | `18px` |
| Tìm kiếm | `search` | `18px` |
| Thêm mới / Chỉnh sửa / Xóa | `add` / `edit` / `delete_outline` | `18px` |
| Gợi ý / Hoàn thành | `lightbulb_outline` / `check` | `18px` |
| Quán cà phê (Roleplay) | `local_cafe` | `20px` |

---

## 5. Buttons, Inputs, Cards & Modals

### 5.1. Buttons
- **Primary (`.btn`):** Nền `#5267E8`, chữ `#FFFFFF`, radius `12px`, `padding: 11px 15px`, `font-weight: 700`, `font-size: 12px`.
- **Light (`.btn.light`):** Nền `#FFFFFF`, chữ `#5267E8` (trên Hero Card).
- **Outline (`.btn.outline`):** Nền `#FFFFFF`, chữ `#182230`, viền `1px solid #E8EDF3`.
- **Soft (`.btn.soft`):** Nền `#EEF0FF`, chữ `#5267E8`.
- **Danger (`AlertDialog` / Stop Record):** Nền `#D95B65`, chữ `#FFFFFF`.
- **Disabled:** Giảm opacity (`0.45`), không nhận sự kiện chạm.

### 5.2. Input Fields (5 trạng thái)
- **Default:** Nền `#FFFFFF`, viền `1px solid #E8EDF3`, radius `12px`, padding `12px 13px`.
- **Focus:** Viền `#5267E8` + shadow `0 0 0 3px #5267E81A`.
- **Error:** Viền `#D95B65` + text thông báo lỗi `11px` màu `#D95B65` ngay dưới input.
- **Disabled:** Nền `#F4F6FB`, chữ `#9AA5B4`.
- **Loading:** Có indicator nhỏ bên phải input (ví dụ khi đang kiểm tra/tìm kiếm).

### 5.3. Navigation, Bottom Sheet & Dialog Components
- **AppBar (Màn hình con):** Gồm nút `IconButton(arrow_back)` (`44×44dp`) bên trái, tiêu đề (`22px` bold) + subtitle (`.kicker`), không dùng chung nút `✕` cho các màn hình điều hướng dạng push.
- **Bottom Navigation Bar:** Cao `66px`, nền `#FFFFFF`, viền trên `1px solid #E8EDF3`, 4 tab dàn đều.
- **Bottom Sheet (`07 · Chi tiết từ vựng`):**
  - Chiều cao `65–80%` viewport, nền `#FFFFFF`, bo góc trên `24px` (`border-radius: 24px 24px 0 0`).
  - Gồm drag handle (`36×4px`, `#E8EDF3`) ở trên cùng, nút đóng `close` ở góc phải trên, vùng nội dung cuộn được.
- **AlertDialog (Xác nhận xóa / Xác nhận thoát chưa lưu):**
  - Nền `#FFFFFF`, radius `18px`, padding `20px`, tiêu đề `16px` bold, mô tả `13px` màu `#536174`, 2 nút hành động (`Hủy` outline/text và `Xóa` / `Thoát` màu `#D95B65`).
