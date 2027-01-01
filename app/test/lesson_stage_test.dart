import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learner_ui/conversation.dart';
import 'package:learner_ui/lesson.dart';
import 'package:learner_ui/lesson_notebook.dart';
import 'package:learner_ui/lesson_page.dart';
import 'package:learner_ui/question.dart';
import 'package:learner_ui/study.dart';
import 'package:material_ui/material_ui.dart';
import 'package:visual_kit/test_fonts.dart';

const _phone = Size(390, 844), _desktop = Size(1280, 800);
const _question = 'Which one changes first?';
final _long = List.generate(
  24,
  (i) => 'Paragraph $i says one more thing about how this works.',
).join('\n\n');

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
  late int sent;

  Future<void> show(
    WidgetTester t, {
    List<Exchange> exchanges = const [],
    LessonPhase phase = LessonPhase.ready,
    Size size = _phone,
    bool dark = false,
    bool still = false,
    double text = 1,
    String? notice,
  }) {
    t.view
      ..physicalSize = size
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
        home: LessonStage(
          payment: 'Trial',
          exchanges: exchanges,
          phase: phase,
          draft: draft,
          notice: notice,
          send: () => sent++,
          reconnect: () {},
          leave: () {},
        ),
      ),
    );
  }

  setUp(() {
    sent = 0;
    draft = TextEditingController();
    addTearDown(draft.dispose);
  });

  Exchange turn(int order, String reply, {String request = 'Why?'}) => (
    order: order,
    added: const Added(),
    request: request,
    question: null,
    reply: reply,
  );

  ScrollPosition page(WidgetTester t, String text) =>
      Scrollable.of(t.element(find.text(text))).position;

  double sizeOf(WidgetTester t, String text, String part) {
    double? size;
    t.widget<Text>(find.text(text)).textSpan!.visitChildren((span) {
      if (span is TextSpan && (span.text?.contains(part) ?? false)) {
        size = span.style!.fontSize;
      }
      return true;
    });
    return size!;
  }

  testWidgets('tapping the number lets me type and adjust one answer', (
    t,
  ) async {
    await show(
      t,
      exchanges: const [
        (
          order: 0,
          added: Added(),
          request: '',
          reply: '',
          question: StudyQuestion(kind: 'number', prompt: 'When?', unit: 's'),
        ),
      ],
    );
    await t.pumpAndSettle();
    FocusManager.instance.primaryFocus?.unfocus();
    await t.pumpAndSettle();
    await t.tap(find.bySemanticsLabel('Number in your answer'));
    await t.pumpAndSettle();
    expect(t.testTextInput.isVisible, isTrue);
    t.testTextInput.enterText('41');
    await t.pump();
    await t.tap(find.byTooltip('Raise the number'));
    await t.pumpAndSettle();
    expect(draft.text, '42 s');
    expect(sent, 0);
  });

  testWidgets('a closing question stands out from its first word', (t) async {
    const reply = 'Both move.\n\n$_question';
    await show(t, exchanges: [turn(0, 'Both')], phase: LessonPhase.writing);
    await show(t, exchanges: [turn(0, reply)], phase: LessonPhase.writing);
    await t.pump(const Duration(milliseconds: 16));
    expect(find.textContaining('Which'), findsNothing);
    expect(find.textContaining('Both move.'), findsOneWidget);

    await show(t, exchanges: [turn(0, reply)]);
    await t.pump(const Duration(milliseconds: 16));
    expect(sizeOf(t, reply, 'Which'), greaterThan(sizeOf(t, reply, 'Both')));
    await t.pumpAndSettle();
    expect(sizeOf(t, reply, 'Which'), greaterThan(sizeOf(t, reply, 'Both')));

    // The question stays while the answer to it is on its way.
    await show(t, exchanges: [turn(0, reply)], phase: LessonPhase.sending);
    await show(t, exchanges: [turn(0, reply)], phase: LessonPhase.writing);
    await t.pumpAndSettle();
    expect(sizeOf(t, reply, 'Which'), greaterThan(sizeOf(t, reply, 'Both')));
  });

  test('an unfinished reply shows whole sentences', () {
    expect(settled('It moves'), '');
    expect(settled('It moves. And th'), 'It moves.');
    expect(settled('Why? Because it'), 'Why?');
    expect(settled('It moves. Why?'), 'It moves.');
    expect(settled('It is 3.5 m'), '');
    expect(settled('So:\n\n\$\$\na = b.\nc'), 'So:\n\n');
  });

  testWidgets('a tutor that pauses leaves nothing unsaid', (t) async {
    await show(t, exchanges: [turn(0, 'Let me')], phase: LessonPhase.writing);
    expect(find.text('Let me'), findsNothing);
    await t.pump(const Duration(milliseconds: 500));
    expect(find.text('Let me'), findsOneWidget);
  });

  testWidgets('the next answer can be written while the tutor writes', (
    t,
  ) async {
    await show(t, exchanges: [turn(0, 'Ok')], phase: LessonPhase.sending);
    expect(t.widget<TextField>(find.byType(TextField)).readOnly, isTrue);
    await show(t, exchanges: [turn(0, 'Ok')], phase: LessonPhase.writing);
    await t.enterText(find.byType(TextField), 'Ahead');
    await t.testTextInput.receiveAction(TextInputAction.send);
    expect(sent, 0);
    expect(find.byTooltip('Send answer'), findsNothing);
    await show(t, exchanges: [turn(0, 'Ok.')]);
    expect(draft.text, 'Ahead');
    await t.tap(find.byTooltip('Send answer'));
    expect(sent, 1);
  });

  testWidgets('streamed text may stop anywhere inside a character', (t) async {
    const reply = 'A family 👨‍👩‍👧 and a flag 🇳🇱 and é, all in one line.';
    for (var end = 1; end <= reply.length; end++) {
      final part = reply.substring(0, end);
      // Half a surrogate pair cannot be drawn by any text widget.
      if (part.codeUnits.last & 0xFC00 == 0xD800) continue;
      await show(t, exchanges: [turn(0, part)], phase: LessonPhase.writing);
      await t.pump(const Duration(milliseconds: 16));
      expect(t.takeException(), isNull);
    }
    await t.pumpAndSettle();
    expect(find.text(reply), findsOneWidget);
  });

  testWidgets('a growing reply leaves the reader in place until they go to '
      'the end', (t) async {
    await show(t, exchanges: [turn(0, 'Start')], phase: LessonPhase.writing);
    await show(t, exchanges: [turn(0, _long)], phase: LessonPhase.writing);
    await t.pumpAndSettle();
    expect(page(t, _long).pixels, 0);

    await t.tap(find.byTooltip('Go to the end'));
    await t.pumpAndSettle();
    expect(page(t, _long).extentAfter, 0);
    expect(find.byTooltip('Go to the end'), findsNothing);

    final longer = '$_long\n\n$_long';
    await show(t, exchanges: [turn(0, longer)], phase: LessonPhase.writing);
    await t.pumpAndSettle();
    expect(page(t, longer).extentAfter, 0);

    await t.dragFrom(const Offset(190, 300), const Offset(0, 400));
    await t.pumpAndSettle();
    final held = page(t, longer).pixels;
    final longest = '$longer\n\n$_long';
    await show(t, exchanges: [turn(0, longest)], phase: LessonPhase.writing);
    await t.pumpAndSettle();
    expect(page(t, longest).pixels, held);
  });

  testWidgets('opening the keyboard keeps the question in view', (t) async {
    final reply = '$_long\n\n$_question';
    await show(t, exchanges: [turn(0, reply)]);
    await t.pumpAndSettle();
    await t.tap(find.byType(TextField));
    await t.pump();
    for (final inset in [120.0, 240.0, 336.0]) {
      t.view.viewInsets = FakeViewPadding(bottom: inset);
      await t.pump();
    }
    await t.pumpAndSettle();
    expect(page(t, reply).extentAfter, 0);
    expect(find.byTooltip('Send answer').hitTestable(), findsOneWidget);
  });

  testWidgets('Send submits and Shift Enter starts a line', (t) async {
    await show(t, exchanges: [turn(0, _question)]);
    await t.enterText(find.byType(TextField), 'One');
    await t.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    expect(draft.text, 'One\n');
    expect(sent, 0);
    await t.testTextInput.receiveAction(TextInputAction.send);
    expect(sent, 1);
  });

  testWidgets('Shift Enter leaves an answer on its way alone', (t) async {
    draft.text = 'One';
    await show(t, exchanges: [turn(0, _question)], phase: LessonPhase.sending);
    await t.showKeyboard(find.byType(TextField));
    draft.selection = const TextSelection.collapsed(offset: 1);
    await t.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    expect(draft.text, 'One');
  });

  for (final (platform, focused) in [
    (TargetPlatform.linux, true),
    (TargetPlatform.iOS, false),
  ]) {
    testWidgets('after a reply the answer line takes focus only where a '
        'keyboard covers nothing (${platform.name})', (t) async {
      await show(t, exchanges: [turn(0, 'Ok')], phase: LessonPhase.writing);
      await show(t, exchanges: [turn(0, _question)]);
      await t.pumpAndSettle();
      final field = t.widget<TextField>(find.byType(TextField));
      expect(field.focusNode!.hasFocus, focused);
    }, variant: TargetPlatformVariant.only(platform));
  }

  testWidgets('earlier turns can be stepped through and left with Escape', (
    t,
  ) async {
    draft.text = 'Unsent';
    await show(
      t,
      size: _desktop,
      exchanges: [
        for (final (i, reply) in ['First', 'Second', 'Third'].indexed)
          turn(i, reply),
      ],
    );
    await t.tap(find.text('Notebook'));
    await t.pumpAndSettle();
    await t.tap(find.text('First'));
    await t.pumpAndSettle();
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await t.pumpAndSettle();
    expect(find.text('Notebook'), findsOneWidget);
    expect(find.text('First'), findsOneWidget);

    await t.tap(find.byTooltip('Previous page'), warnIfMissed: false);
    await t.pumpAndSettle();
    expect(find.text('First'), findsOneWidget);
    await t.tap(find.byTooltip('Next page'));
    await t.pumpAndSettle();
    expect(find.text('Second'), findsOneWidget);
    expect(find.text('First'), findsNothing);

    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await t.pumpAndSettle();
    expect(find.text('Third'), findsOneWidget);
    expect(find.text('Unsent'), findsOneWidget);
  });

  for (final size in [_phone, _desktop]) {
    testWidgets(
      'the notebook slides at a fixed width and preserves the draft at $size',
      (t) async {
        draft.text = 'My prediction';
        await show(t, size: size, exchanges: [turn(0, _question)]);
        await t.tap(find.text('Notebook'));
        await t.pump();
        await t.pump(const Duration(milliseconds: 210));
        final row = find.descendant(
          of: find.byType(LessonNotebook),
          matching: find.text(_question),
        );
        final halfway = t.getRect(row);
        await t.pumpAndSettle();
        expect(t.getRect(row).left, lessThan(halfway.left));
        expect(t.getRect(row).width, halfway.width);
        expect(
          find.byType(TextField),
          size == _phone ? findsNothing : findsOneWidget,
        );
        await t.tap(find.text('Close'));
        await t.pumpAndSettle();
        expect(find.text('My prediction'), findsOneWidget);
        expect(row, findsNothing);
      },
    );
  }

  testWidgets('a long notebook opens at the turn on stage', (t) async {
    await show(
      t,
      exchanges: [for (var i = 0; i < 40; i++) turn(i, 'Reply $i')],
    );
    await t.tap(find.text('Notebook'));
    await t.pumpAndSettle();
    expect(
      find
          .descendant(
            of: find.byType(LessonNotebook),
            matching: find.text('Reply 39'),
          )
          .hitTestable(),
      findsOneWidget,
    );
  });

  testWidgets('a long notice leaves the answer line within reach', (t) async {
    draft.text = 'Mine';
    await show(
      t,
      size: const Size(320, 480),
      exchanges: [turn(0, _question)],
      notice: 'Your message hasn’t appeared. Check the lesson again. ' * 6,
    );
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Send answer'));
    expect(sent, 1);
  });

  testWidgets('a stopped lesson mentions a draft only when there is one', (
    t,
  ) async {
    await show(t, exchanges: [turn(0, 'Ok')], phase: LessonPhase.blocked);
    expect(find.text('Choose a connection'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    expect(find.textContaining('draft'), findsNothing);
    draft.text = 'Mine';
    await show(t, exchanges: [turn(0, 'Ok')], phase: LessonPhase.blocked);
    expect(find.text('Mine'), findsOneWidget);
    expect(find.text('Not sent'), findsOneWidget);
    expect(find.textContaining('draft'), findsOneWidget);
  });

  testWidgets('reduced motion leaves nothing moving', (t) async {
    await show(t, still: true);
    expect(t.binding.transientCallbackCount, 0);
    await show(
      t,
      still: true,
      exchanges: [turn(0, '')],
      phase: LessonPhase.writing,
    );
    await show(
      t,
      still: true,
      exchanges: [turn(0, _question)],
      phase: LessonPhase.ready,
    );
    await t.pump(const Duration(seconds: 3));
    expect(t.binding.transientCallbackCount, 0);
  });

  for (final dark in [false, true]) {
    for (final size in [
      const Size(320, 568),
      const Size(320, 230),
      const Size(844, 390),
      _phone,
      _desktop,
    ]) {
      for (final text in [1.0, 2.0]) {
        testWidgets('every phase fits ${size.width}x${size.height} at text '
            'scale $text (dark=$dark)', (t) async {
          for (final phase in LessonPhase.values) {
            for (final exchanges in [
              <Exchange>[],
              [turn(0, ''), turn(1, '$_long\n\n$_question')],
            ]) {
              await show(
                t,
                exchanges: exchanges,
                phase: phase,
                size: size,
                dark: dark,
                text: text,
                notice: 'Reconnecting… You can keep writing.',
              );
              await t.pumpAndSettle();
              expect(t.takeException(), isNull);
            }
          }
          if (text == 1 && size.height > 500) {
            await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
          }
          if (find.text('Notebook').evaluate().isEmpty) return;
          await t.tap(find.text('Notebook'));
          await t.pumpAndSettle();
          await t.ensureVisible(
            find
                .descendant(
                  of: find.byType(LessonNotebook),
                  matching: find.byType(TextButton),
                )
                .first,
          );
          await t.pumpAndSettle();
          await t.tap(
            find
                .descendant(
                  of: find.byType(LessonNotebook),
                  matching: find.byType(TextButton),
                )
                .first,
          );
          await t.pumpAndSettle();
          expect(find.text('Back to current page'), findsOneWidget);
          expect(t.takeException(), isNull);
        });
      }
    }
  }
}
