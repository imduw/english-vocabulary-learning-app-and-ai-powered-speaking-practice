-- Let the API permanently delete only the current owner's role-play sessions.
GRANT DELETE ON app.roleplay_sessions TO vocabulary_api;
CREATE POLICY roleplay_delete_owner ON app.roleplay_sessions FOR DELETE TO vocabulary_api
  USING (user_id=(SELECT app.current_user_id()));
