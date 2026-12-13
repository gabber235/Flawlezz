import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Git: branch and merge',
  steps: [
    'Commits on main',
    'Feature branch with two commits',
    'Merge back into main',
  ],
  look: 'studio',
);

Scene frame(Frame f) {
  String hi(int i) => f.step == i ? 'accent' : 'main';
  final counts = [3, 5, 6];
  return Scene(
    caption: [
      'Main holds three commits, each building on the last.',
      'The feature branch starts at the second commit and adds two commits of its own.',
      'Merging joins the feature work into main through a new merge commit.',
    ][f.step],
    parts: [
      Diagram(
        things: [
          Node('m1', 'c1', at: P(0, 2), shape: 'round', tone: 'muted'),
          Node('m2', 'c2', at: P(1, 2), shape: 'round', tone: 'main'),
          Node('m3', 'c3', at: P(2, 2), shape: 'round', tone: 'main'),
          if (f.step >= 1)
            Node('f1', 'c4', at: P(2, 0), shape: 'round', tone: 'accent'),
          if (f.step >= 1)
            Node('f2', 'c5', at: P(3, 0), shape: 'round', tone: 'accent'),
          if (f.step >= 2)
            Node('m4', 'merge', at: P(4, 2), shape: 'round', tone: 'good'),
        ],
        links: [
          Link('m1', 'm2', style: 'line', tone: hi(0)),
          Link('m2', 'm3', style: 'line', tone: hi(0)),
          if (f.step >= 1) Link('m2', 'f1', label: 'feature', style: 'line', tone: 'accent'),
          if (f.step >= 1) Link('f1', 'f2', style: 'line', tone: 'accent'),
          if (f.step >= 2) Link('m3', 'm4', style: 'line', tone: 'good'),
          if (f.step >= 2) Link('f2', 'm4', label: 'merge', style: 'line', tone: 'good'),
        ],
      ),
    ],
    values: [
      Value('Commits', counts[f.step]),
    ],
  );
}