# NGU-05: AI role-play conversation (backend)

Status: **provisional contract**. The machine-readable source is `app/backend/api/openapi.json`. Built on the NGU-02 Gemini integration; all Gemini calls stay in the backend.

## Endpoints

All require a Supabase bearer token and use the `status/data/error/metadata` envelope. Base path `/api/v1/ai/roleplay`.

| Method and path | Purpose |
| --- | --- |
| `GET /personas` | barista, airport_staff, job_interviewer, friend |
| `POST /sessions` | `{persona, level?, card_ids?, deck_id?}`; returns the session with the opening line |
| `GET /sessions?limit&offset` | Own sessions, without transcripts |
| `GET /sessions/{id}` | History, vocabulary usage and final report |
| `POST /sessions/{id}/messages` | `{message, client_message_id?}`; `reply` is the new turn |
| `POST /sessions/{id}/end` | Ends the session and returns the report |

Errors: `404 NOT_FOUND` (missing or another account's session, card or deck), `409 SESSION_COMPLETED` / `SESSION_LIMIT_REACHED` / `SESSION_CONFLICT`, `410 SESSION_EXPIRED`, `422`, `429`, `503`.

The NGU-02 route `POST /api/v1/ai/roleplay/turns` still works unchanged and is marked deprecated. It trusts client-sent history and stores nothing. **Proposal:** remove it before the AI contract is finalised, once nobody depends on it.

## Behaviour

- **Sessions** are stored in PostgreSQL; the client never sends history.
- **Expiry:** a session stops accepting messages after `AI_ROLEPLAY_IDLE_MINUTES` (default 30) without a new message. It is checked on access with the database clock, so there is no background job. An expired session can still be ended and assessed.
- **Length:** up to 30 learner messages of 1000 characters. Each turn sends Gemini the newest 24 messages (at most 16000 characters). The final assessment reads the whole conversation, with partner lines shortened.
- **Concurrency:** writes compare a version number, so of two writers only one succeeds. Gemini is never called inside a database transaction. The NGU-02 quota also allows one AI request per account at a time, per process.
- **Retries:** resending a `client_message_id` returns the stored reply.
- **Personas** live in `app/backend/src/ai/roleplay/personas.ts`. Only server-owned text enters the system instruction; learner text and flashcard words are sent as data.
- **Vocabulary:** target words are a snapshot of the learner's cards. Usage is computed by the backend from the learner's own messages, covering regular inflections and common irregular forms, not derived words (`decide` does not count `decision`).
- **Feedback:** an optional correction per turn (grammar, vocabulary, coherence) and a final report. Quotes that do not occur in the learner's messages are removed. Ratings are `needs_practice`, `developing`, `good`, `strong`; no numeric rubric has been agreed.
- **Pronunciation is not assessed:** sessions are text only, and the report says so.

## Data model

Migration `008_roleplay_sessions.sql` adds `app.roleplay_sessions`: owner, persona, level, `target_words` (jsonb), `messages` (jsonb), `report` (jsonb), status, version, timestamps and `expires_at`. Row-level security restricts rows to their owner. The API role cannot delete rows.

Conversations are personal data and are currently kept indefinitely. A retention period and a way to delete them still need a team decision.

## Run and test

From `app/backend`:

```
npm ci
npm run test:coverage          # fake Gemini, embedded PostgreSQL; no key needed
docker compose up -d --wait db
npm run db:migrate             # apply 008 before starting the backend
```

Set `GEMINI_API_KEY` only in an untracked `.env`. `npm run ai:check` confirms model access.

## Not verified

Live Gemini behaviour (reply quality, persona consistency, vocabulary encouragement, correction accuracy) and the 3-second latency target in `ai-specification.md` have not been measured.
