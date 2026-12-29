import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image/image.dart' as img;
import 'package:learner/auth.dart';
import 'package:learner/home_session.dart';
import 'package:learner/lesson_session.dart';
import 'package:learner/lessons.dart';
import 'package:learner/network_lesson.dart';
import 'package:learner/picture.dart';
import 'package:learner/visit.dart';
import 'package:learner_ui/composition/network/book.dart';
import 'package:learner_ui/composition/network/surface.dart';
import 'package:learner_ui/history.dart';
import 'package:learner_ui/home.dart';
import 'package:learner_ui/lesson.dart';
import 'package:learner_ui/lesson_canvas.dart';
import 'package:learner_ui/lesson_wrap.dart';
import 'package:learner_ui/library.dart';
import 'package:learner_ui/memory.dart';
import 'package:learner_ui/picture.dart';
import 'package:learner_ui/voice.dart';
import 'package:learner_ui/study.dart';
import 'package:material_ui/material_ui.dart';
import 'package:visual_kit/test_fonts.dart';

import 'file_drag.dart';
import 'voice_fake.dart';

/// Pass a folder to also write each state there as a picture.
const shots = String.fromEnvironment('PICTURE_SHOTS');

Auth auth([MockClientHandler? answer]) => Auth(
  MockClient(answer ?? (_) async => fail('Unexpected request')),
  site: Uri.parse('https://example.test'),
  deployment: Uri.parse('https://api.example.test'),
);

/// A page of notes: a light sheet with lines of writing and a sketched slope.
Uint8List notes() {
  final page = img.Image(width: 640, height: 480);
  img.fill(page, color: img.ColorRgb8(247, 241, 226));
  final ink = img.ColorRgb8(52, 64, 120);
  for (var y = 60; y < 200; y += 34) {
    for (var x = 50; x < 420 + (y * 7) % 130; x += 26) {
      img.drawLine(
        page,
        x1: x,
        y1: y + (x * 3) % 9,
        x2: x + 16,
        y2: y - (x * 5) % 11,
        color: ink,
        thickness: 4,
      );
    }
  }
  img.drawLine(
    page,
    x1: 80,
    y1: 420,
    x2: 80,
    y2: 240,
    color: ink,
    thickness: 5,
  );
  img.drawLine(
    page,
    x1: 80,
    y1: 420,
    x2: 560,
    y2: 420,
    color: ink,
    thickness: 5,
  );
  img.drawLine(
    page,
    x1: 80,
    y1: 420,
    x2: 520,
    y2: 250,
    color: img.ColorRgb8(190, 70, 60),
    thickness: 6,
  );
  return img.encodeJpg(page);
}

final photo = notes();

class _Lessons extends Fake with SilentLessons implements Lessons {
  final sends = <(String, String?)>[];
  final uploads = <Uint8List>[];
  Object? uploadError, sendError;
  Completer<void>? uploading;
  late StreamController<List<Turn>> feed;

  @override
  Future<Upload> upload(Uint8List picture) async {
    uploads.add(picture);
    await uploading?.future;
    if (uploadError case final error?) throw error;
    return (name: 'picture${uploads.length}', url: '$url?${uploads.length}');
  }

  @override
  Future<String> start(String provider) async => 'thread';
  @override
  Future<String> openHome(String provider, String visitKey) async => 'home';
  @override
  Future<RecentLesson?> newest() async => null;

  @override
  Future<void> send(
    String threadId,
    String text, {
    String? picture,
    String? material,
    List<String> recordings = const [],
  }) async {
    sends.add((text, picture));
    if (sendError case final error?) throw error;
  }

  @override
  Future<void> sendHome(
    String threadId,
    String text, {
    String? picture,
    List<String> recordings = const [],
  }) => send(threadId, text, picture: picture);

  @override
  Stream<List<Turn>> watch(String threadId) =>
      (feed = StreamController(onCancel: () async {})).stream;

  @override
  Stream<List<Turn>> watchHome(
    String threadId,
    ValueChanged<Proposal?> onNext,
  ) {
    final turns = watch(threadId);
    feed.add([tutor(0, 'What are you on?')]);
    return turns;
  }
}

Turn learner(int order, String text, {String? picture}) => (
  order: order,
  step: 0,
  speaker: Speaker.learner,
  text: text,
  picture: picture,
  material: null,
  streaming: false,
  question: null,
  activity: null,
);
Turn tutor(int order, String text) => (
  order: order,
  step: 1,
  speaker: Speaker.tutor,
  text: text,
  picture: null,
  material: null,
  streaming: false,
  question: null,
  activity: null,
);
Exchange exchange(int order, String request, String reply, [String? picture]) =>
    (
      order: order,
      request: request,
      picture: picture,
      material: null,
      reply: reply,
      question: null,
    );

HeldPicture held(Uint8List bytes) => (bytes: bytes, upload: null, text: '');

const url = 'https://example.test/notes.jpg';

/// Answers every image request with [photo].
class _Pictures extends Fake implements HttpClient {
  @override
  bool autoUncompress = false;
  @override
  Future<HttpClientRequest> getUrl(Uri url) async => _Request();
}

class _Request extends Fake implements HttpClientRequest {
  @override
  final HttpHeaders headers = _Headers();
  @override
  Future<HttpClientResponse> close() async => _Response();
}

class _Headers extends Fake implements HttpHeaders {}

class _Response extends Fake implements HttpClientResponse {
  @override
  int get statusCode => 200;
  @override
  int get contentLength => photo.length;
  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;
  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int>)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) => Stream<List<int>>.value(photo).listen(
    onData,
    onError: onError,
    onDone: onDone,
    cancelOnError: cancelOnError,
  );
}

void main() {
  final frame = GlobalKey();

  setUpAll(() async {
    await loadStageFonts('../packages/visual_kit/fonts');
    // Keys and labels have their real widths, in the drawings too.
    final fonts = Directory('ui/fonts').listSync(recursive: true);
    for (final family in [
      'BricolageGrotesque',
      'AtkinsonHyperlegibleNext',
      'ShantellSans',
    ]) {
      final font = fonts.whereType<File>().firstWhere(
        (entry) => entry.path.contains(family) && entry.path.endsWith('.ttf'),
      );
      final bytes = ByteData.sublistView(font.readAsBytesSync());
      await (FontLoader(
        'packages/learner_ui/$family',
      )..addFont(Future.value(bytes))).load();
    }
    final icons = await rootBundle.load('fonts/MaterialIcons-Regular.otf');
    await (FontLoader('MaterialIcons')..addFont(Future.value(icons))).load();
  });

  group('preparing a picture', () {
    testWidgets('a large one becomes a smaller JPEG on white paper', (t) async {
      final drawing = img.Image(width: 3000, height: 1500, numChannels: 4);
      img.fillRect(
        drawing,
        x1: 1500,
        y1: 0,
        x2: 2999,
        y2: 1499,
        color: img.ColorRgba8(200, 20, 20, 255),
      );
      final ready = (await t.runAsync(
        () => preparePicture(img.encodePng(drawing)),
      ))!;
      final result = img.decodeJpg(ready)!;
      expect((result.width, result.height), (pictureSide, pictureSide ~/ 2));
      expect(result.getPixel(100, 100).g, greaterThan(245));
      expect(result.getPixel(1200, 100).r, closeTo(200, 12));
      expect(result.getPixel(1200, 100).g, lessThan(50));
    });

    testWidgets('a turned photo stands upright and loses where it was taken', (
      t,
    ) async {
      final photo = img.Image(width: 2400, height: 1200);
      // Stored on its side: its left half is the top once it is turned.
      img.fillRect(
        photo,
        x1: 0,
        y1: 0,
        x2: 1199,
        y2: 1199,
        color: img.ColorRgb8(20, 200, 20),
      );
      photo.exif.imageIfd.orientation = 6;
      photo.exif.imageIfd.make = 'Camera';
      final ready = (await t.runAsync(
        () => preparePicture(img.encodeJpg(photo)),
      ))!;
      final result = img.decodeJpg(ready)!;
      expect((result.width, result.height), (pictureSide ~/ 2, pictureSide));
      expect(result.getPixel(300, 100).g, greaterThan(150));
      expect(result.getPixel(300, 1400).g, lessThan(60));
      expect(result.exif.imageIfd.orientation, isNull);
      expect(result.exif.imageIfd.make, isNull);
    });

    testWidgets('a small one keeps its size', (t) async {
      final ready = (await t.runAsync(() => preparePicture(photo)))!;
      final result = img.decodeJpg(ready)!;
      expect((result.width, result.height), (640, 480));
    });

    testWidgets('anything else is refused', (t) async {
      final failure = await t.runAsync<Object?>(() async {
        try {
          await preparePicture(Uint8List.fromList(utf8.encode('Not one')));
          return null;
        } catch (error) {
          return error;
        }
      });
      expect(failure, PictureFailure.unreadable);
    });
  });

  group('uploading', () {
    setUp(
      () => FlutterSecureStorage.setMockInitialValues({
        'flawlezz.session.https://example.test': 'session',
      }),
    );

    Future<Object?> upload(int status, Object body) async {
      final lessons = Lessons(
        auth((request) async {
          if (request.url.path == '/api/auth/convex/token') {
            return http.Response('{"token":"jwt"}', 200);
          }
          expect(request.url.toString(), 'https://example.test/pictures');
          expect(request.headers['Authorization'], 'Bearer jwt');
          expect(request.bodyBytes, photo);
          return http.Response(jsonEncode(body), status);
        }),
      );
      try {
        return await lessons.upload(photo);
      } catch (error) {
        return error;
      }
    }

    test('a recording goes along only when the tutor hears', () async {
      final handed = <String, Uint8List>{};
      final writes = <Object?>[];
      var status = 200;
      final lessons = Lessons(
        auth((request) async {
          if (request.url.path == '/api/auth/convex/token') {
            return http.Response('{"token":"jwt"}', 200);
          }
          if (request.url.path == '/api/mutation') {
            writes.add((jsonDecode(request.body) as Map)['args']);
            return http.Response('{"status":"success","value":"id"}', 200);
          }
          expect(request.headers['Authorization'], 'Bearer jwt');
          handed[request.url.path] = request.bodyBytes;
          expect(request.headers['Content-Type'], startsWith('audio/mp4'));
          return http.Response('{"recording":"sound"}', status);
        }),
      );
      final answer = SpokenAnswer()
        ..keep('up the ramp', (bytes: photo, type: 'audio/mp4'), 'up the ramp');
      const text = 'It points up the ramp.';
      expect(await lessons.record(answer, text), isEmpty);
      expect(handed, isEmpty);

      answer.plan(payer: 'openai', hears: true, written: true);
      final recordings = await lessons.record(answer, text);
      expect(handed, {'/recordings': photo});
      await lessons.send('thread', text, recordings: recordings);
      expect(writes.single, {
        'threadId': 'thread',
        'text': text,
        'recordings': ['sound'],
      });
      // The words say the same, so the answer goes on without it.
      status = 500;
      expect(await lessons.record(answer, text), isEmpty);
    });

    test('gives the name to send it by', () async {
      expect(await upload(200, {'picture': 'one', 'url': url}), (
        name: 'one',
        url: url,
      ));
    });

    test('says why it did not work', () async {
      expect(await upload(429, {'error': 'x'}), PictureFailure.tooMany);
      expect(await upload(503, {'error': 'x'}), PictureFailure.offline);
      expect(await upload(200, {}), PictureFailure.offline);
      expect(await upload(401, {'error': 'x'}), AuthFailure.expired);
    });
  });

  late _Lessons lessons;
  List<PictureSource> sources(Future<Uint8List?> Function() take) => [
    (label: 'Choose a picture', icon: Icons.image_outlined, take: take),
  ];

  Future<void> show(
    WidgetTester t,
    Widget home, {
    Size size = const Size(1100, 760),
    bool dark = false,
  }) async {
    t.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      RepaintBoundary(
        key: frame,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: Study(dark).theme,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: home,
        ),
      ),
    );
    await t.pump();
  }

  Future<void> load(WidgetTester t) async {
    for (var i = 0; i < 3; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 60)),
      );
      await t.pump(const Duration(milliseconds: 250));
    }
  }

  Future<void> save(WidgetTester t, String name) async {
    if (shots.isEmpty) return;
    await load(t);
    await t.runAsync(() async {
      final drawn =
          frame.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await drawn.toImage();
      final bytes = await image.toByteData(format: .png);
      File('$shots/$name.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(bytes!.buffer.asUint8List());
    });
  }

  group('in a lesson', () {
    Unsent? carried;
    late bool left;
    Future<void> open(
      WidgetTester t, {
      Future<Uint8List?> Function()? take,
      Size size = const Size(1100, 760),
    }) async {
      lessons = _Lessons();
      carried = null;
      left = false;
      await show(
        t,
        LessonSession(
          lessons: lessons,
          provider: 'trial',
          threadId: 'thread',
          pictures: sources(take ?? () async => photo),
          onStarted: (_) async {},
          onLeave: ({required expired, required finished, rejectedDraft}) {
            left = true;
            carried = rejectedDraft;
          },
        ),
        size: size,
      );
      lessons.feed.add([tutor(0, 'Draw the slope and show me.')]);
      await t.pump();
      await t.pump();
    }

    Future<void> add(WidgetTester t) async {
      await t.tap(find.byTooltip('Add a picture'));
      await t.pump();
      await t.tap(find.text('Choose a picture'));
      await t.pump();
      await t.pump();
    }

    /// Shrinking happens outside the test's clock.
    Future<void> prepared(WidgetTester t) async {
      for (var i = 0; i < 100; i++) {
        await load(t);
        if (find.byTooltip('Remove picture').evaluate().isNotEmpty) return;
      }
    }

    Finder send() => find.byTooltip('Send answer');

    testWidgets('a picture alone is an answer', (t) async {
      await open(t);
      await t.tap(send());
      await t.pump();
      expect(lessons.sends, isEmpty);
      await add(t);
      expect(find.byTooltip('Remove picture'), findsOneWidget);
      await t.tap(send());
      await t.pump();
      expect(find.byTooltip('Remove picture'), findsNothing);
      expect(lessons.uploads.single, same(photo));
      expect(lessons.sends, [('', 'picture1')]);
      lessons.feed.add([
        tutor(0, 'Draw the slope and show me.'),
        learner(1, '', picture: '$url?1'),
        tutor(1, 'It rises too fast. Why?'),
      ]);
      await t.pump();
      await t.pump();
      expect(find.byType(LearnerPicture), findsOneWidget);
      expect(find.byType(PictureTile), findsOneWidget);
      await t.enterText(find.byType(TextField), 'Because it is heavy');
      await t.pump();
      await t.tap(send());
      await t.pump();
      expect(lessons.sends.last, ('Because it is heavy', null));
    });

    testWidgets('with another Library text it is another message', (t) async {
      lessons = _Lessons();
      SavedSource text(String id) =>
          (id: id, title: id, characters: 1, addedAt: DateTime(2026));
      late ValueChanged<SavedSource> pick;
      await show(
        t,
        LessonSession(
          lessons: lessons,
          provider: 'trial',
          opening: (text: 'Look', picture: photo, material: text('a')),
          library:
              ({
                required add,
                required back,
                required onExpired,
                required showPage,
                dropped,
              }) {
                pick = add;
                return const SizedBox();
              },
          onStarted: (_) async {},
          onLeave: ({required expired, required finished, rejectedDraft}) {},
        ),
        size: const Size(1100, 760),
      );
      lessons.sendError = PictureFailure.offline;
      final send = find.byTooltip('Send message');
      for (final next in ['a', 'b']) {
        await t.tap(send);
        await t.pump();
        await t.pump();
        await t.tap(send);
        await t.pump();
        await t.pump();
        expect(lessons.uploads, hasLength(next == 'a' ? 1 : 2));
        if (next == 'b') break;
        await t.tap(find.byTooltip('Add a picture or text'));
        await t.pump();
        await t.pump(const Duration(milliseconds: 400));
        await t.tap(find.text('Text from Library'));
        await t.pump();
        await t.pump(const Duration(milliseconds: 600));
        pick(text('b'));
        await t.pump();
        await t.pump(const Duration(milliseconds: 600));
      }
    });

    testWidgets('a lost answer is checked and never uploads twice', (t) async {
      await open(t);
      await add(t);
      await t.enterText(find.byType(TextField), 'Here');
      await t.pump();
      lessons.sendError = AuthFailure.unavailable;
      await t.tap(send());
      await t.pump();
      await t.pump();
      lessons.feed.add([tutor(0, 'Draw the slope and show me.')]);
      await t.pump();
      await t.pump();
      expect(find.textContaining('may still arrive'), findsOneWidget);
      expect(find.byTooltip('Remove picture'), findsOneWidget);
      lessons.sendError = null;
      await t.tap(send());
      await t.pump();
      expect(lessons.uploads, hasLength(1));
      expect(lessons.sends, [('Here', 'picture1'), ('Here', 'picture1')]);
      // The same words without the picture are another message.
      lessons.feed.add([
        tutor(0, 'Draw the slope and show me.'),
        learner(1, 'Here'),
      ]);
      await t.pump();
      expect(
        t.widget<TextField>(find.byType(TextField)).controller!.text,
        'Here',
      );
      lessons.feed.add([
        tutor(0, 'Draw the slope and show me.'),
        learner(1, 'Here'),
        learner(2, 'Here', picture: '$url?1'),
        tutor(2, 'Good.'),
      ]);
      await t.pump();
      await t.pump();
      expect(t.widget<TextField>(find.byType(TextField)).controller!.text, '');
      expect(find.byTooltip('Remove picture'), findsNothing);
    });

    testWidgets('a failed upload sends nothing and keeps the answer', (
      t,
    ) async {
      await open(t);
      await add(t);
      await t.enterText(find.byType(TextField), 'Here');
      await t.pump();
      lessons.uploadError = PictureFailure.offline;
      await t.tap(send());
      await t.pump();
      await t.pump();
      expect(find.text(PictureFailure.offline.message), findsOneWidget);
      expect(find.byTooltip('Remove picture'), findsOneWidget);
      expect(find.text('Here'), findsOneWidget);
      expect(lessons.sends, isEmpty);
      lessons.uploadError = null;
      await t.tap(send());
      await t.pump();
      expect(lessons.sends, [('Here', 'picture2')]);
    });

    testWidgets('a picture the server lost is uploaded again', (t) async {
      await open(t);
      await add(t);
      lessons.sendError = PictureFailure.gone;
      await t.tap(send());
      await t.pump();
      await t.pump();
      expect(find.text(PictureFailure.gone.message), findsOneWidget);
      lessons.sendError = null;
      await t.tap(send());
      await t.pump();
      expect(lessons.sends, [('', 'picture1'), ('', 'picture2')]);
    });

    testWidgets('it can be removed, and a cancelled choice changes nothing', (
      t,
    ) async {
      Uint8List? next = photo;
      await open(t, take: () async => next);
      await add(t);
      next = null;
      await add(t);
      expect(find.byTooltip('Remove picture'), findsOneWidget);
      await t.tap(find.byTooltip('Remove picture'));
      await t.pump();
      expect(find.byTooltip('Remove picture'), findsNothing);
      await t.tap(send());
      await t.pump();
      expect(lessons.sends, isEmpty);
    });

    testWidgets('sending waits for a picture that is being prepared', (
      t,
    ) async {
      final ready = Completer<Uint8List?>();
      await open(t, take: () => ready.future);
      await t.enterText(find.byType(TextField), 'Look');
      await add(t);
      await t.tap(send());
      await t.pump();
      expect(lessons.sends, isEmpty);
      ready.complete(photo);
      await t.pump();
      await t.pump();
      await t.tap(send());
      await t.pump();
      expect(lessons.sends, [('Look', 'picture1')]);
    });

    testWidgets('a file that is no picture says so', (t) async {
      await open(t, take: () async => throw PictureFailure.unreadable);
      await add(t);
      expect(find.text(PictureFailure.unreadable.message), findsOneWidget);
    });

    testWidgets('leaving waits for a picture, and stays when it fails', (
      t,
    ) async {
      await open(t);
      await add(t);
      lessons
        ..uploading = Completer()
        ..uploadError = PictureFailure.offline;
      await t.tap(send());
      await t.pump();
      await t.tap(find.byTooltip('Leave lesson'));
      await t.pump();
      lessons.uploading!.complete();
      await t.pump();
      await t.pump();
      expect(left, isFalse);
      expect(find.text(PictureFailure.offline.message), findsOneWidget);
      expect(find.byTooltip('Remove picture'), findsOneWidget);
      lessons
        ..uploading = Completer()
        ..uploadError = null;
      await t.tap(send());
      await t.pump();
      await t.tap(find.byTooltip('Leave lesson'));
      await t.pump();
      expect(left, isFalse);
      lessons.uploading!.complete();
      await t.pump();
      await t.pump();
      expect(lessons.sends, [('', 'picture2')]);
      expect(left, isTrue);
    });

    testWidgets('a picture from another device settles nothing here', (
      t,
    ) async {
      await open(t);
      await add(t);
      await t.tap(send());
      await t.pump();
      lessons.feed.add([
        tutor(0, 'Draw the slope and show me.'),
        learner(1, '', picture: 'https://example.test/other.jpg'),
        tutor(1, 'I see.'),
      ]);
      await t.pump();
      await t.pump();
      expect(find.byType(PictureTray), findsOneWidget);
      expect(
        t.widget<PictureTray>(find.byType(PictureTray)).draft.held,
        isTrue,
      );
    });

    testWidgets('changed words go with a new upload', (t) async {
      await open(t);
      await add(t);
      await t.enterText(find.byType(TextField), 'Here');
      await t.pump();
      lessons.sendError = AuthFailure.unavailable;
      await t.tap(send());
      await t.pump();
      await t.pump();
      lessons.feed.add([tutor(0, 'Draw the slope and show me.')]);
      await t.pump();
      await t.pump();
      lessons.sendError = null;
      await t.enterText(find.byType(TextField), 'Here it is');
      await t.pump();
      await t.tap(send());
      await t.pump();
      expect(lessons.sends, [('Here', 'picture1'), ('Here it is', 'picture2')]);
    });

    testWidgets('a failed second choice says so and keeps the first', (
      t,
    ) async {
      var broken = false;
      await open(
        t,
        take: () async => broken ? throw PictureFailure.unreadable : photo,
      );
      await add(t);
      broken = true;
      await add(t);
      expect(find.text(PictureFailure.unreadable.message), findsOneWidget);
      expect(find.byTooltip('Remove picture'), findsOneWidget);
    });

    testWidgets('a large picture closes with its lesson', (t) async {
      await open(t);
      lessons.feed.add([
        tutor(0, 'Draw the slope and show me.'),
        learner(1, '', picture: url),
        tutor(1, 'I see.'),
      ]);
      await t.pump();
      await t.pump();
      await t.tap(find.byType(LearnerPicture));
      await t.pump();
      await t.pump();
      expect(find.byTooltip('Close picture'), findsOneWidget);
      await show(t, const Text('Sign in'));
      await t.pump();
      expect(find.byTooltip('Close picture'), findsNothing);
      expect(find.text('Sign in'), findsOneWidget);
    });

    testWidgets('a screenshot can be pasted, and words still paste as words', (
      t,
    ) async {
      String? words;
      final channels = t.binding.defaultBinaryMessenger;
      channels.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        return switch (call.method) {
          'Clipboard.hasStrings' => {'value': words != null},
          'Clipboard.getData' => {'text': words},
          _ => null,
        };
      });
      const board = MethodChannel('pasteboard');
      channels.setMockMethodCallHandler(board, (_) async => photo);
      addTearDown(() {
        channels
          ..setMockMethodCallHandler(SystemChannels.platform, null)
          ..setMockMethodCallHandler(board, null);
      });
      Future<void> paste() async {
        await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await t.sendKeyEvent(LogicalKeyboardKey.keyV);
        await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await t.pump();
        await t.pump();
      }

      await open(t);
      await t.showKeyboard(find.byType(TextField));
      words = 'Some words';
      await paste();
      expect(find.text('Some words'), findsOneWidget);
      expect(find.byType(PictureTile), findsNothing);
      words = null;
      await paste();
      await prepared(t);
      expect(find.byTooltip('Remove picture'), findsOneWidget);
      expect(find.text('Some words'), findsOneWidget);
    }, variant: TargetPlatformVariant.only(TargetPlatform.linux));

    testWidgets('a picture can be dropped, and other files say why not', (
      t,
    ) async {
      await open(t);
      await t.dragOver();
      expect(find.text('Drop a file here'), findsOneWidget);
      await save(t, 'drop-lesson');
      await t.dragOut();
      expect(find.text('Drop a file here'), findsNothing);
      final page = scratch('my page 1.png', notes());
      await t.drop([page, page]);
      await t.pump();
      expect(find.text(PictureFailure.several.message), findsOneWidget);
      await t.drop([
        scratch('essay.docx', [1, 2, 3]),
      ]);
      final refused = find.text(PictureFailure.unusable.message);
      for (var i = 0; i < 20 && refused.evaluate().isEmpty; i++) {
        await load(t);
      }
      expect(refused, findsOneWidget);
      await t.drop([page]);
      await prepared(t);
      expect(find.byTooltip('Remove picture'), findsOneWidget);
      expect(refused, findsNothing);
    });

    testWidgets('a file dropped while an answer is on its way is left out', (
      t,
    ) async {
      await open(t);
      await t.enterText(find.byType(TextField), 'It rises');
      await t.pump();
      await t.tap(send());
      await t.pump();
      await t.pump();
      // The server took it, and its own copy is not back yet.
      expect(lessons.sends, hasLength(1));
      await t.dragOver();
      expect(find.text('Drop a file here'), findsNothing);
      await t.drop([scratch('page.png', notes())]);
      await load(t);
      expect(find.byTooltip('Remove picture'), findsNothing);
    });

    test('a ready picture wins from one that is still being read', () async {
      final slow = Completer<Uint8List?>();
      final draft = PictureDraft(sources: const []);
      final reading = draft.takeFrom(() => slow.future);
      draft.put(photo);
      slow.complete(Uint8List(3));
      await reading;
      expect(draft.bytes, same(photo));
      expect(draft.reading, isFalse);
      draft.dispose();
    });

    testWidgets('a dialog over the lesson keeps a file out', (t) async {
      await open(t);
      showDialog<void>(
        context: t.element(find.byType(LessonStage)),
        builder: (_) => const AlertDialog(title: Text('Wait')),
      );
      await t.pumpAndSettle();
      await t.dragOver();
      expect(find.text('Drop a file here'), findsNothing);
      await t.drop([scratch('page.png', notes())]);
      await load(t);
      expect(find.byTooltip('Remove picture'), findsNothing);
    });

    testWidgets('what the learner drew can be shown', (t) async {
      await open(t);
      expect(find.text('Attach my drawing'), findsNothing);
      await t.drag(find.byType(DeskSurface), const Offset(180, 60));
      await t.pump();
      await t.pump();
      await save(t, 'wide-drawn');
      await t.tap(find.text('Attach my drawing'));
      await prepared(t);
      expect(find.byTooltip('Remove picture'), findsOneWidget);
      expect(find.text('Attach my drawing'), findsNothing);
      await save(t, 'wide-drawing');
      await t.tap(send());
      await t.pump();
      expect(lessons.sends, [('', 'picture1')]);
      final page = img.decodeJpg(lessons.uploads.single)!;
      // Light ink on the dark canvas, with room around it.
      expect(page.getPixel(4, 4).r, lessThan(60));
      expect(page.any((dot) => dot.r > 230), isTrue);
    });

    testWidgets('an empty canvas has nothing to show', (t) async {
      await open(t);
      await t.tap(find.byTooltip('Add a picture'));
      await t.pump();
      await t.tap(find.text('Attach my drawing'));
      await t.pump();
      await t.pump();
      expect(find.text(PictureFailure.blank.message), findsOneWidget);
      await t.drag(find.byType(DeskSurface), const Offset(180, 60));
      await t.pump();
      await t.tap(find.byTooltip('Undo'));
      await t.pump();
      await t.pump();
      expect(find.text('Attach my drawing'), findsNothing);
    });

    testWidgets('a phone marks a new drawing on the picture key', (t) async {
      await open(t, size: const Size(390, 760));
      bool marked() => t.widget<Badge>(find.byType(Badge)).isLabelVisible;
      expect(marked(), isFalse);
      await t.drag(find.byType(DeskSurface), const Offset(100, 60));
      await t.pump();
      await t.pump();
      expect(marked(), isTrue);
      expect(find.text('Attach my drawing'), findsNothing);
      await t.tap(find.byTooltip('Add a picture'));
      await t.pump();
      await save(t, 'phone-drawn');
      await t.tap(find.text('Attach my drawing'));
      await prepared(t);
      expect(marked(), isFalse);
      expect(find.byTooltip('Remove picture'), findsOneWidget);
      await save(t, 'phone-drawing');
    });

    testWidgets('a refused answer takes its picture along', (t) async {
      await open(t);
      await add(t);
      lessons.sendError = LessonRejection.exhausted;
      await t.tap(send());
      await t.pump();
      await t.pump();
      await t.tap(find.text('Choose a connection'));
      await t.pump();
      await t.pump();
      expect(carried?.picture, same(photo));
    });
  });

  group('at Home', () {
    HomeChat? kept;
    Future<void> open(
      WidgetTester t, {
      HomeChat said = nothingSaid,
      Auth? account,
    }) async {
      lessons = _Lessons();
      kept = null;
      final now = DateTime.utc(2026);
      await show(
        t,
        HomeSession(
          lessons: lessons,
          auth: account ?? auth(),
          visit: HomeVisit.fresh('openai', now),
          save: (_) async {},
          now: () => now,
          onLesson: (_) {},
          onExpired: () {},
          manage: () {},
          switchTo: (_) {},
          connections: null,
          onStarted: (_) async {},
          remembered: said,
          remember: (_, chat) => kept = chat,
          pictures: sources(() async => photo),
        ),
      );
      await t.pump();
      await t.pump();
    }

    testWidgets('a review asked for in Memory joins the unsent words', (
      t,
    ) async {
      await open(t, account: auth((_) async => http.Response('', 503)));
      await t.enterText(find.byType(TextField), 'Hello');
      t.widget<HomeStage>(find.byType(HomeStage)).memory!();
      await t.pump();
      t.widget<MemoryStage>(find.byType(MemoryStage)).review!('Help me.');
      await t.pump();
      expect(find.byType(MemoryStage), findsNothing);
      expect(find.text('Hello\nHelp me.'), findsOneWidget);
      expect(lessons.sends, isEmpty);
      await t.pumpAndSettle();
    });

    testWidgets('a dropped text opens the Library with it', (t) async {
      FlutterSecureStorage.setMockInitialValues({
        'flawlezz.session.https://example.test': 'session',
      });
      await open(t, account: auth((_) async => http.Response('', 503)));
      await t.dragOver();
      expect(find.text('Drop a file here'), findsOneWidget);
      await save(t, 'drop-home');
      await t.drop([scratch('soil notes.md', utf8.encode('Clay.'))]);
      await t.pump();
      final library = t.widget<LibraryStage>(find.byType(LibraryStage));
      final file = await t.runAsync(library.dropped!);
      expect((file!.name, file.text), ('soil notes.md', 'Clay.'));
      await t.dragOver();
      expect(find.text('Drop a document here'), findsOneWidget);
      expect(find.text('Drop a file here'), findsNothing);
      await save(t, 'drop-library');
    });

    testWidgets('the clip offers a picture and study material', (t) async {
      await open(t);
      await t.tap(find.byTooltip('Add a picture or text'));
      await t.pump();
      expect(find.text('Text from Library'), findsOneWidget);
      await t.tap(find.text('Choose a picture'));
      await t.pump();
      await t.pump();
      expect(find.byTooltip('Remove picture'), findsOneWidget);
      await t.enterText(find.byType(TextField), 'My notes');
      await t.pump();
      await t.tap(find.text('Send'));
      await t.pump();
      expect(lessons.sends, [('My notes', 'picture1')]);
      lessons.feed.add([
        tutor(0, 'What are you on?'),
        learner(1, 'My notes', picture: '$url?1'),
        tutor(1, 'Slopes, then.'),
      ]);
      await t.pump();
      await t.pump();
      expect(find.byType(LearnerPicture), findsOneWidget);
      expect(find.byTooltip('Remove picture'), findsNothing);
      expect(kept, isNull);
    });

    testWidgets('a picture sent before leaving is not offered again', (
      t,
    ) async {
      await open(
        t,
        said: (
          turns: [],
          draft: 'My notes',
          late: null,
          picture: (
            bytes: photo,
            upload: (name: 'picture1', url: url),
            text: 'My notes',
          ),
        ),
      );
      expect(find.byTooltip('Remove picture'), findsOneWidget);
      lessons.feed.add([
        tutor(0, 'What are you on?'),
        learner(1, 'My notes', picture: url),
        tutor(1, 'Slopes, then.'),
      ]);
      await t.pump();
      await t.pump();
      expect(find.byTooltip('Remove picture'), findsNothing);
      expect(
        t.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty,
      );
    });

    testWidgets('a small phone with a keyboard and large text still fits', (
      t,
    ) async {
      await open(
        t,
        said: (turns: [], draft: 'My notes', picture: held(photo), late: null),
      );
      t.view
        ..physicalSize = const Size(320, 568)
        ..viewInsets = const FakeViewPadding(bottom: 260);
      t.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      await t.pump();
      await t.pump();
      expect(t.takeException(), isNull);
      expect(find.byTooltip('Remove picture').hitTestable(), findsOneWidget);
    });

    testWidgets('a failed upload keeps the reply ready to send', (t) async {
      await open(
        t,
        said: (turns: [], draft: 'My notes', picture: held(photo), late: null),
      );
      lessons.uploadError = PictureFailure.offline;
      await t.tap(find.text('Send'));
      await t.pump();
      await t.pump();
      expect(find.text(PictureFailure.offline.message), findsOneWidget);
      expect(find.text('Reconnect'), findsNothing);
      lessons.uploadError = null;
      await t.tap(find.text('Send'));
      await t.pump();
      expect(lessons.sends, [('My notes', 'picture2')]);
    });
  });

  // Each state for a person to look at, on a wide screen and on a phone.
  for (final (name, size, dark) in [
    ('wide', const Size(1100, 760), false),
    ('dark', const Size(1100, 760), true),
    ('phone', const Size(390, 760), true),
  ]) {
    testWidgets('$name: every place a picture appears lays out', (t) async {
      PaintingBinding.instance.imageCache.clear();
      debugNetworkImageHttpClientProvider = _Pictures.new;
      try {
        final draft = PictureDraft(
          sources: [
            (
              label: 'Take a photo',
              icon: Icons.photo_camera_outlined,
              take: () async => null,
            ),
            ...sources(() async => null),
          ],
          held: held(photo),
        );
        addTearDown(draft.dispose);
        final text = TextEditingController(text: 'This is my sketch');
        addTearDown(text.dispose);
        final exchanges = [
          exchange(0, '', 'Draw how far the ball rolled each second.'),
          exchange(
            1,
            'I think it goes like this',
            'Your line is straight. What would a straight line say about its '
                'speed?',
            url,
          ),
        ];
        Widget lesson({
          CanvasBuilder? canvas,
          bool dropped = false,
          bool writing = false,
        }) => LessonStage(
          payment: 'Free trial',
          title: 'Rolling downhill',
          exchanges: exchanges,
          phase: dropped
              ? LessonPhase.interrupted
              : writing
              ? LessonPhase.writing
              : LessonPhase.ready,
          stop: () {},
          notice: dropped ? 'Reconnecting… You can keep writing.' : null,
          draft: text,
          picture: draft,
          send: () {},
          reconnect: () {},
          leave: () {},
          finish: () {},
          canvas: canvas,
        );
        await show(t, lesson(), size: size, dark: dark);
        await save(t, '$name-lesson');
        await show(t, lesson(dropped: true), size: size, dark: dark);
        await save(t, '$name-dropped');
        await show(t, lesson(), size: size, dark: dark);
        await t.tap(find.text('Notebook'));
        await t.pump();
        await save(t, '$name-notebook');
        await show(t, const SizedBox());
        await show(
          t,
          lesson(
            canvas: (_) => NetworkLesson(
              store: null,
              inLesson: true,
              turn: null,
              diagram: null,
              setup: NetworkSetup.explore,
              leave: () {},
              useResult: null,
            ),
          ),
          size: size,
          dark: dark,
        );
        await save(t, '$name-canvas');
        final board = find.byType(NetworkLesson).evaluate().single.widget;
        await show(
          t,
          lesson(canvas: (_) => board, writing: true),
          size: size,
          dark: dark,
        );
        await save(t, '$name-writing');
        expect(find.byTooltip('Stop'), findsOneWidget);
        await show(
          t,
          lesson(canvas: (_) => board),
          size: size,
          dark: dark,
        );
        if (size.width < 620) {
          await t.tap(find.byType(TextField));
          t.view.viewInsets = FakeViewPadding(
            bottom: 300 * t.view.devicePixelRatio,
          );
          text.text = 'It speeds up\nbecause the line\ngets steeper';
          await t.pump();
          await t.pump();
          await save(t, '$name-keyboard');
          t.view.resetViewInsets();
          text.text = 'This is my sketch';
          FocusManager.instance.primaryFocus?.unfocus();
          await t.pump();
          await t.pump();
        }
        await t.tap(find.byType(LearnerPicture).first);
        await t.pump();
        await t.pump();
        await save(t, '$name-large');
        expect(find.byTooltip('Close picture'), findsOneWidget);
        await t.sendKeyEvent(LogicalKeyboardKey.escape);
        await t.pump();
        await t.pump();
        expect(find.byTooltip('Close picture'), findsNothing);
        await show(t, const SizedBox());
        await show(
          t,
          Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(20),
              child: LessonWrap(
                exchanges: exchanges,
                finishing: Finishing.idle,
                finish: () {},
                keepGoing: () {},
              ),
            ),
          ),
          size: size,
          dark: dark,
        );
        expect(find.byType(LearnerPicture), findsOneWidget);
        await save(t, '$name-wrap');
        await show(
          t,
          HomeStage(
            payment: 'Free trial',
            turns: [
              tutor(0, 'What are you working on?'),
              learner(1, 'These are my notes', picture: url),
              tutor(1, 'You have the slope down. The units are missing.'),
            ],
            draft: text,
            picture: draft,
            proposal: null,
            notice: 'Reconnecting… You can keep writing.',
            retry: () {},
            manual: () {},
            send: null,
            start: null,
            connections: () {},
            library: () {},
          ),
          size: size,
          dark: dark,
        );
        await t.pump(const Duration(seconds: 1));
        await save(t, '$name-home');
        await t.tap(find.byTooltip('Add a picture or text'));
        await t.pump();
        await save(t, '$name-menu');
      } finally {
        debugNetworkImageHttpClientProvider = null;
      }
    });
  }
}
