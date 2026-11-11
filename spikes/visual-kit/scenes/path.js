// Explorable figure: the Starlink path and why a ping cannot tell which direction is slow.
Kit.scene({
  title: "Where the delay goes",
  size: [640, 260],
  params: { up: { label: "Upload queue", min: 0, max: 40, step: 5, value: 20, unit: "ms" } },
  start: { caption: "Drag the upload queue. The ping only ever sees the total." },
  rules: (s, p) => [
    Kit.rule("one-way up", `15 + ${p.up}`, 15 + p.up, "ms"),
    Kit.rule("one-way down", "15", 15, "ms"),
    Kit.rule("RTT", `${15 + p.up} + 15`, 30 + p.up, "ms"),
  ],
  draw(d, s, ctx) {
    const c = d.color, hops = [["Laptop", 50], ["Dish", 160], ["Satellite", 320], ["Ground", 480], ["PoP", 590]];
    hops.forEach(([n, x], i) => d.node("h" + i, { x, y: 120, w: 92, label: n, color: i === 2 ? c.accent : c.border }));
    d.text("ku", { x: 240, y: 30, text: "Ku band", anchor: "middle", size: 12, color: c.muted });
    d.text("ka", { x: 400, y: 30, text: "Ka band", anchor: "middle", size: 12, color: c.muted });
    const t = Math.min(1, ctx.p.up / 40);
    d.arrow("up", { from: [60, 90], to: [580, 90], curve: -22 - 30 * t, color: c.warn, width: 2 + 3 * t, flow: true, label: `up ${15 + ctx.p.up} ms`, labelColor: c.warn });
    d.arrow("down", { from: [580, 150], to: [60, 150], curve: -22, color: c.c[1], flow: true, label: "down 15 ms", labelColor: c.c[1] });
    d.bar("q", { x: 130, y: 205, w: 60, h: 12, value: ctx.p.up, max: 40, unit: "ms", color: c.warn, label: "waits on the dish" });
    d.badge("rtt", { x: 470, y: 225, text: `ping says RTT ${30 + ctx.p.up} ms`, color: c.accent });
  },
});
