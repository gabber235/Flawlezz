import '../engine.dart';
import 'desk.dart';

/// How an attempt reached the tutor. It decides what may be said about it.
enum Evidence {
  /// Written down by the learner after speaking.
  transcript,

  /// A recording the tutor can work from.
  audio;

  static Evidence named(String name) => name == audio.name ? audio : transcript;
}

/// Words compared without case or punctuation.
List<String> wordsIn(String text) => [
  for (final match in RegExp(
    r"[\p{L}\p{N}'’]+",
    unicode: true,
  ).allMatches(text.toLowerCase()))
    match[0]!,
];

/// Which words of [target] went unsaid in [said], and what was said besides.
/// Extra words are often false starts, so they are kept, never cleaned up.
({List<String> missing, List<String> extra}) compareWords(
  String target,
  String said,
) {
  final a = wordsIn(target), b = wordsIn(said);
  final common = [
    for (var i = 0; i <= a.length; i++) List.filled(b.length + 1, 0),
  ];
  for (var i = a.length - 1; i >= 0; i--) {
    for (var j = b.length - 1; j >= 0; j--) {
      common[i][j] = a[i] == b[j]
          ? common[i + 1][j + 1] + 1
          : common[i + 1][j] > common[i][j + 1]
          ? common[i + 1][j]
          : common[i][j + 1];
    }
  }
  final missing = <String>[], extra = <String>[];
  var i = 0, j = 0;
  while (i < a.length || j < b.length) {
    if (i < a.length && j < b.length && a[i] == b[j]) {
      i++;
      j++;
    } else if (j == b.length ||
        (i < a.length && common[i + 1][j] >= common[i][j + 1])) {
      missing.add(a[i++]);
    } else {
      extra.add(b[j++]);
    }
  }
  return (missing: missing, extra: extra);
}

final Definitions sentenceDefinitions = {
  'passage@1': {},
  'draft@1': {},
  'recall@1': {},

  // A remark belongs to the words it quotes. It follows them through edits
  // and says so when they are gone.
  'remark@1': {
    'start': (read) {
      final at = need<String>(
        read('on'),
        'There is no text here.',
      ).indexOf(need<String>(read('quote'), 'Nothing is quoted.'));
      if (at < 0) throw const Problem('Those words are no longer there.');
      return at;
    },
  },

  // An attempt is compared with the sentence as it was when it was said.
  'attempt@1': {
    'missing': (read) =>
        compareWords('${read('sentence')}', '${read('said')}').missing,
    'extra': (read) =>
        compareWords('${read('sentence')}', '${read('said')}').extra,
    'length': (read) => read('evidence') == Evidence.audio.name
        ? read('seconds')
        : throw const Problem('Nothing was recorded, so its length is unknown'),
    'sound': (read) {
      if (read('evidence') != Evidence.audio.name) {
        throw const Problem('Written words don’t show how it sounded.');
      }
      final heard = '${read('heard')}';
      return heard.isEmpty
          ? throw const Problem('Nobody has listened to this recording yet.')
          : heard;
    },
  },
};

/// A made-up observation of a recording, so the audio path can be tried
/// without a microphone. The screen says that nothing was recorded.
const exampleRecording = (
  said: 'Ayer… voy, fui al mercado con mi hermana.',
  seconds: 4.2,
  heard: '“Fui” had two beats, “fu-í”.',
);

class SentenceLesson {
  SentenceLesson()
    : desk = LessonDesk(sentenceDefinitions, {
        'sentence': Part('passage@1', {'text': first}),
      });

  static const first = 'Ayer voy al mercado con mi hermana.';

  final LessonDesk desk;

  /// The sentence as committed. While typing, [LessonDesk.text] has the draft.
  String get sentence => desk.text('sentence', 'text');

  /// The earliest version the learner replaced.
  String? get _firstDraft => desk.session.parts.entries
      .where((part) => part.value.kind == 'draft@1')
      .firstOrNull
      ?.key;

  bool get changed => _firstDraft != null;

  /// What the sentence said before the typing in progress.
  String? _before;

  static Part _passage(String text) => Part('passage@1', {'text': text});

  /// Shows typing as a gesture, so no tutor action lands mid-word.
  void type(String text) {
    if (!desk.session.dragging) _before = sentence;
    desk
      ..beginGesture()
      ..preview({'sentence': _passage(text)});
  }

  /// Keeps the typed version together with the one it replaced.
  void keepVersion(String text) {
    if (!desk.session.dragging) return;
    final next = text.trim();
    if (next.isEmpty || next == _before) return discardTyping();
    if (!desk.floorHeld && !desk.busy && desk.said.isNotEmpty) {
      desk.returnToWork();
    }
    desk
      ..preview({
        'sentence': _passage(next),
        desk.fresh('draft'): Part('draft@1', {'text': _before}),
      })
      ..endGesture();
  }

  void discardTyping() => desk.endGesture(cancel: true);

  ({int start, int end})? get remark =>
      switch (desk.session.read('remark', 'start')) {
        final int start => (
          start: start,
          end: start + desk.text('remark', 'quote').length,
        ),
        _ => null,
      };

  void askAboutTense() {
    final match = RegExp('ayer', caseSensitive: false).firstMatch(sentence);
    desk.ask('Give me a hint', [
      TutorStep(
        words: match == null
            ? 'When was this visit? Which word tells your listener?'
            : 'Start with “${match[0]}”. Which word has to agree with it?',
        patch: {
          if (match != null)
            'remark': Part('remark@1', {
              'on': const Ref('sentence', 'text'),
              'quote': match[0],
            }),
        },
        claims: {const Ref('sentence', 'text')},
      ),
    ]);
  }

  // Recognise the target phrase, without grading an arbitrary sentence.
  String? get visitForm {
    final words = wordsIn(sentence);
    if (!words.contains('ayer')) return null;
    final verbs = words.where(const {'voy', 'vamos', 'fui', 'fuimos'}.contains);
    if (verbs.length != 1) return null;
    final verb = verbs.single;
    final at = words.indexOf(verb);
    if (at + 2 >= words.length ||
        words[at + 1] != 'al' ||
        words[at + 2] != 'mercado') {
      return null;
    }
    return verb;
  }

  String? _checkedVersion;
  bool get checked =>
      _checkedVersion == sentence &&
      desk.asked == 'Check my version' &&
      !desk.busy &&
      desk.said.isNotEmpty &&
      !desk.session.dragging;

  void askAboutVersion({bool plural = false}) {
    final verb = visitForm;
    final hasTime = wordsIn(sentence).contains('ayer');
    _checkedVersion = sentence;
    desk.ask('Check my version', [
      TutorStep(
        words: switch (verb) {
          'fui' when plural =>
            '“Fui” still means “I went”. Who else came along?',
          'fui' => '“Fui al mercado” puts the trip in the past.',
          'fuimos' => '“Fuimos” tells us you went together.',
          'voy' || 'vamos' =>
            '“Ayer” means yesterday. Does “$verb” put the trip in the past?',
          _ when !hasTime => 'What word would tell us it happened yesterday?',
          _ => 'Which form of “ir” would you put before “al mercado”?',
        },
        claims: {const Ref('sentence', 'text')},
      ),
      if (verb == 'fui' && !plural || verb == 'fuimos')
        TutorStep(
          words: verb == 'fui'
              ? 'Now “ayer” and the verb agree. Try saying it aloud, or tell the story as a pair.'
              : '“Fui” was one person. With “fuimos”, the verb alone tells us it was “we”.',
          claims: {const Ref('sentence', 'text')},
        ),
    ]);
  }

  /// A silent change, so it can arrive while the learner keeps the floor.
  void recallFirst() => desk.ask('Show my first version', [
    TutorStep(
      patch: {
        'recall': Part('recall@1', {
          'text': Ref(_firstDraft ?? 'sentence', 'text'),
        }),
      },
    ),
  ]);

  void startAttempt() => desk.holdFloor();

  /// Hands the turn over. Only this lets the tutor use the attempt.
  void handOver(String said, Evidence evidence) {
    final recorded = evidence == Evidence.audio;
    desk.edit({
      'attempt': Part('attempt@1', {
        'evidence': evidence.name,
        'said': said.trim(),
        'sentence': sentence,
        if (recorded) ...{
          'seconds': Quantity(exampleRecording.seconds, 's'),
          'heard': exampleRecording.heard,
        },
      }),
    }, undoable: false);
    _reply();
    desk.releaseFloor();
  }

  /// Takes the turn back to go on speaking, stopping any reply.
  String takeBack() {
    desk
      ..interrupt()
      ..holdFloor();
    return desk.text('attempt', 'said');
  }

  List<String> _list(String name) => switch (desk.read('attempt', name)) {
    final List words => words.cast<String>(),
    _ => const [],
  };

  void _reply() {
    final missing = _list('missing'), extra = _list('extra');
    String quoted(List<String> words) => words.map((w) => '“$w”').join(', ');
    final spoken = wordsIn(desk.text('attempt', 'said'));
    final corrected =
        extra.contains('voy') &&
        spoken.lastIndexOf('fui') > spoken.indexOf('voy');
    final sound = desk.read('attempt', 'sound');
    final past = spoken.contains('fui') || spoken.contains('fuimos');
    final words = {
      const Ref('attempt', 'missing'),
      const Ref('attempt', 'extra'),
      const Ref('attempt', 'said'),
    };
    desk.ask('Here’s my attempt.', [
      TutorStep(
        words: switch (null) {
          _ when corrected =>
            'You started with “voy” and changed it to “fui” yourself.',
          _ when missing.isNotEmpty =>
            'Your sentence also has ${quoted(missing)}, and I don’t see that '
                'in what you said.',
          _ when extra.isNotEmpty =>
            'Every word of your sentence is there. You also said '
                '${quoted(extra)}.',
          _ => 'You said every word of your sentence, in order.',
        },
        claims: words,
      ),
      TutorStep(
        words: sound is Problem
            ? 'I can’t judge how it sounded from writing.'
            : 'In the example recording: $sound Try it as one: the “u” '
                  'glides straight into a strong “i”.',
        claims: {
          const Ref('attempt', 'evidence'),
          const Ref('attempt', 'said'),
        },
      ),
      TutorStep(
        words: past
            ? 'Your sister bought something there. How would you say that?'
            : 'When does your verb put the visit?',
        claims: words,
      ),
    ]);
  }
}
