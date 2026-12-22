import 'package:flutter_test/flutter_test.dart';
import 'package:learner/visit.dart';

void main() {
  final hidden = DateTime.utc(2026, 12, 21, 12);
  Visit after(Duration away, {bool lesson = false}) => returnVisit(
    activeLesson: lesson,
    awaySince: hidden,
    now: hidden.add(away),
  );

  test('home visit changes exactly one hour after hiding', () {
    expect(after(Duration.zero), Visit.sameHome);
    expect(
      after(const Duration(hours: 1) - const Duration(microseconds: 1)),
      Visit.sameHome,
    );
    expect(after(const Duration(hours: 1)), Visit.freshHome);
    expect(after(const Duration(days: 1)), Visit.freshHome);
    expect(
      returnVisit(activeLesson: false, awaySince: null, now: hidden),
      Visit.freshHome,
    );
  });

  test('a lesson takes precedence on resume and cold start', () {
    expect(after(const Duration(days: 2), lesson: true), Visit.lesson);
    expect(
      returnVisit(activeLesson: true, awaySince: null, now: hidden),
      Visit.lesson,
    );
  });
}
