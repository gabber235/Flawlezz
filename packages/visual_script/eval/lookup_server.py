"""The library lookup the harness runs before the model writes: EmbeddingGemma
300M (q4 ONNX) embeds every entry once at start, then answers one JSON line
per request with the entries that fit it.

Chosen from the comparison in eval/retrieval/report.md: best cross validated
accuracy, about 20 to 50 ms a lookup on CPU, 197 MB, runs locally. A request
is matched by its subject, the head before its first colon or full stop
("Magellan's voyage around the world"): the details after it, and dates,
dilute the match (eval/retrieval_long.py, in the same report).

  python eval/lookup_server.py <models dir> <entries dir>

Prints {"ready": true, "loadMs": ...} once loaded. Then for each input line
{"query": "...", "limit": 3} prints {"hits": [{"id", "score"}], "ms": ...}
with only the entries scoring at least THRESHOLD, best first.
"""

import glob
import json
import re
import sys
import time

import numpy as np
import onnxruntime as ort
from tokenizers import Tokenizer

# The threshold with the best accuracy on eval/retrieval.json for this model
# matching subjects (report.md); under it the lookup says nothing fits.
THRESHOLD = 0.318
MODEL = "embeddinggemma-300m-ONNX"
QUERY = "task: search result | query: "
DOC = "title: none | text: "


def doc_text(e):
    """Must match retrieval_compare.py, which the threshold was tuned on."""
    parts = (e.get("art") or {}).get("parts") or {}
    labels = ", ".join(p.get("label", k) for k, p in parts.items())
    return (
        f"{e['title']}. {e['description']} Tags: {', '.join(e['tags'])}."
        + (f" Parts: {labels}." if labels else "")
    )


def subject(request):
    """The head of a request, before its first colon or full stop, without
    its dates and numbers ("from 1519 to 1522"), which carry no subject and
    pull the match away from it."""
    head = re.split(r"[:.]", request, maxsplit=1)[0].strip() or request
    bare = re.sub(
        r"\b(?:from|in|between|around|circa)?\s*\d[\d,.]*(?:\s*(?:to|and|-)\s*\d[\d,.]*)?",
        " ",
        head,
    )
    bare = re.sub(r"(?:\s*,)+\s*$", "", bare)
    bare = re.sub(r"\s+", " ", re.sub(r"(?:\s*,){2,}", ",", bare)).strip()
    return bare or head


def main():
    models, entries_dir = sys.argv[1], sys.argv[2]
    t = time.time()
    # A few threads: as fast as one per core on an idle machine, and much
    # steadier when the machine is busy.
    opts = ort.SessionOptions()
    opts.intra_op_num_threads = 4
    opts.inter_op_num_threads = 1
    sess = ort.InferenceSession(
        f"{models}/{MODEL}/onnx/model_q4.onnx", opts, providers=["CPUExecutionProvider"]
    )
    tok = Tokenizer.from_file(f"{models}/{MODEL}/tokenizer.json")
    tok.enable_truncation(512)
    names = [o.name for o in sess.get_outputs()]

    def embed(text):
        enc = tok.encode(text)
        feed = {
            "input_ids": np.array([enc.ids], dtype=np.int64),
            "attention_mask": np.array([enc.attention_mask], dtype=np.int64),
        }
        res = sess.run(None, feed)
        if "sentence_embedding" in names:
            v = res[names.index("sentence_embedding")][0]
        else:
            m = feed["attention_mask"][0][:, None]
            v = (res[0][0] * m).sum(0) / m.sum()
        return v / np.linalg.norm(v)

    entries = [json.load(open(f)) for f in sorted(glob.glob(f"{entries_dir}/*.json"))]
    ids = [e["id"] for e in entries]
    docs = np.array([embed(DOC + doc_text(e)) for e in entries])
    print(json.dumps({"ready": True, "loadMs": round((time.time() - t) * 1000)}), flush=True)

    for line in sys.stdin:
        if not line.strip():
            continue
        req = json.loads(line)
        t = time.time()
        s = docs @ embed(QUERY + subject(req["query"]))
        order = np.argsort(-s)[: req.get("limit", 3)]
        hits = [{"id": ids[i], "score": round(float(s[i]), 3)} for i in order if s[i] >= THRESHOLD]
        print(json.dumps({"hits": hits, "ms": round((time.time() - t) * 1000, 1)}), flush=True)


if __name__ == "__main__":
    main()
