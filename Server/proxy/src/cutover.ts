// The proxy under the live Worker's own name, `scopa-ladder`, at cutover.
//
// That Worker declared two Durable Object classes (wrangler migrations v1 and v2), and the
// platform keeps their namespaces, so the script deployed under its name must still export
// classes by those names. These two are never reached: nothing binds them any more, and every
// table and the queue now live on the box. Keeping them, rather than adding a migration that
// deletes them, leaves `wrangler rollback` able to put the old Worker back with its storage.
import { DurableObject } from "cloudflare:workers";
import { type Env, proxy } from "./proxy.ts";

export class Room extends DurableObject {}
export class RankedQueue extends DurableObject {}

export default {
  fetch(request: Request, env: Env): Promise<Response> {
    return proxy(request, env);
  },
};
