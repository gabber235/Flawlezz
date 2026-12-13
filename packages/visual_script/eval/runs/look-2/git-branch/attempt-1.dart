import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Git: branch, commit, merge',
  steps: ['Commits on main', 'Branch off', 'Two feature commits', 'Merge back'],
  look: 'studio',
);

Scene frame(Frame f) {
  final s = f.step;
  final captions = <String>[
    'Commits on main form a line of history.',
    'A feature branch starts from the latest commit on main.',
    'The feature branch gets two commits of its own. Main is unchanged.',
    'Merging brings the feature commits into main with a merge commit.',
  ];
  final hasFeature = s >= 1;
  final hasF2 = s >= 2;
  final merged = s == 3;

  return Scene(
    caption: captions[s],
    parts: [
      Diagram(
        things: [
          Node('c1', 'C1', sub: 'main', at: P(0, 0), shape: 'round', tone: 'muted'),
          Node('c2', 'C2', at: P(1.5, 0), shape: 'round', tone: 'main'),
          Node('c3', 'C3', at: P(3, 0), shape: 'round', tone: 'main'),
          if (hasFeature)
            Node('f1', 'F1', sub: 'feature', at: P(3.9, 1.6), shape: 'round',
                tone: s == 1 || s == 2 ? 'accent' : 'main'),
          if (hasF2)
            Node('f2', 'F2', at: P(4.9, 1.6), shape: 'round', tone: 'accent'),
          if (merged)
            Node('m', 'M', sub: 'merge', at: P(5.8, 0), shape: 'round', tone: 'good'),
        ],
        links: [
          Link('c1', 'c2', style: 'line'),
          Link('c2', 'c3', style: 'line'),
          if (hasFeature) Link('c3', 'f1', label: 'branch', bend: 0.3),
          if (hasF2) Link('f1', 'f2', style: 'line'),
          if (merged) Link('c3', 'm', style: 'line'),
          if (merged) Link('f2', 'm', label: 'merge', bend: -0.3),
        ],
      ),
    ],
    values: [
      Value('Main commits', merged ? 4 : 3),
      Value('Feature commits', hasF2 ? 2 : (hasFeature ? 1 : 0)),
    ],
  );
}