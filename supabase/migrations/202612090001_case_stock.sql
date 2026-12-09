-- Hand-written cases, the Holdout and a livelier room.
--
-- Weekly cases now come from a stock written in advance instead of the Gemini
-- writer. Each Monday the next case in stock order goes live exactly as the
-- generated ones did, so clients need no change to receive it. The stock is
-- server-only: nobody can read a case before its week.
--
-- The daily mini works the same way: one new mini a day in stock order, each
-- played once. Only when the stock runs out does the mini seen longest ago
-- come back, as a fresh copy everyone can play again.
--
-- Also: replies and reactions in the room, and solo verdicts that carry a
-- guess at the split (Read the room) and the result of a Holdout.

begin;

-- ---------------------------------------------------------------------------
-- Weekly case stock

create table public.case_stock (
 id text primary key check(id ~ '^[a-z0-9-]{1,60}$'),
 stock_order integer not null unique deferrable initially deferred,
 payload jsonb not null check(
  jsonb_typeof(payload)='object' and payload->>'category' in ('Civil','Criminal') and
  coalesce(btrim(payload->>'title'),'')<>'' and coalesce(btrim(payload->>'question'),'')<>'' and
  jsonb_typeof(payload->'evidence')='array' and jsonb_array_length(payload->'evidence')=4),
 released_on date unique,
 -- Why a case was passed over, when it clashed with one already live.
 problem text,
 created_at timestamptz not null default now()
);
alter table public.case_stock enable row level security;
revoke all on public.case_stock from anon,authenticated;

-- Publishes the next case in stock. Safe to call any number of times: it does
-- nothing while a case released in the last seven days is live. A case that
-- clashes with a live one is marked with the problem and skipped.
create function public.jury_release_weekly_case() returns text
language plpgsql security definer set search_path='' as $$
declare
 v_today date:=(now() at time zone 'Asia/Kolkata')::date;
 s public.case_stock;
begin
 perform pg_advisory_xact_lock(hashtextextended('livejury-daily-case',0));
 if exists(select 1 from public.cases where daily_release_date>v_today-7) then return null; end if;
 for s in select * from public.case_stock where released_on is null and problem is null order by stock_order loop
  if exists(select 1 from public.cases where id=s.id) then
   update public.case_stock set problem='A live case already has this id.' where id=s.id;
  elsif exists(select 1 from public.cases where
   regexp_replace(lower(payload->>'title'),'[^[:alnum:]]','','g')=regexp_replace(lower(s.payload->>'title'),'[^[:alnum:]]','','g')) then
   update public.case_stock set problem='A live case already has this title.' where id=s.id;
  else
   insert into public.cases(id,payload,daily_release_date) values(s.id,s.payload||jsonb_build_object('id',s.id),v_today);
   update public.case_stock set released_on=v_today where id=s.id;
   return s.id;
  end if;
 end loop;
 raise warning 'Live Jury: the weekly case stock is empty.';
 return null;
end; $$;

-- ---------------------------------------------------------------------------
-- Daily minis, released one a day in stock order

alter table public.mini_cases
 add column stock_order integer unique deferrable initially deferred,
 add column released_on date unique,
 add column copy_of text references public.mini_cases(id) on delete cascade;

-- The library so far, in the order the old rotation used.
update public.mini_cases m set stock_order=o.n
 from (select id,row_number() over (order by id) as n from public.mini_cases) o where o.id=m.id;

-- The old rotation showed every mini in turn. Each keeps the day it was last
-- shown, so today's mini stays today's and the rest count as already seen.
with today as (select (now() at time zone 'Asia/Kolkata')::date as day),
 lib as (select id,(row_number() over (order by id)-1)::integer as i,(count(*) over ())::integer as n from public.mini_cases)
update public.mini_cases m
 set released_on=t.day-((((t.day-date '2026-01-01')%l.n+l.n)%l.n-l.i+l.n)%l.n)
 from lib l,today t where l.id=m.id;

-- Today's mini, released on first request. Volatile now: the first call of a
-- day writes the release.
create or replace function public.jury_today_mini() returns jsonb
language plpgsql volatile security definer set search_path='' as $$
declare
 v_day date:=(now() at time zone 'Asia/Kolkata')::date;
 v_payload jsonb; v_id text; v_base text; v_copy text;
begin
 select payload into v_payload from public.mini_cases where released_on=v_day;
 if found then return v_payload; end if;
 perform pg_advisory_xact_lock(hashtextextended('livejury-mini-release',0));
 select payload into v_payload from public.mini_cases where released_on=v_day;
 if found then return v_payload; end if;
 -- The next mini nobody has seen, in stock order.
 select id into v_id from public.mini_cases where released_on is null and copy_of is null
  order by stock_order nulls last,id limit 1;
 if v_id is not null then
  update public.mini_cases set released_on=v_day where id=v_id returning payload into v_payload;
  return v_payload;
 end if;
 -- Every mini has been out: bring back the one seen longest ago, as a copy
 -- with its own id so everyone can play it again.
 select b.id into v_base from public.mini_cases b where b.copy_of is null
  order by (select max(c.released_on) from public.mini_cases c where c.id=b.id or c.copy_of=b.id),
   b.stock_order nulls last,b.id
  limit 1;
 if v_base is null then return null; end if;
 v_copy:=v_base||'-'||((select count(*) from public.mini_cases where copy_of=v_base)+2);
 insert into public.mini_cases(id,payload,released_on,copy_of)
  select v_copy,payload||jsonb_build_object('id',v_copy),v_day,v_base from public.mini_cases where id=v_base
  returning payload into v_payload;
 return v_payload;
end; $$;

-- How much stock is left, for the operator.
create function public.jury_case_stock_status() returns jsonb
language sql stable security definer set search_path='' as $$
 select jsonb_build_object(
  'weekly_left',(select count(*) from public.case_stock where released_on is null and problem is null),
  'weekly_skipped',(select count(*) from public.case_stock where problem is not null),
  'next_weekly',(select payload->>'title' from public.case_stock where released_on is null and problem is null order by stock_order limit 1),
  'minis_left',(select count(*) from public.mini_cases where released_on is null and copy_of is null));
$$;

-- ---------------------------------------------------------------------------
-- Replies and reactions in the room

alter table public.messages add column reply_to uuid references public.messages(id) on delete set null;

create table public.message_reactions (
 message_id uuid not null references public.messages(id) on delete cascade,
 user_id uuid not null references public.profiles(id) on delete cascade,
 kind text not null check(kind in ('agree','point','evidence')),
 created_at timestamptz not null default now(),
 primary key(message_id,user_id)
);
alter table public.message_reactions enable row level security;
revoke all on public.message_reactions from anon,authenticated;

-- One signature, so older apps (three arguments) and newer ones (four) both
-- resolve to it.
drop function public.jury_send_message(uuid,text,text);
create function public.jury_send_message(p_room uuid,p_body text,p_exhibit text default null,p_reply uuid default null)
returns void language plpgsql security definer set search_path='' as $$
declare r public.rooms;
begin
 perform public.jury_require_active();
 select * into r from public.rooms where id=p_room for update;
 if not public.jury_is_member(p_room) then raise exception 'You are not seated in this room.'; end if;
 if r.stage<>'deliberation' then raise exception 'Discussion is not open.'; end if;
 if p_body is null or length(btrim(p_body)) not between 1 and 2000 then raise exception 'Write a message of 1–2,000 characters.'; end if;
 if p_exhibit is not null and not exists(select 1 from public.cases c,jsonb_array_elements(c.payload->'evidence') e where c.id=r.case_id and e->>'id'=p_exhibit) then raise exception 'Exhibit not found.'; end if;
 if p_reply is not null and not exists(select 1 from public.messages where id=p_reply and room_id=p_room) then raise exception 'That message is no longer in the room.'; end if;
 if exists(select 1 from public.messages where sender_id=auth.uid() and room_id=p_room and created_at>now()-interval '1 second') then raise exception 'Give the room a moment before sending again.'; end if;
 insert into public.messages(room_id,sender_id,body,exhibit_id,reply_to) values(p_room,auth.uid(),btrim(p_body),p_exhibit,p_reply);
 update public.rooms set updated_at=clock_timestamp() where id=p_room;
end; $$;

-- One reaction per juror per message: setting another replaces it, null
-- removes it. Touching the room makes every device refresh.
create function public.jury_react(p_room uuid,p_message uuid,p_kind text default null)
returns void language plpgsql security definer set search_path='' as $$
declare r public.rooms; v_sender uuid;
begin
 perform public.jury_require_active();
 select * into r from public.rooms where id=p_room for update;
 if not public.jury_is_member(p_room) then raise exception 'You are not seated in this room.'; end if;
 if r.stage not in ('deliberation','finalVote') then raise exception 'Discussion is not open.'; end if;
 select sender_id into v_sender from public.messages where id=p_message and room_id=p_room;
 if not found then raise exception 'That message is no longer in the room.'; end if;
 if v_sender=auth.uid() then raise exception 'React to someone else’s message.'; end if;
 if p_kind is null then
  delete from public.message_reactions where message_id=p_message and user_id=auth.uid();
 elsif p_kind not in ('agree','point','evidence') then
  raise exception 'Choose a reaction.';
 else
  insert into public.message_reactions(message_id,user_id,kind) values(p_message,auth.uid(),p_kind)
   on conflict(message_id,user_id) do update set kind=excluded.kind,created_at=now();
 end if;
 update public.rooms set updated_at=clock_timestamp() where id=p_room;
end; $$;

create or replace function public.jury_room_snapshot(p_room uuid) returns jsonb language plpgsql stable security definer set search_path='' as $$
declare r public.rooms; result jsonb;
begin
 if not public.jury_is_member(p_room) then raise exception 'This room is not available to your account.'; end if;
 select * into r from public.rooms where id=p_room;
 select jsonb_build_object(
  'id',r.id,'code',r.code,'case_id',r.case_id,'host_id',r.host_id,'is_private',r.is_private,'stage',r.stage,
  'jurors',coalesce((select jsonb_agg(jsonb_build_object('id',user_id,'name',display_name,'is_demo',false) order by joined_at,user_id) from public.room_members where room_id=p_room),'[]'::jsonb),
  'reviewed',coalesce((select jsonb_agg(exhibit_id) from public.evidence_reviews where room_id=p_room and user_id=auth.uid()),'[]'::jsonb),
  'initial',(select choice from public.ballots where room_id=p_room and user_id=auth.uid() and phase='initial'),
  'final_decision',(select choice from public.ballots where room_id=p_room and user_id=auth.uid() and phase='final'),
  'reason',coalesce((select reason from public.ballots where room_id=p_room and user_id=auth.uid() and phase='final'),''),
  'final_count',(select count(*) from public.ballots where room_id=p_room and phase='final'),
  'responsible_count',case when r.stage='complete' then (select count(*) from public.ballots where room_id=p_room and phase='final' and choice='responsible') else null end,
  'messages',coalesce((select jsonb_agg(jsonb_build_object(
    'id',m.id,'sender_id',m.sender_id,'name',j.display_name,'body',m.body,'exhibit_id',m.exhibit_id,'system',false,
    'reply_to',m.reply_to,
    'reactions',coalesce((select jsonb_object_agg(x.kind,x.n) from (select kind,count(*) as n from public.message_reactions where message_id=m.id group by kind) x),'{}'::jsonb),
    'my_reaction',(select kind from public.message_reactions where message_id=m.id and user_id=auth.uid()))
   order by m.created_at,m.id)
   from (select * from public.messages where room_id=p_room order by created_at desc,id desc limit 250) m
   join public.room_members j on j.room_id=m.room_id and j.user_id=m.sender_id),'[]'::jsonb)
 ) into result;
 return result;
end; $$;

-- ---------------------------------------------------------------------------
-- Solo verdicts with a guess at the split and a Holdout result

drop function public.jury_solo_verdict(text,text,text,integer);
create function public.jury_solo_verdict(p_case text,p_choice text,p_reason text default '',p_reviewed integer default 0,
 p_guess integer default null,p_game jsonb default null)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
 v_user uuid:=auth.uid();
 v_today date:=(now() at time zone 'Asia/Kolkata')::date;
 v_existing text; c jsonb; v_release date; v_mini jsonb;
 v_mode text; v_title text; v_reviewed integer; v_points integer;
 v_split jsonb; v_yes integer; v_total integer; v_minority boolean;
 v_actual integer; v_bonus integer; v_guess jsonb;
 v_game jsonb; v_jurors integer; v_persuaded integer; v_right integer; v_tried integer; v_first text;
begin
 if v_user is null then raise exception 'Sign in to give a verdict.'; end if;
 perform public.jury_require_active();
 if p_choice is null or p_choice not in ('responsible','notResponsible') then raise exception 'Choose one verdict.'; end if;
 if p_guess is not null and p_guess not between 0 and 100 then raise exception 'Guess a share from 0 to 100.'; end if;
 perform pg_advisory_xact_lock(hashtextextended(v_user::text||p_case,0));
 select choice into v_existing from public.solo_verdicts where user_id=v_user and case_id=p_case;
 if v_existing is not null then
  return public.jury_case_split(p_case)||jsonb_build_object('points',0,'vote',v_existing,'already',true);
 end if;
 if p_case like 'mini:%' then
  v_mini:=public.jury_today_mini();
  if v_mini is null or 'mini:'||(v_mini->>'id')<>p_case then raise exception 'That mini case has closed. Try today’s.'; end if;
  v_mode:='mini'; v_title:=v_mini->>'title'; v_reviewed:=0; v_points:=15;
 else
  select payload,daily_release_date into c,v_release from public.cases where id=p_case;
  if c is null then raise exception 'Case not found.'; end if;
  if p_reason is null or length(btrim(p_reason)) not between 20 and 2000 then raise exception 'Explain your verdict in 20–2,000 characters.'; end if;
  v_reviewed:=least(greatest(coalesce(p_reviewed,0),0),jsonb_array_length(c->'evidence'));
  -- The weekly case earns its bonus for the whole week after release.
  v_mode:=case when v_release>v_today-7 then 'daily' else 'solo' end;
  v_title:=c->>'title';
  v_points:=20+v_reviewed*5+case when v_mode='daily' then 15 else 0 end;
 end if;
 insert into public.solo_verdicts(user_id,case_id,choice,payload) values(v_user,p_case,p_choice,'{}'::jsonb);
 v_split:=public.jury_case_split(p_case);
 v_yes:=(v_split->>'responsible')::integer;
 v_total:=v_yes+(v_split->>'not_responsible')::integer;
 v_minority:=case when p_choice='responsible' then v_yes*2<v_total else (v_total-v_yes)*2<v_total end;

 -- Read the room: the guess is scored against the share who gave the same
 -- verdict, this one included, once five have voted.
 if p_guess is not null then
  v_actual:=case when v_total=0 then 0 else
   round((case when p_choice='responsible' then v_yes else v_total-v_yes end)*100.0/v_total)::integer end;
  v_bonus:=case when v_total<5 then 0 when abs(p_guess-v_actual)<=5 then 10 when abs(p_guess-v_actual)<=15 then 5 else 0 end;
  v_guess:=jsonb_build_object('guess',p_guess,'actual',v_actual,'bonus',v_bonus,'scored',v_total>=5);
  v_points:=v_points+v_bonus;
 end if;

 -- A Holdout's result as the app reports it. It earns no points, so it is
 -- only tidied, never trusted for scoring.
 if jsonb_typeof(p_game)='object' and v_mode<>'mini' then
  v_jurors:=least(greatest(coalesce(substring(p_game->>'jurors' from '^\d{1,2}$')::integer,5),1),10);
  v_persuaded:=least(coalesce(substring(p_game->>'persuaded' from '^\d{1,2}$')::integer,0),v_jurors);
  v_right:=least(coalesce(substring(p_game->>'right' from '^\d{1,2}$')::integer,0),v_jurors);
  v_tried:=least(greatest(coalesce(substring(p_game->>'tried' from '^\d{1,2}$')::integer,0),v_right),v_jurors);
  v_first:=case when p_game->>'first' in ('responsible','notResponsible') then p_game->>'first' end;
  v_game:=jsonb_build_object('persuaded',v_persuaded,'jurors',v_jurors,'right',v_right,'tried',v_tried,
   'fair',coalesce(p_game->>'fair'='true',false),
   'stars',case when v_persuaded>=v_jurors then 3 when v_persuaded>=3 then 2 when v_persuaded>=1 then 1 else 0 end)
   ||case when v_first is null then '{}'::jsonb else jsonb_build_object('first',v_first) end;
 end if;

 update public.solo_verdicts set payload=jsonb_build_object(
  'room_id','solo:'||p_case,'case_id',p_case,'title',v_title,
  'outcome',case v_mode when 'mini' then 'Daily mini' when 'daily' then 'Weekly verdict' else 'Solo verdict' end,
  'reason',coalesce(btrim(p_reason),''),'points',v_points,'reviewed',v_reviewed,'citations',0,'date',now(),
  -- Ending a Holdout on the other verdict is a change of mind.
  'changed_mind',coalesce(v_first<>p_choice,false),'vote',p_choice,'minority',v_minority,'mode',v_mode)
  ||case when v_guess is null then '{}'::jsonb else jsonb_build_object('guess',v_guess) end
  ||case when v_game is null then '{}'::jsonb else jsonb_build_object('game',v_game) end
 where user_id=v_user and case_id=p_case;
 update public.profiles set points=points+v_points where id=v_user;
 return v_split||jsonb_build_object('points',v_points,'vote',p_choice,'already',false)
  ||case when v_guess is null then '{}'::jsonb else jsonb_build_object('guess',v_guess) end;
end; $$;

-- ---------------------------------------------------------------------------
-- Permissions

revoke all on function
 public.jury_send_message(uuid,text,text,uuid),public.jury_react(uuid,uuid,text),
 public.jury_solo_verdict(text,text,text,integer,integer,jsonb)
 from public,anon;
grant execute on function
 public.jury_send_message(uuid,text,text,uuid),public.jury_react(uuid,uuid,text),
 public.jury_solo_verdict(text,text,text,integer,integer,jsonb)
 to authenticated;
revoke all on function public.jury_release_weekly_case(),public.jury_case_stock_status() from public,anon,authenticated;
grant execute on function public.jury_release_weekly_case(),public.jury_case_stock_status() to service_role;

-- ---------------------------------------------------------------------------
-- The weekly job publishes from the stock: Monday 08:00 India time, retried
-- through Tuesday. The Gemini writer and its artwork job are retired; their
-- Edge Functions stay deployed for other uses.

do $$
begin
 if exists(select 1 from pg_namespace where nspname='cron') then
  perform cron.unschedule(jobid) from cron.job
   where jobname in ('livejury-daily-case','livejury-weekly-case','livejury-case-art');
  perform cron.schedule('livejury-weekly-case','30 2,4,6,8 * * 1,2','select public.jury_release_weekly_case()');
 end if;
end $$;

commit;
