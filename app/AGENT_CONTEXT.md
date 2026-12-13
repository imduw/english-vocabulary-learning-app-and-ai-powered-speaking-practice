# AGENT CONTEXT — LEXI

## 1. Project Overview
- **Project Name:** Lexi — English Vocabulary Learning App & AI-Powered Speaking Practice
- **Repository Structure:**
  - `backend/`: Node.js / TypeScript REST API & Supabase database schema
  - `frontend/flutter_app/`: Flutter client application

## 2. Technology Stack & Frameworks
- **Frontend Stack:** Flutter (SDK `^3.13.2`), Dart
- **State Management:** Riverpod (`flutter_riverpod` `^3.5.0`)
- **Navigation:** GoRouter (`go_router` `^18.2.0`) with `StatefulShellRoute.indexedStack`
- **UI & Theme:** Material 3 with persistent Dark, Light, and System modes; semantic Emerald design tokens
- **Database & Local Storage:** `sqflite` (SQLite), `flutter_secure_storage`, `shared_preferences`
- **Hardware & AI Integrations:** `camera`, `google_mlkit_text_recognition`, `flutter_tts`, Deepgram STT (WebSocket), Backend AI REST API

## 3. UI Redesign & Module Status
- **Milestone 0 (Design Foundation):** COMPLETED (Light/Dark Material 3 themes, semantic `AppPalette` tokens, `AppTypography`, `AppSpacing`, shared UI components)
- **Milestone 1 (Entry & Auth):** COMPLETED (Splash `/splash`, Onboarding `/onboarding`, Login `/auth/login`, Register `/auth/register`, Forgot Password `/auth/forgot-password`)
- **Milestone 2 (Home & Learning Plan):** COMPLETED (Home Dashboard `/home`, Learning Plan `/learning-plan` with Emerald Green Light/Dark themes & Premium Visual Redesign)
- **Milestone 3 (Vocabulary Library & Card Management):** COMPLETED (Vocabulary Library `/vocabulary`, Flashcard Detail `/vocabulary/detail`, Flashcard Form `/vocabulary/form`, AI Explanation Card)
- **Milestone 4 (OCR Scanner & Result Flow):** COMPLETED (OCR Scan `/ocr/scan`, OCR Result `/ocr/result`, Word Detail Bottom Sheet)
- **Milestone 5 (Review & Spaced Repetition Session):** COMPLETED (Review Session `/review`, Review Result `/review/result`)
- **Milestone 6 (AI Speaking Practice Flow):** COMPLETED (Speaking Practice `/speaking`, Speaking Feedback `/speaking/feedback`)
- **Milestone 7 (AI Roleplay Conversation Flow):** COMPLETED (Roleplay `/ai-roleplay`, Preview `/ai-roleplay/preview`, Result `/ai-roleplay/result`)
- **Milestone 8 (Profile & Settings):** COMPLETED (Profile `/profile`, Edit Profile `/profile/edit`, Settings `/settings`; offline/sync status, manual sync action, persistent appearance selection)

## 4. Coding & Architecture Rules
- Strictly preserve Riverpod providers/controllers, business logic, API contracts, SQLite database schema, validation rules, and routing paths.
- UI must use the centralized Material 3 themes and semantic `AppPalette` tokens. Preserve the Emerald identity in both Dark and Light modes; avoid hardcoded surface/text colors where a theme token exists.
- Theme mode is managed through the existing Riverpod architecture and persisted locally with SharedPreferences. Dark Mode is the new-install default; an explicit saved preference takes precedence, and System follows device brightness.
- All changes must pass `flutter analyze` with 0 issues and 100% passing tests (`flutter test`).
