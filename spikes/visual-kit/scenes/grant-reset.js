// Step-through: the 15 s reconfiguration resets the uplink grant; the queue builds on the dish.
// Each chip is 5 KB of video data. Chips keep their id, so they slide forward and leave from the front.
const CHUNK = 5;
Kit.scene({
  title: "Grant reset at 12:00:27",
  size: [640, 330],
  phases: ["Raised grant", "Reset", "Queue builds"],
  params: { app: { label: "App makes per frame", options: [10, 15, 20], value: 15, unit: "KB" } },
  predict: "With the app at 15 KB per frame, how big is the queue at frame 6 after the reset?",
  init: () => ({ frame: -3, grant: 30, chips: [], next: 0 }),
  start: { caption: "Before the reset the grant is 30 KB per frame, more than the app makes, so nothing waits.", phase: "Raised grant" },
  step(s, p) {
    if (s.frame >= 9) return null;
    s.frame += 1;
    const reset = s.frame === 1;
    if (s.frame >= 1) s.grant = 10;
    const before = s.chips.length * CHUNK;
    for (let k = 0; k < p.app / CHUNK; k++) s.chips.push({ id: s.next++ });
    s.chips.splice(0, Math.min(s.chips.length, s.grant / CHUNK));
    const q = s.chips.length * CHUNK;
    return {
      phase: s.frame < 1 ? "Raised grant" : reset ? "Reset" : "Queue builds",
      focus: reset ? ["grant", "out", "sat"] : undefined,
      caption: reset
        ? "12:00:27. Reconfiguration: the grant drops back to the default 10 KB per frame."
        : s.frame < 1
        ? "The grant is bigger than what the app makes. Everything leaves in the same frame."
        : `Frame ${s.frame} after the reset: ${p.app - s.grant} KB more arrives than may leave.`,
      rules: [
        Kit.rule("queue", `${before} + ${p.app} - ${s.grant}`, q, "KB"),
        Kit.rule("wait", `${q} / ${s.grant} * 1.33`, (q / s.grant) * 1.33, "ms"),
      ],
    };
  },
  draw(d, s, ctx) {
    const c = d.color, q = s.chips.length * CHUNK;
    d.node("app", { x: 64, y: 82, w: 96, label: "App", sub: `${ctx.p.app} KB per frame`, color: c.teal });
    d.arrow("in", { from: [116, 82], to: [168, 82], color: c.teal, flow: true });
    d.queue("queue", { x: 180, y: 66, w: 300, h: 32, capacity: 18, label: `Queue on the dish: ${q} KB`,
      items: s.chips.map((k) => ({ id: k.id, color: c.saffron })), showFront: false });
    d.arrow("out", { from: [492, 82], to: [536, 82], color: c.iris, flow: true });
    d.badge("grant", { x: 514, y: 44, text: `grant ${s.grant} KB`, color: c.iris, changed: ctx.changed((x) => x.grant) });
    d.node("sat", { x: 586, y: 82, w: 84, label: "Satellite", color: c.iris });
    d.plot("hist", { x: 64, y: 170, w: 470, h: 120, xMax: 12, yMax: 90, yTicks: [0, 45, 90], yLabel: "Queue (KB)", xLabel: "frames",
      series: [{ name: "", values: ctx.series((x) => x.chips.length * CHUNK), unit: "KB", color: c.saffron }],
      marks: [{ x: 4, label: "reset :27" }] });
  },
});
