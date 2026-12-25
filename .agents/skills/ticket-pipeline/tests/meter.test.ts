import { afterEach, expect, mock, spyOn, test } from "bun:test";
import { homedir } from "node:os";

mock.module("@earendil-works/pi-tui", () => ({ Text: class {} }));
const { default: meter } = await import(`${homedir()}/.pi/agent/extensions/meter.ts`);

afterEach(() => delete process.env.PIE_WORKER);

async function signals(events: [string, object][], { worker = true, mode = "tui" } = {}) {
  if (worker) process.env.PIE_WORKER = "1";
  const handlers: Record<string, Function> = {};
  meter({ registerMessageRenderer() {}, on: (n: string, h: Function) => (handlers[n] = h) });
  const written: string[] = [];
  const out = spyOn(process.stdout, "write").mockImplementation((s: any) => (written.push(String(s)), true));
  for (const [name, event] of events) await handlers[name]?.(event, { mode });
  out.mockRestore();
  return written.map((s) => {
    const p = Object.fromEntries(s.slice(7, -2).split(":").map((x) => [x.slice(0, x.indexOf("=")), x.slice(x.indexOf("=") + 1)]));
    expect(p.id).toBe("context");
    return Buffer.from(p.msg, "base64").toString();
  });
}
const compact = (tokensBefore: number): [string, object] => ["session_compact", { compactionEntry: { tokensBefore } }];

test("a worker reports each compaction with its count", async () =>
  expect(await signals([compact(151_000), compact(152_000)])).toEqual(["compacted 1 151000", "compacted 2 152000"]));
test("a worker reports a failed compaction", async () =>
  expect(await signals([["session_compact_failed", { aborted: false }]])).toEqual(["compact-failed"]));
test("a cancelled compaction is not a failure", async () =>
  expect(await signals([["session_compact_failed", { aborted: true }]])).toEqual([]));
test("silent when pi is used directly", async () => expect(await signals([compact(151_000)], { worker: false })).toEqual([]));
test("silent outside the terminal UI", async () => expect(await signals([compact(151_000)], { mode: "json" })).toEqual([]));
