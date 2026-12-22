import 'dart:io';
import 'dart:ui' show CheckedState;

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learner_ui/question.dart';
import 'package:learner_ui/study.dart';
import 'package:material_ui/material_ui.dart';
import 'package:visual_kit/test_fonts.dart';

const _choice = StudyQuestion(
  kind: 'choice',
  prompt: 'Where does the heat go first?',
  options: ['Water', 'The pan', 'No'],
);
const _order = StudyQuestion(
  kind: 'order',
  prompt: 'Put these in order.',
  options: ['Rain', 'Vapour', 'Cloud'],
);
const _number = StudyQuestion(
  kind: 'number',
  prompt: 'How far is it?',
  unit: 'km',
);
const _long = StudyQuestion(
  kind: 'order',
  prompt:
      'A pan of water stands on a hot stove. Put what happens to the water '
      'in the order in which it happens, from the first moment to the last.',
  options: [
    'Condensation on the cold window above the stove',
    r'$E = mc^2$ holds throughout',
    'Evapotranspirationally',
    'Small bubbles let go of the bottom of the pan and rise',
    'Steam',
    'The water is as warm as the room it stands in',
  ],
);

void main() {
  setUpAll(() async {
    await loadStageFonts('../packages/visual_kit/fonts');
    for (final family in [
      'AtkinsonHyperlegibleNext',
      'BricolageGrotesque',
      'ShantellSans',
    ]) {
      final bytes = File('ui/fonts/$family.ttf').readAsBytesSync();
      final font = FontLoader('packages/learner_ui/$family')
        ..addFont(Future.value(ByteData.sublistView(bytes)));
      await font.load();
    }
  });

  late TextEditingController draft;
  setUp(() {
    draft = TextEditingController();
    addTearDown(draft.dispose);
  });

  Future<void> show(
    WidgetTester t,
    StudyQuestion question, {
    double width = 366,
    bool enabled = true,
    bool dark = false,
    bool still = false,
    double text = 1,
  }) {
    t.view
      ..physicalSize = Size(width, 900)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    return t.pumpWidget(
      MaterialApp(
        theme: Study(dark).theme,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            disableAnimations: still,
            textScaler: TextScaler.linear(text),
          ),
          child: child!,
        ),
        home: Scaffold(
          body: SingleChildScrollView(
            child: QuestionPanel(
              question: question,
              draft: draft,
              enabled: enabled,
            ),
          ),
        ),
      ),
    );
  }

  bool chosen(WidgetTester t, String option) =>
      t.getSemantics(find.text(option)).flagsCollection.isChecked ==
      CheckedState.isTrue;

  double top(WidgetTester t, String item) => t.getTopLeft(find.text(item)).dy;

  bool enabledKey(WidgetTester t, String label) => t
      .widget<ButtonStyleButton>(
        find.ancestor(
          of: find.text(label),
          matching: find.bySubtype<ButtonStyleButton>(),
        ),
      )
      .enabled;

  group('tryParse', () {
    Map<String, Object?> choice(Object? options) => {
      'kind': 'choice',
      'prompt': 'Which?',
      'options': options,
    };

    test('reads each kind, tidies it and drops what the kind cannot use', () {
      expect(
        StudyQuestion.tryParse({
          'kind': 'choice',
          'prompt': ' Which? ',
          'options': [' a\n b ', 'c'],
          'unit': 'km',
        }),
        const StudyQuestion(
          kind: 'choice',
          prompt: 'Which?',
          options: ['a b', 'c'],
        ),
      );
      expect(
        StudyQuestion.tryParse({
          'kind': 'number',
          'prompt': 'How far is it?',
          'options': ['a'],
          'unit': 'km',
        }),
        _number,
      );
    });

    test('equal data gives equal questions, order included', () {
      final a = StudyQuestion.tryParse(choice(['a', 'b']));
      final b = StudyQuestion.tryParse(choice(['a', 'b']));
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(StudyQuestion.tryParse(choice(['b', 'a']))));
    });

    test('refuses anything it cannot show whole', () {
      for (final bad in <Object?>[
        null,
        'choice',
        <Object?>[],
        {'kind': 'essay', 'prompt': 'Why?'},
        {'kind': 'number', 'prompt': '  '},
        {'kind': 'number', 'prompt': 4},
        {'kind': 'number', 'prompt': 'a' * (StudyQuestion.maxPrompt + 1)},
        {'kind': 'number', 'prompt': 'How far?', 'unit': 3},
        {
          'kind': 'number',
          'prompt': 'How far?',
          'unit': 'k' * (StudyQuestion.maxUnit + 1),
        },
        choice(null),
        choice(['a']),
        choice(['a', 'a ']),
        choice(['a', '']),
        choice(['a', 2]),
        choice(['a', 'b' * (StudyQuestion.maxOption + 1)]),
        choice([
          for (var i = 0; i <= StudyQuestion.maxOptions; i++) 'option $i',
        ]),
      ]) {
        expect(StudyQuestion.tryParse(bad), isNull, reason: '$bad');
      }
    });
  });

  group('choice', () {
    testWidgets('a tap writes the option and another tap replaces it', (
      t,
    ) async {
      await show(t, _choice);
      expect(draft.text, '');
      await t.tap(find.text('Water'));
      await t.pumpAndSettle();
      expect(draft.text, 'Water');
      expect(chosen(t, 'Water'), isTrue);
      await t.tap(find.text('The pan'));
      await t.pumpAndSettle();
      expect(draft.text, 'The pan');
      expect(chosen(t, 'Water'), isFalse);
    });

    testWidgets('typed text survives a choice and a change of mind', (t) async {
      draft.text = 'My first thought';
      await show(t, _choice);
      await t.tap(find.text('Water'));
      expect(draft.text, 'Water\nMy first thought');
      await t.tap(find.text('The pan'));
      expect(draft.text, 'The pan\nMy first thought');

      // Carrying on behind the chosen option keeps it chosen.
      draft.text = 'The pan, because it touches the fire';
      await t.pumpAndSettle();
      expect(chosen(t, 'The pan'), isTrue);
      await t.tap(find.text('Water'));
      expect(draft.text, 'Water, because it touches the fire');
    });

    testWidgets('a typed option is circled, and a sentence that starts like '
        'one is not', (t) async {
      await show(t, _choice);
      draft.text = 'the pan';
      await t.pumpAndSettle();
      expect(chosen(t, 'The pan'), isTrue);
      draft.text = 'No idea';
      await t.pumpAndSettle();
      expect(chosen(t, 'No'), isFalse);
      await t.tap(find.text('Water'));
      expect(draft.text, 'Water\nNo idea');
    });

    testWidgets('works from the keyboard', (t) async {
      await show(t, _choice);
      await t.sendKeyEvent(LogicalKeyboardKey.tab);
      await t.sendKeyEvent(LogicalKeyboardKey.tab);
      await t.sendKeyEvent(LogicalKeyboardKey.space);
      await t.pumpAndSettle();
      expect(draft.text, 'The pan');
    });
  });

  group('order', () {
    testWidgets('the order as given is an answer only once it is used', (
      t,
    ) async {
      await show(t, _order);
      expect(draft.text, '');
      await t.tap(find.text('Use this order'));
      await t.pumpAndSettle();
      expect(draft.text, 'Rain → Vapour → Cloud');
      expect(enabledKey(t, 'Use this order'), isFalse);

      // Losing the line from the draft keeps the slips and frees the button.
      draft.text = '';
      await t.pumpAndSettle();
      expect(enabledKey(t, 'Use this order'), isTrue);
    });

    testWidgets('arrows move an item, keep typed text and keep the focus', (
      t,
    ) async {
      draft.text = 'Not sure';
      await show(t, _order);
      await t.tap(find.byTooltip('Move Rain down'));
      await t.pumpAndSettle();
      expect(draft.text, 'Vapour → Rain → Cloud\nNot sure');
      expect(top(t, 'Vapour'), lessThan(top(t, 'Rain')));

      final arrow = find.descendant(
        of: find.byTooltip('Move Rain down'),
        matching: find.byIcon(Icons.arrow_downward_rounded),
      );
      Focus.of(t.element(arrow)).requestFocus();
      await t.pump();
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      await t.pumpAndSettle();
      expect(draft.text, 'Vapour → Cloud → Rain\nNot sure');
      // Rain is last now, so the focus is on its way back up.
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      await t.pumpAndSettle();
      expect(draft.text, 'Vapour → Rain → Cloud\nNot sure');
    });

    for (final (from, by, result) in [
      ('Rain', 1, 'Vapour → Cloud → Rain'),
      ('Cloud', -1, 'Cloud → Rain → Vapour'),
    ]) {
      testWidgets('dragging $from to the other end writes the order', (
        t,
      ) async {
        await show(t, _order);
        final index = _order.options.indexOf(from);
        final grip = find.byIcon(Icons.drag_indicator_rounded).at(index);
        final drag = await t.startGesture(t.getCenter(grip));
        for (var i = 0; i < 20; i++) {
          await drag.moveBy(Offset(0, by * 10));
          await t.pump(const Duration(milliseconds: 16));
        }
        expect(draft.text, '');
        await drag.up();
        await t.pumpAndSettle();
        expect(draft.text, result);
      });
    }

    testWidgets('an order in the draft comes back on a new page', (t) async {
      draft.text = 'Cloud → Rain → Vapour\nI think';
      await show(t, _order);
      expect(top(t, 'Cloud'), lessThan(top(t, 'Rain')));
      expect(top(t, 'Rain'), lessThan(top(t, 'Vapour')));
      expect(enabledKey(t, 'Use this order'), isFalse);
    });

    testWidgets('an item may hold the arrow that joins the answer', (t) async {
      const question = StudyQuestion(
        kind: 'order',
        prompt: 'Order these.',
        options: ['A', 'A → B', 'B'],
      );
      await show(t, question);
      await t.tap(find.byTooltip('Move B up'));
      await t.pumpAndSettle();
      expect(draft.text, 'A → B → A → B');
      expect(top(t, 'B'), lessThan(top(t, 'A → B')));
    });

    testWidgets('its list keeps scroll news away from the page', (t) async {
      final heard = <double>[];
      t.view
        ..physicalSize = const Size(366, 900)
        ..devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: NotificationListener<ScrollMetricsNotification>(
              onNotification: (notice) {
                heard.add(notice.metrics.viewportDimension);
                return false;
              },
              child: SizedBox.expand(
                child: SingleChildScrollView(
                  child: QuestionPanel(
                    question: _order,
                    draft: draft,
                    enabled: true,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(heard.toSet(), {900});
    });
  });

  group('number', () {
    String value(WidgetTester t) =>
        t.getSemantics(find.bySemanticsLabel('Number in your answer')).value;

    for (final (typed, read) in [
      ('12', '12 km'),
      ('12 KM', '12 km'),
      ('-3,5', '-3,5 km'),
      ('1,250.5', '1,250.5 km'),
      ('3/4', '3/4 km'),
      ('12 miles', 'None'),
      ('about 12', 'None'),
      ('1/0', 'None'),
      ('1.2.3', 'None'),
      ('9' * 40, 'None'),
    ]) {
      testWidgets('reads "$typed" as $read and leaves it alone', (t) async {
        await show(t, _number);
        draft.text = typed;
        await t.pumpAndSettle();
        expect(value(t), read);
        expect(draft.text, typed);
        expect(find.byType(TextField), findsNothing);
      });
    }

    for (final (typed, up, down) in [
      ('', '1 km', '0 km'),
      ('0.9', '1.0 km', '0.9 km'),
      ('0,29', '0,30 km', '0,29 km'),
      ('-1', '0 km', '-1 km'),
      ('12 km\nroughly', '13 km\nroughly', '12 km\nroughly'),
      ('Far', '1 km\nFar', '0 km\nFar'),
    ]) {
      testWidgets('the keys step from "$typed"', (t) async {
        draft.text = typed;
        await show(t, _number);
        await t.tap(find.byTooltip('Raise the number'));
        await t.pumpAndSettle();
        expect(draft.text, up);
        await t.tap(find.byTooltip('Lower the number'));
        await t.pumpAndSettle();
        expect(draft.text, down);
      });
    }

    testWidgets('a screen reader can adjust it', (t) async {
      draft.text = '12';
      await show(t, _number);
      final node = t.getSemantics(
        find.bySemanticsLabel('Number in your answer'),
      );
      node.owner!.performAction(node.id, SemanticsAction.increase);
      await t.pumpAndSettle();
      expect(value(t), '13 km');
    });
  });

  testWidgets('another question starts clean and an equal one does not', (
    t,
  ) async {
    await show(t, _order);
    await t.tap(find.byTooltip('Move Rain down'));
    draft.clear();
    await show(
      t,
      StudyQuestion(
        kind: _order.kind,
        prompt: _order.prompt,
        options: [..._order.options],
      ),
    );
    expect(top(t, 'Vapour'), lessThan(top(t, 'Rain')));
    await show(t, _choice);
    await show(t, _order);
    expect(top(t, 'Rain'), lessThan(top(t, 'Vapour')));
  });

  testWidgets('a disabled panel shows the answer and changes nothing', (
    t,
  ) async {
    draft.text = 'Water';
    await show(t, _choice, enabled: false);
    expect(chosen(t, 'Water'), isTrue);
    await t.tap(find.text('The pan'));
    expect(draft.text, 'Water');
    for (final question in [_order, _number]) {
      draft.text = '';
      await show(t, question, enabled: false);
      for (final button in t.widgetList<ButtonStyleButton>(
        find.bySubtype<ButtonStyleButton>(),
      )) {
        expect(button.enabled, isFalse);
      }
    }
  });

  testWidgets('reduced motion leaves nothing moving', (t) async {
    await show(t, _choice, still: true);
    draft.text = 'Water';
    await t.pump();
    await t.pump();
    expect(t.binding.transientCallbackCount, 0);
    draft.clear();
    await show(t, _number, still: true);
    draft.text = '40';
    await t.pump();
    await t.pump();
    expect(t.binding.transientCallbackCount, 0);
  });

  for (final width in [230.0, 366.0, 640.0]) {
    for (final text in [1.0, 2.0]) {
      testWidgets('every kind fits $width wide at text scale $text', (t) async {
        for (final dark in [false, true]) {
          for (final question in [
            _choice,
            _order,
            _number,
            _long,
            StudyQuestion(
              kind: 'choice',
              prompt: _long.prompt,
              options: _long.options,
            ),
            for (final kind in ['choice', 'order', 'number'])
              StudyQuestion.tryParse({
                'kind': kind,
                'prompt': 'Why ' * (StudyQuestion.maxPrompt ~/ 4),
                'options': [
                  for (var i = 0; i < StudyQuestion.maxOptions; i++)
                    '$i'.padRight(StudyQuestion.maxOption, 'w'),
                ],
                'unit': 'w' * StudyQuestion.maxUnit,
              })!,
          ]) {
            for (final answer in [
              '',
              question.options.firstOrNull ?? '-123456789.012345',
              question.options.join(' → '),
            ]) {
              draft.text = answer;
              await show(t, question, width: width, text: text, dark: dark);
              await t.pumpAndSettle();
              expect(t.takeException(), isNull);
              await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
              await expectLater(t, meetsGuideline(androidTapTargetGuideline));
            }
          }
        }
      });
    }
  }
}
