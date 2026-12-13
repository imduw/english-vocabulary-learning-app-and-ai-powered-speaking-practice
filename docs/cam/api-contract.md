# CAM-04 — Hợp đồng API cốt lõi, bản nháp 0.10.0

Nguồn máy đọc: [OpenAPI 3.0.3](../../app/backend/api/openapi.json). Bộ request: [Postman collection](../../app/backend/api/postman.collection.json). Đây là đề xuất chờ Đức và Nguyên review, chưa phải toàn bộ CAM-04.

## Mở và kiểm tra

Trong app/backend: `npm.cmd run api:validate` để kiểm tra OpenAPI và ví dụ theo JSON schema. Khi Backend đang chạy, mở `http://localhost:3000/docs/`; file gốc được phục vụ ở `/openapi.json`. Swagger dùng asset local, không cần CDN hoặc gửi spec đến validator công cộng. Không lưu token qua các lần tải lại UI.

Import Postman collection, đặt base_url cho môi trường của mình. access_token để trống mặc định. Chỉ đặt access token Supabase thật trên máy; không export token vào Git. NestJS proxy Supabase Auth cho register/login/refresh/recovery và logout theo session hiện tại. Xem [CAM-07](cam-07-auth.md).

Đã có environment [local 3000](../../app/backend/api/postman.local.environment.json) và [Supabase development 3001](../../app/backend/api/postman.supabase-dev.environment.json), token để trống/type secret. Mọi raw body Postman được kiểm tra theo request schema; xem [CAM-12](cam-12-operations.md) để import/gửi từng request và thay ID/version fixture.

## Các endpoint

| Nhóm | Endpoint | Trạng thái |
| --- | --- | --- |
| Sức khỏe | GET /health, GET /health/live | Đã triển khai |
| Auth công khai | POST /api/v1/auth/register, /login, /refresh, /forgot-password | Đã triển khai proxy Supabase; reset phản hồi chung để tránh dò email |
| Auth có xác thực | POST /api/v1/auth/logout | Thu hồi refresh session hiện tại (scope local); access JWT còn hiệu lực đến expiry |
| Hồ sơ | GET, PATCH /api/v1/user/profile | Đã triển khai và kiểm thử Supabase thật |
| Bộ thẻ | GET, POST /api/v1/decks | Đã triển khai |
| Bộ thẻ theo ID | GET, PATCH, DELETE /api/v1/decks/{id} | Đã triển khai |
| Từ vựng | GET, POST /api/v1/vocabulary | Đã triển khai |
| Từ vựng theo ID | GET, PUT, DELETE /api/v1/vocabulary/{id} | Đã triển khai |
| Xử lý OCR | POST /api/v1/ocr/process | Đã triển khai, native benchmark và Supabase thật đạt; [CAM-13](cam-13-ocr.md) |
| Nhập OCR hàng loạt | POST /api/v1/vocabulary/batch | Đã triển khai |
| Đồng bộ | POST /api/v1/sync/batch, GET /api/v1/sync/changes | Đã triển khai; kiểm thử API/PostgreSQL/Supabase thật |
| Tiến độ | POST /api/v1/progress/review, GET /api/v1/progress/summary, GET /api/v1/progress/history | Đã triển khai, Supabase thật đạt; Cảm xác nhận SM-2 0–5 |
| Đồng bộ lượt ôn | GET /api/v1/progress/changes | Cursor riêng, commit order; hỗ trợ replay lịch offline |

OpenAPI/Postman hiện mô tả 27 operation; kiểm thử contract đạt. Xem [CAM-05](cam-05-crud.md), [CAM-09/10](cam-09-10-sync.md), [CAM-06](cam-06-progress.md) và [CAM-07](cam-07-auth.md). Ví dụ Swagger/Postman là fixture; thay UUID khi tạo dữ liệu thật. API nghiệp vụ cần Bearer; bốn route Auth công khai không yêu cầu Bearer, logout yêu cầu access token.

0.10.0-draft bổ sung Auth recovery/logout. Mật khẩu/rotation do Supabase quản lý, no-store, whitelist/rate limit; session login/refresh được xác minh JWKS. Password recovery không nhận redirect do client gửi và luôn trả acknowledgement chung cho email hợp lệ. Logout scope local thu hồi refresh session; JWT đã cấp không bị vô hiệu ngay vì Backend xác minh JWT offline. Parent/reuse exception vẫn áp dụng; không phải strict immediate old-token invalidation.

0.8.0-draft thêm OCR multipart với JPEG/PNG/WebP ≤10 MiB, xác minh JWT, lỗi 400/413/422/429/503 và Retry-After cho quota/capacity. Response có text/words/bbox/context/sentences/language và image geometry trên ảnh gốc đã auto-orient. OCR không tạo DB record/version/receipt; xem [hợp đồng OCR](cam-13-ocr.md).

0.7.0-draft thêm tags vào card/create/update/batch và sync payload/record; GET vocabulary có tag, sort, order và q tìm cả tên nhãn. Không thêm operation mới. Tag 0–20 tên, trim/NFC/case-insensitive uniqueness, [] để gỡ hết, bỏ field khi update để giữ nguyên. Chi tiết [CAM-05 tags](cam-05-tags.md). Card cũ/snapshot/receipt đã được migration 007 bổ sung tags=[]; client đọc dữ liệu local cũ cần default tương tự.

## Quy tắc chung đề xuất

- Bearer access token Supabase, không gửi refresh token cho API nghiệp vụ. Server lấy owner từ token đã xác minh; request body không nhận user_id.
- Response giữ status/data/error/metadata. Thành công error=null; lỗi data=null. Header x-request-id hỗ trợ đối chiếu log.
- UUID do client tạo cho deck/card để sẵn sàng offline. Không UNIQUE theo word; cùng từ khác ngữ cảnh được tạo thẻ khác nhau.
- version và base_version là chuỗi số nguyên dương vì PostgreSQL bigint có thể vượt độ chính xác số nguyên JavaScript. Không dùng thời gian thiết bị làm version.
- Update phải có base_version và ít nhất một trường chỉnh sửa; server kiểm tra và tăng version trong cùng thao tác ghi. DELETE truyền base_version ở query. Version cũ trả 409 và không thay đổi dữ liệu.
- Omitted field giữ nguyên; null xóa giá trị nullable. Các giá trị text bắt buộc được trim, không nhận chuỗi chỉ có khoảng trắng; giới hạn độ dài theo schema. display_name nếu không null phải có nội dung. Các text nullable khác có thể rỗng theo schema; UI nên dùng null khi không có dữ liệu.
- Card dùng PUT theo issue CAM-05, nhưng hợp đồng quy định cập nhật các trường được gửi, không thay thế toàn bộ resource. Nhóm cần xác nhận cách gọi này trước sinh client.
- Chỉ liệt kê dữ liệu chưa soft-delete và có parent còn hoạt động. Resource của người khác hoặc đã xóa trả 404 để không tiết lộ sự tồn tại; thiếu/sai token trả 401. 403 dùng cho thao tác bị cấm mà không tiết lộ resource ngoài quyền.
- Các code 400/401/403/404/409/422/429/500/503 đã được định nghĩa cho phiên bản API tương lai. Error handler nền tảng hiện chưa triển khai toàn bộ mã lỗi nghiệp vụ; không coi spec là chứng nhận behavior đã chạy.
- Hồ sơ được provision idempotent sau xác minh Auth; Auth user không còn tồn tại trả 401, profile đã xóa không thể đọc/sửa; thiếu cấu hình Auth hoặc keys không truy cập được trả 503.

## Danh sách, tìm kiếm và batch

- limit mặc định 20, tối đa 100; offset >=0. Đề xuất sort cố định updated_at DESC, id ASC. Phản hồi danh sách có metadata.pagination gồm limit/offset/has_more.
- Offset dùng cho UI online; khi có ghi đồng thời có thể thấy dịch chuyển trang. Không dùng phân trang này thay delta cursor của CAM-09.
- Từ vựng lọc deck_id/is_favorite/tag và q; q tìm substring literal không phân biệt hoa/thường trong word/meaning/tên tag. Có sort=updated_at/created_at/word và order=asc/desc, phá hòa id ASC. Benchmark local có tag đạt query p95 <50ms; không cam kết tìm không dấu hoặc SLA HTTP/production.
- Batch 1–100 thẻ, all-or-nothing. Trả theo thứ tự đầu vào, không pagination. Một item không hợp lệ hoặc parent không truy cập được làm thất bại cả batch.
- Trùng ID ở CRUD thông thường trả 409; client offline dùng sync/batch với operation_id và receipt để retry cùng request sau timeout. Không áp dụng bảo đảm receipt của sync cho route CRUD thường.
- Xóa deck kèm soft-delete card đã triển khai trong cùng transaction; cần Đức xác nhận UI trước nghiệm thu. Không xóa media vật lý từ API này.

## Hướng dẫn tích hợp Frontend

Tầng dữ liệu Dart đã có tại [CAM-08/09/10 offline](cam-08-10-offline.md); UI/Auth của nhóm cần nối vào module này. Backend giới hạn JSON 1 MiB (quá giới hạn trả 413), client batch 512 KiB/100 mutation. Với Web, cấu hình CORS_ORIGINS theo origin chính xác; mặc định tắt CORS, không dùng wildcard.

Đức dùng example JSON từ spec để xây model và UI; Backend nghiệp vụ đã chạy, có thể tích hợp bằng token thật. Kết quả ghi dữ liệu thật phải lấy từ response API, không dùng ID trong fixture lặp lại.

Khi CAM-07/CAM-05 hoàn thành, kiểm tra theo thứ tự: nhận token từ Supabase → GET profile → POST deck → POST vocabulary → GET danh sách → PUT với base_version → DELETE. Kiểm chứng tài khoản A không đọc/sửa hoặc liên kết tới dữ liệu B.

## Phần chưa nằm trong bản contract này

Media upload và AI streaming chưa có trong OpenAPI đợt này; cần thống nhất contract cùng Đức/Nguyên. Progress SM-2 có từ 0.5.0-draft, review feed từ 0.6.0-draft; còn review mastery/múi giờ và acceptance criteria. Cảm bàn giao API; thành viên frontend chịu trách nhiệm UI/client. CAM-04 chưa đủ điều kiện đóng trước review nhóm.

Checklist review: chốt soft-delete deck; xác nhận PUT partial semantics/version chuỗi và hợp đồng pagination/search/tag/sort; xác nhận tên trường với bên tích hợp và quy tắc lỗi. Auth guard/validation/Repository, OCR và API tests đã có; các module còn thiếu cần bổ sung tiếp.

Đặc tả dựa trên [OpenAPI 3.0.3](https://spec.openapis.org/oas/v3.0.3.html); Swagger dùng [Swagger UI](https://swagger.io/docs/open-source-tools/swagger-ui/usage/installation/).

## Phase 0 — baseline tích hợp đã kiểm chứng

Đối chiếu source Backend, OpenAPI và cấu hình Flutter ngày 11/12/2026. Đây là baseline kỹ thuật, **không thay thế phê duyệt contract của nhóm**:

| Chủ đề | Điều đã xác minh |
| --- | --- |
| API origin | NestJS mặc định cổng `3000`; cấu hình Supabase development hiện dùng `3001`. Flutter nhận origin qua `LEXI_API_BASE_URL`, mặc định `http://10.0.2.2:3000` (Android emulator). Web và thiết bị thật cần origin phù hợp với môi trường; base URL là origin, không kèm `/api/v1`. |
| CORS | Tắt nếu `CORS_ORIGINS` rỗng; nếu bật, Backend chỉ cho phép các origin chính xác, không credentials. Web phải cấu hình origin của frontend tại Backend; production dùng HTTPS. |
| Envelope/lỗi | API trả envelope `status/data/error/metadata`; lỗi dùng `error.code` và `error.message`, kèm `metadata.requestId`. Business API cần Bearer access token. `version`/`base_version` là chuỗi bigint thập phân. |
| Auth | Runtime dùng `/api/v1/auth/{register,login,refresh}`; đăng ký chờ xác nhận có thể trả session null. Flutter Auth client hiện còn gọi path thiếu `/api`, gửi `name`, đọc token sai cấp envelope và gọi forgot-password chưa có route Backend. |
| Contract validation | `npm.cmd run api:validate` đạt 4/4 test tại snapshot kiểm tra; OpenAPI hợp lệ, có 25 operation và ví dụ khớp schema. Bộ này kiểm tra tài liệu/schema/Postman, không chứng minh mọi response runtime khớp OpenAPI. |
| OCR/AI | Backend OCR có `POST /api/v1/ocr/process`; chưa có API AI, Speaking, Roleplay hoặc reset mật khẩu trong Backend/OpenAPI. Đã chọn kết hợp ML Kit và Backend OCR theo lựa chọn của người dùng, không tự động upload ảnh. |

### Quyết định và điểm cần chốt tiếp

- **Môi trường kiểm thử:** đã chốt kiểm thử cả local Docker (`localhost:3000`) và Supabase development (`localhost:3001`).
- **Quên mật khẩu:** đã chốt và triển khai public `POST /api/v1/auth/forgot-password`; email hợp lệ nhận acknowledgement chung để không tiết lộ tài khoản có tồn tại. Backend gọi Supabase Auth theo recovery redirect cấu hình ở project; client không thể truyền redirect URL. Không gửi credential provider xuống Flutter.
- **Review offline:** đã chốt lưu review events bền vững ở client và đồng bộ lại khi online; cần thiết kế schema/migration SQLite mới, không sửa migration cũ.
- **OCR:** đã chốt kết hợp ML Kit và Backend OCR theo lựa chọn rõ ràng của người dùng, không tự động upload ảnh. Cần xác định UX/consent và cách hiển thị engine/kết quả trong phase OCR.
- Contract còn cần nhóm review/duyệt; các điểm đang chờ nêu trong tài liệu này không được coi là đã được phê duyệt chỉ vì OpenAPI validation thành công.

### Phase 1 — Auth contract

OpenAPI 0.10.0-draft và Postman đã thêm recovery cùng `POST /api/v1/auth/logout`; logout yêu cầu access JWT và thu hồi refresh session hiện tại qua Supabase scope=local. Flutter client đọc envelope, hỗ trợ đăng ký pending email confirmation, khôi phục session ở Splash, refresh token sắp/hết hạn và lưu expiry trong secure storage. Logout luôn xóa credential cục bộ; UI báo rõ nếu chưa xác nhận thu hồi phía server. Backend/Postman fixtures và Flutter tests đã được cập nhật; kiểm thử fixtures không thay cho provider thật. Xem [CAM-07](cam-07-auth.md).

### Phase 2 — owner-scoped local data

Flutter chọn SQLite owner từ Auth UUID; guest dùng phân vùng riêng giữ nguyên file `learning_v2.db`, còn mỗi Auth account có file `learning_v2_<user UUID>.db`. Repository reload khi đổi owner; sync dùng cùng owner database và access session. Không tự chuyển dữ liệu legacy sang tài khoản vì không thể xác định chủ sở hữu; dữ liệu cũ vẫn truy cập được ở chế độ Guest. Xem [CAM-08/09/10](cam-08-10-offline.md).

### Phase 3 — Profile API và local-first CRUD

Flutter Profile gọi `GET/PATCH /api/v1/user/profile` bằng access token của Auth owner, kiểm tra `user_id`, dùng `version`/`base_version` dạng chuỗi và chỉ cập nhật UI sau PATCH thành công. Guest không gọi Profile API và vẫn chỉnh sửa tên cục bộ. Lỗi mạng, 401 và stale-version 409 được hiển thị; có thể tải lại hồ sơ để lấy version mới. Avatar chưa có field trong API nên chỉ tồn tại trong state hiện tại. Vocabulary CRUD tiếp tục ghi SQLite/outbox theo owner; không gọi trực tiếp CRUD REST để tránh bỏ qua idempotency và sync queue. Chưa chạy kiểm thử Supabase thật. Xem `profile_api_client.dart`, `profile_controller.dart` và Flutter profile tests.

### Phase 4 — Cloud Sync end-to-end

Đã nối nút Sync vào worker, phản ánh các trạng thái retry/bị chặn/xác thực thay vì báo thành công sai, giữ nguyên prepared batch khi thử lại và không vượt `Retry-After`, fencing khi đổi account và hiển thị chính xác tổng outbox. **Kiểm chứng local end-to-end đạt** qua `node scripts/verify-local.mjs --offline-client`: tổng thể backend/PostgreSQL PASS, riêng Flutter/Dart HTTP↔SQLite↔PostgreSQL có 5/5 check đạt — restart/lost response/exact replay, merge hai thiết bị không xung đột field, audit/recovery khi xung đột cùng field, tách biệt server/local theo owner và remote delete không hồi sinh dữ liệu/xuất hiện orphan. Kết quả được lưu tại `docs/cam/benchmarks/offline-client-http.json`; các bước khác trong lệnh cũng xác nhận CRUD, progress, sync protocol, tải đồng thời và phục hồi kết nối DB. **Phase 4 hoàn tất cho local Docker/PostgreSQL**. Đây không phải kiểm chứng Supabase thật, môi trường production, hoặc email/provider behavior.

### Phase 5 — Flutter Progress / SM-2

Flutter review tạo event UUID ổn định và lưu bền vững trong SQLite schema v3 cùng transaction cập nhật tag/outbox của card. `ProgressApiClient` gọi `POST /progress/review`, `GET /summary`, `GET /history`, `GET /changes`; `ProgressSyncWorker` giữ request body/event ID khi retry, áp dụng backoff/`Retry-After`, kiểm tra owner, lưu review cursor độc lập với deck/card và cache summary/history. Đồng bộ learning records chạy trước review event để card mới tồn tại server-side; account có review event đang chờ không thể xóa card/deck cho tới khi event được ACK. Guest vẫn lưu event trên DB Guest, không upload và không chuyển dữ liệu sang account. UI kết quả hiển thị summary/history khi có cache/API, trạng thái pending và retry.

**Backend Integration Acceptance local: PASS.** Chạy `npm.cmd run build` và `node scripts/verify-local.mjs --progress-flutter-client-only` từ `app/backend`. Harness dùng Flutter/Dart `ProgressApiClient`, `ProgressSyncWorker`, `SyncApiClient` và SQLite FFI qua HTTP thật tới NestJS, kết nối PostgreSQL local Docker; không dùng `MockClient`, không tải `.env` hay dùng Supabase Production. JWT/JWKS fixture ES256 được tạo tạm cho lượt test.

| Tình huống | Kết quả và bằng chứng |
| --- | --- |
| Learning sync trước review; Review, Summary, History, Changes, ACK/cursor | **PASS** — HTTP 200; request log xác nhận sync batch chạy trước review. PostgreSQL xác nhận owner, event/receipt và review state; SQLite xác nhận outbox đã ACK, review event synced, sequence/cursor và history đã lưu. |
| Mất response sau commit, retry cùng Event UUID | **PASS** — proxy đóng socket sau HTTP 200 và sau khi PostgreSQL đã commit; lần retry cùng UUID/payload nhận 200, receipt replay giống response gốc và PostgreSQL vẫn đúng một event. |
| Restart khi còn review pending | **PASS** — trước restart PostgreSQL chưa có event; process Dart mới mở lại SQLite, gửi review và nhận ACK; PostgreSQL có một receipt, SQLite chuyển pending → synced và lưu cursor. |
| Hai user không thể đọc/ghi Progress của nhau | **PASS** — user B đọc history của card A rỗng (200), ghi review card A nhận 404, dùng cursor A nhận 422; PostgreSQL không có event/state chéo owner. |
| Backend bận, HTTP 503 và `Retry-After` | **PASS** — 96 request áp lực thật tạo 64 × 200 và 32 × 503; worker nhận 503 cùng `Retry-After: 1`, giữ event pending khoảng 994 ms trong lần chạy đạt, sau đó retry nhận 200. PostgreSQL có một receipt cho UUID. |

Backend Progress đặt `Retry-After: 1` trên 503; quy ước phù hợp header 503 trong OpenAPI và không đổi thuật toán retry/backoff phía Flutter. Fixture deck/card được soft-delete qua API; immutable review receipts được giữ lại. Kết quả xác nhận local Docker/PostgreSQL, không xác nhận Supabase/production hoặc UI runtime trên thiết bị thật. Backend vẫn là nguồn authoritative cho SM-2; changes/history không trả current state từng card, nên offline UI không khẳng định lịch due chính xác trước sync.

**Supabase development Flutter-client acceptance: PASS.** Chạy `npm.cmd run test:supabase:progress-flutter` từ `app/backend`. Script chỉ đăng nhập `TEST_A` trong cấu hình development, chạy Dart/SQLite FFI client qua HTTP thật tới backend cổng 3001, kiểm tra learning outbox ACK trước Progress review ACK, review history, summary và cursor; sau đó soft-delete deck/card và thu hồi session kiểm thử. Không dùng MockClient. Lượt nghiệm thu này đã tạo một review event bất biến trong tài khoản TEST_A; event không thể xóa và làm tăng thống kê ôn tập của tài khoản đó. Bằng chứng này xác nhận Flutter/Dart data client với Supabase development, không thay thế kiểm thử ứng dụng đang chạy trên Android/Web hoặc kiểm thử production.

### Phase 6 — Flutter AI

Flutter gọi các API Gemini qua backend; khóa Gemini không được đưa vào ứng dụng. Vocabulary detail hỗ trợ giải thích từ, màn tạo/sửa flashcard hỗ trợ tạo và chọn câu ví dụ. Role-play cho phép nhập tình huống tự do bằng tiếng Việt/Anh, chọn trình độ CEFR, xem trước/chỉnh sửa/tạo lại kịch bản AI, bắt đầu/tiếp tục phiên, gửi và retry lượt chat, kết thúc phiên và xem nhận xét. Các endpoint AI yêu cầu phiên Supabase đã đăng nhập; Guest được hướng dẫn đăng nhập. Retry dùng lại `client_message_id` để backend không tạo lượt trùng.

**Kiểm chứng cập nhật (13/12/2026):** Backend build và bộ kiểm thử AI/Role-play liên quan đạt (**44/44**); bộ backend đầy đủ trước lần tinh chỉnh report gần nhất đạt **152/152**. Flutter analyzer sạch, toàn bộ tests đạt (**119/119**), Android debug APK và Flutter Web build thành công. Web build có cảnh báo tương thích WASM từ `flutter_tts`; build Web tiêu chuẩn vẫn đạt. Migration `010_roleplay_session_deletion.sql` đã áp dụng trên Supabase development; Docker image mới đã build và backend được recreate. Route DELETE có trên backend đang chạy. Kiểm thử live Role-play xác nhận 2 và 10 lượt chat, report, history, cách ly user và xóa; session test đã xóa, tài khoản test đã logout. Sau tối ưu, mẫu 10 lượt chat mới nhất có median 2,65 giây nhưng p95/max 5,25 giây; report mất 2,79 giây. Đây chưa phải đo SLA: report đạt mục tiêu 3 giây trong mẫu này, chat p95 chưa đạt. Backend ghi thời lượng từ lúc bắt đầu generation đến khi phản hồi được xác thực, không log prompt hoặc câu trả lời. Người dùng xác nhận đã thử Speaking trên điện thoại Android thật và nghe được TTS, dùng microphone, nhận nội dung thoại; Android 17 emulator cũng xác nhận utterance TTS hoàn tất và dừng khi điều hướng. Chưa ghi nhận model thiết bị hoặc thử nghiệm quyền bị từ chối/mất mạng riêng. Điểm Speaking là độ khớp transcript, không phải đánh giá ngữ âm/âm vị. AI client phân biệt các mã 429 do yêu cầu đang chạy, giới hạn nội bộ và provider.

**Còn lại Phase 6:** đánh giá thủ công chất lượng/giữ vai trò của hội thoại và đo latency trên mẫu lớn hơn, đặc biệt chat p95 hiện vượt mục tiêu 3 giây; report cần theo dõi thêm dù mẫu gần nhất đạt 2,79 giây. Các ca Speaking từ chối quyền microphone/mất mạng chưa được ghi nhận; STT trên Web/iOS chưa được tích hợp. Role-play là văn bản và không chấm phát âm. Không mở rộng scope sang pronunciation assessment chuyên sâu nếu chưa có yêu cầu riêng. Xem `docs/ai-roleplay.md` và `docs/speech-to-text.md`.
