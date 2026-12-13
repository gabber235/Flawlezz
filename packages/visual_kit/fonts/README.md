# Fonts

- **Fredoka**, **Lexend**: the stage type (see `lib/src/stage/palette.dart`).
- Fallbacks, so symbols and Korean never draw as empty boxes:
  - `NotoSans-Medium-Fallback.ttf`: Noto Sans at weight 500, subset to Latin, Greek, combining marks, punctuation, super and subscripts, currency, letterlike symbols and number forms.
  - `NotoSansMath-Fallback.otf`: Noto Sans Math, subset to arrows, maths operators, technical symbols, shapes and maths letters.
  - `NotoSansKR-Hangul.otf`: Noto Sans KR Regular, subset to Hangul jamo, compatibility jamo, CJK punctuation and all Hangul syllables.

Subset with fonttools (`fonttools varLib.instancer`, then `pyftsubset --unicodes=...`). All Noto fonts are under the SIL Open Font License 1.1 (`OFL-Noto.txt`).
