/* Visual kit: an engine that bakes in teaching-widget defaults and animation principles,
 * plus composable SVG brushes. The scene author owns `draw`; the kit owns controls, pacing,
 * captions, rules, theming, legibility and motion. See README.md for the API. */
(function () {
  "use strict";
  const NS = "http://www.w3.org/2000/svg";
  const MIN_TEXT_PX = 12;
  const FONT_HREF = "https://fonts.googleapis.com/css2?family=Lexend:wght@400;500;600&display=swap";

  // Motion tokens. Data moves honestly (no overshoot); objects move with follow-through.
  const EASE = {
    data: "cubic-bezier(.22,.8,.24,1)",
    object: "cubic-bezier(.34,1.42,.55,1)",
    play: "cubic-bezier(.35,.15,.65,.85)",
    exit: "cubic-bezier(.45,0,.9,.6)",
  };

  const PALETTE = {
    dark: { iris: "#8E89FF", teal: "#2FC6A5", saffron: "#F4BD48", rose: "#FF7C99", sky: "#5DC2F1" },
    light: { iris: "#5650DD", teal: "#11876F", saffron: "#A87300", rose: "#CC3A5F", sky: "#1B82B8" },
  };
  const color = {
    fg: "var(--kit-ink)", muted: "var(--kit-muted)", border: "var(--kit-line)",
    card: "var(--kit-card)", stage: "var(--kit-stage)", neutral: "var(--kit-slate)",
    iris: "var(--kit-iris)", teal: "var(--kit-teal)", saffron: "var(--kit-saffron)",
    rose: "var(--kit-rose)", sky: "var(--kit-sky)",
    accent: "var(--kit-iris)", good: "var(--kit-teal)", warn: "var(--kit-saffron)", bad: "var(--kit-rose)",
  };
  color.c = [color.iris, color.teal, color.saffron, color.rose, color.sky, color.neutral];
  /** tint(c, 20) mixes a colour into the card surface; shade(c) gives the darker lip. */
  const tint = (c, pct) => `color-mix(in srgb, ${c} ${pct}%, var(--kit-card))`;
  const shade = (c) => `color-mix(in srgb, ${c} 62%, #000)`;

  const ICON = {
    back: '<path d="M14 6 8 12l6 6" />',
    fwd: '<path d="m10 6 6 6-6 6" />',
    play: '<path d="M8 5.5v13l10.5-6.5z" fill="currentColor" stroke="none"/>',
    pause: '<rect x="7" y="5.5" width="3.6" height="13" rx="1.2" fill="currentColor" stroke="none"/><rect x="13.4" y="5.5" width="3.6" height="13" rx="1.2" fill="currentColor" stroke="none"/>',
    restart: '<path d="M5 12a7 7 0 1 0 2.1-5" /><path d="M5 4.5V8h3.5" />',
  };
  const icon = (n) => `<svg viewBox="0 0 24 24" width="20" height="20" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${ICON[n]}</svg>`;

  const CSS = `
.kit{--kit-ink:var(--foreground,#ececee);--kit-muted:color-mix(in srgb,var(--kit-ink) 60%,transparent);--kit-line:color-mix(in srgb,var(--kit-ink) 13%,transparent);--kit-card:var(--card,#17171a);--kit-stage:color-mix(in srgb,var(--kit-card) 55%,var(--background,#0f0f11));--kit-slate:color-mix(in srgb,var(--kit-ink) 30%,var(--kit-card));--kit-dur:450ms;--kit-ease:${EASE.data};
  font-family:Lexend,var(--font-sans,system-ui),sans-serif;color:var(--kit-ink);background:var(--kit-card);border:1px solid var(--kit-line);border-radius:20px;padding:18px;display:flex;flex-direction:column;gap:14px;outline:none;font-size:15px;line-height:1.5}
${Object.entries(PALETTE).map(([t, p]) => `.kit[data-theme=${t}]{${Object.entries(p).map(([k, v]) => `--kit-${k}:${v}`).join(";")}}`).join("\n")}
.kit:focus-visible{box-shadow:0 0 0 3px color-mix(in srgb,var(--kit-iris) 55%,transparent)}
.kit-head{display:flex;align-items:baseline;gap:12px;flex-wrap:wrap}
.kit-title{font-weight:600;font-size:18px;letter-spacing:-.01em;flex:1;min-width:180px}
.kit-predict{background:var(--kit-stage);border-radius:14px;padding:14px;display:flex;flex-direction:column;gap:10px;border:1.5px solid color-mix(in srgb,var(--kit-iris) 45%,transparent)}
.kit-predict p{margin:0}
.kit-predict textarea{font:inherit;color:inherit;background:var(--kit-card);border:1px solid var(--kit-line);border-radius:10px;padding:8px 10px;min-height:46px;resize:vertical}
.kit-predict textarea:focus{outline:2px solid var(--kit-iris);outline-offset:1px}
.kit-predict.locked{border-color:transparent;flex-direction:row;align-items:baseline;gap:8px;padding:10px 14px;color:var(--kit-muted);flex-wrap:wrap}
.kit-predict.locked b{color:var(--kit-ink);font-weight:600}
.kit-stage{background:var(--kit-stage);border-radius:14px;padding:12px}
.kit-svg{width:100%;height:auto;display:block;overflow:visible}
.kit-svg rect,.kit-svg circle,.kit-svg path,.kit-svg line{transition:x var(--kit-dur) var(--kit-ease),y var(--kit-dur) var(--kit-ease),width var(--kit-dur) var(--kit-ease),height var(--kit-dur) var(--kit-ease),cx var(--kit-dur) var(--kit-ease),cy var(--kit-dur) var(--kit-ease),r var(--kit-dur) var(--kit-ease),d var(--kit-dur) var(--kit-ease),fill .3s,stroke .3s,opacity .35s;transform-box:fill-box;transform-origin:center}
.kit-svg text{font-family:Lexend,var(--font-sans,system-ui),sans-serif;paint-order:stroke;stroke:var(--kit-stage);stroke-width:4px;stroke-linejoin:round;transition:fill .3s,opacity .35s}
.kit-svg [data-dim]{opacity:.22!important}
.kit-svg .kit-flow{animation:kitflow 1.1s linear infinite}
@keyframes kitflow{to{stroke-dashoffset:-18}}
.kit-caption{font-size:17px;line-height:1.5;min-height:1.5em;max-width:62ch}
.kit-caption.in{animation:kitcap .35s ${EASE.data}}
@keyframes kitcap{from{opacity:0;transform:translateY(5px)}}
.kit-rules{display:flex;flex-direction:column;gap:4px;font-variant-numeric:tabular-nums;font-size:15px}
.kit-rule{display:flex;align-items:baseline;gap:6px;padding:3px 10px;border-radius:8px;color:var(--kit-muted);border-left:3px solid transparent;transition:background .3s,color .3s,border-color .3s}
.kit-rule .res{color:var(--kit-ink);font-weight:600;padding:0 6px;border-radius:6px;display:inline-block}
.kit-rule.chg{color:var(--kit-ink);background:color-mix(in srgb,var(--kit-saffron) 12%,transparent);border-left-color:var(--kit-saffron)}
.kit-rule.chg .res{animation:kitpop .5s ${EASE.object};background:color-mix(in srgb,var(--kit-saffron) 28%,transparent)}
@keyframes kitpop{0%{transform:scale(.85)}60%{transform:scale(1.08)}100%{transform:scale(1)}}
.kit-params{display:flex;flex-wrap:wrap;gap:10px 18px;align-items:center}
.kit-seg{display:inline-flex;align-items:center;gap:8px;font-size:14px;color:var(--kit-muted)}
.kit-seg .opts{display:inline-flex;background:var(--kit-stage);border-radius:12px;padding:3px;gap:2px}
.kit-seg button{white-space:nowrap;font:inherit;font-size:14px;color:var(--kit-muted);background:none;border:0;border-radius:9px;padding:5px 12px;cursor:pointer;min-height:32px;transition:background .25s,color .25s}
.kit-seg button:hover{color:var(--kit-ink)}
.kit-seg button.on{background:var(--kit-card);color:var(--kit-ink);box-shadow:0 0 0 1px var(--kit-line)}
.kit-seg button:focus-visible,.kit-ibtn:focus-visible,.kit-btn:focus-visible{outline:2px solid var(--kit-iris);outline-offset:2px}
.kit-range{display:inline-flex;align-items:center;gap:10px;font-size:14px;color:var(--kit-muted)}
.kit-range input{accent-color:var(--kit-iris);width:160px}
.kit-range output{color:var(--kit-ink);font-weight:600;font-variant-numeric:tabular-nums;min-width:4.5ch}
.kit-transport{display:flex;align-items:center;gap:10px;flex-wrap:wrap}
.kit-ibtn{display:inline-grid;place-items:center;width:40px;height:40px;border-radius:50%;border:1px solid var(--kit-line);background:var(--kit-card);color:var(--kit-ink);cursor:pointer;transition:transform .15s ${EASE.object},background .2s,opacity .2s}
.kit-ibtn:hover:not(:disabled){background:var(--kit-stage)}
.kit-ibtn:active:not(:disabled){transform:scale(.92)}
.kit-ibtn:disabled{opacity:.35;cursor:default}
.kit-ibtn.play{width:52px;height:52px;background:var(--kit-iris);border-color:transparent;color:#fff;box-shadow:0 3px 0 ${shade("var(--kit-iris)")}}
.kit-ibtn.play:active:not(:disabled){transform:translateY(2px);box-shadow:0 1px 0 ${shade("var(--kit-iris)")}}
.kit-btn{font:inherit;font-size:15px;font-weight:500;color:#fff;background:var(--kit-iris);border:0;border-radius:12px;padding:9px 16px;cursor:pointer;align-self:flex-start;box-shadow:0 3px 0 ${shade("var(--kit-iris)")};transition:transform .15s}
.kit-btn:active{transform:translateY(2px);box-shadow:0 1px 0 ${shade("var(--kit-iris)")}}
.kit-scrub{flex:1;min-width:200px;position:relative;padding:6px 10px 0;cursor:pointer;touch-action:none}
.kit-track{position:relative;height:28px}
.kit-dots{position:absolute;inset:0;display:flex;align-items:center;justify-content:space-between;margin:0 -4px}
.kit-dot{width:8px;height:8px;border-radius:50%;background:var(--kit-line);transition:background .25s}
.kit-dot.past{background:color-mix(in srgb,var(--kit-iris) 55%,var(--kit-card))}
.kit-rail{position:absolute;left:0;right:0;top:50%;height:4px;margin-top:-2px;border-radius:2px;background:var(--kit-line)}
.kit-rail i{position:absolute;left:0;top:0;bottom:0;border-radius:2px;background:color-mix(in srgb,var(--kit-iris) 55%,transparent);transition:width var(--kit-dur) var(--kit-ease)}
.kit-thumb{position:absolute;top:50%;width:20px;height:20px;margin:-10px 0 0 -10px;border-radius:50%;background:var(--kit-iris);box-shadow:0 2px 0 ${shade("var(--kit-iris)")},0 0 0 4px var(--kit-card);transition:left var(--kit-dur) var(--kit-ease)}
.kit-segs{position:absolute;left:0;right:0;top:50%;height:4px;margin-top:-2px}
.kit-segs i{position:absolute;top:0;bottom:0;border-radius:2px;background:color-mix(in srgb,var(--kit-ink) 22%,transparent);transition:background .25s}
.kit-segs i.on{background:var(--kit-iris)}
.kit-bands{display:flex;flex-wrap:wrap;gap:2px 14px;margin-top:2px;font-size:13px;color:var(--kit-muted)}
.kit-band{transition:color .25s}
.kit-band.on{color:var(--kit-ink);font-weight:500}
.kit-band.on::before{background:var(--kit-iris)}
.kit-band::before{content:"";display:inline-block;width:8px;height:8px;border-radius:50%;background:var(--kit-line);margin-right:6px;vertical-align:1px;transition:background .25s}
.kit-speed{margin-left:auto}
@media (prefers-reduced-motion: reduce){.kit *{animation:none!important;transition-duration:.01ms!important}}
`;

  function injectCss() {
    if (document.getElementById("kit-css")) return;
    if (!document.querySelector(`link[href="${FONT_HREF}"]`)) {
      const l = document.createElement("link"); l.rel = "stylesheet"; l.href = FONT_HREF; document.head.appendChild(l);
    }
    const st = document.createElement("style"); st.id = "kit-css"; st.textContent = CSS; document.head.appendChild(st);
  }
  const reducedMotion = () => typeof matchMedia !== "undefined" && matchMedia("(prefers-reduced-motion: reduce)").matches;

  // ---------- formatting helpers ----------
  const SI = [[1e12, "T"], [1e9, "G"], [1e6, "M"], [1e3, "k"]];
  function round(n, digits = 3) {
    if (!isFinite(n)) return String(n);
    const a = Math.abs(n);
    if (a === 0) return "0";
    const p = a >= 100 ? 0 : a >= 10 ? 1 : 2;
    return String(+n.toFixed(Math.min(p, digits)));
  }
  /** fmt(15000, "B") -> "15 KB"; fmt(0.0013, "s") -> "1.3 ms"; other units stay as given. */
  function fmt(n, unit = "") {
    if (unit === "s" && Math.abs(n) < 1 && n !== 0) return `${round(n * 1000)} ms`;
    if (unit === "B" || unit === "b" || unit === "bps" || unit === "B/s") {
      for (const [f, p] of SI) if (Math.abs(n) >= f) {
        const pre = unit === "B" || unit === "B/s" ? p.toUpperCase() : p;
        return `${round(n / f)} ${pre}${unit}`;
      }
    }
    return unit ? `${round(n)} ${unit}` : round(n);
  }
  /** rule("queue", "50 + 15 - 10", 55, "KB") -> "queue = 50 + 15 − 10 = 55 KB" */
  function rule(label, expr, result, unit = "") {
    const pretty = String(expr).replace(/\s-\s/g, " − ").replace(/\*/g, "×").replace(/\s\/\s/g, " ÷ ");
    const r = typeof result === "number" ? round(result) : result;
    return `${label} = ${pretty}${result === undefined ? "" : ` = ${r}${unit ? " " + unit : ""}`}`;
  }

  // ---------- drawing ----------
  class Draw {
    constructor(root, st, prefix) {
      this.root = root; this.st = st; this.prefix = prefix; this.color = color;
      this.tint = tint; this.shade = shade;
    }
    _el(key, tag) {
      const full = this.prefix + key, st = this.st;
      if (st.seen.has(full)) throw new Error(`kit: duplicate key "${full}" in one frame`);
      st.seen.add(full);
      let el = st.reg.get(full);
      if (!el || el.tagName !== tag) {
        if (el) el.remove();
        el = document.createElementNS(NS, tag);
        el.dataset.k = full;
        st.reg.set(full, el);
        st.born.push(el);
        el._new = true;
      }
      this.root.appendChild(el); // draw order is z-order
      return el;
    }
    _pulse(el, on) { if (on) this.st.pulses.push(el); }
    _paint(el, o, defFill, defStroke) {
      const s = el.style;
      s.fill = o.fill ?? defFill ?? "none";
      s.stroke = o.stroke ?? defStroke ?? "none";
      s.strokeWidth = (o.strokeWidth ?? 1.5) + "px";
      s.strokeLinecap = "round"; s.strokeLinejoin = "round";
      s.opacity = o.opacity ?? 1;
      s.strokeDasharray = o.dashed ? (o.dashed === true ? "6 6" : o.dashed) : "none";
      el.classList.toggle("kit-flow", !!o.flow);
      if (o.flow && !o.dashed) s.strokeDasharray = "6 12";
      if (o.title) { let t = el.querySelector("title"); if (!t) { t = document.createElementNS(NS, "title"); el.appendChild(t); } t.textContent = o.title; }
      this._pulse(el, o.changed);
      return el;
    }
    _move(el, x, y, rot, sc, o = {}) {
      const t = `translate(${x}px,${y}px) rotate(${rot}deg) scale(${sc})`;
      const prev = el._t, pxy = el._xy;
      el._t = t; el._xy = [x, y];
      el.style.transform = t;
      if (!prev || prev === t || el._new) return;
      this.st.moves.push({ el, from: prev, to: t, fromXY: pxy, toXY: [x, y], arc: o.arc || 0, ease: o.ease, rot, sc });
    }
    /** Font size in viewBox units that stays readable on narrow screens, within limits. */
    fs(size = 14) { return Math.min(Math.max(size, MIN_TEXT_PX / this.st.scale()), size * 1.3); }

    // primitives
    rect(key, o) {
      const el = this._el(key, "rect"), s = el.style;
      s.x = o.x + "px"; s.y = o.y + "px";
      s.width = Math.max(0, o.w) + "px"; s.height = Math.max(0, o.h) + "px";
      const r = o.r ?? Math.min(8, Math.min(o.w, o.h) / 4);
      s.rx = r + "px"; s.ry = r + "px";
      return this._paint(el, o, color.iris);
    }
    circle(key, o) {
      const el = this._el(key, "circle"), s = el.style;
      s.cx = o.x + "px"; s.cy = o.y + "px"; s.r = Math.max(0, o.r ?? 6) + "px";
      return this._paint(el, o, color.iris);
    }
    path(key, o) {
      const el = this._el(key, "path");
      el.style.d = `path("${o.d}")`;
      return this._paint(el, o, "none", color.fg);
    }
    line(key, o) { return this.path(key, { ...o, d: `M${o.from[0]},${o.from[1]} L${o.to[0]},${o.to[1]}` }); }
    text(key, o) {
      const g = this._el(key, "g");
      this._move(g, o.x, o.y, o.rotate || 0, 1, { ease: "data" });
      let t = g.firstChild;
      if (!t) { t = document.createElementNS(NS, "text"); g.appendChild(t); }
      const lines = String(o.text ?? "").split("\n"), size = this.fs(o.size ?? 14), sig = lines.join("\n") + size;
      if (t._sig !== sig) {
        t.textContent = "";
        lines.forEach((ln, i) => {
          const sp = document.createElementNS(NS, "tspan");
          sp.setAttribute("x", "0"); sp.setAttribute("dy", i ? "1.25em" : "0"); sp.textContent = ln; t.appendChild(sp);
        });
        t._sig = sig;
      }
      t.setAttribute("text-anchor", { start: "start", middle: "middle", end: "end" }[o.anchor || "start"]);
      t.setAttribute("dominant-baseline", o.baseline || "central");
      t.style.fontSize = size + "px";
      t.style.fontWeight = o.weight || 400;
      t.style.fill = o.color || color.fg;
      t.style.fontVariantNumeric = "tabular-nums";
      g.style.opacity = o.opacity ?? 1;
      this._pulse(g, o.changed);
      return g;
    }
    raw(key, tag, attrs = {}) {
      const el = this._el(key, tag);
      for (const [k, v] of Object.entries(attrs)) el.setAttribute(k, v);
      return el;
    }
    html(key, o) {
      const fo = this._el(key, "foreignObject");
      fo.setAttribute("x", o.x); fo.setAttribute("y", o.y); fo.setAttribute("width", o.w); fo.setAttribute("height", o.h);
      if (fo._sig !== o.html) { fo.innerHTML = `<div xmlns="http://www.w3.org/1999/xhtml" style="font-size:14px">${o.html}</div>`; fo._sig = o.html; }
      return fo;
    }
    /** Nested group. Moves with follow-through; `arc` bends the path of travel (px). */
    group(key, o, fn) {
      const g = this._el(key, "g");
      this._move(g, o.x || 0, o.y || 0, o.rotate || 0, o.scale ?? 1, o);
      g.style.opacity = o.opacity ?? 1;
      if (fn) fn(new Draw(g, this.st, this.prefix + key + "/"));
      this._pulse(g, o.changed);
      return g;
    }

    // composed brushes (only primitives inside; copy the pattern for your own parts)
    /** A solid object: tinted face on a darker lip, like a chip you could pick up. */
    chip(key, o) {
      const w = o.w, h = o.h, c = o.color || color.iris, r = o.r ?? Math.min(12, h / 3), lip = o.lip ?? 3;
      return this.group(key, { x: o.x, y: o.y, opacity: o.opacity, changed: o.changed, arc: o.arc, ease: o.ease }, (d) => {
        d.rect("lip", { x: -w / 2, y: -h / 2 + lip, w, h, r, fill: o.solid ? shade(c) : tint(c, 55) });
        d.rect("face", { x: -w / 2, y: -h / 2, w, h, r, fill: o.solid ? c : tint(c, 22), stroke: o.solid ? "none" : tint(c, 70), strokeWidth: 1.5, dashed: o.dashed });
        if (o.label != null) d.text("label", { x: 0, y: o.sub ? -9 : 0, text: o.label, anchor: "middle", weight: 600, size: o.size ?? 14, color: o.solid ? "#fff" : color.fg });
        if (o.sub) d.text("sub", { x: 0, y: 11, text: o.sub, anchor: "middle", size: 12, color: o.solid ? "#fff" : color.muted });
      });
    }
    node(key, o) {
      // grow to fit the text, so labels never spill out of their box
      const fit = Math.max(String(o.label ?? "").length * 8.6, String(o.sub ?? "").length * 7) + 26;
      const w = Math.max(o.w ?? 112, fit), h = o.h ?? (o.sub ? 54 : 40);
      return this.chip(key, { ...o, w, h, r: o.shape === "pill" ? h / 2 : o.r });
    }
    badge(key, o) {
      const w = o.w ?? Math.max(30, String(o.text).length * 7.4 + 22), h = 26;
      return this.chip(key, { x: o.x, y: o.y, w, h, r: h / 2, lip: 2, color: o.color, label: o.text, size: 13, opacity: o.opacity, changed: o.changed });
    }
    arrow(key, o) {
      const [x1, y1] = o.from, [x2, y2] = o.to;
      const dx = x2 - x1, dy = y2 - y1, len = Math.hypot(dx, dy) || 1, ux = dx / len, uy = dy / len;
      const ta = o.trimStart ?? 0, tb = o.trimEnd ?? 0;
      const ax = x1 + ux * ta, ay = y1 + uy * ta, bx = x2 - ux * tb, by = y2 - uy * tb;
      const h = o.head ?? 10, c = o.color || color.muted, bend = o.curve || 0;
      const mx = (ax + bx) / 2 - uy * bend, my = (ay + by) / 2 + ux * bend;
      return this.group(key, { opacity: o.opacity }, (d) => {
        const tx = bend ? bx - mx : ux, ty = bend ? by - my : uy, tl = Math.hypot(tx, ty) || 1, vx = tx / tl, vy = ty / tl;
        const ex = bx - vx * h * 0.7, ey = by - vy * h * 0.7;
        d.path("shaft", { d: bend ? `M${ax},${ay} Q${mx},${my} ${ex},${ey}` : `M${ax},${ay} L${ex},${ey}`, stroke: c, strokeWidth: o.width ?? 2.5, dashed: o.dashed, flow: o.flow, changed: o.changed });
        d.path("head", { d: `M${bx},${by} L${bx - vx * h - vy * h * 0.55},${by - vy * h + vx * h * 0.55} L${bx - vx * h + vy * h * 0.55},${by - vy * h - vx * h * 0.55} Z`, fill: c, stroke: c, strokeWidth: 2 });
        if (o.label) {
          const off = o.labelOffset ?? 14, lx = (ax + bx) / 2 - uy * (off + bend / 2), ly = (ay + by) / 2 + ux * (off + bend / 2);
          d.text("label", { x: lx, y: ly, text: o.label, anchor: "middle", size: o.labelSize ?? 13, weight: 500, color: o.labelColor || c, changed: o.changed });
        }
      });
    }
    callout(key, o) {
      const [x, y] = o.at, dx = o.dx ?? 30, dy = o.dy ?? -30, c = o.color || color.saffron;
      return this.group(key, { opacity: o.opacity }, (d) => {
        d.path("lead", { d: `M${x},${y} L${x + dx * 0.6},${y + dy} L${x + dx},${y + dy}`, stroke: c, strokeWidth: 2 });
        d.circle("dot", { x, y, r: 4, fill: c });
        d.text("t", { x: x + dx + (dx >= 0 ? 6 : -6), y: y + dy, text: o.text, anchor: dx >= 0 ? "start" : "end", size: o.size ?? 14, weight: 600, color: o.textColor || color.fg, changed: o.changed });
      });
    }
    /** Value bar with a fixed max, so the scale never jumps. */
    bar(key, o) {
      const frac = Math.max(0, Math.min(1, o.value / o.max)), vert = o.vertical, c = o.color || color.iris;
      const r = Math.min(o.w, o.h) / 2.5;
      return this.group(key, { x: o.x, y: o.y, opacity: o.opacity, ease: "data" }, (d) => {
        d.rect("track", { x: 0, y: 0, w: o.w, h: o.h, r, fill: "var(--kit-card)", stroke: color.border, strokeWidth: 1 });
        if (vert) d.rect("fill", { x: 0, y: o.h * (1 - frac), w: o.w, h: o.h * frac, r, fill: c, changed: o.changed });
        else d.rect("fill", { x: 0, y: 0, w: o.w * frac, h: o.h, r, fill: c, changed: o.changed });
        if (o.label) d.text("label", vert ? { x: o.w / 2, y: o.h + 16, text: o.label, anchor: "middle", size: 13, color: color.muted } : { x: 0, y: -13, text: o.label, size: 13, color: color.muted });
        if (o.valueText !== false) {
          const vt = o.valueText ?? fmt(o.value, o.unit);
          const inside = !vert && o.w * frac > vt.length * 8 + 16;
          d.text("value", vert
            ? { x: o.w / 2, y: o.h * (1 - frac) - 12, text: vt, anchor: "middle", size: 14, weight: 600, changed: o.changed }
            : inside
            ? { x: o.w * frac - 10, y: o.h / 2, text: vt, anchor: "end", size: 14, weight: 600, color: "#fff", changed: o.changed }
            : { x: o.w * frac + 10, y: o.h / 2, text: vt, size: 14, weight: 600, changed: o.changed });
        }
      });
    }
    /** Discrete items; each keeps its id, so items slide forward and leave from the front. */
    queue(key, o) {
      const cap = o.capacity, cw = o.w / cap, gap = Math.max(1.5, Math.min(4, cw * 0.18)), front = o.front || "right";
      return this.group(key, { x: o.x, y: o.y, opacity: o.opacity, ease: "data" }, (d) => {
        d.rect("tray", { x: -5, y: -5, w: o.w + 10, h: o.h + 13, r: 10, fill: "var(--kit-card)", stroke: color.border, strokeWidth: 1 });
        o.items.slice(0, cap).forEach((it, i) => {
          const slot = front === "right" ? cap - 1 - i : i, id = it.id ?? i;
          d.chip("i" + id, { x: slot * cw + cw / 2, y: o.h / 2, w: cw - gap, h: o.h, r: Math.min(6, cw / 4), lip: 3, color: it.color || color.iris, solid: true, label: cw > 20 ? it.label : null, size: 11, opacity: it.opacity, ease: "object" });
        });
        if (o.label) d.text("label", { x: 0, y: -18, text: o.label, size: 13, color: color.muted });
        if (o.showFront !== false) d.text("front", { x: front === "right" ? o.w + 12 : -12, y: o.h / 2, text: "front", anchor: front === "right" ? "start" : "end", size: 12, color: color.muted });
      });
    }
    /** History plot with fixed axes; the line grows and its value sits at its tip (no legend). */
    plot(key, o) {
      const { w, h } = o, xMax = o.xMax, yMax = o.yMax, yMin = o.yMin ?? 0;
      const sx = (i) => (i / Math.max(1, xMax)) * w, sy = (v) => h - ((v - yMin) / (yMax - yMin || 1)) * h;
      return this.group(key, { x: o.x, y: o.y, opacity: o.opacity, ease: "data" }, (d) => {
        const ticks = o.yTicks ?? [yMin, (yMin + yMax) / 2, yMax];
        ticks.forEach((t, i) => {
          d.line("grid" + i, { from: [0, sy(t)], to: [w, sy(t)], stroke: color.border, strokeWidth: i ? 1 : 1.5 });
          d.text("tick" + i, { x: -8, y: sy(t), text: fmt(t), anchor: "end", size: 12, color: color.muted });
        });
        if (o.yLabel) d.text("ylab", { x: 0, y: -16, text: o.yLabel, size: 13, color: color.muted });
        if (o.xLabel) d.text("xlab", { x: w, y: h + 18, text: o.xLabel, anchor: "end", size: 13, color: color.muted });
        (o.marks || []).forEach((m, i) => {
          const mc = m.color || color.saffron;
          d.line("mark" + i, { from: [sx(m.x), 0], to: [sx(m.x), h], stroke: mc, strokeWidth: 1.5, dashed: "4 5" });
          if (m.label) d.text("markl" + i, { x: sx(m.x) + 6, y: 6, text: m.label, size: 12, weight: 500, color: mc });
        });
        o.series.forEach((s, si) => {
          const vals = s.values, c = s.color || color.c[si % 6];
          if (!vals.length) return;
          const pts = [];
          vals.forEach((v, i) => { if (s.step && i) pts.push([sx(i), sy(vals[i - 1])]); pts.push([sx(i), sy(v)]); });
          const need = s.step ? xMax * 2 + 1 : xMax + 1, last = pts[pts.length - 1];
          while (pts.length < need) pts.push(last); // fixed command count keeps path morphs smooth
          const line = pts.map((pt, i) => `${i ? "L" : "M"}${pt[0]},${pt[1]}`).join(" ");
          if (s.area !== false) d.path("a" + si, { d: `${line} L${last[0]},${h} L0,${h} Z`, fill: c, opacity: 0.12 });
          d.path("s" + si, { d: line, stroke: c, strokeWidth: s.width ?? 3, dashed: s.dashed });
          d.circle("halo" + si, { x: last[0], y: last[1], r: 8, fill: c, opacity: 0.25 });
          d.circle("dot" + si, { x: last[0], y: last[1], r: 4.5, fill: c });
          const label = (s.name ? s.name + " " : "") + fmt(vals[vals.length - 1], s.unit);
          d.text("end" + si, { x: last[0] + 12, y: last[1] + (s.labelDy || 0), text: label, size: 13, weight: 600, color: c, changed: s.changed });
        });
      });
    }
  }

  // ---------- engine ----------
  function el(tag, cls, parent, text) {
    const e = document.createElement(tag);
    if (cls) e.className = cls;
    if (text != null) e.textContent = text;
    if (parent) parent.appendChild(e);
    return e;
  }
  function escapeHtml(s) { return String(s).replace(/[&<>"]/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" }[c])); }
  function detectTheme(node) {
    const m = getComputedStyle(node).backgroundColor.match(/[\d.]+/g);
    if (!m) return "dark";
    const [r, g, b] = m.map(Number), lum = (0.2126 * r + 0.7152 * g + 0.0722 * b) / 255;
    return lum > 0.5 ? "light" : "dark";
  }

  /**
   * scene(opts): a widget. Without `step` it is a figure, or an explorable when it has params.
   * opts: { title, size:[w,h], params, init(p), start:{caption,phase,focus}, step(s,p,i), rules(s,p,i),
   *         predict, maxSteps, speed, stepMs, theme, draw(d,s,ctx), mount }
   */
  function scene(o) {
    injectCss();
    const [W, H] = o.size || [640, 320];
    const root = el("div", "kit");
    root.tabIndex = 0;
    const here = document.currentScript;
    const mount = typeof o.mount === "string" ? document.querySelector(o.mount) : o.mount;
    if (mount) mount.appendChild(root);
    else if (here && here.parentNode) here.parentNode.insertBefore(root, here.nextSibling);
    else document.body.appendChild(root);
    root.dataset.theme = o.theme || detectTheme(root);

    const head = el("div", "kit-head", root);
    if (o.title) el("div", "kit-title", head, o.title);

    let locked = !o.predict || !o.step;
    if (o.predict && o.step) {
      const box = el("div", "kit-predict", root);
      el("p", "", box).innerHTML = `<b>Predict first.</b> ${escapeHtml(o.predict)}`;
      const ta = el("textarea", "", box); ta.placeholder = "A number or a sentence";
      ta.setAttribute("aria-label", "Your prediction");
      const b = el("button", "kit-btn", box, "Lock in prediction");
      b.onclick = () => {
        locked = true;
        const v = ta.value.trim();
        box.className = "kit-predict locked";
        box.innerHTML = `<span>You predicted</span><b>${v ? escapeHtml(v) : "nothing yet"}</b><span>for: ${escapeHtml(o.predict)}</span>`;
        update(true); root.focus();
      };
    }

    const stage = el("div", "kit-stage", root);
    const svg = document.createElementNS(NS, "svg");
    svg.setAttribute("viewBox", `0 0 ${W} ${H}`);
    svg.setAttribute("class", "kit-svg");
    svg.setAttribute("role", "img");
    if (o.title) svg.setAttribute("aria-label", o.title);
    stage.appendChild(svg);
    const caption = el("div", "kit-caption", root);
    caption.setAttribute("aria-live", "polite");
    const rulesBox = el("div", "kit-rules", root);

    // parameters: an option list becomes segmented buttons, a min/max becomes a slider
    const p = {}, segBtns = [];
    const paramBox = el("div", "kit-params", root);
    for (const [name, spec] of Object.entries(o.params || {})) {
      p[name] = spec.value ?? (spec.options ? spec.options[0] : spec.min);
      if (spec.options) {
        const seg = el("div", "kit-seg", paramBox);
        el("span", "", seg, spec.label || name);
        const opts = el("div", "opts", seg);
        spec.options.forEach((v) => {
          const b = el("button", "", opts, spec.format ? spec.format(v) : fmt(v, spec.unit));
          b.onclick = () => setParam(name, v);
          segBtns.push([name, v, b]);
        });
      } else {
        const lab = el("label", "kit-range", paramBox);
        el("span", "", lab, spec.label || name);
        const r = el("input", "", lab); r.type = "range"; r.min = spec.min; r.max = spec.max; r.step = spec.step ?? 1; r.value = p[name];
        const out = el("output", "", lab, fmt(p[name], spec.unit));
        r.oninput = () => { out.textContent = fmt(+r.value, spec.unit); setParam(name, +r.value); };
      }
    }
    if (!paramBox.children.length) paramBox.remove();

    // frames are built eagerly so the scrubber knows the whole run
    const frames = [], maxSteps = o.maxSteps ?? 60;
    const makeFrame = (s, pp, info, i) => ({ s, p: { ...pp }, caption: info.caption || "", phase: info.phase, focus: info.focus, rules: info.rules || (o.rules ? o.rules(s, pp, i) : []) });
    function buildFrom(i) {
      frames.length = i + 1;
      if (!o.step) return;
      while (frames.length <= maxSteps) {
        const last = frames[frames.length - 1], s = structuredClone(last.s), pp = { ...last.p, ...p };
        const info = o.step(s, pp, frames.length);
        if (!info) break;
        frames.push(makeFrame(s, pp, info, frames.length));
      }
    }
    function rebuild() {
      frames.length = 0;
      frames.push(makeFrame(o.init ? o.init({ ...p }) : {}, p, o.start || {}, 0));
      buildFrom(0);
    }

    let cur = 0, timer = null, playing = false;
    const speeds = [[0.25, "Very slow"], [0.5, "Slow"], [1, "Normal"]];
    let speed = o.speed ?? 0.5;
    const interval = () => (o.stepMs ?? 1100) / speed;

    // transport: round buttons and a scrubber with phase bands
    let bBack, bPlay, bFwd, bRestart, thumb, railFill, dots, bands, segs;
    const speedBtns = [];
    if (o.step) {
      const tr = el("div", "kit-transport", root);
      bRestart = el("button", "kit-ibtn", tr); bRestart.innerHTML = icon("restart"); bRestart.setAttribute("aria-label", "Start over");
      bBack = el("button", "kit-ibtn", tr); bBack.innerHTML = icon("back"); bBack.setAttribute("aria-label", "Previous step");
      bPlay = el("button", "kit-ibtn play", tr); bPlay.setAttribute("aria-label", "Play");
      bFwd = el("button", "kit-ibtn", tr); bFwd.innerHTML = icon("fwd"); bFwd.setAttribute("aria-label", "Next step");
      const scrub = el("div", "kit-scrub", tr);
      const track = el("div", "kit-track", scrub);
      const rail = el("div", "kit-rail", track); railFill = el("i", "", rail);
      segs = el("div", "kit-segs", track);
      dots = el("div", "kit-dots", track);
      thumb = el("div", "kit-thumb", track);
      bands = el("div", "kit-bands", scrub);
      const seek = (e) => { const r = track.getBoundingClientRect(); const f = Math.max(0, Math.min(1, (e.clientX - r.left) / r.width)); stop(); go(Math.round(f * (frames.length - 1))); };
      scrub.addEventListener("pointerdown", (e) => { seek(e); scrub.setPointerCapture(e.pointerId); scrub.onpointermove = seek; });
      scrub.addEventListener("pointerup", () => (scrub.onpointermove = null));
      const sp = el("div", "kit-seg kit-speed", tr), opts = el("div", "opts", sp);
      speeds.forEach(([v, label]) => { const b = el("button", "", opts, label); b.onclick = () => { speed = v; if (playing) { stop(); play(); } else update(true); }; speedBtns.push([v, b]); });
      bRestart.onclick = () => { stop(); go(0); };
      bBack.onclick = () => { stop(); go(cur - 1); };
      bFwd.onclick = () => { stop(); go(cur + 1); };
      bPlay.onclick = () => (playing ? stop() : play());
      root.addEventListener("keydown", (e) => {
        if (/TEXTAREA|INPUT/.test(e.target.tagName)) return;
        if (e.key === "ArrowRight") { stop(); go(cur + 1); e.preventDefault(); }
        if (e.key === "ArrowLeft") { stop(); go(cur - 1); e.preventDefault(); }
        if (e.key === " ") { playing ? stop() : play(); e.preventDefault(); }
      });
    }
    function play() {
      if (!locked) return;
      if (cur >= frames.length - 1) go(0);
      playing = true;
      timer = setInterval(() => { if (!go(cur + 1)) stop(); }, interval());
      update(true);
    }
    function stop() { if (!playing) return; clearInterval(timer); timer = null; playing = false; update(true); }
    function go(i) {
      if (!locked || i < 0 || i >= frames.length) return false;
      cur = i; update(); return true;
    }
    function setParam(name, v) {
      p[name] = v;
      if (cur === 0 || !o.step) rebuild();
      else { frames[cur].p = { ...frames[cur].p, ...p }; buildFrom(cur); }
      redraw = true; update();
    }

    // ---- render state shared with Draw ----
    const st = { reg: new Map(), seen: null, born: [], moves: [], pulses: [], scale: () => (svg.getBoundingClientRect().width || W) / W };
    let lastWidth = 0, lastCaption = null, drawnFrame = -1, redraw = false, first = true;

    function animateFrame(instant) {
      const motion = !instant && !reducedMotion();
      const dur = playing ? Math.round(interval() * 0.92) : Math.round(Math.min(520, interval() * 0.6));
      root.style.setProperty("--kit-dur", motion ? dur + "ms" : "0ms");
      root.style.setProperty("--kit-ease", playing ? EASE.play : EASE.data);
      if (!motion) return;
      // moves: follow-through for objects, honest easing for data, near-linear while playing; optional arc
      st.moves.forEach((m) => {
        if (m.el._anim) m.el._anim.cancel();
        const ease = playing ? EASE.play : m.ease === "data" ? EASE.data : EASE.object;
        const kf = [{ transform: m.from }];
        if (m.arc && m.fromXY) {
          const [x1, y1] = m.fromXY, [x2, y2] = m.toXY, dx = x2 - x1, dy = y2 - y1, len = Math.hypot(dx, dy) || 1;
          const mx = (x1 + x2) / 2 - (dy / len) * m.arc, my = (y1 + y2) / 2 + (dx / len) * m.arc;
          kf.push({ transform: `translate(${mx}px,${my}px) rotate(${m.rot}deg) scale(${m.sc})`, offset: 0.5 });
        }
        kf.push({ transform: m.to });
        m.el._anim = m.el.animate(kf, { duration: dur, easing: m.arc ? EASE.data : ease });
      });
      // entrances, staggered: lines draw themselves, objects pop in with a little overshoot
      const bornSet = new Set(st.born);
      st.born.filter((n) => !bornSet.has(n.parentNode)).forEach((n, i) => {
        const delay = Math.min(i * 35, 320);
        const isLine = n.tagName === "path" && n.style.fill === "none" && n.style.strokeDasharray === "none";
        if (isLine) {
          n.setAttribute("pathLength", "1");
          const a = n.animate([{ strokeDasharray: "1 1", strokeDashoffset: 1 }, { strokeDasharray: "1 1", strokeDashoffset: 0 }], { duration: dur * 1.2, delay, easing: EASE.data, fill: "backwards" });
          a.onfinish = a.oncancel = () => n.removeAttribute("pathLength");
        } else {
          n.animate([{ opacity: 0, transform: "scale(.55)" }, { opacity: 1, transform: "scale(1)" }], { duration: dur, delay, easing: EASE.object, composite: "add", fill: "backwards" });
        }
      });
      // changed: squash and stretch
      st.pulses.forEach((n) => n.animate([{ transform: "scale(1)" }, { transform: "scale(1.12,.9)" }, { transform: "scale(.96,1.04)" }, { transform: "scale(1)" }], { duration: 440, easing: "ease-out", composite: "add" }));
    }

    function draw(instant) {
      const f = frames[cur], prev = cur ? frames[cur - 1] : null;
      st.seen = new Set(); st.born = []; st.moves = []; st.pulses = [];
      const ctx = {
        i: cur, frames, p: f.p, prev: prev && prev.s, W, H, color, fmt, rule, tint, shade, narrow: st.scale() < 0.75,
        changed: (fn) => !!prev && JSON.stringify(fn(prev.s)) !== JSON.stringify(fn(f.s)),
        series: (fn) => frames.slice(0, cur + 1).map((fr) => fn(fr.s, fr.p)),
      };
      o.draw(new Draw(svg, st, ""), f.s, ctx);
      const exitDur = instant || reducedMotion() ? 0 : Math.round(Math.min(300, interval() * 0.35));
      for (const [k, node] of st.reg) if (!st.seen.has(k)) {
        st.reg.delete(k);
        const parentKey = k.includes("/") ? k.slice(0, k.lastIndexOf("/")) : null;
        if (parentKey && !st.seen.has(parentKey)) continue; // leaves together with its parent
        node.style.pointerEvents = "none";
        if (!exitDur) { node.remove(); continue; }
        const a = node.animate([{ opacity: 1, transform: "scale(1)" }, { opacity: 0, transform: "scale(.8)" }], { duration: exitDur, easing: EASE.exit, composite: "add", fill: "forwards" });
        a.onfinish = () => node.remove();
      }
      // staging: dim whatever the step does not point at
      const focus = f.focus && new Set(f.focus);
      [...svg.children].forEach((n) => { if (focus && n.dataset.k && !focus.has(n.dataset.k)) n.setAttribute("data-dim", ""); else n.removeAttribute("data-dim"); });
      animateFrame(instant);
      st.born.forEach((n) => (n._new = false));
      drawnFrame = cur;

      if (f.caption !== lastCaption) {
        caption.textContent = f.caption;
        caption.classList.remove("in"); void caption.offsetWidth; if (!instant) caption.classList.add("in");
        lastCaption = f.caption;
      }
      rulesBox.textContent = "";
      const pr = prev ? prev.rules : f.rules;
      f.rules.forEach((r, i) => {
        const row = el("div", "kit-rule" + (pr[i] !== r ? " chg" : ""), rulesBox), cut = r.lastIndexOf(" = ");
        if (cut > 0) { el("span", "", row, r.slice(0, cut + 3)); el("span", "res", row, r.slice(cut + 3)); } else row.textContent = r;
      });
    }

    function update(controlsOnly, instant) {
      if (!controlsOnly || drawnFrame !== cur || redraw) { redraw = false; draw(instant || first); first = false; }
      segBtns.forEach(([name, v, b]) => b.classList.toggle("on", p[name] === v));
      if (o.step) {
        const n = frames.length - 1, frac = n ? cur / n : 0;
        thumb.style.left = frac * 100 + "%"; railFill.style.width = frac * 100 + "%";
        const wantDots = n <= 24 ? n + 1 : 0;
        if (dots.childElementCount !== wantDots) { dots.textContent = ""; for (let i = 0; i < wantDots; i++) el("i", "kit-dot", dots); }
        [...dots.children].forEach((d, i) => d.classList.toggle("past", i <= cur));
        const runs = [];
        frames.forEach((fr, i) => { if (!fr.phase) return; const r = runs[runs.length - 1]; if (r && r.phase === fr.phase && r.end === i - 1) r.end = i; else runs.push({ phase: fr.phase, start: i, end: i }); });
        const sig = runs.map((r) => r.phase + r.start + "-" + r.end).join("|") + n;
        if (bands._sig !== sig) {
          bands.textContent = ""; segs.textContent = ""; bands._sig = sig;
          const names = [...new Set(runs.map((r) => r.phase))];
          names.forEach((nm) => (el("span", "kit-band", bands, nm)._nm = nm));
          runs.forEach((r) => {
            const g = el("i", "", segs), a = n ? r.start / n : 0, z = n ? r.end / n : 1;
            g.style.left = `calc(${a * 100}% - 3px)`; g.style.width = `calc(${(z - a) * 100}% + 6px)`; g._r = r;
          });
        }
        const curPhase = frames[cur].phase;
        [...bands.children].forEach((b) => b.classList.toggle("on", b._nm === curPhase));
        [...segs.children].forEach((g) => g.classList.toggle("on", cur >= g._r.start && cur <= g._r.end));
        bBack.disabled = !locked || cur === 0;
        bRestart.disabled = !locked || cur === 0;
        bFwd.disabled = !locked || cur >= n;
        bPlay.disabled = !locked;
        bPlay.innerHTML = icon(playing ? "pause" : "play");
        bPlay.setAttribute("aria-label", playing ? "Pause" : "Play");
        speedBtns.forEach(([v, b]) => b.classList.toggle("on", v === speed));
      }
      svg.style.opacity = locked ? 1 : 0.5;
    }

    rebuild();
    update();
    if (typeof ResizeObserver !== "undefined") new ResizeObserver(() => {
      const w = svg.getBoundingClientRect().width;
      if (Math.abs(w - lastWidth) > 4) { lastWidth = w; redraw = true; update(false, true); }
    }).observe(svg);
    return { go, play, stop, setParam, root };
  }

  window.Kit = { scene, fmt, rule, color, tint, shade, Draw, EASE };
})();
