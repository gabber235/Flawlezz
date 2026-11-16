# Teaching

What five acted-out trial lessons taught us. The rules the trials used are in [experiments/starlink/tutor.md](../experiments/starlink/tutor.md) (version 6); the application's own rules are in `engine/src/tutor-voice.ts`. Background research is in [research/probing-and-retention.md](research/probing-and-retention.md). The original feedback, word for word, is in the [discovery record](drive/learning-tool/record.yaml).

## The core

**Teach, then check.** Questions test whether teaching landed and find the edge of what you know. They never replace teaching. "I don't know" gets an explanation, never an easier question.

**Teach the general concept first,** then reason about the material.

## Finding where you stand

- Start at the hardest spot the learner might know, and jump like a binary search over the concept graph.
- One strong answer jumps far ahead. One weak answer jumps far back.
- Stop as soon as a right and a wrong answer sit next to each other. In the last trials this took **2 questions**.
- Never announce the method or a question count.

## Questions

Use the RTTI levels: R (reproduce), T1 (apply, familiar), T2 (apply, new setting), I (insight). Ask mostly T1, T2 and I.

Every question:

- Is **open but framed:** a concrete situation with every number needed.
- Asks for **one named thing** ("the queue size at frame 4"), not a vague "what happens".
- Avoids comparison words without saying what is measured. "Sooner" still got through in trial 5.
- Uses **readable units** (KB, ms). Say how frames or steps are counted.
- Offers **no options.** Recall, not recognition.
- Is judged on the **reasoning**, not only the result.

Never ask how sure the learner is. Read confidence from how they reason. Only ask for a prediction when the prompt holds all the information needed, and only about consequences of rules already shown.

## When a prediction is wrong

The test: what would an actual teacher do? The tutor helps you find it, without giving it away at once and without withholding it forever.

1. Stop at the point where the learner's reasoning split off, using their raw words.
2. Point instead of telling. Ask loose questions, not hyper-specific ones, and let them discover it with the visual.
3. If they cannot find it, assume something hidden underneath is missing, and look for that first.
4. Otherwise show the answer and ask "why might it be?".
5. They say "of course, because this", or "I don't actually get it". In the second case, work out what is missing.

"I don't know" still gets an explanation. This ladder is for when the learner gave reasoning to work from.

## Lesson shape

- **Units form a directed graph:** several starting points, paths that merge. Never a single chain.
- One unit per lesson, 2 to 4 concepts, usually 3 to 5 visible steps.
- Adapt in real time and say so briefly ("You already have this, let's make it harder").
- Skip what earlier answers already covered, visibly, and credit the learner.
- A missing prerequisite unit: stop cleanly and make it the next lesson.
- End with a closing T2 or I question, then the overview.

## Memory

| Level   | Meaning                                                          |
| ------- | ---------------------------------------------------------------- |
| unknown | Never seen                                                       |
| shaky   | Failed or weak                                                   |
| assumed | Never asked, inferred from later answers                         |
| learned | Taught in this lesson, answered right afterwards                 |
| solid   | Shown at T2 or I before being taught, or again in a later lesson |

- Predicted recall is `2^(-days since last check / half_life_days)`.
- Learned starts at a half life of 1 day, solid at 2. Success doubles it. Failure halves it and sets the level to shaky.
- Weave low-recall concepts into the next lesson. Skip anything checked in the last 12 hours.
- Anything taught in this lesson is learned, never solid. A thin answer is not solid.

## Staying true to the material

The tutor once stated a rule the paper never gave, and an invented "10 KB" was remembered as real. Mark your own example numbers and simplifications as yours, in the chat and in the visual. In the application, claims should link to their source.

When sources disagree, say so and show who says what. Numbers that matter, such as a dose, are always quoted from a cited source.

## What the trials did and did not show

| Trial | Rules | Main lesson                                                                                  |
| ----- | ----- | -------------------------------------------------------------------------------------------- |
| 1     | v1    | Probing was too open and turned into teaching. No boundaries, no sense of progress           |
| 2     | v2    | Multiple choice fails. Too easy. Units must be a graph. Length was very good                 |
| 3     | v3    | Questions replaced teaching, causing real frustration. Question phrasing was "truly amazing" |
| 4     | v4    | "By far the best." Quick probing, perfect size. Too many bullets, not enough visuals         |
| 5     | v5    | Pleasant, perfect length. Earned skips motivate. Invented details look like facts            |

**Limits of this evidence:**

- Version 6 of the rules has never been tried.
- One learner, one goal.
- All five trials ran on one model (Claude Opus 5.5). Before relying on the tutor, run the same lesson on 2 or 3 models.
- All within about two days, so real forgetting over weeks is untested.
