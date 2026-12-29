import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:learner/main.dart';
import 'package:learner_ui/connection.dart';
import 'package:learner_ui/home.dart';
import 'package:learner_ui/lesson.dart';
import 'package:learner_ui/observatory.dart';
import 'package:learner_ui/sign_in.dart';
import 'package:learner_ui/sign_in_reveal.dart';
import 'package:material_ui/material_ui.dart';

import 'connection_pump.dart';
import 'connection_test.dart' show Server;
import 'home_test.dart' show Tutor;

class _SignInServer extends Server {
  int emails = 0;
  @override
  Future<http.Response> handle(http.Request request) async {
    switch (request.url.path) {
      case '/api/auth/sign-out':
        return http.Response('{}', 200);
      case '/api/auth/email-otp/send-verification-otp':
        emails++;
        return http.Response('{}', 200);
      case '/api/auth/sign-in/email-otp':
        return http.Response('{}', 200, headers: {'set-auth-token': 'session'});
    }
    return super.handle(request);
  }
}

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));
  testWidgets('idle motion, incomplete input, resend and editing the address', (
    t,
  ) async {
    final server = _SignInServer();
    await t.pumpWidget(Learner(auth: server.auth));
    await t.pumpThroughConnection();
    expect(find.textContaining('log lesson'), findsNothing);
    final scene = t.state(find.byType(ObservatorySky));
    await t.pump(const Duration(seconds: 26));
    expect(t.hasRunningAnimations, isTrue);
    bool enabled() =>
        t.widget<FilledButton>(find.byType(FilledButton)).onPressed != null;
    expect(enabled(), isFalse);
    await t.enterText(find.byType(TextField), 'someone@');
    await t.pump();
    expect(enabled(), isFalse);
    await t.testTextInput.receiveAction(TextInputAction.done);
    expect(server.emails, 0);
    await t.enterText(find.byType(TextField), 'sam@example.test');
    await t.pump();
    expect(enabled(), isTrue);
    await t.tap(find.text('Send code'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 160));
    expect(find.text('Check your email'), findsOneWidget);
    expect(find.text('Sign in to learn'), findsOneWidget);
    await t.pumpThroughConnection();
    expect(t.state(find.byType(ObservatorySky)), same(scene));
    await t.enterText(find.byType(TextField), '12345');
    await t.pump();
    expect(enabled(), isFalse);
    await t.tap(find.text('Send a new code'));
    await t.pumpThroughConnection();
    expect(server.emails, 2);
    expect(
      t.widget<TextField>(find.byType(TextField)).controller!.text,
      isEmpty,
    );
    await t.tap(find.text('Change email'));
    await t.pumpThroughConnection();
    expect(
      t.widget<TextField>(find.byType(TextField)).controller!.text,
      'sam@example.test',
    );
    expect(t.state(find.byType(ObservatorySky)), same(scene));
  });

  testWidgets('a weekly allowance goes directly home without a saved visit', (
    t,
  ) async {
    final server = _SignInServer()
      ..trial = {
        'active': true,
        'budgetUsd': 5,
        'spentUsd': 0,
        'endsAt': 1800000000000,
        'renewal': 'weekly',
      };
    final tutor = Tutor();
    await t.pumpWidget(Learner(auth: server.auth, lessons: tutor));
    await t.pumpThroughConnection();
    await t.enterText(find.byType(TextField), 'sam@example.test');
    await t.pump();
    await t.tap(find.text('Send code'));
    await t.pumpThroughConnection();
    await t.enterText(find.byType(TextField), '123456');
    await t.pump();
    await t.tap(find.text('Sign in'));
    await t.pumpThroughConnection();
    expect(find.byType(HomeStage), findsOneWidget);
    expect(find.byType(ConnectionScreen), findsNothing);
    expect(tutor.opens.single.$1, 'trial');
    await t.openConnections();
    await t.pumpThroughConnection();
    expect(find.text('Weekly allowance'), findsOneWidget);
  });

  for (final (arrival, destination) in [
    (EntryDestination.setup, ConnectionScreen),
    (EntryDestination.home, TutorChoice),
    (EntryDestination.home, HomeStage),
    (EntryDestination.lesson, LessonStage),
  ]) {
    for (final still in [true, false]) {
      testWidgets(
        'verification opens $destination once, reduced motion $still',
        (t) async {
          if (still) {
            t.platformDispatcher.accessibilityFeaturesTestValue =
                const FakeAccessibilityFeatures(disableAnimations: true);
            addTearDown(
              t.platformDispatcher.clearAccessibilityFeaturesTestValue,
            );
          }
          final server = _SignInServer();
          final tutor = Tutor();
          await t.pumpWidget(Learner(auth: server.auth, lessons: tutor));
          await t.pumpThroughConnection();
          if (still) expect(t.hasRunningAnimations, isFalse);
          await t.enterText(find.byType(TextField), 'sam@example.test');
          await t.pump();
          await t.tap(find.text('Send code'));
          await t.pumpThroughConnection();
          if (destination == TutorChoice || destination == HomeStage) {
            server.keys = [
              {'provider': 'openai', 'hint': '1234'},
            ];
          }
          if (destination == TutorChoice) {
            server.trial = {
              'active': true,
              'budgetUsd': 5,
              'spentUsd': 0,
              'endsAt': 1800000000000,
            };
          }
          if (destination == LessonStage) {
            await server.auth.rememberLesson('sam', (
              provider: 'openai',
              threadId: 'saved',
              tutorFirst: false,
            ));
          }
          await t.enterText(find.byType(TextField), '123456');
          await t.pump();
          await t.tap(find.text('Sign in'));
          await t.pump();
          await t.pump(const Duration(milliseconds: 100));
          await t.pump(const Duration(milliseconds: 300));
          expect(find.byType(SignIn), still ? findsNothing : findsOneWidget);
          expect(find.byType(destination), findsOneWidget);
          if (!still) {
            final transition = t.widget<Arrival>(find.byType(Arrival));
            expect(transition.destination, arrival);
            expect(transition.progress.value, inExclusiveRange(0, 1));
          }
          await t.pumpThroughConnection();
          expect(find.byType(SignIn), findsNothing);
          expect(find.byType(destination), findsOneWidget);
          expect(tutor.opens.length, destination == HomeStage ? 1 : 0);
          if (destination == HomeStage) expect(tutor.opens.single.$1, 'openai');
          if (destination == ConnectionScreen) {
            final exit = find.text('Sign out');
            await t.ensureVisible(exit);
            await t.tap(exit);
            await t.pump();
            await t.pump(const Duration(milliseconds: 300));
            await t.pump();
            await t.pump(const Duration(milliseconds: 600));
            expect(find.byType(ConnectionScreen), findsNothing);
            expect(find.textContaining('sam@example.test'), findsNothing);
            expect(
              find.byType(ConnectionFarewell),
              still ? findsNothing : findsOneWidget,
            );
            expect(await server.auth.storage.readAll(), isEmpty);
            await t.pumpThroughConnection();
            expect(find.byType(ConnectionFarewell), findsNothing);
            expect(find.text('Sign in to learn'), findsOneWidget);
          }
          if (destination == TutorChoice) {
            expect(find.byType(ConnectionScreen), findsNothing);
            await t.tap(find.text('My OpenAI key'));
            await t.pumpThroughConnection();
            expect(tutor.opens.single.$1, 'openai');
          }
          expect(
            tutor.calls,
            destination == LessonStage ? ['watch saved'] : isEmpty,
          );
        },
      );
    }
  }
}
