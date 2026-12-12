# flutter_app

Flutter UI mẫu của nhóm, kèm tầng dữ liệu offline CAM-08/09/10 tại lib/src/data.

Xem [hướng dẫn bàn giao](../../../docs/cam/cam-08-10-offline.md) để nối Repository/Sync vào Auth và UI. main.dart vẫn là giao diện mẫu, chưa tự sử dụng module offline. Web cần tạo SQLite worker/WASM trước khi chạy/build; hướng dẫn có lệnh và các giới hạn nền tảng.

## Run against Supabase development

The Flutter default API origin (`http://10.0.2.2:3000`) targets the local
PostgreSQL backend, not the Supabase-connected backend. Supabase development
runs at port `3001`; configure the app API origin explicitly.

For Flutter Web on `http://localhost:8080`, add this exact origin to
`app/backend/.env.supabase.local`:

```env
CORS_ORIGINS=http://localhost:8080
```

Then recreate the Supabase backend and run Flutter Web:

```powershell
cd app/backend
docker compose --env-file .env.supabase.local -f compose.supabase.yaml -p vocabulary-supabase up --build -d --force-recreate backend
cd ../frontend/flutter_app
flutter run -d chrome --web-port=8080 --dart-define=LEXI_API_BASE_URL=http://localhost:3001
```

On the Android emulator, use
`--dart-define=LEXI_API_BASE_URL=http://10.0.2.2:3001` instead; CORS does not
apply to native mobile requests. Sign in with an Auth account to sync. Guest
vocabulary remains local-only. The Settings screen shows pending changes and
sync errors; only a successful ACK removes changes from the pending queue.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.
