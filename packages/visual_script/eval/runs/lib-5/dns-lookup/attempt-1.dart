import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'DNS lookup',
  steps: [
    'Browser asks resolver',
    'Resolver asks root',
    'Root points to .com',
    'Resolver asks .com',
    '.com points to site',
    'Resolver asks site',
    'Site returns address',
    'Address reaches browser',
  ],
  look: 'city',
);

Scene frame(Frame f) {
  final s = f.step;
  String hi(List<int> on) => on.contains(s) ? 'accent' : 'main';

  // Each step: the server being asked (or answering) and the message path.
  final route = [
    ['browser', 'resolver'],
    ['resolver', 'root'],
    ['root', 'resolver'],
    ['resolver', 'com'],
    ['com', 'resolver'],
    ['resolver', 'ns'],
    ['ns', 'resolver'],
    ['resolver', 'browser'],
  ][s];

  final captions = [
    'The browser asks the resolver for the address of example.com.',
    'The resolver does not know it, so it asks a root server.',
    'The root server does not know the address, but it names the .com servers.',
    'The resolver asks the .com server where example.com is kept.',
    'The .com server replies with the name server for the site.',
    'The resolver asks the site\'s own name server for the address.',
    'The name server replies with the address of the site.',
    'The resolver passes the address back, and the browser can connect.',
  ];

  return Scene(
    caption: captions[s],
    parts: [
      Diagram(
        things: [
          Prop('browser', 'laptop', label: 'Browser', at: P(0, 2), tone: hi([0, 7])),
          Prop('resolver', 'server', label: 'Resolver', at: P(2, 2), tone: hi([0, 1, 3, 5, 7])),
          Prop('root', 'globe', label: 'Root server', at: P(4, 0), tone: hi([1, 2])),
          Prop('com', 'server', label: '.com server', at: P(4, 2), tone: hi([3, 4])),
          Prop('ns', 'database', label: 'Site name server', at: P(4, 4), tone: hi([5, 6])),
        ],
        links: [
          Link('browser', 'resolver', style: 'both'),
          Link('resolver', 'root', style: 'both'),
          Link('resolver', 'com', style: 'both'),
          Link('resolver', 'ns', style: 'both'),
        ],
        tokens: [
          Token('msg', route[0], route[1], label: s.isOdd ? 'query' : 'reply', tone: 'accent'),
        ],
      ),
    ],
    values: [
      Value('Step', '${s + 1} of 8'),
      Value('Known so far', ['None', 'None', 'Root hint', 'Root hint', '.com hint', '.com hint', 'Address', 'Address'][s]),
    ],
  );
}