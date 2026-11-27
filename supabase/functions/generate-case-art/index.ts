import { caseArtHandler } from "./art.ts";

Deno.serve(caseArtHandler((name) => Deno.env.get(name)));
