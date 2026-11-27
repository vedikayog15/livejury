import assert from "node:assert/strict";
import test from "node:test";
import { dailyCaseHandler } from "../functions/generate-daily-case/daily_case.ts";

const jobToken = "test-token-with-more-than-thirty-two-characters";
const day = "2026-11-20";
const eventDate = "2027-03-14";
const eventTimes = ["17:40", "17:52", "18:02", "18:06"];
const observations = [
  "The agreement was signed at the venue.",
  "The delivery van was logged at the gate.",
  "A staff member signed the dock receipt.",
  "I saw the supplier leave the loading bay.",
];
const draft = {
  title: "A Late Arrival",
  subtitle: "Two clocks and one delivery receipt",
  summary:
    "The events team hired a supplier to deliver a display by closing time. The delivery arrived while the usual entrance was unavailable, and the parties disagree about when the delivery counted as complete.",
  question: "Was the delivery more likely than not completed before the deadline?",
  parties: "Meren Events and Naro Displays",
  debrief:
    "The gate entry (E2) supports timely arrival. The dock receipt (E3) supports later acceptance. The agreement (E1) leaves room for interpretation about which event counted as delivery.",
  artBrief: {
    scene: "A loading bay at dusk, one display crate under a single warm lamp, rain on the tarmac.",
    alt: "A crate waiting in an empty loading bay at dusk",
  },
  evidence: ["Agreement", "Gate record", "Dock receipt", "Staff statement"].map(
    (title, index) => ({
      title,
      kind: index === 3 ? "witness" : "document",
      source: `Meren Events records · ${eventDate} 18:2${index}`,
      summary: "The record describes one stage of the delivery.",
      content: `The ${title.toLowerCase()} was retained with the other delivery documents before the team packed up for the evening.`,
      caution: "The record covers only this stage of the delivery.",
      event: {
        date: eventDate,
        time: eventTimes[index],
        title: `Event ${index + 1}`,
        body: observations[index],
      },
    }),
  ),
};

function mockRun(options: {
  published?: boolean;
  approved?: boolean;
  /** Reviews to give in order; the last one repeats. */
  approvals?: boolean[];
  caseDraft?: unknown;
  revisedDraft?: unknown;
  geminiStatus?: number;
  firstGeminiStatus?: number;
  geminiError?: Error;
  unsupportedClaims?: string[];
} = {}) {
  const calls: { route: string; body: Record<string, unknown> }[] = [];
  let reviews = 0;
  const environment: Record<string, string> = {
    DAILY_CASE_JOB_TOKEN: jobToken,
    GEMINI_API_KEY: "stub-key",
    SUPABASE_URL: "https://example.test",
    SUPABASE_SERVICE_ROLE_KEY: "stub-service-role",
  };
  const handler = dailyCaseHandler(
    (name) => environment[name],
    async (input, init) => {
      const route = new URL(String(input)).pathname.split("/").at(-1)!;
      calls.push({ route, body: JSON.parse(String(init?.body)) });
      if (route === "jury_daily_case_context") {
        return Response.json({ day, published: options.published ?? false, recent: [] });
      }
      if (route === "jury_publish_daily_case") return Response.json(true);
      if (options.geminiError) throw options.geminiError;
      if (calls.length === 2 && options.firstGeminiStatus) {
        return new Response(null, { status: options.firstGeminiStatus });
      }
      if (options.geminiStatus) return new Response(null, { status: options.geminiStatus });
      // Answer as whichever role the system instruction asks for.
      const instruction = String(
        (init?.body && JSON.parse(String(init.body)).systemInstruction?.parts?.[0]?.text) ?? "",
      );
      const approvals = options.approvals ?? [options.approved !== false];
      const approved = approvals[Math.min(reviews, approvals.length - 1)];
      const text = JSON.stringify(
        instruction.startsWith("You review")
          ? (reviews++, {
            unsupportedClaims: approved ? [] : options.unsupportedClaims ?? [],
            content: true,
            originality: true,
            timeline: true,
            evidence: true,
            fairness: options.unsupportedClaims ? true : approved,
            debrief: true,
          })
          : instruction.startsWith("You revise")
          ? options.revisedDraft ?? draft
          : options.caseDraft ?? draft,
      );
      return Response.json({
        candidates: [{ finishReason: "STOP", content: { parts: [{ text }] } }],
      });
    },
  );
  return {
    calls,
    invoke: (token = jobToken, preview = false) => handler(new Request(
      preview ? "https://example.test/job?preview=1" : "https://example.test/job", {
      method: "POST",
      headers: { "x-livejury-job-token": token },
    })),
  };
}

test("publishes a structurally valid draft after a separate approved review", async () => {
  const { calls, invoke } = mockRun();
  const response = await invoke();
  assert.deepEqual(await response.json(), { status: "published", day });
  assert.equal(calls.length, 4);
  assert.notDeepEqual(calls[1].body.systemInstruction, calls[2].body.systemInstruction);
  const { route, body } = calls.at(-1)!;
  assert.equal(route, "jury_publish_daily_case");
  assert.equal(body.p_day, day);
  const payload = body.p_payload as {
    evidence: { id: string; content: string }[];
    timeline: { time: string; body: string }[];
  };
  assert.deepEqual(payload.evidence.map((item) => item.id), ["E1", "E2", "E3", "E4"]);
  assert.deepEqual(payload.timeline.map((event) => event.time), eventTimes);
  for (const [index, event] of payload.timeline.entries()) {
    assert.equal(event.body, `${observations[index]} (E${index + 1})`);
    assert.ok(payload.evidence[index].content.startsWith(`${eventDate} ${event.time} — ${observations[index]}`));
  }
});

test("rejects a request without the job secret without calling an upstream", async () => {
  const { calls, invoke } = mockRun();
  assert.equal((await invoke("wrong-token")).status, 401);
  assert.equal(calls.length, 0);
});

test("a retry after publication skips both Gemini calls", async () => {
  const { calls, invoke } = mockRun({ published: true });
  assert.deepEqual(await (await invoke()).json(), { status: "already_published", day });
  assert.equal(calls.length, 1);
});

test("an authenticated preview runs both models without writing a second case", async () => {
  const { calls, invoke } = mockRun({ published: true });
  assert.equal((await invoke("wrong-token", true)).status, 401);
  const response = await (await invoke(jobToken, true)).json();
  assert.equal(response.status, "preview");
  assert.equal(response.case.title, draft.title);
  assert.equal(calls.length, 3);
});

test("declined reviews and inconsistent timelines never reach publication", async () => {
  const declined = mockRun({ approved: false });
  const response = await declined.invoke();
  assert.equal(response.status, 422);
  assert.deepEqual(await response.json(), { status: "draft_rejected", day, issue: "fairness" });
  // Draft, review, one revision, a second review: then it gives up.
  assert.equal(declined.calls.length, 5);

  const malformed = mockRun({
    caseDraft: {
      ...draft,
      evidence: [
        { ...draft.evidence[0], event: { ...draft.evidence[0].event, time: eventTimes[1] } },
        ...draft.evidence.slice(1),
      ],
    },
  });
  assert.equal((await malformed.invoke()).status, 503);
  assert.equal(malformed.calls.length, 2);
});

test("an unsupported claim blocks release even when the reviewer marks every other check true", async () => {
  const { calls, invoke } = mockRun({
    approved: false,
    unsupportedClaims: ["The debrief attributes the witness statement to the accused."],
  });
  assert.deepEqual(await (await invoke()).json(), {
    status: "draft_rejected", day, issue: "unsupported_claims",
  });
  assert.equal(calls.length, 5);
});

test("requires dated sources and two valid debrief citations", async () => {
  const undated = mockRun({
    caseDraft: {
      ...draft,
      evidence: [{ ...draft.evidence[0], source: "Meren Events records" }, ...draft.evidence.slice(1)],
    },
  });
  assert.equal((await (await undated.invoke()).json()).code, "invalid_evidence_source");
  assert.equal(undated.calls.length, 2);

  const predated = mockRun({
    caseDraft: {
      ...draft,
      evidence: [{ ...draft.evidence[0], source: "Meren Events records · 2027-03-14 17:39" }, ...draft.evidence.slice(1)],
    },
  });
  assert.equal((await (await predated.invoke()).json()).code, "invalid_evidence_source");

  const miscited = mockRun({
    caseDraft: { ...draft, debrief: draft.debrief.replace("E3", "E5") },
  });
  assert.equal((await (await miscited.invoke()).json()).code, "invalid_debrief_citations");
  assert.equal(miscited.calls.length, 2);
});

test("a timeline spanning midnight is ordered by full date and time", async () => {
  const { calls, invoke } = mockRun({
    caseDraft: {
      ...draft,
      evidence: [
        { ...draft.evidence[0], source: "Meren Events records · 2027-03-15 08:10",
          event: { ...draft.evidence[0].event, date: "2027-03-15", time: "08:00" } },
        ...draft.evidence.slice(1),
      ],
    },
  });
  assert.equal((await (await invoke()).json()).status, "published");
  const payload = calls.at(-1)!.body.p_payload as { timeline: { time: string }[] };
  assert.equal(payload.timeline[0].time, "2027-03-14 17:52");
  assert.equal(payload.timeline.at(-1)!.time, "2027-03-15 08:00");
});

test("Gemini rate limits leave publication available for a later retry", async () => {
  const { calls, invoke } = mockRun({ geminiStatus: 429 });
  const response = await invoke();
  assert.equal(response.status, 503);
  assert.equal(calls.length, 3);
});

test("a timed-out Gemini call reports its stage and keeps the case unpublished", async () => {
  const { calls, invoke } = mockRun({
    geminiError: new DOMException("Timed out", "TimeoutError"),
  });
  const response = await invoke();
  assert.equal(response.status, 503);
  assert.deepEqual(await response.json(), {
    status: "retry_pending",
    stage: "draft",
    code: "gemini_timeout",
  });
  assert.equal(calls.length, 3);
});

test("recovers from a Gemini 503 with a fallback model and still reviews the draft", async () => {
  const { calls, invoke } = mockRun({ firstGeminiStatus: 503 });
  assert.deepEqual(await (await invoke()).json(), { status: "published", day });
  assert.equal(calls[1].route, "gemini-3.8-flash:generateContent");
  assert.equal(calls[2].route, "gemini-3.5-flash-lite:generateContent");
  assert.deepEqual(calls[1].body.systemInstruction, calls[2].body.systemInstruction);
  assert.notDeepEqual(calls[2].body.systemInstruction, calls[3].body.systemInstruction);
  assert.equal(calls[4].route, "jury_publish_daily_case");
});

test("a flagged draft is revised once and published when the revision passes", async () => {
  const revised = { ...draft, title: "A Late Arrival, Revised" };
  const { calls, invoke } = mockRun({ approvals: [false, true], revisedDraft: revised });
  assert.deepEqual(await (await invoke()).json(), { status: "published", day });
  const instructions = calls
    .filter((call) => call.route.endsWith(":generateContent"))
    .map((call) => String((call.body.systemInstruction as { parts: { text: string }[] }).parts[0].text).slice(0, 11));
  assert.deepEqual(instructions, ["You write o", "You review ", "You revise ", "You review "]);
  const reviserInput = JSON.parse(
    String((calls[3].body.contents as { parts: { text: string }[] }[])[0].parts[0].text),
  );
  assert.equal(reviserInput.review.fairness, false);
  assert.equal(reviserInput.draft.title, draft.title);
  assert.equal((calls.at(-1)!.body.p_payload as { title: string }).title, revised.title);
});

test("the art brief travels with the case, and a weak one is dropped without failing", async () => {
  const good = mockRun();
  await good.invoke();
  const payload = good.calls.at(-1)!.body.p_payload as {
    art_brief: { scene: string; alt: string };
    difficulty: string;
  };
  assert.equal(payload.art_brief.scene, draft.artBrief.scene);
  assert.equal(payload.difficulty, "Weekly case");

  const weak = mockRun({ caseDraft: { ...draft, artBrief: { scene: "short", alt: "x" } } });
  assert.equal((await (await weak.invoke()).json()).status, "published");
  assert.equal("art_brief" in (weak.calls.at(-1)!.body.p_payload as object), false);
});
