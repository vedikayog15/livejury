\set ON_ERROR_STOP on
-- Juries of four to six, solo and mini verdicts, the shared split, leagues,
-- the email opt-out and the daily-case notice.
begin;
create schema eng_test;
create function eng_test.check_that(ok boolean, label text) returns void language plpgsql as $$ begin if ok is distinct from true then raise exception 'FAILED: %',label; end if; raise notice 'PASS: %',label; end $$;
create function eng_test.expect_error(statement text, fragment text) returns void language plpgsql as $$ declare caught boolean:=false; begin begin execute statement; exception when others then caught:=true; if position(fragment in sqlerrm)=0 then raise exception 'Unexpected error for %: %',statement,sqlerrm; end if; end; if not caught then raise exception 'Expected rejection: %',statement; end if; raise notice 'PASS: rejected %',fragment; end $$;
create function eng_test.as_user(n integer) returns void language sql as $$ select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-1000000000'||lpad(n::text,2,'0'),true); $$;
grant usage on schema eng_test to authenticated,anon;
grant execute on all functions in schema eng_test to authenticated,anon;
insert into auth.users(id,raw_user_meta_data,email,email_confirmed_at)
 select ('00000000-0000-0000-0000-1000000000'||lpad(i::text,2,'0'))::uuid,jsonb_build_object('display_name','Member '||i),'m'||i||'@example.com',case when i<>2 then now() end
 from generate_series(1,6) i;

-- A jury of four: three is too few, four can start, a 2–2 split is hung.
set local role authenticated;
select eng_test.as_user(1);
select set_config('eng.room',public.jury_open_room('glass-hour',true,null)::text,true);
select set_config('eng.code',(public.jury_room_snapshot(current_setting('eng.room')::uuid)->>'code'),true);
do $$ begin for i in 2..3 loop perform eng_test.as_user(i); perform public.jury_open_room('glass-hour',true,current_setting('eng.code')); end loop; end $$;
select eng_test.as_user(1);
select eng_test.expect_error('select public.jury_start_room('''||current_setting('eng.room')||''')','at least four');
select eng_test.as_user(4);
select public.jury_open_room('glass-hour',true,current_setting('eng.code'));
select eng_test.as_user(1);
select public.jury_start_room(current_setting('eng.room')::uuid);
do $$ begin for i in 1..4 loop perform eng_test.as_user(i); for j in 1..4 loop perform public.jury_review(current_setting('eng.room')::uuid,'E'||j); end loop; perform public.jury_vote(current_setting('eng.room')::uuid,'responsible',false,''); end loop; end $$;
select eng_test.check_that(public.jury_room_snapshot(current_setting('eng.room')::uuid)->>'stage'='deliberation','four first impressions open discussion');
select eng_test.as_user(1);
select public.jury_begin_final(current_setting('eng.room')::uuid);
do $$ begin for i in 1..4 loop perform eng_test.as_user(i); perform public.jury_vote(current_setting('eng.room')::uuid,case when i<=2 then 'responsible' else 'notResponsible' end,true,'I weighed the access record against the witness account.'); end loop; end $$;
select eng_test.check_that(public.jury_room_snapshot(current_setting('eng.room')::uuid)->>'stage'='complete','four final ballots close the round');
select eng_test.check_that((select payload->>'outcome'='Hung jury' from public.case_history where user_id=auth.uid()),'an even split is a hung jury');
select eng_test.check_that((select payload->>'vote'='notResponsible' and payload->>'minority'='false' and payload->>'mode'='room' from public.case_history where user_id=auth.uid()),'history records the juror''s own vote');

-- Solo verdicts and the shared split.
select eng_test.as_user(5);
select eng_test.expect_error('select public.jury_solo_verdict(''glass-hour'',''responsible'',''too short'',4)','20–2,000');
select set_config('eng.solo',public.jury_solo_verdict('glass-hour','responsible','The access log narrows the window but not the person.',4)::text,true);
select eng_test.check_that((current_setting('eng.solo')::jsonb->>'points')::integer=40,'solo points reward reading (20 + 5 per exhibit)');
select eng_test.check_that((current_setting('eng.solo')::jsonb->>'responsible')::integer=3 and (current_setting('eng.solo')::jsonb->>'not_responsible')::integer=2,'split combines room ballots and solo verdicts');
select eng_test.check_that((public.jury_solo_verdict('glass-hour','notResponsible','Changing my mind is not allowed here though.',4)->>'already')::boolean,'a second solo verdict returns the first');
select eng_test.expect_error('select count(*) from public.solo_verdicts','permission denied');
reset role;
select eng_test.check_that((select count(*)=1 from public.solo_verdicts where case_id='glass-hour'),'one verdict per juror per case');
select eng_test.check_that((select points=40 from public.profiles where id='00000000-0000-0000-0000-100000000005'),'solo points land on the profile');
set local role authenticated;
select eng_test.check_that(jsonb_array_length(public.jury_player_snapshot()->'history')=1 and public.jury_player_snapshot()->'history'->0->>'mode'='solo','solo verdicts appear in history');

-- Mini cases: only today's accepts verdicts, and they need no reason.
select set_config('eng.mini','mini:'||(public.jury_today_mini()->>'id'),true);
select eng_test.check_that((public.jury_solo_verdict(current_setting('eng.mini'),'notResponsible','',0)->>'points')::integer=15,'today''s mini earns 15 points');
select eng_test.expect_error('select public.jury_solo_verdict(''mini:zz99'',''responsible'','''',0)','closed');

-- Leagues.
select set_config('eng.league',public.jury_create_league('Friday Jurors'),true);
select eng_test.as_user(6);
select eng_test.expect_error('select public.jury_join_league(''BAD'')','six-character');
select public.jury_join_league(lower(current_setting('eng.league')));
select eng_test.check_that((select jsonb_array_length(public.jury_my_leagues()->0->'standings')=2),'a joined league lists both members');
select eng_test.check_that((select (public.jury_my_leagues()->0->'standings'->0->>'week_points')::integer=55),'standings lead with this week''s points');
select public.jury_leave_league((public.jury_my_leagues()->0->>'id')::uuid);
select eng_test.check_that(jsonb_array_length(public.jury_my_leagues())=0,'leaving a league removes it from your list');

-- Email opt-in, unsubscribe and recipients.
update public.profiles set email_digest=true where id=auth.uid();
select eng_test.expect_error('select public.jury_digest_recipients()','permission denied');
reset role;
update public.profiles set email_digest=true where id='00000000-0000-0000-0000-100000000002';
select eng_test.check_that((select count(*)=1 from public.jury_digest_recipients()),'only confirmed, opted-in addresses receive the email');
select set_config('eng.token',(select digest_token::text from public.profiles where id='00000000-0000-0000-0000-100000000006'),true);
set local role anon;
select eng_test.check_that(public.jury_unsubscribe_digest(current_setting('eng.token')::uuid),'the unsubscribe link works signed out');
select eng_test.expect_error('select public.jury_solo_verdict(''glass-hour'',''responsible'',''An anonymous verdict attempt.'',4)','permission denied');
reset role;
select eng_test.check_that((select not email_digest from public.profiles where id='00000000-0000-0000-0000-100000000006'),'unsubscribing turns the email off');

-- The email goes out daily with the mini, even in a week with no new case.
select set_config('eng.plan',public.jury_digest_plan()::text,true);
select eng_test.check_that((current_setting('eng.plan')::jsonb->>'claimed')::boolean and current_setting('eng.plan')::jsonb->'case'='null'::jsonb,'the daily email goes out without a weekly case');
select public.jury_digest_release((current_setting('eng.plan')::jsonb->>'day')::date);

insert into public.cases(id,payload,daily_release_date) select 'daily-test',payload||'{"title":"Daily Trial"}',(now() at time zone 'Asia/Kolkata')::date from public.cases where id='last-light';
select eng_test.check_that((select count(*)=6 from public.notifications where title='This week’s case is live'),'a weekly release notifies every juror');
update public.profiles set email_digest=true where id='00000000-0000-0000-0000-100000000005';
select set_config('eng.plan',public.jury_digest_plan()::text,true);
select eng_test.check_that((current_setting('eng.plan')::jsonb->>'claimed')::boolean and current_setting('eng.plan')::jsonb->'case'->>'title'='Daily Trial' and (current_setting('eng.plan')::jsonb->>'new_case')::boolean,'the email carries the week''s case, marked new on release day');
select eng_test.check_that(jsonb_array_length(current_setting('eng.plan')::jsonb->'recipients')=1 and current_setting('eng.plan')::jsonb->'mini' is not null,'the digest carries recipients and the mini teaser');
select eng_test.check_that((public.jury_digest_plan()->>'reason')='already_sent','a second call the same day sends nothing');
select public.jury_digest_release((current_setting('eng.plan')::jsonb->>'day')::date);
select eng_test.check_that((public.jury_digest_plan()->>'claimed')::boolean,'a released claim can be retried');
select public.jury_digest_done((current_setting('eng.plan')::jsonb->>'day')::date,1);
select public.jury_digest_release((current_setting('eng.plan')::jsonb->>'day')::date);
select eng_test.check_that((public.jury_digest_plan()->>'reason')='already_sent','a finished send is never released');
set local role authenticated;
select eng_test.expect_error('select public.jury_digest_plan()','permission denied');
reset role;

-- Deleting an account removes its solo verdicts and memberships.
set local role authenticated;
select eng_test.as_user(5);
select public.jury_delete_my_account();
reset role;
select eng_test.check_that((select count(*)=0 from public.solo_verdicts where user_id='00000000-0000-0000-0000-100000000005'),'account deletion removes solo verdicts');
rollback;
