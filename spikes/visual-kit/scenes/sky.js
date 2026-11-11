// Freeform: satellites cross the sky; every 15 s the scheduler reassigns the dish. No built-in chart used.
function satellite(d, key, x, y, active) {
  d.group(key, { x, y }, (g) => {
    g.rect("panelL", { x: -22, y: -5, w: 14, h: 10, r: 1, fill: g.color.c[0], opacity: active ? 1 : 0.5 });
    g.rect("panelR", { x: 8, y: -5, w: 14, h: 10, r: 1, fill: g.color.c[0], opacity: active ? 1 : 0.5 });
    g.circle("body", { x: 0, y: 0, r: 6, fill: active ? g.color.fg : g.color.muted });
  });
}
function clock(d, key, x, y, sec) {
  d.group(key, { x, y }, (g) => {
    g.circle("face", { x: 0, y: 0, r: 34, fill: "none", stroke: g.color.border, strokeWidth: 2 });
    [12, 27, 42, 57].forEach((m) => {
      const a = (m / 60) * 2 * Math.PI - Math.PI / 2;
      g.circle("m" + m, { x: 28 * Math.cos(a), y: 28 * Math.sin(a), r: 3.5, fill: g.color.warn });
    });
    const a = (sec / 60) * 360;
    g.group("hand", { rotate: a }, (h) => h.line("l", { from: [0, 0], to: [0, -26], stroke: g.color.fg, strokeWidth: 2.5 }));
    g.text("t", { x: 0, y: 50, text: `:${String(sec % 60).padStart(2, "0")}`, anchor: "middle", size: 13, mono: true });
  });
}
Kit.scene({
  title: "Every 15 seconds, a new satellite",
  size: [640, 280],
  stepMs: 700,
  init: () => ({ sec: 5 }),
  start: { caption: "The dish talks to the bright satellite. Watch the clock reach the yellow marks." },
  step(s) {
    if (s.sec >= 45) return null;
    s.sec += 1;
    const resched = [12, 27, 42].includes(s.sec);
    return { caption: resched ? `:${s.sec}. Reconfiguration: the dish is handed to another satellite, everywhere at once.` : "Satellites keep moving; the assignment stays put until the next mark." };
  },
  draw(d, s, ctx) {
    const c = d.color;
    d.path("horizon", { d: "M20,240 Q320,200 620,240", stroke: c.border, strokeWidth: 2 });
    d.node("dish", { x: 320, y: 250, w: 70, h: 28, label: "Dish", color: c.c[1] });
    const slot = s.sec < 12 ? 0 : s.sec < 27 ? 1 : s.sec < 42 ? 2 : 3;
    const sats = [0, 1, 2, 3].map((k) => {
      const x = 640 - ((s.sec * 9 + k * 160 + 200) % 760) + 60;
      return { k, x, y: 70 + Math.pow((x - 320) / 320, 2) * 90 };
    });
    const active = sats.find((t) => t.k === (slot + 1) % 4) || sats[0];
    d.line("beam", { from: [320, 236], to: [active.x, active.y + 8], stroke: c.accent, strokeWidth: 2.5, dashed: "6 4" });
    sats.forEach((t) => satellite(d, "sat" + t.k, t.x, t.y, t === active));
    clock(d, "clock", 580, 60, s.sec);
    if ([12, 27, 42].includes(s.sec)) d.callout("re", { at: [active.x, active.y], dx: active.x > 320 ? -40 : 40, dy: 34, text: "handover" });
  },
});
