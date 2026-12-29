import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learner_ui/study.dart';
import 'package:learner_ui/tutor_reply.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> show(
    WidgetTester t,
    String text, {
    bool streaming = false,
    bool latest = true,
    ValueChanged<String>? send,
    bool still = true,
    bool dark = false,
    double width = 366,
    double scale = 1,
  }) {
    t.view
      ..physicalSize = Size(width, 1200)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    return t.pumpWidget(
      MaterialApp(
        theme: Study(dark).theme,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            disableAnimations: still,
            textScaler: TextScaler.linear(scale),
          ),
          child: child!,
        ),
        home: Scaffold(
          body: SingleChildScrollView(
            child: TutorReply(
              text: text,
              streaming: streaming,
              latest: latest,
              send: send,
            ),
          ),
        ),
      ),
    );
  }

  /// Every word on screen, one entry for each text widget.
  List<String> words(WidgetTester t) => [
    for (final text in t.widgetList<Text>(find.byType(Text)))
      text.data ?? text.textSpan!.toPlainText(),
  ];

  /// The effective style of the span that holds exactly [part].
  TextStyle styleOf(WidgetTester t, String part) {
    TextStyle? found;
    for (final text in t.widgetList<RichText>(find.byType(RichText))) {
      void visit(InlineSpan span, TextStyle parent) {
        final style = parent.merge(span.style);
        if (span is! TextSpan) return;
        if (span.text == part) found = style;
        for (final child in span.children ?? const <InlineSpan>[]) {
          visit(child, style);
        }
      }

      visit(text.text, const TextStyle());
    }
    return found ?? fail('No span reads "$part"');
  }

  testWidgets('plain text, prices, code and HTML stay as written', (t) async {
    for (final text in [
      'Hello there.\nWhat shall we study?',
      r'It costs $5 now and $10 later.',
      'Is a == b, or 2 ** 3 ** 2, or a==b==c?',
      '<b onclick="x()">Hi</b> <button>Go</button>',
      '#hashtag and **unclosed',
    ]) {
      await show(t, text);
      expect(find.text(text), findsOneWidget);
    }
    expect(find.bySubtype<ButtonStyleButton>(), findsNothing);
  });

  testWidgets('blank lines separate paragraphs, but not a formula', (t) async {
    await show(t, 'Hello there.\n\n\nWhat **shall** we study?');
    expect(words(t), ['Hello there.', 'What shall we study?']);
    await show(t, 'So \$\$x\n\n+ 1\$\$ holds.');
    expect(find.bySemanticsLabel('x plus 1'), findsOneWidget);
  });

  testWidgets('a key word uses the gold pen on the night sky', (t) async {
    await show(t, 'Use ==shadows== to measure a tree.', dark: true);
    expect(styleOf(t, 'shadows').color, const Color(0xffffd379));
    expect(
      find.byType(TutorReply),
      paints..path(color: const Color(0xffffd379).withValues(alpha: .86)),
    );
  });

  testWidgets('a marked term keeps its stroke across lines and themes', (
    t,
  ) async {
    for (final still in [true, false]) {
      await show(
        t,
        r'Look at ==a long term with $x^2$ that wraps over lines== here.',
        still: still,
        dark: still,
        width: 180,
      );
      await t.pumpAndSettle();
      expect(
        find.byType(TutorReply),
        paints
          ..path()
          ..path(),
      );
    }
  });

  testWidgets('details and replies work from the keyboard', (t) async {
    final sent = <String>[];
    await show(t, ':::more[Why]\nHeat\n:::\n:button[Yes]', send: sent.add);
    await t.sendKeyEvent(LogicalKeyboardKey.tab);
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pumpAndSettle();
    expect(find.text('Heat'), findsOneWidget);
    await t.sendKeyEvent(LogicalKeyboardKey.tab);
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(sent, ['Yes']);
  });

  testWidgets('markup becomes headings, emphasis and colour', (t) async {
    await show(
      t,
      '# Light **bends**\nA **strong ==core==** idea, :mint[yes], '
      ':coral[no] and :soft[an aside [1]].',
    );
    expect(words(t), [
      'Light bends',
      'A strong core idea, yes, no and an aside [1].',
    ]);
    expect(
      t.getSemantics(find.text('Light bends')).flagsCollection.isHeader,
      isTrue,
    );
    const study = Study(false);
    expect(styleOf(t, 'strong ').fontWeight, FontWeight.w700);
    expect(styleOf(t, 'core').fontWeight, FontWeight.w700);
    expect(styleOf(t, 'yes').color, study.accent);
    expect(styleOf(t, 'an aside [1]').color, study.muted);
    expect(styleOf(t, 'no').color, isNot(study.ink));
  });

  testWidgets('equations are typeset, also inside emphasis', (t) async {
    await show(t, r'So $a == b == c$ and **the area $x^2$ grows**.');
    expect(find.bySemanticsLabel('A equals b equals c'), findsOneWidget);
    expect(find.bySemanticsLabel('x squared'), findsOneWidget);
    expect(styleOf(t, 'the area ').fontWeight, FontWeight.w700);
    expect(t.takeException(), isNull);
  });

  testWidgets('a button on any line sends only what it shows', (t) async {
    final sent = <String>[];
    await show(
      t,
      'Ready? :button[Yes, go]\n- :button[Not yet]\nTake your time.',
      send: sent.add,
    );
    expect(words(t), ['Ready?', 'Yes, go', 'Not yet', 'Take your time.']);
    await t.tap(find.text('Yes, go'));
    await t.tap(find.text('Not yet'));
    expect(sent, ['Yes, go', 'Not yet']);
  });

  testWidgets('buttons wait for the end, for send, and leave when old', (
    t,
  ) async {
    const text = 'Ready?\n:button[Yes]';
    await show(t, text, streaming: true, send: (_) {});
    expect(words(t), ['Ready?']);
    await show(t, text, latest: false, send: (_) {});
    expect(words(t), ['Ready?']);
    await show(t, text);
    expect(
      t.widget<OutlinedButton>(find.byType(OutlinedButton)).enabled,
      isFalse,
    );
  });

  testWidgets('details open, hold their own markup and close', (t) async {
    final sent = <String>[];
    await show(
      t,
      'Before\n:::more[Why **so**]\nBecause ==heat== rises.\n'
      ':button[Tell me more]\n:::\nAfter',
      send: sent.add,
      still: false,
    );
    await t.pumpAndSettle();
    expect(words(t), ['Before', 'Why so', 'After']);
    await t.tap(find.text('Why so'));
    await t.pumpAndSettle();
    expect(find.text('Because heat rises.'), findsOneWidget);
    await t.tap(find.text('Tell me more'));
    expect(sent, ['Tell me more']);
    await t.tap(find.text('Why so'));
    await t.pumpAndSettle();
    expect(words(t), ['Before', 'Why so', 'After']);
  });

  testWidgets('details stay open while the message keeps arriving', (t) async {
    await show(t, 'Hi\n:::more[Why]\nHeat', streaming: true);
    await t.tap(find.text('Why'));
    await t.pump();
    expect(find.text('Heat'), findsOneWidget);
    await show(t, 'Hi\n:::more[Why]\nHeat rises.\n:::\nNext', streaming: true);
    expect(words(t), ['Hi', 'Why', 'Heat rises.', 'Next']);
  });

  testWidgets('no marker shows at any point of the stream', (t) async {
    const text =
        '# A **big** idea\nThe ==key term== is :mint[calm], :coral[warm] and '
        ':soft[quiet].\n:::more[Look closer]\nInside **here**.\n:::\n'
        r'Then $x^2$ ends.'
        '\n:button[Go on]';
    final marker = RegExp(r'[*=#\[\]$^]|:(?!$)|::');
    for (var end = 0; end <= text.length; end++) {
      await show(t, text.substring(0, end), streaming: true);
      if (find.text('Look closer').evaluate().isNotEmpty &&
          find.textContaining('Inside').evaluate().isEmpty &&
          text.substring(0, end).endsWith('Inside')) {
        await t.tap(find.text('Look closer'));
        await t.pump();
      }
      for (final shown in words(t)) {
        expect(shown, isNot(contains(marker)), reason: text.substring(0, end));
      }
    }
    expect(find.text('Inside here.'), findsOneWidget);
  });

  testWidgets('a card, its reply, and a quiet aside share the conversation', (
    t,
  ) async {
    const message =
        'Remember :hand[noon]?\n'
        ':::card[Your prediction]\n'
        '> :sky[The tree] at noon\n'
        '1. Read the :pill[5 min] plan.\n'
        '2. **Choose** a starting point.\n'
        ':button[Try a sketch] :button[I’m not sure]\n'
        ':::\n:::aside\nYou can change your mind.\n:::';
    final sent = <String>[];
    await show(t, message, send: sent.add, still: false);
    await t.pumpAndSettle();
    expect(styleOf(t, 'noon').fontFamily, Study.hand);
    expect(styleOf(t, 'The tree').color, const Color(0xff245d89));
    expect(find.text('5 min'), findsOneWidget);
    expect(find.text('1.'), findsOneWidget);
    expect(find.text('Your prediction'), findsOneWidget);
    expect(find.text('You can change your mind.'), findsOneWidget);
    await t.tap(find.text('Try a sketch'));
    expect(sent, ['Try a sketch']);
    await show(t, message, latest: false, send: sent.add);
    expect(find.text('Try a sketch'), findsNothing);
    expect(find.text('Your prediction'), findsOneWidget);
  });

  testWidgets('panel markers stay hidden at every streaming boundary', (
    t,
  ) async {
    const message =
        ':kick[Today]\n:::card[Our plan]\n'
        '- :hand[Sketch] :pill[5 min]\n- :sky[Compare] shadows\n'
        ':button[Go on]\n:::\n:::aside\nTime is flexible.\n:::';
    for (var i = 1; i <= message.length; i++) {
      await show(t, message.substring(0, i), streaming: true);
      expect(
        words(t).join(),
        isNot(matches(RegExp(r'[:\[\]#]'))),
        reason: 'cut at $i',
      );
      expect(find.text('Go on'), findsNothing);
    }
    await show(t, message, width: 320, scale: 2, dark: true);
    expect(find.text('Go on'), findsOneWidget);
    expect(find.text('5 min'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('a fact tag and an equation can arrive on the same line', (
    t,
  ) async {
    await show(
      t,
      r':::card[Plan]'
      '\n'
      r':pill[5 min] with $x^2$.'
      '\n:::',
      still: false,
    );
    await t.pump();
    await t.pump(const Duration(milliseconds: 220));
    await t.pumpAndSettle();
    expect(find.text('5 min'), findsOneWidget);
    expect(find.bySemanticsLabel('x squared'), findsOneWidget);
  });

  testWidgets('a price shows while it streams', (t) async {
    await show(t, r'It costs $5 no', streaming: true);
    expect(find.text(r'It costs $5 no'), findsOneWidget);
  });

  testWidgets('without animations everything is in place at once', (t) async {
    await show(
      t,
      'A ==term==\n:::more[Why]\nHeat\n:::\n:button[Yes]',
      send: (_) {},
    );
    expect(t.hasRunningAnimations, isFalse);
    await t.tap(find.text('Why'));
    await t.pump();
    final height = t.getSize(find.byType(TutorReply)).height;
    // Only the ripple of the tap may still run.
    await t.pumpAndSettle();
    expect(t.getSize(find.byType(TutorReply)).height, height);
    expect(find.text('Heat'), findsOneWidget);
  });

  /// How much ink the pixels inside [area] hold.
  Future<int> ink(WidgetTester t, Rect area) async {
    final boundary = t.renderObject<RenderRepaintBoundary>(
      find
          .descendant(
            of: find.byType(TutorReply),
            matching: find.byType(RepaintBoundary),
          )
          .first,
    );
    final local = area.shift(-boundary.localToGlobal(Offset.zero));
    return (await t.runAsync(() async {
      final image = await boundary.toImage();
      final data = (await image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      ))!;
      var sum = 0;
      for (
        var y = local.top.ceil();
        y < local.bottom.floor() && y < image.height;
        y++
      ) {
        for (var x = local.left.ceil(); x < local.right.floor(); x++) {
          sum += data.getUint8((y * image.width + x) * 4 + 3);
        }
      }
      image.dispose();
      return sum;
    }))!;
  }

  Rect wordsAt(WidgetTester t, String text, String part) {
    final paragraph = t.renderObject<RenderParagraph>(
      find.descendant(of: find.text(text), matching: find.byType(RichText)),
    );
    final start = text.indexOf(part);
    return paragraph
        .getBoxesForSelection(
          TextSelection(baseOffset: start, extentOffset: start + part.length),
        )
        .first
        .toRect()
        .shift(paragraph.localToGlobal(Offset.zero));
  }

  testWidgets('a new message arrives in reading order, replies last', (
    t,
  ) async {
    final sent = <String>[];
    await show(
      t,
      '# Welcome\nLast time you used shadows.\n:button[Yes]',
      send: sent.add,
      still: false,
    );
    final size = t.getSize(find.byType(TutorReply));
    final title = t.getRect(find.text('Welcome'));
    final prose = t.getRect(find.text('Last time you used shadows.'));
    expect(await ink(t, title), 0);
    expect(
      find.bySemanticsLabel('Last time you used shadows.'),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('Yes'), findsOneWidget);
    await t.tap(find.text('Yes'), warnIfMissed: false);
    expect(sent, isEmpty);

    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    expect(await ink(t, title), greaterThan(0));
    expect(await ink(t, prose), 0);
    await t.pump(const Duration(milliseconds: 200));
    expect(await ink(t, prose), greaterThan(0));
    expect(await ink(t, t.getRect(find.byType(OutlinedButton))), 0);

    await t.pumpAndSettle();
    expect(t.getSize(find.byType(TutorReply)), size);
    await t.tap(find.text('Yes'));
    expect(sent, ['Yes']);
  });

  testWidgets('streamed text eases in beside words that stay put', (t) async {
    await show(t, 'The sun is low. ', streaming: true, still: false);
    await t.pumpAndSettle();
    const text = 'The sun is low. Shadows grow.';
    final before = await ink(t, wordsAt(t, 'The sun is low. ', 'The sun'));
    await show(t, text, streaming: true, still: false);
    expect(await ink(t, wordsAt(t, text, 'The sun')), before);
    expect(await ink(t, wordsAt(t, text, 'grow')), 0);
    await t.pump();
    await t.pump(const Duration(milliseconds: 120));
    expect(await ink(t, wordsAt(t, text, 'The sun')), before);
    final partly = await ink(t, wordsAt(t, text, 'Shadows'));
    expect(partly, greaterThan(0));
    // The end of the stream does not start the words over.
    await show(t, text, still: false);
    expect(await ink(t, wordsAt(t, text, 'Shadows')), partly);
    await t.pumpAndSettle();
    expect(await ink(t, wordsAt(t, text, 'grow')), greaterThan(partly ~/ 4));
  });

  testWidgets('a word cut off by a pause in the stream still shows', (t) async {
    await show(t, 'Shad', streaming: true, still: false);
    await t.pumpAndSettle();
    expect(await ink(t, t.getRect(find.text('Shad'))), greaterThan(0));
  });

  testWidgets('older messages do not arrive again', (t) async {
    await show(t, 'An ==old== reply', latest: false, still: false);
    expect(t.hasRunningAnimations, isFalse);
    expect(await ink(t, t.getRect(find.text('An old reply'))), greaterThan(0));
  });

  testWidgets('an equation arrives with its sentence', (t) async {
    await show(t, r'So $x^2$ grows.', still: false);
    final area = t.getRect(find.bySemanticsLabel('x squared'));
    expect(await ink(t, area), 0);
    await t.pumpAndSettle();
    expect(await ink(t, area), greaterThan(0));
    expect(t.takeException(), isNull);
  });

  testWidgets('turning animations off midway puts everything in place', (
    t,
  ) async {
    await show(t, 'One two three.\n:button[Yes]', still: false);
    await t.pump(const Duration(milliseconds: 50));
    await show(t, 'One two three.\n:button[Yes]');
    expect(t.hasRunningAnimations, isFalse);
    expect(
      await ink(t, t.getRect(find.byType(OutlinedButton))),
      greaterThan(0),
    );
  });

  testWidgets('fits a narrow screen with large text, light and dark', (
    t,
  ) async {
    for (final dark in [false, true]) {
      await show(
        t,
        '# Evaporation and condensation\n'
        ':::more[What happens above a very hot stove]\nIt rises.\n:::\n'
        ':button[Can you explain that again with a picture of a pan?]\n'
        ':button[Yes]',
        send: (_) {},
        width: 320,
        scale: 2,
        dark: dark,
      );
      expect(t.takeException(), isNull);
    }
  });
}
