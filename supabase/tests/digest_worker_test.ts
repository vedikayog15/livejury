import assert from "node:assert/strict";
import test from "node:test";
import { buildDigest, digestHandler } from "../functions/send-daily-digest/digest.ts";

const token = "t".repeat(40);
const env = (extra: Record<string, string> = {}) => (name: string) =>
  ({
    DAILY_CASE_JOB_TOKEN: token,
    SUPABASE_URL: "https://db.example",
    SUPABASE_SERVICE_ROLE_KEY: "service",
    RESEND_API_KEY: "re_key",
    DIGEST_FROM: "Live Jury <cases@example.com>",
    ...extra,
  })[name];
const post = (headers: Record<string, string> = { "x-livejury-job-token": token }) =>
  new Request("https://fn.example/send-daily-digest", { method: "POST", headers });
const plan = {
  day: "2026-11-27",
  claimed: true,
  case: { title: "The <Locked> Gate", subtitle: "A shared yard.", question: "Is Ana liable?", category: "Civil", art_url: "https://db.example/storage/v1/object/public/case-art/gate.png", art_alt: "A gate at dusk" },
  new_case: true,
  mini: { title: "The Raffle Money", question: "Did Joel take it?" },
  recipients: [
    { email: "a@example.com", name: "Ana Rao", token: "tok-a" },
    { email: "b@example.com", name: "Ben", token: "tok-b" },
  ],
};

function fakeFetch(emailOk = true) {
  const calls: { url: string; body: unknown }[] = [];
  const fetcher = (async (url: string | URL, init?: RequestInit) => {
    const body = init?.body ? JSON.parse(String(init.body)) : null;
    calls.push({ url: String(url), body });
    if (String(url).endsWith("/rpc/jury_digest_plan")) return Response.json(plan);
    if (String(url).includes("resend.com")) return new Response("{}", { status: emailOk ? 200 : 500 });
    return new Response(null, { status: 204 });
  }) as typeof fetch;
  return { fetcher, calls };
}

test("rejects calls without the job token", async () => {
  const { fetcher, calls } = fakeFetch();
  const response = await digestHandler(env(), fetcher)(post({}));
  assert.equal(response.status, 401);
  assert.equal(calls.length, 0);
});

test("sends one personal email per recipient and records the day", async () => {
  const { fetcher, calls } = fakeFetch();
  const response = await digestHandler(env(), fetcher)(post());
  assert.deepEqual(await response.json(), { status: "sent", day: "2026-11-27", sent: 2 });
  const batch = calls.find((c) => c.url.includes("resend.com"))!.body as Record<string, any>[];
  assert.equal(batch.length, 2);
  assert.deepEqual(batch[0].to, ["a@example.com"]);
  assert.match(batch[0].html, /unsubscribe\?token=tok-a/);
  assert.match(batch[0].headers["List-Unsubscribe"], /tok-a/);
  assert.ok(calls.some((c) => c.url.endsWith("/rpc/jury_digest_done")));
});

test("a failed send releases the day for the next scheduled retry", async () => {
  const { fetcher, calls } = fakeFetch(false);
  const response = await digestHandler(env(), fetcher)(post());
  assert.equal(response.status, 502);
  assert.ok(calls.some((c) => c.url.endsWith("/rpc/jury_digest_release")));
  assert.ok(!calls.some((c) => c.url.endsWith("/rpc/jury_digest_done")));
});

test("on release day the email leads with the new case and its art", () => {
  const mail = buildDigest(plan, plan.recipients[0], "https://live-jury.web.app");
  assert.equal(mail.subject, "New this week on Live Jury: The <Locked> Gate");
  assert.match(mail.html, /NEW THIS WEEK/);
  assert.match(mail.html, /case-art\/gate\.png/);
  assert.match(mail.html, /The &lt;Locked&gt; Gate/);
  assert.doesNotMatch(mail.html, /<Locked>/);
  assert.match(mail.html, /Good morning, Ana\./);
  assert.match(mail.html, /60-SECOND CASE/);
  assert.match(mail.text, /Unsubscribe: https:\/\/live-jury\.web\.app\/unsubscribe\?token=tok-a/);
});

test("other days lead with the 60-second case and remind about the week's case", () => {
  const mail = buildDigest(
    { ...plan, new_case: false },
    plan.recipients[1],
    "https://live-jury.web.app",
  );
  assert.equal(mail.subject, "Today's 60-second case: The Raffle Money");
  assert.ok(mail.html.indexOf("60-SECOND CASE") < mail.html.indexOf("THIS WEEK&rsquo;S CASE"));
  assert.match(mail.html, /Good morning, Ben\. One verdict today/);
  assert.doesNotMatch(mail.html, /case-art/, "the picture leads only on release day");
  const noCase = buildDigest({ ...plan, case: null, new_case: false }, plan.recipients[1], "https://live-jury.web.app");
  assert.doesNotMatch(noCase.html, /THIS WEEK/);
  assert.match(noCase.text, /Today's 60-second case/);
});
