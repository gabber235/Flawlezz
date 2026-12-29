import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learner_ui/connection.dart';
import 'package:learner_ui/home_navigation.dart';
import 'package:learner_ui/notebook_chrome.dart';
import 'package:learner_ui/study.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final allowance = find.byKey(const ValueKey('Connections'));
  final notebook = find.byKey(const ValueKey('Notebook'));
  final weekly = Trial(
    active: true,
    budget: 5,
    spent: .8,
    weekly: true,
    endsAt: DateTime(2026, 12, 27),
  );

  Future<void> mount(
    WidgetTester t,
    Future<Trial?> Function() load, {
    double scale = 1,
    bool still = false,
    VoidCallback? library,
  }) async {
    await t.pumpWidget(
      MaterialApp(
        theme: const Study(true).theme,
        home: Scaffold(
          body: MediaQuery(
            data: MediaQueryData(
              size: t.view.physicalSize / t.view.devicePixelRatio,
              disableAnimations: still,
              textScaler: TextScaler.linear(scale),
            ),
            child: LayoutBuilder(
              builder: (_, box) => Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Column(
                  children: [
                    HomeNavigation(
                      width: box.maxWidth,
                      payment: 'Weekly allowance',
                      balance: load,
                      history: () {},
                      library: library ?? () {},
                      memory: () {},
                      manage: () {},
                      options: const {},
                      switchTo: null,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  testWidgets(
    'a slow balance stays put while the conversation updates and refreshes on reopen',
    (t) async {
      final delayed = Completer<Trial?>();
      var calls = 0;
      Future<Trial?> load() {
        calls++;
        return delayed.future;
      }

      await mount(t, load);
      expect(find.byTooltip('Connections'), findsNothing);
      expect(find.text('Notebook'), findsNothing);
      expect(
        find.byWidgetPredicate((w) => w is Tooltip && w.message == 'Notebook'),
        findsOneWidget,
      );
      await t.tap(allowance);
      await t.pumpAndSettle();
      expect(find.text('Checking balance…'), findsOneWidget);
      await mount(t, load);
      expect(calls, 1);
      delayed.complete(weekly);
      await t.pumpAndSettle();
      expect(find.textContaining(r'$4.20'), findsOneWidget);
      expect(find.textContaining('Refills on'), findsOneWidget);
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await t.pumpAndSettle();
      expect(find.text('Manage connections'), findsNothing);
      await t.tap(allowance);
      await t.pumpAndSettle();
      expect(calls, 2);
    },
  );

  testWidgets('retry works in place and expired credit cannot look spendable', (
    t,
  ) async {
    var calls = 0;
    await mount(t, () async {
      if (++calls == 1) throw Exception('offline');
      return Trial(active: false, budget: 5, spent: 1, endsAt: DateTime(2025));
    });
    await t.tap(allowance);
    await t.pumpAndSettle();
    expect(find.textContaining('Couldn’t check your balance'), findsOneWidget);
    await t.tap(find.text('Retry balance check'));
    await t.pumpAndSettle();
    expect(find.text('Trial ended'), findsOneWidget);
    expect(find.textContaining(r'$0.00'), findsOneWidget);
    expect(find.textContaining('Refills on'), findsNothing);
  });

  testWidgets('menus fit a narrow screen with larger type and reduced motion', (
    t,
  ) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(320, 568);
    addTearDown(t.view.reset);
    await mount(t, () async => weekly, scale: 2, still: true);
    await t.tap(allowance);
    await t.pumpAndSettle();
    expect(find.textContaining(r'$4.20'), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.tapAt(const Offset(3, 540));
    await t.pumpAndSettle();
    await t.tap(notebook);
    await t.pumpAndSettle();
    expect(find.text('Library'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('the balance arrives in place and is remembered on reopen', (
    t,
  ) async {
    var answer = Completer<Trial?>();
    await mount(t, () => answer.future);
    Trial left(double spent) => Trial(
      active: true,
      budget: 5,
      spent: spent,
      weekly: true,
      endsAt: DateTime.now().add(const Duration(days: 3)),
    );
    double manage() => t.getTopLeft(find.text('Manage connections')).dy;

    await t.tap(allowance);
    await t.pumpAndSettle();
    final waiting = manage();
    answer.complete(left(1));
    await t.pumpAndSettle();
    expect(manage(), closeTo(waiting, .1));

    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await t.pumpAndSettle();
    answer = Completer();
    await t.tap(allowance);
    await t.pumpAndSettle();
    expect(find.text('Checking balance…'), findsNothing);
    expect(find.textContaining(r'$4.00'), findsOneWidget);
    answer.complete(left(2));
    await t.pumpAndSettle();
    expect(find.textContaining(r'$3.00'), findsOneWidget);
    expect(manage(), closeTo(waiting, .1));

    // A failed check must not pass an old amount off as current.
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await t.pumpAndSettle();
    answer = Completer();
    await t.tap(allowance);
    await t.pumpAndSettle();
    answer.completeError(Exception('offline'));
    await t.pumpAndSettle();
    expect(find.textContaining(r'$3.00'), findsNothing);
    expect(find.text('Retry balance check'), findsOneWidget);
  });

  testWidgets('Escape closes a clicked menu while the composer had focus', (
    t,
  ) async {
    final elsewhere = FocusNode();
    addTearDown(elsewhere.dispose);
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              HomeNavigation(
                width: 800,
                payment: 'My OpenAI key',
                balance: null,
                history: () {},
                library: () {},
                memory: () {},
                manage: () {},
                options: const {},
                switchTo: null,
              ),
              TextField(focusNode: elsewhere),
            ],
          ),
        ),
      ),
    );
    elsewhere.requestFocus();
    await t.pump();
    for (final (menu, entry) in [
      (allowance, 'Manage connections'),
      (notebook, 'Library'),
    ]) {
      await t.tap(menu);
      await t.pumpAndSettle();
      expect(find.text(entry), findsOneWidget);
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await t.pumpAndSettle();
      expect(find.text(entry), findsNothing);
    }
  });

  testWidgets('the Notebook waits while none of its sections can open', (
    t,
  ) async {
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HomeNavigation(
            width: 800,
            payment: 'My OpenAI key',
            balance: null,
            history: null,
            library: null,
            memory: null,
            manage: () {},
            options: const {},
            switchTo: null,
          ),
        ),
      ),
    );
    expect(t.widget<TextButton>(notebook).onPressed, isNull);
    expect(t.widget<TextButton>(allowance).onPressed, isNotNull);
  });

  testWidgets('the Notebook can be opened and navigated from the keyboard', (
    t,
  ) async {
    var opened = false;
    await mount(t, () async => weekly, library: () => opened = true);
    await t.sendKeyEvent(LogicalKeyboardKey.tab);
    await t.sendKeyEvent(LogicalKeyboardKey.tab);
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pumpAndSettle();
    expect(find.text('Library'), findsOneWidget);
    await t.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await t.pumpAndSettle();
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pumpAndSettle();
    expect(opened, isTrue);
  });

  testWidgets('Escape puts a text field down before leaving the Notebook', (
    t,
  ) async {
    var left = 0;
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              NotebookBar(back: () => left++, section: 'Memory'),
              const TextField(),
            ],
          ),
        ),
      ),
    );
    await t.tap(find.byType(TextField));
    await t.pump();
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await t.pump();
    expect(left, 0);
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    expect(left, 1);
  });
}
