import 'package:flutter_test/flutter_test.dart';
import 'package:learner_ui/study.dart';
import 'package:learner_ui/update_note.dart';
import 'package:material_ui/material_ui.dart';

class _Updates implements Updates {
  @override
  final ValueNotifier<bool> ready = ValueNotifier(false);
  int restarts = 0;
  bool broken = false;

  @override
  Future<void> restart() async {
    restarts++;
    if (broken) throw Exception('no room');
  }

  @override
  void putAway() => ready.value = false;
}

void main() {
  final line = find.text('An update is ready.');
  final button = find.text('Restart Flawlezz');
  late _Updates updates;
  setUp(() => updates = _Updates());

  Future<void> show(WidgetTester t, {required bool free}) async {
    await t.pumpWidget(
      MaterialApp(
        theme: const Study(true).theme,
        home: UpdateNote(
          updates: updates,
          free: free,
          child: const Scaffold(body: TextField()),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  testWidgets('it waits for the download and never shows in a lesson', (
    t,
  ) async {
    await show(t, free: true);
    await t.enterText(find.byType(TextField), 'half a thought');
    expect(line, findsNothing);

    await show(t, free: false);
    updates.ready.value = true;
    await t.pumpAndSettle();
    expect(line, findsNothing);

    await show(t, free: true);
    expect(line, findsOneWidget);
    // The page under it is still the same one.
    expect(find.text('half a thought'), findsOneWidget);
    await t.tap(button);
    await t.pumpAndSettle();
    expect(updates.restarts, 1);
  });

  testWidgets('a restart that fails says so and can be tried again', (t) async {
    updates
      ..broken = true
      ..ready.value = true;
    await show(t, free: true);
    await t.tap(button);
    await t.pumpAndSettle();
    expect(find.text('Flawlezz couldn’t restart.'), findsOneWidget);
    await t.tap(button);
    await t.pumpAndSettle();
    expect(updates.restarts, 2);
  });

  testWidgets('it can be put away', (t) async {
    updates.ready.value = true;
    await show(t, free: true);
    await t.tap(find.byTooltip('Close'));
    await t.pumpAndSettle();
    expect(line, findsNothing);
  });

  testWidgets('it fits a narrow window with large type', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(320, 568);
    t.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    updates.ready.value = true;
    await show(t, free: true);
    expect(t.takeException(), isNull);
    expect(button.hitTestable(), findsOneWidget);
  });
}
