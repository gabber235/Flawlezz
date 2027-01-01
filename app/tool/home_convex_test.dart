import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;
import 'package:learner/auth.dart';
import 'package:learner/main.dart';
import 'package:learner/picture.dart';
import 'package:learner_ui/composition/network/surface.dart';
import 'package:learner_ui/conversation.dart';
import 'package:learner_ui/history.dart';
import 'package:learner_ui/home.dart';
import 'package:learner_ui/lesson.dart';
import 'package:learner_ui/picture.dart';
import 'package:learner_ui/question.dart';
import 'package:material_ui/material_ui.dart';

import '../test/file_drag.dart';
import '../test/pdf_text_test.dart' show pdf;
import 'local_convex.dart';

const _reply =
    'Before we start: if a router keeps one entry per sender and a sender crashes without a word, what happens to its entry?';

class _LocalBinding extends AutomatedTestWidgetsFlutterBinding {
  @override
  bool get overrideHttpClient => false;
}

// Cover the Dartvex WebSocket as well as HTTP, regardless of proxy settings.
class _Loopback extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) =>
      super.createHttpClient(context)
        ..findProxy = ((_) => 'DIRECT')
        ..connectionFactory = (uri, _, _) {
          if (uri.host != '127.0.0.1') {
            throw StateError('Only loopback connections are permitted.');
          }
          return Socket.startConnect(InternetAddress.loopbackIPv4, uri.port);
        };
}

// Count actual writes, including retries that the server might deduplicate.
class _Traffic extends http.BaseClient {
  _Traffic(this.local);
  final LocalConvex local;
  final _client = http.Client();
  final writes = <String>[];
  final visits = <String>[];
  final loseFirst = {'materials:create', 'materials:study'};

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    final origin = request.url.origin;
    if (origin != local.site.origin && origin != local.deployment.origin) {
      throw StateError('Unexpected HTTP destination.');
    }
    if (request.url.path == '/api/mutation') {
      final body = jsonDecode((request as http.Request).body);
      writes.add(body['path']);
      if (loseFirst.remove(writes.last)) {
        return _client.send(request).then((response) async {
          expect(response.statusCode, 200);
          await response.stream.drain<void>();
          return http.StreamedResponse(const Stream.empty(), 503);
        });
      }
      if (writes.last == 'home:open') visits.add(body['args']['visitKey']);
    }
    return _client.send(request);
  }

  @override
  void close() => _client.close();
}

void main() {
  _LocalBinding();
  late LocalConvex local;
  late Auth auth;
  late _Traffic traffic;

  setUpAll(() async {
    HttpOverrides.global = _Loopback();
    addTearDown(() => HttpOverrides.global = null);
    local = LocalConvex();
    addTearDown(local.close);
    await local.start();
    await local.watchCodes();
    // This opt-in widget test deliberately lives outside test/.
    // ignore: invalid_use_of_visible_for_testing_member
    FlutterSecureStorage.setMockInitialValues({});
    traffic = _Traffic(local);
    addTearDown(traffic.close);
    auth = Auth(traffic, site: local.site, deployment: local.deployment);
  });

  testWidgets('one Start, tutor-first replies, restart and visit expiry', (
    t,
  ) async {
    var now = DateTime.utc(2026, 1, 1);
    Future<void> restart() async {
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(
        Learner(
          auth: auth,
          now: () => now,
          pictures: [
            AttachmentSource.picture(
              label: 'Choose a picture',
              icon: Icons.image_outlined,
              take: () => preparePicture(
                img.encodePng(img.Image(width: 80, height: 60)),
              ),
            ),
          ],
        ),
      );
    }

    // Socket I/O needs real time. Only the visit clock skips ahead.
    Future<void> tick() async {
      const step = Duration(milliseconds: 50);
      await t.runAsync(() => Future<void>.delayed(step));
      await t.pump(step);
    }

    Future<void> until(String label, bool Function() done) async {
      // Long enough for a busy computer. It goes on as soon as it can.
      for (var i = 0; i < 1200; i++) {
        await tick();
        if (done()) return;
      }
      final shown = [
        for (final text in find.byType(Text).evaluate())
          (text.widget as Text).data ??
              (text.widget as Text).textSpan?.toPlainText(),
      ];
      fail('Timed out waiting for $label. On screen: $shown');
    }

    Future<void> see(String label) =>
        until(label, () => find.text(label).evaluate().isNotEmpty);
    Future<void> tap(String label) async {
      await see(label);
      // A page that is still arriving, or is covered, takes no taps.
      final ready = find.text(label).hitTestable();
      await until('$label within reach', () {
        if (ready.evaluate().isNotEmpty) {
          final button = find.ancestor(
            of: ready.last,
            matching: find.bySubtype<ButtonStyleButton>(),
          );
          return button.evaluate().isEmpty ||
              t.widget<ButtonStyleButton>(button.first).enabled;
        }
        // The words can go for a moment, when what showed them is covered by a
        // page that is still loading them.
        final shown = find.text(label).evaluate().lastOrNull;
        if (shown == null) return false;
        Scrollable.maybeOf(
          shown,
        )?.position.ensureVisible(shown.renderObject!, alignment: .5);
        return false;
      });
      await t.tap(ready.last);
      await tick();
    }

    Future<void> press(String tooltip) async {
      final key = find.byTooltip(tooltip).hitTestable();
      await until('$tooltip within reach', () => key.evaluate().isNotEmpty);
      await t.tap(key);
      await tick();
    }

    Future<void> menu(String name, String entry) async {
      final key = find.byKey(ValueKey(name)).hitTestable();
      await until('$name menu', () => key.evaluate().isNotEmpty);
      await t.tap(key);
      await tap(entry);
    }

    Future<void> type(String text) async {
      // Two pages overlap for a moment while one gives way to the next.
      final field = find.byType(TextField);
      await until('one text field', () => field.evaluate().length == 1);
      await t.enterText(field, text);
      await tick();
    }

    Future<void> away(int minutes) async {
      final change = t.binding.handleAppLifecycleStateChanged;
      change(AppLifecycleState.inactive);
      change(AppLifecycleState.hidden);
      change(AppLifecycleState.paused);
      await tick();
      now = now.add(Duration(minutes: minutes));
      change(AppLifecycleState.hidden);
      change(AppLifecycleState.inactive);
      change(AppLifecycleState.resumed);
      await tick();
    }

    Future<void> home(int count) async {
      await until('home with $count complete replies', () {
        final stage = find.byType(HomeStage);
        if (stage.evaluate().isEmpty) return false;
        final view = t.widget<HomeStage>(stage);
        for (final row in view.turns.where((e) => e.streaming)) {
          expect(_reply, startsWith(row.text));
        }
        return view.send != null &&
            view.turns.where((e) => e.text == _reply).length == count;
      });
      expect(find.text(_reply), findsNWidgets(count));
    }

    Future<void> lesson(int count, {String asked = ''}) async {
      await until('lesson with $count complete replies', () {
        final stage = find.byType(LessonStage);
        if (stage.evaluate().isEmpty) return false;
        final view = t.widget<LessonStage>(stage);
        for (final row in view.exchanges) {
          expect(_reply, startsWith(row.reply));
        }
        return view.phase == LessonPhase.ready &&
            view.exchanges.length == count &&
            view.exchanges.every((e) => e.reply == _reply);
      });
      expect(find.text(_reply), findsOneWidget);
      final exchanges = t
          .widget<LessonStage>(find.byType(LessonStage))
          .exchanges;
      expect(exchanges.first.request, asked);
      if (count == 2) expect(exchanges.last.request, 'It stays until timeout');
    }

    await restart();
    await see('Send code');
    await type(LocalConvex.email);
    await tap('Send code');
    await see('Check your email');
    final code = await t.runAsync(
      () => local.signInCode.timeout(const Duration(seconds: 30)),
    );
    if (code == null) fail('No local sign-in code arrived.');
    // The sixth digit signs in.
    await type(code);
    await see('Save key');
    await type('fixture-dummy-1234');
    await tap('Save key');
    await tap('Meet your tutor');
    await home(1);
    Proposal? plan() => t.widget<HomeStage>(find.byType(HomeStage)).proposal;
    await until('opening proposal', () => plan()?.minutes == 20);
    final original = plan()!.id;
    expect(original, isNotEmpty);
    await type('Make it 5 minutes');
    await tap('Send');
    await home(2);
    await until('revised proposal', () => plan()?.minutes == 5);
    expect(plan()!.id, isNotNull);
    expect(plan()!.id, isNot(original));
    expect(plan()!.scope, 'One router and one crashed sender');
    await see('5 min');
    await see('Router entries');
    await tap('Start');
    await lesson(1);
    await type('It stays until timeout');
    await press('Send answer');
    await lesson(2);
    await away(80);
    await lesson(2);
    await restart();
    await lesson(2);
    expect(traffic.writes, [
      'home:open',
      'home:send',
      'home:startLesson',
      'lessons:send',
    ]);

    await press('Leave lesson');
    await home(2);
    expect(find.text('Start'), findsNothing);
    await type('draft');
    await away(3);
    await home(2);
    expect(find.text('draft'), findsOneWidget);
    await restart();
    await home(2);
    expect(traffic.visits.toSet(), hasLength(1));
    await away(60);
    await home(1);
    expect(traffic.visits.toSet(), hasLength(2));
    expect(traffic.writes.where((p) => p != 'home:open'), [
      'home:send',
      'home:startLesson',
      'lessons:send',
    ]);
    await t.runAsync(() async {
      final visits = await local.rows('homeVisits');
      expect(visits.length, 2);
      expect(visits.expand((v) => v['starts'] as List? ?? []).length, 1);
      expect((await local.rows('lessons')).length, 1);
    });
    // Check that the tutor's settings survive a fresh read without opening
    // another visit or dropping the home draft.
    Future<void> memory() async {
      await menu('Notebook', 'Memory');
      await see('What your tutor remembers');
    }

    await type('Keep this draft');
    await memory();
    await tap('Add a goal');
    const goal = 'Understand how routers recover after a crash';
    await type(goal);
    await tap('Save goal');
    await see('Change goal');
    await tap('Home');
    await see('Keep this draft');
    await memory();
    await see(goal);
    await tap('Home');
    await menu('Notebook', 'History');
    await tap('Router entries');
    await lesson(2);
    expect(
      traffic.writes.where((path) => path == 'lessons:send'),
      hasLength(1),
    );
    expect(
      traffic.writes.where((path) => path == 'home:startLesson'),
      hasLength(1),
    );
    await press('Leave lesson');
    await home(1);
    // Simulate losing a successful response on both writes. A deliberate
    // retry must find the same text and the same lesson, even over HTTP.
    Future<void> library() async {
      await menu('Notebook', 'Library');
      await see('Paste text');
    }

    const title = 'Network notes';
    const source = 'Routers forget inactive senders after a timeout.';
    await library();
    await tap('Paste text');
    await until(
      'the title and the text',
      () => find.byType(TextField).evaluate().length == 2,
    );
    await t.enterText(find.byType(TextField).first, title);
    await t.enterText(find.byType(TextField).last, source);
    await tap('Save to library');
    await see(AuthFailure.unavailable.message);
    await tap('Save to library');
    await see('Start lesson');
    await tap('Library');
    await tap('Home');
    await home(1);
    const wanted = 'Why do they forget them?';
    await library();
    await tap(title);
    await see(source);
    await type(wanted);
    await see(wanted);
    await tap('Start lesson');
    await see(AuthFailure.unavailable.message);
    await tap('Start lesson');
    await lesson(1, asked: wanted);
    // A lesson takes another text along with an answer.
    await type('It stays until timeout');
    await press('Add files');
    await tap('From Library');
    await tap(title);
    await see(source);
    await tap('Add to message');
    await press('Remove from message');
    await press('Add files');
    await tap('From Library');
    await tap(title);
    await see(source);
    await tap('Add to message');
    await press('Send answer');
    await lesson(2, asked: wanted);
    expect(
      t
          .widget<LessonStage>(find.byType(LessonStage))
          .exchanges
          .map((e) => e.added.texts.firstOrNull),
      [null, title],
    );
    await t.runAsync(() async {
      expect(await local.rows('materials'), hasLength(1));
      expect(await local.rows('materialTexts'), hasLength(1));
      expect(await local.rows('lessons'), hasLength(2));
    });
    Future<void> question(String kind) async {
      await until('interactive $kind question', () {
        final stage = find.byType(LessonStage);
        if (stage.evaluate().isEmpty) return false;
        final view = t.widget<LessonStage>(stage);
        return view.phase == LessonPhase.ready &&
            view.exchanges.lastOrNull?.question?.kind == kind;
      });
      // A number is typed on the answer line, so it needs no panel.
      expect(
        kind == 'number'
            ? find.textContaining(
                'When does the entry expire?',
                findRichText: true,
              )
            : find.byType(QuestionPanel),
        findsOneWidget,
      );
    }

    Future<void> ask(String kind) async {
      await type('Give me a $kind question');
      await press('Send answer');
      await question(kind);
    }

    await ask('number');
    await restart();
    await question('number');
    await type('42');
    expect(t.widget<TextField>(find.byType(TextField)).controller!.text, '42');
    expect(traffic.writes.where((p) => p == 'lessons:send'), hasLength(3));
    await press('Send answer');
    await until('answer recorded once', () {
      final view = t.widget<LessonStage>(find.byType(LessonStage));
      return view.phase == LessonPhase.ready &&
          view.exchanges.last.reply == _reply &&
          view.exchanges.where((e) => e.request == '42').length == 1;
    });
    await ask('number');
    await restart();
    await question('number');
    expect(
      t.widget<LessonStage>(find.byType(LessonStage)).exchanges.last.reply,
      isEmpty,
    );
    expect(traffic.writes.where((p) => p == 'lessons:send'), hasLength(5));
    await type('Half an answer');
    await press('Leave lesson');
    await home(1);
    await library();
    await tap(title);
    await see(source);
    await press('Delete document');
    await see('Delete this document?');
    await tap('Delete document');
    await see('Paste text');
    await t.runAsync(() async {
      expect(await local.rows('materials'), isEmpty);
      expect(await local.rows('materialTexts'), isEmpty);
    });
    await tap('Home');
    await home(1);
    await menu('Notebook', 'History');
    await tap(title);
    await question('number');
    // An answer that was not sent waits in its lesson, also when the app was
    // closed in the meantime.
    await see('Half an answer');
    await restart();
    await question('number');
    await see('Half an answer');
    await type('');
    // A drawing comes back on a device that never had it.
    final desk = find.byType(DeskSurface);
    // A page that is still arriving takes no strokes.
    await until(
      'the canvas within reach',
      () =>
          desk.evaluate().length == 1 &&
          desk.hitTestable().evaluate().isNotEmpty,
    );
    int strokes() => t.widget<DeskSurface>(desk).take.ink.length;
    expect(strokes(), 0);
    await t.drag(desk, const Offset(140, 60));
    await until('a stroke', () => strokes() == 1);
    await until(
      'the drawing to be sent',
      () => traffic.writes.contains('drawings:save'),
    );
    // The request is on its way, and only moves on between frames.
    var kept = <Object?>[];
    for (var i = 0; i < 20 && kept.isEmpty; i++) {
      await tick();
      kept = (await t.runAsync(() => local.rows('drawings')))!;
    }
    expect(kept, hasLength(1));
    await t.runAsync(() async {
      const storage = FlutterSecureStorage();
      final here = [
        for (final key in (await storage.readAll()).keys)
          if (key.contains('.network')) key,
      ];
      expect(here, isNotEmpty);
      for (final key in here) {
        await storage.delete(key: key);
      }
    });
    await restart();
    await question('number');
    await until(
      'the drawing',
      () => desk.evaluate().length == 1 && strokes() == 1,
    );

    // Calling it done ends the planning too, so Home greets once more.
    final before = traffic.visits.toSet().length;
    await tap('Notebook');
    await tap('Wrap up');
    await tap('Finish lesson');
    await home(1);
    expect(traffic.visits.toSet(), hasLength(before + 1));
    await t.runAsync(() async {
      final done = (await local.rows(
        'lessons',
      )).where((row) => row['finishedAt'] != null);
      expect(done, hasLength(1));
    });
    await menu('Notebook', 'History');
    await until(
      'one finished lesson',
      () => find
          .textContaining('Finished', findRichText: true)
          .evaluate()
          .isNotEmpty,
    );
    await tap('Home');
    await home(1);
    // A picture without a word: prepared, uploaded, sent and loaded again.
    final images = HttpClient();
    debugNetworkImageHttpClientProvider = () => images;
    await press('Add files');
    await tap('Choose a picture');
    await until(
      'the picture ready to send',
      () => find.byTooltip('Remove picture').evaluate().isNotEmpty,
    );
    await tap('Send');
    await home(2);
    final shown = t
        .widget<HomeStage>(find.byType(HomeStage))
        .turns
        .singleWhere((turn) => turn.added.pictures.isNotEmpty);
    expect(shown.text, isEmpty);
    expect(find.byType(LearnerPicture), findsOneWidget);
    expect(find.byTooltip('Remove picture'), findsNothing);
    final loaded = await t.runAsync(
      () => http.get(Uri.parse(shown.added.pictures.single)),
    );
    final picture = img.decodeJpg(loaded!.bodyBytes)!;
    expect((picture.width, picture.height), (80, 60));

    // A dropped PDF goes along whole. The server keeps its pages and the file,
    // and can draw a page for the tutor to look at.
    await t.drop([
      scratch(
        'Slopes.pdf',
        pdf([
          ['A steeper slope'],
          [],
        ]),
      ),
    ]);
    await see('Slopes');
    await tap('Send');
    await until(
      'the document in the chat',
      () => t
          .widget<HomeStage>(find.byType(HomeStage))
          .turns
          .any((turn) => turn.added.texts.contains('Slopes')),
    );
    await until(
      'a reply to the document',
      () => t.widget<HomeStage>(find.byType(HomeStage)).send != null,
    );
    await t.runAsync(() async {
      final kept = (await local.rows('materials')).single as Map;
      expect((kept['pages'], kept['blank']), (2, 1));
      expect(kept['file'], isNotNull);
      final pages = await local.rows('materialPages');
      expect(
        {for (final page in pages) page['number']: page['text']},
        {1: 'A steeper slope', 2: ''},
      );
      final drawn =
          await local.call('pageDrawing:draw', {
                'materialId': kept['_id'],
                'pages': [1, 9],
              })
              as List;
      final sheet = await http.get(Uri.parse(drawn.single['url'] as String));
      expect(img.decodeJpg(sheet.bodyBytes)!.height, 1568);
    });

    // A reply can be stopped before its first word and halfway, while more
    // words are being written.
    HomeStage stage() => t.widget<HomeStage>(find.byType(HomeStage));
    for (final halfway in [false, true]) {
      await type('Take your time');
      await tap('Send');
      await until('a reply to stop', () => stage().stop != null);
      if (halfway) {
        await until(
          'the first words',
          () => stage().turns.last.streaming && stage().turns.last.text != '',
        );
      }
      await press('Stop');
      await until('the reply to end', () => stage().send != null);
      final last = stage().turns.last;
      if (last.speaker == Speaker.learner) {
        expect(halfway, isFalse, reason: 'What was read stays');
        expect(find.text('You stopped this reply.'), findsOneWidget);
      } else {
        expect(_reply, startsWith(last.text));
        expect(last.text.length, lessThan(_reply.length));
      }
    }
    await type('Go on');
    await tap('Send');
    await until(
      'a reply after the stop',
      () => stage().turns.last.text == _reply && stage().send != null,
    );

    // A deleted lesson takes what was drawn in it along.
    await menu('Notebook', 'History');
    await press('More options for $title');
    await tap('Rename lesson');
    await see('Lesson name');
    await t.enterText(
      find.widgetWithText(TextField, 'Lesson name'),
      'Quartiles at last',
    );
    await tap('Save');
    final renamed = find.byTooltip('More options for Quartiles at last');
    await until('the new name', () => renamed.evaluate().isNotEmpty);
    // Searching looks at the new name, also before a word is finished.
    final history = t.widget<LessonHistory>(find.byType(LessonHistory));
    final found = await t.runAsync(() => history.search!('quart'));
    expect(found!.single.preview, 'Quartiles at last');
    await press('More options for Quartiles at last');
    await tap('Delete lesson');
    await see('Delete this lesson?');
    await tap('Delete lesson');
    await see('Lesson deleted.');
    expect(find.text('Quartiles at last'), findsNothing);
    await t.runAsync(() async {
      expect(await local.rows('lessons'), hasLength(1));
      for (var i = 0; i < 40; i++) {
        if ((await local.rows('drawings')).isEmpty) return;
        await Future<void>.delayed(const Duration(milliseconds: 250));
      }
      fail('The drawing of a deleted lesson stayed.');
    });
    await tap('Home');

    await menu('Connections', 'Manage connections');
    await tap('Sign out');
    await see('Send code');
    expect((await auth.storage.readAll()).isEmpty, isTrue);
    // Cancel HTTP keep-alive timers before the widget binding checks for leaks.
    traffic.close();
    images.close(force: true);
    debugNetworkImageHttpClientProvider = null;
  }, timeout: const Timeout(Duration(minutes: 9)));
}
