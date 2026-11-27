import { timingSafeEqual } from "node:crypto";

// Illustrates weekly cases. The database lists cases without artwork; each
// gets one image from Gemini's image model in the app's house style, stored
// in a public Storage bucket and attached to the case. Failures leave the case
// in the queue for the next scheduled run.

type ReadEnv = (name: string) => string | undefined;
type Pending = {
  id: string;
  title: string;
  category?: string;
  summary?: string;
  art_brief?: { scene?: string; alt?: string } | null;
};

const bucket = "case-art";
const defaultImageModel = "gemini-2.5-flash-image";

/** The house style every case image shares, so the library looks like one set. */
export const houseStyle = [
  "Editorial illustration for a fictional jury game, a wide 16:9 cinematic still.",
  "Moody evening palette: deep navy and muted violet, with one warm apricot key light",
  "falling on the central object. Soft volumetric light, gentle film grain, painterly",
  "but clean shapes, quiet uncluttered edges so the image crops well on a card.",
  "No people's faces: at most a distant silhouette or a hand. No readable text, letters,",
  "numbers, signs, screens with writing, logos or brands. Nothing violent, gory or",
  "frightening. Not photorealistic.",
].join(" ");

export function artPrompt(c: Pending) {
  const scene = c.art_brief?.scene?.trim() ||
    `The setting of a ${c.category?.toLowerCase() ?? "civil"} dispute called "${c.title}": ${
      (c.summary ?? "").slice(0, 300)
    } Show the place and the one object at the heart of it, with no people.`;
  return `${houseStyle}\n\nScene: ${scene}`;
}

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

export function caseArtHandler(env: ReadEnv, fetcher: typeof fetch = fetch) {
  return async (request: Request) => {
    if (request.method !== "POST") {
      return new Response(null, { status: 405, headers: { Allow: "POST" } });
    }
    const token = env("DAILY_CASE_JOB_TOKEN");
    if (!token || token.length < 32 || !authorized(request, token)) {
      return Response.json({ status: "unauthorized" }, { status: 401 });
    }
    const url = env("SUPABASE_URL")?.replace(/\/$/, "");
    const key = serviceKey(env);
    const geminiKey = env("GEMINI_API_KEY");
    const model = env("GEMINI_IMAGE_MODEL") ?? defaultImageModel;
    if (!url || !key || !geminiKey || !/^[a-z0-9.-]+$/.test(model)) {
      return Response.json({ status: "failed", stage: "configuration" }, { status: 500 });
    }
    const auth: Record<string, string> = { apikey: key };
    if (!key.startsWith("sb_secret_")) auth.authorization = `Bearer ${key}`;

    const rpc = async (name: string, body: object = {}) => {
      const response = await fetcher(`${url}/rest/v1/rpc/${name}`, {
        method: "POST",
        headers: { ...auth, "content-type": "application/json" },
        body: JSON.stringify(body),
        signal: AbortSignal.timeout(10_000),
      });
      if (!response.ok) throw new Error(`database_http_${response.status}`);
      const text = await response.text();
      return text ? JSON.parse(text) : null;
    };

    let pending: Pending[];
    try {
      pending = await rpc("jury_cases_missing_art", { p_limit: 2 });
    } catch (error) {
      return Response.json({ status: "failed", stage: "lookup", error: String(error) }, { status: 502 });
    }
    if (!pending.length) return Response.json({ status: "idle" });

    // Creating the bucket is idempotent: an existing one answers with an error
    // we can ignore.
    await fetcher(`${url}/storage/v1/bucket`, {
      method: "POST",
      headers: { ...auth, "content-type": "application/json" },
      body: JSON.stringify({
        id: bucket,
        name: bucket,
        public: true,
        file_size_limit: 8 * 1024 * 1024,
        allowed_mime_types: ["image/png", "image/jpeg", "image/webp"],
      }),
      signal: AbortSignal.timeout(10_000),
    }).catch(() => undefined);

    const attached: string[] = [];
    const failed: { id: string; code: string }[] = [];
    for (const c of pending) {
      try {
        const response = await fetcher(
          `https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent`,
          {
            method: "POST",
            headers: { "content-type": "application/json", "x-goog-api-key": geminiKey },
            signal: AbortSignal.timeout(60_000),
            body: JSON.stringify({
              contents: [{ parts: [{ text: artPrompt(c) }] }],
              generationConfig: {
                responseModalities: ["IMAGE"],
                imageConfig: { aspectRatio: "16:9" },
              },
            }),
          },
        );
        if (!response.ok) throw new Error(`gemini_http_${response.status}`);
        const result = await response.json();
        const image = (result.candidates?.[0]?.content?.parts ?? [])
          .map((part: { inlineData?: { mimeType?: string; data?: string } }) => part.inlineData)
          .find((data: { mimeType?: string; data?: string } | undefined) =>
            data?.data && /^image\/(png|jpeg|webp)$/.test(data.mimeType ?? "")
          );
        if (!image) throw new Error("no_image");
        const bytes = Uint8Array.from(atob(image.data), (ch) => ch.charCodeAt(0));
        const extension = image.mimeType.split("/")[1].replace("jpeg", "jpg");
        const path = `${c.id}-${Date.now().toString(36)}.${extension}`;
        const upload = await fetcher(`${url}/storage/v1/object/${bucket}/${path}`, {
          method: "POST",
          headers: {
            ...auth,
            "content-type": image.mimeType,
            "cache-control": "max-age=31536000",
            "x-upsert": "true",
          },
          body: bytes,
          signal: AbortSignal.timeout(20_000),
        });
        if (!upload.ok) throw new Error(`storage_http_${upload.status}`);
        await rpc("jury_attach_case_art", {
          p_case: c.id,
          p_url: `${url}/storage/v1/object/public/${bucket}/${path}`,
          p_alt: c.art_brief?.alt ?? `An illustration for ${c.title}`,
        });
        attached.push(c.id);
      } catch (error) {
        const message = error instanceof Error ? error.message : "";
        failed.push({
          id: c.id,
          code: /^(no_image|(?:gemini|storage|database)_http_\d{3})$/.test(message)
            ? message
            : "request_failed",
        });
      }
    }
    return Response.json(
      { status: failed.length && !attached.length ? "retry_pending" : "done", attached, failed },
      { status: failed.length && !attached.length ? 503 : 200 },
    );
  };
}
