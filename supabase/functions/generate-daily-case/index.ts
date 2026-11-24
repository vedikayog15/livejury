import { dailyCaseHandler } from "./daily_case.ts";

Deno.serve(dailyCaseHandler((name) => Deno.env.get(name)));
