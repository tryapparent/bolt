// lsp over real stdio, launched the way an editor launches it: spawned by
// node, whose child stdio are sockets, not pipes (a pipe-only test once hid
// that the server could not open /dev/stdin). Usage: node spawn.js <bolt.bin>
const { spawn } = require("child_process");
const path = require("path");

const server = spawn(process.argv[2], ["lsp"],
  { stdio: ["pipe", "pipe", "inherit"] });
let buf = Buffer.alloc(0);
const waiting = [], received = [];
server.stdout.on("data", (chunk) => {
  buf = Buffer.concat([buf, chunk]);
  for (;;) {
    const head = buf.indexOf("\r\n\r\n");
    if (head < 0) return;
    const len = Number(/Content-Length: (\d+)/.exec(buf.subarray(0, head).toString())[1]);
    if (buf.length < head + 4 + len) return;
    const msg = JSON.parse(buf.subarray(head + 4, head + 4 + len).toString());
    buf = buf.subarray(head + 4 + len);
    if (waiting.length) waiting.shift()(msg);
    else received.push(msg);
  }
});
const send = (o) => {
  const body = Buffer.from(JSON.stringify(o));
  server.stdin.write(Buffer.concat([Buffer.from(`Content-Length: ${body.length}\r\n\r\n`), body]));
};
const recv = () => received.length ? Promise.resolve(received.shift()) : new Promise((ok) => waiting.push(ok));
const fail = (why) => { console.error("FAIL: " + why); server.kill(); process.exit(1); };
setTimeout(() => fail("timed out"), 60000);

(async () => {
  const fixture = path.join(__dirname, "..", "fixtures", "mistyped.bend");
  // Preserve the client's URI while resolving imports by normalized path.
  const uri = require("url").pathToFileURL(fixture).href.replace("/mistyped.bend", "/extra/../mistyped.bend");
  send({ jsonrpc: "2.0", id: 1, method: "initialize", params: { note: "é€😀" } });
  const init = await recv();
  if (!init.result.capabilities.hoverProvider) fail("no hover capability");
  send({ jsonrpc: "2.0", method: "textDocument/didOpen",
    params: { textDocument: { uri, text: require("fs").readFileSync(fixture, "utf8") } } });
  const diags = (await recv()).params.diagnostics;
  if (diags.length !== 1 || diags[0].range.start.line !== 4) fail("diagnostics: " + JSON.stringify(diags));
  send({ jsonrpc: "2.0", id: 2, method: "textDocument/hover",
    params: { textDocument: { uri }, position: { line: 3, character: 5 } } });
  const hover = (await recv()).result;
  if (!hover || !hover.contents.value.includes("def f(xx: U32) -> String:")) fail("hover: " + JSON.stringify(hover));
  // Unsaved imports override disk, including edits that invalidate another
  // open file. Check and clear both diagnostics without saving either file.
  const fs = require("fs");
  const original = fs.readFileSync(fixture, "utf8");
  const sibling = path.join(path.dirname(fixture), "live.bend");
  const live = require("url").pathToFileURL(sibling).href;
  const change = (uri, text, version) => send({ jsonrpc: "2.0", method: "textDocument/didChange",
    params: { textDocument: { uri, version }, contentChanges: [{ text }] } });
  const published = async (target, error) => {
    const { method, params } = await recv();
    if (method !== "textDocument/publishDiagnostics" || params.uri !== target ||
        params.diagnostics.some(d => d.source === "bend") !== error)
      fail("unexpected diagnostics " + JSON.stringify(params).slice(0, 500));
  };
  const fixed = original.replace("-> String:", "-> U32:");
  change(uri, fixed, 2);
  await published(uri, false);
  const uses = "import Base\nimport ./mistyped.bend as D\n\n# é€😀\ndef use() -> U32:\n  D.f(0)\n";
  send({ jsonrpc: "2.0", method: "textDocument/didOpen",
    params: { textDocument: { uri: live, version: 1, text: uses } } });
  await published(live, false);
  change(uri, original, 3);
  await published(uri, true);
  await published(live, true);
  change(uri, fixed, 4);
  await published(uri, false);
  await published(live, false);
  send({ jsonrpc: "2.0", method: "textDocument/didClose", params: { textDocument: { uri } } });
  await published(uri, false);
  await published(live, true);
  send({ jsonrpc: "2.0", method: "textDocument/didOpen",
    params: { textDocument: { uri, version: 5, text: fixed } } });
  await published(uri, false);
  await published(live, false);
  const proof = "import Base\n\n# é€😀\nlaw same:\n  for n: Nat\n  {n == n : Nat}\n\ndef same(n):\n  ?step\n";
  const request = async action => {
    const method = "bolt/" + action;
    const params = { textDocument: { uri: live }, query: "{x == x : Nat}" };
    const id = action === "goal" ? 0 : action;
    send({ jsonrpc: "2.0", method, params });
    send({ jsonrpc: "2.0", id, method, params });
    const { result, id: reply } = await recv();
    if (reply !== id) fail("unexpected response to notification or wrong request id");
    if (!result?.ok || result.version !== 1 || result.command !== action) fail("bad " + action + " response");
    return result.data;
  };
  change(live, proof, 2);
  await published(live, true);
  if ((await request("find")).matches[0]?.name !== "same") fail("unsaved search");
  if ((await request("goal")).goals[0]?.name !== "step") fail("unsaved goal");
  if (!(await request("explain")).raw.includes("?step")) fail("unsaved explanation");
  if ((await request("suggest")).solutions[0] !== "{==}") fail("missing checked solution");
  change(live, proof.replace("n == n", "n == 0n"), 3);
  await published(live, true);
  if ((await request("suggest")).solutions.length) fail("suggested a false proof");
  // Split law and proof across two unsaved documents with an import alias.
  change(uri, proof.split("def same")[0], 6);
  await published(uri, true);
  change(live, "import Base\nimport ./mistyped.bend as L\n\ndef L.same(n):\n  ?step\n", 4);
  await published(live, true);
  if ((await request("goal")).goals[0]?.name !== "step") fail("aliased goal");
  if ((await request("suggest")).solutions[0] !== "{==}") fail("aliased suggestion");
  for (const target of [live, uri]) {
    send({ jsonrpc: "2.0", method: "textDocument/didClose", params: { textDocument: { uri: target } } });
    await published(target, false);
  }
  if (fs.readFileSync(fixture, "utf8") !== original || fs.existsSync(sibling)) fail("changed editor files");
  // a document longer than one read (65536 bytes), with chars of two, three
  // and four bytes: the server must ask for the body in parts and never for
  // more than the message holds, or it waits for bytes that are not coming
  const big = "file://" + path.join(__dirname, "..", "fixtures", "long.bend");
  const text = "import Base\n\n" + ("# é€😀 " + "x".repeat(70) + "\n").repeat(3000);
  if (Buffer.byteLength(text) < 3 * 65536) fail("the long document is not long");
  send({ jsonrpc: "2.0", method: "textDocument/didOpen", params: { textDocument: { uri: big, text } } });
  const long = await recv();
  if (long.method !== "textDocument/publishDiagnostics" || long.params.uri !== big)
    fail("long document: " + JSON.stringify(long).slice(0, 200));
  send({ jsonrpc: "2.0", id: 3, method: "shutdown" });
  await recv();
  send({ jsonrpc: "2.0", method: "exit" });
  server.on("exit", (code) => { console.log(code === 0 ? "ok" : "FAIL: exit " + code); process.exit(code === 0 ? 0 : 1); });
})();
