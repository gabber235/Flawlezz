import 'question.dart';

enum Speaker { learner, tutor }

typedef Turn = ({
  Speaker speaker,
  String text,

  /// Where the picture the learner showed can be loaded from.
  String? picture,

  /// The title of the Library text the learner added to their message.
  String? material,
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
