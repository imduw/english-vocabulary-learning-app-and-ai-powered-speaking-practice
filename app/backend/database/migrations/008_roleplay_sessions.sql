-- NGU-05: server-owned role-play conversations, private to their owner.
CREATE TABLE app.roleplay_sessions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES app.profiles(user_id) ON DELETE RESTRICT,
  persona text NOT NULL CHECK (length(persona) BETWEEN 1 AND 50),
  level text CHECK (level IN ('A1','A2','B1','B2','C1','C2')),
  target_words jsonb NOT NULL CHECK (jsonb_typeof(target_words) = 'array'),
  messages jsonb NOT NULL CHECK (jsonb_typeof(messages) = 'array' AND pg_column_size(messages) <= 1048576),
  report jsonb,
  status text NOT NULL DEFAULT 'active' CHECK (status IN ('active','completed')),
  version integer NOT NULL DEFAULT 1 CHECK (version > 0),
  created_at timestamptz NOT NULL DEFAULT clock_timestamp(),
  updated_at timestamptz NOT NULL DEFAULT clock_timestamp(),
  -- Idle deadline. Expiry is checked on access, so no background job is needed.
  expires_at timestamptz NOT NULL,
  CHECK (status = 'completed' OR report IS NULL)
);
CREATE INDEX roleplay_sessions_owner ON app.roleplay_sessions(user_id, created_at DESC, id);
ALTER TABLE app.roleplay_sessions ENABLE ROW LEVEL SECURITY;
ALTER TABLE app.roleplay_sessions FORCE ROW LEVEL SECURITY;
REVOKE ALL ON app.roleplay_sessions FROM PUBLIC;
GRANT SELECT ON app.roleplay_sessions TO vocabulary_api;
GRANT INSERT (user_id,persona,level,target_words,messages,expires_at) ON app.roleplay_sessions TO vocabulary_api;
GRANT UPDATE (messages,report,status,version,updated_at,expires_at) ON app.roleplay_sessions TO vocabulary_api;
CREATE POLICY roleplay_read_owner ON app.roleplay_sessions FOR SELECT TO vocabulary_api
  USING (user_id=(SELECT app.current_user_id()));
CREATE POLICY roleplay_insert_owner ON app.roleplay_sessions FOR INSERT TO vocabulary_api
  WITH CHECK (user_id=(SELECT app.current_user_id()));
CREATE POLICY roleplay_update_owner ON app.roleplay_sessions FOR UPDATE TO vocabulary_api
  USING (user_id=(SELECT app.current_user_id())) WITH CHECK (user_id=(SELECT app.current_user_id()));
