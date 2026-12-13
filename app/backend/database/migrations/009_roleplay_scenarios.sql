-- Persist AI-generated role-play context alongside each session.
ALTER TABLE app.roleplay_sessions
  ADD COLUMN scenario_details jsonb
  CHECK (scenario_details IS NULL OR jsonb_typeof(scenario_details) = 'object');

GRANT INSERT (scenario_details) ON app.roleplay_sessions TO vocabulary_api;
