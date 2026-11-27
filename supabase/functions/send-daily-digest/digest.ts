import { timingSafeEqual } from "node:crypto";

// Sends the daily email to players who opted in: the day's sixty-second mini
// case, and this week's case, leading the email on its release day. The database claims each day once, so repeated
// scheduler calls never send twice; a failed send releases the claim.

type ReadEnv = (name: string) => string | undefined;
type Recipient = { email: string; name: string; token: string };
type CasePayload = {
  title: string;
  subtitle?: string;
  question?: string;
  category?: string;
  art_url?: string;
  art_alt?: string;
};
type MiniPayload = { title: string; question: string } | null;
type Plan = {
  day: string;
  claimed: boolean;
  reason?: string;
  case?: CasePayload | null;
  new_case?: boolean;
  mini?: MiniPayload;
  recipients?: Recipient[];
};

const batchSize = 100;

function authorized(request: Request, token: string) {
  const provided = request.headers.get("x-livejury-job-token") ?? "";
  const encoder = new TextEncoder();
  const received = encoder.encode(provided);
  const expected = encoder.encode(token);
  return received.length === expected.length && timingSafeEqual(received, expected);
}

function serviceKey(env: ReadEnv) {
  const namedKeys = env("SUPABASE_SECRET_KEYS");
  return (namedKeys && JSON.parse(namedKeys).default) ||
    env("SUPABASE_SERVICE_ROLE_KEY");
}

const escape = (text: string) =>
  text.replace(/[&<>"']/g, (c) =>
    ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[c]!
  );

/** The email for one recipient. Exported for tests. */
export function buildDigest(
  plan: { case?: CasePayload | null; new_case?: boolean; mini?: MiniPayload; day: string },
  recipient: Recipient,
  site: string,
) {
  const c = plan.case ?? null;
  const m = plan.mini ?? null;
  const leadWithCase = Boolean(c && plan.new_case);
  const unsubscribe = `${site}/unsubscribe?token=${encodeURIComponent(recipient.token)}`;
  const first = recipient.name.split(" ")[0] || "juror";
  const subject = leadWithCase
    ? `New this week on Live Jury: ${c!.title}`
    : m
    ? `Today's 60-second case: ${m.title}`
    : `Live Jury: ${c?.title ?? "a case is waiting"}`;
  const button = (label: string) =>
    `<tr><td style="padding:0 40px 24px 40px;"><table role="presentation" cellpadding="0" cellspacing="0" border="0"><tr>
      <td style="border-radius:14px;background:#f5caa5;background-image:linear-gradient(180deg,#fad6b6,#f5caa5 45%,#f0c09a);">
        <a href="${site}" style="display:inline-block;padding:15px 26px;font-family:Arial,Helvetica,sans-serif;font-size:16px;font-weight:700;color:#101426;text-decoration:none;border-radius:14px;">${label} &rarr;</a>
      </td></tr></table></td></tr>`;
  const caseBlock = c
    ? `${leadWithCase && c.art_url ? `<tr><td style="padding:0;"><img src="${escape(c.art_url)}" width="560" alt="${escape(c.art_alt ?? "")}" style="display:block;width:100%;height:auto;border:0;"></td></tr>` : ""}
      <tr><td style="padding:28px 40px 0 40px;font-family:Arial,Helvetica,sans-serif;font-size:12px;font-weight:700;letter-spacing:2px;color:#6554b8;">${leadWithCase ? "NEW THIS WEEK" : "THIS WEEK&rsquo;S CASE"} &middot; ${escape((c.category ?? "").toUpperCase())} &middot; FICTION</td></tr>
      <tr><td style="padding:10px 40px 0 40px;font-family:Georgia,'Times New Roman',serif;font-size:${leadWithCase ? 30 : 24}px;line-height:1.2;color:#101426;">${escape(c.title)}</td></tr>
      ${c.subtitle ? `<tr><td style="padding:8px 40px 0 40px;font-family:Arial,Helvetica,sans-serif;font-size:15px;color:#646579;">${escape(c.subtitle)}</td></tr>` : ""}
      <tr><td style="padding:16px 40px 22px 40px;font-family:Arial,Helvetica,sans-serif;font-size:16px;line-height:1.65;color:#2b2f45;">${escape(c.question ?? "A new case is waiting for your verdict.")}</td></tr>`
    : "";
  const miniBlock = m
    ? `<tr><td style="padding:${leadWithCase ? "0" : "28px"} 40px 8px 40px;">
        <div style="border-radius:16px;background:#ece9f5;padding:18px 20px;">
          <div style="font-family:Arial,Helvetica,sans-serif;font-size:11px;font-weight:700;letter-spacing:2px;color:#6554b8;">TODAY&rsquo;S 60-SECOND CASE</div>
          <div style="font-family:Georgia,'Times New Roman',serif;font-size:20px;color:#101426;padding-top:6px;">${escape(m.title)}</div>
          <div style="font-family:Arial,Helvetica,sans-serif;font-size:14px;line-height:1.6;color:#2b2f45;padding-top:6px;">${escape(m.question)}</div>
        </div>
      </td></tr>`
    : "";
  const greeting = `<tr><td style="padding:${leadWithCase ? "0 40px 18px" : "30px 40px 0"} 40px;font-family:Arial,Helvetica,sans-serif;font-size:16px;line-height:1.65;color:#2b2f45;">Good morning, ${escape(first)}.${leadWithCase ? " A new case just arrived." : " One verdict today keeps your streak alive."}</td></tr>`;
  const body = leadWithCase
    ? `${caseBlock}${greeting}${button("Give your verdict")}${miniBlock}`
    : `${greeting}${miniBlock}<tr><td style="height:16px;"></td></tr>${button("Decide in a minute")}${caseBlock}`;
  const html = `<!DOCTYPE html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><meta name="color-scheme" content="light"><title>${escape(subject)}</title></head>
<body style="margin:0;padding:0;background:#f6f5fa;">
<div style="display:none;max-height:0;overflow:hidden;opacity:0;">${escape(leadWithCase ? c!.question ?? c!.title : m?.question ?? c?.title ?? "")}</div>
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" style="background:#f6f5fa;"><tr><td align="center" style="padding:32px 16px;">
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" style="max-width:560px;">
  <tr><td style="padding:0 8px 20px 8px;"><table role="presentation" cellpadding="0" cellspacing="0" border="0"><tr>
    <td><img src="${site}/icons/Icon-192.png" width="40" height="40" alt="" style="display:block;border:0;border-radius:11px;"></td>
    <td style="padding-left:12px;font-family:Arial,Helvetica,sans-serif;font-size:13px;font-weight:700;letter-spacing:3px;color:#101426;">LIVE JURY</td>
  </tr></table></td></tr>
  <tr><td style="background:#ffffff;border-radius:24px;overflow:hidden;box-shadow:0 1px 2px rgba(16,20,38,.06),0 16px 40px -16px rgba(16,20,38,.18);">
    <table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0">
      <tr><td style="height:6px;background:#6554b8;background-image:linear-gradient(90deg,#6554b8,#a99ae3,#f5caa5);font-size:0;line-height:0;">&nbsp;</td></tr>
      ${body}
      <tr><td style="padding:22px 40px 32px 40px;font-family:Arial,Helvetica,sans-serif;font-size:13px;line-height:1.6;color:#646579;">A new case arrives every week, and a 60-second case every day. Every case and character is fiction.</td></tr>
    </table>
  </td></tr>
  <tr><td style="padding:24px 8px 0 8px;font-family:Arial,Helvetica,sans-serif;font-size:12px;line-height:1.6;color:#646579;" align="center">
    You get this because you turned on the daily email in Live Jury.<br>
    <a href="${unsubscribe}" style="color:#6554b8;">Unsubscribe</a> &middot; Live Jury by Vedika Yog
  </td></tr>
</table></td></tr></table></body></html>`;
  const text = [
    leadWithCase && c ? `New this week: ${c.title}\n${c.question ?? ""}` : "",
    m ? `Today's 60-second case: ${m.title} - ${m.question}` : "",
    !leadWithCase && c ? `This week's case: ${c.title}` : "",
    `Play: ${site}`,
    `Unsubscribe: ${unsubscribe}`,
  ].filter(Boolean).join("\n\n");
  return {
    subject,
    html,
    text,
    // A plain link: the page unsubscribes on open. One-click POST is only
    // required for very large senders and would need a POST endpoint.
    headers: { "List-Unsubscribe": `<${unsubscribe}>` },
  };
}

export function digestHandler(env: ReadEnv, fetcher: typeof fetch = fetch) {
  return async (request: Request) => {
    if (request.method !== "POST") {
      return new Response(null, { status: 405, headers: { Allow: "POST" } });
    }
    const token = env("DAILY_CASE_JOB_TOKEN");
    if (!token || token.length < 32 || !authorized(request, token)) {
      return Response.json({ status: "unauthorized" }, { status: 401 });
    }
    const url = env("SUPABASE_URL");
    const key = serviceKey(env);
    const resendKey = env("RESEND_API_KEY");
    const from = env("DIGEST_FROM");
    const site = (env("DIGEST_SITE_URL") ?? "https://live-jury.web.app").replace(/\/$/, "");
    if (!url || !key || !resendKey || !from) {
      return Response.json({ status: "failed", stage: "configuration" }, { status: 500 });
    }
    const headers: Record<string, string> = { "content-type": "application/json", apikey: key };
    if (!key.startsWith("sb_secret_")) headers.authorization = `Bearer ${key}`;
    const rpc = async (name: string, body: object = {}) => {
      const response = await fetcher(`${url}/rest/v1/rpc/${name}`, {
        method: "POST",
        headers,
        body: JSON.stringify(body),
        signal: AbortSignal.timeout(10_000),
      });
      if (!response.ok) throw new Error(`database_http_${response.status}`);
      const text = await response.text();
      return text ? JSON.parse(text) : null;
    };

    let plan: Plan;
    try {
      plan = await rpc("jury_digest_plan");
    } catch (error) {
      return Response.json({ status: "failed", stage: "plan", error: String(error) }, { status: 502 });
    }
    if (!plan.claimed) return Response.json({ status: "skipped", reason: plan.reason, day: plan.day });

    let sent = 0;
    try {
      const recipients = plan.recipients ?? [];
      for (let i = 0; i < recipients.length; i += batchSize) {
        const batch = recipients.slice(i, i + batchSize).map((r) => {
          const mail = buildDigest(plan, r, site);
          return { from, to: [r.email], ...mail };
        });
        const response = await fetcher("https://api.resend.com/emails/batch", {
          method: "POST",
          headers: { "content-type": "application/json", authorization: `Bearer ${resendKey}` },
          body: JSON.stringify(batch),
          signal: AbortSignal.timeout(20_000),
        });
        if (!response.ok) throw new Error(`email_http_${response.status}`);
        sent += batch.length;
      }
      await rpc("jury_digest_done", { p_day: plan.day, p_sent: sent });
      return Response.json({ status: "sent", day: plan.day, sent });
    } catch (error) {
      // Nothing went out, or only part did: free the day for the next retry
      // only when nothing was delivered, so no one gets two emails.
      if (sent === 0) await rpc("jury_digest_release", { p_day: plan.day }).catch(() => {});
      else await rpc("jury_digest_done", { p_day: plan.day, p_sent: sent }).catch(() => {});
      return Response.json({ status: "failed", stage: "send", sent, error: String(error) }, { status: 502 });
    }
  };
}
