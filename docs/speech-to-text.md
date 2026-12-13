# Nhận diện giọng nói (NGU-06, #35)

Trạng thái: đã tích hợp Android streaming STT với Deepgram và TTS câu mẫu bằng `flutter_tts`. Người dùng xác nhận trên điện thoại Android thật có thể nghe câu mẫu, sử dụng microphone và nhận nội dung thoại. Runtime TTS cũng đã được kiểm tra trên Android 17 emulator: engine kết nối, utterance hoàn thành và dừng khi rời màn hình. Chưa ghi nhận mẫu thiết bị/phiên bản Android hoặc xác nhận riêng các ca quyền bị từ chối, mất mạng và microphone lifecycle; chưa có benchmark WER/độ trễ; Web/iOS chưa hỗ trợ STT.

PROJ-01 (#42), phụ thuộc của issue này, vẫn đang mở và chưa có PRD hay chỉ tiêu phi chức năng trong kho mã (kiểm tra ngày 12/12/2026). Thiết kế dưới đây dựa trên #35 và `docs/design/`; cần rà lại khi PROJ-01 được duyệt.

## 1. So sánh công nghệ

Đánh giá dựa trên tài liệu công bố, không phải số đo của dự án. Ô ghi "chưa kiểm chứng" nghĩa là chưa đối chiếu được với tài liệu gốc.

| Tiêu chí | Trên thiết bị: Android SpeechRecognizer (gói `speech_to_text`) | Trên thiết bị: mô hình nhúng (Vosk, Whisper, sherpa-onnx) | Đám mây: Deepgram Nova-3 streaming |
| --- | --- | --- | --- |
| Độ chính xác tiếng Anh | Tùy máy và dịch vụ nhận diện cài sẵn, khó tái lập | Tùy mô hình; mô hình nhỏ thường kém hơn đám mây (chưa kiểm chứng) | Chưa đo trên dữ liệu của dự án |
| Giọng (accent) | Theo locale máy hỗ trợ | Theo mô hình tải về | `en-US`, `en-GB`, `en-AU`, `en-IN`, `en-NZ`; không có mã riêng cho giọng Việt |
| Chịu nhiễu | Tùy máy | Tùy mô hình | Chưa đo |
| Kết quả tạm (partial) | Có | Tùy thư viện | Có (`interim_results`) |
| Confidence từng từ | Gói Flutter chỉ cho mức câu (chưa kiểm chứng ở phiên bản mới nhất) | Vosk có; thư viện khác tùy | Có, kèm mốc thời gian |
| Độ trễ | Không phụ thuộc mạng nếu chạy offline | Phụ thuộc CPU điện thoại | Phụ thuộc mạng; chưa đo |
| Chi phí, giới hạn | Miễn phí | Miễn phí, tăng dung lượng ứng dụng | Trả theo phút; xem dưới |
| Riêng tư | Có thể gửi âm thanh tới hãng cung cấp dịch vụ máy | Âm thanh không rời máy | Âm thanh gửi tới Deepgram |
| Flutter | Plugin có sẵn | Cần plugin native và phân phối mô hình | WebSocket, không cần thêm gói |
| Backend | Không | Không | Một endpoint cấp token |
| Offline | Tùy máy | Có | Không |

Google Cloud Speech-to-Text V2 và Azure Speech là các phương án đám mây khác. Giá V2 công bố của Google là 0,016 USD/phút cho mức đầu; confidence và giới hạn của hai dịch vụ này chưa được kiểm chứng chi tiết.

### Lựa chọn: Deepgram Nova-3, thu âm bằng mã native của dự án

- #35 yêu cầu thu âm 16 kHz, tự phát hiện im lặng và confidence theo từ. `SpeechRecognizer` tự giữ micro nên ứng dụng không kiểm soát được định dạng âm thanh và ngưỡng im lặng.
- Deepgram cấp token tạm thời, nên ứng dụng gửi âm thanh thẳng tới nhà cung cấp mà không cần khóa API và không đi qua backend.
- Giá Pay-as-you-go cho Nova-3 đơn ngữ streaming là 0,0048 USD/phút (trang giá ghi mức cũ 0,0077), tín dụng ban đầu 200 USD, tối đa 150 kết nối đồng thời. Kiểm tra lại trước khi triển khai. Trang giá không nói `mip_opt_out` có làm đổi giá hay không, trong khi tài liệu API lưu ý có ảnh hưởng: **cần xác nhận với Deepgram**.
- Đánh đổi: không dùng được offline, phải đăng nhập (khách không dùng được), phụ thuộc một nhà cung cấp. Giao diện `LiveTranscriber` cho phép thay nhà cung cấp.

Nguồn: [token tạm thời](https://developers.deepgram.com/reference/auth/tokens/grant), [API streaming](https://developers.deepgram.com/reference/streaming), [KeepAlive](https://developers.deepgram.com/docs/audio-keep-alive), [ngôn ngữ](https://developers.deepgram.com/docs/models-languages-overview), [giá](https://deepgram.com/pricing), [chương trình cải thiện mô hình](https://developers.deepgram.com/docs/the-deepgram-model-improvement-partnership-program), [giá Google](https://cloud.google.com/speech-to-text/pricing).

## 2. Kiến trúc

```text
Flutter ──(1) POST /api/v1/speech/token (JWT Supabase)──> Backend ──(2) /v1/auth/grant (API key)──> Deepgram
Flutter <──(3) token 30 giây + URL streaming──────────── Backend
Flutter ══(4) WebSocket, PCM 16 kHz mono══════════════════════════════════════════════════════════> Deepgram
```

Mã Flutter nằm ở `lib/src/features/speech/`:

| Thành phần | Nhiệm vụ |
| --- | --- |
| `application/speech_session.dart` | Vòng đời một lượt nói: quyền, kết nối, thu, tạm dừng, dừng, lỗi, giải phóng |
| `audio/pcm_normalizer.dart` | Gộp stereo thành mono, đổi tần số lấy mẫu về 16 kHz |
| `audio/voice_activity.dart` | Phát hiện im lặng, gợi ý chất lượng âm thanh |
| `data/` | Lấy token, giao thức Deepgram, WebSocket |
| `platform/` | Kênh tới `AudioCapturePlugin.kt`, quyền micro |

Tái sử dụng cho hội thoại (NGU-05): gọi `speechSessionFactoryProvider`, nghe `snapshots`, gửi `transcript.finalText` làm tin nhắn khi `phase == completed`, và `dispose()` khi rời màn hình. Mỗi lần chỉ một phiên được thu âm. Màn hình Roleplay chưa được nối.

## 3. Thu và xử lý âm thanh

- Android `AudioRecord`, nguồn `VOICE_RECOGNITION`, PCM 16-bit. Thử lần lượt 16000, 48000, 44100 Hz; mono trước, stereo sau. Định dạng thực tế được trả về Dart.
- Khi máy không mở được 16 kHz mono, Dart gộp kênh và đổi tần số bằng bộ lọc windowed-sinc (chống aliasing).
- Gửi đi: `linear16`, 16000 Hz, 1 kênh, theo khối khoảng 100 ms. Không ghi ra tệp.
- Kết nối được mở **trước** khi thu, nên người học chỉ nên nói khi màn hình báo "Đang nghe".
- Mất audio focus (ví dụ có cuộc gọi): nếu đã nghe thấy tiếng nói thì chốt kết quả, nếu chưa thì báo lỗi. Ứng dụng bị ẩn hoặc rời màn hình: hủy lượt nói và nhả micro.
- Chỉ có Android. Bản web báo không hỗ trợ; kho mã chưa có thư mục iOS.

### Tự dừng

| Điều kiện | Mặc định |
| --- | --- |
| Im lặng sau khi đã nói (`silenceTimeout`) | 1,8 giây |
| Không có từ mới (dự phòng cho phòng ồn) | 3,5 giây âm thanh |
| Không nghe thấy gì (`noSpeechTimeout`) | 6 giây |
| Thời lượng tối đa | 30 giây |
| Tạm dừng quá lâu | 60 giây |

Phát hiện giọng nói dựa trên năng lượng với nền nhiễu thích nghi: một khung được coi là tiếng nói khi lớn hơn nền 10 dB (và trên -50 dBFS) trong ít nhất 60 ms.

### Gợi ý tiếng ồn

Ứng dụng chỉ đo **mức âm lượng**, không phân biệt được tiếng ồn với âm thanh khác. Ba gợi ý: âm nền lớn, âm lượng thấp, vỡ tiếng. Ngưỡng chưa hiệu chỉnh trên thiết bị thật.

## 4. Confidence và phát âm

- Giữ confidence từng từ và mức câu (trung bình theo số từ của các đoạn final).
- Từ có confidence dưới 0,6 được liệt kê là "máy nghe chưa chắc".
- Confidence **không** đo chất lượng phát âm; từ có confidence thấp không có nghĩa là phát âm sai. #35 nhắc "từ phát âm kém hoặc bị nuốt": phần đó cần một chức năng đánh giá phát âm riêng, chưa làm.
- Điểm ở màn 14 là tỉ lệ từ trong câu mẫu được nhận diện đúng thứ tự trong transcript, không phải điểm phát âm.
- `smart_format` có thể viết số bằng chữ số, làm lệch phép so khớp với câu mẫu viết bằng chữ.

## 5. Hợp đồng API

`POST /api/v1/speech/token`, header `Authorization: Bearer <JWT Supabase>`. Chi tiết trong `app/backend/api/openapi.json`.

```json
{ "language": "en-US" }
```

```json
{ "status": "ok", "data": { "access_token": "…", "expires_in": 30, "websocket_url": "wss://api.deepgram.com/v1/listen?…", "max_session_seconds": 30 }, "error": null, "metadata": { "requestId": "…" } }
```

| HTTP | Khi nào |
| --- | --- |
| 401 | Thiếu hoặc sai JWT |
| 422 | Trường lạ hoặc ngôn ngữ không hỗ trợ |
| 429 | Quá 10 token/phút/người dùng (theo từng tiến trình), có `Retry-After` |
| 503 | Chưa cấu hình, Deepgram lỗi, giới hạn hoặc quá 5 giây |

Ứng dụng chỉ chấp nhận URL `wss://api.deepgram.com`. Giới hạn 30 giây do **ứng dụng** thực thi: một client bị sửa có thể giữ kết nối lâu hơn hoặc đổi tham số, vì token chỉ cần hợp lệ lúc mở kết nối. Cần đặt cảnh báo chi phí trên tài khoản Deepgram; nếu cần chặn tuyệt đối phải chuyển sang chuyển tiếp qua backend.

## 6. Cấu hình

| Biến (backend) | Mặc định | Ghi chú |
| --- | --- | --- |
| `DEEPGRAM_API_KEY` | trống | Khóa có vai trò Member trở lên. Trống thì STT trả 503 |
| `DEEPGRAM_MODEL` | `nova-3` | |
| `DEEPGRAM_TIMEOUT_MS` | `5000` | |

Flutter không cần khóa nào; dùng `LEXI_API_BASE_URL` như các tính năng khác.

## 7. Riêng tư và lưu trữ

- Ứng dụng và backend không lưu âm thanh hay transcript xuống đĩa hoặc cơ sở dữ liệu; backend không nhận âm thanh.
- Âm thanh được gửi tới Deepgram khi người học bấm "Bắt đầu nói". Màn hình có ghi chú điều này.
- URL luôn kèm `mip_opt_out=true`. Theo tài liệu Deepgram, dữ liệu khi đó chỉ được giữ trong thời gian cần để xử lý; tài liệu không nêu số ngày.
- Trước khi phát hành cần chính sách quyền riêng tư và xem xét người dùng vị thành niên (thuộc PROJ-01).

## 8. Benchmark

**Chưa có kết quả.** Cần khóa Deepgram, bộ ghi âm và thiết bị Android.

### WER và độ trễ phía nhà cung cấp

```bash
cd app/backend
DEEPGRAM_API_KEY=... npm run benchmark:stt -- duong-dan/manifest.json bao-cao.json
```

```json
{
  "dataset": "Ghi âm của nhóm, đợt 1",
  "network": "Wi-Fi, ghi rõ tốc độ",
  "samples": [
    { "id": "vn-01-quiet", "file": "audio/vn-01.wav", "reference": "I try to learn something new every day.", "accent": "vi", "condition": "quiet", "language": "en-US" }
  ]
}
```

Tệp phải là WAV PCM 16 kHz mono 16-bit. Script phát theo tốc độ thực, tính WER toàn tập (tổng lỗi / tổng từ, bỏ hoa thường và dấu câu; số nên viết thống nhất bằng chữ số hoặc chữ) và p50/p95 của `finalize_ms`, `partial_lag_ms`. Không commit bản ghi giọng người khi chưa được đồng ý.

Bộ dữ liệu đề xuất: tối thiểu 100 câu, ít nhất 10 người, gồm giọng Việt và ít nhất hai giọng khác (Mỹ, Anh hoặc Ấn), ghi bằng điện thoại ở phòng yên tĩnh; thêm một tập có tiếng ồn để báo cáo riêng. "Điều kiện bình thường" là tập yên tĩnh.

### Độ trễ trên thiết bị

Script không tính thời gian xử lý trên điện thoại. `SpeechSnapshot.metrics` đo trên máy: `finalizeLatency` (từ lúc dừng đến khi có transcript cuối), `firstPartialAfter`, `averagePartialLag`. Hiện chưa hiển thị trên giao diện; khi đo cần ghi log tạm và ghi rõ máy, phiên bản Android, mạng, số mẫu.

"Độ trễ dưới 1 giây" được hiểu là p95 của `finalizeLatency`. Nó không gồm 1,8 giây chờ im lặng trước khi tự dừng, và không gồm thời gian xin token, kết nối trước khi thu. Cần nhóm xác nhận cách hiểu này.

## 9. Kiểm thử

```bash
cd app/frontend/flutter_app && flutter analyze && flutter test
cd app/backend && npm run typecheck && npm run test:coverage
```

Test không cần khóa thật: nhà cung cấp, micro và quyền đều được giả lập.

Kiểm tra tay trên thiết bị (chưa thực hiện): cấp quyền; từ chối; từ chối vĩnh viễn rồi mở Cài đặt; tự dừng; ngập ngừng giữa câu; phòng ồn; cuộc gọi đến; thoát ứng dụng khi đang thu; mất mạng giữa chừng; máy không hỗ trợ 16 kHz.
