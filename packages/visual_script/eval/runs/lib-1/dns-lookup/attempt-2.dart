import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'DNS lookup',
  steps: ['Ask resolver', 'Ask root', 'Ask .com', 'Ask name server', 'Address returned'],
  look: 'city',
);

Scene frame(Frame f) {
  String hi(int i) => f.step == i ? 'accent' : 'main';
  final captions = [
    'The browser asks a resolver for the address of example.com.',
    'The resolver asks a root server, which does not know the address but knows the .com server.',
    'The .com server does not hold the address either, but knows the name server for the site.',
    'The site\'s own name server holds the record for example.com.',
    'The address travels back through the resolver to the browser.',
  ];
  return Scene(
    caption: captions[f.step],
    parts: [
      Diagram(
        things: [
          Prop('browser', 'laptop', label: 'Browser', at: P(0, 1.5), size: 1.4, tone: hi(0)),
          Prop('resolver', 'server', label: 'Resolver', at: P(2.4, 1.5), size: 1.4,
              tone: f.step == 0 || f.step == 4 ? 'accent' : 'main'),
          Prop('root', 'server', label: 'Root server', at: P(4.8, 0), size: 1.2, tone: hi(1)),
          Prop('com', 'server', label: '.com server', at: P(4.8, 3), size: 1.2, tone: hi(2)),
          Prop('site', 'server', label: 'Name server', at: P(7.2, 1.5), size: 1.2, tone: hi(3)),
        ],
        links: [
          Link('browser', 'resolver'),
          Link('resolver', 'root'),
          Link('resolver', 'com'),
          Link('resolver', 'site'),
        ],
        tokens: [
          if (f.step == 0) Token('q', 'browser', 'resolver', label: 'Query'),
          if (f.step == 1) Token('q', 'resolver', 'root', label: 'Query'),
          if (f.step == 2) Token('q', 'resolver', 'com', label: 'Query'),
          if (f.step == 3) Token('q', 'resolver', 'site', label: 'Query'),
          if (f.step == 4) Token('a', 'resolver', 'browser', label: 'IP addr', tone: 'good'),
        ],
      ),
    ],
    values: [
      Value('Asked', ['Resolver', 'Root', '.com', 'Name server', 'Done'][f.step]),
    ],
  );
}