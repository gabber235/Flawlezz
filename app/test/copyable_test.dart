import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learner_ui/copyable.dart';
import 'package:learner_ui/lesson_notebook.dart';
import 'package:learner_ui/question.dart';
import 'package:learner_ui/study.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  late List<String> copied;
  setUp(() => copied = []);

  Future<void> show(WidgetTester t, Widget page) async {
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied.add((call.arguments as Map)['text'] as String);
        }
        return null;
      },
    );
    await t.pumpWidget(
      MaterialApp(
        theme: const Study(false).theme,
        home: Scaffold(body: page),
      ),
    );
    await t.pumpAndSettle();
  }

  testWidgets('nothing is offered where there are no words', (t) async {
    await show(t, Copyable(text: () => '', child: const Text('A picture')));
    await t.tap(find.text('A picture'), buttons: kSecondaryButton);
    await t.pumpAndSettle();
    expect(find.text('Copy'), findsNothing);
  }, variant: TargetPlatformVariant.desktop());

  testWidgets('a right click copies, and writing goes on after it', (t) async {
    await show(
      t,
      Column(
        children: [
          Copyable(text: () => 'Clay swells', child: const Text('Clay')),
          // As on Home, where a click elsewhere leaves the line ready.
          TextField(autofocus: true, onTapOutside: (_) {}),
        ],
      ),
    );
    for (final choose in [false, true]) {
      await t.tap(find.text('Clay'), buttons: kSecondaryButton);
      await t.pumpAndSettle();
      choose
          ? await t.tap(find.text('Copy'))
          : await t.tapAt(const Offset(500, 500));
      await t.pumpAndSettle();
      expect(find.text('Copy'), findsNothing);
      expect(t.testTextInput.hasAnyClients, isTrue);
    }
    expect(copied, ['Clay swells']);
    await t.longPress(find.text('Clay'));
    await t.pumpAndSettle();
    expect(find.text('Copy'), findsNothing);
  }, variant: TargetPlatformVariant.desktop());

  testWidgets('on a phone a turn in the notebook is held to copy it, with '
      'readable formulas', (t) async {
    var chosen = 0;
    const turn = (
      order: 0,
      picture: null,
      material: null,
      request: '',
      reply: r'Pressure is $\frac{F}{A}$.',
      question: StudyQuestion(
        kind: 'choice',
        prompt: 'What doubles it?',
        options: ['Twice the force', 'Twice the area'],
      ),
    );
    await show(
      t,
      LessonNotebook(
        exchanges: const [turn],
        current: turn,
        choose: (_) => chosen++,
      ),
    );
    await t.longPress(find.textContaining('What doubles it?'));
    await t.pumpAndSettle();
    await t.tap(find.text('Copy'));
    await t.pumpAndSettle();
    expect(copied, [
      'Pressure is F / A.\n\nWhat doubles it?\n\nTwice the force\n\nTwice the area',
    ]);
    expect(chosen, 0);
  }, variant: TargetPlatformVariant.mobile());
}
