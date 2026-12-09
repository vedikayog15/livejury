-- Removes the six shared test jurors (juror1..6@livejury.test) from the live
-- project, so only real players remain.
--
-- Run once in the Supabase dashboard SQL editor, which runs as a role with
-- access to the auth schema. Safe to re-run: it only ever matches these six
-- addresses.
--
-- Deleting the auth user cascades through public.profiles into room seats,
-- ballots, messages, reactions, solo verdicts, history and notifications.
-- Rooms they hosted are deleted with them.

begin;

-- 1. What will go. Check this list before the delete runs.
select u.email, p.display_name, u.last_sign_in_at
from auth.users u
left join public.profiles p on p.id = u.id
where u.email in (
  'juror1@livejury.test','juror2@livejury.test','juror3@livejury.test',
  'juror4@livejury.test','juror5@livejury.test','juror6@livejury.test'
);

-- 2. Deal with rooms they hosted. On the live project rooms.host_id and
--    case_history.room_id have no ON DELETE rule, so these rooms block the
--    account delete below.
create temp table test_ids on commit drop as
  select id from auth.users
  where email in (
    'juror1@livejury.test','juror2@livejury.test','juror3@livejury.test',
    'juror4@livejury.test','juror5@livejury.test','juror6@livejury.test'
  );

-- 2a. A room a real player sat in is kept, with that player as host, so
--     their case history survives.
update public.rooms r
set host_id = real.user_id
from (
  select distinct on (room_id) room_id, user_id
  from (
    select room_id, user_id from public.room_members
    union
    select room_id, user_id from public.case_history
  ) seen
  where user_id not in (select id from test_ids)
  order by room_id, user_id
) real
where real.room_id = r.id
  and r.host_id in (select id from test_ids);

-- 2b. Rooms only test accounts used are removed, their history first.
delete from public.case_history
where room_id in (
  select id from public.rooms where host_id in (select id from test_ids)
);
delete from public.rooms
where host_id in (select id from test_ids);

-- 3. Remove the accounts.
delete from auth.users
where email in (
  'juror1@livejury.test','juror2@livejury.test','juror3@livejury.test',
  'juror4@livejury.test','juror5@livejury.test','juror6@livejury.test'
);

commit;

-- 4. Verify. Expect zero test accounts, and every remaining player listed.
select count(*) filter (where email like '%@livejury.test') as test_accounts_left,
       count(*) as accounts_left
from auth.users;
