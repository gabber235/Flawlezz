import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Why 7 is the most likely sum',
  steps: [
    'All 36 outcomes',
    for (var s = 2; s <= 12; s++) 'Sum $s',
  ],
  look: 'studio',
);

int waysFor(int sum) {
  var n = 0;
  for (var a = 1; a <= 6; a++) {
    for (var b = 1; b <= 6; b++) {
      if (a + b == sum) n++;
    }
  }
  return n;
}

Scene frame(Frame f) {
  final current = f.step == 0 ? 0 : f.step + 1;
  var total = 0;
  for (var k = 2; k <= current; k++) {
    total += waysFor(k);
  }
  final currentWays = current == 0 ? 0 : waysFor(current);

  final String caption;
  if (current == 0) {
    caption =
        'Two dice give 36 equally likely outcomes. Each cell is one pair of faces, and its sum is the two faces added.';
  } else {
    caption =
        'Sum $current: $currentWays of the 36 cells add to $current. Counted so far: $total of 36.'
        '${current == 7 ? ' Seven has the most, so it is the most likely sum.' : ''}';
  }

  return Scene(
    caption: caption,
    parts: [
      Diagram(
        things: [
          for (var a = 1; a <= 6; a++)
            for (var b = 1; b <= 6; b++)
              Node(
                'c$a$b',
                '$a+$b',
                at: P((b - 1) * 2.0, (a - 1) * 2.0),
                shape: 'round',
                tone: current == 0
                    ? 'main'
                    : a + b == current
                        ? 'accent'
                        : a + b < current
                            ? 'good'
                            : 'muted',
              ),
        ],
        links: [],
      ),
      Bars(
        [
          for (var k = 2; k <= 12; k++)
            Bar(
              's$k',
              k <= current ? waysFor(k) : 0,
              label: '$k',
              tone: k == current
                  ? 'accent'
                  : k < current
                      ? 'good'
                      : 'muted',
            ),
        ],
        max: 6,
        unit: '',
        title: 'Ways per sum',
      ),
    ],
    values: [
      Value('Sum', current == 0 ? '...' : current),
      Value('Ways for sum', current == 0 ? '...' : currentWays),
      Value('Total counted', total),
    ],
  );
}