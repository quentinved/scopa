// The proxy on a spare name (`scopa-proxy`), for proving it before cutover: HTTP and a relay
// game through it to the box. See README.md.
import { type Env, proxy } from "./proxy.ts";

export default {
  fetch(request: Request, env: Env): Promise<Response> {
    return proxy(request, env);
  },
};
