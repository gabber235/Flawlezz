import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Git feature branch',
  steps: [
    'Commits on main',
    'Create feature branch',
    'Two commits on feature',
    'Merge feature into main',
  ],
  look: 'studio',
);

Scene frame(Frame f) {
  final s = f.step;
  final onFeature = s >= 1;
  final built = s >= 2;
  final merged = s == 3;

  return Scene(
    caption: [
      'Commits form a chain on main. Each commit points back to its parent.',
      'Creating a branch adds a pointer at the current commit. No commits change.',
      'New commits on the feature branch move only the feature pointer.',
      'Merging adds one commit on main with two parents, joining both histories.',
    ][s],
    parts: [
      Diagram(
        things: [
          Node('c1', 'C1', at: P(0, 2), tone: 'main'),
          Node('c2', 'C2', at: P(2, 2), tone: 'main'),
          Node('c3', 'C3', at: P(4, 2), tone: s == 0 ? 'accent' : 'main'),
          Node('main', 'main', at: merged ? P(6, 1) : P(4, 1), tone: 'other'),
          if (onFeature)
            Node('feat', 'feature', at: built ? P(6, 4) : P(2, 5), tone: 'other'),
          if (built) Node('f1', 'F1', at: P(3, 4), tone: 'accent'),
          if (built) Node('f2', 'F2', at: P(5, 4), tone: 'accent'),
          if (merged) Node('m', 'M', sub: 'merge', at: P(6, 2), tone: 'accent'),
        ],
        links: [
          Link('c2', 'c1'),
          Link('c3', 'c2'),
          Link('main', merged ? 'm' : 'c3', tone: 'other'),
          if (onFeature)
            Link('feat', built ? 'f2' : 'c2', style: 'dashed', tone: 'other'),
          if (built) Link('f1', 'c2', tone: 'accent'),
          if (built) Link('f2', 'f1', tone: 'accent'),
          if (merged) Link('m', 'c3'),
          if (merged) Link('m', 'f2', tone: 'accent'),
        ],
      ),
    ],
    values: [
      Value('Commits on main', merged ? 4 : 3),
      Value('Feature commits', built ? 2 : 0),
    ],
  );
}