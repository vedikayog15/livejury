import assert from "node:assert/strict";
import test from "node:test";
import { artPrompt, caseArtHandler } from "../functions/generate-case-art/art.ts";

const token = "t".repeat(40);
const env = (name: string) =>
  ({
    DAILY_CASE_JOB_TOKEN: token,
    SUPABASE_URL: "https://db.example",
    SUPABASE_SERVICE_ROLE_KEY: "service",
    GEMINI_API_KEY: "gem",
  })[name];
const post = (headers: Record<string, string> = { "x-livejury-job-token": token }) =>
  new Request("https://fn.example/generate-case-art", { method: "POST", headers });
const pending = [
  {
    id: "daily-2026-11-30",
    title: "The Scuffed Studio",
    category: "Civil",
    summary: "A tenant and landlord dispute floor damage.",
    art_brief: { scene: "Gouged floorboards in an empty studio flat under a warm lamp.", alt: "Scratched floorboards in an empty studio" },
  },
  { id: "daily-2026-11-23", title: "The Raffle Tin", category: "Criminal", summary: "Money missing from a fair.", art_brief: null },
];
const png = btoa("fake-png-bytes");

function fakeFetch(opts: { queue?: unknown[]; blockFirst?: boolean } = {}) {
  const calls: { url: string; body: unknown; headers: Record<string, string> }[] = [];
  let images = 0;
  const fetcher = (async (url: string | URL, init?: RequestInit) => {
    const u = String(url);
    const headers = Object.fromEntries(Object.entries((init?.headers ?? {}) as Record<string, string>));
    let body: unknown = init?.body;
    if (typeof body === "string") {
      try {
        body = JSON.parse(body);
      } catch { /* binary or text */ }
    }
    calls.push({ url: u, body, headers });
    if (u.endsWith("/rpc/jury_cases_missing_art")) return Response.json(opts.queue ?? pending);
    if (u.endsWith("/storage/v1/bucket")) return new Response("{}", { status: 409 });
    if (u.includes(":generateContent")) {
      const blocked = opts.blockFirst && images++ === 0;
      return Response.json({
        candidates: [{
          content: { parts: blocked ? [{ text: "Cannot draw that." }] : [{ inlineData: { mimeType: "image/png", data: png } }] },
        }],
      });
    }
    if (u.includes("/storage/v1/object/")) return Response.json({ Key: "ok" });
    if (u.endsWith("/rpc/jury_attach_case_art")) return new Response(null, { status: 204 });
    return new Response(null, { status: 404 });
  }) as typeof fetch;
  return { fetcher, calls };
}

test("rejects calls without the job token", async () => {
  const { fetcher, calls } = fakeFetch();
  assert.equal((await caseArtHandler(env, fetcher)(post({}))).status, 401);
  assert.equal(calls.length, 0);
});

test("an empty queue costs nothing: no image is requested", async () => {
  const { fetcher, calls } = fakeFetch({ queue: [] });
  assert.deepEqual(await (await caseArtHandler(env, fetcher)(post())).json(), { status: "idle" });
  assert.ok(!calls.some((c) => c.url.includes("generativelanguage")));
});

test("each case gets one image, uploaded publicly and attached with alt text", async () => {
  const { fetcher, calls } = fakeFetch();
  const response = await caseArtHandler(env, fetcher)(post());
  const result = await response.json();
  assert.equal(result.status, "done");
  assert.deepEqual(result.attached, pending.map((c) => c.id));
  const generations = calls.filter((c) => c.url.includes(":generateContent"));
  assert.equal(generations.length, 2);
  assert.match(generations[0].url, /gemini-2\.5-flash-image:generateContent$/);
  const request = generations[0].body as { generationConfig: { imageConfig: { aspectRatio: string } } };
  assert.equal(request.generationConfig.imageConfig.aspectRatio, "16:9");
  const uploads = calls.filter((c) => c.url.includes("/storage/v1/object/case-art/"));
  assert.equal(uploads.length, 2);
  assert.equal(uploads[0].headers["content-type"], "image/png");
  const attach = calls.find((c) => c.url.endsWith("/rpc/jury_attach_case_art"))!.body as Record<string, string>;
  assert.equal(attach.p_case, "daily-2026-11-30");
  assert.match(attach.p_url, /^https:\/\/db\.example\/storage\/v1\/object\/public\/case-art\/daily-2026-11-30-[a-z0-9]+\.png$/);
  assert.equal(attach.p_alt, "Scratched floorboards in an empty studio");
});

test("a blocked image leaves that case queued and still illustrates the next", async () => {
  const { fetcher, calls } = fakeFetch({ blockFirst: true });
  const result = await (await caseArtHandler(env, fetcher)(post())).json();
  assert.deepEqual(result.failed, [{ id: "daily-2026-11-30", code: "no_image" }]);
  assert.deepEqual(result.attached, ["daily-2026-11-23"]);
  assert.equal(calls.filter((c) => c.url.endsWith("/rpc/jury_attach_case_art")).length, 1);
});

test("every prompt carries the house style, and a missing brief falls back to the case", () => {
  const withBrief = artPrompt(pending[0]);
  assert.match(withBrief, /No people's faces/);
  assert.match(withBrief, /No readable text/);
  assert.match(withBrief, /Scene: Gouged floorboards/);
  const fallback = artPrompt(pending[1]);
  assert.match(fallback, /The Raffle Tin/);
  assert.match(fallback, /with no people/);
});
