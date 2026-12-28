-- Disposable PostgreSQL only. Model the columns and restrictive references used by this migration.
create schema pumbility;
set search_path = pumbility, pg_catalog;
create table schema_metadata (key text primary key, value text, updated_at timestamptz);
insert into schema_metadata values ('migration_version', '20260813010000', now());
create table mixes (
  id uuid primary key default gen_random_uuid(),
  mix_key text not null unique,
  upstream_value text not null unique,
  archived boolean not null
);
insert into mixes values
  ('50000000-0000-4000-8000-000000000101', 'phoenix1', 'Phoenix', true),
  ('50000000-0000-4000-8000-000000000102', 'phoenix2', 'Phoenix2', false);

create role phoenix2_test_reader nologin;
grant usage on schema pumbility to phoenix2_test_reader;
grant select on mixes to phoenix2_test_reader;

create table jobs (
  id uuid primary key default gen_random_uuid(),
  mix_key text, status text, payload jsonb default '{}', progress jsonb default '{}'
);
create table job_heads (job_id uuid references jobs);
create table players (id uuid primary key default gen_random_uuid());
create table songs (id uuid primary key default gen_random_uuid(), mix_id uuid references mixes);
create table charts (id uuid primary key default gen_random_uuid(), mix_id uuid references mixes);
create table song_aliases (song_id uuid references songs);
create table chart_videos (chart_id uuid references charts);
create table chart_rerates (source_chart_id uuid references charts, target_chart_id uuid references charts);
create table sync_runs (mix_id uuid references mixes);
create table score_revisions (mix_id uuid references mixes);
create table score_overrides (mix_id uuid references mixes);
create table player_consents (mix_id uuid references mixes);
create table player_mix_state (mix_id uuid references mixes);
create table methodologies (methodology_key text primary key);

create table artifacts (
  id uuid primary key default gen_random_uuid(),
  object_key text unique not null, payload_json jsonb, sha256 text not null, storage_object_path text
);
create table analysis_runs (
  id uuid primary key default gen_random_uuid(),
  mix_id uuid references mixes, status text, summary jsonb default '{}'
);
create table analysis_run_inputs (analysis_run_id uuid references analysis_runs);
create table model_generations (
  id uuid primary key default gen_random_uuid(),
  generation_key text unique, status text,
  analysis_run_id uuid references analysis_runs, artifact_id uuid references artifacts
);
create table publications (
  model_generation_id uuid references model_generations, analysis_run_id uuid references analysis_runs
);
create table recommendation_refreshes (model_generation_id uuid references model_generations);
create table player_recommendation_heads (model_generation_id uuid references model_generations);
