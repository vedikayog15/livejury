begin;

alter table public.cases add column daily_release_date date unique;

create function public.jury_daily_case_context() returns jsonb
language sql stable security definer set search_path = '' as $$
 with today as (select (now() at time zone 'Asia/Kolkata')::date as day)
 select jsonb_build_object(
  'day', today.day,
  'published', exists(select 1 from public.cases where daily_release_date = today.day),
  'recent', coalesce((
   select jsonb_agg(jsonb_build_object('title', title, 'question', question) order by release_day desc nulls last, id)
   from (
    select id, daily_release_date as release_day, left(payload->>'title', 100) as title,
     left(payload->>'question', 220) as question
    from public.cases order by daily_release_date desc nulls last, id limit 12
   ) recent
  ), '[]'::jsonb)
 ) from today;
$$;

create function public.jury_publish_daily_case(p_day date, p_payload jsonb) returns boolean
language plpgsql security definer set search_path = '' as $$
declare
 v_id text := 'daily-' || to_char(p_day, 'YYYY-MM-DD');
 v_title text := regexp_replace(lower(p_payload->>'title'), '[^[:alnum:]]', '', 'g');
 v_inserted boolean;
begin
 if p_day is distinct from (now() at time zone 'Asia/Kolkata')::date then
  raise exception 'The release date must be today in Asia/Kolkata.';
 end if;

 perform pg_advisory_xact_lock(hashtextextended('livejury-daily-case', 0));
 if exists(select 1 from public.cases where daily_release_date = p_day) then
  return false;
 end if;
 if jsonb_typeof(p_payload) is distinct from 'object' or coalesce(v_title, '') = '' or
    coalesce(btrim(p_payload->>'question'), '') = '' or
    coalesce(p_payload->>'category', '') not in ('Civil', 'Criminal') or
    jsonb_typeof(p_payload->'evidence') is distinct from 'array' then
  raise exception 'The daily case payload is invalid.';
 end if;
 if jsonb_array_length(p_payload->'evidence') <> 4 or exists(
  select 1 from jsonb_array_elements(p_payload->'evidence') with ordinality as e(exhibit, position)
  where (exhibit->>'id') is distinct from ('E' || position) or
   coalesce(exhibit->>'kind', '') not in ('document', 'witness')
 ) then
  raise exception 'The daily case needs four separately numbered text exhibits.';
 end if;
 if exists(select 1 from public.cases where
  regexp_replace(lower(payload->>'title'), '[^[:alnum:]]', '', 'g') = v_title
 ) then
  raise exception 'A case with that title already exists.';
 end if;

 insert into public.cases(id, payload, daily_release_date) values (
  v_id,
  p_payload || jsonb_build_object(
   'id', v_id, 'number', to_char(p_day, 'YYYYMMDD')
  ),
  p_day
 ) on conflict (daily_release_date) do nothing
 returning true into v_inserted;
 return coalesce(v_inserted, false);
end;
$$;

revoke all on function public.jury_daily_case_context(), public.jury_publish_daily_case(date, jsonb)
 from public, anon, authenticated;
grant execute on function public.jury_daily_case_context(), public.jury_publish_daily_case(date, jsonb)
 to service_role;

commit;
