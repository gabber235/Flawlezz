import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Git branch and merge',
  steps: ['Commits on main', 'Feature branch', 'Merge into main'],
  look: 'studio',
);

Scene frame(Frame f) {
  final captions = [
    'Each commit points back to its parent, forming a line on main.',
    'A feature branch starts at commit 2 and adds two commits of its own.',
    'Merging adds a commit with two parents, so main now includes the feature work.',
  ];
  return Scene(
    caption: captions[f.step],
    parts: [
      Diagram(
        things: [
          Node('m1', 'Commit 1', at: P(0, 1), shape: 'round', tone: 'main'),
          Node('m2', 'Commit 2', at: P(2, 1), shape: 'round', tone: 'main'),
          Node('m3', 'Commit 3', at: P(4, 1), shape: 'round', sub: 'main', tone: f.step == 0 ? 'accent' : 'main'),
          if (f.step >= 1)
            Node('f1', 'Feature 1', at: P(3, 3), shape: 'round', tone: f.step == 1 ? 'accent' : 'other'),
          if (f.step >= 1)
            Node('f2', 'Feature 2', at: P(5, 3), shape: 'round', sub: 'feature', tone: f.step == 1 ? 'accent' : 'other'),
          if (f.step == 2)
            Node('m4', 'Merge', at: P(6, 1), shape: 'round', sub: 'main', tone: 'good'),
        ],
        links: [
          Link('m2', 'm1'),
          Link('m3', 'm2'),
          if (f.step >= 1) Link('f1', 'm2', bend: 0.2),
          if (f.step >= 1) Link('f2', 'f1'),
          if (f.step == 2) Link('m4', 'm3'),
          if (f.step == 2) Link('m4', 'f2', bend: 0.2),
        ],
      ),
    ],
    values: [
      Value('Branch', ['main', 'feature', 'main'][f.step]),
    ],
  );
}