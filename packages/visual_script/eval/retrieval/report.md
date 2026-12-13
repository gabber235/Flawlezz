# Library retrieval: methods compared

106 labelled requests against 54 entries (74 with a fitting entry, 32 where nothing fits). Top 1 and recall at 3 count only requests with a fit. Accuracy counts every request: the top entry must fit, or the method must say nothing fits (top score under the threshold). The threshold is the best one on this set, so accuracy is optimistic by a little; top 1 and recall at 3 do not depend on it. Time is one lookup on this machine's CPU, after the model is loaded.

| Method                                              | Top 1 | Recall at 3 | Accuracy (with nothing fits) | Accuracy, cross validated | Eval seen | Eval held out | Synonyms | Nothing fits | Lookup median | Lookup p95 | Footprint                        |
| --------------------------------------------------- | ----- | ----------- | ---------------------------- | ------------------------- | --------- | ------------- | -------- | ------------ | ------------- | ---------- | -------------------------------- |
| word search (bm25)                                  | 91%   | 97%         | 76% (threshold 5.95)         | 73%                       | 6/20      | 5/11          | 58/61    | 12/14        | 0.0 ms        | 0.2 ms     | in process, no model             |
| gemini-embedding-001                                | 99%   | 99%         | 87% (threshold 0.638)        | 83%                       | 13/20     | 8/11          | 57/61    | 14/14        | 251.6 ms      | 280.4 ms   | Gemini API, network round trip   |
| EmbeddingGemma 300M int8                            | 96%   | 97%         | 89% (threshold 0.285)        | 86%                       | 14/20     | 8/11          | 59/61    | 13/14        | 227.9 ms      | 270.3 ms   | 309 MB on disk, loads in 1156 ms |
| EmbeddingGemma 300M q4                              | 96%   | 97%         | 89% (threshold 0.329)        | 88%                       | 16/20     | 7/11          | 57/61    | 14/14        | 21.4 ms       | 52.1 ms    | 197 MB on disk, loads in 1498 ms |
| BGE small en v1.5 int8                              | 92%   | 97%         | 83% (threshold 0.611)        | 81%                       | 13/20     | 6/11          | 57/61    | 12/14        | 6.0 ms        | 13.6 ms    | 34 MB on disk, loads in 185 ms   |
| hybrid: bm25 + gemini-embedding-001                 | 96%   | 97%         | 85% (threshold 0.0325)       | 84%                       | 12/20     | 9/11          | 59/61    | 10/14        | 251.7 ms      | 280.5 ms   | rank fusion of both              |
| rerank: gemini-embedding-001 + MiniLM cross encoder | 91%   | 97%         | 86% (threshold -8.16)        | 85%                       | 14/20     | 7/11          | 56/61    | 14/14        | 413.3 ms      | 537.2 ms   | +23 MB reranker                  |

## Long requests

Eval requests are long (a subject, then details), and their details dilute the match: the right entry ranks first for binary-search and magellan but scores under the threshold. Embedding only the head (`eval/retrieval_long.py`, EmbeddingGemma q4):

| Query text                      | Accuracy, cross validated | Eval seen | Eval held out | Synonyms | Nothing fits |
| ------------------------------- | ------------------------- | --------- | ------------- | -------- | ------------ |
| full request                    | 88%                       | 16/20     | 7/11          | 57/61    | 14/14        |
| **head only** (threshold 0.318) | 86%                       | 15/20     | **10/11**     | 56/61    | 14/14        |
| best of full and head           | 88%                       | 16/20     | 7/11          | 57/61    | 14/14        |
| best sentence                   | 83%                       | 13/20     | 7/11          | 55/61    | 14/14        |

The lookup matches the head: 25 of the 31 eval requests right against 23, at a small cost on short synonym queries, and shorter text embeds faster.
