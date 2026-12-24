# Supabase setup

The Flutter client and SQL contract are implemented. A hosted project is provisioned and
both migrations are applied: all ten tables, the RLS policies, the RPC contract and the
three seeded cases are live. Demo mode remains fully available without any of this.

Sections 1 and 2 describe first-time provisioning and do not need to be repeated for the
current project. The six shared test jurors (`juror1..6@livejury.test`) are being retired so
only real players remain: run `supabase/remove_test_accounts.sql` in the SQL editor once.
`supabase/seed_test_accounts.sql` recreates them and is for test projects only.

## Email delivery

Email confirmation stays on, and auth email (confirmation codes, password recovery) is sent
through a custom SMTP sender, Resend, configured under **Project Settings → Authentication →
SMTP**. That replaces the built-in sender and its limit of roughly two messages per hour.

## 1. Create the project

Create a Supabase project and save its database password privately. Copy the project URL and **publishable key** from its Connect dialog. A legacy public `anon` key also works; `SUPABASE_ANON_KEY` is accepted as a compatibility define. Do not use a service-role or secret key in Flutter.

## 2. Apply the migrations

Use the SQL editor to run these files in order against a **fresh project**:

1. `supabase/migrations/202609060001_jury_schema.sql`
2. `supabase/migrations/202609060002_case_library.sql`

The first file defines tables, permissions, policies, transactional functions and the Auth profile trigger. The second installs the original fictional case library. The schema migration is versioned and intended to be applied once; do not repeatedly paste it into an already-migrated project.

Alternatively, with the Supabase CLI installed and logged in:

```sh
supabase init
supabase link --project-ref YOUR_PROJECT_REF
supabase db push
```

The `supabase/tests/bootstrap_local.sql` file is strictly for isolated plain-PostgreSQL tests. **Do not run it in a hosted Supabase project.** Supabase already provides its Auth schema and roles.

## 3. Configure Auth

Enable email/password authentication. Keep email confirmation enabled for deployed accounts and configure a production email sender through the Supabase dashboard.

Set the Auth **Site URL** to the deployed web app origin. Add the exact deployed web URL with `?recovery=1` to the redirect allowlist. For local browser development, use the actual Flutter dev-server origin/port; a wildcard development redirect can be used in a separate development project.

For native mobile recovery, add:

```text
com.livejury.app://auth-callback?recovery=1
```

Android and iOS are configured to receive this custom callback scheme. The app observes the SDK password-recovery event, presents a new-password form, updates the credential, signs out, and returns to sign-in. Web recovery also recognizes the `recovery=1` callback marker. Test confirmation and recovery emails on your deployed origin and native devices after provisioning.

## 4. Configure Flutter

The hosted project's publishable credentials are compiled in as defaults in
`lib/core/config/supabase_config.dart`, so `flutter run`, `flutter build` and an
IDE Run button all connect with no extra arguments. Nothing below is needed to
work against the current project.

Passing no credentials previously left `SUPABASE_URL` empty, which started the
app in demo-only mode and reported that cloud accounts were not connected — the
defaults exist so that cannot happen by accident. `test/unit/cloud_contract_test.dart`
asserts the values stay present and that a secret key never takes their place.

To point a build at a **different** project, override them:

```sh
cp config/supabase.example.json config/supabase.json
```

Edit the ignored local file:

```json
{
  "SUPABASE_URL": "https://your-project-ref.supabase.co",
  "SUPABASE_PUBLISHABLE_KEY": "your-public-publishable-key"
}
```

```sh
flutter run --dart-define-from-file=config/supabase.json
flutter build web --dart-define-from-file=config/supabase.json
flutter build apk --debug --dart-define-from-file=config/supabase.json
```

These are compile-time values. Changing the file requires a rebuild/restart. The public key will be included in the compiled client by design; authorization comes from the user's JWT, RLS, limited table grants, and checked database functions.

## 5. Confirm Realtime and shared play

The migration adds `public.rooms` to `supabase_realtime` if that publication exists. Check the dashboard replication/publication configuration and enable `rooms` if needed. Do not publish `ballots`.

Create six confirmed test accounts in separate browsers/devices. One host creates a private room and shares its six-character code. Verify that:

- Six real members appear and a seventh is rejected.
- The host opens the case after all six are seated.
- Each user reviews the exhibits and submits a private first ballot.
- Discussion opens after all six first ballots, with live messages and evidence references.
- The host opens final voting; results stay hidden until all six votes are sealed.
- Each user sees their own reason and history, with only the final aggregate visible to others.
- Closing and reopening a client restores its active room.

Cloud mode deliberately does not simulate missing jurors. Host-disconnect recovery is manual: the host can reconnect, or another juror can leave to cancel an active round. No timeout scheduler or background matchmaker service is included.

## Tables and authority

| Table | Client access |
| --- | --- |
| `profiles` | Read own row; update display name and preferences only |
| `cases` | Authenticated reading of fictional case payloads |
| `rooms`, `room_members` | Read only as a room member |
| `evidence_reviews` | Read own records; writes through checked RPC |
| `ballots` | Owner-only reads, even after completion; immutable client-side |
| `messages` | Room-member reads; writes only during discussion |
| `case_history` | Own records only; server-generated scoring |
| `notifications` | Own records; only `read` is directly mutable |
| `message_reports` | Own reports; operator reviews through trusted backend access |

Room row locks serialize membership and voting mutations. Authenticated clients cannot directly insert room membership or ballots, modify points, or publish a result. Reports are recorded but require a human moderation workflow before community-scale operation.

## What has been verified

A full six-juror round has been driven against the hosted project through the same RPC
contract the Flutter client uses: six sign-ins, room creation, join-by-code, capacity and
host-only guards, the evidence gate, initial ballots with automatic advance to discussion,
cited messages, final ballots with reason-length enforcement, verdict computation, scoring,
history, notifications and rankings. Ballot privacy was checked directly — a juror selecting
from `ballots` sees only their own row, before and after completion.

Confirmed by that run: the profile/notification trigger on `auth.users`, aggregate counts
staying null until the round completes, and outcome and points matching the specification
(`Not guilty` on a 2–4 split; 60 + 10 per exhibit + 20 for citing).

Still unverified on real devices: hosted email delivery (confirmation and recovery), the
native `com.livejury.app://auth-callback` redirect, and Realtime push over a live socket.
The Realtime publication itself is configured; only end-to-end transport between physical
devices is untested.

## Weekly cases and daily minis from stock

Cases are written by hand, in advance, instead of by the Gemini writer. Each
case lives in `supabase/case_stock/NNN-<id>.json` with four exhibits, a room
**script** (how the simulated jurors discuss it) and a **Holdout** (the solo
game: five objections against each verdict). `dart run
tool/export_case_seed.dart` writes them, with every daily mini, into
`supabase/migrations/202612090002_case_stock_seed.sql`.

- **Weekly case.** `jury_release_weekly_case()` publishes the next case in
  stock order into `cases`, exactly as the generated ones were published, so
  the app receives it unchanged. Supabase Cron calls it on Monday at 08:00
  India time (retried through Tuesday); it does nothing while a case released
  in the last seven days is live. The stock table is server-only: no client can
  read a case before its week. A case that clashes with a live title or id is
  skipped and marked in `case_stock.problem`.
- **Daily mini.** `jury_today_mini()` releases one new mini a day in stock
  order, each played once. When every mini has been out, the one seen longest
  ago returns as a copy with its own id (`m07-2`), so everyone can play it
  again. The mini that was live when the migration ran stays that day's mini.
- **How much is left:** `select public.jury_case_stock_status();`

To add cases, write new files with the next numbers, run the export tool and
apply the regenerated seed (it only adds or updates unreleased stock).

### Switching the live project to the stock

1. Apply `202612090001_case_stock.sql`, then `202612090002_case_stock_seed.sql`.
   The first also adds replies and reactions in the room and the Read the room
   guess and Holdout result on solo verdicts. Older apps keep working: every
   changed function still accepts its old arguments.
2. When pg_cron is enabled the migration itself unschedules
   `livejury-weekly-case` and `livejury-case-art` (the Gemini writer and
   artwork jobs) and schedules the stock release in their place.
   [enable_weekly_cases.sql](../supabase/enable_weekly_cases.sql) does the same
   by hand.
3. The Gemini Edge Functions (`generate-daily-case`, `generate-case-art`) stay
   deployed and their secrets stay set, for other uses. Nothing calls them.

## Persuasion, late evidence and challenges

`202612160001_persuasion_late_evidence_challenges.sql` was applied to the live
project on 2026-12-16. Live migrations are applied file by file (the SQL editor, or
`supabase db query --linked --project-ref <ref> -f <file>`), so
`supabase_migrations.schema_migrations` does not list them. Do not run `supabase db push`.

- **Persuasion.** When a live room closes, `jury_vote` credits each juror with
  the jurors who started on the other side, ended on theirs, and reacted
  *agree* or *good point* to (or replied to) one of their messages: +15 each,
  up to 3. Each *agree* or *good point* on their messages adds 2, up to 5.
  History records `swayed` and `nods` as counts only, so ballots stay private.
- **Late evidence.** The trigger `cases_stage_weekly` adds `"drops": {"<last
  exhibit id>": 3}` to every weekly case as it is published, unless the
  payload already has `drops` (`"drops": {}` turns it off). Solo play shows the
  last exhibit from day three; live rooms always see the full file. A player
  who gave a verdict earlier can call `jury_revisit_verdict` once, from day three
  until the end of the case's week, for +10. Supabase Cron runs
  `jury_announce_late_evidence()` each morning (`livejury-late-evidence`,
  08:05 India time, retried), which notifies early voters once per case.
- **Challenges.** `jury_create_challenge(case)` gives a player who decided a
  case an eight-character code, used as `https://live-jury.web.app/?challenge=CODE`.
  `jury_challenge(code)` is readable signed out (sender's name and the case);
  verdicts appear only once the reader has given their own. `jury_answer_challenge`
  records the answer once and notifies the sender with both verdicts.

### Case photographs

Each hand-written case has a real photograph of objects or places, bundled with
the app in `assets/cases/` and listed in `lib/design/case_photos.dart`, with the
credit shown on the image. Sources and licences are in
[PHOTO_CREDITS.md](PHOTO_CREDITS.md). The original three cases are keyed by id;
stock cases carry `"photo": "case-NNN"` in their payload, added by the export
tool when the asset exists. Images made by the retired art job are no longer
shown: cases without a photograph keep the drawn scene.

### Retired: the Gemini writer

Until December 2026 `generate-daily-case` wrote a weekly case with Gemini and
`generate-case-art` illustrated it. Their code, prompts and tests remain in
`supabase/functions/` for reuse.

Run `node --test supabase/tests/daily_case_worker_test.ts` with Node.js 22.18+
and `bash scripts/test_database.sh` to verify the worker and SQL contract locally.
See [Edge Function secrets](https://supabase.com/docs/guides/functions/secrets)
and [scheduled Edge Functions](https://supabase.com/docs/guides/functions/schedule-functions).

Official references: [Flutter initialization](https://supabase.com/docs/reference/dart/initializing), [Flutter quickstart](https://supabase.com/docs/guides/getting-started/quickstarts/flutter), [securing data](https://supabase.com/docs/guides/database/secure-data), [Postgres Changes](https://supabase.com/docs/guides/realtime/postgres-changes).

## Auth emails

Every auth email carries a six-digit code (`{{ .Token }}`) instead of a link.
The app has a code-entry step: after creating an account it asks for the
sign-up code and signs straight in; **Forgot password?** sends a code, and a
valid code opens the new-password screen. Codes work on any device and do not
depend on redirect URLs. Still set **Authentication → URL Configuration → Site
URL** to `https://live-jury.web.app`, since Supabase uses it as a fallback.

Supabase's built-in mailer only delivers to members of the project's team and
sends a handful of emails per hour. Real players need **Authentication → Emails
→ SMTP Settings** with your own provider before launch.

Branded templates live in [`supabase/templates/`](../supabase/templates/), with
their subjects in `SUBJECTS.md`. Paste each into **Authentication → Emails →
Templates**. They are deliberately not wired into `config.toml`: `supabase config
push` would also overwrite the hosted project's other auth settings.

## Engagement features

Migration `202611270001_engagement.sql` (with the generated
`202611270002_mini_case_library.sql`) adds:

- **Juries of four to six.** The host can open the case once four are seated;
  discussion and the verdict wait for everyone in the room. An even split is a
  hung jury.
- **Solo and daily verdicts** (`jury_solo_verdict`) and **how everyone voted**
  (`jury_case_split`, aggregates only). Solo points: 20 + 5 per exhibit opened,
  +15 on a daily case's release day; the daily mini earns 15.
- **The daily mini case** (`mini_cases`, `jury_today_mini`): everyone gets the
  same one each day, by days since 2026-01-01 in India time. Edit
  `lib/core/data/mini_cases.dart` and run `dart run tool/export_case_seed.dart`.
- **Friend leagues** (`jury_create_league`, `jury_join_league`,
  `jury_leave_league`, `jury_my_leagues`) with last-7-day standings.
- **A "Today's case is live" notice** in the app when a daily case is released.
- **The daily case email** opt-in (`profiles.email_digest`) and a sign-out-free
  unsubscribe link (`/unsubscribe?token=…` on the web app).

Apply both files in order in the SQL Editor (or `supabase db push`).

### Daily email

1. Create a [Resend](https://resend.com) account, verify your sending domain,
   and create an API key.
2. In **Edge Functions → Secrets**, add `RESEND_API_KEY` and `DIGEST_FROM`, for
   example `Live Jury <cases@yourdomain.com>`. Optionally set `DIGEST_SITE_URL`
   (defaults to `https://live-jury.web.app`).
3. Deploy: `supabase functions deploy send-daily-digest`.
4. Run [enable_daily_digest.sql](../supabase/enable_daily_digest.sql) once. It
   reuses the Vault entries from the daily-case setup and tries at 09:00,
   11:00, 13:00 and 15:00 India time. The database claims each day once, so at
   most one email goes out per day, and only after today's case is published.

Players turn the email on in **You → Your preferences → Daily case email**.
Run `node --test supabase/tests/digest_worker_test.ts` to test the sender.
