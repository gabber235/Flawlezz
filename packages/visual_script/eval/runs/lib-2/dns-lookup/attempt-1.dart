import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'DNS lookup',
  steps: ['Ask resolver', 'Ask root', 'Ask .com server', 'Ask name server', 'Address returns'],
  look: 'city',
);

Scene frame(Frame f) {
  final caption = [
    'The browser asks a resolver to look up the site name.',
    'The resolver asks a root server where to find .com.',
    'The root server refers the resolver to the .com server.',
    'The .com server refers the resolver to the name server for the site.',
    'The name server returns the address, and the resolver passes it back.',
  ][f.step];
  String hi(int i) => f.step == i ? 'accent' : 'main';
  String lt(int i) => f.step == i ? 'accent' : 'muted';
  final q = [
    Token('q', 'browser', 'resolver', label: 'name', tone: 'accent'),
    Token('q', 'resolver', 'root', label: 'query', tone: 'accent'),
    Token('q', 'resolver', 'com', label: 'query', tone: 'accent'),
    Token('q', 'resolver', 'ns', label: 'query', tone: 'accent'),
    Token('q', 'resolver', 'browser', label: 'IP', tone: 'good'),
  ][f.step];
  final edge = f.step == 0 || f.step == 4 ? 'accent' : 'muted';
  return Scene(
    caption: caption,
    parts: [
      Diagram(
        things: [
          Prop('browser', 'laptop', label: 'Browser', at: P(0, 2), size: 1.4, tone: edge == 'accent' ? 'accent' : 'main'),
          Prop('resolver', 'server', label: 'Resolver', at: P(2.4, 2), size: 1.8, tone: edge == 'accent' ? 'accent' : 'main'),
          Prop('root', 'globe', label: 'Root server', at: P(4.8, 0.2), tone: hi(1)),
          Prop('com', 'server', label: '.com server', at: P(4.8, 2), tone: hi(2)),
          Prop('ns', 'server', label: 'Site name server', at: P(4.8, 3.8), tone: hi(3)),
        ],
        links: [
          Link('browser', 'resolver', style: 'both', tone: edge),
          Link('resolver', 'root', tone: lt(1)),
          Link('resolver', 'com', tone: lt(2)),
          Link('resolver', 'ns', tone: lt(3)),
        ],
        tokens: [q],
      ),
    ],
    values: [Value('Servers asked', [0, 1, 2, 3, 3][f.step])],
  );
}