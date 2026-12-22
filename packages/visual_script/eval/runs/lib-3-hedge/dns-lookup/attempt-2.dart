import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'A DNS lookup',
  steps: [
    'Browser asks',
    'Resolver asks the root',
    'Root points to .com',
    'Resolver asks .com',
    '.com points to the site',
    'Resolver asks the site',
    'Address returns',
  ],
  look: 'city',
);

Scene frame(Frame f) {
  const route = [
    ['browser', 'resolver'],
    ['resolver', 'root'],
    ['root', 'resolver'],
    ['resolver', 'com'],
    ['com', 'resolver'],
    ['resolver', 'site'],
    ['resolver', 'browser'],
  ];
  const who = [
    'the resolver',
    'the root server',
    'the root server',
    'the .com server',
    'the .com server',
    'the site server',
    'the browser',
  ];
  String tone(String id) => route[f.step].contains(id) ? 'accent' : 'main';

  return Scene(
    caption: [
      'The browser asks the resolver for the address of example.com.',
      'The resolver does not know it, so it asks a root server where to look for .com.',
      'The root server replies with the address of a .com server.',
      'The resolver asks the .com server who runs example.com.',
      'The .com server replies with the address of the site\'s name server.',
      'The resolver asks the site\'s name server for the address.',
      'The name server replies with the address, and the resolver passes it back to the browser.',
    ][f.step],
    parts: [
      Diagram(
        things: [
          Prop('browser', 'laptop', label: 'Browser', at: P(0, 1.5), tone: tone('browser')),
          Prop('resolver', 'server', label: 'Resolver', at: P(2.2, 1.5), tone: tone('resolver')),
          Prop('root', 'globe', label: 'Root server', at: P(4.6, 0), tone: tone('root')),
          Prop('com', 'server', label: '.com server', at: P(4.6, 3), tone: tone('com')),
          Prop('site', 'house', label: 'Site name server', at: P(7.2, 3), tone: tone('site')),
        ],
        links: [
          Link('browser', 'resolver', style: 'both'),
          Link('resolver', 'root', style: 'both', bend: 0.15),
          Link('resolver', 'com', style: 'both'),
          Link('resolver', 'site', style: 'both', bend: 0.2),
        ],
        tokens: [
          Token('q', route[f.step][0], route[f.step][1], label: 'DNS', tone: 'accent'),
        ],
      ),
    ],
    values: [
      Value('Asking', who[f.step]),
      Value('Servers asked', [0, 1, 1, 2, 2, 3, 3][f.step]),
    ],
  );
}