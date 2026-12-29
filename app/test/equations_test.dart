import 'package:flutter_test/flutter_test.dart';
import 'package:learner_ui/lesson_page.dart';
import 'package:learner_ui/study.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    'typeset finished equations, leave prices and partial input alone',
    (t) async {
      t.view
        ..physicalSize = const Size(320, 600)
        ..devicePixelRatio = 1;
      addTearDown(t.view.reset);
      Future<void> read(String text, {bool complete = true}) async {
        await t.pumpWidget(
          MaterialApp(
            theme: const Study(false).theme,
            home: Scaffold(
              body: TutorText(text, complete: complete, size: 18, question: 26),
            ),
          ),
        );
        // Unfinished, the pencil goes on writing.
        complete
            ? await t.pumpAndSettle()
            : await t.pump(const Duration(milliseconds: 100));
      }

      const expression = r'Compare $x^2$ and $y^2$.';
      const partial = r'Compare $x^2$ and $y^';
      await read(partial, complete: false);
      expect(find.textContaining(r'$'), findsNothing);
      await read(expression);
      expect(find.bySemanticsLabel('x squared'), findsOneWidget);
      expect(find.bySemanticsLabel('y squared'), findsOneWidget);
      const price = r'It costs $5 now and $10 later.';
      await read(price);
      expect(find.text(price), findsOneWidget);
      await read(
        r'$$\frac{a}{b} + \frac{c}{d} + \frac{e}{f} + \frac{g}{h} + \frac{i}{j} + \frac{k}{l} + \frac{m}{n}$$',
      );
      expect(find.byType(SingleChildScrollView), findsOneWidget);
      await read(r'Try $\invalidCommand$');
      expect(find.text(r'\invalidCommand'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
}
