// The standard step controls for stepped visuals (concept art; the real one is a Flutter widget).
//
// One glass bar docked at the bottom of the scene: a row of part segments that fill as a part
// plays, then previous, pause or play, and next. Play waits at the end of each part until the
// learner presses next (the tutor may switch a visual to auto advance). Next and previous never
// jump: the scene runs quickly to that part, so the learner sees what changed.
//
// Usage:
//   const bar = FlawlezzSteps.mount(stageElement, {
//     parts: ["Glycolysis", "Krebs cycle", ...],
//     go(index, fast) { ... },   // start part `index`; fast: first run quickly (about 4x) from
//                                // where the scene is to the start of that part, then play it
//     pause(paused) { ... },     // freeze or resume all motion
//   });
//   bar.progress(fraction);     // the scene reports how far the current part is, 0 to 1
//   bar.done();                 // the scene reports the current part finished
//   bar.auto = true;            // auto advance after a hold (the tutor's switch)
// Keyboard: Space plays or pauses, Left and Right step.
(() => {
	const css = `
.fz-steps{position:absolute;left:50%;bottom:14px;transform:translateX(-50%);display:flex;flex-direction:column;align-items:center;gap:8px;padding:10px 12px 8px;border-radius:22px;background:rgba(20,18,64,.55);backdrop-filter:blur(14px) saturate(1.4);-webkit-backdrop-filter:blur(14px) saturate(1.4);box-shadow:0 10px 30px rgba(0,0,0,.28),inset 0 1px 0 rgba(255,255,255,.18);font-family:Fredoka,Lexend,sans-serif;color:#fff;z-index:5;max-width:calc(100% - 24px)}
.fz-segs{display:flex;gap:5px;width:100%;min-width:180px}
.fz-seg{flex:1;height:5px;border-radius:3px;background:rgba(255,255,255,.18);overflow:hidden;cursor:pointer;border:0;padding:0}
.fz-seg i{display:block;height:100%;width:0;background:#ffc53d;border-radius:3px}
.fz-seg.past i{width:100%;background:#1fbf94}
.fz-row{display:flex;align-items:center;gap:10px}
.fz-name{font-size:15px;font-weight:500;min-width:0;max-width:220px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;opacity:.92}
.fz-b{width:44px;height:44px;border-radius:50%;border:0;display:grid;place-items:center;background:rgba(255,255,255,.12);color:#fff;cursor:pointer;transition:transform .18s cubic-bezier(.3,1.35,.5,1),background .2s}
.fz-b:hover{background:rgba(255,255,255,.2)}
.fz-b:active{transform:scale(.9)}
.fz-b:focus-visible{outline:2px solid #ffc53d;outline-offset:2px}
.fz-b[disabled]{opacity:.3;cursor:default}
.fz-b.main{width:52px;height:52px;background:#ffc53d;color:#211f63}
.fz-b.ready{animation:fz-nudge 1.6s ease-in-out infinite}
@keyframes fz-nudge{0%,100%{box-shadow:0 0 0 0 rgba(255,197,61,.0)}50%{box-shadow:0 0 0 8px rgba(255,197,61,.28)}}
.fz-b svg{width:20px;height:20px}
@media (max-width:480px){.fz-name{display:none}.fz-steps{bottom:8px}}
@media (prefers-reduced-motion:reduce){.fz-b,.fz-b.ready{transition:none;animation:none}}`;
	const icon = {
		prev: '<svg viewBox="0 0 24 24" fill="currentColor"><path d="M15.5 5.5a1 1 0 0 1 0 1.6L10.4 12l5.1 4.9a1 1 0 1 1-1.4 1.4l-5.8-5.6a1 1 0 0 1 0-1.4l5.8-5.6a1 1 0 0 1 1.4-.2z"/></svg>',
		next: '<svg viewBox="0 0 24 24" fill="currentColor"><path d="M8.5 5.5a1 1 0 0 0 0 1.6l5.1 4.9-5.1 4.9a1 1 0 1 0 1.4 1.4l5.8-5.6a1 1 0 0 0 0-1.4L9.9 5.7a1 1 0 0 0-1.4-.2z"/></svg>',
		play: '<svg viewBox="0 0 24 24" fill="currentColor"><path d="M8 5.6v12.8a1 1 0 0 0 1.5.9l10.2-6.4a1 1 0 0 0 0-1.8L9.5 4.7A1 1 0 0 0 8 5.6z"/></svg>',
		pause:
			'<svg viewBox="0 0 24 24" fill="currentColor"><rect x="6.5" y="5" width="4" height="14" rx="1.6"/><rect x="13.5" y="5" width="4" height="14" rx="1.6"/></svg>',
		again:
			'<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round"><path d="M5 12a7 7 0 1 0 2.1-5"/><path d="M5 4v4h4"/></svg>',
	};
	let styled = false;
	function mount(stage, { parts, go, pause }) {
		if (!styled) {
			const s = document.createElement("style");
			s.textContent = css;
			document.head.appendChild(s);
			styled = true;
		}
		if (getComputedStyle(stage).position === "static")
			stage.style.position = "relative";
		const el = document.createElement("div");
		el.className = "fz-steps";
		el.setAttribute("role", "group");
		el.setAttribute("aria-label", "Step through the visual");
		el.innerHTML = `<div class="fz-segs">${parts.map((p, i) => `<button class="fz-seg" aria-label="Go to ${p}" data-i="${i}"><i></i></button>`).join("")}</div>
<div class="fz-row"><button class="fz-b" data-a="prev" aria-label="Previous part">${icon.prev}</button><button class="fz-b main" data-a="play" aria-label="Pause">${icon.pause}</button><button class="fz-b" data-a="next" aria-label="Next part">${icon.next}</button><span class="fz-name" aria-live="polite"></span></div>`;
		stage.appendChild(el);
		const segs = [...el.querySelectorAll(".fz-seg")];
		const btn = (a) => el.querySelector(`[data-a="${a}"]`);
		const st = {
			i: 0,
			paused: false,
			finished: false,
			auto: false,
			hold: null,
		};
		const paintPlay = (last) => {
			const p = btn("play");
			if (st.finished && last) {
				p.innerHTML = icon.again;
				p.setAttribute("aria-label", "Play again");
			} else if (st.paused || st.finished) {
				p.innerHTML = icon.play;
				p.setAttribute("aria-label", st.finished ? "Next part" : "Play");
			} else {
				p.innerHTML = icon.pause;
				p.setAttribute("aria-label", "Pause");
			}
		};
		const paint = () => {
			segs.forEach((s, k) => {
				s.classList.toggle("past", k < st.i);
				if (k < st.i) s.firstChild.style.width = "100%";
				if (k > st.i) s.firstChild.style.width = "0";
			});
			if (st.finished) segs[st.i].firstChild.style.width = "100%";
			btn("prev").disabled = st.i === 0;
			const last = st.i === parts.length - 1;
			btn("next").disabled = last;
			paintPlay(last);
			btn("next").classList.toggle("ready", st.finished && !last && !st.auto);
			el.querySelector(".fz-name").textContent = parts[st.i];
		};
		const to = (i, fast) => {
			clearTimeout(st.hold);
			st.i = Math.max(0, Math.min(parts.length - 1, i));
			st.finished = false;
			if (st.paused) {
				st.paused = false;
				pause(false);
			}
			segs[st.i].firstChild.style.width = "0";
			paint();
			go(st.i, fast);
		};
		const togglePlay = () => {
			if (st.finished)
				return to(st.i === parts.length - 1 ? 0 : st.i + 1, false);
			st.paused = !st.paused;
			pause(st.paused);
			paint();
		};
		el.addEventListener("click", (e) => {
			const seg = e.target.closest(".fz-seg");
			if (seg) return to(+seg.dataset.i, true);
			const a = e.target.closest("[data-a]")?.dataset.a;
			if (a === "prev") to(st.i - 1, true);
			if (a === "next") to(st.i + 1, true);
			if (a === "play") {
				togglePlay();
			}
		});
		stage.tabIndex = stage.tabIndex >= 0 ? stage.tabIndex : 0;
		stage.addEventListener("keydown", (e) => {
			if (e.key === " ") {
				e.preventDefault();
				btn("play").click();
			}
			if (e.key === "ArrowRight") btn("next").click();
			if (e.key === "ArrowLeft") btn("prev").click();
		});
		const api = {
			progress(f) {
				if (!st.finished)
					segs[st.i].firstChild.style.width =
						`${Math.round(Math.min(1, f) * 100)}%`;
			},
			done() {
				st.finished = true;
				paint();
				if (st.auto && st.i < parts.length - 1)
					st.hold = setTimeout(() => to(st.i + 1, false), 2600);
			},
			get index() {
				return st.i;
			},
			get paused() {
				return st.paused;
			},
			set auto(v) {
				st.auto = v;
				paint();
			},
			start() {
				to(0, false);
			},
		};
		paint();
		return api;
	}
	window.FlawlezzSteps = { mount };
})();
