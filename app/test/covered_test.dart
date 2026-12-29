import 'package:flutter_test/flutter_test.dart';
import 'package:learner_ui/covered.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  var under = 0, over = 0;

  Future<void> show(WidgetTester t, {required bool open, bool still = false}) =>
      t.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: still),
            child: Covered(
              under: TextButton(
                onPressed: () => under++,
                child: const Text('Home'),
              ),
              over: open ? _Page(() => over++) : null,
            ),
          ),
        ),
      );

  setUp(() => under = over = 0);

  testWidgets('a page that closes fades, and leaves taps to the one below', (
    t,
  ) async {
    await show(t, open: true);
    expect(find.text('Library 0'), findsOneWidget);
    await t.tap(find.text('Library 0'));
    await t.pump();
    expect((under, over), (0, 1));

    await show(t, open: false);
    await t.pump(const Duration(milliseconds: 120));
    expect(find.text('Library 1'), findsOneWidget);
    await t.tapAt(const Offset(400, 300));
    expect((under, over), (1, 1));
    await t.pumpAndSettle();
    expect(find.text('Library 1'), findsNothing);
  });

  testWidgets('a page that opens again on its way out starts afresh', (
    t,
  ) async {
    await show(t, open: true);
    await t.tap(find.text('Library 0'));
    await show(t, open: false);
    await t.pump(const Duration(milliseconds: 120));
    await show(t, open: true);
    await t.pumpAndSettle();
    expect(find.text('Library 0'), findsOneWidget);
    expect(find.text('Library 1'), findsNothing);
  });

  testWidgets('with reduced motion a page is gone at once', (t) async {
    await show(t, open: true, still: true);
    await show(t, open: false, still: true);
    expect(find.text('Library 0'), findsNothing);
    expect(t.hasRunningAnimations, isFalse);
  });
}

class _Page extends StatefulWidget {
  const _Page(this.tapped);
  final VoidCallback tapped;

  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> {
  int count = 0;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: () {
      widget.tapped();
      setState(() => count++);
    },
    child: Text('Library $count'),
  );
}
