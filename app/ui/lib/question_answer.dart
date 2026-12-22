import 'package:flutter/widgets.dart';

/// The answer inside a draft that the learner can also type in. It takes the
/// first line. Whatever else is in the draft belongs to the learner.
class AnswerSlot {
  AnswerSlot(this.draft, this.reads);
  final TextEditingController draft;

  /// Whether a whole line is an answer to this question.
  final bool Function(String line) reads;

  // Lets the learner carry on typing right behind an answer that was put
  // here. Typed text alone never counts: "No idea" does not choose "No".
  String? _put;

  static final _continues = RegExp(r'^[.,/]?[\p{L}\p{N}]', unicode: true);

  /// The answer now in the draft, or null when there is none.
  String? get answer {
    final text = draft.text;
    final line = text.split('\n').first;
    if (reads(line.trim())) return line;
    final put = _put;
    return put != null &&
            text.startsWith(put) &&
            !_continues.hasMatch(text.substring(put.length))
        ? put
        : null;
  }

  /// Writes [next] in place of the current answer, or above the text that is
  /// already there.
  void put(String next) {
    final text = draft.text;
    final old = answer;
    final rest = old != null
        ? text.substring(old.length)
        : text.trim().isEmpty
        ? ''
        : '\n$text';
    _put = next;
    draft.value = TextEditingValue(
      text: '$next$rest',
      selection: TextSelection.collapsed(offset: next.length + rest.length),
    );
  }
}
