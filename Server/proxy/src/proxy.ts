// The Worker's old address, kept alive as a doorway to the Rust server.
//
// 1.4 and 1.5 have `scopa-ladder.quentin-vedrenne.workers.dev` built in and no way to be told
// otherwise, so at cutover that Worker stops answering for itself and forwards everything,
// HTTP and table sockets alike, to the server on the box. Old builds keep working on the same
// data, and nobody is forced to update. See Docs/MultiplayerServer.md §3, "The transition".
//
// Three headers go with each request:
//   X-Forwarded-Host  the host the phone asked for: invitation links for an old build must
//                     stay on it, the only host its entitlement opens
//   X-Client-IP       the phone's address, which the box would otherwise see as Cloudflare's
//   X-Scopa-Proxy     the shared secret that makes the server believe X-Client-IP
// Whatever the phone sent under the last two names is thrown away first.

export interface Env {
  /** The Rust server's public host, e.g. scopa.example.com. Never the box's own address. */
  NEW_HOST: string;
  /** Shared with the server's SCOPA_PROXY_SECRET. Set with `wrangler secret put PROXY_SECRET`. */
  PROXY_SECRET?: string;
}

/** The same request, addressed to the server, carrying what the server needs to know. */
export function forwarded(request: Request, env: Env): Request {
  const original = new URL(request.url);
  const url = new URL(request.url);
  url.protocol = "https:";
  url.hostname = env.NEW_HOST;
  url.port = "";
  const headers = new Headers(request.headers);
  for (const name of ["x-scopa-proxy", "x-client-ip", "x-forwarded-host"]) headers.delete(name);
  headers.set("X-Forwarded-Host", original.host);
  headers.set("X-Client-IP", request.headers.get("CF-Connecting-IP") ?? "");
  if (env.PROXY_SECRET) headers.set("X-Scopa-Proxy", env.PROXY_SECRET);
  // A redirect is the server's to give the phone, not this Worker's to follow. `duplex` is
  // what a streamed body needs outside Workers (the tests run on node); Workers ignore it.
  const init = { method: request.method, headers, body: request.body, redirect: "manual", duplex: "half" };
  return new Request(url, init as RequestInit);
}

/** Forwards one request. A web socket upgrade passes through: the answer carries the socket. */
export async function proxy(request: Request, env: Env): Promise<Response> {
  try {
    return await fetch(forwarded(request, env));
  } catch {
    // Old builds read any refusal as "the ladder is not answering" and try again later.
    return new Response(JSON.stringify({ error: "something went wrong" }), {
      status: 502,
      headers: { "content-type": "application/json" },
    });
  }
}
