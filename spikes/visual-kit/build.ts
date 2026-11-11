// Bundle the kit (minified) with one scene into a self-contained HTML snippet for html_render.
// usage: bun build.ts scenes/x.js [more.js ...] > out.html
const kit = await Bun.build({ entrypoints: [import.meta.dir + "/kit.js"], minify: true });
const kitJs = await kit.outputs[0].text();
const scenes = await Promise.all(Bun.argv.slice(2).map((f) => Bun.file(f).text()));
const body = scenes.map((s) => `<script>${s}</script>`).join("\n<div style=\"height:16px\"></div>\n");
process.stdout.write(`<script>${kitJs}</script>\n${body}\n`);
