import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Branching and merging in git',
  steps: ['Commits on main', 'Feature branch', 'Merge into main'],
  look: 'studio',
);

Scene frame(Frame f) {
  final s = f.step;
  final hasFeature = s >= 1;
  final merged = s == 2;

  final captions = [
    'Main is a line of commits, each one built on the one before it.',
    'A feature branch starts at C2. Its commits F1 and F2 leave main untouched.',
    'Merging adds commit M, joining main\'s C3 and the feature\'s F2 into one history.',
  ];

  return Scene(
    caption: captions[s],
    parts: [
      Diagram(
        things: [
          Node('c1', 'C1', sub: 'setup', at: P(0, 2)),
          Node('c2', 'C2', sub: 'add page', at: P(1, 2)),
          Node('c3', 'C3', sub: 'docs', at: P(2, 2)),
          if (hasFeature) Node('f1', 'F1', sub: 'login', at: P(2, 0), tone: 'accent'),
          if (hasFeature) Node('f2', 'F2', sub: 'tests', at: P(3, 0), tone: 'accent'),
          if (merged) Node('m', 'M', sub: 'merge', at: P(4, 2), tone: 'good'),
          Node('ptrMain', 'main', shape: 'pill', at: P(merged ? 4 : 2, 3), tone: 'main'),
          if (hasFeature)
            Node('ptrFeat', 'feature', shape: 'pill', at: P(3, -1), tone: 'accent'),
        ],
        links: [
          Link('c1', 'c2'),
          Link('c2', 'c3'),
          if (hasFeature) Link('c2', 'f1', tone: 'accent', bend: 0.3),
          if (hasFeature) Link('f1', 'f2', tone: 'accent'),
          if (merged) Link('c3', 'm', tone: 'good'),
          if (merged) Link('f2', 'm', tone: 'good', bend: 0.3),
          Link('ptrMain', merged ? 'm' : 'c3', style: 'dashed'),
          if (hasFeature) Link('ptrFeat', 'f2', style: 'dashed', tone: 'accent'),
        ],
      ),
    ],
    values: [
      Value('On main', merged ? 4 : 3),
      Value('On feature', hasFeature ? 2 : 0),
    ],
  );
}