-- Engagement: juries of four to six, solo and daily verdicts with a shared
-- "how everyone voted" split, the daily mini case, friend leagues, the daily
-- email opt-in, and an in-app notice when a daily case is released.
--
-- Individual ballots stay private throughout: every new read path returns
-- aggregates only, and every write goes through a security-definer function.

begin;

-- ---------------------------------------------------------------------------
-- Juries of four to six. The host may open the case once four are seated;
-- discussion and the verdict wait for everyone actually in the room.

create or replace function public.jury_start_room(p_room uuid) returns void
language plpgsql security definer set search_path='' as $$
declare r public.rooms;
begin
 select * into r from public.rooms where id=p_room for update;
 if r.host_id is distinct from auth.uid() or not public.jury_is_member(p_room) then raise exception 'Only the host can open the case.'; end if;
 if r.stage<>'waiting' then raise exception 'The case is already open.'; end if;
 if (select count(*) from public.room_members where room_id=p_room)<4 then raise exception 'A jury needs at least four jurors.'; end if;
 update public.rooms set stage='briefing',updated_at=clock_timestamp() where id=p_room;
end; $$;

create or replace function public.jury_vote(p_room uuid,p_choice text,p_final boolean default false,p_reason text default '')
returns void language plpgsql security definer set search_path='' as $$
declare r public.rooms; c jsonb; v_phase text; v_total integer; v_members integer; v_yes integer; v_outcome text; m record; v_reviewed integer; v_citations integer; v_points integer; v_reason text; v_choice text; v_changed boolean; v_minority boolean; v_inserted integer;
begin
 select * into r from public.rooms where id=p_room for update;
 if not public.jury_is_member(p_room) then raise exception 'Only this room’s jurors can vote.'; end if;
 if p_choice is null or p_choice not in ('responsible','notResponsible') then raise exception 'Choose one verdict.'; end if;
 select payload into c from public.cases where id=r.case_id;
 if (select count(*) from public.evidence_reviews where room_id=p_room and user_id=auth.uid())<jsonb_array_length(c->'evidence') then raise exception 'Review every exhibit before voting.'; end if;
 v_phase:=case when p_final then 'final' else 'initial' end;
 if exists(select 1 from public.ballots where room_id=p_room and user_id=auth.uid() and phase=v_phase) then raise exception 'Your ballot is already sealed.'; end if;
 if p_final then
  if r.stage<>'finalVote' then raise exception 'Final voting is not open.'; end if;
  if p_reason is null or length(btrim(p_reason)) not between 20 and 2000 then raise exception 'Explain your verdict in 20–2,000 characters.'; end if;
 else
  if r.stage not in ('briefing','initialVote') then raise exception 'Initial voting is not open.'; end if;
 end if;
 insert into public.ballots(room_id,user_id,phase,choice,reason) values(p_room,auth.uid(),v_phase,p_choice,case when p_final then btrim(p_reason) else '' end);
 select count(*) into v_total from public.ballots where room_id=p_room and phase=v_phase;
 select count(*) into v_members from public.room_members where room_id=p_room;
 if not p_final then
  update public.rooms set stage=case when v_total>=v_members then 'deliberation' else 'initialVote' end,updated_at=clock_timestamp() where id=p_room;
 elsif v_total<v_members then
  update public.rooms set updated_at=clock_timestamp() where id=p_room;
 else
  select count(*) into v_yes from public.ballots where room_id=p_room and phase='final' and choice='responsible';
  v_outcome:=case when v_yes*2=v_total then 'Hung jury'
   when c->>'category'='Civil' then case when v_yes*2>v_total then 'Liable' else 'Not liable' end
   else case when v_yes*2>v_total then 'Guilty' else 'Not guilty' end end;
  update public.rooms set stage='complete',updated_at=clock_timestamp() where id=p_room;
  for m in select user_id from public.room_members where room_id=p_room order by user_id loop
   select count(*) into v_reviewed from public.evidence_reviews where room_id=p_room and user_id=m.user_id;
   select count(*) into v_citations from public.messages where room_id=p_room and sender_id=m.user_id and exhibit_id is not null;
   select reason,choice into v_reason,v_choice from public.ballots where room_id=p_room and user_id=m.user_id and phase='final';
   select a.choice<>b.choice into v_changed from public.ballots a join public.ballots b using(room_id,user_id) where a.room_id=p_room and a.user_id=m.user_id and a.phase='initial' and b.phase='final';
   v_minority:=case when v_yes*2=v_total then false
    when v_choice='responsible' then v_yes*2<v_total
    else (v_total-v_yes)*2<v_total end;
   v_points:=60+v_reviewed*10+case when v_citations>0 then 20 else 0 end;
   insert into public.case_history(room_id,user_id,payload) values(p_room,m.user_id,jsonb_build_object(
    'room_id',p_room,'case_id',r.case_id,'title',c->>'title','outcome',v_outcome,'reason',v_reason,'points',v_points,
    'reviewed',v_reviewed,'citations',v_citations,'date',now(),'changed_mind',coalesce(v_changed,false),
    'vote',v_choice,'minority',v_minority,'mode','room')) on conflict do nothing;
   get diagnostics v_inserted=row_count;
   if v_inserted=1 then
    update public.profiles set points=points+v_points where id=m.user_id;
    insert into public.notifications(user_id,title,body) select id,'Case closed · '||(c->>'title'),'Your reasoning has been saved. You earned '||v_points||' participation points.' from public.profiles where id=m.user_id and notifications;
   end if;
  end loop;
 end if;
end; $$;

-- ---------------------------------------------------------------------------
-- The daily mini case: a small library, one case a day for everyone, chosen
-- by days since 2026-01-01 in India time, in id order. The client library in
-- lib/core/data/mini_cases.dart uses the same rule.

create table public.mini_cases (
 id text primary key,
 payload jsonb not null check(jsonb_typeof(payload)='object')
);
alter table public.mini_cases enable row level security;
revoke all on public.mini_cases from anon,authenticated;

create function public.jury_today_mini() returns jsonb
language sql stable security definer set search_path='' as $$
 select m.payload from (
  select payload, row_number() over (order by id)-1 as i, count(*) over () as n from public.mini_cases
 ) m
 where m.i=(((now() at time zone 'Asia/Kolkata')::date - date '2026-01-01') % m.n + m.n) % m.n;
$$;

-- ---------------------------------------------------------------------------
-- Solo verdicts: any case alone, the day's case, or the day's mini. One
-- verdict per juror per case. Points reward reading, never agreement.

create table public.solo_verdicts (
 user_id uuid not null references public.profiles(id) on delete cascade,
 case_id text not null check(case_id ~ '^[a-z0-9:-]{1,80}$'),
 choice text not null check(choice in ('responsible','notResponsible')),
 payload jsonb not null,
 created_at timestamptz not null default now(),
 primary key(user_id,case_id)
);
create index solo_verdicts_case_idx on public.solo_verdicts(case_id,choice);
alter table public.solo_verdicts enable row level security;
revoke all on public.solo_verdicts from anon,authenticated;

-- How everyone voted: solo verdicts plus final ballots of completed rooms.
create function public.jury_case_split(p_case text) returns jsonb
language sql stable security definer set search_path='' as $$
 with votes as (
  select choice from public.solo_verdicts where case_id=p_case
  union all
  select b.choice from public.ballots b join public.rooms r on r.id=b.room_id
   where r.case_id=p_case and r.stage='complete' and b.phase='final'
 )
 select jsonb_build_object(
  'responsible',count(*) filter (where choice='responsible'),
  'not_responsible',count(*) filter (where choice='notResponsible')
 ) from votes;
$$;

create function public.jury_solo_verdict(p_case text,p_choice text,p_reason text default '',p_reviewed integer default 0)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
 v_user uuid:=auth.uid();
 v_today date:=(now() at time zone 'Asia/Kolkata')::date;
 v_existing text; c jsonb; v_release date; v_mini jsonb;
 v_mode text; v_title text; v_reviewed integer; v_points integer;
 v_split jsonb; v_yes integer; v_total integer; v_minority boolean;
begin
 if v_user is null then raise exception 'Sign in to give a verdict.'; end if;
 perform public.jury_require_active();
 if p_choice is null or p_choice not in ('responsible','notResponsible') then raise exception 'Choose one verdict.'; end if;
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
  v_mode:=case when v_release=v_today then 'daily' else 'solo' end;
  v_title:=c->>'title';
  v_points:=20+v_reviewed*5+case when v_mode='daily' then 15 else 0 end;
 end if;
 insert into public.solo_verdicts(user_id,case_id,choice,payload) values(v_user,p_case,p_choice,'{}'::jsonb);
 v_split:=public.jury_case_split(p_case);
 v_yes:=(v_split->>'responsible')::integer;
 v_total:=v_yes+(v_split->>'not_responsible')::integer;
 v_minority:=case when p_choice='responsible' then v_yes*2<v_total else (v_total-v_yes)*2<v_total end;
 update public.solo_verdicts set payload=jsonb_build_object(
  'room_id','solo:'||p_case,'case_id',p_case,'title',v_title,
  'outcome',case v_mode when 'mini' then 'Daily mini' when 'daily' then 'Daily verdict' else 'Solo verdict' end,
  'reason',coalesce(btrim(p_reason),''),'points',v_points,'reviewed',v_reviewed,'citations',0,'date',now(),
  'changed_mind',false,'vote',p_choice,'minority',v_minority,'mode',v_mode)
 where user_id=v_user and case_id=p_case;
 update public.profiles set points=points+v_points where id=v_user;
 return v_split||jsonb_build_object('points',v_points,'vote',p_choice,'already',false);
end; $$;

-- ---------------------------------------------------------------------------
-- Friend leagues: a name and a six-character code. Standings show points
-- from the last seven days, so a new member can catch up.

create table public.leagues (
 id uuid primary key default gen_random_uuid(),
 code text not null unique check(code ~ '^[A-Z0-9]{6}$'),
 name text not null check(length(btrim(name)) between 2 and 40),
 owner_id uuid references public.profiles(id) on delete set null,
 created_at timestamptz not null default now()
);
create table public.league_members (
 league_id uuid not null references public.leagues(id) on delete cascade,
 user_id uuid not null references public.profiles(id) on delete cascade,
 joined_at timestamptz not null default now(),
 primary key(league_id,user_id)
);
create index league_members_user_idx on public.league_members(user_id);
alter table public.leagues enable row level security;
alter table public.league_members enable row level security;
revoke all on public.leagues,public.league_members from anon,authenticated;

create function public.jury_create_league(p_name text) returns text
language plpgsql security definer set search_path='' as $$
declare v_user uuid:=auth.uid(); v_code text; v_id uuid;
begin
 if v_user is null then raise exception 'Sign in to create a league.'; end if;
 perform public.jury_require_active();
 if p_name is null or length(btrim(p_name)) not between 2 and 40 then raise exception 'Name your league in 2–40 characters.'; end if;
 if (select count(*) from public.league_members where user_id=v_user)>=10 then raise exception 'You can be in up to ten leagues.'; end if;
 loop
  v_code:=upper(substr(replace(gen_random_uuid()::text,'-',''),1,6));
  begin
   insert into public.leagues(code,name,owner_id) values(v_code,btrim(p_name),v_user) returning id into v_id;
   exit;
  exception when unique_violation then null;
  end;
 end loop;
 insert into public.league_members(league_id,user_id) values(v_id,v_user);
 return v_code;
end; $$;

create function public.jury_join_league(p_code text) returns void
language plpgsql security definer set search_path='' as $$
declare v_user uuid:=auth.uid(); v_code text:=upper(btrim(coalesce(p_code,''))); v_id uuid;
begin
 if v_user is null then raise exception 'Sign in to join a league.'; end if;
 perform public.jury_require_active();
 if v_code !~ '^[A-Z0-9]{6}$' then raise exception 'Enter the six-character league code.'; end if;
 select id into v_id from public.leagues where code=v_code for update;
 if v_id is null then raise exception 'League not found. Check the code and try again.'; end if;
 if exists(select 1 from public.league_members where league_id=v_id and user_id=v_user) then return; end if;
 if (select count(*) from public.league_members where user_id=v_user)>=10 then raise exception 'You can be in up to ten leagues.'; end if;
 if (select count(*) from public.league_members where league_id=v_id)>=50 then raise exception 'This league is full.'; end if;
 insert into public.league_members(league_id,user_id) values(v_id,v_user);
end; $$;

create function public.jury_leave_league(p_league uuid) returns void
language plpgsql security definer set search_path='' as $$
begin
 delete from public.league_members where league_id=p_league and user_id=auth.uid();
 delete from public.leagues l where l.id=p_league and not exists(select 1 from public.league_members m where m.league_id=l.id);
end; $$;

create function public.jury_my_leagues() returns jsonb
language sql stable security definer set search_path='' as $$
 with mine as (
  select l.* from public.leagues l join public.league_members m on m.league_id=l.id where m.user_id=auth.uid()
 ),
 recent as (
  select user_id,(payload->>'points')::integer as points from public.case_history where created_at>now()-interval '7 days'
  union all
  select user_id,(payload->>'points')::integer from public.solo_verdicts where created_at>now()-interval '7 days'
 )
 select coalesce(jsonb_agg(jsonb_build_object(
  'id',l.id,'name',l.name,'code',l.code,
  'standings',(
   select coalesce(jsonb_agg(s order by (s->>'week_points')::integer desc,(s->>'total_points')::integer desc),'[]'::jsonb) from (
    select jsonb_build_object(
     'name',p.display_name,
     'week_points',coalesce((select sum(points) from recent where recent.user_id=p.id),0),
     'total_points',p.points,
     'is_you',p.id=auth.uid()) as s
    from public.league_members lm join public.profiles p on p.id=lm.user_id where lm.league_id=l.id
   ) rows)
 ) order by l.created_at),'[]'::jsonb) from mine l;
$$;

-- ---------------------------------------------------------------------------
-- Player snapshot and rankings include solo verdicts and the email opt-in.

alter table public.profiles
 add column if not exists email_digest boolean not null default false,
 add column if not exists digest_token uuid not null default gen_random_uuid();
revoke update on public.profiles from authenticated;
grant update(display_name,haptics,notifications,email_digest) on public.profiles to authenticated;

create or replace function public.jury_player_snapshot() returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare p public.profiles; v_room uuid;
begin
 if auth.uid() is null then raise exception 'Please sign in again.'; end if;
 select * into strict p from public.profiles where id=auth.uid();
 select r.id into v_room from public.rooms r join public.room_members m on m.room_id=r.id where m.user_id=p.id and r.stage<>'cancelled' order by (r.stage<>'complete') desc,r.created_at desc limit 1;
 return jsonb_build_object('id',p.id,'name',p.display_name,'haptics',p.haptics,'notifications',p.notifications,
 'email_digest',p.email_digest,'is_admin',p.is_admin,'suspended',p.suspended,
 'history',coalesce((select jsonb_agg(payload order by created_at desc) from (
   select payload,created_at from public.case_history where user_id=p.id
   union all
   select payload,created_at from public.solo_verdicts where user_id=p.id) h),'[]'::jsonb),
 'notices',coalesce((select jsonb_agg(jsonb_build_object('id',id,'title',title,'body',body,'read',read) order by created_at desc) from public.notifications where user_id=p.id),'[]'::jsonb),
 'round',case when v_room is not null then public.jury_room_snapshot(v_room) else null end);
end; $$;

create or replace function public.jury_rankings() returns table(name text,points integer,cases integer)
language sql stable security definer set search_path='' as $$
 select p.display_name,p.points,
  ((select count(*) from public.case_history h where h.user_id=p.id)+(select count(*) from public.solo_verdicts s where s.user_id=p.id))::integer
 from public.profiles p where auth.uid() is not null order by p.points desc,p.created_at limit 50;
$$;

-- ---------------------------------------------------------------------------
-- The daily email. Recipients are read only by the server-side sender; the
-- unsubscribe link works without signing in, by its private token.

create function public.jury_unsubscribe_digest(p_token uuid) returns boolean
language plpgsql security definer set search_path='' as $$
begin
 update public.profiles set email_digest=false where digest_token=p_token;
 return found;
end; $$;

create function public.jury_digest_recipients() returns table(email text,name text,token uuid)
language sql stable security definer set search_path='' as $$
 select u.email::text,p.display_name,p.digest_token from public.profiles p join auth.users u on u.id=p.id
 where p.email_digest and not p.suspended and u.email is not null and u.email_confirmed_at is not null;
$$;

-- One email per day at most, however often the scheduler calls: the sender
-- claims the day first, and releases the claim if sending fails.
create table public.digest_log (
 day date primary key,
 sent integer,
 created_at timestamptz not null default now()
);
alter table public.digest_log enable row level security;
revoke all on public.digest_log from anon,authenticated;

create function public.jury_digest_plan() returns jsonb
language plpgsql security definer set search_path='' as $$
declare v_day date:=(now() at time zone 'Asia/Kolkata')::date; v_case jsonb; v_claimed boolean;
begin
 select payload into v_case from public.cases where daily_release_date=v_day;
 if v_case is null then return jsonb_build_object('day',v_day,'claimed',false,'reason','no_case_today'); end if;
 insert into public.digest_log(day) values(v_day) on conflict do nothing;
 get diagnostics v_claimed=row_count;
 if not v_claimed then return jsonb_build_object('day',v_day,'claimed',false,'reason','already_sent'); end if;
 return jsonb_build_object('day',v_day,'claimed',true,'case',v_case,'mini',public.jury_today_mini(),
  'recipients',coalesce((select jsonb_agg(jsonb_build_object('email',email,'name',name,'token',token)) from public.jury_digest_recipients()),'[]'::jsonb));
end; $$;

create function public.jury_digest_done(p_day date,p_sent integer) returns void
language sql security definer set search_path='' as $$
 update public.digest_log set sent=p_sent where day=p_day;
$$;

create function public.jury_digest_release(p_day date) returns void
language sql security definer set search_path='' as $$
 delete from public.digest_log where day=p_day and sent is null;
$$;

-- ---------------------------------------------------------------------------
-- An in-app notice when a daily case is released.

create function public.jury_announce_daily_case() returns trigger
language plpgsql security definer set search_path='' as $$
begin
 if new.daily_release_date is not null then
  insert into public.notifications(user_id,title,body)
  select id,'Today’s case is live','“'||(new.payload->>'title')||'”. Give your verdict today to keep your streak.'
  from public.profiles where notifications and not suspended;
 end if;
 return new;
end; $$;
create trigger cases_announce_daily after insert on public.cases
 for each row execute function public.jury_announce_daily_case();

-- ---------------------------------------------------------------------------

revoke all on function
 public.jury_today_mini(),public.jury_case_split(text),public.jury_solo_verdict(text,text,text,integer),
 public.jury_create_league(text),public.jury_join_league(text),public.jury_leave_league(uuid),public.jury_my_leagues(),
 public.jury_unsubscribe_digest(uuid),public.jury_digest_recipients(),public.jury_announce_daily_case()
 from public,anon;
grant execute on function
 public.jury_today_mini(),public.jury_case_split(text),public.jury_solo_verdict(text,text,text,integer),
 public.jury_create_league(text),public.jury_join_league(text),public.jury_leave_league(uuid),public.jury_my_leagues()
 to authenticated;
grant execute on function public.jury_unsubscribe_digest(uuid) to anon,authenticated;
revoke all on function public.jury_digest_plan(),public.jury_digest_done(date,integer),public.jury_digest_release(date) from public,anon,authenticated;
revoke all on function public.jury_digest_recipients() from authenticated;
grant execute on function public.jury_digest_recipients(),public.jury_today_mini(),
 public.jury_digest_plan(),public.jury_digest_done(date,integer),public.jury_digest_release(date) to service_role;

commit;
