# Bối cảnh Agent — English Vocabulary Learning & AI Speaking Practice

## Snapshot và độ chính xác

- **Repository:** `imduw/english-vocabulary-learning-app-and-ai-powered-speaking-practice`
- **Snapshot dùng để phân tích:** nhánh `develop`, commit `da72faf4ba20583be9dc4bd9771ddb85db15c57e` (`Merge pull request #54 from imduw/feature/flutter-ui-core`)
- **Nhánh tài liệu:** `docs/agent-context`, được fast-forward an toàn để dựa trên snapshot `develop` nói trên.
- **Ngày snapshot:** 2026-12-10
- Tài liệu này ghi lại bằng chứng từ source/API/docs tại snapshot trên. Đây là tài liệu bàn giao, không phải quyết định kiến trúc đã được phê duyệt và cũng không khẳng định ứng dụng đã tích hợp hoàn chỉnh. Hãy kiểm tra source, OpenAPI và migration hiện tại trước khi dựa vào bất kỳ thông tin nào.
- Snapshot mới có `docs/design/` với design system, screen inventory, user flows và Flutter implementation plan; tài liệu backend/data/Supabase vẫn nằm trong `docs/cam/`.
- Quy ước trạng thái: **Implemented** = đã có phần triển khai trong source; **Partially Implemented** = đã có một lớp nhưng chưa nối xuyên suốt; **Mocked** = UI/luồng chạy bằng dữ liệu hoặc phản hồi giả/canned demo, không phải dịch vụ thật; **Not Implemented** = chưa tìm thấy triển khai chức năng. Chỉ có UI không đủ để kết luận đã tích hợp.
- Nhãn trong bảng tích hợp đánh giá trạng thái end-to-end của feature. Tests dùng `MockClient` chỉ xác minh client với fixture, không chứng minh integration với Backend thật.

## A. Tổng quan dự án

Sản phẩm hướng tới hỗ trợ người học tiếp thu từ vựng tiếng Anh trong ngữ cảnh thực tế bằng flashcard, OCR, lặp lại ngắt quãng và luyện nói có AI, bao gồm roleplay. Repository có backend NestJS và ứng dụng Flutter. Tại snapshot này Flutter có app shell, router, UI và một số luồng local; một số client Auth/Offline Sync/ML Kit đã được thêm nhưng có mismatch contract/wiring, nên không thể kết luận tích hợp end-to-end.

**Stack đã xác minh trong source**

- **Frontend:** Flutter/Dart; `README.md` nêu Android và Web là nền tảng mục tiêu. `app/frontend/flutter_app/pubspec.yaml` có Flutter, Riverpod, GoRouter, SQLite (`sqflite*`), HTTP, secure storage, connectivity, camera/image picker, Google ML Kit text recognition và `flutter_tts`. STT dùng audio capture Android và Deepgram streaming qua token tạm thời từ Backend; AI client không chứa Gemini key.
- **Backend:** NestJS/TypeScript, PostgreSQL (`pg`), Supabase Auth/JWT verification, OpenAPI 3.0.3. Dependency/script ở `app/backend/package.json`; kiểm tra cấu hình môi trường ở `app/backend/src/config.ts`.
- **Speech:** Backend cấp Deepgram token tạm thời cho user đã xác thực; Flutter Android gửi PCM trực tiếp tới Deepgram qua WebSocket. Web/iOS chưa được hỗ trợ theo tài liệu hiện tại.
- **OCR:** Backend Tesseract (native hoặc Tesseract.js/WASM, có cấu hình lựa chọn); xử lý ảnh chạy phía server.
- **AI:** Backend có Gemini provider cho giải thích/tạo ví dụ từ vựng và hội thoại roleplay; Flutter có client cho vocabulary AI và roleplay. Không có backend AI Speaking hoặc đánh giá phát âm; chất lượng hội thoại nhiều lượt/SLA chưa được xác minh đầy đủ.

**Bản đồ repository**

| Đường dẫn | Mục đích |
|---|---|
| `app/frontend/flutter_app/lib/main.dart` | Khởi chạy `LexiApp` trong Riverpod `ProviderScope` |
| `app/frontend/flutter_app/lib/src/app/` | App shell và GoRouter routes |
| `app/frontend/flutter_app/lib/src/features/` | Auth, profile, vocabulary, review, OCR, speaking, roleplay UI/controllers |
| `app/frontend/flutter_app/lib/src/data/` | SQLite offline, local repository, sync API/queue/worker |
| `app/frontend/flutter_app/lib/src/core/network/` | API origin config, connectivity, secure token storage |
| `app/frontend/flutter_app/test/` | Widget/flow tests, local DB tests và HTTP client tests dùng mock |
| `app/backend/src/` | NestJS modules, API controllers/services, auth, OCR, sync, progress |
| `app/backend/api/openapi.json` | OpenAPI 3.0.3 contract, version `0.9.0-draft` |
| `app/backend/database/migrations/` | Các migration PostgreSQL cho schema/access/sync/progress/tag |
| `app/backend/test/` | Backend unit, contract và integration tests |
| `docs/cam/` | Kiến trúc Backend/data, API contract, bàn giao offline/sync, bằng chứng và giới hạn kiểm thử |
| `docs/design/` | Design system, inventory, flows và kế hoạch triển khai Flutter |
| `docs/ai-specification.md` | Đề xuất hành vi AI và JSON mẫu; chưa phải API contract đã triển khai |
| `README.md` | Tổng quan dự án, stack và hướng dẫn phát triển |

## B. Kiến trúc

### Luồng dữ liệu dự kiến/đã triển khai

1. Backend Auth proxy gọi Supabase Auth; Flutter `AuthApiClient`/`AuthController` xử lý envelope, khôi phục/refresh session và lưu credential qua secure storage. Email/provider behavior chưa được xác minh bằng Supabase thật.
2. Flutter UI vocabulary lưu deck/card cục bộ qua SQLite `LearningRepository`; Guest giữ file legacy, mỗi Auth owner dùng DB riêng theo UUID.
3. `SyncController` dựng `SyncApiClient` với owner từ DB và access session lấy từ Auth; cả client và session đều kiểm tra owner trước request. Local Docker/PostgreSQL sync end-to-end đã đạt; production chưa được xác minh.
4. NestJS xác minh chữ ký/issuer/audience/claims của JWT thông qua Supabase JWKS. User ID được lấy từ token; business API không tin `user_id` do client gửi.
5. Backend repository dùng PostgreSQL transaction, owner context, truy vấn giới hạn theo owner và database RLS. Sync receipts/change feeds và progress events được lưu phía server.
6. Backend OCR nhận ảnh upload, xử lý trong bộ nhớ và trả dữ liệu nhận dạng. Không tạo source document/card và không lưu ảnh upload.

Các thành phần UI/data layer khởi tạo theo feature. Vocabulary vẫn dùng SQLite/outbox; Profile đã nối API cho Auth owner; Progress Phase 5 ghi review event SQLite bền vững và nối API/summary/history. Flutter `ProgressApiClient`/worker đã được kiểm chứng bằng HTTP thật qua NestJS tới PostgreSQL local Docker; Supabase Production chưa được dùng hoặc xác minh. OCR trên thiết bị chưa gọi Backend.

Speaking dùng Backend để lấy token ngắn hạn rồi truyền audio từ Android tới Deepgram; Backend không nhận hoặc lưu audio. Flutter TTS phát câu mẫu bằng nền tảng. Transcript được so với câu mẫu cục bộ; không có đánh giá phát âm.

### API origin và giao tiếp

- OpenAPI `servers` dùng đường dẫn tương đối (`/`); base URL khi triển khai là **origin** của backend, không phải URL API kèm version prefix.
- NestJS mặc định `PORT=3000`; tài liệu dự án cũng dùng cổng `3001` cho backend phát triển kết nối Supabase. Phải dùng đúng môi trường triển khai thực tế, không giả định chỉ có một cổng.
- Controller khai báo trực tiếp `/api/v1/...`; `main.ts` không thiết lập global API prefix riêng.
- Flutter `ApiConfig` cấu hình `LEXI_API_BASE_URL` qua `--dart-define`, mặc định `http://10.0.2.2:3000` (Android emulator/local development); phải cung cấp HTTPS origin cho môi trường khác.
- `SyncApiClient` nhận `baseUri` origin từ `ApiConfig`. Client từ chối URI có credentials, path, query hoặc fragment; yêu cầu HTTPS ngoại trừ HTTP phát triển trên host local được cho phép tường minh.
- `AuthApiClient` dùng paths `/v1/auth/...`, bỏ qua prefix `/api` do backend yêu cầu; Auth calls hiện không đến các route thực tế.
- Backend tắt CORS nếu không cấu hình origin cụ thể. Web deployment cần đặt `CORS_ORIGINS` theo đúng origin giao diện.
- JSON body parser giới hạn 1 MiB; Offline Sync client giới hạn batch 512 KiB và 100 mutation. OCR có giới hạn multipart riêng 10 MiB.
- Envelope thành công phổ biến: `{ "status":"ok", "data":..., "error":null, "metadata":... }`. Envelope lỗi phổ biến: `{ "status":"error", "data":null, "error":{"code":"...","message":"...","details"?:...}, "metadata":{"requestId"?:...} }`; response có `x-request-id`.

### Authentication và authorization

- Các endpoint proxy NestJS công khai gồm register/login/refresh. Chúng gọi Supabase Auth; provider quản lý password và refresh-token rotation.
- Business route dùng `AuthGuard`; access JWT dạng Bearer được xác minh bằng Supabase issuer/JWKS đã cấu hình, UUID `sub` là owner.
- Flutter có login/register/forgot-password UI, controller và secure token storage. Tuy nhiên Auth client không tương thích contract: backend routes là `/api/v1/auth/{register,login,refresh}`; Flutter gọi `/v1/auth/...`, gửi `name` không được Backend cho phép khi register, parse token ở root thay vì `data.session`, và endpoint forgot-password chưa có ở Backend. Password UI cho phép tối thiểu 6 ký tự trong khi Backend register yêu cầu 8.
- `restoreSession()` được định nghĩa nhưng không được gọi bởi app startup/splash. Refresh method tồn tại trong client nhưng không được gọi tự động; access-token expiry, refresh lifecycle và logout revoke chưa tích hợp.
- Sync client nhận callback session hiện hành, nhưng current DB owner hardcoded không khớp UUID tài khoản; client kiểm tra equality và trả `auth_required`.
- SQLite gắn với owner và loại trừ token/password. Callback phải trả access token hiện hành của user đang đăng nhập; client từ chối session sai owner.

### Các bất biến Offline Sync — phải giữ nguyên

- SQLite schema v1→v3: records theo owner, FIFO outbox bền vững, conflict audit, worker lease và review queue/cache/cursor độc lập.
- Mỗi mutation có UUID `operation_id` ổn định, entity identity, action, `base_version` khi cần và payload. Prepared batch được lưu trước khi gửi và phát lại nguyên trạng nếu không chắc request đã tới server hay chưa.
- Server lưu idempotent receipt theo owner/operation ID. Dùng lại operation ID với nội dung khác sẽ conflict.
- Version phía server là chuỗi bigint thập phân, **không phải JSON floating-point number**. Delta feed và review feed có cursor riêng theo owner.
- Xóa là soft delete/tombstone. Không hồi sinh tombstone hoặc bỏ local intent chưa xử lý nếu chưa ghi audit.
- Client áp dụng ACK, page/cursor và quyết định conflict theo transaction; dùng revision/snapshot của server, không dùng đồng hồ thiết bị để phân xử.
- Giữ nguyên tên field request/response, idempotency, version check, cursor behavior, tombstone, bằng chứng conflict và retry behavior. Review-events hiện chưa nằm trong offline database phía client.

## C. Trạng thái Backend

### Module đã triển khai và endpoint thực tế

Mọi business route bên dưới cần header `Authorization` mang Supabase Bearer access JWT, ngoại trừ ba Auth route công khai và health routes. Request/response schema cùng status code chi tiết nằm trong `app/backend/api/openapi.json`; controller/service là nguồn sự thật về runtime.

| Module / method | Endpoint runtime | Request và response thành công |
|---|---|---|
| Health `GET` | `/health`, `/health/live` | Không cần auth. Readiness kiểm tra database; liveness kiểm tra HTTP process. Response dạng envelope. |
| Auth `POST` | `/api/v1/auth/register` | JSON công khai `{email,password,captcha_token?}`. `200` trả user/session hoặc `requires_email_confirmation:true`. Không nhận `user_id`, provider, redirect hoặc query field tùy ý. |
| Auth `POST` | `/api/v1/auth/login` | JSON công khai `{email,password,captcha_token?}`. `200` với user và session đã xác minh. |
| Auth `POST` | `/api/v1/auth/refresh` | JSON công khai `{refresh_token}`. `200` với session mới đã xác minh. |
| Profile `GET` | `/api/v1/user/profile` | Không có body. `200` profile gồm `user_id`, `display_name`, `timezone`, timestamps, `version` kiểu string, `deleted_at` nullable. GET tạo profile cho user hiện tại nếu chưa có. |
| Profile `PATCH` | `/api/v1/user/profile` | `{base_version:string, display_name?:string|null, timezone?:string}`; phải có ít nhất một field được phép sửa. `200` profile; version cũ trả `409`. |
| Decks `GET/POST` | `/api/v1/decks` | GET query `limit`, `offset`; mặc định 20, tối đa 100. POST `{id,name,description?}`. Trả list cùng `metadata.pagination` hoặc deck mới (`201`). |
| Deck `GET/PATCH/DELETE` | `/api/v1/decks/{id}` | PATCH có `base_version` và field sửa `name`/`description`; DELETE query `base_version`. Response soft-delete gồm `id`, `version` dạng string, `deleted_at`. |
| Vocabulary `GET/POST` | `/api/v1/vocabulary` | GET query gồm `limit` (mặc định 20, tối đa 100), `offset` (mặc định 0), `deck_id`, `q`, `tag`, `is_favorite`, `sort`, `order`. POST card yêu cầu `id`, `deck_id`, `word`, `meaning`; `source_document_id`, `phonetic`, `source_sentence`, `ai_example` có thể nullable; `is_favorite` và `tags` có thể gửi theo OpenAPI. POST trả `201` card trong `data`. |
| Vocabulary `POST` | `/api/v1/vocabulary/batch` | `{items:[CardCreate,...]}`; 1–100 phần tử, all-or-nothing. Trả `201` với `data` là danh sách card. |
| Vocabulary `GET/PUT/DELETE` | `/api/v1/vocabulary/{id}` | PUT cần `base_version` dạng string và ít nhất một field sửa; dù method là PUT, implementation chỉ cập nhật các field được gửi (field bỏ qua được giữ nguyên). DELETE query `base_version`. |
| Sync `POST` | `/api/v1/sync/batch` | `{items:[mutation,...]}`; 1–100. Mutation gồm `operation_id`, `entity_type`, `entity_id`, `action`, `base_version`, `payload`; create dùng `base_version:null` hoặc bỏ field, update/delete cần base version. `200` trả `{data:{results:[{operation_id,entity_type,entity_id,record}]}}`. |
| Sync `GET` | `/api/v1/sync/changes` | Query `cursor?`, `limit?` (mặc định 100, tối đa 100). Trả `{changes,has_more,next_cursor}`; change record có entity type/id, sequence và snapshot đầy đủ của record. |
| Progress `POST` | `/api/v1/progress/review` | `{id,card_id,quality,score?,reviewed_at,timezone_at_review,algorithm_version:"sm2-v1"}`; `quality` integer 0–5, `score` nullable/integer 0–100, `reviewed_at` UTC có millisecond. Trả event bất biến và state SM-2 đã tính. Gửi lại cùng event sẽ replay kết quả. |
| Progress `GET` | `/api/v1/progress/summary` | Không nhận query parameter. Trả thống kê/activity/streak theo timezone hiện tại của profile. |
| Progress `GET` | `/api/v1/progress/history` | Query `card_id?`, `limit?`, `offset?`; lịch sử có phân trang. |
| Progress `GET` | `/api/v1/progress/changes` | Cursor review-event riêng; trả `{events,has_more,next_cursor}`. |
| OCR `POST` | `/api/v1/ocr/process` | Multipart có auth, field `image`; một ảnh JPEG/PNG/WebP ≤10 MiB. `200` trả OCR text, words, sentences, language và image geometry. Không lưu trữ. |
| Speech `POST` | `/api/v1/speech/token` | Cần Auth; cấp token Deepgram tạm thời và giới hạn phiên/ngôn ngữ. Audio đi từ Flutter trực tiếp tới Deepgram, không qua Backend. |
| AI vocabulary `POST` | `/api/v1/ai/vocabulary/explanations`, `/api/v1/ai/vocabulary/examples` | Cần Auth; gọi Gemini qua backend để tạo giải thích và ví dụ có cấu trúc. Thiếu `GEMINI_API_KEY` thì dịch vụ AI không khả dụng. |
| AI roleplay | `/api/v1/ai/roleplay/scenarios`, `/sessions`, `/sessions/{id}`, `/sessions/{id}/messages`, `/sessions/{id}/end` và `/sessions/{id}` `DELETE` | Cần Auth; preview kịch bản, tạo/đọc/xóa phiên, trao đổi lượt và tạo báo cáo. Session/transcript lưu trong PostgreSQL; retry message hỗ trợ `client_message_id`. |

Runtime API có lỗi validation/authorization/not-found/conflict, rate-limit và service-unavailable. Ví dụ: `401` auth thiếu/sai; `404` resource không có/ngoài owner scope; `409` version cũ/sync conflict; `422` input sai; `429` rate limit; `503` service unavailable. OCR có thêm lỗi upload-specific `400`, `413`, `422`. Tham khảo `app/backend/src/common/http.ts`, `app/backend/src/common/api-error.ts` và `app/backend/src/ocr/ocr.controller.ts`. Cần kiểm tra sai khác status/schema giữa contract và runtime trước khi tin dùng client được sinh tự động.

Response nghiệp vụ dùng envelope chung. Auth `data` có `user`, `session` và `requires_email_confirmation`; session gồm access/refresh token, `token_type` và `expires_in`, còn đăng ký chờ xác nhận trả `user:null`, `session:null`. Card/deck/profile là object trong `data`; list trả array và phân trang trong `metadata.pagination`. Sync batch trả `data.results`; sync delta trả `data.changes`, `has_more`, `next_cursor`. Một số response progress trong OpenAPI còn khai báo `data` là `object` tổng quát, nên cấu trúc event/state chi tiết cần đối chiếu service và test.

### Database và migrations

Mười migration hiện có trong `app/backend/database/migrations/`:

1. `001_learning_core.sql` — app schema, profiles, decks, cards, bảng nền media/source document, triggers và indexes.
2. `002_profile_access.sql` — runtime role giới hạn quyền/profile RLS và owner context.
3. `003_learning_access.sql` — access policy/grant cho deck/card/source.
4. `004_sync.sql` — change feed theo owner, sequence heads và idempotency receipts.
5. `005_review_progress.sql` — review events bất biến và state SM-2 dẫn xuất.
6. `006_review_feed.sql` — review sequence/head/cursor theo commit order.
7. `007_card_tags.sql` — tag registry/membership chuẩn hóa và thêm `tags` cho card; giữ nguyên snapshot/hash receipt cũ, đồng thời bổ sung `tags:[]` cho card lịch sử.
8. `008_roleplay_sessions.sql` — lưu phiên roleplay theo owner, gồm persona, target words, messages và report.
9. `009_roleplay_scenarios.sql` — thêm scenario AI đã duyệt vào phiên roleplay.
10. `010_roleplay_session_deletion.sql` — cấp quyền xóa phiên theo owner.

Backend README mô tả 13 bảng learning/progress; migration 008 bổ sung `roleplay_sessions`, tổng cộng 14 bảng ứng dụng. RLS giới hạn dữ liệu theo owner; roleplay session có API xóa riêng, còn runtime không có quyền xóa vật lý learning records. Review events bất biến với runtime. Trước khi chỉnh schema hãy kiểm tra ERD/migrations để biết chính xác inventory hiện tại.

### Module Backend chưa tìm thấy

Không có Backend AI Speaking, endpoint nhận/lưu audio, TTS hoặc đánh giá phát âm. Backend chỉ cấp token STT Deepgram; audio được gửi trực tiếp từ Flutter Android tới provider. Điểm so khớp transcript được tính cục bộ, không phải đánh giá ngữ âm. Gemini vocabulary và roleplay đã có endpoint backend.

### Điểm vào source Backend

| Module | File chính |
|---|---|
| Khởi động/cấu hình/error/OpenAPI | `app/backend/src/main.ts`, `app/backend/src/config.ts`, `app/backend/src/common/http.ts`, `app/backend/src/common/api-error.ts`, `app/backend/src/api-docs.ts` |
| Auth/JWT | `app/backend/src/auth/auth.controller.ts`, `app/backend/src/auth/auth-session.service.ts`, `app/backend/src/auth/supabase-auth.service.ts`, `app/backend/src/auth/auth.guard.ts` |
| Profile | `app/backend/src/profiles/profiles.controller.ts`, `app/backend/src/profiles/profiles.repository.ts`, `app/backend/src/profiles/profile-input.ts` |
| Deck/vocabulary | `app/backend/src/learning/learning.controller.ts`, `app/backend/src/learning/learning.service.ts`, `app/backend/src/learning/learning.repository.ts`, `app/backend/src/learning/learning-input.ts` |
| Offline Sync server | `app/backend/src/sync/sync.controller.ts`, `app/backend/src/sync/sync.service.ts`, `app/backend/src/sync/sync-input.ts` |
| Progress/SM-2 | `app/backend/src/progress/progress.controller.ts`, `app/backend/src/progress/progress.service.ts`, `app/backend/src/progress/progress-input.ts`, `app/backend/src/progress/sm2.ts` |
| AI vocabulary/roleplay | `app/backend/src/ai/ai.controller.ts`, `app/backend/src/ai/ai.service.ts`, `app/backend/src/ai/gemini.client.ts`, `app/backend/src/ai/roleplay/roleplay.controller.ts`, `app/backend/src/ai/roleplay/roleplay.service.ts`, `app/backend/src/ai/roleplay/roleplay.repository.ts` |
| Speech token | `app/backend/src/speech/speech.controller.ts`, `app/backend/src/speech/speech-token.service.ts` |
| OCR | `app/backend/src/ocr/ocr.controller.ts`, `app/backend/src/ocr/ocr.service.ts`, `app/backend/src/ocr/ocr-engine.ts`, `app/backend/src/ocr/ocr-image.ts`, `app/backend/src/ocr/ocr-result.ts` |

## D. Trạng thái Frontend

### Đã triển khai trên `develop`

- `app/frontend/flutter_app/lib/main.dart`, `lib/src/app/app.dart`, `lib/src/app/router.dart`: Lexi app shell, Riverpod và GoRouter đã chạy; feature routes/UI tồn tại.
- `lib/src/features/auth/`: Auth UI/controller/client và secure storage ở `lib/src/core/network/token_storage.dart`; session lifecycle đã nối, provider thật chưa được xác minh.
- `lib/src/features/vocabulary/`: CRUD UI/controller trên SQLite `LearningRepository`; không gọi CRUD REST APIs của Backend.
- `lib/src/features/profile/`: profile/settings UI gọi `GET/PATCH /api/v1/user/profile` cho Auth owner; Guest giữ tên local.
- `lib/src/features/review/`: review UI ghi event bền vững vào SQLite v3 cùng transaction cập nhật card/outbox; Progress client đẩy event theo Auth owner, tải summary/history và review changes bằng cursor riêng. Guest lưu local, không gọi API hoặc chuyển event sang account.
- `lib/src/features/ocr/`: camera/image picker/Google ML Kit OCR trên mobile. Có sample text fallback cho desktop/test, hardcoded dictionary candidates và chưa gọi Backend Tesseract OCR.
- `lib/src/features/speech/` + `lib/src/features/speaking/`: Android audio capture, streaming STT qua Deepgram, TTS câu mẫu bằng `flutter_tts`, đối chiếu từ cục bộ theo thứ tự; không đánh giá phát âm. Web/iOS chưa hỗ trợ STT theo tài liệu hiện tại. `lib/src/features/roleplay/` và `lib/src/features/ai/`: client/controller/UI gọi Backend AI cho giải thích từ, ví dụ và roleplay nhiều lượt; cần tài khoản Auth. Gemini key chỉ ở backend.
- `lib/src/core/network/api_config.dart`: origin cấu hình qua `LEXI_API_BASE_URL`; default local Android emulator URL.
- `app/frontend/flutter_app/lib/src/data/local/app_database.dart`: SQLite gắn owner, JSON records, metadata, kiểm tra version dạng bigint string.
- `app/frontend/flutter_app/lib/src/data/local/migrations.dart`: schema v1→v3, gồm learning outbox/conflict recovery và review queue/cache/cursor riêng.
- `app/frontend/flutter_app/lib/src/data/local/platform_database_native.dart`, `app/frontend/flutter_app/lib/src/data/local/platform_database_web.dart`: SQLite native và Web SharedWorker/IndexedDB adapter. Web chủ động từ chối khi thiếu SharedWorker thay vì fallback sang chế độ đa tab không an toàn.
- `app/frontend/flutter_app/lib/src/data/repositories/learning_repository.dart`: CRUD deck/card cục bộ, validation, tags, outbox, tombstone behavior và khôi phục conflict thành bản sao.
- `app/frontend/flutter_app/lib/src/data/sync/sync_api_client.dart`: HTTP client sync dùng origin và `AccessSession` callback; xác thực token mỗi request và yêu cầu session owner khớp owner DB.
- `app/frontend/flutter_app/lib/src/data/sync/sync_queue.dart`, `app/frontend/flutter_app/lib/src/data/sync/sync_worker.dart`, `app/frontend/flutter_app/lib/src/data/sync/conflict_resolver.dart`, `app/frontend/flutter_app/lib/src/data/sync/retry_policy.dart`: batching, lease fencing, ACK/pull/cursor, retry và conflict handling.
- `app/frontend/flutter_app/lib/src/data/offline_learning_session.dart`: sync session lấy owner database và access session từ Auth; local Docker/PostgreSQL end-to-end đã đạt, nhưng chưa xác minh production.
- `lib/src/features/auth/application/auth_controller.dart`: Auth identity được tạo từ session đã xác thực; không dùng owner Guest làm authenticated identity.
- `lib/src/features/vocabulary/application/vocabulary_controller.dart`: Guest dùng `kDefaultLocalOwnerId`; mỗi account mở SQLite theo UUID owner riêng.
- Profile đã lấy display name từ Backend cho Auth user; Guest có tên mặc định cục bộ. Joined/last-sync labels, Home streak `5`, OCR sample text/known-word dictionary và câu luyện nói mặc định vẫn là dữ liệu demo. Roleplay dùng API AI, không còn canned replies.
- Flutter API/client/controller unit tests dùng mocks; riêng Progress đã có local backend acceptance bằng HTTP thật qua NestJS/PostgreSQL Docker (`node scripts/verify-local.mjs --progress-flutter-client-only`). Supabase/provider Production behavior vẫn chưa được xác minh.

## E. Kiểm toán tích hợp

| Feature | Frontend | Backend | Integration Status | Issues |
|---|---|---|---|---|
| Authentication | UI/controller, secure storage, session restore/refresh/logout và HTTP client đã nối | Supabase Auth register/login/refresh/recovery/logout proxy và JWT guard đã triển khai | Integrated (mock-tested) | Chưa xác minh email delivery/provider behavior với Supabase thật. |
| Profile | Flutter GET/PATCH client, auth-owner lifecycle, versioned save và lỗi/conflict UI đã nối | GET/PATCH xác định owner từ token, version check, tự tạo profile | Integrated (mock-tested) | Chưa xác minh với Supabase thật; avatar chỉ lưu trong state hiện tại, backend chưa có avatar field. |
| Vocabulary | CRUD UI dùng local SQLite/outbox theo owner | CRUD có auth, batch, tag/search/pagination, soft deletion | Local-first + Sync validated | Cloud propagation đi qua outbox/ACK; local HTTP/PostgreSQL integration đã đạt. Không gọi REST CRUD trực tiếp để tránh bypass outbox/idempotency. |
| Progress / SM-2 | SQLite v3 review queue, client/worker có retry và owner fencing; UI hiển thị summary/history và pending count | Immutable review API, SM-2, summary/history/review feed | Integrated (local NestJS/PostgreSQL acceptance passed) | HTTP thật và PostgreSQL local được kiểm tra bằng `node scripts/verify-local.mjs --progress-flutter-client-only`; Supabase/production chưa xác minh. Guest chỉ lưu local và không tự chuyển data. |
| Offline Database | SQLite v1→v2, repository và owner-scoped tables/outbox đã có | Không áp dụng | Integrated | Guest giữ dữ liệu legacy; account có DB riêng. Không tự chuyển dữ liệu Guest sang account. |
| Offline Sync | Outbox/worker nối Settings; trạng thái success/retry/block/auth rõ, prepared replay và badge đếm toàn queue; owner-fenced | Batch receipts, delta feed, tombstone, server version đã triển khai | Integrated (local end-to-end) | `verify-local.mjs --offline-client` PASS; 5/5 Flutter/Dart HTTP↔SQLite↔PostgreSQL sync checks đạt. Chưa xác minh với Supabase thật/production. Giữ nguyên idempotency/version/cursor/tombstones. |
| OCR | Camera/image picker và Google ML Kit chạy trên thiết bị mobile; desktop/test có sample fallback | Authenticated Tesseract OCR endpoint đã triển khai | Partially Implemented | Chưa có Backend OCR client; candidates/dictionary hardcoded; xác định rõ offline vs server strategy và response mapping. |
| AI vocabulary explanation/examples | Flutter client gọi Backend từ vocabulary UI | Gemini provider, schema validation, quota/cache và fallback dictionary | Integrated | Cần Auth; Gemini key chỉ ở backend. OCR candidates vẫn có dữ liệu demo. |
| AI Speaking | Android capture/Deepgram streaming STT, platform TTS và word-match score cục bộ | Cấp Deepgram token tạm thời; không nhận audio hay đánh giá phát âm | Partially Implemented | Cần Auth/Internet; Web/iOS chưa hỗ trợ theo tài liệu. Điểm dựa transcript, không đánh giá phát âm; luồng Deepgram chưa được xác minh thực tế sau khi nhập thay đổi từ `develop`. |
| Roleplay | Flutter hỗ trợ preview, tạo/tiếp tục session, gửi/retry lượt, xem report và xóa session | Gemini, session PostgreSQL theo owner, scenario, giới hạn lượt, retry ID, report và owner-scoped delete | Integrated | Người dùng báo đã thử luồng Luyện nói và Hội thoại thành công; nền tảng kiểm thử chưa được xác minh độc lập. Chất lượng hội thoại nhiều lượt và mục tiêu latency chưa được đo đầy đủ. |

## F. Vấn đề và rủi ro đã biết

### Rủi ro contract và tích hợp

- OpenAPI là `0.10.0-draft`, chưa phải integration contract đầy đủ được phê duyệt. Relative server URL cần origin được cấu hình.
- Một số OpenAPI schema progress/sync dùng `object` chung; Progress client hiện validate schema theo controller/service và tests, không sinh từ OpenAPI.
- `PUT /api/v1/vocabulary/{id}` có semantics cập nhật một phần trong implementation/docs. Coi nó là full replacement có thể làm mất hoặc xóa nhầm field.
- Bigint `version`/`base_version` và sequence là decimal string. Không chuyển sang số floating-point Dart/JS.
- Auth client hiện dùng `/api/v1/auth/...`, envelope Backend, xử lý pending confirmation và recovery; tests dùng `MockClient` chứ chưa xác minh provider thật.
- `SyncApiClient` xử lý learning sync; `ProgressApiClient` đẩy review events độc lập và dùng cursor review riêng. Vocabulary cloud CRUD vẫn phải đi qua outbox/sync, không thêm direct CRUD REST. Flutter backend OCR client chưa có.
- Hành vi list/query local không giống hoàn toàn server: local repository có limit/search ordering riêng; không giả định server pagination/filter contract đã có ở local.
- CRUD offset pagination không phải sync cursor. Vocabulary/deck changes và review-event changes dùng feed/cursor riêng.
- Tài liệu mô tả giới hạn/status code; hãy kiểm tra lại với runtime và OpenAPI. Global error handler có thể trả HTTP error code tổng quát; không suy ra mọi mã lỗi trong tài liệu đều được phát ra ở mọi luồng.

### Rủi ro dữ liệu và mock

- UI/controller hiện có các demo/static defaults, không đồng nghĩa với dữ liệu thật hoặc tích hợp backend.
- `kDefaultLocalOwnerId` chỉ dành cho Guest; Auth accounts có SQLite owner-scoped database. Phân vùng local không đồng nghĩa với mã hóa dữ liệu lưu trữ.
- ID/tên trong OpenAPI/Postman/seed/test là ví dụ hoặc fixture, không phải identity/dữ liệu production.
- Auth identity không được fallback sang UUID Guest; `SyncApiClient` tiếp tục kiểm tra owner equality. Sync/backend thật vẫn cần kiểm thử end-to-end.
- Mutation local có thể còn pending hoặc conflict. Không hiển thị như dữ liệu server đã xác nhận nếu chưa thể hiện trạng thái sync.
- Không viết lại/xóa SQLite migration hoặc outbox/conflict design khi đang nối UI. Mọi thay đổi schema cần migration bổ sung, kiểm thử nâng cấp và kế hoạch bảo toàn dữ liệu.

### Rủi ro bảo mật

- Flutter có secure token storage, nhưng session restore/refresh/expiry/logout lifecycle chưa hoàn chỉnh. Không lưu bearer/refresh token trong learning SQLite.
- Owner scoping của SQLite không đồng nghĩa với mã hóa dữ liệu lưu trữ hoặc authorization phía server.
- Backend dùng Supabase publishable key phía server cho Auth proxy, không dùng service-role key. Gemini và Deepgram key chỉ cấu hình ở backend; Deepgram token cấp cho phiên có thời hạn ngắn. Tuyệt đối không đưa Gemini key, Deepgram key, Supabase service-role/secret key, password hoặc credential vào Flutter, docs, logs hay commits.
- Theo CAM, Auth/OCR rate limit hiện theo từng process; khi chạy nhiều replica cần edge/shared policy.
- Roleplay gửi nội dung hội thoại tới Gemini từ backend và lưu transcript tới khi người dùng xóa session. Speaking gửi audio từ Android trực tiếp tới Deepgram; xác nhận consent, quyền microphone, chi phí provider và giới hạn nền tảng trước khi phát hành rộng.

### OCR và AI

- Backend OCR dùng Tesseract; Flutter hiện có Google ML Kit local OCR trên Android/iOS. Đây là hai engine chưa được thống nhất thành một contract/UX; xác định offline requirement, fallback, normalization và sai khác kết quả trước khi mở rộng.
- OCR trên desktop/test có thể hiện sample text thay vì xử lý ảnh thật; known dictionary/meaning/phonetic và fallback definitions là static demo data.
- `docs/ai-specification.md` đang ở trạng thái phân tích. Model/pricing, prompt, CEFR source và response example đề xuất là **Unverified** như quyết định triển khai; cần kiểm tra lại trước khi sử dụng.
- Roleplay contract/session, retention tới khi người dùng xóa, endpoint xóa theo owner và client Flutter đã triển khai; kiểm thử live nhiều lượt/chất lượng/latency vẫn cần thực hiện. AI Speaking backend/evaluation chưa có; STT token và Android streaming cần kiểm thử end-to-end thực tế sau merge.

## G. Lộ trình tích hợp

Không redesign UI/UX. Sau khi xác nhận UI được duyệt và trách nhiệm nhóm, hãy nối data layer hiện có vào UI đó.

| Thứ tự | Công việc và phụ thuộc | File dự kiến (chưa chỉnh sửa) | Acceptance criteria |
|---|---|---|---|
| 1 | Sửa Auth contract mismatch (prefix, payload, envelope, pending confirmation, lỗi) và quyết định password reset API. | `app/frontend/flutter_app/lib/src/features/auth/data/auth_api_client.dart`, `auth_controller.dart`, `register_screen.dart`; Backend/OpenAPI nếu API reset được duyệt; tests | Auth client gọi đúng API; tests dùng response envelope thật; không fallback identity; xử lý pending confirmation/error codes. |
| 2 | Khởi tạo/khôi phục session ở app startup, refresh/expiry/logout, secure storage và account lifecycle. | `lib/src/app/`, `lib/src/features/splash/`, `lib/src/features/auth/`, `lib/src/core/network/token_storage.dart`; tests | Restart khôi phục đúng user; token hết hạn được refresh hoặc yêu cầu login; logout/account switch không rò dữ liệu local; không log/lưu token trong SQLite. |
| 3 | Thay owner UUID mặc định bằng owner lấy từ authenticated identity và thiết kế chuyển đổi an toàn cho dữ liệu SQLite hiện có. Nối sync session với DB owner. | `lib/src/features/vocabulary/application/vocabulary_controller.dart`, `lib/src/features/profile/application/sync_controller.dart`, `lib/src/data/local/`, `lib/src/data/offline_learning_session.dart`; migration chỉ khi thật sự cần | Mỗi account có scope riêng; queue cũ không bị gán nhầm user; SyncApiClient owner validation vẫn giữ; test account switch, mismatch, retry và persistence. |
| 4 | Nối Profile và vocabulary feature vào API/session hiện có; xác định rõ online CRUD vs offline outbox source of truth. | `lib/src/features/profile/`, `lib/src/features/vocabulary/`, API/data clients mới hoặc hiện có; tests | Profile fields/nullability/version khớp API. Create/edit/delete hoạt động online/offline; chỉ ACKed record được đánh dấu synced; không fallback profile/owner. |
| 6 | Kiểm chứng Offline Sync end-to-end, giữ nguyên bất biến. | `app/frontend/flutter_app/lib/src/data/offline_learning_session.dart` và `lib/src/data/sync/`; integration tests | Chạy với PostgreSQL/backend; lost ACK replay idempotent; cursor ổn định; version dạng string; tombstone/conflict được giữ; queue tồn tại sau restart. |
| 7 | Tích hợp Progress API và offline review queue. Phạm vi offline đã chốt; migration SQLite phải bổ sung, không sửa migration cũ. | `app/frontend/flutter_app/lib/src/data/progress/`, `features/review/`, `data/local/migrations.dart`; tests | Client gửi/replay cùng event ID, validate owner/envelope, lưu queue/cursor riêng, hiển thị summary/history; kiểm tra migration/restart/rollback. Backend giữ thẩm quyền tính SM-2; chạy integration với backend/PostgreSQL trước khi gọi là full-stack verified. |
| 8 | Thống nhất Google ML Kit local và Tesseract Backend (hoặc chọn một chiến lược); nối Backend OCR client nếu cần. | `lib/src/features/ocr/`, `lib/src/data/` hoặc client mới, `pubspec.yaml` chỉ khi được duyệt; tests | Camera/gallery, permission, offline behavior, upload size/error, text mapping và candidate generation rõ; không hiển thị sample như kết quả thật. |
| 9 | AI vocabulary và roleplay đã có backend Gemini, contract/schema, Flutter client; tiếp tục kiểm thử live nhiều lượt, latency và trải nghiệm. AI Speaking backend/đánh giá phát âm chưa triển khai; STT Deepgram cần nghiệm thu thực tế. | `app/backend/src/ai/`, `app/backend/src/speech/`, OpenAPI; Flutter `features/ai/`, `features/roleplay/`, `features/speech/`, `features/speaking/`; migration roleplay 008–010 | Giữ Gemini/Deepgram secret ở backend; kiểm tra role consistency, retry/idempotency, owner/delete, timeout/quota, consent và giới hạn nền tảng; không tuyên bố đánh giá phát âm từ transcript score. |

### Kế hoạch kiểm thử / cổng tích hợp

- **Baseline:** kiểm tra `git status`, branch và SHA; sau thay đổi chạy Flutter tests/analyze và Backend unit/contract tests phù hợp.
- **Auth/Profile:** backend và Flutter tests cho login hợp lệ/không hợp lệ/pending, expiry/refresh, account switch, secure storage, profile GET/PATCH, field nullable, timezone và stale `base_version`.
- **Vocabulary/Sync:** chạy Flutter HTTP client thật với NestJS/PostgreSQL bên cạnh `MockClient`; CRUD/filter/pagination, lost ACK, replay, batch rollback, version conflict, tombstone, remote delete, merge/audit/recovery và tenant isolation.
- **SQLite:** test fresh install và upgrade từ mọi schema version cũ còn hỗ trợ; xác minh local records, queue, prepared batches, conflict records và cursors không mất. Test native và Web SharedWorker/multiple tabs.
- **Progress:** unit tests bao phủ envelope/owner, same-ID replay request, retry, ACK/cursor riêng, summary/history cache và migration. Local acceptance thật đã xác nhận HTTP Flutter/Dart → NestJS → PostgreSQL cho lost-response replay, cách ly owner, 503/Retry-After, sync learning trước review, restart pending và ACK/cursor. Backend fixtures xác nhận `sm2-v1`, quality bounds, late events, timezone/DST; Supabase/production chưa xác minh.
- **OCR:** authenticated upload end-to-end, MIME/size/invalid image errors, EXIF orientation/bboxes, timeout/quota, OCR text mapping; chỉ so sánh engine nếu cả hai được duyệt.
- **AI/Speaking/Roleplay:** contract/schema validation, provider timeout/rate limit, AI JSON sai định dạng, prompt injection, quotas, không lộ dữ liệu trong logs; audio permission/recording/STT/evaluation/TTS; roleplay turn replay, context restore, completion và ≥10 lượt trao đổi.
- **Release gate:** analyzer/build, migration upgrade tests, các suite liên quan và review thủ công rõ ràng cho sync invariants. Không kết luận tích hợp chỉ từ widget hoặc HTTP test dùng mock.

## H. Hướng dẫn cho các Agent tiếp theo

1. Đọc `AGENT_CONTEXT.md` trước khi bắt đầu; sau đó kiểm tra source/docs/OpenAPI/migrations liên quan đến task. Tài liệu bàn giao có thể đã cũ.
2. Trước khi chỉnh sửa, kiểm tra `git status --short --branch`, branch hiện tại và `git rev-parse HEAD`. Giữ nguyên thay đổi của người khác. Làm việc trên task branch; không chỉnh trực tiếp `main` hoặc `develop`.
3. Không commit, push, merge hoặc mở PR nếu chưa được yêu cầu rõ ràng.
4. Không đổi kiến trúc hoặc redesign UI/UX khi chưa được duyệt. Ưu tiên nối các module hiện có thay vì thay thế chúng.
5. Không tự tạo API contract hoặc khẳng định endpoint tồn tại khi Backend source/OpenAPI chưa có. Với API còn thiếu, ghi đề xuất và xin duyệt trước khi triển khai.
6. Không xóa Offline Sync hoặc thay đổi version/idempotency/tombstone/cursor/conflict behavior nếu chưa đánh giá tác động dữ liệu và được duyệt. Bảo toàn SQLite hiện tại bằng migration bổ sung và upgrade tests.
7. Không đưa API key, secret, credential, password, bearer token hoặc dữ liệu người dùng thật vào source, docs, tests, logs hay commits. Gemini và Supabase service-role/secret credentials phải luôn ở server.
8. Coi dữ liệu demo/seed/OpenAPI/test là fixture, không phải account thật. Không thêm fallback user ID hoặc default authenticated profile.
9. Báo cáo kiểm chứng trung thực: phân biệt `Implemented`, `Partially Implemented`, `Mocked`, `Not Implemented` và `Unverified`; tests dùng fake/mock không chứng minh tích hợp dịch vụ thật.
10. Khi được giao chỉ làm tài liệu, chỉ chỉnh đúng file tài liệu trong scope.

## Các mục chưa xác minh

- Base URL production/staging, routing triển khai và Web CORS origin đã được cấu hình/duyệt hay chưa; code có `LEXI_API_BASE_URL` nhưng chỉ xác minh default local.
- Việc UI design mới trong `docs/design/` đã được product/team duyệt đầy đủ hay chưa.
- Tên model/giá trong AI specification đang phân tích có chính xác/cập nhật hay đã được nhóm chọn hay chưa.
- Product requirement có yêu cầu review events hoạt động offline hay không.
- Tiêu chí chấp nhận có yêu cầu mã hóa SQLite cục bộ, retention AI/audio và thu hồi access token ngay lập tức hay không.
- Mọi HTTP status và schema chi tiết trong contract có khớp hoàn toàn runtime đã deploy hay không; cần xác minh source/tests hiện tại và chạy `api:validate` trước khi tích hợp.
