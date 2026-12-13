# Kế hoạch triển khai Flutter (Flutter Implementation Plan) — Lexi

Tài liệu này mô tả kiến trúc Flutter, cấu trúc thư mục, danh sách Widget tái sử dụng, các packages đề xuất, thứ tự triển khai, phụ thuộc giữa các feature và tiêu chí nghiệm thu (Acceptance Criteria) cho ứng dụng **Lexi** trên Android và iOS tại `app/frontend/flutter_app/`.

> **Lưu ý:** Không nhúng API Key (AI/LLM, dịch vụ ngoài) trực tiếp trong mã nguồn Flutter. Mọi yêu cầu AI Roleplay và dịch vụ nhạy cảm phải đi qua Backend / Supabase Edge Functions.

---

## 1. Kiến trúc & Cấu trúc thư mục (Feature-First + Clean Layering)

Áp dụng kiến trúc **Feature-First** kết hợp phân tách 3 lớp rõ ràng trong từng feature (`presentation` → `application/domain` → `data`) để dễ bảo trì, test và mở rộng tích hợp Supabase, OCR, AI:

```text
app/frontend/flutter_app/lib/
├── main.dart                         # Khởi tạo binding, env config, ProviderScope
├── app/
│   ├── app.dart                      # MaterialApp.router + AppTheme
│   ├── router.dart                   # GoRouter + StatefulShellRoute + Back guard
│   └── di.dart                       # Dependency Injection / Riverpod providers gốc
├── core/
│   ├── theme/
│   │   ├── app_colors.dart           # #5267E8, #FBFCFF, #F4F6FB, semantic colors
│   │   ├── app_typography.dart       # Inter + Georgia serif (trích dẫn OCR)
│   │   ├── app_spacing.dart          # 4/8/12/16/24/32dp & Radius tokens (12–24dp)
│   │   └── app_theme.dart            # ThemeData dùng chung Android & iOS
│   ├── widgets/                      # Reusable UI Kit (Section 2)
│   ├── services/
│   │   ├── local_db_service.dart     # Offline-first SQLite/Drift
│   │   ├── tts_service.dart          # Text-to-Speech
│   │   ├── stt_service.dart          # Speech-to-Text
│   │   ├── ocr_service.dart          # ML Kit Text Recognition
│   │   ├── permission_service.dart   # Camera, Microphone, Notifications
│   │   └── sync_service.dart         # Hàng đợi đồng bộ Supabase khi có mạng
│   ├── network/
│   │   ├── supabase_client.dart      # Kết nối Supabase (Auth, DB, Edge Functions)
│   │   └── connectivity_service.dart # Theo dõi trạng thái Online/Offline
│   └── utils/
│       ├── validators.dart           # Validate Email, Password, Flashcard form
│       └── word_diff.dart            # Thuật toán đối chiếu transcript theo từ
└── features/
    ├── splash/                       # 01 · Splash (presentation, logic)
    ├── onboarding/                   # 02 · Onboarding 3 trang
    ├── auth/                         # 03 · Login, 03a · Register, 03b · Forgot Password, Guest
    ├── home/                         # 04 · Home + Learning Plan (Full Screen)
    ├── ocr/                          # 05 · Quét văn bản, 06 · OCR Result (inline edit), 07 · Word Detail Sheet
    ├── vocabulary/                   # 08 · Tạo/Sửa thẻ, 09 · Kho từ vựng (Empty State), 10 · Chi tiết thẻ
    ├── review/                       # 11 · Ôn tập SRS, 12 · Kết quả ôn tập
    ├── speaking/                     # 13 · Luyện nói, 14 · Đánh giá luyện nói
    ├── roleplay/                     # 15 · AI Roleplay Chat
    └── profile/                      # 16 · Cá nhân, Edit Profile (Full Screen), 17 · Cài đặt & Đồng bộ
```

Mỗi thư mục trong `features/<feature_name>/` chia thành:
- `data/`: `models/`, `datasources/` (local & remote), `repositories/`
- `application/` (hoặc `providers/`): State Notifiers / Controllers xử lý business logic
- `presentation/`: `screens/`, `widgets/`, `sheets/`

---

## 2. Danh sách Reusable Widgets (`core/widgets/`)

| Widget | Mô tả & Tham số chính | Màn hình sử dụng |
| :--- | :--- | :--- |
| `LexiAppBar` | AppBar chuẩn, tự động hiện nút Back (`Icons.arrow_back`, touch target ≥ 44dp) khi `showBack: true`, tiêu đề + subtitle | Tất cả màn hình con (`03a`–`17`, `Learning Plan`, `Edit Profile`) |
| `LexiBottomNavBar` | 4 tab (`Home`, `Từ vựng`, `Ôn tập`, `Cá nhân`) với Material Icons, cao `66dp` | `04`, `09`, `16`, `17` |
| `LexiButton` | Các variant: `primary`, `light`, `outline`, `soft`, `danger`, `small`, `fullWidth`, hỗ trợ `isLoading` & `disabled` | Toàn bộ app |
| `LexiCard` | Container nền `#FFFFFF`, viền `1px #E8EDF3`, radius `18`, padding `16`, hỗ trợ `onTap` | Toàn bộ app |
| `LexiHeroCard` | Card gradient `#5369E9 → #8292FF`, radius `22`, vòng tròn trang trí góc phải | `04 · Home` |
| `LexiTextField` | Input/TextArea hỗ trợ 5 trạng thái (`default`, `focus`, `error`, `disabled`, `loading`) | `03`, `06` (inline), `08`, `09` (search), `15`, `Edit Profile` |
| `LexiTag` & `LexiFilterChip` | Badge ngữ nghĩa (`success`, `warning`, `error`, `info`) và Chip chọn lọc | `02`, `06`, `07`, `09`, `10`, `11`, `13`, `17` |
| `LexiProgressBar` | Thanh tiến độ cao `7dp`, bo tròn `9dp` | `01`, `11`, `12`, `14`, `17` |
| `StatGridRow` & `StatCard` | Lưới 3 cột hiển thị chỉ số + nhãn | `04`, `12`, `16` |
| `WordListCard` | Card từ vựng chuẩn (IconBox `Aa`, từ, phiên âm, nghĩa, `LexiTag`) | `04`, `09` |
| `LexiIconBox` | Khung `42×42`, radius `13`, nền `#EEF0FF`, icon `#5267E8` | `04`, `08`, `14`, `15`, `Learning Plan` |
| `LexiConfirmDialog` | `AlertDialog` xác nhận dùng chung cho **Xóa từ** (`10`) và **Thoát khi chưa lưu** (`06`, `08`, `11`, `Edit Profile`) | `06`, `08`, `10`, `11`, `Edit Profile` |
| `LexiBottomSheet` | Wrapper `showModalBottomSheet` cao `65–80%`, bo góc trên `24`, drag handle, nút đóng `Icons.close` | `07 · Chi tiết từ vựng` |
| `LexiEmptyState` | Khối trạng thái trống kèm icon, tiêu đề, mô tả và CTA | `09`, `11` |

---

## 3. Danh sách Packages cần thiết (`pubspec.yaml`)

| Nhóm | Package đề xuất | Mục đích sử dụng |
| :--- | :--- | :--- |
| **State Management & DI** | `flutter_riverpod` | Quản lý state tách biệt UI/Logic, hỗ trợ AsyncValue cho API & Local DB |
| **Navigation** | `go_router` | Điều hướng declarative, `StatefulShellRoute` cho Bottom Nav, hỗ trợ Android back & iOS swipe |
| **Backend & Auth** | `supabase_flutter` | Auth (`03`), Cloud Sync (`17`), gọi Edge Functions cho AI Roleplay (`15`) |
| **Local Database (Offline-first)** | `drift` + `sqlite3_flutter_libs` (hoặc `isar`) | Lưu trữ từ vựng, lịch sử học, hàng đợi đồng bộ offline (`08`, `09`, `10`, `11`, `17`) |
| **Key-Value Storage** | `shared_preferences` / `flutter_secure_storage` | Lưu cờ Onboarding, chế độ Guest, token phiên |
| **Camera & OCR** | `camera`, `image_picker`, `google_mlkit_text_recognition` | Chụp ảnh, chọn ảnh từ thư viện, nhận diện văn bản tiếng Anh trên thiết bị (`05`, `06`) |
| **Audio (TTS & STT)** | `flutter_tts`, Deepgram streaming STT (Android) | Phát câu mẫu (`13`) và nhận diện lời nói trực tiếp (`13`) |
| **Permissions & Network** | `permission_handler`, `connectivity_plus` | Xin quyền Máy ảnh/Micrô/Thông báo (`05`, `13`, `17`) và kiểm tra kết nối mạng |
| **Typography & UI** | `google_fonts` (hoặc bundle font `Inter`) | Đảm bảo font `Inter` nhất quán trên Android & iOS |

---

## 4. Thứ tự triển khai & Phụ thuộc giữa các Feature

```mermaid
flowchart LR
    F0["1. Core Theme & UI Kit + Router"] --> F1["2. Splash & Onboarding (01, 02)"]
    F1 --> F2["3. Auth & Guest Mode (03, 03a, 03b)"]
    F2 --> F3["4. Local DB + Vocabulary CRUD (08, 09, 10)"]
    F3 --> F4["5. Home & Learning Plan (04, LP)"]
    F3 --> F5["6. Review SRS (11, 12)"]
    F3 --> F6["7. OCR Scan, Result & Sheet (05, 06, 07)"]
    F4 --> F7["8. Speaking & Feedback (13, 14)"]
    F4 --> F8["9. AI Roleplay (15)"]
    F2 --> F9["10. Profile, Edit Profile & Settings Sync (16, EP, 17)"]
    F3 --> F9
```

### Thứ tự triển khai chi tiết (7 Sprint / Giai đoạn nhỏ)
1. **Bước 1 — Core & Design System:** `app_colors`, `app_typography`, `app_spacing`, `app_theme`, `core/widgets/`, `go_router` + `PopScope` xử lý Back & Unsaved Dialog.
2. **Bước 2 — Khởi động & Tài khoản:** `01 · Splash` → `02 · Onboarding (3 trang)` → `03 · Auth` (`03a · Đăng ký`, `03b · Quên mật khẩu`, chế độ Guest).
3. **Bước 3 — Dữ liệu Offline & Kho từ vựng:** `LocalDbService` → `09 · Kho từ vựng` (Search, Filter, Empty State) → `08 · Tạo/Sửa thẻ từ` → `10 · Chi tiết thẻ từ` (TTS + Delete Dialog).
4. **Bước 4 — Trang chủ & Kế hoạch học:** `04 · Home` (Hero Card mới, 3 Action Cards, Stat Grid) → `Learning Plan` (Full Screen 4 bước).
5. **Bước 5 — Ôn tập Spaced Repetition:** `11 · Ôn tập từ vựng` (Flip animation, thuật toán SRS, Back confirmation) → `12 · Kết quả ôn tập`.
6. **Bước 6 — Nhận diện văn bản OCR:** `05 · Quét văn bản` (Camera + Gallery + Flash + Permission) → `06 · OCR Result` (chọn từ + sửa inline TextArea) → `07 · Chi tiết từ vựng` (Bottom Sheet).
7. **Bước 7 — Luyện nói, AI Roleplay & Hồ sơ/Đồng bộ:** `13 · Luyện nói` (TTS + STT + nút `"Xem đánh giá"`) → `14 · Đánh giá luyện nói` → `15 · AI Roleplay` (Supabase Edge Function) → `16 · Cá nhân` + `Edit Profile` → `17 · Cài đặt & Đồng bộ`.

---

## 5. Tiêu chí nghiệm thu (Acceptance Criteria) cho từng Feature

| Feature | Tiêu chí nghiệm thu (Acceptance Criteria) |
| :--- | :--- |
| **Core, Theme & Navigation** | - Màu sắc, font chữ, spacing, border radius khớp `design-system.md`.<br>- Toàn bộ icon chức năng dùng Material Icons/Symbols.<br>- Touch target mọi nút bấm ≥ `44×44dp`.<br>- Home không có nút Back; mọi màn hình con có nút Back hoạt động đúng với Android System Back và iOS swipe-back.<br>- Thoát form đang sửa dở (`06` inline, `08`, `Edit Profile`) hoặc phiên ôn dở (`11`) đều hiện `AlertDialog` xác nhận. |
| **Splash & Onboarding (`01`, `02`)** | - `01` kiểm tra session & cờ lần đầu sử dụng, tự điều hướng không giữ quá lâu.<br>- `02` hiển thị đủ 3 trang (`01/03`, `02/03`, `03/03`), vuốt mượt, `Skip` vào `04`, hoàn tất trang 3 vào `03`. |
| **Authentication (`03`, `03a`, `03b`)** | - Validate Email & Password hiển thị lỗi ngay dưới field.<br>- Chuyển qua lại được giữa Đăng nhập (`03`), Đăng ký (`03a`) và Quên mật khẩu (`03b`) với nút Back.<br>- Nhấn `"Tiếp tục không cần tài khoản"` vào thẳng `04` ở chế độ Local/Guest. |
| **Home & Learning Plan (`04`, `LP`)** | - `04` hiển thị Hero Card mới (*"Sẵn sàng học hôm nay?"*), không có mục tiêu phút/ngày.<br>- Có đủ 3 Action Cards: `Quét văn bản thực tế` (`05`), `Ôn tập từ vựng` (`11`), `Luyện hội thoại với AI` (`15`).<br>- `Learning Plan` mở dạng Full Screen có nút Back, hiển thị 4 bước gợi ý, cho phép đánh dấu hoàn thành trong phiên và điều hướng đúng CTA. |
| **OCR & Word Sheet (`05`, `06`, `07`)** | - Xin quyền Máy ảnh theo ngữ cảnh khi vào `05`; từ chối quyền có thông báo hướng dẫn mở Cài đặt.<br>- Chụp ảnh hoặc chọn ảnh từ thư viện đều trả về text ở `06`.<br>- Bấm `"Chỉnh sửa văn bản"` chuyển đoạn văn thành `TextArea` inline với `"Hủy"` (hoàn tác) và `"Xong"` (cập nhật).<br>- Chạm từ highlight mở `07` dạng `showModalBottomSheet` (65–80% chiều cao, bo 2 góc trên, nút `✕`, vuốt xuống để đóng, nghe TTS, nút lưu sang `08`). |
| **Vocabulary (`08`, `09`, `10`)** | - `09` lọc theo chip (`Tất cả`, `Mới`, `Đến hạn`, `Đã học`) và tìm kiếm theo thời gian thực.<br>- Khi không có từ vựng, `09` hiển thị Empty State với CTA dẫn tới `05`.<br>- Chạm Word Card mở `10`, nghe được TTS, mở `08` để sửa, và bấm `"Xóa từ"` hiện `AlertDialog` xác nhận trước khi xóa.<br>- Hoạt động đầy đủ khi thiết bị Offline. |
| **Review SRS (`11`, `12`)** | - Chạm Flashcard lật mượt giữa mặt trước và mặt sau.<br>- Đánh giá 4 mức (`Chưa nhớ`, `Khó`, `Tốt`, `Dễ`) cập nhật đúng ngày ôn tiếp theo trong Local DB và tăng tiến độ.<br>- Hoàn thành phiên chuyển sang `12`, hiển thị thống kê phiên và 2 CTA (`Về trang chủ`, `Luyện nói`). |
| **Speaking (`13`, `14`)** | - Dùng `flutter_tts` phát câu mẫu tiếng Anh; Android dùng Deepgram streaming STT qua backend cấp token.<br>- Xin quyền Microphone khi bắt đầu; hiển thị lỗi khi quyền/dịch vụ/mạng không khả dụng và không cho xem kết quả nếu transcript rỗng.<br>- **Không** tự chuyển màn hình; chỉ chuyển sang `14` khi người dùng bấm `"Xem đánh giá"`.<br>- `14` căn chỉnh từ theo đúng thứ tự và tô màu xanh/đỏ; điểm chỉ là ước tính độ khớp transcript, không phải chấm ngữ âm chuyên sâu.<br>- Không lưu audio; STT cần Internet. STT trên Web/iOS chưa được tích hợp hoặc nghiệm thu.<br>- Người dùng xác nhận nghe được TTS, dùng microphone và nhận nội dung thoại trên điện thoại Android thật. Android 17 emulator cũng xác nhận TTS phát hoàn tất và dừng khi điều hướng; chưa có biên bản các ca từ chối quyền/mất mạng hoặc thông tin model thiết bị. |
| **AI Roleplay (`15`)** | - Chỉ truy cập từ Action Card trên `04 · Home` (và bước 3 Learning Plan).<br>- Gửi tin nhắn & quick-reply chips gọi qua Supabase Edge Function (không chứa API key trong app).<br>- Khi mất mạng, hiển thị trạng thái lỗi rõ ràng và cho phép thử lại. |
| **Profile & Settings (`16`, `EP`, `17`)** | - `16` không hiển thị biểu đồ hoạt động hay mục tiêu phút/ngày.<br>- `Edit Profile` mở Full Screen, đổi được tên hiển thị & ảnh đại diện, có nút `"Lưu thay đổi"` và xác nhận thoát nếu chưa lưu.<br>- `17` hiển thị đúng trạng thái Offline/Sync, quyền hệ thống và kích hoạt đồng bộ khi bấm `"Đồng bộ ngay"`. |
