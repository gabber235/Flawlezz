# Direct and hybrid composition

This compares two ways to compose a scene, for step 5 of the [composition plan](../../../docs/rewrite/composition.md#delivery-order-and-decision-gates). In **direct**, the tutor does everything. In **hybrid**, it can also hand a composition to a fast helper and go on with the learner. Both arms get the same tasks, scene, rules and tools. Hybrid adds one tool, `delegate`.

Run it from `app/`. By default it is offline, free and gives the same result every time.

```sh
dart tool/composition_eval/run.dart
flutter test test/composition_eval_test.dart
```

The offline replies, timings and costs are **invented**. They test the harness. They are no evidence for either arm.

## Live runs

A live run costs money and sends the synthetic tasks to OpenRouter. Check the current routes and prices first.

```sh
secretspec run -- dart tool/composition_eval/run.dart --live --repeat=5 --max-usd=2 --out=/tmp/composition.json
```

The helper defaults to DeepSeek V4.1 Flash 1214 and the tutor to Claude Sonnet 5.5, the product's OpenRouter default. `--max-usd` is checked between runs, so one run can go over it. It counts only the cost that providers report.

## What is measured

- **First useful**: the first accepted scene edit, or a statement about a reading that matches it. “One moment” does not count.
- **First correct**: when the scene started to work and stayed working. The check turns the learner's controls on a copy and compares the readings with known answers.
- **Failures**: wrong or abandoned scenes, changed learner work, an answer given away, or a question left unanswered. Their times are left out and their cost is kept.
- **Per call**, in the JSON: provider, time to first token, speed, cost and errors. An unreported cost makes the total “at least”.

Times run from the learner's last handover and include the handoff, checks and retries. In two tasks the learner acts just before the first delivery. They turn the dial in one and change their mind in the other, so both arms must cope with outdated work.

## What it leaves out

- **Teaching quality.** Only numbers in speech are checked. Read `said` in the JSON to judge the words.
- **Visual quality, input to paint and the closing moment.** They need the app and separate tests.
- **Real lessons.** Four small synthetic tasks cannot settle the default. Keep direct composition until the hybrid wins on real tasks without a loss of quality.
