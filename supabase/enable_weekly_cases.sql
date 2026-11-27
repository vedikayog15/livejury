-- Hosted setup: a new case every week, illustrated by generate-case-art.
-- Needs the Vault entries from enable_daily_cases.sql (daily_case_project_url,
-- daily_case_job_token). Safe to run again: it replaces its own jobs.
begin;

create extension if not exists pg_cron with schema pg_catalog;
create extension if not exists pg_net with schema extensions;

-- Retire the daily writer, and any earlier copy of these jobs.
select cron.unschedule(jobid) from cron.job
 where jobname in ('livejury-daily-case', 'livejury-weekly-case', 'livejury-case-art');

-- A new case each Monday. Supabase Cron uses UTC: these are 08:00, 10:00,
-- 12:00 and 14:00 India time on Monday, retried on Tuesday, and skipped as
-- soon as a case has gone out in the last seven days.
select cron.schedule('livejury-weekly-case', '30 2,4,6,8 * * 1,2', $job$
 select net.http_post(
  url := rtrim(project.decrypted_secret, '/') || '/functions/v1/generate-daily-case',
  headers := jsonb_build_object(
   'Content-Type', 'application/json',
   'x-livejury-job-token', token.decrypted_secret
  ),
  timeout_milliseconds := 145000
 )
 from vault.decrypted_secrets project cross join vault.decrypted_secrets token
 where project.name = 'daily_case_project_url' and token.name = 'daily_case_job_token'
  and not exists (
   select 1 from public.cases
   where daily_release_date > (now() at time zone 'Asia/Kolkata')::date - 7
  );
$job$);

-- Artwork, fifteen minutes after each writing slot, every day. It only calls
-- the function when a weekly case is still missing its illustration.
select cron.schedule('livejury-case-art', '45 2,4,6,8 * * *', $job$
 select net.http_post(
  url := rtrim(project.decrypted_secret, '/') || '/functions/v1/generate-case-art',
  headers := jsonb_build_object(
   'Content-Type', 'application/json',
   'x-livejury-job-token', token.decrypted_secret
  ),
  timeout_milliseconds := 145000
 )
 from vault.decrypted_secrets project cross join vault.decrypted_secrets token
 where project.name = 'daily_case_project_url' and token.name = 'daily_case_job_token'
  and exists (
   select 1 from public.cases
   where daily_release_date is not null and coalesce(payload->>'art_url', '') = ''
  );
$job$);

commit;
