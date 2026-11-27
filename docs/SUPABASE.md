# Supabase setup

The Flutter client and SQL contract are implemented. A hosted project is provisioned and
both migrations are applied: all ten tables, the RLS policies, the RPC contract and the
three seeded cases are live. Demo mode remains fully available without any of this.

Sections 1 and 2 describe first-time provisioning and do not need to be repeated for the
current project. See `TEST_ACCOUNTS.md` (local, uncommitted) for the six usable accounts.

## Outstanding configuration

Email confirmation is still enabled (`mailer_autoconfirm: false`) and the project uses the
built-in email sender, which allows roughly two messages per hour. New sign-ups through the
app therefore fail with `over_email_send_rate_limit` once that allowance is spent.

Choose one before real users sign up:

- Turn off **Authentication → Sign In / Providers → Email → Confirm email** for immediate
  sign-in without email delivery. Appropriate for a test or demo deployment.
- Or configure a custom SMTP sender under **Project Settings → Authentication → SMTP** and
  keep confirmation enabled. Appropriate for production.

The existing test accounts are unaffected either way; they were created pre-confirmed
through the Auth admin API.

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

## Weekly cases with artwork

A new case is written **once a week** (Monday, retried Monday and Tuesday) so
each one can be crafted with more care; the daily rhythm comes from the
sixty-second mini case and the daily email. The worker
(`generate-daily-case`, name kept for the deployed function):

- plans several premises and picks the least familiar one, then drafts the case
  with an **art brief** (one scene, the object at the heart of the dispute, no
  faces, no text) — see the [system prompts](../supabase/functions/generate-daily-case/prompts.ts);
- has a separate reviewer check it, and when the review flags problems, **revises
  once** with the reviewer's findings and is reviewed again;
- publishes only an approved case, at most one in any seven days.

`generate-case-art` then illustrates every weekly case that has no picture:
one image from Gemini's image model in a fixed house style (navy and violet,
one apricot light, no faces, no text), stored in the public `case-art` Storage
bucket and attached to the case. The app shows the illustration, with the
hand-drawn scene behind it while it loads or if it ever fails. A blocked or
failed image simply waits for the next run. About $0.04 an image.

### Switching the live project to weekly cases

1. Apply `supabase/migrations/202611280001_weekly_cases.sql` in the SQL Editor.
2. Deploy both functions:

   ```sh
   supabase functions deploy generate-daily-case --project-ref aicehnhintjymrojyggx
   supabase functions deploy generate-case-art --project-ref aicehnhintjymrojyggx
   ```

   `generate-case-art` reuses `GEMINI_API_KEY` and `DAILY_CASE_JOB_TOKEN`.
   Optionally set `GEMINI_IMAGE_MODEL` (default `gemini-2.5-flash-image`). The
   `case-art` bucket is created on the first run.
3. Run [enable_weekly_cases.sql](../supabase/enable_weekly_cases.sql) once. It
   retires the daily schedule and adds the weekly writer and the art job.
4. To illustrate cases already published, use **Run now** on
   `livejury-case-art` in Integrations → Cron. Each run illustrates up to two.

### Setup for another Supabase project

1. Create a Gemini API key in [Google AI Studio](https://aistudio.google.com/api-keys).
   Add it as `GEMINI_API_KEY` in the Supabase project's **Edge Functions →
   Secrets**. Enter the value directly there.
2. Run `openssl rand -hex 32` locally to create a job token. Save it in Edge
   Function Secrets as `DAILY_CASE_JOB_TOKEN` and enter the same value in
   Supabase **Vault** as `daily_case_job_token`. In Vault, also add
   `daily_case_project_url` with the project's HTTPS API URL.
3. Log in to the Supabase CLI and link the project if needed. Check the remote
   migration history before applying the daily-case migration.

   ```sh
   supabase login
   supabase link --project-ref YOUR_PROJECT_REF
   supabase migration list
   supabase db push --dry-run
   supabase db push
   supabase functions deploy generate-daily-case
   ```

   If this project was provisioned through the SQL Editor, apply only pending
   migrations in order. Apply `202611200001_daily_cases.sql` and
   `202611210001_daily_case_context.sql` before releasing the updated Flutter app.
4. Run [enable_daily_cases.sql](../supabase/enable_daily_cases.sql) once in the
   hosted SQL Editor. This registers `livejury-daily-case` in Supabase Cron.
   Use **Run now** on the Cron job to verify the first release immediately,
   then check **Edge Functions → Logs** and the lobby with a connected account.

The CLI deploy reads the function configuration from `supabase/config.toml`.
The endpoint requires the matching cron token before it uses Gemini or writes
to Supabase. The Gemini key stays in Edge Function Secrets and the worker uses
Supabase's injected server credentials. Pause generation by deactivating
`livejury-daily-case` in Supabase Cron.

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
