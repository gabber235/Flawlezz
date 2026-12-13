# Fonts

The type of the lesson concepts (`lib/lesson_concepts/look.dart`). All three are variable in weight and under the SIL Open Font License 1.1 (the `OFL-*.txt` files).

- **Bricolage Grotesque**: the tutor's line where it is set large. Optical size fixed at 28, width at 100.
- **Atkinson Hyperlegible Next**: everything read at text size.
- **Shantell Sans**: the learner's own words. Bounce and spacing fixed at 0, informality at 35.

Each is cut down to Latin, punctuation and the few symbols the concepts use, with fonttools (`fonttools varLib.instancer`, then `pyftsubset --unicodes=...`).
