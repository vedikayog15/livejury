-- Hosted setup: a new case every week from the hand-written stock.
--
-- Migration 202612090001_case_stock.sql already schedules this job when
-- pg_cron is enabled; run this file only to restore it. Safe to run again: it
-- replaces its own jobs. Needs no Vault entries: the release is plain SQL.
--
-- The Gemini writer (generate-daily-case) and its artwork job
-- (generate-case-art) are retired. Their Edge Functions stay deployed for other
-- uses but are no longer scheduled.
begin;

create extension if not exists pg_cron with schema pg_catalog;

select cron.unschedule(jobid) from cron.job
 where jobname in ('livejury-daily-case', 'livejury-weekly-case', 'livejury-case-art');

-- Monday 08:00, 10:00, 12:00 and 14:00 India time (Supabase Cron uses UTC),
-- retried on Tuesday. The function does nothing while a case released in the
-- last seven days is live, so the extra runs are free.
select cron.schedule('livejury-weekly-case', '30 2,4,6,8 * * 1,2',
 'select public.jury_release_weekly_case()');

commit;

-- How much stock is left (run as the service role or in the SQL editor):
--   select public.jury_case_stock_status();
