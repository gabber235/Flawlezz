/// Home records the first hidden instant and consumes it on resume or reopen.
/// A missing timestamp means there is no previous visit to restore.
enum Visit { lesson, sameHome, freshHome }

Visit returnVisit({
  required bool activeLesson,
  required DateTime? awaySince,
  required DateTime now,
}) {
  if (activeLesson) return Visit.lesson;
  if (awaySince != null &&
      now.difference(awaySince) < const Duration(hours: 1)) {
    return Visit.sameHome;
  }
  return Visit.freshHome;
}
