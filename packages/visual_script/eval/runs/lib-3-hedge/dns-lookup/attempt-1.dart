import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'A DNS lookup',
  steps: [
    'Ask the resolver',
    'Ask a root server',
    'Root points to .com',
    'Ask the .com server',
    '.com points to the site',
    "Ask the site's server",
    'Site returns the address',
    'Address reaches browser',
  ],
  look: 'city',
);

Scene frame(Frame f) {
  // Who sends and who receives the question or answer at each step.
  const from = ['browser', 'resolver', 'root', 'resolver', 'com', 'resolver', 'site', 'resolver'];
  const to = ['resolver', 'root', 'resolver', 'com', 'resolver', 'site', 'resolver', 'browser'];
  const captions = [
    'Your browser asks the resolver for the address of example.com.',
    'The resolver does not know it, so it asks a root server.',
    'The root server does not know it either, but points to the .com server.',
    'The resolver asks the .com server.',
    'The .com server points to the name server for the site.',
    "The resolver asks the site's name server.",
    "The site's name server answers with the address.",
    'The resolver passes the address back to the browser.',
  ];

  String hi(String id) => from[f.step] == id || to[f.step] == id ? 'accent' : 'main';

  return Scene(
    caption: captions[f.step],
    parts: [
      Diagram(
        things: [
          Prop('browser', 'laptop', label: 'Browser', at: P(0, 2), tone: hi('browser')),
          Prop('resolver', 'server', label: 'Resolver', at: P(3, 2), size: 1.4, tone: hi('resolver')),
          Prop('root', 'globe', label: 'Root server', at: P(6, 0), tone: hi('root')),
          Prop('com', 'server', label: '.com server', at: P(6, 2), tone: hi('com')),
          Prop('site', 'database', label: "Site's name server", at: P(6, 4), tone: hi('site')),
        ],
        links: [
          Link('browser', 'resolver', style: 'both'),
          Link('resolver', 'root', style: 'both'),
          Link('resolver', 'com', style: 'both'),
          Link('resolver', 'site', style: 'both'),
        ],
        tokens: [
          Token('msg', from[f.step], to[f.step], at: 0.5, label: f.step == 6 || f.step == 7 ? 'IP' : 'DNS', tone: 'accent'),
        ],
      ),
    ],
    values: [
      Value('Step', '${f.step + 1} of 8'),
      Value('Address', f.step >= 6 ? '93.184.216.34' : 'not yet known'),
    ],
  );
}