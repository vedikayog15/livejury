\set ON_ERROR_STOP on
-- The case stock, daily mini releases, Read the room, Holdout results, and
-- replies and reactions in the room.
begin;
create schema cs_test;
create function cs_test.check_that(ok boolean, label text) returns void language plpgsql as $$ begin if ok is distinct from true then raise exception 'FAILED: %',label; end if; raise notice 'PASS: %',label; end $$;
create function cs_test.expect_error(statement text, fragment text) returns void language plpgsql as $$ declare caught boolean:=false; begin begin execute statement; exception when others then caught:=true; if position(fragment in sqlerrm)=0 then raise exception 'Unexpected error for %: %',statement,sqlerrm; end if; end; if not caught then raise exception 'Expected rejection: %',statement; end if; raise notice 'PASS: rejected %',fragment; end $$;
-- A message in a room snapshot, by id (messages sent in one transaction share a timestamp).
create function cs_test.msg(snap jsonb, id text) returns jsonb language sql as $$ select e from jsonb_array_elements(snap) e where e->>'id'=id $$;
create function cs_test.as_user(n integer) returns void language sql as $$ select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-3000000000'||lpad(n::text,2,'0'),true); $$;
grant usage on schema cs_test to authenticated,anon;
grant execute on all functions in schema cs_test to authenticated,anon;
select set_config('cs.today',((now() at time zone 'Asia/Kolkata')::date)::text,true);
insert into auth.users(id,raw_user_meta_data,email,email_confirmed_at)
 select ('00000000-0000-0000-0000-3000000000'||lpad(i::text,2,'0'))::uuid,jsonb_build_object('display_name','Stock '||i),'s'||i||'@example.com',now()
 from generate_series(1,6) i;

-- ---------------------------------------------------------------------------
-- Weekly stock: one case a week, in stock order, skipping clashes.

-- Start from an empty stock: the seed's cases would otherwise come first.
delete from public.case_stock;
insert into public.case_stock(id,stock_order,payload)
 select 'stock-clash',1,payload from public.cases where id='glass-hour';
insert into public.case_stock(id,stock_order,payload)
 select 'stock-one',2,payload||'{"title":"The First Stock Case","holdout":{"responsible":[]}}' from public.cases where id='last-light';
insert into public.case_stock(id,stock_order,payload)
 select 'stock-two',3,payload||'{"title":"The Second Stock Case"}' from public.cases where id='silent-platform';
select cs_test.expect_error($$insert into public.case_stock(id,stock_order,payload) values('bad',9,'{"title":"No evidence"}')$$,'check constraint');

select cs_test.check_that(public.jury_release_weekly_case()='stock-one','the next case in stock goes live');
select cs_test.check_that((select problem is not null and released_on is null from public.case_stock where id='stock-clash'),'a case clashing with a live title is skipped and marked');
select cs_test.check_that((select daily_release_date=current_setting('cs.today')::date and payload->>'id'='stock-one' and payload ? 'holdout' from public.cases where id='stock-one'),'the released case keeps its id, its week and its Holdout');
select cs_test.check_that(public.jury_release_weekly_case() is null,'only one case a week');
select cs_test.check_that((public.jury_case_stock_status()->>'weekly_left')::integer=1 and public.jury_case_stock_status()->>'next_weekly'='The Second Stock Case','the status counts what is left');
select cs_test.check_that((select count(*)=1 from public.notifications n join auth.users u on u.id=n.user_id where u.id='00000000-0000-0000-0000-300000000001' and n.title like 'This week%'),'jurors are told the case is live');
set local role authenticated;
select cs_test.as_user(1);
select cs_test.expect_error('select count(*) from public.case_stock','permission denied');
select cs_test.expect_error('select public.jury_release_weekly_case()','permission denied');
reset role;

-- ---------------------------------------------------------------------------
-- Minis: today's survives the change, then one a day in stock order, and
-- copies only once every mini has been out.

select set_config('cs.mini',public.jury_today_mini()->>'id',true);
select cs_test.check_that(current_setting('cs.mini')=(select payload->>'id' from (
 select payload,row_number() over (order by id)-1 as i,count(*) over () as n from public.mini_cases where stock_order<=21) m
 where m.i=((current_setting('cs.today')::date-date '2026-01-01')%m.n+m.n)%m.n),'today''s mini is the one the old rotation picked');
select cs_test.check_that((select count(distinct released_on)=21 and bool_and(stock_order<=21) and max(released_on)=current_setting('cs.today')::date from public.mini_cases where released_on is not null),'every earlier mini counts as already seen, one per day');

-- Pretend the new stock has all been out, to test what comes after it.
update public.mini_cases set released_on=date '2001-01-01'+stock_order where stock_order>21;

-- Pretend today has not had its mini yet, with one unseen mini in stock.
update public.mini_cases set released_on=date '2000-01-01' where released_on=current_setting('cs.today')::date;
insert into public.mini_cases(id,payload,stock_order) values('m900','{"id":"m900","title":"A New Mini","category":"Civil","scenario":"s","clues":["a","b"],"question":"q"}',900);
select cs_test.check_that(public.jury_today_mini()->>'id'='m900','an unseen mini comes before any repeat');
select cs_test.check_that(public.jury_today_mini()->>'id'='m900','the day keeps its mini');
update public.mini_cases set released_on=date '2000-01-02' where id='m900';
select set_config('cs.copy',public.jury_today_mini()->>'id',true);
select cs_test.check_that(current_setting('cs.copy')=current_setting('cs.mini')||'-2','when stock runs out, the mini seen longest ago returns as a copy');
select cs_test.check_that((select copy_of=current_setting('cs.mini') and payload->>'id'=current_setting('cs.copy') from public.mini_cases where id=current_setting('cs.copy')),'the copy has its own id and remembers its original');

-- ---------------------------------------------------------------------------
-- Read the room and the Holdout.

set local role authenticated;
do $$ begin for i in 1..4 loop perform cs_test.as_user(i); perform public.jury_solo_verdict('glass-hour','responsible','The access log narrows the window to one key.',4); end loop; end $$;
select cs_test.as_user(5);
select cs_test.expect_error($$select public.jury_solo_verdict('glass-hour','responsible','The access log narrows the window to one key.',4,101)$$,'0 to 100');
select set_config('cs.solo',public.jury_solo_verdict('glass-hour','notResponsible','The witness never saw a face in the rain.',4,22,
 '{"persuaded":9,"jurors":5,"right":"x","tried":3,"fair":true,"first":"responsible","stars":99}'::jsonb)::text,true);
select cs_test.check_that((current_setting('cs.solo')::jsonb->'guess'->>'actual')::integer=20 and (current_setting('cs.solo')::jsonb->'guess'->>'bonus')::integer=10,'a guess within five points earns ten');
select cs_test.check_that((current_setting('cs.solo')::jsonb->>'points')::integer=50,'the guess bonus adds to the reading points');
select set_config('cs.history',(public.jury_player_snapshot()->'history'->0)::text,true);
select cs_test.check_that((current_setting('cs.history')::jsonb->'game'->>'persuaded')::integer=5 and (current_setting('cs.history')::jsonb->'game'->>'stars')::integer=3 and (current_setting('cs.history')::jsonb->'game'->>'right')::integer=0,'the Holdout result is tidied, not trusted');
select cs_test.check_that((current_setting('cs.history')::jsonb->>'changed_mind')::boolean,'ending a Holdout on the other verdict is a change of mind');
select cs_test.check_that((current_setting('cs.history')::jsonb->'guess'->>'guess')::integer=22,'history keeps the guess');
select cs_test.as_user(6);
select cs_test.check_that(not (public.jury_solo_verdict('last-light','responsible','The promise and the exception read together.',2,50)->'guess'->>'scored')::boolean,'a guess on a case with under five votes is not scored');
select cs_test.check_that((public.jury_solo_verdict('silent-platform','responsible','The return looks like an honest mistake to me.',1)->>'points')::integer=25,'the older four-argument call still works');

-- ---------------------------------------------------------------------------
-- Replies and reactions.

select cs_test.as_user(1);
select set_config('cs.room',public.jury_open_room('last-light',true,null)::text,true);
select set_config('cs.code',(public.jury_room_snapshot(current_setting('cs.room')::uuid)->>'code'),true);
do $$ begin for i in 2..4 loop perform cs_test.as_user(i); perform public.jury_open_room('last-light',true,current_setting('cs.code')); end loop; end $$;
select cs_test.as_user(1);
select public.jury_start_room(current_setting('cs.room')::uuid);
do $$ begin for i in 1..4 loop perform cs_test.as_user(i); for j in 1..4 loop perform public.jury_review(current_setting('cs.room')::uuid,'E'||j); end loop; perform public.jury_vote(current_setting('cs.room')::uuid,'responsible',false,''); end loop; end $$;
select cs_test.as_user(1);
select public.jury_send_message(current_setting('cs.room')::uuid,'The exception clause does the work here.','E1');
select set_config('cs.msg',(public.jury_room_snapshot(current_setting('cs.room')::uuid)->'messages'->0->>'id'),true);
select cs_test.as_user(2);
select cs_test.expect_error($$select public.jury_send_message(current_setting('cs.room')::uuid,'Which one?',null,gen_random_uuid())$$,'no longer in the room');
select public.jury_send_message(current_setting('cs.room')::uuid,'Only if the shutdown was the real cause.',null,current_setting('cs.msg')::uuid);
select public.jury_react(current_setting('cs.room')::uuid,current_setting('cs.msg')::uuid,'agree');
select cs_test.expect_error($$select public.jury_react(current_setting('cs.room')::uuid,current_setting('cs.msg')::uuid,'love')$$,'Choose a reaction');
select cs_test.as_user(3);
select public.jury_react(current_setting('cs.room')::uuid,current_setting('cs.msg')::uuid,'point');
select public.jury_react(current_setting('cs.room')::uuid,current_setting('cs.msg')::uuid,'agree');
select set_config('cs.snap',(public.jury_room_snapshot(current_setting('cs.room')::uuid)->'messages')::text,true) is not null as snapped;
select cs_test.check_that((cs_test.msg(current_setting('cs.snap')::jsonb,current_setting('cs.msg'))->'reactions'->>'agree')::integer=2 and not (cs_test.msg(current_setting('cs.snap')::jsonb,current_setting('cs.msg'))->'reactions' ? 'point'),'a second reaction replaces the first');
select cs_test.check_that(cs_test.msg(current_setting('cs.snap')::jsonb,current_setting('cs.msg'))->>'my_reaction'='agree','the snapshot marks the juror''s own reaction');
select cs_test.check_that((select count(*)=1 from jsonb_array_elements(current_setting('cs.snap')::jsonb) e where e->>'reply_to'=current_setting('cs.msg')),'a reply points at the message it answers');
select public.jury_react(current_setting('cs.room')::uuid,current_setting('cs.msg')::uuid,null);
select cs_test.check_that((cs_test.msg(public.jury_room_snapshot(current_setting('cs.room')::uuid)->'messages',current_setting('cs.msg'))->'reactions'->>'agree')::integer=1,'a reaction can be taken back');
select cs_test.as_user(1);
select cs_test.expect_error($$select public.jury_react(current_setting('cs.room')::uuid,current_setting('cs.msg')::uuid,'agree')$$,'someone else');
select cs_test.as_user(5);
select cs_test.expect_error($$select public.jury_react(current_setting('cs.room')::uuid,current_setting('cs.msg')::uuid,'agree')$$,'not seated');
select cs_test.expect_error('select count(*) from public.message_reactions','permission denied');
reset role;
rollback;
