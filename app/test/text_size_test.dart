import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learner/network_lesson.dart';
import 'package:learner/text_size.dart';
import 'package:learner_ui/composition/network/surface.dart';
import 'package:learner_ui/home_navigation.dart';
import 'package:learner_ui/study.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const storage = FlutterSecureStorage();
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  Future<void> show(
    WidgetTester t,
    Widget page, {
    double system = 1,
    Key? key,
  }) async {
    t.platformDispatcher.textScaleFactorTestValue = system;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await t.pumpWidget(
      MaterialApp(
        key: key,
        theme: const Study(true).theme,
        builder: (_, child) => KeptTextSize(storage: storage, child: child!),
        home: page,
      ),
    );
    // The canvas keeps moving, so it never settles.
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  double scale(WidgetTester t, Finder of) =>
      MediaQuery.textScalerOf(t.element(of)).scale(100).roundToDouble();

  Future<void> press(
    WidgetTester t,
    LogicalKeyboardKey key, {
    LogicalKeyboardKey held = LogicalKeyboardKey.controlLeft,
  }) async {
    await t.sendKeyDownEvent(held);
    await t.sendKeyEvent(key);
    await t.sendKeyUpEvent(held);
    await t.pump();
  }

  testWidgets('keys change it, also while typing, and it is there next time', (
    t,
  ) async {
    const page = Scaffold(body: TextField());
    await show(t, page, key: const ValueKey(1));
    final field = find.byType(TextField);
    await press(t, LogicalKeyboardKey.equal);
    expect(scale(t, field), 115);
    await t.tap(field);
    await t.enterText(field, 'Clay');
    await press(t, LogicalKeyboardKey.equal);
    expect(scale(t, field), 130);
    expect(find.text('Clay'), findsOneWidget);
    await press(t, LogicalKeyboardKey.minus);
    expect(scale(t, field), 115);

    await show(t, page, key: const ValueKey(2));
    expect(scale(t, field), 115);
    await press(t, LogicalKeyboardKey.digit0);
    expect(scale(t, field), 100);
    // Without Ctrl they are ordinary characters.
    await t.sendKeyEvent(LogicalKeyboardKey.equal);
    await t.pump();
    expect(scale(t, field), 100);
  });

  testWidgets('a Mac uses Cmd', (t) async {
    await show(t, const Scaffold(body: TextField()));
    final field = find.byType(TextField);
    await press(t, LogicalKeyboardKey.equal);
    expect(scale(t, field), 100);
    await press(t, LogicalKeyboardKey.equal, held: LogicalKeyboardKey.metaLeft);
    expect(scale(t, field), 115);
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets(
    'it adds to what the system asks, up to what pages are made for',
    (t) async {
      await show(t, const Scaffold(body: Text('Clay')), system: 1.5);
      expect(scale(t, find.text('Clay')), 150);
      for (final expected in [173.0, 195.0, 200.0, 200.0]) {
        await press(t, LogicalKeyboardKey.equal);
        expect(scale(t, find.text('Clay')), closeTo(expected, 1));
      }
      t.platformDispatcher.textScaleFactorTestValue = 2.6;
      await t.pump();
      expect(scale(t, find.text('Clay')), 260);
    },
  );

  testWidgets('on the canvas the same keys zoom and leave the text', (t) async {
    await show(
      t,
      NetworkLesson(
        inLesson: true,
        leave: () {},
        store: const NetworkDraft(storage, 'canvas'),
      ),
    );
    final canvas = find.byType(NetworkLesson);
    double zoom() {
      final desk = t.widget<DeskSurface>(find.byType(DeskSurface));
      return desk.camera.scaleIn(desk.area);
    }

    final before = zoom();
    await press(t, LogicalKeyboardKey.equal);
    await t.pump(const Duration(seconds: 1));
    expect(zoom(), greaterThan(before));
    expect(scale(t, canvas), 100);
  });

  testWidgets('the menu stays open while sizes are tried', (t) async {
    for (final size in const [Size(390, 844), Size(1280, 800)]) {
      t.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await show(
        t,
        key: ValueKey(size),
        Scaffold(
          body: LayoutBuilder(
            builder: (_, box) => HomeNavigation(
              width: box.maxWidth,
              payment: 'Free trial',
              balance: null,
              history: () {},
              library: () {},
              memory: () {},
              manage: () {},
              options: const {},
              switchTo: null,
            ),
          ),
        ),
      );
      final menu = find.byKey(const ValueKey('Notebook'));
      await t.tap(menu);
      await t.pumpAndSettle();
      final larger = find.byTooltip('Make text larger');
      for (var i = 0; i < 5; i++) {
        await t.tap(larger);
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
      }
      expect(find.text('200%'), findsOneWidget);
      expect(find.text('Library'), findsOneWidget);
      expect(
        t
            .widget<IconButton>(
              find.descendant(of: larger, matching: find.byType(IconButton)),
            )
            .onPressed,
        isNull,
      );
      await t.tap(find.byTooltip('Reset text size to 100%'));
      await t.pumpAndSettle();
      expect(scale(t, menu), 100);
    }
  });
}
