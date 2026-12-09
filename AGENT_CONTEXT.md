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

- **Frontend:** Flutter/Dart; `README.md` nêu Android và Web là nền tảng mục tiêu. `app/frontend/flutter_app/pubspec.yaml` có Flutter, Riverpod, GoRouter, SQLite (`sqflite*`), HTTP, secure storage, connectivity, camera/image picker và Google ML Kit text recognition. Không tìm thấy recording/STT/TTS/Gemini client dependency.
- **Backend:** NestJS/TypeScript, PostgreSQL (`pg`), Supabase Auth/JWT verification, OpenAPI 3.0.3. Dependency/script ở `app/backend/package.json`; kiểm tra cấu hình môi trường ở `app/backend/src/config.ts`.
- **OCR:** Backend Tesseract (native hoặc Tesseract.js/WASM, có cấu hình lựa chọn); xử lý ảnh chạy phía server.
- **AI:** `docs/ai-specification.md` mô tả các tính năng dự kiến dùng Gemini và ví dụ JSON. Tài liệu đang ở trạng thái phân tích/đang thực hiện; backend trong snapshot không có AI module hay AI endpoint.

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

1. Backend Auth proxy gọi Supabase Auth; Flutter có `AuthApiClient`/`AuthController` và `SecureTokenStorage` để đăng nhập, đăng ký và lưu session. Tuy nhiên client hiện không khớp route/response contract và khởi động chưa gọi `restoreSession()`.
2. Flutter UI vocabulary lưu deck/card cục bộ qua SQLite `LearningRepository`. Database provider hiện mở DB bằng một owner UUID hardcoded, không phải owner của session đăng nhập.
3. `SyncController` dựng `SyncApiClient` với owner từ DB và access session lấy từ token storage; client từ chối request nếu owner không khớp. Do owner DB hiện là UUID mặc định, sync cloud không hoạt động với tài khoản bình thường.
4. NestJS xác minh chữ ký/issuer/audience/claims của JWT thông qua Supabase JWKS. User ID được lấy từ token; business API không tin `user_id` do client gửi.
5. Backend repository dùng PostgreSQL transaction, owner context, truy vấn giới hạn theo owner và database RLS. Sync receipts/change feeds và progress events được lưu phía server.
6. Backend OCR nhận ảnh upload, xử lý trong bộ nhớ và trả dữ liệu nhận dạng. Không tạo source document/card và không lưu ảnh upload.

Các thành phần UI và data layer hiện được khởi tạo từ app/controllers theo feature. Vocabulary thao tác trên SQLite; Sync có nút/controller nối tới client, nhưng owner mismatch ngăn đồng bộ cho người dùng thực. Profile và progress UI vẫn chủ yếu local/demo; OCR trên thiết bị không gọi Backend.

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

- SQLite schema v1→v2: records theo owner, FIFO outbox bền vững, sync state/cursor, conflict audit, prepared batches và fenced worker lease.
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

Runtime API có lỗi validation/authorization/not-found/conflict, rate-limit và service-unavailable. Ví dụ: `401` auth thiếu/sai; `404` resource không có/ngoài owner scope; `409` version cũ/sync conflict; `422` input sai; `429` rate limit; `503` service unavailable. OCR có thêm lỗi upload-specific `400`, `413`, `422`. Tham khảo `app/backend/src/common/http.ts`, `app/backend/src/common/api-error.ts` và `app/backend/src/ocr/ocr.controller.ts`. Cần kiểm tra sai khác status/schema giữa contract và runtime trước khi tin dùng client được sinh tự động.

Response nghiệp vụ dùng envelope chung. Auth `data` có `user`, `session` và `requires_email_confirmation`; session gồm access/refresh token, `token_type` và `expires_in`, còn đăng ký chờ xác nhận trả `user:null`, `session:null`. Card/deck/profile là object trong `data`; list trả array và phân trang trong `metadata.pagination`. Sync batch trả `data.results`; sync delta trả `data.changes`, `has_more`, `next_cursor`. Một số response progress trong OpenAPI còn khai báo `data` là `object` tổng quát, nên cấu trúc event/state chi tiết cần đối chiếu service và test.

### Database và migrations

Bảy migration hiện có trong `app/backend/database/migrations/`:

1. `001_learning_core.sql` — app schema, profiles, decks, cards, bảng nền media/source document, triggers và indexes.
2. `002_profile_access.sql` — runtime role giới hạn quyền/profile RLS và owner context.
3. `003_learning_access.sql` — access policy/grant cho deck/card/source.
4. `004_sync.sql` — change feed theo owner, sequence heads và idempotency receipts.
5. `005_review_progress.sql` — review events bất biến và state SM-2 dẫn xuất.
6. `006_review_feed.sql` — review sequence/head/cursor theo commit order.
7. `007_card_tags.sql` — tag registry/membership chuẩn hóa và thêm `tags` cho card; giữ nguyên snapshot/hash receipt cũ, đồng thời bổ sung `tags:[]` cho card lịch sử.

Backend README mô tả 13 bảng ứng dụng đang hoạt động tại snapshot này: `profiles`, `decks`, `media_assets`, `source_documents`, `cards`, `sync_heads`, `sync_changes`, `sync_receipts`, `review_events`, `review_states`, `review_heads`, `tags`, `card_tags`. RLS giới hạn theo owner; runtime không có quyền xóa vật lý learning records. Review events bất biến với runtime. Trước khi chỉnh schema hãy kiểm tra ERD/migrations để biết chính xác inventory hiện tại.

### Module Backend chưa tìm thấy

Không tìm thấy Gemini provider/AI module, vocabulary explanation/example endpoint, speaking/audio/STT/evaluation/TTS endpoint hoặc roleplay/session endpoint trong `app/backend/src/` hay OpenAPI. OCR, profile, CRUD, sync, Auth proxy và progress đã có. Không được coi ví dụ trong spec là endpoint đã triển khai.

### Điểm vào source Backend

| Module | File chính |
|---|---|
| Khởi động/cấu hình/error/OpenAPI | `app/backend/src/main.ts`, `app/backend/src/config.ts`, `app/backend/src/common/http.ts`, `app/backend/src/common/api-error.ts`, `app/backend/src/api-docs.ts` |
| Auth/JWT | `app/backend/src/auth/auth.controller.ts`, `app/backend/src/auth/auth-session.service.ts`, `app/backend/src/auth/supabase-auth.service.ts`, `app/backend/src/auth/auth.guard.ts` |
| Profile | `app/backend/src/profiles/profiles.controller.ts`, `app/backend/src/profiles/profiles.repository.ts`, `app/backend/src/profiles/profile-input.ts` |
| Deck/vocabulary | `app/backend/src/learning/learning.controller.ts`, `app/backend/src/learning/learning.service.ts`, `app/backend/src/learning/learning.repository.ts`, `app/backend/src/learning/learning-input.ts` |
| Offline Sync server | `app/backend/src/sync/sync.controller.ts`, `app/backend/src/sync/sync.service.ts`, `app/backend/src/sync/sync-input.ts` |
| Progress/SM-2 | `app/backend/src/progress/progress.controller.ts`, `app/backend/src/progress/progress.service.ts`, `app/backend/src/progress/progress-input.ts`, `app/backend/src/progress/sm2.ts` |
| OCR | `app/backend/src/ocr/ocr.controller.ts`, `app/backend/src/ocr/ocr.service.ts`, `app/backend/src/ocr/ocr-engine.ts`, `app/backend/src/ocr/ocr-image.ts`, `app/backend/src/ocr/ocr-result.ts` |

## D. Trạng thái Frontend

### Đã triển khai trên `develop`

- `app/frontend/flutter_app/lib/main.dart`, `lib/src/app/app.dart`, `lib/src/app/router.dart`: Lexi app shell, Riverpod và GoRouter đã chạy; feature routes/UI tồn tại.
- `lib/src/features/auth/`: Auth UI/controller/client; secure storage ở `lib/src/core/network/token_storage.dart`. Client có mismatch đáng kể với Backend (xem mục F).
- `lib/src/features/vocabulary/`: CRUD UI/controller trên SQLite `LearningRepository`; không gọi CRUD REST APIs của Backend.
- `lib/src/features/profile/`: profile/settings UI, nhưng controller hiện giữ state mặc định trong memory, không gọi `/api/v1/user/profile`.
- `lib/src/features/review/`: review UI cập nhật tag local (`Mới`/`Đến hạn`/`Đã học`); không tạo review event hay gọi SM-2 Progress API.
- `lib/src/features/ocr/`: camera/image picker/Google ML Kit OCR trên mobile. Có sample text fallback cho desktop/test, hardcoded dictionary candidates và chưa gọi Backend Tesseract OCR.
- `lib/src/features/speaking/`, `lib/src/features/roleplay/`: UI demo; không có audio recording/STT/TTS hoặc AI/backend call. Speaking transcript và roleplay replies là literal demo data.
- `lib/src/core/network/api_config.dart`: origin cấu hình qua `LEXI_API_BASE_URL`; default local Android emulator URL.
- `app/frontend/flutter_app/lib/src/data/local/app_database.dart`: SQLite gắn owner, JSON records, metadata, kiểm tra version dạng bigint string.
- `app/frontend/flutter_app/lib/src/data/local/migrations.dart`: schema v1→v2, gồm records/outbox/sync_state/conflicts/prepared_batches/sync_leases.
- `app/frontend/flutter_app/lib/src/data/local/platform_database_native.dart`, `app/frontend/flutter_app/lib/src/data/local/platform_database_web.dart`: SQLite native và Web SharedWorker/IndexedDB adapter. Web chủ động từ chối khi thiếu SharedWorker thay vì fallback sang chế độ đa tab không an toàn.
- `app/frontend/flutter_app/lib/src/data/repositories/learning_repository.dart`: CRUD deck/card cục bộ, validation, tags, outbox, tombstone behavior và khôi phục conflict thành bản sao.
- `app/frontend/flutter_app/lib/src/data/sync/sync_api_client.dart`: HTTP client sync dùng origin và `AccessSession` callback; xác thực token mỗi request và yêu cầu session owner khớp owner DB.
- `app/frontend/flutter_app/lib/src/data/sync/sync_queue.dart`, `app/frontend/flutter_app/lib/src/data/sync/sync_worker.dart`, `app/frontend/flutter_app/lib/src/data/sync/conflict_resolver.dart`, `app/frontend/flutter_app/lib/src/data/sync/retry_policy.dart`: batching, lease fencing, ACK/pull/cursor, retry và conflict handling.
- `app/frontend/flutter_app/lib/src/data/offline_learning_session.dart`: sync session được gọi từ `SyncController`, nhưng user owner wiring chưa đúng.
- `lib/src/features/auth/application/auth_controller.dart`: state mặc định chứa UUID `00000000-0000-4000-8000-000000000001` và tên `Alex Morgan`; không được dùng làm authenticated identity.
- `lib/src/features/vocabulary/application/vocabulary_controller.dart`: `kDefaultLocalOwnerId` cùng UUID được dùng để mở SQLite cho mọi user/guest. Đây là fallback owner, cần thay bằng owner scope an toàn trước khi tích hợp multi-account.
- Profile `Alex Morgan`, joined/last-sync labels, Home streak `5`, OCR sample text/known-word dictionary, Speaking transcript và Roleplay messages đều là demo/hardcoded data. Một số flow tests kiểm tra các demo này.
- Flutter tests tại snapshot gồm `test/auth_sync_test.dart`, `test/ocr_flow_test.dart`, `test/review_flow_test.dart`, `test/speaking_profile_flow_test.dart`, `test/vocabulary_flow_test.dart`, `test/widget_test.dart` và các tests data layer. Auth HTTP tests dùng `MockClient` với payload không theo envelope thực của backend; không phải full-stack integration test.

## E. Kiểm toán tích hợp

| Feature | Frontend | Backend | Integration Status | Issues |
|---|---|---|---|---|
| Authentication | UI/controller, secure storage và HTTP client đã có; Auth contract không khớp | Supabase Auth register/login/refresh proxy và JWT guard đã triển khai | Partially Implemented | Client gọi sai prefix, request/response sai; fallback user UUID/name; startup không restore session; password reset API không có. |
| Profile | UI có; state chỉ local/in-memory, không có API client | GET/PATCH xác định owner từ token, version check, tự tạo profile | Partially Implemented | Profile không fetch/save Backend; tên mặc định Alex Morgan. |
| Vocabulary | CRUD UI dùng local SQLite/outbox | CRUD có auth, batch, tag/search/pagination, soft deletion | Partially Implemented | Không dùng CRUD API trực tiếp; DB owner UUID hardcoded, Sync session owner mismatch; server ACK không hiển thị đúng end-to-end. |
| Progress / SM-2 | Review UI đổi tag local; không lưu review event | Immutable review API, SM-2, summary/history/review feed | Partially Implemented | Không gọi API/không chạy SM-2; accuracy/session result tính demo. |
| Offline Database | SQLite v1→v2, repository và owner-scoped tables/outbox đã có | Không áp dụng | Partially Implemented | App dùng chung constant owner ID; account isolation/lifecycle chưa hoàn thiện. Giữ migration và dữ liệu hiện có. |
| Offline Sync | Queue/worker/API wiring và settings action có; owner validation chặn user thật hiện tại | Batch receipts, delta feed, tombstone, server version đã triển khai | Partially Implemented | Owner mismatch; test chưa chứng minh backend thật; giữ nguyên idempotency/version/cursor/tombstones. |
| OCR | Camera/image picker và Google ML Kit chạy trên thiết bị mobile; desktop/test có sample fallback | Authenticated Tesseract OCR endpoint đã triển khai | Partially Implemented | Chưa có Backend OCR client; candidates/dictionary hardcoded; xác định rõ offline vs server strategy và response mapping. |
| AI vocabulary explanation | OCR result có hardcoded dictionary/placeholder definition; không có AI client | Chưa có API/module | Mocked | Candidate/meaning không do AI tạo; `ai_example` chỉ là field lưu text. |
| AI Speaking | Speaking UI, fake transcript và word-match score tính cục bộ; không ghi âm | Chưa có API/module | Mocked | Chưa có audio/STT/evaluation/TTS hoặc API. |
| Roleplay | Chat UI với canned replies | Chưa có API/module | Mocked | Không có session/turn API hoặc AI generation; hội thoại chỉ demo. |

## F. Vấn đề và rủi ro đã biết

### Rủi ro contract và tích hợp

- OpenAPI là `0.9.0-draft`, chưa phải integration contract đầy đủ được phê duyệt. Relative server URL cần origin được cấu hình.
- Một số OpenAPI schema progress/sync dùng `object` chung; cần đối chiếu JSON thực tế trong controller/service trước khi sinh typed client.
- `PUT /api/v1/vocabulary/{id}` có semantics cập nhật một phần trong implementation/docs. Coi nó là full replacement có thể làm mất hoặc xóa nhầm field.
- Bigint `version`/`base_version` và sequence là decimal string. Không chuyển sang số floating-point Dart/JS.
- Flutter `AuthApiClient` gọi `/v1/auth/...` trong khi Backend khai báo `/api/v1/auth/...`; đăng ký gửi field `name` không nằm trong schema Backend (`email`, `password`, `captcha_token?` được chấp nhận).
- Backend trả envelope `{status,data,error,metadata}` với token tại `data.session.access_token`/`refresh_token`; Flutter parser tìm token ở root. Auth client test dùng payload giả ở root nên không bắt được mismatch runtime. Backend lỗi cũng đặt message trong `error.message`, còn Auth client đọc `message` ở root.
- Backend register có thể trả `requires_email_confirmation:true` với session null; Flutter parser hiện bắt buộc access token và không hỗ trợ trạng thái pending confirmation. Flutter password validator tối thiểu 6 ký tự, Backend register tối thiểu 8.
- `POST /v1/auth/forgot-password` được gọi từ Flutter nhưng endpoint này không có trong Backend/OpenAPI.
- `SyncApiClient` xử lý sync; chưa có Flutter API client cho profile, vocabulary CRUD trực tiếp, progress hoặc backend OCR.
- Hành vi list/query local không giống hoàn toàn server: local repository có limit/search ordering riêng; không giả định server pagination/filter contract đã có ở local.
- CRUD offset pagination không phải sync cursor. Vocabulary/deck changes và review-event changes dùng feed/cursor riêng.
- Tài liệu mô tả giới hạn/status code; hãy kiểm tra lại với runtime và OpenAPI. Global error handler có thể trả HTTP error code tổng quát; không suy ra mọi mã lỗi trong tài liệu đều được phát ra ở mọi luồng.

### Rủi ro dữ liệu và mock

- UI/controller hiện có các demo/static defaults, không đồng nghĩa với dữ liệu thật hoặc tích hợp backend.
- `kDefaultLocalOwnerId` và AuthState fallback UUID là giá trị cố định dùng trong runtime; SQLite local data có thể bị dùng chung qua các account nếu không đổi owner lifecycle.
- ID/tên trong OpenAPI/Postman/seed/test là ví dụ hoặc fixture, không phải identity/dữ liệu production.
- `AuthApiClient._parseSession` fallback về UUID `00000000-0000-4000-8000-000000000001` và tên `Alex Morgan`; không được coi fallback này là user đã xác thực.
- `SyncController` dùng owner từ DB nhưng access token thuộc user đăng nhập. `SyncApiClient` kiểm tra owner equality và từ chối request với `auth_required`; hiện trạng này làm sync không hoạt động cho user thật và cần thiết kế account-scoped DB an toàn, không chỉ bỏ kiểm tra.
- Mutation local có thể còn pending hoặc conflict. Không hiển thị như dữ liệu server đã xác nhận nếu chưa thể hiện trạng thái sync.
- Không viết lại/xóa SQLite migration hoặc outbox/conflict design khi đang nối UI. Mọi thay đổi schema cần migration bổ sung, kiểm thử nâng cấp và kế hoạch bảo toàn dữ liệu.

### Rủi ro bảo mật

- Flutter có secure token storage, nhưng session restore/refresh/expiry/logout lifecycle chưa hoàn chỉnh. Không lưu bearer/refresh token trong learning SQLite.
- Owner scoping của SQLite không đồng nghĩa với mã hóa dữ liệu lưu trữ hoặc authorization phía server.
- Backend dùng Supabase publishable key phía server cho Auth proxy, không dùng service-role key. Tuyệt đối không đưa Gemini key, Supabase service-role/secret key, password hoặc credential vào Flutter, docs, logs hay commits.
- Theo CAM, Auth/OCR rate limit hiện theo từng process; khi chạy nhiều replica cần edge/shared policy.
- AI/audio chưa tồn tại. Xác định consent, retention, payload limit và bảo vệ log trước khi gửi nội dung/audio người học tới provider.

### OCR và AI

- Backend OCR dùng Tesseract; Flutter hiện có Google ML Kit local OCR trên Android/iOS. Đây là hai engine chưa được thống nhất thành một contract/UX; xác định offline requirement, fallback, normalization và sai khác kết quả trước khi mở rộng.
- OCR trên desktop/test có thể hiện sample text thay vì xử lý ảnh thật; known dictionary/meaning/phonetic và fallback definitions là static demo data.
- `docs/ai-specification.md` đang ở trạng thái phân tích. Model/pricing, prompt, CEFR source và response example đề xuất là **Unverified** như quyết định triển khai; cần kiểm tra lại trước khi sử dụng.
- AI Speaking phải quyết định riêng recording, STT, evaluation và TTS. Roleplay cần contract session/turn và chính sách lưu trữ; JSON mẫu trong spec không thay thế các phần này.

## G. Lộ trình tích hợp

Không redesign UI/UX. Sau khi xác nhận UI được duyệt và trách nhiệm nhóm, hãy nối data layer hiện có vào UI đó.

| Thứ tự | Công việc và phụ thuộc | File dự kiến (chưa chỉnh sửa) | Acceptance criteria |
|---|---|---|---|
| 1 | Sửa Auth contract mismatch (prefix, payload, envelope, pending confirmation, lỗi) và quyết định password reset API. | `app/frontend/flutter_app/lib/src/features/auth/data/auth_api_client.dart`, `auth_controller.dart`, `register_screen.dart`; Backend/OpenAPI nếu API reset được duyệt; tests | Auth client gọi đúng API; tests dùng response envelope thật; không fallback identity; xử lý pending confirmation/error codes. |
| 2 | Khởi tạo/khôi phục session ở app startup, refresh/expiry/logout, secure storage và account lifecycle. | `lib/src/app/`, `lib/src/features/splash/`, `lib/src/features/auth/`, `lib/src/core/network/token_storage.dart`; tests | Restart khôi phục đúng user; token hết hạn được refresh hoặc yêu cầu login; logout/account switch không rò dữ liệu local; không log/lưu token trong SQLite. |
| 3 | Thay owner UUID mặc định bằng owner lấy từ authenticated identity và thiết kế chuyển đổi an toàn cho dữ liệu SQLite hiện có. Nối sync session với DB owner. | `lib/src/features/vocabulary/application/vocabulary_controller.dart`, `lib/src/features/profile/application/sync_controller.dart`, `lib/src/data/local/`, `lib/src/data/offline_learning_session.dart`; migration chỉ khi thật sự cần | Mỗi account có scope riêng; queue cũ không bị gán nhầm user; SyncApiClient owner validation vẫn giữ; test account switch, mismatch, retry và persistence. |
| 4 | Nối Profile và vocabulary feature vào API/session hiện có; xác định rõ online CRUD vs offline outbox source of truth. | `lib/src/features/profile/`, `lib/src/features/vocabulary/`, API/data clients mới hoặc hiện có; tests | Profile fields/nullability/version khớp API. Create/edit/delete hoạt động online/offline; chỉ ACKed record được đánh dấu synced; không fallback profile/owner. |
| 6 | Kiểm chứng Offline Sync end-to-end, giữ nguyên bất biến. | `app/frontend/flutter_app/lib/src/data/offline_learning_session.dart` và `lib/src/data/sync/`; integration tests | Chạy với PostgreSQL/backend; lost ACK replay idempotent; cursor ổn định; version dạng string; tombstone/conflict được giữ; queue tồn tại sau restart. |
| 7 | Tích hợp Progress API; xác định offline review có trong scope hay không trước khi thêm DB migration. | Progress feature files mới; nếu được duyệt, thêm schema migration/version mới trong `app/frontend/flutter_app/lib/src/data/local/migrations.dart`; tests | Test `sm2-v1` fixtures, duplicate event retry, late event, history/summary, timezone/DST và review cursor. Không sửa SQLite migration cũ. |
| 8 | Thống nhất Google ML Kit local và Tesseract Backend (hoặc chọn một chiến lược); nối Backend OCR client nếu cần. | `lib/src/features/ocr/`, `lib/src/data/` hoặc client mới, `pubspec.yaml` chỉ khi được duyệt; tests | Camera/gallery, permission, offline behavior, upload size/error, text mapping và candidate generation rõ; không hiển thị sample như kết quả thật. |
| 9 | Duyệt AI contract và triển khai Backend provider boundary trước Flutter AI client. Sau đó xây explanation/examples, speaking pipeline và roleplay thành từng phần riêng. | Backend modules/controllers/services/tests mới; OpenAPI; Flutter feature modules có thể thêm; config schema; chỉ thêm migration nếu persistence được duyệt | Provider secret chỉ ở Backend; schema được validate; input/output và quota có giới hạn; error/retry được định nghĩa; có audio consent/retention; roleplay session/idempotency và test ≥10 lượt; không đóng gói key vào client. |

### Kế hoạch kiểm thử / cổng tích hợp

- **Baseline:** kiểm tra `git status`, branch và SHA; sau thay đổi chạy Flutter tests/analyze và Backend unit/contract tests phù hợp.
- **Auth/Profile:** backend và Flutter tests cho login hợp lệ/không hợp lệ/pending, expiry/refresh, account switch, secure storage, profile GET/PATCH, field nullable, timezone và stale `base_version`.
- **Vocabulary/Sync:** chạy Flutter HTTP client thật với NestJS/PostgreSQL bên cạnh `MockClient`; CRUD/filter/pagination, lost ACK, replay, batch rollback, version conflict, tombstone, remote delete, merge/audit/recovery và tenant isolation.
- **SQLite:** test fresh install và upgrade từ mọi schema version cũ còn hỗ trợ; xác minh local records, queue, prepared batches, conflict records và cursors không mất. Test native và Web SharedWorker/multiple tabs.
- **Progress:** fixtures `sm2-v1` chính xác, quality bounds, same-ID replay/reuse conflict, late events, server timezone summary/DST và review cursor riêng. Nếu offline review chưa được xác nhận trong scope thì không tự đặt persistence model.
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
