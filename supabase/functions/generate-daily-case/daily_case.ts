import { timingSafeEqual } from "node:crypto";
import {
  caseReviewerInstruction,
  caseReviserInstruction,
  caseWriterInstruction,
} from "./prompts.ts";

const defaultModel = "gemini-3.8-flash";
const liteModel = "gemini-3.5-flash-lite";
const retryableGeminiError = /^gemini_(?:timeout|connection_failed|http_(?:404|408|429|5\d{2}))$/;
// One theme a week, so consecutive cases explore different ground.
const themes = [
  ["Civil", "a disputed service deadline"],
  ["Criminal", "an item reported stolen from a community equipment workshop, where members routinely loan and return tools"],
  ["Civil", "damage to rented property"],
  ["Criminal", "an alleged nonviolent property damage incident"],
  ["Civil", "a disagreement about a refund or deposit"],
  ["Civil", "a custom order that differs from the agreement"],
  ["Criminal", "money missing from a shared fund, such as a club kitty or a charity collection"],
  ["Civil", "a disputed fee for work already completed"],
  ["Civil", "a promise between friends or neighbours that one side says was never a firm agreement"],
  ["Criminal", "an accusation of taking credit or copying work, framed as dishonest use of another person's property"],
  ["Civil", "an event, trip or performance that did not go as advertised"],
  ["Criminal", "a pet, plant or animal harmed or lost while in someone else's care, without cruelty"],
  ["Civil", "a shared purchase or co-owned item that one person sold or kept"],
  ["Civil", "a small business and a customer who disagree about what was promised online"],
];

const briefFields = {
  title: [8, 64],
  subtitle: [15, 110],
  summary: [170, 1100],
  question: [20, 180],
  parties: [12, 130],
  debrief: [100, 900],
} as const;
const eventFields = { date: [10, 10], time: [5, 5], title: [5, 70], body: [20, 225] } as const;
const artFields = { scene: [20, 420], alt: [5, 140] } as const;
const exhibitFields = {
  title: [6, 75],
  source: [10, 140],
  summary: [14, 150],
  content: [70, 900],
  caution: [20, 300],
} as const;

function objectSchema(properties: Record<string, unknown>) {
  return {
    type: "object",
    properties,
    required: Object.keys(properties),
    additionalProperties: false,
  };
}

function textSchema(fields: Record<string, readonly number[]>) {
  return Object.fromEntries(
    Object.keys(fields).map((key) => [key, { type: "string" }]),
  );
}

const draftSchema = objectSchema({
  ...textSchema(briefFields),
  artBrief: objectSchema(textSchema(artFields)),
  evidence: {
    type: "array",
    minItems: 4,
    maxItems: 4,
    items: objectSchema({
      ...textSchema(exhibitFields),
      kind: { type: "string", enum: ["document", "witness"] },
      event: objectSchema(textSchema(eventFields)),
    }),
  },
});

const reviewChecks = [
  "content",
  "originality",
  "timeline",
  "evidence",
  "fairness",
  "debrief",
];
const reviewSchema = objectSchema({
  unsupportedClaims: { type: "array", maxItems: 8, items: { type: "string" } },
  ...Object.fromEntries(reviewChecks.map((check) => [check, { type: "boolean" }])),
});

function timestamp(date: string, time: string) {
  if (!/^\d{4}-\d{2}-\d{2}$/.test(date) || !/^(?:[01]\d|2[0-3]):[0-5]\d$/.test(time)) {
    return null;
  }
  const instant = new Date(`${date}T${time}:00Z`);
  return Number.isFinite(instant.getTime()) && instant.toISOString().startsWith(date)
    ? `${date} ${time}`
    : null;
}

function citesExhibits(text: string, minimum: number) {
  const citations = new Set(text.match(/\bE\d+\b/g));
  return citations.size >= minimum && [...citations].every((id) => /^E[1-4]$/.test(id));
}

function readFields<T extends string>(
  value: unknown,
  fields: Record<T, readonly [number, number]>,
) {
  if (!value || typeof value !== "object") throw new Error("invalid_draft");
  const input = value as Record<string, unknown>;
  const result = {} as Record<T, string>;
  for (const key of Object.keys(fields) as T[]) {
    const field = input[key];
    const [min, max] = fields[key];
    if (typeof field !== "string") throw new Error("invalid_draft");
    const cleaned = field.trim();
    if (
      cleaned.length < min || cleaned.length > max ||
      /https?:\/\/|www\.|[\w.+-]+@[\w.-]+\.[a-z]{2,}|<\/?[a-z][^>]*>/i.test(cleaned)
    ) {
      throw new Error("invalid_draft");
    }
    result[key] = cleaned;
  }
  return result;
}

function validateDraft(value: unknown, category: string) {
  const brief = readFields(value, briefFields);
  const { evidence: exhibits } = value as Record<string, unknown>;
  if (!Array.isArray(exhibits) || exhibits.length !== 4 ||
      !brief.question.endsWith("?")) {
    throw new Error("invalid_draft");
  }
  const events: { at: string; title: string; body: string }[] = [];
  const excerpts = new Set<string>();
  const evidence = exhibits.map((exhibit, index) => {
    const fields = readFields(exhibit, exhibitFields);
    excerpts.add(fields.content.toLowerCase());
    const { kind } = exhibit;
    if (kind !== "document" && kind !== "witness") {
      throw new Error("invalid_evidence_kind");
    }
    const event = readFields(exhibit.event, eventFields);
    const eventAt = timestamp(event.date, event.time);
    if (!eventAt || event.body.includes("\n")) {
      throw new Error("invalid_timeline");
    }
    const sourceDate = /^.+ · (\d{4}-\d{2}-\d{2}) (\d{2}:\d{2})$/.exec(fields.source);
    const sourceAt = sourceDate && timestamp(sourceDate[1], sourceDate[2]);
    if (!sourceAt || sourceAt < eventAt) throw new Error("invalid_evidence_source");
    const id = `E${index + 1}`;
    events.push({ at: eventAt, title: event.title, body: `${event.body} (${id})` });
    return {
      ...fields,
      content: `${eventAt} — ${event.body}\n\n${fields.content}`,
      kind,
      id,
    };
  });
  if (
    new Set(evidence.map((item) => item.title.toLowerCase())).size !== 4 ||
    excerpts.size !== 4 ||
    new Set(evidence.map((item) => item.kind)).size !== 2
  ) {
    throw new Error("invalid_evidence_mix");
  }
  if (new Set(events.map((event) => event.at)).size !== events.length) {
    throw new Error("invalid_timeline");
  }
  const multipleDays = new Set(events.map((event) => event.at.slice(0, 10))).size > 1;
  const timeline = events.sort((a, b) => a.at.localeCompare(b.at)).map((event) => ({
    time: multipleDays ? event.at : event.at.slice(11),
    title: event.title,
    body: event.body,
  }));
  if (!citesExhibits(brief.debrief, 2)) {
    throw new Error("invalid_debrief_citations");
  }
  // The art brief only steers the illustration; a weak one is dropped rather
  // than costing the week its case.
  let artBrief: Record<string, string> | undefined;
  try {
    artBrief = readFields((value as Record<string, unknown>).artBrief, artFields);
  } catch {
    artBrief = undefined;
  }
  return {
    ...brief,
    ...(artBrief ? { art_brief: artBrief } : {}),
    category,
    minutes: 18,
    difficulty: "Weekly case",
    timeline,
    evidence,
  };
}

function authorized(request: Request, token: string) {
  const provided = request.headers.get("x-livejury-job-token") ?? "";
  const encoder = new TextEncoder();
  const received = encoder.encode(provided);
  const expected = encoder.encode(token);
  return received.length === expected.length && timingSafeEqual(received, expected);
}

type ReadEnv = (name: string) => string | undefined;
type DailyContext = {
  day: string;
  published: boolean;
  recent: { title: string; question: string; summary: string }[];
};

function serviceKey(env: ReadEnv) {
  const namedKeys = env("SUPABASE_SECRET_KEYS");
  return (namedKeys && JSON.parse(namedKeys).default) ||
    env("SUPABASE_SERVICE_ROLE_KEY");
}

export function dailyCaseHandler(env: ReadEnv, fetcher: typeof fetch = fetch) {
  return async (request: Request) => {
    if (request.method !== "POST") {
      return new Response(null, { status: 405, headers: { Allow: "POST" } });
    }
    const token = env("DAILY_CASE_JOB_TOKEN");
    if (!token || token.length < 32 || !authorized(request, token)) {
      return Response.json({ status: "unauthorized" }, { status: 401 });
    }
    const preview = new URL(request.url).searchParams.get("preview") === "1";

    let stage = "configuration";
    try {
      const url = env("SUPABASE_URL");
      const key = serviceKey(env);
      const geminiKey = env("GEMINI_API_KEY");
      const geminiModel = env("GEMINI_MODEL") ?? defaultModel;
      if (!url || !key || !geminiKey || !/^gemini-[a-z0-9.-]+$/.test(geminiModel)) {
        throw new Error("missing_configuration");
      }
      const headers: Record<string, string> = {
        "content-type": "application/json",
        apikey: key,
      };
      if (!key.startsWith("sb_secret_")) headers.authorization = `Bearer ${key}`;

      async function rpc(name: string, body: object = {}) {
        const response = await fetcher(`${url}/rest/v1/rpc/${name}`, {
          method: "POST",
          headers,
          body: JSON.stringify(body),
          signal: AbortSignal.timeout(5_000),
        });
        if (!response.ok) throw new Error(`database_http_${response.status}`);
        return response.json();
      }

      async function requestGemini(
        model: string,
        instruction: string,
        input: string,
        schema: object,
        timeout: number,
      ) {
        const endpoint = "https://generativelanguage.googleapis.com/v1beta/models";
        const response = await fetcher(`${endpoint}/${model}:generateContent`, {
          method: "POST",
          headers: { "content-type": "application/json", "x-goog-api-key": geminiKey! },
          signal: AbortSignal.timeout(timeout),
          body: JSON.stringify({
            systemInstruction: { parts: [{ text: instruction }] },
            contents: [{ parts: [{ text: input }] }],
            generationConfig: {
              responseMimeType: "application/json",
              responseJsonSchema: schema,
              thinkingConfig: { thinkingLevel: "LOW" },
              maxOutputTokens: 4096,
            },
            safetySettings: [
              "HARM_CATEGORY_HARASSMENT",
              "HARM_CATEGORY_HATE_SPEECH",
              "HARM_CATEGORY_SEXUALLY_EXPLICIT",
              "HARM_CATEGORY_DANGEROUS_CONTENT",
            ].map((category) => ({ category, threshold: "BLOCK_LOW_AND_ABOVE" })),
          }),
        }).catch((error: unknown) => {
          const name = error instanceof Error ? error.name : "";
          throw new Error(name === "TimeoutError" || name === "AbortError"
            ? "gemini_timeout"
            : "gemini_connection_failed");
        });
        if (!response.ok) throw new Error(`gemini_http_${response.status}`);
        const completion = await response.json().catch(() => {
          throw new Error("gemini_invalid_response");
        });
        const candidate = completion.candidates?.[0];
        if (candidate?.finishReason !== "STOP" || !Array.isArray(candidate.content?.parts)) {
          throw new Error("generation_incomplete");
        }
        const text = candidate.content.parts
          .filter((part: { thought?: boolean }) => !part.thought)
          .map((part: { text?: string }) => part.text ?? "")
          .join("");
        try {
          return JSON.parse(text);
        } catch {
          throw new Error("gemini_invalid_json");
        }
      }

      async function generate(instruction: string, input: string, schema: object) {
        try {
          return await requestGemini(geminiModel, instruction, input, schema, 30_000);
        } catch (error) {
          if (!(error instanceof Error) || !retryableGeminiError.test(error.message)) {
            throw error;
          }
          const fallback = geminiModel === liteModel ? defaultModel : liteModel;
          console.warn("daily_case_gemini_fallback", stage, error.message, fallback);
          return requestGemini(fallback, instruction, input, schema, 25_000);
        }
      }

      stage = "lookup";
      const context: DailyContext = await rpc("jury_daily_case_context");
      if (context.published === true && !preview) {
        return Response.json({ status: "already_published", day: context.day });
      }
      const weekIndex = Math.floor(Date.parse(context.day) / (7 * 86_400_000));
      const [category, theme] = themes[weekIndex % themes.length];

      stage = "draft";
      let draft = await generate(
        caseWriterInstruction,
        JSON.stringify({ category, theme, recent: context.recent }),
        draftSchema,
      );
      let payload = validateDraft(draft, category);

      const reviewIssue = async () => {
        const review = await generate(
          caseReviewerInstruction,
          JSON.stringify({ case: payload, recent: context.recent }),
          reviewSchema,
        );
        const issue = reviewChecks.find((check) => review?.[check] !== true) ??
          (Array.isArray(review?.unsupportedClaims) && review.unsupportedClaims.length === 0
            ? null
            : "unsupported_claims");
        return { review, issue };
      };

      stage = "review";
      let { review, issue } = await reviewIssue();
      if (issue) {
        // A weekly case is worth one careful revision before giving up.
        stage = "revise";
        draft = await generate(
          caseReviserInstruction,
          JSON.stringify({ category, theme, draft, review, recent: context.recent }),
          draftSchema,
        );
        payload = validateDraft(draft, category);
        stage = "review";
        ({ review, issue } = await reviewIssue());
      }
      if (issue) {
        return Response.json({ status: "draft_rejected", day: context.day, issue }, { status: 422 });
      }
      if (preview) {
        return Response.json({ status: "preview", day: context.day, case: payload });
      }

      stage = "publish";
      const published = await rpc("jury_publish_daily_case", {
        p_day: context.day,
        p_payload: payload,
      });
      return Response.json({
        status: published ? "published" : "already_published",
        day: context.day,
      });
    } catch (error) {
      const message = error instanceof Error ? error.message : "";
      const code = /^(missing_configuration|invalid_\w+|generation_incomplete|gemini_(?:timeout|connection_failed|invalid_response|invalid_json)|(?:gemini|database)_http_\d{3})$/.test(message)
        ? message
        : "request_failed";
      console.warn("daily_case_failed", stage, code);
      return Response.json({ status: "retry_pending", stage, code }, { status: 503 });
    }
  };
}
