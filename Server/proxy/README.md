# The proxy Worker

1.4 and 1.5 have `scopa-ladder.quentin-vedrenne.workers.dev` built in. At cutover that
Worker stops answering for itself and forwards every request, table sockets included, to the
Rust server (`Rust/scopa-server`), so old builds keep working on the same data and nobody is
forced to update. This is that Worker, kept apart from the live one in `Server/src`, which
it never imports, changes or deploys.

- `src/proxy.ts`: the forwarding: the same request on `NEW_HOST`, with `X-Forwarded-Host`
  (the old host, so invitation links for old builds stay on it), `X-Client-IP` (the phone's
  address) and `X-Scopa-Proxy` (the shared secret that makes the server believe it). What a
  phone sends under those names is dropped first. A box that does not answer is a 502.
- `src/index.ts` + `wrangler.toml`: the proxy on a spare name, `scopa-proxy`, for the spike.
- `src/cutover.ts` + `wrangler.cutover.toml`: the same proxy under the live name. It still
  exports the two Durable Object classes the live Worker declared (as empty stubs, bound to
  nothing), so deploying it needs no migration and `wrangler rollback` brings the old Worker
  back as it was.

```sh
node --experimental-strip-types --test test/*.test.ts     # 5 tests, no Cloudflare needed
```

## The spike: prove it before cutover (M2's first step)

The open risk (§10.2) is whether Cloudflare's free plan carries a long-lived proxied socket.

1. The server deployed and healthy on its domain (`Rust/scopa-server/deploy/README.md`).
2. Here: set `NEW_HOST` in `wrangler.toml`, then
   `npx wrangler@4 secret put PROXY_SECRET` (the box's `SCOPA_PROXY_SECRET`) and
   `npx wrangler@4 deploy`.
3. On the box, add `scopa-proxy.<account>.workers.dev` to `legacy_hosts` in
   `/etc/scopa/scopa.toml` for the spike and restart, so links follow it as they will follow
   the real Worker's host.
4. Check, through `https://scopa-proxy.<account>.workers.dev`:
   - `curl …/v1/health` answers `{"ok":true}`; `curl -X POST …/v1/rooms -d
     '{"host":"t1","name":"T"}'` answers a link on the `scopa-proxy` host.
   - two sockets meet and relay (`websocat "wss://…/v1/rooms/<CODE>/socket?player=a&name=A"`
     and `…player=b&name=B`, then type `{"to":"all","data":"hi"}` in one), and stay up
     through two idle minutes with pings (Cloudflare cuts idle sockets at 100 s; the app
     pings every 25 s).
   - the server's log shows the phone's address, not Cloudflare's (`RUST_LOG=debug`).
   - a real relay game between two phones on a debug build whose `Ladder.baseURL` points at
     the spike host.
   - the Workers dashboard: requests counted per HTTP call and per socket opened, not per
     message.
5. Remove the spike host from `legacy_hosts` afterwards.

The cutover itself is step 7 of "Cutover" in `Rust/scopa-server/deploy/README.md`.
