-- Hosted setup for the daily email. Needs the same Vault entries as
-- enable_daily_cases.sql (daily_case_project_url, daily_case_job_token), and
-- RESEND_API_KEY plus DIGEST_FROM in Edge Function Secrets.
begin;

create extension if not exists pg_cron with schema pg_catalog;
create extension if not exists pg_net with schema extensions;

-- Supabase Cron uses UTC. Try at 09:00, 11:00, 13:00 and 15:00 India time,
-- after each daily-case attempt. The function sends at most once a day and
-- only once today's case is out.
select cron.schedule('livejury-daily-digest', '30 3,5,7,9 * * *', $job$
 select net.http_post(
  url := rtrim(project.decrypted_secret, '/') || '/functions/v1/send-daily-digest',
  headers := jsonb_build_object(
   'Content-Type', 'application/json',
   'x-livejury-job-token', token.decrypted_secret
  ),
  timeout_milliseconds := 60000
 )
 from vault.decrypted_secrets project cross join vault.decrypted_secrets token
 where project.name = 'daily_case_project_url' and token.name = 'daily_case_job_token';
$job$);

commit;
