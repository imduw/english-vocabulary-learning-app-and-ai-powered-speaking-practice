# Lexi

**Learn words in context. Build confidence through practice.**
Học từ vựng trong ngữ cảnh, củng cố kiến thức và thực hành giao tiếp tiếng Anh.

Lexi là ứng dụng học tiếng Anh đang được phát triển, kết hợp quản lý từ vựng,
ôn tập lặp lại ngắt quãng, đọc văn bản qua OCR và thực hành cùng AI. Ứng dụng
Flutter kết nối với REST API viết bằng NestJS, lưu dữ liệu học tập cục bộ bằng
SQLite và sử dụng PostgreSQL cho dịch vụ backend.

[![Flutter](https://img.shields.io/badge/Flutter-3.47.4-02569B?logo=flutter&logoColor=white)](https://flutter.dev/)
[![Dart SDK](https://img.shields.io/badge/Dart-SDK%20%5E3.13.2-0175C2?logo=dart&logoColor=white)](https://dart.dev/)
[![Platforms](https://img.shields.io/badge/platforms-Android%20%7C%20Web-4C8BF5)](#nền-tảng)
[![Backend CI](https://github.com/imduw/english-vocabulary-learning-app-and-ai-powered-speaking-practice/actions/workflows/backend-ci.yml/badge.svg?branch=develop)](https://github.com/imduw/english-vocabulary-learning-app-and-ai-powered-speaking-practice/actions/workflows/backend-ci.yml)
[![Offline data CI](https://github.com/imduw/english-vocabulary-learning-app-and-ai-powered-speaking-practice/actions/workflows/offline-data-ci.yml/badge.svg?branch=develop)](https://github.com/imduw/english-vocabulary-learning-app-and-ai-powered-speaking-practice/actions/workflows/offline-data-ci.yml)

> **Trạng thái:** Đang phát triển; các giới hạn nền tảng và dịch vụ được ghi rõ bên dưới.
> **Giấy phép:** [NEED UPDATE — repository hiện chưa theo dõi tệp LICENSE.]

## Xem trước ứng dụng

Repository hiện chưa có ảnh chụp giao diện được theo dõi trong Git. Một ảnh
chụp cục bộ chưa commit sẽ không hiển thị với người đọc README nên không được
dẫn liên kết tại đây.

| Màn hình | Ảnh xem trước | Chú thích |
| --- | --- | --- |
| Home | **[NEED UPDATE — bổ sung ảnh Home đã được duyệt và commit]** | Lối tắt học tập, tiến độ và chuỗi ngày học |
| OCR và từ vựng | **[NEED UPDATE — bổ sung ảnh OCR đã được duyệt và commit]** | Nhận diện văn bản và chọn từ để học |
| Luyện nói | **[NEED UPDATE — bổ sung ảnh luyện nói đã được duyệt và commit]** | Giao diện luyện nói hiện tại trên Android |
| Cài đặt | **[NEED UPDATE — bổ sung ảnh Cài đặt đã được duyệt và commit]** | Tùy chọn giao diện và trạng thái đồng bộ |

Chưa tìm thấy logo hoặc banner Lexi đã được theo dõi trong Git. Hình launcher
hiện có là icon mẫu Flutter nên không được sử dụng như nhận diện thương hiệu.

## Tính năng hiện đã triển khai

- **Học từ vựng:** Thêm và quản lý từ vựng, lưu ngữ cảnh/ví dụ và ôn tập các từ
  đã lưu.
- **Học từ văn bản OCR:** Ứng dụng Android nhận diện chữ từ ảnh và cho phép
  chọn từ để học. Backend cũng cung cấp API OCR.
- **Ôn tập lặp lại ngắt quãng:** Thực hiện phiên ôn tập và ghi nhận tiến độ
  học qua luồng review của ứng dụng.
- **AI:** Backend cung cấp giải thích/ví dụ từ vựng và hội thoại nhập vai bằng
  văn bản, kèm lịch sử phiên và báo cáo cuối buổi. Yêu cầu AI đi qua backend;
  khóa API không được nhúng trong ứng dụng Flutter.
- **Luyện nói:** Android hỗ trợ nhận diện giọng nói trực tuyến qua token
  Deepgram ngắn hạn do backend cấp, cùng chức năng đọc câu mẫu bằng TTS khi
  nền tảng hỗ trợ. Điểm so sánh dựa trên độ khớp transcript, **không đánh giá
  chất lượng phát âm**.
- **Học ngoại tuyến:** Từ vựng và dữ liệu học được lưu cục bộ bằng SQLite.
  Dữ liệu khách chỉ lưu trên thiết bị; tài khoản đã xác thực có thể đồng bộ
  với backend.
- **Giao diện:** Có chế độ Sáng, Tối và Theo hệ thống trong Cài đặt. Cài đặt
  mới mặc định dùng chế độ Tối; lựa chọn được lưu cục bộ.

## Nền tảng

| Nền tảng | Hỗ trợ và giới hạn hiện tại |
| --- | --- |
| Android | Nền tảng di động chính. Luồng OCR dùng camera và nhận diện giọng nói trực tiếp hiện dành riêng cho Android. |
| Web | Có cấu hình build Flutter Web. SQLite Web cần worker/WASM; OCR bằng camera và nhận diện giọng nói trực tiếp chưa được hỗ trợ trên Web. |
| iOS | **[NEED UPDATE]** Repository chưa có thư mục project iOS và chưa xác minh build iOS. |

Một số tính năng cần backend và dịch vụ ngoài được cấu hình. Xác thực tài khoản
và đồng bộ đám mây dùng backend kết nối Supabase; AI và nhận diện giọng nói cần
credential của nhà cung cấp ở backend. PostgreSQL Compose cục bộ phục vụ phát
triển backend, không thay thế Supabase Auth.

## Kiến trúc

```mermaid
flowchart LR
    U[Ứng dụng Android / Web<br/>Flutter + Riverpod] -->|REST API| B[NestJS backend]
    U <--> L[(SQLite cục bộ)]
    B --> P[(PostgreSQL)]
    B --> S[Supabase Auth / JWT]
    B --> G[Gemini API]
    B --> O[Xử lý OCR]
    B -->|Cấp speech token ngắn hạn| D[Deepgram]
    U -->|Âm thanh streaming trên Android| D
```

Flutter dùng Riverpod để quản lý trạng thái, GoRouter để điều hướng và Material
3 cho giao diện; mã được tổ chức theo feature trong
`app/frontend/flutter_app/lib/src`. Ứng dụng quản lý dữ liệu học cục bộ và
đồng bộ. NestJS cung cấp REST API, tích hợp xác thực, truy cập/migration
PostgreSQL, xử lý OCR, gọi AI và cấp token speech.

### Công nghệ

| Thành phần | Công nghệ trong repository |
| --- | --- |
| Ứng dụng | Flutter, Dart, Riverpod, GoRouter, Material 3 |
| Lưu trữ cục bộ | SQLite (`sqflite` và platform adapters), secure token storage, SharedPreferences cho tùy chọn theme |
| API | NestJS 11, TypeScript, PostgreSQL, OpenAPI/Swagger |
| Xác thực | Tích hợp Supabase Auth và xác minh JWT |
| AI và giọng nói | Gemini qua backend; Deepgram streaming STT; Flutter TTS |
| OCR | Camera/image flow và nhận diện chữ native trong Flutter; OCR API ở backend |
| Phát triển và CI | Docker Compose, GitHub Actions |

## Cấu trúc repository

```text
.
├── .github/workflows/          # CI cho backend và dữ liệu offline
├── app/
│   ├── backend/                # NestJS API, PostgreSQL migrations, OpenAPI
│   ├── frontend/flutter_app/   # Ứng dụng Flutter Android và Web
│   └── scripts/                # Build Flutter Web và tiện ích chạy Web qua LAN
├── contracts/                  # Fixture cho các contract dùng chung
├── docs/                       # Kiến trúc, tính năng, vận hành và kiểm thử
├── infrastructure/             # Tài liệu hạ tầng (chưa có cấu hình triển khai)
├── AGENT_CONTEXT.md            # Ngữ cảnh cấu trúc và triển khai
├── CONTRIBUTING.md             # Quy trình branch, commit và pull request
└── README.md
```

Tài liệu tham khảo:

- [Hướng dẫn ứng dụng Flutter](app/frontend/flutter_app/README.md)
- [Hướng dẫn backend](app/backend/README.md)
- [OpenAPI contract](app/backend/api/openapi.json) và [ghi chú API contract](docs/cam/api-contract.md)
- [Lưu trữ offline và đồng bộ](docs/cam/cam-08-10-offline.md)
- [Phạm vi và giới hạn OCR](docs/cam/cam-13-ocr.md)
- [Triển khai và giới hạn AI role-play](docs/ai-roleplay.md)
- [Kiến trúc và giới hạn nhận diện giọng nói](docs/speech-to-text.md)
- [Danh mục tài liệu](docs/README.md)
- [Hướng dẫn đóng góp](CONTRIBUTING.md)

## Bắt đầu phát triển

### Yêu cầu

- Flutter SDK có Dart thỏa điều kiện trong `app/frontend/flutter_app/pubspec.yaml`.
- Node.js `>=22 <25` và npm nếu phát triển backend.
- Android SDK cùng emulator/thiết bị Android để chạy ứng dụng Android.
- Docker Desktop để chạy PostgreSQL và backend bằng Compose.
- Chrome để phát triển Flutter Web.

### Chạy ứng dụng Flutter

Cài dependency và chạy kiểm tra:

```powershell
cd app/frontend/flutter_app
flutter pub get
flutter analyze
flutter test
```

Chạy trên Android emulator. Nếu dùng backend cục bộ, cấu hình API origin;
`10.0.2.2` là địa chỉ từ Android emulator tới máy phát triển:

```powershell
flutter devices
flutter run -d <android-device-id> --dart-define=LEXI_API_BASE_URL=http://10.0.2.2:3000
```

API origin mặc định của ứng dụng là `http://10.0.2.2:3000`. Cấu hình
`LEXI_API_BASE_URL` cho thiết bị/môi trường khác; dùng HTTPS cho dịch vụ đã
triển khai. Không truyền API key hoặc credential nhà cung cấp qua
`--dart-define` của Flutter.

### Chạy backend cục bộ

Từ `app/backend`, cài dependency và chạy bộ kiểm thử backend:

```powershell
cd app/backend
npm ci
npm test
```

Để chạy database và API bằng Docker Compose:

```powershell
docker compose up --build -d
docker compose ps
curl.exe http://localhost:3000/health
```

Database Compose cục bộ dùng authentication stub cho phát triển, không cung
cấp Supabase Auth. Để dùng xác thực, đồng bộ đám mây hoặc dịch vụ bên ngoài,
xem [hướng dẫn backend](app/backend/README.md) và
[hướng dẫn vận hành](docs/cam/cam-12-operations.md). Lưu credential trong
file môi trường backend riêng, đã được ignore. Không commit `.env`, API key,
access token hoặc connection string production.

### Chạy Flutter Web

Build Web cần tạo SQLite worker/WASM assets trước. Xem
[hướng dẫn Flutter Web](app/frontend/flutter_app/README.md); script hỗ trợ
deployment nằm tại [`app/scripts/build-flutter-web.sh`](app/scripts/build-flutter-web.sh).
Khi phát triển cục bộ, cấu hình CORS backend đúng với origin trình duyệt đang
dùng. OCR bằng camera và nhận diện giọng nói trực tiếp chưa khả dụng trên Web.

## Kiểm thử

Flutter (từ `app/frontend/flutter_app`):

```powershell
flutter analyze
flutter test
```

Backend (từ `app/backend`):

```powershell
npm test
npm run api:validate
npm run test:coverage
```

Một số kiểm thử tích hợp, benchmark và xác minh dịch vụ ngoài cần Docker hoặc
môi trường phát triển được cấu hình riêng. Đọc hướng dẫn backend và tài liệu
tương ứng trong `docs/cam/` trước khi chạy. Badge phía trên liên kết tới các
workflow GitHub Actions hiện có; trạng thái workflow không đồng nghĩa mọi
tích hợp nhà cung cấp tùy chọn đều đã được kiểm thử.

## Triển khai

Repository có cấu hình Vercel cho Flutter Web preview. Triển khai cần URL
backend HTTPS công khai và cấu hình CORS tương ứng; hiện chưa có URL ứng dụng
production được ghi nhận tại đây. Xem
[hướng dẫn triển khai Flutter Web](app/frontend/flutter_app/README.md).

## Đóng góp

Tạo branch riêng cho tính năng hoặc bản sửa, giữ phạm vi thay đổi tập trung,
chạy các kiểm tra liên quan và mở pull request vào `develop`. Xem
[CONTRIBUTING.md](CONTRIBUTING.md) để biết quy trình chi tiết.
