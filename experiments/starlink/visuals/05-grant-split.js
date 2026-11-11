// Step-through: three dishes in one beam report their queues; the satellite fills small demands first, the heavy dish gets what is left.
const CAP = 30;
const IDS = ["A", "B", "C"];
const XS = { A: 110, B: 320, C: 530 };

function dish(d, key, x, y, color, label) {
  d.group(key, { x, y }, (g) => {
    g.path("bowl", { d: "M-26,-6 Q0,22 26,-6", stroke: color, strokeWidth: 3, fill: "none" });
    g.line("stem", { from: [0, 8], to: [0, 20], stroke: color, strokeWidth: 3 });
    g.text("l", { x: 0, y: 38, text: label, anchor: "middle", size: 14, weight: 600 });
  });
}

function satellite(d, key, x, y) {
  d.group(key, { x, y }, (g) => {
    g.rect("pl", { x: -40, y: -8, w: 26, h: 16, r: 2, fill: g.color.c[0] });
    g.rect("pr", { x: 14, y: -8, w: 26, h: 16, r: 2, fill: g.color.c[0] });
    g.circle("b", { x: 0, y: 0, r: 11, fill: g.color.fg });
  });
}

Kit.scene({
  title: "Splitting the uplink grants",
  size: [640, 340],
  phases: ["Report", "Grant", "Send"],
  params: { b: { label: "Dish B's app makes per frame", options: [5, 15], value: 5, unit: "KB" } },
  predict: "Dish C's app makes 40 KB per frame. How big is dish C's queue after it sends in frame 3?",
  init: () => ({ frame: 0, sub: 0, q: { A: 0, B: 0, C: 0 }, grant: null, report: null }),
  start: {
    caption: "Beam can carry 30 KB per frame. Rule: smallest report gets served first; the biggest gets what is left.",
    phase: "Report",
  },
  step(s, p) {
    if (s.frame >= 4 && s.sub === 3) return null;
    const make = { A: 2, B: p.b, C: 40 };
    if (s.sub === 0 || s.sub === 3) {
      s.frame += 1;
      s.sub = 1;
      s.grant = null;
      const before = { ...s.q };
      IDS.forEach((k) => (s.q[k] += make[k]));
      s.report = { ...s.q };
      return {
        phase: "Report",
        caption: `Frame ${s.frame}. Each app adds data; each dish reports its queue size to the satellite.`,
        rules: IDS.map((k) => Kit.rule(`${k} queue`, `${before[k]} + ${make[k]}`, s.q[k], "KB")),
      };
    }
    if (s.sub === 1) {
      s.sub = 2;
      let left = CAP;
      const order = [...IDS].sort((a, b) => s.report[a] - s.report[b]);
      const g = {};
      const rules = [];
      order.forEach((k) => {
        const before = left;
        g[k] = Math.min(s.report[k], left);
        left -= g[k];
        rules.push(
          g[k] === s.report[k]
            ? Kit.rule(`${k} gets`, `all of ${s.report[k]}`, g[k], "KB")
            : Kit.rule(`${k} gets`, `what is left, ${before}`, g[k], "KB")
        );
      });
      s.grant = g;
      return {
        phase: "Grant",
        caption: `Frame ${s.frame}. The satellite serves the smallest report first: ${order.join(", then ")}.`,
        rules,
      };
    }
    s.sub = 3;
    const before = { ...s.q };
    IDS.forEach((k) => (s.q[k] -= s.grant[k]));
    return {
      phase: "Send",
      caption: `Frame ${s.frame}. Each dish sends what it was granted. The rest keeps waiting on the dish.`,
      rules: IDS.map((k) => Kit.rule(`${k} queue`, `${before[k]} - ${s.grant[k]}`, s.q[k], "KB")),
    };
  },
  draw(d, s, ctx) {
    const c = d.color;
    const col = { A: c.c[1], B: c.c[4], C: c.warn };
    satellite(d, "sat", 320, 40);
    d.text("satl", { x: 375, y: 45, text: "Satellite", size: 13, color: c.muted });

    // Budget bar: 30 KB per frame, filled per dish.
    const bx = 170, bw = 300, by = 70;
    d.rect("budget", { x: bx, y: by, w: bw, h: 18, r: 3, fill: "none", stroke: c.border, strokeWidth: 1.5 });
    d.text("budl", { x: bx - 8, y: by + 14, text: "30 KB / frame", size: 12, color: c.muted, anchor: "end" });
    let off = 0;
    IDS.forEach((k) => {
      const v = s.grant ? s.grant[k] : 0;
      const w = (v / CAP) * bw;
      d.rect("seg" + k, { x: bx + off, y: by, w, h: 18, fill: col[k], opacity: 0.9 });
      if (w > 22) d.text("segt" + k, { x: bx + off + w / 2, y: by + 14, text: `${k} ${v}`, size: 11, anchor: "middle", color: c.fg });
      off += w;
    });

    IDS.forEach((k) => {
      const x = XS[k];
      dish(d, "dish" + k, x, 290, col[k], `Dish ${k}`);
      d.bar("q" + k, { x: x - 60, y: 225, w: 120, h: 16, value: s.q[k], max: 120, unit: "KB", color: col[k],
        label: "queue", changed: ctx.changed((st) => st.q[k]) });
      if (s.sub === 1 && s.report)
        d.arrow("rep" + k, { from: [x, 210], to: [320 + (x - 320) * 0.35, 100], dashed: true, color: c.muted,
          label: `I have ${s.report[k]} KB` });
      if (s.sub === 2 && s.grant)
        d.arrow("gr" + k, { from: [320 + (x - 320) * 0.35, 100], to: [x, 210], color: col[k], label: `send ${s.grant[k]} KB` });
    });
  },
});
