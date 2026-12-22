"""Compares ways to find library entries for a request on the labelled set
eval/retrieval.json: the word search (bm25, ranked by bin/library_rank.dart),
Gemini embeddings, local ONNX embedding models, a hybrid, and a reranker.

Run from packages/visual_script, with the Gemini key injected by secretspec:
  dart run bin/library_rank.dart eval/retrieval.json eval/retrieval/bm25.json
  secretspec run --reason "..." -- python eval/retrieval_compare.py <models dir>

Needs numpy, onnxruntime, tokenizers and requests. Writes
eval/retrieval/report.md and per method rankings. The key is read from the
environment only and never written anywhere.
"""

import glob
import json
import os
import statistics
import sys
import time

import numpy as np
import onnxruntime as ort
import requests
from tokenizers import Tokenizer

MODELS = sys.argv[1] if len(sys.argv) > 1 else "models"
OUT = "eval/retrieval"
os.makedirs(OUT, exist_ok=True)

cases = json.load(open("eval/retrieval.json"))
entries = [json.load(open(f)) for f in sorted(glob.glob("library/entries/*.json"))]
ids = [e["id"] for e in entries]


def doc_text(e):
    parts = (e.get("art") or {}).get("parts") or {}
    labels = ", ".join(p.get("label", k) for k, p in parts.items())
    return (
        f"{e['title']}. {e['description']} Tags: {', '.join(e['tags'])}."
        + (f" Parts: {labels}." if labels else "")
    )


docs = [doc_text(e) for e in entries]


# Embedding methods ---------------------------------------------------------


class Onnx:
    """A sentence embedding model in ONNX with its tokenizer."""

    def __init__(self, name, path, file, query_prefix, doc_prefix, pool):
        t = time.time()
        self.name = name
        self.sess = ort.InferenceSession(
            f"{MODELS}/{path}/onnx/{file}", providers=["CPUExecutionProvider"]
        )
        self.tok = Tokenizer.from_file(f"{MODELS}/{path}/tokenizer.json")
        self.tok.enable_truncation(512)
        self.qp, self.dp, self.pool = query_prefix, doc_prefix, pool
        self.load_ms = (time.time() - t) * 1000
        size = 0
        for f in glob.glob(f"{MODELS}/{path}/onnx/{file}*"):
            size += os.path.getsize(f)
        self.mb = size / 1e6
        self.inputs = {i.name for i in self.sess.get_inputs()}

    def embed(self, texts):
        out = []
        for t in texts:
            enc = self.tok.encode(t)
            feed = {
                "input_ids": np.array([enc.ids], dtype=np.int64),
                "attention_mask": np.array([enc.attention_mask], dtype=np.int64),
            }
            if "token_type_ids" in self.inputs:
                feed["token_type_ids"] = np.zeros_like(feed["input_ids"])
            res = self.sess.run(None, feed)
            names = [o.name for o in self.sess.get_outputs()]
            if "sentence_embedding" in names:
                v = res[names.index("sentence_embedding")][0]
            elif self.pool == "cls":
                v = res[0][0][0]
            else:
                m = feed["attention_mask"][0][:, None]
                v = (res[0][0] * m).sum(0) / m.sum()
            out.append(v / np.linalg.norm(v))
        return np.array(out)

    def queries(self, qs):
        return self.embed([self.qp + q for q in qs])

    def documents(self, ds):
        return self.embed([self.dp + d for d in ds])


class Gemini:
    name = "gemini-embedding-001"
    mb = 0
    load_ms = 0

    def __init__(self):
        self.key = os.environ["GEMINI_API_KEY"]
        self.url = "https://generativelanguage.googleapis.com/v1beta/models/gemini-embedding-001"

    def _batch(self, texts, task):
        out = []
        for i in range(0, len(texts), 50):
            r = requests.post(
                f"{self.url}:batchEmbedContents",
                headers={"x-goog-api-key": self.key},
                json={
                    "requests": [
                        {
                            "model": "models/gemini-embedding-001",
                            "content": {"parts": [{"text": t}]},
                            "taskType": task,
                            "outputDimensionality": 768,
                        }
                        for t in texts[i : i + 50]
                    ]
                },
                timeout=60,
            )
            r.raise_for_status()
            out += [e["values"] for e in r.json()["embeddings"]]
        v = np.array(out)
        return v / np.linalg.norm(v, axis=1, keepdims=True)

    def documents(self, ds):
        return self._batch(ds, "RETRIEVAL_DOCUMENT")

    def query_one(self, q):
        r = requests.post(
            f"{self.url}:embedContent",
            headers={"x-goog-api-key": self.key},
            json={
                "content": {"parts": [{"text": q}]},
                "taskType": "RETRIEVAL_QUERY",
                "outputDimensionality": 768,
            },
            timeout=30,
        )
        r.raise_for_status()
        v = np.array(r.json()["embedding"]["values"])
        return v / np.linalg.norm(v)

    def queries(self, qs):
        return np.array([self.query_one(q) for q in qs])


def rank_embed(model):
    dv = model.documents(docs)
    rows = []
    for c in cases:
        t = time.time()
        q = model.queries([c["query"]])[0]
        s = dv @ q
        order = np.argsort(-s)[:10]
        ms = (time.time() - t) * 1000
        rows.append(
            {
                "query": c["query"],
                "ms": ms,
                "hits": [{"id": ids[i], "score": float(s[i])} for i in order],
            }
        )
    return rows, dv


class Reranker:
    def __init__(self, path):
        self.sess = ort.InferenceSession(
            f"{MODELS}/{path}/onnx/model_quantized.onnx",
            providers=["CPUExecutionProvider"],
        )
        self.tok = Tokenizer.from_file(f"{MODELS}/{path}/tokenizer.json")
        self.tok.enable_truncation(512)
        self.mb = os.path.getsize(f"{MODELS}/{path}/onnx/model_quantized.onnx") / 1e6

    def score(self, q, texts):
        out = []
        for t in texts:
            enc = self.tok.encode(q, t)
            feed = {
                "input_ids": np.array([enc.ids], dtype=np.int64),
                "attention_mask": np.array([enc.attention_mask], dtype=np.int64),
                "token_type_ids": np.array([enc.type_ids], dtype=np.int64),
            }
            out.append(float(self.sess.run(None, feed)[0][0][0]))
        return out


# Scoring -------------------------------------------------------------------


def evaluate(rows, threshold=None):
    """Top 1 and recall at 3 on cases with a fit; with a score threshold,
    accuracy over all cases counting 'nothing fits' answers."""
    fit = [(c, r) for c, r in zip(cases, rows) if c["expect"]]
    top1 = sum(r["hits"][0]["id"] in c["expect"] for c, r in fit if r["hits"]) / len(fit)
    r3 = sum(any(h["id"] in c["expect"] for h in r["hits"][:3]) for c, r in fit) / len(fit)

    def acc(t):
        ok = 0
        for c, r in zip(cases, rows):
            top = r["hits"][0] if r["hits"] else None
            says = top is not None and top["score"] >= t
            if not c["expect"]:
                ok += not says
            else:
                ok += says and top["id"] in c["expect"]
        return ok / len(cases)

    if threshold is None:
        scores = sorted({h["score"] for r in rows for h in r["hits"][:1]})
        best = max(scores, key=acc)
        threshold = best
    by_group = {}
    for g in ["eval seen", "eval held out", "synonym", "nothing fits"]:
        sub = [(c, r) for c, r in zip(cases, rows) if c["group"] == g]
        ok = 0
        for c, r in sub:
            top = r["hits"][0] if r["hits"] else None
            says = top is not None and top["score"] >= threshold
            ok += (not says) if not c["expect"] else (says and top["id"] in c["expect"])
        by_group[g] = f"{ok}/{len(sub)}"
    # Two fold cross validation of the threshold: pick it on one half of the
    # cases, count on the other, both ways round.
    def acc_on(idx, t):
        ok = 0
        for i in idx:
            c, r = cases[i], rows[i]
            top = r["hits"][0] if r["hits"] else None
            says = top is not None and top["score"] >= t
            ok += (not says) if not c["expect"] else (says and top["id"] in c["expect"])
        return ok

    halves = [list(range(0, len(cases), 2)), list(range(1, len(cases), 2))]
    cv = 0
    for a, b in [(0, 1), (1, 0)]:
        ts = sorted({rows[i]["hits"][0]["score"] for i in halves[a] if rows[i]["hits"]})
        t = max(ts, key=lambda t: acc_on(halves[a], t))
        cv += acc_on(halves[b], t)
    ms = [r["ms"] for r in rows]
    return {
        "cv": cv / len(cases),
        "top1": top1,
        "recall3": r3,
        "accuracy": acc(threshold),
        "threshold": threshold,
        "groups": by_group,
        "ms_median": statistics.median(ms),
        "ms_p95": sorted(ms)[int(len(ms) * 0.95)],
    }


def rrf(a, b, k=60):
    out = []
    for ra, rb in zip(a, b):
        s = {}
        for rows in (ra, rb):
            for i, h in enumerate(rows["hits"]):
                s[h["id"]] = s.get(h["id"], 0) + 1 / (k + i + 1)
        hits = sorted(s.items(), key=lambda x: -x[1])[:10]
        out.append(
            {
                "query": ra["query"],
                "ms": ra["ms"] + rb["ms"],
                "hits": [{"id": i, "score": v} for i, v in hits],
            }
        )
    return out


def main():
    results = {}
    meta = {}
    bm25 = json.load(open(f"{OUT}/bm25.json"))
    results["word search (bm25)"] = bm25
    meta["word search (bm25)"] = "in process, no model"

    models = [
        Onnx(
            "EmbeddingGemma 300M int8",
            "embeddinggemma-300m-ONNX",
            "model_quantized.onnx",
            "task: search result | query: ",
            "title: none | text: ",
            "mean",
        ),
        Onnx(
            "EmbeddingGemma 300M q4",
            "embeddinggemma-300m-ONNX",
            "model_q4.onnx",
            "task: search result | query: ",
            "title: none | text: ",
            "mean",
        ),
        Onnx(
            "BGE small en v1.5 int8",
            "bge-small-en-v1.5",
            "model_quantized.onnx",
            "Represent this sentence for searching relevant passages: ",
            "",
            "cls",
        ),
    ]
    if os.environ.get("GEMINI_API_KEY"):
        models.insert(0, Gemini())
    for m in models:
        rows, _ = rank_embed(m)
        results[m.name] = rows
        meta[m.name] = (
            "Gemini API, network round trip"
            if m.mb == 0
            else f"{m.mb:.0f} MB on disk, loads in {m.load_ms:.0f} ms"
        )

    # A hybrid of the word search and the best embedding, and a reranker on
    # the best embedding's top ten.
    scored = {k: evaluate(v) for k, v in results.items()}
    best = max(
        (k for k in results if k != "word search (bm25)"),
        key=lambda k: (scored[k]["recall3"], scored[k]["top1"]),
    )
    results[f"hybrid: bm25 + {best}"] = rrf(results[best], bm25)
    meta[f"hybrid: bm25 + {best}"] = "rank fusion of both"
    rr = Reranker("ms-marco-MiniLM-L-6-v2")
    text = dict(zip(ids, docs))
    rer = []
    for c, r in zip(cases, results[best]):
        t = time.time()
        top = r["hits"][:10]
        s = rr.score(c["query"], [text[h["id"]] for h in top])
        order = sorted(zip(top, s), key=lambda x: -x[1])
        rer.append(
            {
                "query": c["query"],
                "ms": r["ms"] + (time.time() - t) * 1000,
                "hits": [{"id": h["id"], "score": v} for h, v in order],
            }
        )
    results[f"rerank: {best} + MiniLM cross encoder"] = rer
    meta[f"rerank: {best} + MiniLM cross encoder"] = f"+{rr.mb:.0f} MB reranker"

    for k, v in results.items():
        if k.startswith("word search"):
            continue  # already in bm25.json
        slug = "-".join("".join(ch if ch.isalnum() else " " for ch in k.lower()).split())
        json.dump(v, open(f"{OUT}/{slug}.json", "w"))
    lines = [
        "# Library retrieval: methods compared",
        "",
        f"{len(cases)} labelled requests against {len(entries)} entries "
        f"({sum(1 for c in cases if c['expect'])} with a fitting entry, "
        f"{sum(1 for c in cases if not c['expect'])} where nothing fits). "
        "Top 1 and recall at 3 count only requests with a fit. Accuracy counts "
        "every request: the top entry must fit, or the method must say nothing "
        "fits (top score under the threshold). The threshold is the best one "
        "on this set, so accuracy is optimistic by a little; top 1 and recall "
        "at 3 do not depend on it. Time is one lookup on this machine's CPU, "
        "after the model is loaded.",
        "",
        "| Method | Top 1 | Recall at 3 | Accuracy (with nothing fits) | Accuracy, cross validated | Eval seen | Eval held out | Synonyms | Nothing fits | Lookup median | Lookup p95 | Footprint |",
        "|---|---|---|---|---|---|---|---|---|---|---|---|",
    ]
    for k, v in results.items():
        e = evaluate(v)
        g = e["groups"]
        lines.append(
            f"| {k} | {e['top1']:.0%} | {e['recall3']:.0%} | {e['accuracy']:.0%} (threshold {e['threshold']:.3g}) | {e['cv']:.0%} | "
            f"{g['eval seen']} | {g['eval held out']} | {g['synonym']} | {g['nothing fits']} | "
            f"{e['ms_median']:.1f} ms | {e['ms_p95']:.1f} ms | {meta[k]} |"
        )
    open(f"{OUT}/report.md", "w").write("\n".join(lines) + "\n")
    print("\n".join(lines))


main()
