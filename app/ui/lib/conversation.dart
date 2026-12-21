enum Speaker { learner, tutor }

typedef Turn = ({
  Speaker speaker,
  String text,
  bool streaming,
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
