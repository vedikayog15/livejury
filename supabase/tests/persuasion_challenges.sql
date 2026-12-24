\set ON_ERROR_STOP on
-- Persuasion credit in live rooms, late evidence for the weekly case, and
-- friend challenges.
begin;
create schema pc_test;
create function pc_test.check_that(ok boolean, label text) returns void language plpgsql as $$ begin if ok is distinct from true then raise exception 'FAILED: %',label; end if; raise notice 'PASS: %',label; end $$;
create function pc_test.expect_error(statement text, fragment text) returns void language plpgsql as $$ declare caught boolean:=false; begin begin execute statement; exception when others then caught:=true; if position(fragment in sqlerrm)=0 then raise exception 'Unexpected error for %: %',statement,sqlerrm; end if; end; if not caught then raise exception 'Expected rejection: %',statement; end if; raise notice 'PASS: rejected %',fragment; end $$;
create function pc_test.as_user(n integer) returns void language sql as $$ select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-4000000000'||lpad(n::text,2,'0'),true); $$;
create function pc_test.uid(n integer) returns uuid language sql as $$ select ('00000000-0000-0000-0000-4000000000'||lpad(n::text,2,'0'))::uuid $$;
create function pc_test.history(n integer) returns jsonb language sql as $$ select payload from public.case_history where user_id=pc_test.uid(n) $$;
grant usage on schema pc_test to authenticated,anon;
grant execute on all functions in schema pc_test to authenticated,anon;
select set_config('pc.today',((now() at time zone 'Asia/Kolkata')::date)::text,true);
insert into auth.users(id,raw_user_meta_data,email,email_confirmed_at)
 select pc_test.uid(i),jsonb_build_object('display_name','Juror '||i),'p'||i||'@example.com',now()
 from generate_series(1,6) i;

-- ---------------------------------------------------------------------------
-- Persuasion: jurors 1 and 2 start on one side, 3 and 4 on the other. Juror
-- 3 engages with both and comes round; juror 4 argues back and does not.

set local role authenticated;
select pc_test.as_user(1);
select set_config('pc.room',public.jury_open_room('glass-hour',true,null)::text,true);
select set_config('pc.code',(public.jury_room_snapshot(current_setting('pc.room')::uuid)->>'code'),true);
do $$ begin for i in 2..4 loop perform pc_test.as_user(i); perform public.jury_open_room('glass-hour',true,current_setting('pc.code')); end loop; end $$;
select pc_test.as_user(1);
select public.jury_start_room(current_setting('pc.room')::uuid);
do $$ begin for i in 1..4 loop perform pc_test.as_user(i); for j in 1..4 loop perform public.jury_review(current_setting('pc.room')::uuid,'E'||j); end loop;
 perform public.jury_vote(current_setting('pc.room')::uuid,case when i<=2 then 'responsible' else 'notResponsible' end,false,''); end loop; end $$;
select pc_test.as_user(1);
select public.jury_send_message(current_setting('pc.room')::uuid,'The access log leaves one key in the window.','E1');
select set_config('pc.m1',(public.jury_room_snapshot(current_setting('pc.room')::uuid)->'messages'->0->>'id'),true);
reset role;
-- Messages sent in one transaction share a timestamp; space them out.
update public.messages set created_at=created_at-interval '1 minute' where id=current_setting('pc.m1')::uuid;
set local role authenticated;
select pc_test.as_user(2);
select public.jury_send_message(current_setting('pc.room')::uuid,'And nobody else signed the book that night.',null);
select set_config('pc.m2',(select e->>'id' from jsonb_array_elements(public.jury_room_snapshot(current_setting('pc.room')::uuid)->'messages') e where e->>'id'<>current_setting('pc.m1')),true);
select pc_test.as_user(3);
select public.jury_react(current_setting('pc.room')::uuid,current_setting('pc.m1')::uuid,'point');
select public.jury_react(current_setting('pc.room')::uuid,current_setting('pc.m2')::uuid,'agree');
select pc_test.as_user(4);
reset role;
update public.messages set created_at=created_at-interval '30 seconds' where id=current_setting('pc.m2')::uuid;
set local role authenticated;
select public.jury_send_message(current_setting('pc.room')::uuid,'A log is not a face. I am not convinced.',null,current_setting('pc.m1')::uuid);
select public.jury_react(current_setting('pc.room')::uuid,current_setting('pc.m1')::uuid,'evidence');
select pc_test.as_user(1);
select public.jury_begin_final(current_setting('pc.room')::uuid);
do $$ begin for i in 1..4 loop perform pc_test.as_user(i);
 perform public.jury_vote(current_setting('pc.room')::uuid,case when i<=3 then 'responsible' else 'notResponsible' end,true,'I weighed the access record against the witness account.'); end loop; end $$;
reset role;
select pc_test.check_that((pc_test.history(1)->>'swayed')::integer=1 and (pc_test.history(1)->>'nods')::integer=1,'a convert who rated your point counts as swayed; a "needs evidence" is not a nod');
select pc_test.check_that((pc_test.history(1)->>'points')::integer=60+40+20+15+2,'persuasion adds 15 per juror swayed and 2 per nod');
select pc_test.check_that((pc_test.history(2)->>'swayed')::integer=1,'two jurors on one side can both be credited with the same convert');
select pc_test.check_that((pc_test.history(3)->>'swayed')::integer=0 and (pc_test.history(4)->>'swayed')::integer=0,'no credit without a convert');
select pc_test.check_that((select points=(pc_test.history(1)->>'points')::integer from public.profiles where id=pc_test.uid(1)),'the profile total matches the history');
select pc_test.check_that((select count(*)=1 from public.notifications where user_id=pc_test.uid(1) and body like 'You brought a juror round%'),'the closing notice says who you moved, by count only');
select pc_test.check_that((select count(*)=1 from public.notifications where user_id=pc_test.uid(4) and title like 'Case closed%' and body like 'Your reasoning%'),'others get the plain notice');

-- ---------------------------------------------------------------------------
-- Late evidence

insert into public.cases(id,payload,daily_release_date)
 select 'late-one',payload||'{"id":"late-one","title":"The Late Exhibit"}',current_setting('pc.today')::date-3 from public.cases where id='glass-hour';
insert into public.cases(id,payload,daily_release_date)
 select 'late-two',payload||'{"id":"late-two","title":"Not Yet Arrived"}',current_setting('pc.today')::date from public.cases where id='glass-hour';
insert into public.cases(id,payload,daily_release_date)
 select 'late-off',payload||'{"id":"late-off","title":"Nothing Held Back","drops":{}}',current_setting('pc.today')::date-4 from public.cases where id='glass-hour';
insert into public.cases(id,payload)
 select 'library-one',payload||'{"id":"library-one","title":"A Library Case"}' from public.cases where id='glass-hour';
select pc_test.check_that((select payload->'drops'='{"E4":3}'::jsonb from public.cases where id='late-one'),'a weekly case holds its last exhibit back for three days');
select pc_test.check_that((select payload->'drops'='{}'::jsonb from public.cases where id='late-off'),'a case can opt out with an empty schedule');
select pc_test.check_that((select not (payload ? 'drops') from public.cases where id='library-one'),'library cases are never staged');
select pc_test.check_that(public.jury_case_complete_on('late-one')=current_setting('pc.today')::date and public.jury_case_complete_on('late-off') is null,'the file is complete on day three');

set local role authenticated;
select pc_test.as_user(5);
select public.jury_solo_verdict('late-one','responsible','Three exhibits point at the night manager.',3);
select public.jury_solo_verdict('late-two','responsible','Three exhibits point at the night manager.',3);
select public.jury_solo_verdict('late-off','responsible','Three exhibits point at the night manager.',4);
select pc_test.expect_error($$select public.jury_revisit_verdict('late-one','notResponsible','The last exhibit changes the picture.',4)$$,'already had every exhibit');
reset role;
update public.solo_verdicts set created_at=created_at-interval '2 days' where user_id=pc_test.uid(5);
set local role authenticated;
select pc_test.expect_error($$select public.jury_revisit_verdict('late-two','notResponsible','The last exhibit changes the picture.',4)$$,'not arrived yet');
select pc_test.expect_error($$select public.jury_revisit_verdict('late-off','notResponsible','The last exhibit changes the picture.',4)$$,'no late evidence');
select pc_test.expect_error($$select public.jury_revisit_verdict('late-one','notResponsible','short',4)$$,'20–2,000');
select pc_test.expect_error($$select public.jury_revisit_verdict('glass-hour','notResponsible','The last exhibit changes the picture.',4)$$,'Give your verdict first');
select set_config('pc.revisit',public.jury_revisit_verdict('late-one','notResponsible','The last exhibit changes the picture.',4,
 '{"persuaded":4,"jurors":5,"right":3,"tried":4,"fair":true,"first":"responsible"}'::jsonb)::text,true);
select pc_test.check_that((current_setting('pc.revisit')::jsonb->>'points')::integer=10 and (current_setting('pc.revisit')::jsonb->>'revisited')::boolean,'a revisit earns 10 points');
select pc_test.check_that((current_setting('pc.revisit')::jsonb->>'not_responsible')::integer=1 and (current_setting('pc.revisit')::jsonb->>'responsible')::integer=0,'the split follows the revised verdict');
select set_config('pc.h',(select e::text from jsonb_array_elements(public.jury_player_snapshot()->'history') e where e->>'case_id'='late-one'),true);
select pc_test.check_that(current_setting('pc.h')::jsonb->>'vote'='notResponsible' and (current_setting('pc.h')::jsonb->>'changed_mind')::boolean
 and current_setting('pc.h')::jsonb->'revisit'->>'first'='responsible' and (current_setting('pc.h')::jsonb->>'reviewed')::integer=4
 and (current_setting('pc.h')::jsonb->>'points')::integer=20+15+15+10 and (current_setting('pc.h')::jsonb->'game'->>'stars')::integer=2,
 'history keeps the first call, the new reading, the Holdout and the bonus');
select pc_test.expect_error($$select public.jury_revisit_verdict('late-one','responsible','Back again with yet another view.',4)$$,'already revisited');
reset role;
select pc_test.check_that((select points=(select sum((payload->>'points')::integer) from public.solo_verdicts where user_id=pc_test.uid(5)) from public.profiles where id=pc_test.uid(5)),'profile points match the verdicts');

-- Only early verdicts that have not been revisited hear about the new exhibit.
set local role authenticated;
select pc_test.as_user(6);
select public.jury_solo_verdict('late-one','responsible','Three exhibits point at the night manager.',3);
select pc_test.expect_error('select public.jury_announce_late_evidence()','permission denied');
reset role;
update public.solo_verdicts set created_at=created_at-interval '1 day' where user_id=pc_test.uid(6);
select pc_test.check_that(public.jury_announce_late_evidence()=1,'the late evidence is announced to early voters');
select pc_test.check_that(public.jury_announce_late_evidence()=0,'and only once');
select pc_test.check_that((select count(*)=1 from public.notifications where user_id=pc_test.uid(6) and title='New evidence · The Late Exhibit'),'the notice names the case');

-- ---------------------------------------------------------------------------
-- Challenges

set local role authenticated;
select pc_test.as_user(1);
select pc_test.expect_error($$select public.jury_create_challenge('late-one')$$,'before you challenge');
select pc_test.as_user(5);
select set_config('pc.ch',public.jury_create_challenge('late-one'),true);
select pc_test.check_that(current_setting('pc.ch') ~ '^[A-Z0-9]{8}$' and public.jury_create_challenge('late-one')=current_setting('pc.ch'),'one challenge code per juror per case');
select pc_test.check_that((public.jury_challenge(current_setting('pc.ch'))->>'is_mine')::boolean and public.jury_challenge(current_setting('pc.ch'))->>'their_vote'='notResponsible','the sender sees their own call');
select pc_test.as_user(1);
select set_config('pc.view',public.jury_challenge(lower(current_setting('pc.ch')))::text,true);
select pc_test.check_that(current_setting('pc.view')::jsonb->>'from'='Juror 5' and current_setting('pc.view')::jsonb->>'title'='The Late Exhibit'
 and current_setting('pc.view')::jsonb->'their_vote'='null'::jsonb and current_setting('pc.view')::jsonb->'answers'='null'::jsonb,'a friend sees who sent it, but not their call, before answering');
select pc_test.expect_error($$select public.jury_answer_challenge(current_setting('pc.ch'))$$,'Give your verdict');
select pc_test.as_user(6);
select set_config('pc.view',public.jury_answer_challenge(current_setting('pc.ch'))::text,true);
select pc_test.check_that(current_setting('pc.view')::jsonb->>'their_vote'='notResponsible' and current_setting('pc.view')::jsonb->>'my_vote'='responsible','after answering, both calls show');
select public.jury_answer_challenge(current_setting('pc.ch'));
select pc_test.as_user(5);
select pc_test.check_that((public.jury_challenge(current_setting('pc.ch'))->>'answers')::integer=1,'the sender sees how many answered');
reset role;
select pc_test.check_that((select count(*)=1 and min(body)='Juror 6 said Guilty. You said Not guilty. A difference of opinion.' from public.notifications where user_id=pc_test.uid(5) and title like 'Challenge answered%'),'the sender is told once, with both calls');
select set_config('request.jwt.claim.sub','',true);
set local role anon;
select pc_test.check_that(public.jury_challenge(current_setting('pc.ch'))->>'from'='Juror 5' and public.jury_challenge(current_setting('pc.ch'))->'their_vote'='null'::jsonb,'a signed-out visitor sees who sent the link');
select pc_test.check_that(public.jury_challenge('NOPE1234') is null,'an unknown code shows nothing');
select pc_test.expect_error($$select public.jury_create_challenge('late-one')$$,'permission denied');
select pc_test.expect_error($$select public.jury_revisit_verdict('late-one','responsible','An anonymous revisit attempt.',4)$$,'permission denied');
reset role;

-- A mini challenge is open on the mini's own day.
set local role authenticated;
select pc_test.as_user(2);
select set_config('pc.mini','mini:'||(public.jury_today_mini()->>'id'),true);
select public.jury_solo_verdict(current_setting('pc.mini'),'responsible','',0);
select set_config('pc.minich',public.jury_create_challenge(current_setting('pc.mini')),true);
select pc_test.check_that((public.jury_challenge(current_setting('pc.minich'))->>'open')::boolean and public.jury_challenge(current_setting('pc.minich'))->>'category' in ('Civil','Criminal'),'today''s mini can be challenged');
select pc_test.expect_error('select count(*) from public.challenges','permission denied');
reset role;
rollback;
