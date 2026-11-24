begin;

create or replace function public.jury_daily_case_context() returns jsonb
language sql stable security definer set search_path = '' as $$
 with today as (select (now() at time zone 'Asia/Kolkata')::date as day)
 select jsonb_build_object(
  'day', today.day,
  'published', exists(select 1 from public.cases where daily_release_date = today.day),
  'recent', coalesce((
   select jsonb_agg(
    jsonb_build_object('title', title, 'question', question, 'summary', summary)
    order by release_day desc nulls last, id
   )
   from (
    select id, daily_release_date as release_day,
     left(payload->>'title', 100) as title,
     left(payload->>'question', 220) as question,
     left(payload->>'summary', 380) as summary
    from public.cases order by daily_release_date desc nulls last, id limit 12
   ) recent
  ), '[]'::jsonb)
 ) from today;
$$;

commit;
