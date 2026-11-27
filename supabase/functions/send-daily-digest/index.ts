import { digestHandler } from "./digest.ts";

Deno.serve(digestHandler((name) => Deno.env.get(name)));
