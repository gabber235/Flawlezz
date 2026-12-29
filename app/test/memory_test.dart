import 'dart:async';
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:learner/auth.dart';
import 'package:learner/memory.dart';
import 'package:learner_ui/memory.dart';
import 'package:learner_ui/memory_ideas.dart';
import 'package:learner_ui/memory_paper.dart';
import 'package:learner_ui/study.dart';
import 'package:material_ui/material_ui.dart';

final now = DateTime(2026, 12, 22, 14);

class Backend {
  late final auth = Auth(
    MockClient(handle),
    site: Uri.https('example.test'),
    deployment: Uri.https('api.example.test'),
  );
  final notes = <String, String>{
    'studies': 'Second year of computer networks',
    'teaching: pace': 'Numbers first, the definition after',
  };
  Map<String, Object?> profile = {
    'goal': 'Pass the networks exam',
    'examDate': '2027-01-22',
    'helpers': true,
  };
  List<Object?> ideas = [
    {
      'name': 'slow start',
      'strength': .97,
      'due': now.add(const Duration(days: 5)).millisecondsSinceEpoch,
    },
    {
      'name': 'router state',
      'strength': .82,
      'due': now.subtract(const Duration(days: 1)).millisecondsSinceEpoch,
    },
  ];
  final writes = <List<Object>>[];
  bool offline = false, expired = false;

  /// Applies the next write, then loses its response.
  bool lost = false;
  Completer<void>? hold;

  Future<http.Response> handle(http.Request request) async {
    if (request.url.host == 'example.test') {
      expect(request.url.path, '/api/auth/convex/token');
      return expired
          ? http.Response('{}', 401)
          : http.Response('{"token":"jwt"}', 200);
    }
    expect(request.headers['Authorization'], 'Bearer jwt');
    final body = jsonDecode(request.body) as Map<String, dynamic>;
    final path = body['path'] as String;
    final args = body['args'] as Map<String, dynamic>;
    http.Response success(Object? value) => http.Response.bytes(
      utf8.encode(jsonEncode({'status': 'success', 'value': value})),
      200,
    );
    if (offline) return http.Response('private details', 503);
    if (request.url.path == '/api/query') {
      expect(args, isEmpty);
      return success(switch (path) {
        'notes:list' => [
          for (final MapEntry(:key, :value) in notes.entries)
            {'key': key, 'text': value},
        ],
        'profile:get' => profile,
        'ideas:list' => ideas,
        _ => fail('Unexpected query $path'),
      });
    }
    expect(request.url.path, '/api/mutation');
    await hold?.future;
    writes.add([path, args]);
    switch (path) {
      case 'notes:save':
        notes[args['key']] = args['text'];
      case 'notes:remove':
        notes.remove(args['key']);
      case 'profile:set':
        for (final MapEntry(:key, :value) in args.entries) {
          profile[key] = value == '' ? null : value;
        }
      case 'profile:setHelpers':
        profile['helpers'] = args['on'];
      default:
        fail('Unexpected mutation $path');
    }
    if (lost) {
      lost = false;
      return http.Response('private details', 503);
    }
    return success(null);
  }
}

void main() {
  late Backend backend;
  late int exits, expirations;
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({
      'flawlezz.session.https://example.test': 'session',
    });
    backend = Backend();
    exits = expirations = 0;
  });

  Future<void> show(
    WidgetTester t, {
    Size size = const Size(1280, 900),
    double text = 1,
    bool still = true,
    Brightness brightness = Brightness.light,
  }) async {
    t.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: Study(brightness == Brightness.dark).theme,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(text),
            disableAnimations: still,
          ),
          child: child!,
        ),
        home: MemoryScreen(
          auth: backend.auth,
          now: () => now,
          back: () => exits++,
          onExpired: () => expirations++,
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, Finder target) async {
    await t.ensureVisible(target);
    await t.pumpAndSettle();
    await t.tap(target);
    await t.pumpAndSettle();
  }

  testWidgets('shows notes, goal, exam date and ideas by due date', (t) async {
    await show(t);
    expect(find.text('Pass the networks exam'), findsOneWidget);
    expect(find.text('January 2027'), findsOneWidget);
    expect(find.text('in 31 days'), findsOneWidget);
    expect(find.text('Second year of computer networks'), findsOneWidget);
    expect(find.text('How you want to be taught'), findsOneWidget);
    // The teaching prefix is the tutor's bookkeeping.
    expect(find.text('Pace'), findsOneWidget);
    expect(
      find.text('About 82% chance that you recall this now. Due now.'),
      findsOneWidget,
    );
    await tap(t, find.widgetWithText(TextButton, 'slow start'));
    expect(
      find.text('About 97% chance that you recall this now. Due in 5 days.'),
      findsOneWidget,
    );
  });

  testWidgets('a note is edited under its own key', (t) async {
    await show(t);
    await tap(t, find.byTooltip('Edit Pace'));
    await t.enterText(find.byType(TextField), '  Definition first  ');
    await t.pump();
    await tap(t, find.text('Save note'));
    expect(backend.writes.single, [
      'notes:save',
      {'key': 'teaching: pace', 'text': 'Definition first'},
    ]);
    expect(find.text('Definition first'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('an empty or too long note stays in the editor', (t) async {
    await show(t);
    await tap(t, find.byTooltip('Edit Studies'));
    await t.enterText(find.byType(TextField), '   ');
    await tap(t, find.text('Save note'));
    expect(find.textContaining('Write something here.'), findsOneWidget);
    // The server counts UTF-16 units: this is 501 characters on screen.
    await t.enterText(find.byType(TextField), '🙂' * 501);
    await tap(t, find.text('Save note'));
    expect(
      find.text('Use at most 1000 characters. This has 1002.'),
      findsOneWidget,
    );
    expect(backend.writes, isEmpty);
  });

  testWidgets('a note is deleted only after confirmation', (t) async {
    await show(t, still: false);
    await tap(t, find.byTooltip('Delete Studies'));
    await tap(t, find.text('Keep note'));
    expect(backend.writes, isEmpty);
    await tap(t, find.byTooltip('Delete Studies'));
    await t.tap(find.text('Delete note'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    expect(find.byType(NoteDeparture), findsOneWidget);
    await t.pumpAndSettle();
    expect(backend.writes.single, [
      'notes:remove',
      {'key': 'studies'},
    ]);
    expect(find.text('Second year of computer networks'), findsNothing);
    expect(find.text('Pace'), findsOneWidget);
  });

  testWidgets('a lost response keeps the draft and can be sent again', (
    t,
  ) async {
    await show(t);
    await tap(t, find.byTooltip('Edit Studies'));
    await t.enterText(find.byType(TextField), 'Third year');
    backend.lost = true;
    await tap(t, find.text('Save note'));
    expect(find.text(AuthFailure.unavailable.message), findsOneWidget);
    expect(find.textContaining('private details'), findsNothing);
    expect(
      t.widget<TextField>(find.byType(TextField)).controller!.text,
      'Third year',
    );
    await tap(t, find.text('Save note'));
    expect(backend.writes, hasLength(2));
    expect(backend.notes['studies'], 'Third year');
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('unsaved words block leaving until saved or discarded', (
    t,
  ) async {
    await show(t);
    await tap(t, find.text('Change goal'));
    await t.enterText(find.byType(TextField), 'Another goal');
    await t.pump();
    await tap(t, find.text('Home'));
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    await tap(t, find.byTooltip('Edit Studies'));
    expect(exits, 0);
    expect(find.text('Another goal'), findsOneWidget);
    expect(find.text('Save this change or discard it first.'), findsOneWidget);
    await tap(t, find.text('Discard'));
    expect(find.text('Pass the networks exam'), findsOneWidget);
    await tap(t, find.text('Home'));
    expect(exits, 1);
    expect(backend.writes, isEmpty);
  });

  testWidgets('goal and exam date are set and cleared', (t) async {
    await show(t);
    await tap(t, find.text('Change goal'));
    await t.enterText(find.byType(TextField), '');
    await tap(t, find.text('Save goal'));
    expect(find.text('No goal yet'), findsOneWidget);
    await tap(t, find.byType(CalendarLeaf));
    await tap(t, find.text('28'));
    await tap(t, find.text('Save exam date'));
    expect(find.text('in 37 days'), findsOneWidget);
    await tap(t, find.byType(CalendarLeaf));
    await tap(t, find.text('Remove exam date'));
    expect(find.text('Add a date'), findsOneWidget);
    expect(backend.writes, [
      [
        'profile:set',
        {'goal': ''},
      ],
      [
        'profile:set',
        {'examDate': '2027-01-28'},
      ],
      [
        'profile:set',
        {'examDate': ''},
      ],
    ]);
  });

  testWidgets('a date that does not exist can be replaced', (t) async {
    backend.profile['examDate'] = '2027-02-30';
    await show(t);
    expect(find.text('2027-02-30 is not a real date'), findsOneWidget);
    await tap(t, find.byType(CalendarLeaf));
    await tap(t, find.text('23'));
    await tap(t, find.text('Save exam date'));
    expect(backend.profile['examDate'], '2026-12-23');
    expect(find.text('tomorrow'), findsOneWidget);
  });

  testWidgets('the helpers switch only moves for good once saved', (t) async {
    await show(t);
    bool on() => t.widget<SwitchListTile>(find.byType(SwitchListTile)).value;
    backend.offline = true;
    await tap(t, find.byType(SwitchListTile));
    expect(on(), isTrue);
    expect(find.text(AuthFailure.unavailable.message), findsOneWidget);
    backend.offline = false;
    await tap(t, find.byType(SwitchListTile));
    expect(on(), isFalse);
    expect(find.text(AuthFailure.unavailable.message), findsNothing);
    expect(backend.writes.single, [
      'profile:setHelpers',
      {'on': false},
    ]);
  });

  testWidgets('a failed load says so without details and retries', (t) async {
    backend.offline = true;
    await show(t);
    expect(find.text(AuthFailure.unavailable.message), findsOneWidget);
    expect(find.textContaining('private details'), findsNothing);
    backend.offline = false;
    await tap(t, find.text('Try again'));
    expect(find.text('Pass the networks exam'), findsOneWidget);
  });

  testWidgets('malformed data is not shown as an empty memory', (t) async {
    backend.ideas = [
      {'name': 'slow start', 'strength': null, 'due': 0},
    ];
    await show(t);
    expect(find.text(AuthFailure.unavailable.message), findsOneWidget);
    expect(find.textContaining('No notes yet'), findsNothing);
  });

  testWidgets('an expired session clears the screen and reports once', (
    t,
  ) async {
    await show(t);
    await tap(t, find.byTooltip('Edit Studies'));
    await t.enterText(find.byType(TextField), 'Something private');
    backend.expired = true;
    await t.tap(find.text('Save note'));
    // The parent has not replaced the screen yet, and nothing may remain.
    await t.pump(const Duration(milliseconds: 50));
    expect(expirations, 1);
    for (final text in [
      'Something private',
      'Pass the networks exam',
      'Second year of computer networks',
      'slow start',
    ]) {
      expect(find.textContaining(text), findsNothing);
    }
    expect(await backend.auth.storage.readAll(), isEmpty);
  });

  testWidgets('one change at a time, and none reports after leaving', (
    t,
  ) async {
    await show(t);
    backend.hold = Completer();
    await tap(t, find.byTooltip('Delete Studies'));
    await t.tap(find.text('Delete note'));
    await t.pump();
    expect(find.text('Deleting…'), findsOneWidget);
    await t.tap(find.byTooltip('Edit Pace'));
    final home = find.ancestor(
      of: find.text('Home'),
      matching: find.bySubtype<TextButton>(),
    );
    expect(t.widget<TextButton>(home).onPressed, isNull);
    await t.binding.handlePopRoute();
    await t.pump();
    expect(find.byType(TextField), findsNothing);
    expect(exits, 0);
    await t.pumpWidget(const SizedBox());
    backend.expired = true;
    backend.hold!.complete();
    await t.pumpAndSettle();
    expect(expirations, 0);
    expect(backend.writes, hasLength(1));
  });

  testWidgets('empty memory says how it fills', (t) async {
    backend
      ..notes.clear()
      ..ideas = []
      ..profile = {'goal': null, 'examDate': null, 'helpers': true};
    await show(t);
    expect(find.textContaining('No notes yet'), findsOneWidget);
    expect(find.textContaining('Answer questions in a lesson'), findsOneWidget);
    expect(find.text('Add a goal'), findsOneWidget);
    expect(find.byType(IdeaFlock), findsNothing);
  });

  // Overflow fails a widget test by itself.
  for (final (name, size, text) in [
    ('phone', const Size(360, 740), 1.0),
    ('phone, large text', const Size(320, 640), 2.0),
    ('phone sideways, large text', const Size(740, 340), 1.6),
    ('desktop, large text', const Size(1280, 900), 2.0),
  ]) {
    testWidgets('fits a $name', (t) async {
      backend.notes['a very long name for a note that has to wrap'] =
          'Words ' * 80;
      backend.ideas = [
        for (var i = 0; i < 40; i++)
          {
            'name': 'idea $i about congestion windows in long networks',
            'strength': 1 - i / 60,
            'due': now.add(Duration(days: i * 3)).millisecondsSinceEpoch,
          },
      ];
      await show(t, size: size, text: text, brightness: Brightness.dark);
      await tap(t, find.text('Show all 40 ideas'));
      await tap(t, find.byType(CalendarLeaf));
      expect(find.text('Save exam date'), findsOneWidget);
      await tap(t, find.byTooltip('Delete Studies'));
      expect(find.text('Delete this note?'), findsOneWidget);
      await tap(t, find.byTooltip('Edit Pace'));
      expect(find.text('Save note'), findsOneWidget);
      await tap(t, find.text('Change goal'));
      expect(find.text('Save goal'), findsOneWidget);
    });
  }

  test('days are counted by the calendar', () {
    expect(daysBetween(DateTime(2026, 3, 28, 23), DateTime(2026, 3, 30, 1)), 2);
    expect(calendarDay('2027-02-29'), isNull);
    expect(calendarDay('2028-02-29'), DateTime(2028, 2, 29));
    expect(calendarDay('next week'), isNull);
  });
}
