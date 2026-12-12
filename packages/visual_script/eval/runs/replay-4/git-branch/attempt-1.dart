import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Branch, commit, merge',
  steps: ['Main commits', 'Feature branch', 'Merge back'],
);

Scene frame(Frame f) {
  final s = f.step;
  final feature = s == 1 ? 'accent' : 'other';

  return Scene(
    caption: [
      'Main has three commits in a row.',
      'A feature branch starts at b2e and gets two commits of its own.',
      'Merging joins the branch back into main with a new commit, 9f0.',
    ][s],
    parts: [
      Diagram(
        things: <Thing>[
          Node('m1', 'a1f', sub: 'Setup', at: P(0, 0), tone: 'main'),
          Node('m2', 'b2e', sub: 'Add home', at: P(1, 0), tone: 'main'),
          Node('m3', 'c3d', sub: 'Fix typo', at: P(2, 0), tone: 'main'),
          if (s >= 1) Node('f1', 'd4c', sub: 'Login form', at: P(2, 1), tone: feature),
          if (s >= 1) Node('f2', 'e5b', sub: 'Validate', at: P(3, 1), tone: feature),
          if (s >= 2) Node('m4', '9f0', sub: 'Merge', at: P(4, 0), tone: 'good'),
        ],
        links: <Link>[
          Link('m1', 'm2', style: 'line'),
          Link('m2', 'm3', style: 'line'),
          if (s >= 1) Link('m2', 'f1', style: 'line', tone: 'accent', bend: 0.3),
          if (s >= 1) Link('f1', 'f2', style: 'line', tone: 'accent'),
          if (s >= 2) Link('m3', 'm4', style: 'line'),
          if (s >= 2) Link('f2', 'm4', style: 'line', tone: 'good', bend: -0.3),
        ],
      ),
    ],
    values: [
      Value('Commits on main', s >= 2 ? 4 : 3),
      Value('Feature commits', s >= 1 ? 2 : 0),
    ],
  );
}