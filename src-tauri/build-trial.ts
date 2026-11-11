// Throwaway: builds the visual, the engine binary and the UI bundle that Tauri packages.
import { $ } from "bun";
const root = import.meta.dir + "/..";
process.chdir(root);
await $`mkdir -p .trial src-tauri/binaries src-tauri/ui`;
const inner = await $`bun spikes/visual-kit/build.ts spikes/visual-kit/scenes/grant-reset.js`.text();
const harness = `<script>
// Keeps the host frame's height right, and lets a test run code inside the sandbox via postMessage.
new ResizeObserver(() => parent.postMessage({__t:"height",h:document.documentElement.scrollHeight},"*")).observe(document.documentElement);
addEventListener("message", async (e) => {
  if (e.data?.__t !== "harness") return;
  let value; try { value = await new Function("return (async () => { " + e.data.js + " })()")(); } catch (err) { value = {error:String(err)}; }
  parent.postMessage({__t:"harness-result",id:e.data.id,value},"*");
});
</script>`;
await Bun.write(".trial/grant-reset.html", `<!doctype html><html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><style>html,body{margin:0;padding:4px;background:transparent}</style></head><body>${inner}${harness}</body></html>`);
await $`bun build --compile --minify src/engine.ts --outfile src-tauri/binaries/engine-aarch64-apple-darwin`.quiet();
await $`bun build src/client/index.html --outdir src-tauri/ui --minify`.quiet();
console.log("ok");
