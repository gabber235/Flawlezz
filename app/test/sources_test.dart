import 'package:flutter_test/flutter_test.dart';
import 'package:learner_ui/lesson_page.dart';
import 'package:learner_ui/sources.dart';
import 'package:learner_ui/study.dart';
import 'package:learner_ui/tutor_reply.dart';
import 'package:learner_ui/voice_text.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const scale = '[Major scale](https://en.wikipedia.org/wiki/Major_scale)';
  const example =
      'Compare $scale with [Minor](https://en.wikipedia.org/wiki/Minor_(music)).';
  test('citations keep their names in speech and deduplicate by address', () {
    expect(spokenText(r'$90^{\circ}$'), '90°');
    expect(spokenReply(example), 'Compare Major scale with Minor.');
    expect(spokenText(example), 'Compare Major scale with Minor.');
    final result = SourcedText('$example $scale');
    expect(result.links.length, 2);
    expect(result.links.keys.last.path, '/wiki/Minor_(music)');
    expect(SourcedText(scale, streaming: true).links, isEmpty);
    expect(
      SourcedText('See [Scale](https://en.wiki', streaming: true).text,
      'See Scale',
    );
  });

  test('pages anywhere on the web can be cited', () {
    for (final url in [
      'https://www.example.com/',
      'https://news.example.co.uk/a/b/?id=3&lang=nl',
      'https://www.youtube.com/watch?v=abc_123',
      'https://doi.org/10.1000/a%28b%29',
    ]) {
      final result = SourcedText('See [this page]($url).');
      expect(result.text, 'See this page.');
      expect(result.links.keys.single.toString(), url);
    }
  });

  test('a citation shows the real host, whatever its title claims', () {
    final result = SourcedText(
      '[en.wikipedia.org](https://en.wikipedia.org.evil.test/wiki/Foo)',
    );
    expect(result.links.keys.single.host, 'en.wikipedia.org.evil.test');
  });

  test('unsafe addresses stay inert', () {
    for (final url in [
      'file:///tmp/x',
      'https://en.wikipedia.org@example.com/wiki/Foo',
      'https://en.wikipedia.org:8443/wiki/Foo',
      'http://example.com/',
      'https://127.0.0.1/',
      'https://localhost/a',
      'https://[::1]/',
    ]) {
      final result = SourcedText('[See here]($url)');
      expect(result.links, isEmpty);
      expect(result.text, contains(url));
    }
  });

  for (final home in [true, false]) {
    testWidgets(
      'source buttons in ${home ? "Home" : "lesson"} at narrow widths',
      (t) async {
        await t.pumpWidget(
          MaterialApp(
            theme: const Study(true).theme,
            home: Scaffold(
              body: SizedBox(
                width: 240,
                child: home
                    ? const TutorReply(
                        text: example,
                        streaming: false,
                        latest: false,
                        send: null,
                      )
                    : const TutorText(
                        example,
                        complete: true,
                        size: 18,
                        question: 25,
                      ),
              ),
            ),
          ),
        );
        await t.pump();
        expect(find.byIcon(Icons.open_in_new_rounded), findsNWidgets(2));
        expect(find.text('Major scale · en.wikipedia.org'), findsOneWidget);
        expect(t.takeException(), isNull);
      },
    );
  }
}
