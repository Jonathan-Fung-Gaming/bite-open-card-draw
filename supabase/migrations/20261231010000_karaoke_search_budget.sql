-- The number of expected singers is independent of queue state and the playback version.
alter table public.karaoke_rooms
  add column expected_singers smallint not null default 8
  constraint karaoke_expected_singers_check check (expected_singers between 1 and 100);

create function public.karaoke_youtube_search_budget(
  p_room_code text,
  p_search_limit integer,
  p_total_limit integer,
  p_guest_token_hash text default null,
  p_host_token_hash text default null,
  p_reserve boolean default false,
  p_expected_singers integer default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_room_id uuid;
  v_expected integer;
  v_guest_key text;
  v_used integer := 0;
  v_personal_limit integer;
  v_now timestamptz := statement_timestamp();
  v_day date := (v_now at time zone 'America/Los_Angeles')::date;
  v_start timestamptz := v_day::timestamp at time zone 'America/Los_Angeles';
  v_end timestamptz := (v_day + 1)::timestamp at time zone 'America/Los_Angeles';
  v_search_used integer;
  v_total_used integer;
  v_reservation jsonb;
  v_denied text;
begin
  if p_search_limit is null or p_search_limit not between 1 and 100
    or p_total_limit is null or p_total_limit not between 1 and 100000
    or p_expected_singers not between 1 and 100 or p_reserve is null
    or (p_guest_token_hash is null) = (p_host_token_hash is null)
    or (p_host_token_hash is not null and p_reserve)
    or (p_guest_token_hash is not null and p_expected_singers is not null) then
    raise exception using errcode = '22023', message = 'search_budget_arguments_invalid';
  end if;

  select id into v_room_id from public.karaoke_rooms where room_code = p_room_code;
  if not found then
    raise exception using errcode = 'P0002', message = 'room_not_found';
  end if;
  if p_reserve or p_expected_singers is not null then
    perform public.karaoke_lock_room(v_room_id);
  end if;
  if p_host_token_hash is not null then
    perform public.karaoke_require_host(v_room_id, p_host_token_hash);
  else
    v_guest_key := 'youtube:singer:' ||
      public.karaoke_require_participant(v_room_id, p_guest_token_hash)::text;
  end if;
  perform public.karaoke_require_open_room(v_room_id);

  if p_expected_singers is not null then
    update public.karaoke_rooms set expected_singers = p_expected_singers
    where id = v_room_id;
  end if;
  select expected_singers into v_expected from public.karaoke_rooms where id = v_room_id;
  -- Round up to keep the last few calls usable. The project counter is the hard stop.
  v_personal_limit := (p_search_limit + v_expected - 1) / v_expected;

  select coalesce(max(request_count) filter (where bucket_key = v_guest_key), 0),
         coalesce(max(request_count) filter (where bucket_key = 'youtube:quota:search'), 0),
         coalesce(max(request_count) filter (where bucket_key = 'youtube:quota:total'), 0)
    into v_used, v_search_used, v_total_used
    from public.karaoke_rate_limit_buckets
   where window_start = v_start
     and bucket_key in (v_guest_key, 'youtube:quota:search', 'youtube:quota:total');

  if p_reserve then
    if v_used >= v_personal_limit then
      v_denied := 'singer';
    else
      -- This helper serializes across rooms and shares its general counter with validation.
      v_reservation := public.karaoke_reserve_youtube_quota(
        p_search_limit, p_total_limit, 1, 1, v_now
      );
      v_search_used := (v_reservation->>'searchCount')::integer;
      v_total_used := (v_reservation->>'totalCount')::integer;
      if (v_reservation->>'allowed')::boolean then
        v_used := v_used + 1;
        insert into public.karaoke_rate_limit_buckets
          (bucket_key, window_start, request_count, expires_at)
        values (v_guest_key, v_start, v_used, v_end)
        on conflict (bucket_key, window_start) do update
          set request_count = excluded.request_count;
      else
        v_denied := v_reservation->>'reason';
      end if;
    end if;
  end if;

  return pg_catalog.jsonb_build_object(
    'denied', v_denied,
    'budget', pg_catalog.jsonb_build_object(
      'expectedSingers', v_expected,
      'limit', p_search_limit,
      'remaining', greatest(0, p_search_limit - v_search_used),
      'personalLimit', v_personal_limit,
      'personalRemaining', case when v_guest_key is not null
        then greatest(0, v_personal_limit - v_used) end,
      'validationAvailable', v_total_used < p_total_limit,
      'resetsAt', v_end
    )
  );
end;
$$;

revoke all on function public.karaoke_youtube_search_budget(text, integer, integer, text, text, boolean, integer)
  from public, anon, authenticated;
grant execute on function public.karaoke_youtube_search_budget(text, integer, integer, text, text, boolean, integer)
  to service_role;
