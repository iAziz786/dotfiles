const S = "/private/tmp/claude-501/-Users-aziz-Documents-github-com-selfhost-dev-selfhost/942dc7ef-d896-4f0b-bbcc-4aa56dbfc204/scratchpad/orch7337/e2e";
const LOG = `${S}/webhook_receiver.log`;
const PORT = Number(process.env.WEBHOOK_PORT || 31338);
const log = (entry: Record<string, unknown>) => {
  require("fs").appendFileSync(LOG, JSON.stringify({ ts: new Date().toISOString(), ...entry }) + "\n");
};
Bun.serve({
  port: PORT,
  hostname: "127.0.0.1",
  tls: { cert: Bun.file(`${S}/webhook_cert.pem`), key: Bun.file(`${S}/webhook_key.pem`) },
  async fetch(req) {
    const url = new URL(req.url);
    if (url.pathname === "/__health") return new Response("ok");
    const body = await req.text();
    log({ kind: "post", method: req.method, path: url.pathname, signature: req.headers.get("x-webhook-signature"), body });
    return Response.json({ ok: true });
  },
});
console.log(`webhook receiver (https) on ${PORT}`);
