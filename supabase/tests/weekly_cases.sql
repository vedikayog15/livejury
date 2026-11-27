\set ON_ERROR_STOP on
-- Weekly cases: one a week, a week-long bonus, and the artwork queue.
begin;
create schema wk_test;
create function wk_test.check_that(ok boolean, label text) returns void language plpgsql as $$ begin if ok is distinct from true then raise exception 'FAILED: %',label; end if; raise notice 'PASS: %',label; end $$;
create function wk_test.expect_error(statement text, fragment text) returns void language plpgsql as $$ declare caught boolean:=false; begin begin execute statement; exception when others then caught:=true; if position(fragment in sqlerrm)=0 then raise exception 'Unexpected error for %: %',statement,sqlerrm; end if; end; if not caught then raise exception 'Expected rejection: %',statement; end if; raise notice 'PASS: rejected %',fragment; end $$;
grant usage on schema wk_test to authenticated,anon;
grant execute on all functions in schema wk_test to authenticated,anon;
select set_config('wk.today',((now() at time zone 'Asia/Kolkata')::date)::text,true);

-- A case released three days ago still counts as this week's.
insert into public.cases(id,payload,daily_release_date)
 select 'weekly-test',payload||'{"title":"The Weekly Trial","art_brief":{"scene":"A rain-streaked studio window over scuffed floorboards.","alt":"An empty studio flat at night"}}',current_setting('wk.today')::date-3
 from public.cases where id='last-light';
select wk_test.check_that((public.jury_daily_case_context()->>'published')::boolean,'a case in the last week stops another being written');

insert into auth.users(id,raw_user_meta_data) values('00000000-0000-0000-0000-200000000001','{"display_name":"Weekly Juror"}');
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-200000000001',true);
select wk_test.check_that((public.jury_solo_verdict('weekly-test','responsible','The floor record and the photos point the same way.',4)->>'points')::integer=55,'the weekly bonus lasts all week');
select wk_test.check_that(public.jury_player_snapshot()->'history'->0->>'mode'='daily','a verdict in the release week counts as the week''s case');
select wk_test.expect_error('select public.jury_cases_missing_art(2)','permission denied');
select wk_test.expect_error('select public.jury_attach_case_art(''weekly-test'',''https://x.test/a.png'',''alt'')','permission denied');
reset role;

-- The artwork queue lists weekly cases without art, newest first.
select set_config('wk.queue',public.jury_cases_missing_art(5)::text,true);
select wk_test.check_that((current_setting('wk.queue')::jsonb->0->>'id')='weekly-test','the art queue lists weekly cases without art');
select wk_test.check_that((current_setting('wk.queue')::jsonb->0->'art_brief'->>'scene') like 'A rain-streaked%','the queue carries the writer''s art brief');
select wk_test.check_that(not (current_setting('wk.queue')::text like '%glass-hour%'),'the original hand-drawn cases are left alone');
select wk_test.expect_error('select public.jury_attach_case_art(''weekly-test'',''javascript:alert(1)'',''x'')','https URL');
select wk_test.expect_error('select public.jury_attach_case_art(''nope'',''https://x.test/a.png'',''x'')','not found');
select public.jury_attach_case_art('weekly-test','https://x.test/weekly-test.png','An empty studio flat at night');
select wk_test.check_that((select payload->>'art_url'='https://x.test/weekly-test.png' and payload->>'art_alt'='An empty studio flat at night' from public.cases where id='weekly-test'),'attached art is stored with the case');
select wk_test.check_that(jsonb_array_length(public.jury_cases_missing_art(5))=0,'a case with art leaves the queue');
rollback;
