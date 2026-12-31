-- Run in an isolated database. Never change a live project's quota counters.
begin;
do $$
declare
  v_sig text := 'public.karaoke_youtube_search_budget(text,integer,integer,text,text,boolean,integer)';
  v_room uuid;
  v_host text := repeat('a',64);
  v_guest text := repeat('b',64);
  v_second text := repeat('c',64);
  v_result jsonb;
begin
  assert not has_function_privilege('anon',v_sig,'execute');
  assert not has_function_privilege('authenticated',v_sig,'execute');
  assert has_function_privilege('service_role',v_sig,'execute');

  insert into public.karaoke_rooms(room_code, realtime_topic, host_token_hash, recovery_code_hash, expires_at)
    values ('ZZZZZZZ', gen_random_uuid(), v_host, repeat('d',64), statement_timestamp() + interval '4 hours')
    returning id into v_room;
  insert into public.karaoke_participants(room_id, session_token_hash, display_name, normalized_display_name, rotation_order)
    values (v_room, v_guest, 'One', 'one', 1), (v_room, v_second, 'Two', 'two', 2);

  v_result := public.karaoke_youtube_search_budget('ZZZZZZZ',100,9500,v_guest);
  assert (v_result#>>'{budget,personalRemaining}')::int = 13;
  assert (v_result#>>'{budget,remaining}')::int = 100;
  assert (v_result#>>'{budget,resetsAt}')::timestamptz =
    (((statement_timestamp() at time zone 'America/Los_Angeles')::date + 1)::timestamp at time zone 'America/Los_Angeles');

  begin
    perform public.karaoke_youtube_search_budget('ZZZZZZZ',100,9500,v_guest,null,false,1);
    raise exception 'guest changed expected singers';
  exception when invalid_parameter_value then null;
  end;
  begin
    perform public.karaoke_youtube_search_budget('ZZZZZZZ',100,9500,null,v_host,false,0);
    raise exception 'invalid singer count accepted';
  exception when invalid_parameter_value then null;
  end;
  begin
    perform public.karaoke_youtube_search_budget('ZZZZZZZ',100,9500,repeat('e',64),null,true);
    raise exception 'invalid guest accepted';
  exception when insufficient_privilege then null;
  end;

  for i in 1..13 loop
    v_result := public.karaoke_youtube_search_budget('ZZZZZZZ',100,9500,v_guest,null,true);
    assert v_result->>'denied' is null;
  end loop;
  v_result := public.karaoke_youtube_search_budget('ZZZZZZZ',100,9500,v_guest,null,true);
  assert v_result->>'denied' = 'singer';
  assert (v_result#>>'{budget,remaining}')::int = 87;

  v_result := public.karaoke_youtube_search_budget('ZZZZZZZ',100,9500,null,v_host,false,1);
  assert v_result#>>'{budget,personalRemaining}' is null;
  v_result := public.karaoke_youtube_search_budget('ZZZZZZZ',100,9500,v_guest);
  assert (v_result#>>'{budget,personalRemaining}')::int = 87;
  for i in 1..87 loop
    v_result := public.karaoke_youtube_search_budget('ZZZZZZZ',100,9500,v_second,null,true);
    assert v_result->>'denied' is null;
  end loop;
  v_result := public.karaoke_youtube_search_budget('ZZZZZZZ',100,9500,v_guest,null,true);
  assert v_result->>'denied' = 'search';
  assert (v_result#>>'{budget,remaining}')::int = 0;
  assert (v_result#>>'{budget,personalRemaining}')::int = 87;
  assert (select sum(request_count) from public.karaoke_rate_limit_buckets
           where bucket_key = 'youtube:quota:total') = 100;
end;
$$;
rollback;
