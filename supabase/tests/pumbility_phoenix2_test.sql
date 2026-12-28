-- The runner has applied the new migration to a seed-only installation.
do $$
begin
  if (select value from pumbility.schema_metadata where key = 'migration_version')
       is distinct from '20261228010000'
     or (select count(*) from pumbility.mixes) <> 1
     or not exists (select 1 from pumbility.mixes where id = '50000000-0000-4000-8000-000000000102'
                     and mix_key = 'phoenix2' and upstream_value = 'Phoenix2' and not archived) then
    raise exception 'Incorrect schema version or active seed';
  end if;
  if not has_table_privilege('phoenix2_test_reader', 'pumbility.mixes', 'select')
     or has_table_privilege('phoenix2_test_reader', 'pumbility.mixes', 'insert,update,delete') then
    raise exception 'Reader permissions changed';
  end if;
  begin
    insert into pumbility.mixes (mix_key, upstream_value, archived) values ('phoenix1','Phoenix',true);
    raise exception 'Retired mix was accepted';
  exception when check_violation then null;
  end;
  begin
    update pumbility.mixes set upstream_value = 'Phoenix';
    raise exception 'Retired upstream name was accepted';
  exception when check_violation then null;
  end;
end $$;

-- Exercise the populated path with synthetic manifests, then prove the transaction is reversible.
begin;
set local search_path = pumbility, pg_catalog;
alter table mixes drop constraint phoenix2_only;
update schema_metadata set value = '20260813010000' where key = 'migration_version';
insert into mixes values ('50000000-0000-4000-8000-000000000101','phoenix1','Phoenix',true);
insert into charts (mix_id) select id from mixes;
insert into score_revisions select id from mixes;
insert into jobs (mix_key, status) select mix_key, 'completed' from mixes;
insert into job_heads select id from jobs;
insert into analysis_runs (mix_id, status) select id, 'published' from mixes;
insert into analysis_run_inputs select id from analysis_runs;
insert into artifacts (object_key, payload_json, sha256)
select k, v::jsonb, encode(sha256(convert_to(k, 'UTF8')), 'hex') from (values
  ('analysis/phoenix2/latest.json', '{}'),
  ('analysis/tiers/phoenix2/latest.json', '{"schemaVersion":162,"tierContract":"phoenix2-tiers-v1","mix":{"key":"phoenix2"}}'),
  ('analysis/recommendations/phoenix2/latest.json', '{"generationKey":"new","schemaVersion":31,"modelArtifactSchemaVersion":10}'),
  ('analysis/private/official/scoring/phoenix2/manifest.json', '{}'),
  ('analysis/recommendations/indexes/new.json', '{}'),
  ('analysis/recommendations/models/new.json', '{"artifactSchemaVersion":10}'),
  ('analysis/recommendations/models/new.npz', '{}'),
  ('analysis/recommendations/models/old.json', '{"artifactSchemaVersion":9}')
) as fixtures(k, v);
insert into model_generations (generation_key, status, analysis_run_id, artifact_id)
select g, 'published', r.id, a.id from (values ('old','phoenix1'),('new','phoenix2')) as models(g,k)
join mixes m on m.mix_key = k join analysis_runs r on r.mix_id = m.id
join artifacts a on a.object_key = 'analysis/recommendations/models/' || g || '.json';
insert into publications select id, analysis_run_id from model_generations;
insert into recommendation_refreshes select id from model_generations;
insert into player_recommendation_heads select id from model_generations;

create temporary table p2_retire on commit drop as
  select object_key, sha256, storage_object_path from artifacts where object_key like '%/old.json';
create temporary table p2_keep on commit drop as
  select object_key, sha256 from artifacts where object_key not like '%/old.json';
set local pumbility.smoke_verified = 'new';
set local pumbility.rollback_verified = 'new';
select set_config('pumbility.retire_sha256',
  encode(sha256(convert_to(object_key || ':' || sha256, 'UTF8')), 'hex'), true) from p2_retire;

savepoint before_retirement;
\ir ../migrations/20261228010000_phoenix2_only.sql

do $$
begin
  if (select count(*) from artifacts) <> 7
     or exists (select 1 from p2_keep left join artifacts using (object_key, sha256) where id is null)
     or (select count(*) from mixes) <> 1
     or (select count(*) from charts) <> 1
     or (select count(*) from score_revisions) <> 1
     or (select count(*) from jobs) <> 1
     or not exists (select 1 from jobs j join job_heads h on h.job_id = j.id where j.mix_key = 'phoenix2')
     or (select count(*) from model_generations) <> 1
     or not exists (select 1 from model_generations m
         join publications p on p.model_generation_id = m.id
         join recommendation_refreshes r on r.model_generation_id = m.id
         join player_recommendation_heads h on h.model_generation_id = m.id
         where m.generation_key = 'new') then
    raise exception 'Unexpected retirement or missing active Phoenix 2 data';
  end if;
end $$;
rollback to before_retirement;
do $$
begin
  if (select count(*) from artifacts) <> 8 or (select count(*) from mixes) <> 2
     or (select count(*) from model_generations) <> 2
     or (select value from schema_metadata where key = 'migration_version') is distinct from '20260813010000' then
    raise exception 'Rollback did not restore the populated fixture';
  end if;
end $$;
rollback;
