import 'dart:io';

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learner_ui/question.dart';
import 'package:learner_ui/study.dart';
import 'package:material_ui/material_ui.dart';
import 'package:visual_kit/test_fonts.dart';

const _number = StudyQuestion(
  kind: 'number',
  prompt: 'How far is it?',
  unit: 'km',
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

  group('tryParse', () {
    test('reads a number, tidies it and drops what it cannot use', () {
      final read = StudyQuestion.tryParse({
        'kind': 'number',
        'prompt': ' How far is it? ',
        'options': ['a'],
        'unit': 'km',
      });
      expect(read, _number);
      expect(read.hashCode, _number.hashCode);
    });

    test('never takes answers to pick from or to put in order', () {
      for (final kind in ['choice', 'order']) {
        expect(
          StudyQuestion.tryParse({
            'kind': kind,
            'prompt': 'Which?',
            'options': ['a', 'b'],
          }),
          isNull,
        );
      }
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
      ]) {
        expect(StudyQuestion.tryParse(bad), isNull, reason: '$bad');
      }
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

  testWidgets('a disabled panel changes nothing', (t) async {
    await show(t, _number, enabled: false);
    for (final button in t.widgetList<ButtonStyleButton>(
      find.bySubtype<ButtonStyleButton>(),
    )) {
      expect(button.enabled, isFalse);
    }
  });

  testWidgets('reduced motion leaves nothing moving', (t) async {
    await show(t, _number, still: true);
    draft.text = '40';
    await t.pump();
    await t.pump();
    expect(t.binding.transientCallbackCount, 0);
  });

  for (final width in [230.0, 366.0, 640.0]) {
    for (final text in [1.0, 2.0]) {
      testWidgets('a number fits $width wide at text scale $text', (t) async {
        for (final dark in [false, true]) {
          for (final question in [
            _number,
            StudyQuestion.tryParse({
              'kind': 'number',
              'prompt': 'Why ' * (StudyQuestion.maxPrompt ~/ 4),
              'unit': 'w' * StudyQuestion.maxUnit,
            })!,
          ]) {
            for (final answer in ['', '-123456789.012345']) {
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
