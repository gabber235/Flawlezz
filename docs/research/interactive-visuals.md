# What makes an interactive visual teach

Summary of a literature scan (abstracts and excerpts, not full texts).

## Findings

- Animation beats static pictures mainly when the learner must learn how something changes over time (Höffler & Leutner 2007 meta-analysis, d about 0.37 overall, higher for procedural content; Ploetzner, Berney & Bétrancourt 2020). The effect is contested for purely conceptual goals.
- Animations fail when they are too fast or complex to perceive (Tversky, Morrison & Betrancourt 2002, the Apprehension Principle), and when a continuous event is better understood as discrete steps.
- Mayer's segmenting, pretraining, signaling, and coherence principles point consistently in the same direction; effect sizes vary between summaries.
- Predict, then simulate improves prediction and explanation quality (Anderson 2003).
- Learner control alone is not enough (Lowe); segmented, learner-paced animation helps on hard questions (Hasler, Kersten & Sweller 2007, secondary source).
- Several simultaneous changes and salient irrelevant motion overload learners (Lowe 2003, secondary).
- Practice: explorables guide attention to a specific phenomenon (Victor); withheld answers act as a cognitive gate (Case); limited controls give implicit guidance (PhET, from think-aloud interviews).

## Checklist for a teaching widget

1. Start paused on the first frame, with the initial state labeled.
2. Step button and a slow default speed; very slow speeds available. (evidence)
3. Named phases the learner advances through, such as slow start, loss, recovery. (evidence)
4. One changing variable per control, plus reset. (partly evidence)
5. A prediction prompt before play; reveal after. (evidence)
6. A persistent history trace, such as the cwnd curve over time. (evidence)
7. Label what changed, next to the element that changed. (evidence)
8. When comparing, the same clock, axes, and scenario for both sides. (evidence)
9. No decoration or unused data. (evidence)
10. A closing question that needs the change just learned. (opinion)
11. Show the rule behind every changing number, not only the number. (trial 3 observation)

## Sources

- https://www.leibniz-ipn.de/en/research/publications/instructional-animation-versus-static-pictures-a-meta-analysis
- https://link.springer.com/article/10.1007/s11251-021-09541-w
- https://hci.stanford.edu/courses/cs448b/papers/Tversky_AnimationFacilitate_IJHCS02.pdf
- https://edtechbooks.org/docx/10349
- https://physport.org/recommendations/Entry.cfm?ID=147996
- https://par.nsf.gov/biblio/10614090-flipping-simulation-before-instruction-can-improve-students-learning-interest-perceived-competence
- https://worrydream.com/ExplorableExplanations/
- https://blog.ncase.me/explorable-explanations-4-more-design-patterns/
- https://phet.colorado.edu/publications/archive/PhET%20Interview%20Paper%20Part%20II.htm
