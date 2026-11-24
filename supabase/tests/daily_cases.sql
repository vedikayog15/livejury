\set ON_ERROR_STOP on
begin;

select set_config('jury_test.daily_day', ((now() at time zone 'Asia/Kolkata')::date)::text, true);
select set_config(
 'jury_test.daily_payload',
 ((select payload from public.cases where id = 'last-light') || jsonb_build_object(
   'evidence', (select jsonb_agg(
    exhibit || jsonb_build_object('kind', case when position = 2 then 'witness' else 'document' end)
    order by position
   ) from public.cases, jsonb_array_elements(payload->'evidence') with ordinality as e(exhibit, position)
   where id = 'last-light')
 ))::text,
 true
) as test_payload \gset

set local role service_role;
do $$
declare
 day date := current_setting('jury_test.daily_day')::date;
 payload jsonb := current_setting('jury_test.daily_payload')::jsonb;
begin
 if public.jury_daily_case_context()->>'day' <> day::text or
    public.jury_daily_case_context()->'published' <> 'false'::jsonb then
  raise exception 'Daily context must identify an unpublished local day.';
 end if;
 if not exists(
  select 1 from jsonb_array_elements(public.jury_daily_case_context()->'recent') as recent(item)
  where item->>'title' = 'The Glass Hour' and left(item->>'summary', 10) = 'At 9:41 pm'
 ) then
  raise exception 'Daily context must include recent briefings for the originality check.';
 end if;

 begin
  perform public.jury_publish_daily_case(day, payload || '{"title":"The Last Light!"}');
  raise exception 'Duplicate title was accepted.';
 exception when raise_exception then
  if sqlerrm <> 'A case with that title already exists.' then raise; end if;
 end;

 begin
  perform public.jury_publish_daily_case(day - 1, payload);
  raise exception 'Backdated publication was accepted.';
 exception when raise_exception then
  if sqlerrm <> 'The release date must be today in Asia/Kolkata.' then raise; end if;
 end;

 begin
  perform public.jury_publish_daily_case(
   day, jsonb_set(payload, '{evidence,1,id}', '"E1"') || '{"title":"The Daily Trial"}'
  );
  raise exception 'Duplicate exhibit id was accepted.';
 exception when raise_exception then
  if sqlerrm <> 'The daily case needs four separately numbered text exhibits.' then raise; end if;
 end;

 if public.jury_publish_daily_case(day, payload || '{"title":"The Daily Trial"}') is distinct from true then
  raise exception 'A valid case should publish.';
 end if;
 if public.jury_publish_daily_case(day, payload || '{"title":"Another Article"}') is distinct from false or
    public.jury_daily_case_context()->'published' <> 'true'::jsonb then
  raise exception 'The same day should not overwrite an already published case.';
 end if;
end;
$$;

set local role authenticated;
do $$
begin
 if has_function_privilege(current_user, 'public.jury_daily_case_context()', 'EXECUTE') or
    has_function_privilege(current_user, 'public.jury_publish_daily_case(date,jsonb)', 'EXECUTE') or
    has_function_privilege('anon', 'public.jury_publish_daily_case(date,jsonb)', 'EXECUTE') then
  raise exception 'The generator RPCs must be restricted to the service role.';
 end if;
 if not exists(
  select 1 from public.cases
  where daily_release_date = current_setting('jury_test.daily_day')::date
  and id = 'daily-' || daily_release_date::text
  and payload->>'id' = id and payload->>'title' = 'The Daily Trial'
 ) then
  raise exception 'The published file must be visible to ordinary jurors.';
 end if;
 raise notice 'PASS: daily publication permissions, local date, exhibit IDs, duplicate titles, and retry idempotency';
end;
$$;

rollback;
