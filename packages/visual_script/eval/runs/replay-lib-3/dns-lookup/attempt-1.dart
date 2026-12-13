import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'A DNS lookup',
  steps: [
    'Ask resolver',
    'Ask root server',
    'Root replies',
    'Ask .com server',
    '.com replies',
    'Ask name server',
    'Address returns',
  ],
  look: 'city',
);

Scene frame(Frame f) {
  final s = f.step;
  String on(List<int> steps, String tone) => steps.contains(s) ? tone : 'main';
  String link(List<int> steps) => steps.contains(s) ? 'accent' : 'muted';

  return Scene(
    caption: [
      'The browser asks the resolver where example.com is.',
      'The resolver does not know it, so it asks a root server.',
      'The root server does not know the site but points to the .com servers.',
      'The resolver asks the .com server.',
      'The .com server points to the name server for example.com.',
      'The resolver asks that name server for the address.',
      'The name server returns the address, and the resolver passes it to the browser.',
    ][s],
    parts: [
      Diagram(
        things: [
          Prop('b', 'laptop', label: 'Browser', at: P(0, 2), size: 1.4, tone: on([0, 6], 'accent')),
          Prop('r', 'server', label: 'Resolver', at: P(2, 2), size: 1.4, tone: 'main'),
          Prop('root', 'server', label: 'Root server', at: P(4.5, 0), tone: on([1, 2], 'accent')),
          Prop('com', 'server', label: '.com server', at: P(4.5, 2), tone: on([3, 4], 'accent')),
          Prop('ns', 'server', label: 'Name server', at: P(4.5, 4), tone: on([5, 6], 'accent')),
        ],
        links: [
          Link('b', 'r', style: 'both', tone: link([0, 6])),
          Link('r', 'root', style: 'both', tone: link([1, 2])),
          Link('r', 'com', style: 'both', tone: link([3, 4])),
          Link('r', 'ns', style: 'both', tone: link([5, 6])),
        ],
        tokens: [
          if (s == 0) Token('q', 'b', 'r', label: 'where?', tone: 'accent'),
          if (s == 1) Token('q', 'r', 'root', label: 'where?', tone: 'accent'),
          if (s == 2) Token('a', 'root', 'r', label: 'use .com', tone: 'good'),
          if (s == 3) Token('q', 'r', 'com', label: 'where?', tone: 'accent'),
          if (s == 4) Token('a', 'com', 'r', label: 'use ns', tone: 'good'),
          if (s == 5) Token('q', 'r', 'ns', label: 'where?', tone: 'accent'),
          if (s == 6) Token('a', 'ns', 'r', label: 'address', tone: 'good'),
          if (s == 6) Token('a2', 'r', 'b', label: 'address', tone: 'good'),
        ],
      ),
    ],
    values: [Value('Servers asked', [0, 1, 1, 2, 2, 3, 3][s])],
  );
}