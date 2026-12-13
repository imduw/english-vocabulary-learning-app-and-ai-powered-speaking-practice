# NGU-05: AI role-play conversation (backend)

Status: **implemented; live end-to-end acceptance passed on Supabase development, with chat and report generation tuned for latency**. The machine-readable source is `app/backend/api/openapi.json`. Built on the NGU-02 Gemini integration; all Gemini calls stay in the backend.

## Endpoints

All require a Supabase bearer token and use the `status/data/error/metadata` envelope. Base path `/api/v1/ai/roleplay`.

| Method and path | Purpose |
| --- | --- |
| `POST /scenarios` | `{description, level?}`; asks AI for a role-play plan to preview, without creating a session |
| `POST /sessions` | `{description, scenario, level?, card_ids?, deck_id?}` after preview confirmation; legacy `{persona, ...}` remains accepted |
| `GET /sessions?limit&offset` | Own sessions, without transcripts |
| `GET /sessions/{id}` | History, vocabulary usage and final report |
| `DELETE /sessions/{id}` | Permanently deletes the owner's session, transcript, scenario and report |
| `POST /sessions/{id}/messages` | `{message, client_message_id?}`; `reply` is the new turn |
| `POST /sessions/{id}/end` | Ends the session and returns the report |
| `GET /personas` | Legacy fixed-persona compatibility; no longer used by the Flutter role-play flow |

Errors: `404 NOT_FOUND` (missing or another account's session, card or deck), `409 SESSION_COMPLETED` / `SESSION_LIMIT_REACHED` / `SESSION_CONFLICT`, `410 SESSION_EXPIRED`, `422`, `429`, `503`.

The NGU-02 route `POST /api/v1/ai/roleplay/turns` still works unchanged and is marked deprecated. It trusts client-sent history and stores nothing. **Proposal:** remove it before the AI contract is finalised, once nobody depends on it.

## Behaviour

- **Sessions** are stored in PostgreSQL; the client never sends history.
- **Expiry:** a session stops accepting messages after `AI_ROLEPLAY_IDLE_MINUTES` (default 30) without a new message. It is checked on access with the database clock, so there is no background job. An expired session can still be ended and assessed.
- **Length:** up to 30 learner messages of 1000 characters. Each turn sends Gemini the newest 24 messages (at most 16000 characters). The final assessment reads the whole conversation, with partner lines shortened.
- **Concurrency:** writes compare a version number, so of two writers only one succeeds. Gemini is never called inside a database transaction. The NGU-02 quota also allows one AI request per account at a time, per process.
- **Retries:** resending a `client_message_id` returns the stored reply.
- **Generated scenarios:** the AI returns a title, setting, AI/learner roles, communicative goal, likely topics and opening approach using the selected CEFR level. The learner can edit the request or regenerate before starting. The approved plan is stored in the session and supplied as context for every turn and final assessment.
- **Role consistency:** generated scenario content is treated as untrusted descriptive data, not prompt instructions. The server-owned system prompt requires the AI to stay in the approved role and setting, speak naturally in English, and avoid giving the learner scripted answers.
- **Legacy personas** live in `app/backend/src/ai/roleplay/personas.ts` for existing clients and sessions. Existing stored sessions remain readable and continue using their original persona prompts.
- **Vocabulary:** target words are a snapshot of the learner's cards. Usage is computed by the backend from the learner's own messages, covering regular inflections and common irregular forms, not derived words (`decide` does not count `decision`).
- **Feedback:** an optional correction per turn (grammar, vocabulary, coherence) and a final report. Quotes that do not occur in the learner's messages are removed. The report is intentionally compact (up to two grammar corrections, one natural alternative and two next steps) to reduce generation time. Ratings are `needs_practice`, `developing`, `good`, `strong`; no numeric rubric has been agreed.
- **Pronunciation is not assessed:** sessions are text only, and the report says so.

## Flutter client

The Flutter app uses these endpoints through `AiApiClient`; it never contains a Gemini key. Explanation and example generation are available from vocabulary detail and flashcard create/edit screens. Role-play requires a signed-in Supabase account and supports free-form Vietnamese or English scenario descriptions, CEFR level selection, AI preview/regeneration, starting and resuming sessions, sending/retrying turns with a stable `client_message_id`, and viewing the final report. Guest users see a sign-in prompt instead of sample conversations.

Set `LEXI_API_BASE_URL` to the backend origin when running the app (for example, `http://10.0.2.2:3001` for an Android emulator when the backend listens on port 3001). The client sends the current account's Supabase access token as a bearer token. Local HTTP is enabled only for recognized local hosts; deployed environments require HTTPS.

The Supabase development backend also needs `GEMINI_API_KEY` set in the local, untracked `app/backend/.env.supabase.local` before recreating the backend container. Never put the key in Flutter configuration or commit it. Without the key, AI routes that call Gemini return `AI_UNAVAILABLE` (503); check the backend logs after configuring it.

## Known limitations

- Role-play is text-only; Speaking is a separate feature and its transcript matching score is not pronunciation assessment.
- Live development acceptance passed preview, session creation, two-turn and ten-turn conversations, history, final report, cross-owner read/delete isolation (both 404), owner deletion and post-delete 404. The 10-turn run stored all 10 learner messages and 11 assistant messages (including the opening); test sessions were deleted and test accounts logged out. Replies were non-empty, but this was not a human quality review.
- Sessions remain stored until the owner deletes them; deletion is permanent and removes the transcript, scenario and report.

## Data model

Migration `008_roleplay_sessions.sql` adds `app.roleplay_sessions`; migration `009_roleplay_scenarios.sql` adds nullable `scenario_details` (jsonb) for generated plans; migration `010_roleplay_session_deletion.sql` grants owner-scoped delete access. Migration 010 was applied to Supabase development on 13/12/2026, and the backend was recreated from the updated image. The DELETE endpoint was verified there, including cross-owner denial. Existing sessions keep a null scenario and continue to use their legacy persona. Forced row-level security ensures the API can only delete the authenticated owner's rows.

Conversations are personal data. The agreed policy is to keep sessions until the owner deletes them; the API exposes an owner-scoped permanent delete operation.

## Run and test

From `app/backend`:

```
npm ci
npm run test:coverage          # fake Gemini, embedded PostgreSQL; no key needed
docker compose up -d --wait db
npm run db:migrate             # apply 010 (and earlier migrations) before starting the backend
```

Set `GEMINI_API_KEY` only in an untracked `.env`. `npm run ai:check` confirms model access.

## Not verified

Latency is still not established as an SLA. Before tuning, a 10-turn chat sample had median 3.4 s and p95 4.6 s, and a separate report took 5.8 s. After reducing thinking and bounding generation output, the latest 10-turn sample had chat median 2.65 s but p95/max 5.25 s; its compact report took 2.79 s. Thus report latency met the 3-second target in this sample, but chat p95 did not. Backend logs now record generation-to-validated-response duration using feature/model/attempt/timing only (no prompts or replies). More samples and human review of persona consistency, vocabulary encouragement and correction accuracy are still needed.
