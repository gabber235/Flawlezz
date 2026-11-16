# Diagnostic probing, forgetting, and progress

Summary of a literature scan (abstracts and excerpts, not full texts).

## Probing

- ALEKS is the proven adaptive placement system. It stops when no item is uncertain, or at a cap (29 items plus one validation item; up to 16 for K-12). It applies the prerequisite structure to sort topics into known, unknown, and uncertain.
- No precedent found for a literal binary search over a prerequisite chain. The closest is ALEKS keeping estimates consistent with prerequisites.
- Diagnostic multiple choice (Eedi, Craig Barton): one correct answer and three distractors, each built on a common misconception, so a wrong pick says which misconception.
- Confidence as a second tier: a confident wrong answer signals a misconception; low confidence signals a gap.
- Open "what do you know about X" questions measure recognition and self-judgment, which learners overrate (opinion). Apply-to-a-new-case and predict-the-outcome items probe depth best per question (opinion).

## Forgetting

| Model                                          | Tracks                                                               | Fit for sparse, concept-level evidence |
| ---------------------------------------------- | -------------------------------------------------------------------- | -------------------------------------- |
| Half-life regression (Settles and Meeder 2016) | one half-life per item from right/wrong counts and time since review | good, few parameters                   |
| FSRS                                           | stability, difficulty, retrievability                                | weak, needs many reviews               |
| BKT with forgetting                            | mastery probability plus forget parameter                            | weak, unstable parameters              |

- Start with one half-life per concept. Predicted recall = 2^(-elapsed / half-life). Re-check at session start when it falls below about 0.8 to 0.9. A successful re-check grows the half-life, a failure shrinks it. Skip concepts reviewed in the previous session; keep a minimum gap.
- Dunlosky et al. 2013: practice testing and distributed practice are high utility; rereading, highlighting, summarizing are low.

## Progress

- Bloom 1984 (2 sigma for tutoring, about 1 for mastery learning) is doubted by later reviews; mastery effects are smaller in replications.
- Cognitive Tutor's skillometer and the ALEKS pie show progress as concepts mastered; no controlled study of their motivational effect found.
- Show progress as concepts mastered, not time spent (opinion).

## Sources

- https://jmatayoshi.github.io/publications/AIED2019_assessment_stopping_preprint.pdf
- https://educationaldatamining.org/EDM2022/proceedings/2022.EDM-industry-track.109/index.html
- https://www.tes.com/news/three-tier-assessment-ideas-lesson-questions
- https://blog.duolingo.com/how-we-learn-how-you-learn
- https://docs.ankiweb.net/faqs/what-spaced-repetition-algorithm.md
- https://www.psychologicalscience.org/news/releases/which-study-strategies-make-the-grade.html
- https://nintil.com/bloom-sigma/
- https://core.ac.uk/download/480756392.pdf
- https://www.fi.muni.cz/~xpelanek/publications/umuai-overview.pdf
