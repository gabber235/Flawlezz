import 'package:flutter_test/flutter_test.dart';
import 'package:learner_ui/passage.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('a page takes taps once it is in sight, before it settles', (
    t,
  ) async {
    var taps = 0;
    Future<void> show(Place place) => t.pumpWidget(
      MaterialApp(
        home: Passage(
          place: place,
          child: TextButton(onPressed: () => taps++, child: Text(place.name)),
        ),
      ),
    );
    await show(Place.home);
    for (final place in [Place.lesson, Place.home]) {
      taps = 0;
      await show(place);
      await t.pump(const Duration(milliseconds: 50));
      await t.tapAt(const Offset(400, 300));
      expect(taps, 0, reason: 'too early for ${place.name}');
      await t.pump(const Duration(milliseconds: 150));
      expect(t.hasRunningAnimations, isTrue);
      await t.tapAt(const Offset(400, 300));
      expect(taps, 1, reason: place.name);
      await t.pumpAndSettle();
    }
  });
}
