import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'DNS lookup',
  steps: [
    'Ask the resolver',
    'Resolver asks the root',
    'Root replies with .com',
    'Resolver asks .com',
    '.com replies with site server',
    'Resolver asks site server',
    'Address returns to browser',
  ],
  look: 'city',
);

Scene frame(Frame f) {
  final s = f.step;
  const captions = [
    'The browser asks the resolver for the address of the site.',
    'The resolver does not know the answer, so it asks a root server.',
    'The root server does not hold the address. It points to the .com servers.',
    'The resolver asks the .com server where the site is kept.',
    'The .com server replies with the site\'s own name server.',
    'The resolver asks the site\'s name server for the address.',
    'The name server returns the address, and the resolver passes it back to the browser.',
  ];
  const from = ['browser', 'res', 'root', 'res', 'com', 'res', 'ns'];
  const to = ['res', 'root', 'res', 'com', 'res', 'ns', 'browser'];
  const labels = ['name?', 'ask', '.com', 'ask', 'NS', 'ask', 'IP'];
  const asked = [0, 1, 1, 2, 2, 3, 3];

  return Scene(
    caption: captions[s],
    parts: [
      Diagram(
        things: [
          Prop('browser', 'laptop', label: 'Browser', at: P(0, 2), size: 1.4,
              tone: s == 0 || s == 6 ? 'accent' : 'main'),
          Prop('res', 'server', label: 'Resolver', at: P(2, 2), size: 1.4,
              tone: s == 0 || s == 1 || s == 3 || s == 5 ? 'accent' : 'main'),
          Prop('root', 'server', label: 'Root server', at: P(4, 0),
              tone: s == 1 || s == 2 ? 'accent' : 'main'),
          Prop('com', 'server', label: '.com server', at: P(4, 2),
              tone: s == 3 || s == 4 ? 'accent' : 'main'),
          Prop('ns', 'server', label: 'Site name server', at: P(4, 4),
              tone: s == 5 || s == 6 ? 'accent' : 'main'),
        ],
        links: [
          Link('browser', 'res', style: 'both'),
          Link('res', 'root', style: 'both'),
          Link('res', 'com', style: 'both'),
          Link('res', 'ns', style: 'both'),
          Link('ns', 'browser', style: 'dashed', bend: 0.2),
        ],
        tokens: [
          Token('msg', from[s], to[s], label: labels[s], tone: 'accent'),
        ],
      ),
    ],
    values: [
      Value('Servers asked', asked[s]),
      Value('Looking up', 'example.com'),
    ],
  );
}