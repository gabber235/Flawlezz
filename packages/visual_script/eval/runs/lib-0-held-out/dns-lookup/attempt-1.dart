import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'A DNS lookup',
  steps: ['Browser asks', 'Ask root', 'Ask .com', 'Ask site', 'Address returns'],
  look: 'city',
);

Scene frame(Frame f) {
  String hi(int i) => f.step == i ? 'accent' : 'main';
  String lk(int i) => f.step == i ? 'accent' : 'muted';
  final captions = [
    'Your browser asks a resolver for the address of example.com.',
    'The resolver asks a root server. The root replies with the .com server.',
    'The resolver asks the .com server. It replies with the site\'s name server.',
    'The resolver asks the site\'s own name server for the address.',
    'The name server replies with the address, and the resolver passes it back to the browser.',
  ];
  final hops = [
    ['browser', 'resolver'],
    ['resolver', 'root'],
    ['resolver', 'com'],
    ['resolver', 'ns'],
    ['resolver', 'browser'],
  ][f.step];

  return Scene(
    caption: captions[f.step],
    parts: [
      Diagram(
        things: [
          Prop('browser', 'laptop', label: 'Browser', at: P(0, 2), tone: hi(0)),
          Prop('resolver', 'server', label: 'Resolver', at: P(2, 2),
              tone: f.step == 4 ? 'good' : 'main'),
          Prop('root', 'globe', label: 'Root server', at: P(4, 0), tone: hi(1)),
          Prop('com', 'database', label: '.com server', at: P(4, 2), tone: hi(2)),
          Prop('ns', 'server', label: "Site's name server", at: P(4, 4), tone: hi(3)),
        ],
        links: [
          Link('browser', 'resolver', style: 'both', tone: lk(0)),
          Link('resolver', 'root', tone: lk(1)),
          Link('resolver', 'com', tone: lk(2)),
          Link('resolver', 'ns', tone: lk(3)),
        ],
        tokens: [
          Token(
            'msg',
            hops[0],
            hops[1],
            label: f.step == 4 ? 'IP' : 'DNS',
            tone: f.step == 4 ? 'good' : 'accent',
          ),
        ],
      ),
    ],
    values: [
      Value('Servers asked', [0, 1, 2, 3, 3][f.step]),
    ],
  );
}