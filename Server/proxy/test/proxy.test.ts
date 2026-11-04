// The proxy's one job, checked without Cloudflare: the same request, sent to the box, with
// the three headers the server reads, and nothing a phone could forge in their place.
import { test } from "node:test";
import assert from "node:assert/strict";
import { forwarded, proxy } from "../src/proxy.ts";

const env = { NEW_HOST: "scopa.example.com", PROXY_SECRET: "s3cret" };
const OLD = "https://scopa-ladder.quentin-vedrenne.workers.dev";

test("a call goes to the new host with its path, query, method and body", async () => {
  const request = new Request(`${OLD}/v1/daily/2026-10-01?player=G%3Aanna`, { headers: { "X-Scopa-Ladder": "2" } });
  const out = forwarded(request, env);
  assert.equal(out.url, "https://scopa.example.com/v1/daily/2026-10-01?player=G%3Aanna");
  assert.equal(out.method, "GET");
  assert.equal(out.headers.get("x-scopa-ladder"), "2");
  const post = forwarded(new Request(`${OLD}/v1/rooms`, { method: "POST", body: '{"host":"gc:1","name":"Ada"}' }), env);
  assert.equal(post.method, "POST");
  assert.equal(await post.text(), '{"host":"gc:1","name":"Ada"}');
});

test("the server is told the old host, the phone's address and the secret", () => {
  const request = new Request(`${OLD}/v1/rooms`, { headers: { "CF-Connecting-IP": "203.0.113.7" } });
  const out = forwarded(request, env);
  assert.equal(out.headers.get("x-forwarded-host"), "scopa-ladder.quentin-vedrenne.workers.dev");
  assert.equal(out.headers.get("x-client-ip"), "203.0.113.7");
  assert.equal(out.headers.get("x-scopa-proxy"), "s3cret");
});

test("what a phone sends under those names is thrown away", () => {
  const forged = { "X-Scopa-Proxy": "guess", "X-Client-IP": "10.0.0.1", "X-Forwarded-Host": "evil.example" };
  const out = forwarded(new Request(`${OLD}/v1/health`, { headers: forged }), { NEW_HOST: "scopa.example.com" });
  assert.equal(out.headers.get("x-scopa-proxy"), null);
  assert.equal(out.headers.get("x-client-ip"), "");
  assert.equal(out.headers.get("x-forwarded-host"), "scopa-ladder.quentin-vedrenne.workers.dev");
});

test("a socket upgrade keeps its headers, and the socket path its query", () => {
  const upgrade = { Upgrade: "websocket", Connection: "Upgrade", "Sec-WebSocket-Key": "dGhlIHNhbXBsZSBub25jZQ==", "Sec-WebSocket-Version": "13" };
  const out = forwarded(new Request(`${OLD}/v1/rooms/K7QM/socket?player=gc%3AT1&name=Ada`, { headers: upgrade }), env);
  assert.equal(out.url, "https://scopa.example.com/v1/rooms/K7QM/socket?player=gc%3AT1&name=Ada");
  assert.equal(out.headers.get("upgrade"), "websocket");
  assert.equal(out.headers.get("sec-websocket-key"), "dGhlIHNhbXBsZSBub25jZQ==");
});

test("a box that does not answer is a refusal, not a crash", async () => {
  const saved = globalThis.fetch;
  globalThis.fetch = async () => { throw new Error("connection refused"); };
  try {
    const answer = await proxy(new Request(`${OLD}/v1/health`), env);
    assert.equal(answer.status, 502);
    assert.deepEqual(await answer.json(), { error: "something went wrong" });
  } finally {
    globalThis.fetch = saved;
  }
});
