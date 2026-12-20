// The VS Code client for Bend: starts bolt's language server (`bolt lsp`) on
// stdio for .bend files. All the language work is in the server (../../src/lsp),
// and finding the binary is in locate.js, which knows nothing of vscode so a
// test can drive it (tests/locate.js).
const os = require("os");
const vscode = require("vscode");
const { LanguageClient } = require("vscode-languageclient/node");
const { locate, serverEnv } = require("./locate.js");

let client;
let proofOutput;

async function start() {
  // `bolt lsp`: the server stays on the cores, where this work is 2-5x
  // faster than on the GPU (src/lsp/bench). `bolt lsp` with no `--gpu` starts
  // itself again as `+RTS --gpu off -RTS lsp` (src/lsp/checker/exec.c), so
  // the launch passes no runtime options. No `transport`: stdio is the
  // default for a command, and naming it would only make the client append a
  // `--stdio` the server has no use for.
  const setting = vscode.workspace.getConfiguration("bend").get("server.path");
  const run = {
    command: locate({ setting }),
    args: ["lsp"],
    options: { env: serverEnv(process.env, os.homedir()) },
  };
  client = new LanguageClient("bend", "Bend", { run, debug: run },
    { documentSelector: [{ scheme: "file", language: "bend" }] });
  await client.start();
}

// start, and put a bolt that is missing or wrongly configured in front of the
// user rather than in a log they have no reason to open: locate's message
// names every path it tried.
async function launch() {
  try {
    await start();
  } catch (e) {
    vscode.window.showErrorMessage("bend: " + e.message);
  }
}

async function activate(context) {
  context.subscriptions.push(vscode.commands.registerCommand("bend.restartServer", async () => {
    // a server that already died cannot be stopped; start a fresh one anyway
    try {
      if (client) {
        await client.stop();
      }
    } catch (e) {
      console.error("bend: stopping the old server failed", e);
    }
    await launch();
  }));
  proofOutput = vscode.window.createOutputChannel("Bend proof actions");
  context.subscriptions.push(proofOutput);
  for (const action of ["find", "explain", "goal", "suggest"]) {
    context.subscriptions.push(vscode.commands.registerCommand(`bend.${action}`, async () => {
      const editor = vscode.window.activeTextEditor;
      if (!editor || editor.document.languageId !== "bend" || editor.document.uri.scheme !== "file") {
        vscode.window.showErrorMessage("Open a Bend file to use this action.");
        return;
      }
      if (!client || !client.isRunning()) {
        vscode.window.showErrorMessage("The Bend language server is not running. Run Bend: Restart Language Server.");
        return;
      }
      try {
        const query = editor.document.getText(editor.selection).trim();
        if (action === "find" && !query) {
          vscode.window.showInformationMessage("Select a conclusion or quantified signature to search open Bend files.");
          return;
        }
        const range = editor.document.getWordRangeAtPosition(editor.selection.active, /\?[A-Za-z_]\w*/);
        const hole = range ? editor.document.getText(range) : "";
        const result = await client.sendRequest(`bolt/${action}`, {
          textDocument: { uri: editor.document.uri.toString() },
          ...(action === "find" ? { query } : { hole }),
        });
        if (!result || typeof result.text !== "string") {
          throw new Error("The server returned an invalid response.");
        }
        proofOutput.clear();
        proofOutput.appendLine(result.text || "No matching laws in open Bend files.");
        proofOutput.show(true);
      } catch (e) {
        vscode.window.showErrorMessage(`Bend ${action}: ${e.message}`);
      }
    }));
  }
  await launch();
}

function deactivate() {
  return client ? client.stop() : undefined;
}

module.exports = { activate, deactivate };
