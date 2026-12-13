# flutter_app

Lexi is the Flutter client for English vocabulary learning, OCR, spaced
repetition, speaking practice, and AI role-play. The app uses Riverpod for
state management, GoRouter for navigation, and a feature-oriented structure
under `lib/src`. Local vocabulary and progress use SQLite; authentication
tokens use secure storage.

The application supports **Dark**, **Light**, and **System** appearance modes.
Change the mode from **Settings → Giao diện**. The choice is stored locally
with SharedPreferences and is independent of the signed-in account. New
installations default to Dark Mode; an existing saved choice takes precedence.
Theme definitions live in `lib/src/core/theme`, and feature screens should use
the Material theme and semantic `AppPalette` tokens instead of fixed colors.

The offline data layer and its platform requirements are documented in the
[CAM-08/09/10 handoff](../../../docs/cam/cam-08-10-offline.md). Flutter Web
needs the SQLite worker/WASM assets built before running or building; see the
instructions below and the handoff for platform limitations.

Run the app and its checks from this directory:

```powershell
flutter pub get
flutter run
flutter analyze
flutter test
```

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

## Run Flutter Web on a phone over the current Wi-Fi/hotspot

From the repository root, run:

```powershell
.\app\scripts\run-lexi-phone-web.ps1
```

The script detects the active private IPv4 address, builds the browser's
SQLite worker/WASM assets, configures the backend API and exact CORS origin,
and runs Flutter Web with `--web-hostname 0.0.0.0`. It prints the current phone
URL and API address. Approve the administrator prompt so Windows Firewall can
allow only those ports from the current local subnet. If the laptop moves to
another Wi-Fi network or hotspot, stop the script and run it again; it detects
the new address and updates the scoped firewall rules. This is local HTTP for
development on a trusted network, not public hosting. Since HTTP LAN origins
are not secure browser contexts, this command opts into temporary
`sessionStorage` for auth tokens; the session is cleared when that browser tab
is closed. Login credentials and API traffic are still unencrypted over HTTP.
Do not use this mode on public Wi-Fi or for production; deployed sites must use
HTTPS and the default secure token storage.

If the laptop has multiple active network interfaces, pass the current Wi-Fi
address explicitly, for example
`.\app\scripts\run-lexi-phone-web.ps1 -Address 192.168.1.25`. The script
validates that the address belongs to the laptop and has an active network
route before using it.

## Deploy Flutter Web to a Vercel Preview

The repository root is the parent of `app`. In Vercel, connect the GitHub
repository and set **Root Directory** to `app`; keep **Framework Preset** as
**Other**. The checked-in `vercel.json` installs no Node dependencies, runs
`scripts/build-flutter-web.sh`, publishes
`frontend/flutter_app/build/web`, and rewrites deep links to the Flutter app.
The build script installs the pinned Flutter 3.47.4 SDK and verifies the
SQLite Web worker/WASM assets in the output.

Add `LEXI_API_BASE_URL` as a Vercel **Preview** Environment Variable, set to
the public HTTPS origin of the deployed backend (for example,
`https://api.example.com`). This is public configuration compiled into the
web app, not a secret. The backend must allow the Preview deployment origin
through its exact `CORS_ORIGINS` list. Keep Gemini, Deepgram, database, and
other backend credentials only in the backend deployment's private
environment; do not add them to the Flutter/Vercel project. Do not set
`LEXI_INSECURE_LAN_WEB` for a hosted deployment.

Use Preview deployments for testing; do not promote to Production until
explicitly approved. On iPhone Safari, open the Vercel Preview URL, sign in,
test a direct deep link and refresh, verify microphone/camera permission
prompts as applicable, and check offline vocabulary/storage behavior. Safari
requires HTTPS for microphone access, and cross-origin API calls require the
backend CORS origin to match the Preview URL.

The Flutter Web release build succeeds, but the current OCR capture service
uses `google_mlkit_text_recognition`, which declares Android and iOS support
only. OCR is therefore not supported in the browser build (including iPhone
Safari) without a separate web-compatible OCR implementation.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.
