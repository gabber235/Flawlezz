import 'package:flutter/foundation.dart';

import 'question.dart';

enum Speaker { learner, tutor }

/// What goes along with a message.
@immutable
class Added {
  const Added({this.pictures = const [], this.texts = const []});

  /// Where each picture can be loaded from.
  final List<String> pictures;

  /// The titles of documents and Library texts.
  final List<String> texts;

  bool get isEmpty => pictures.isEmpty && texts.isEmpty;
  bool get isNotEmpty => !isEmpty;

  @override
  bool operator ==(Object other) =>
      other is Added &&
      listEquals(other.pictures, pictures) &&
      listEquals(other.texts, texts);

  @override
  int get hashCode =>
      Object.hash(Object.hashAll(pictures), Object.hashAll(texts));
}

typedef Turn = ({
  Speaker speaker,
  String text,

  /// What the learner sent along with their message.
  Added added,
  bool streaming,
  StudyQuestion? question,
  String? activity,
  int order,
  int step,
});

typedef Option = ({String title, String why});
typedef Proposal = ({
  // Older home servers expose the plan without an atomic Start ID.
  String? id,
  Option pick,
  num? minutes,
  String? scope,
  List<Option> alternatives,
});
