"""Compares ways to embed a long request for the library lookup: the full
request, its head (the subject before the first colon or full stop), and
its sentences. Run from packages/visual_script in the dev shell:
  python3 eval/retrieval_long.py $EVAL_LOOKUP_MODELS
"""
import glob, json, re, sys, time
import numpy as np, onnxruntime as ort
from tokenizers import Tokenizer
M = sys.argv[1] + "/embeddinggemma-300m-ONNX"
sess = ort.InferenceSession(M + "/onnx/model_q4.onnx", providers=["CPUExecutionProvider"])
tok = Tokenizer.from_file(M + "/tokenizer.json"); tok.enable_truncation(512)
names = [o.name for o in sess.get_outputs()]
def embed(t):
    e = tok.encode(t)
    f = {"input_ids": np.array([e.ids], dtype=np.int64), "attention_mask": np.array([e.attention_mask], dtype=np.int64)}
    v = sess.run(None, f)[names.index("sentence_embedding")][0]
    return v / np.linalg.norm(v)
def doc_text(e):
    parts = (e.get("art") or {}).get("parts") or {}
    labels = ", ".join(p.get("label", k) for k, p in parts.items())
    return f"{e['title']}. {e['description']} Tags: {', '.join(e['tags'])}." + (f" Parts: {labels}." if labels else "")
entries = [json.load(open(f)) for f in sorted(glob.glob("library/entries/*.json"))]
ids = [e["id"] for e in entries]
D = np.array([embed("title: none | text: " + doc_text(e)) for e in entries])
cases = json.load(open("eval/retrieval.json"))
Q = "task: search result | query: "
def head(q):
    m = re.split(r"[:.]", q, maxsplit=1)
    return m[0].strip()
def bare(q):
    """The head without dates and numbers; the same as lookup_server.subject."""
    sys.path.insert(0, "eval")
    from lookup_server import subject
    return subject(q)
def sentences(q):
    return [s.strip() for s in re.split(r"[:.;]\s+", q) if len(s.strip()) > 3]
methods = {
  "full": lambda q: [q],
  "head": lambda q: [head(q)],
  "head, no numbers": lambda q: [bare(q)],
  "max(full, head)": lambda q: [q, head(q)],
  "max(sentences)": lambda q: sentences(q) or [q],
  "max(full, sentences)": lambda q: [q] + sentences(q),
  "mean(full, head)": None,
}
def rank(texts, mode="max"):
    V = np.array([embed(Q + t) for t in texts])
    S = D @ V.T
    s = S.mean(1) if mode == "mean" else S.max(1)
    o = np.argsort(-s)[:5]
    return [(ids[i], float(s[i])) for i in o]
def score(rows):
    def ok(c, r, t):
        top = r[0]; says = top[1] >= t
        return (not says) if not c["expect"] else (says and top[0] in c["expect"])
    def acc(idx, t): return sum(ok(cases[i], rows[i], t) for i in idx)
    halves = [list(range(0, len(cases), 2)), list(range(1, len(cases), 2))]
    cv = 0
    for a, b in [(0, 1), (1, 0)]:
        ts = sorted({rows[i][0][1] for i in halves[a]})
        t = max(ts, key=lambda t: acc(halves[a], t)); cv += acc(halves[b], t)
    allt = sorted({r[0][1] for r in rows}); best = max(allt, key=lambda t: acc(range(len(cases)), t))
    fit = [(c, r) for c, r in zip(cases, rows) if c["expect"]]
    top1 = sum(r[0][0] in c["expect"] for c, r in fit) / len(fit)
    groups = {}
    for g in ["eval seen", "eval held out", "synonym", "nothing fits"]:
        idx = [i for i, c in enumerate(cases) if c["group"] == g]
        groups[g] = f"{acc(idx, best)}/{len(idx)}"
    return cv / len(cases), top1, best, groups
for name, f in methods.items():
    t0 = time.time()
    if f is None:
        rows = [rank([c["query"], head(c["query"])], "mean") for c in cases]
    else:
        rows = [rank(f(c["query"])) for c in cases]
    ms = (time.time() - t0) * 1000 / len(cases)
    cv, top1, t, g = score(rows)
    print(f"{name:22s} cv {cv:.0%}  top1 {top1:.0%}  thr {t:.3f}  {g}  {ms:.0f} ms/lookup")
    if name in ("head", "head, no numbers"):
        for c, r in zip(cases, rows):
            if c["group"] == "eval held out" and c["expect"]:
                print("    ", c["id"], c["expect"], r[:2])
