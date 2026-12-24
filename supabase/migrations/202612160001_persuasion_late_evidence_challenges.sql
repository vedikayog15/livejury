-- Persuasion credit, late evidence for the weekly case, and friend challenges.
--
-- Persuasion: when a live room closes, each juror is credited with the jurors
-- who came round to their verdict after engaging with their arguments (a
-- reaction of agree or good point, or a reply), and with the nods their
-- messages received. Counts only: who changed their vote stays private.
--
-- Late evidence: a weekly case goes live with its last exhibit held back for
-- three days. Players who gave an early verdict can revisit it once the
-- exhibit arrives, for a small bonus, and are told when it does. Live rooms
-- always see the full file.
--
-- Challenges: a player who gave a solo verdict can send a link. A friend who
-- answers sees both verdicts side by side, and the challenger is told.

begin;

-- ---------------------------------------------------------------------------
-- Persuasion credit in live rooms

create or replace function public.jury_vote(p_room uuid,p_choice text,p_final boolean default false,p_reason text default '')
returns void language plpgsql security definer set search_path='' as $$
declare r public.rooms; c jsonb; v_phase text; v_total integer; v_members integer; v_yes integer; v_outcome text; m record; v_reviewed integer; v_citations integer; v_points integer; v_reason text; v_choice text; v_changed boolean; v_minority boolean; v_inserted integer; v_swayed integer; v_nods integer;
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
   -- Jurors who started on the other side, ended on this juror's, and
   -- engaged with this juror's arguments along the way.
   select count(*) into v_swayed from public.room_members x
    join public.ballots xi on xi.room_id=p_room and xi.user_id=x.user_id and xi.phase='initial'
    join public.ballots xf on xf.room_id=p_room and xf.user_id=x.user_id and xf.phase='final'
    where x.room_id=p_room and x.user_id<>m.user_id and xi.choice<>v_choice and xf.choice=v_choice
     and (exists(select 1 from public.message_reactions mr join public.messages mm on mm.id=mr.message_id
           where mm.room_id=p_room and mm.sender_id=m.user_id and mr.user_id=x.user_id and mr.kind in ('agree','point'))
      or exists(select 1 from public.messages rm join public.messages mm on mm.id=rm.reply_to
           where rm.room_id=p_room and rm.sender_id=x.user_id and mm.sender_id=m.user_id));
   select count(*) into v_nods from public.message_reactions mr join public.messages mm on mm.id=mr.message_id
    where mm.room_id=p_room and mm.sender_id=m.user_id and mr.user_id<>m.user_id and mr.kind in ('agree','point');
   v_points:=60+v_reviewed*10+case when v_citations>0 then 20 else 0 end+least(v_swayed,3)*15+least(v_nods,5)*2;
   insert into public.case_history(room_id,user_id,payload) values(p_room,m.user_id,jsonb_build_object(
    'room_id',p_room,'case_id',r.case_id,'title',c->>'title','outcome',v_outcome,'reason',v_reason,'points',v_points,
    'reviewed',v_reviewed,'citations',v_citations,'date',now(),'changed_mind',coalesce(v_changed,false),
    'vote',v_choice,'minority',v_minority,'mode','room','swayed',v_swayed,'nods',v_nods)) on conflict do nothing;
   get diagnostics v_inserted=row_count;
   if v_inserted=1 then
    update public.profiles set points=points+v_points where id=m.user_id;
    insert into public.notifications(user_id,title,body) select id,'Case closed · '||(c->>'title'),
     case when v_swayed=1 then 'You brought a juror round to your view. '
          when v_swayed>1 then 'You brought '||v_swayed||' jurors round to your view. ' else '' end
     ||'Your reasoning has been saved. You earned '||v_points||' points.'
     from public.profiles where id=m.user_id and notifications;
   end if;
  end loop;
 end if;
end; $$;

-- ---------------------------------------------------------------------------
-- Late evidence for the weekly case

-- Every weekly case is published with its last exhibit arriving on day three,
-- unless its payload already says otherwise ("drops": {} turns it off).
create function public.jury_stage_weekly_evidence() returns trigger
language plpgsql security definer set search_path='' as $$
declare v_n integer;
begin
 if new.daily_release_date is not null and not (new.payload ? 'drops') then
  v_n:=coalesce(jsonb_array_length(case when jsonb_typeof(new.payload->'evidence')='array' then new.payload->'evidence' end),0);
  if v_n>=3 and coalesce(new.payload->'evidence'->(v_n-1)->>'id','')<>'' then
   new.payload:=new.payload||jsonb_build_object('drops',jsonb_build_object(new.payload->'evidence'->(v_n-1)->>'id',3));
  end if;
 end if;
 return new;
end; $$;
create trigger cases_stage_weekly before insert on public.cases
 for each row execute function public.jury_stage_weekly_evidence();

-- The day a case's last held-back exhibit arrives, or null when nothing is held.
create function public.jury_case_complete_on(p_case text) returns date
language sql stable security definer set search_path='' as $$
 select c.daily_release_date+max((d.value)::integer)
 from public.cases c, jsonb_each_text(case when jsonb_typeof(c.payload->'drops')='object' then c.payload->'drops' else '{}'::jsonb end) d
 where c.id=p_case and c.daily_release_date is not null and d.value ~ '^\d{1,2}$'
 group by c.daily_release_date;
$$;

-- A Holdout result as the app reports it, tidied. It never earns points.
create function public.jury_tidy_game(p_game jsonb) returns jsonb
language plpgsql immutable set search_path='' as $$
declare v_jurors integer; v_persuaded integer; v_right integer; v_tried integer; v_first text;
begin
 if jsonb_typeof(p_game) is distinct from 'object' then return null; end if;
 v_jurors:=least(greatest(coalesce(substring(p_game->>'jurors' from '^\d{1,2}$')::integer,5),1),10);
 v_persuaded:=least(coalesce(substring(p_game->>'persuaded' from '^\d{1,2}$')::integer,0),v_jurors);
 v_right:=least(coalesce(substring(p_game->>'right' from '^\d{1,2}$')::integer,0),v_jurors);
 v_tried:=least(greatest(coalesce(substring(p_game->>'tried' from '^\d{1,2}$')::integer,0),v_right),v_jurors);
 v_first:=case when p_game->>'first' in ('responsible','notResponsible') then p_game->>'first' end;
 return jsonb_build_object('persuaded',v_persuaded,'jurors',v_jurors,'right',v_right,'tried',v_tried,
  'fair',coalesce(p_game->>'fair'='true',false),
  'stars',case when v_persuaded>=v_jurors then 3 when v_persuaded>=3 then 2 when v_persuaded>=1 then 1 else 0 end)
  ||case when v_first is null then '{}'::jsonb else jsonb_build_object('first',v_first) end;
end; $$;

-- Revisit an early verdict once the late evidence is in, during the case's
-- week. Once per case, for 10 points whether or not the verdict changes.
create function public.jury_revisit_verdict(p_case text,p_choice text,p_reason text,p_reviewed integer default 0,p_game jsonb default null)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
 v_user uuid:=auth.uid();
 v_today date:=(now() at time zone 'Asia/Kolkata')::date;
 sv public.solo_verdicts; c jsonb; v_release date; v_complete date;
 v_split jsonb; v_yes integer; v_total integer; v_minority boolean; v_game jsonb; v_reviewed integer;
begin
 if v_user is null then raise exception 'Sign in to give a verdict.'; end if;
 perform public.jury_require_active();
 if p_choice is null or p_choice not in ('responsible','notResponsible') then raise exception 'Choose one verdict.'; end if;
 if p_reason is null or length(btrim(p_reason)) not between 20 and 2000 then raise exception 'Explain your verdict in 20–2,000 characters.'; end if;
 perform pg_advisory_xact_lock(hashtextextended(v_user::text||p_case,0));
 select * into sv from public.solo_verdicts where user_id=v_user and case_id=p_case for update;
 if sv.user_id is null then raise exception 'Give your verdict first.'; end if;
 if sv.payload ? 'revisit' then raise exception 'You have already revisited this verdict.'; end if;
 select payload,daily_release_date into c,v_release from public.cases where id=p_case;
 v_complete:=public.jury_case_complete_on(p_case);
 if v_complete is null then raise exception 'This case has no late evidence.'; end if;
 if v_today<v_complete then raise exception 'The late evidence has not arrived yet.'; end if;
 if v_today>v_release+6 then raise exception 'This case’s week has ended.'; end if;
 if (sv.created_at at time zone 'Asia/Kolkata')::date>=v_complete then raise exception 'Your verdict already had every exhibit.'; end if;
 v_reviewed:=greatest(coalesce((sv.payload->>'reviewed')::integer,0),
  least(greatest(coalesce(p_reviewed,0),0),jsonb_array_length(c->'evidence')));
 v_game:=public.jury_tidy_game(p_game);
 update public.solo_verdicts set choice=p_choice where user_id=v_user and case_id=p_case;
 v_split:=public.jury_case_split(p_case);
 v_yes:=(v_split->>'responsible')::integer;
 v_total:=v_yes+(v_split->>'not_responsible')::integer;
 v_minority:=case when p_choice='responsible' then v_yes*2<v_total else (v_total-v_yes)*2<v_total end;
 update public.solo_verdicts set payload=payload||jsonb_build_object(
  'vote',p_choice,'reason',btrim(p_reason),'reviewed',v_reviewed,'minority',v_minority,
  'points',coalesce((payload->>'points')::integer,0)+10,
  'changed_mind',coalesce((payload->>'changed_mind')::boolean,false) or sv.choice<>p_choice,
  'revisit',jsonb_build_object('first',sv.choice,'date',now(),'changed',sv.choice<>p_choice))
  ||case when v_game is null then '{}'::jsonb else jsonb_build_object('game',v_game) end
 where user_id=v_user and case_id=p_case;
 update public.profiles set points=points+10 where id=v_user;
 return v_split||jsonb_build_object('points',10,'vote',p_choice,'already',false,'revisited',true);
end; $$;

-- Tells players who gave an early verdict that the late evidence is in. Run
-- by the scheduler; safe to call any number of times.
create table public.late_evidence_log (
 case_id text primary key references public.cases(id) on delete cascade,
 notified integer not null default 0,
 created_at timestamptz not null default now()
);
alter table public.late_evidence_log enable row level security;
revoke all on public.late_evidence_log from anon,authenticated;

create function public.jury_announce_late_evidence() returns integer
language plpgsql security definer set search_path='' as $$
declare
 v_today date:=(now() at time zone 'Asia/Kolkata')::date;
 k record; v_n integer; v_total integer:=0; v_exhibit text;
begin
 for k in select c.id,c.payload,c.daily_release_date,public.jury_case_complete_on(c.id) as complete_on
  from public.cases c
  where c.daily_release_date is not null and c.daily_release_date>v_today-7
   and not exists(select 1 from public.late_evidence_log l where l.case_id=c.id)
 loop
  continue when k.complete_on is null or k.complete_on>v_today;
  select e->>'title' into v_exhibit from jsonb_array_elements(k.payload->'evidence') e
   where k.payload->'drops' ? (e->>'id') order by (k.payload->'drops'->>(e->>'id'))::integer desc limit 1;
  insert into public.notifications(user_id,title,body)
   select p.id,'New evidence · '||(k.payload->>'title'),
    '“'||coalesce(v_exhibit,'A new exhibit')||'” has just been added to the case file. Revisit your verdict this week for +10 points.'
   from public.solo_verdicts sv join public.profiles p on p.id=sv.user_id
   where sv.case_id=k.id and (sv.created_at at time zone 'Asia/Kolkata')::date<k.complete_on
    and not (sv.payload ? 'revisit') and p.notifications and not p.suspended;
  get diagnostics v_n=row_count;
  insert into public.late_evidence_log(case_id,notified) values(k.id,v_n);
  v_total:=v_total+v_n;
 end loop;
 return v_total;
end; $$;

-- ---------------------------------------------------------------------------
-- Friend challenges

create table public.challenges (
 code text primary key check(code ~ '^[A-Z0-9]{8}$'),
 user_id uuid not null references public.profiles(id) on delete cascade,
 case_id text not null check(case_id ~ '^[a-z0-9:-]{1,80}$'),
 created_at timestamptz not null default now(),
 unique(user_id,case_id)
);
create table public.challenge_answers (
 code text not null references public.challenges(code) on delete cascade,
 user_id uuid not null references public.profiles(id) on delete cascade,
 created_at timestamptz not null default now(),
 primary key(code,user_id)
);
alter table public.challenges enable row level security;
alter table public.challenge_answers enable row level security;
revoke all on public.challenges,public.challenge_answers from anon,authenticated;

-- The title and category of a case or mini, by its key.
create function public.jury_case_label(p_case text) returns jsonb
language sql stable security definer set search_path='' as $$
 select case when p_case like 'mini:%' then
  (select jsonb_build_object('title',payload->>'title','category',payload->>'category')
   from public.mini_cases where id=substr(p_case,6))
 else
  (select jsonb_build_object('title',payload->>'title','category',payload->>'category')
   from public.cases where id=p_case)
 end;
$$;

create function public.jury_create_challenge(p_case text) returns text
language plpgsql security definer set search_path='' as $$
declare v_user uuid:=auth.uid(); v_code text;
begin
 if v_user is null then raise exception 'Sign in to challenge a friend.'; end if;
 perform public.jury_require_active();
 if not exists(select 1 from public.solo_verdicts where user_id=v_user and case_id=p_case) then
  raise exception 'Give your verdict before you challenge anyone.';
 end if;
 select code into v_code from public.challenges where user_id=v_user and case_id=p_case;
 if v_code is not null then return v_code; end if;
 loop
  v_code:=upper(substr(replace(gen_random_uuid()::text,'-',''),1,8));
  begin
   insert into public.challenges(code,user_id,case_id) values(v_code,v_user,p_case);
   return v_code;
  exception when unique_violation then
   -- Either the code was taken or a second tap created it first.
   select code into v_code from public.challenges where user_id=v_user and case_id=p_case;
   if v_code is not null then return v_code; end if;
  end;
 end loop;
end; $$;

-- What a challenge link shows. Anyone with the code sees who sent it and the
-- case. Verdicts appear only to the sender and to jurors who have given their
-- own verdict on the case, so nobody sees the challenger's call first.
create function public.jury_challenge(p_code text) returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare ch public.challenges; v_label jsonb; v_mine text; v_theirs text; v_open boolean;
begin
 select * into ch from public.challenges where code=upper(btrim(coalesce(p_code,'')));
 if ch.code is null then return null; end if;
 v_label:=public.jury_case_label(ch.case_id);
 if v_label is null then return null; end if;
 v_open:=case when ch.case_id like 'mini:%' then
  exists(select 1 from public.mini_cases where id=substr(ch.case_id,6) and released_on=(now() at time zone 'Asia/Kolkata')::date)
  else true end;
 if auth.uid() is not null then
  select choice into v_mine from public.solo_verdicts where user_id=auth.uid() and case_id=ch.case_id;
  if v_mine is not null or ch.user_id=auth.uid() then
   select choice into v_theirs from public.solo_verdicts where user_id=ch.user_id and case_id=ch.case_id;
  end if;
 end if;
 return jsonb_build_object('code',ch.code,'case_id',ch.case_id,'title',v_label->>'title','category',v_label->>'category',
  'from',(select display_name from public.profiles where id=ch.user_id),
  'is_mine',ch.user_id=auth.uid(),'open',v_open,'their_vote',v_theirs,'my_vote',v_mine,
  'answers',case when ch.user_id=auth.uid() then (select count(*) from public.challenge_answers a where a.code=ch.code) end);
end; $$;

-- Records that the caller answered a challenge, once, and tells the sender.
create function public.jury_answer_challenge(p_code text) returns jsonb
language plpgsql security definer set search_path='' as $$
declare v_user uuid:=auth.uid(); ch public.challenges; v_mine text; v_theirs text; v_label jsonb; v_n integer; v_name text;
begin
 if v_user is null then raise exception 'Sign in to answer a challenge.'; end if;
 select * into ch from public.challenges where code=upper(btrim(coalesce(p_code,'')));
 if ch.code is null then raise exception 'That challenge was not found.'; end if;
 if ch.user_id=v_user then return public.jury_challenge(ch.code); end if;
 select choice into v_mine from public.solo_verdicts where user_id=v_user and case_id=ch.case_id;
 if v_mine is null then raise exception 'Give your verdict to answer the challenge.'; end if;
 insert into public.challenge_answers(code,user_id) values(ch.code,v_user) on conflict do nothing;
 get diagnostics v_n=row_count;
 if v_n=1 then
  select choice into v_theirs from public.solo_verdicts where user_id=ch.user_id and case_id=ch.case_id;
  v_label:=public.jury_case_label(ch.case_id);
  select display_name into v_name from public.profiles where id=v_user;
  insert into public.notifications(user_id,title,body)
   select p.id,'Challenge answered · '||(v_label->>'title'),
    v_name||' said '||public.jury_verdict_word(v_label->>'category',v_mine)||'. You said '
    ||public.jury_verdict_word(v_label->>'category',v_theirs)||'.'
    ||case when v_mine=v_theirs then ' Great minds.' else ' A difference of opinion.' end
   from public.profiles p where p.id=ch.user_id and p.notifications and not p.suspended;
 end if;
 return public.jury_challenge(ch.code);
end; $$;

create function public.jury_verdict_word(p_category text,p_choice text) returns text
language sql immutable set search_path='' as $$
 select case when p_category='Civil' then case when p_choice='responsible' then 'Liable' else 'Not liable' end
  else case when p_choice='responsible' then 'Guilty' else 'Not guilty' end end;
$$;

-- ---------------------------------------------------------------------------
-- Permissions

revoke all on function
 public.jury_stage_weekly_evidence(),public.jury_case_complete_on(text),public.jury_tidy_game(jsonb),
 public.jury_revisit_verdict(text,text,text,integer,jsonb),public.jury_announce_late_evidence(),
 public.jury_case_label(text),public.jury_create_challenge(text),public.jury_challenge(text),
 public.jury_answer_challenge(text),public.jury_verdict_word(text,text)
 from public,anon,authenticated;
grant execute on function
 public.jury_revisit_verdict(text,text,text,integer,jsonb),public.jury_create_challenge(text),
 public.jury_answer_challenge(text)
 to authenticated;
-- A challenge link is read before signing in, to say who sent it.
grant execute on function public.jury_challenge(text) to anon,authenticated;
grant execute on function public.jury_announce_late_evidence() to service_role;

-- ---------------------------------------------------------------------------
-- The scheduler announces late evidence each morning, just after the weekly
-- release window opens: 08:05 India time, retried through the morning.

do $$
begin
 if exists(select 1 from pg_namespace where nspname='cron') then
  perform cron.unschedule(jobid) from cron.job where jobname='livejury-late-evidence';
  perform cron.schedule('livejury-late-evidence','35 2,4,6,8 * * *','select public.jury_announce_late_evidence()');
 end if;
end $$;

commit;
