-- Hosted setup. Add daily_case_project_url and daily_case_job_token in Vault first.
begin;

create extension if not exists pg_cron with schema pg_catalog;
create extension if not exists pg_net with schema extensions;

do $$
begin
 if not exists(select 1 from vault.decrypted_secrets where name = 'daily_case_project_url' and decrypted_secret like 'https://%') or
    not exists(select 1 from vault.decrypted_secrets where name = 'daily_case_job_token' and length(decrypted_secret) >= 32) then
  raise exception 'Set daily_case_project_url and daily_case_job_token in Vault first.';
 end if;
end;
$$;

-- Supabase Cron uses UTC. Try at 08:00, 10:00, 12:00 and 14:00 India time.
select cron.schedule('livejury-daily-case', '30 2,4,6,8 * * *', $job$
 select net.http_post(
  url := rtrim(project.decrypted_secret, '/') || '/functions/v1/generate-daily-case',
  headers := jsonb_build_object(
   'Content-Type', 'application/json',
   'x-livejury-job-token', token.decrypted_secret
  ),
  timeout_milliseconds := 125000
 )
 from vault.decrypted_secrets project cross join vault.decrypted_secrets token
 where project.name = 'daily_case_project_url' and token.name = 'daily_case_job_token'
  and not exists (
   select 1 from public.cases where daily_release_date = (now() at time zone 'Asia/Kolkata')::date
  );
$job$);

commit;
