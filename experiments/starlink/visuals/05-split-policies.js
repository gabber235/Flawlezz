// Explorable: same three dishes, same beam, three ways of splitting. Shows how much of each dish's data got out in 5 frames.
const CAP = 30, FRAMES = 5;
const IDS = ["A", "B", "C"];
const MAKE = { A: 2, B: 15, C: 40 };
const NAMES = ["Smallest first", "Biggest first", "Equal split"];

function split(report, policy) {
  const g = { A: 0, B: 0, C: 0 };
  let left = CAP;
  if (policy === 2) {
    // Water-filling: keep sharing what is left equally among dishes that still want more.
    let open = IDS.filter((k) => report[k] > 0);
    while (left > 1e-9 && open.length) {
      const share = left / open.length;
      open.forEach((k) => {
        const take = Math.min(share, report[k] - g[k]);
        g[k] += take;
        left -= take;
      });
      open = open.filter((k) => report[k] - g[k] > 1e-9);
    }
    return g;
  }
  const order = [...IDS].sort((a, b) => (policy === 0 ? report[a] - report[b] : report[b] - report[a]));
  order.forEach((k) => {
    g[k] = Math.min(report[k], left);
    left -= g[k];
  });
  return g;
}

function run(policy) {
  const q = { A: 0, B: 0, C: 0 }, sent = { A: 0, B: 0, C: 0 };
  let last;
  for (let f = 0; f < FRAMES; f++) {
    IDS.forEach((k) => (q[k] += MAKE[k]));
    last = split({ ...q }, policy);
    IDS.forEach((k) => { q[k] -= last[k]; sent[k] += last[k]; });
  }
  return { q, sent, last };
}

Kit.scene({
  title: "Three ways to split the beam",
  size: [640, 250],
  params: { policy: { label: "How the satellite splits", options: [0, 1, 2], value: 0, format: (v) => NAMES[v] } },
  start: { caption: "Beam carries 30 KB per frame. Each app keeps making data for 5 frames. Try each way." },
  rules: (s, p) => {
    const r = run(p.policy);
    return IDS.map((k) => Kit.rule(`${k} sent in 5 frames`, `${MAKE[k]} x 5 = ${MAKE[k] * 5} made, ${Math.round(r.sent[k])} sent`, Math.round((r.sent[k] / (MAKE[k] * FRAMES)) * 100), "%"));
  },
  draw(d, s, ctx) {
    const c = d.color;
    const col = { A: c.c[1], B: c.c[4], C: c.warn };
    const r = run(ctx.p.policy);
    d.text("h", { x: 320, y: 22, text: "How much of its own data got sent in 5 frames", size: 15, anchor: "middle", weight: 600 });
    IDS.forEach((k, i) => {
      const y = 60 + i * 62;
      const pct = (r.sent[k] / (MAKE[k] * FRAMES)) * 100;
      d.text("name" + k, { x: 20, y: y + 6, text: `Dish ${k}`, size: 15, weight: 600 });
      d.text("makes" + k, { x: 20, y: y + 26, text: `makes ${MAKE[k]} KB per frame`, size: 12, color: c.muted });
      d.bar("b" + k, { x: 190, y: y - 12, w: 360, h: 26, value: Math.round(pct), max: 100, unit: "%", color: col[k] });
      d.text("frame" + k, { x: 190, y: y + 32, text: `frame 5: granted ${Math.round(r.last[k])} of 30 KB`, size: 12, color: c.muted });
    });
  },
});
