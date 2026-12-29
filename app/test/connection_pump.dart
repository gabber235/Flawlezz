import 'package:learner_ui/history.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learner_ui/connection.dart';
import 'package:learner_ui/sign_in.dart';
import 'package:learner_ui/observatory.dart';
import 'package:learner_ui/sign_in_reveal.dart';
import 'package:material_ui/material_ui.dart';

extension ConnectionPump on WidgetTester {
  Future<void> openConnections() async {
    await tap(find.byKey(const ValueKey('Connections')));
    await pumpThroughConnection();
    await tap(find.text('Manage connections'));
    await pumpThroughConnection();
  }

  /// An asynchronous redirect may open Connections or SignIn several frames later.
  /// The idle bird never settles, so wait only for the finite transitions.
  /// Types a complete code, which signs in without another press.
  Future<void> enterCode(String code) async {
    await showKeyboard(find.byType(TextField));
    testTextInput.enterText(code);
    // Let the request leave before the next frame.
    for (var i = 0; i < 40; i++) {
      await null;
    }
    await pump();
  }

  Future<void> pumpThroughConnection() async {
    final deadline = binding.clock.fromNowBy(const Duration(seconds: 10));
    do {
      await pump(const Duration(milliseconds: 100));
      if (find.byType(ConnectionScreen).evaluate().isNotEmpty ||
          find.byType(LessonHistory).evaluate().isNotEmpty ||
          find.byType(TutorBird).evaluate().isNotEmpty ||
          find.byType(SignIn).evaluate().isNotEmpty) {
        await pump(const Duration(milliseconds: 400));
        await pump(EntryDestination.setup.duration);
        await pump();
        return;
      }
      if (binding.clock.now().isAfter(deadline)) {
        fail('The app did not settle or open Connections within 10 seconds.');
      }
    } while (binding.hasScheduledFrame);
  }
}
