import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Sums of two dice',
  steps: ['2', '3', '4', '5', '6', '7', '8', '9', '10', '11', '12'],
  inputs: [],
);

const gx = 6.0;
const gy = 16.0;
const cell = 10.0;
const baseY = 88.0;
const barX0 = 84.0;
const barGap = 6.0;
const barW = 5.0;
const unit = 5.0;

int waysFor(int t) {
  var n = 0;
  for (var a = 1; a <= 6; a++) {
    for (var b = 1; b <= 6; b++) {
      if (a + b == t) n++;
    }
  }
  return n;
}

// Outline tone only: cells are unfilled, so text is never drawn on a coloured area.
String cellTone(int s, int t) => s == t ? 'accent' : (s < t ? 'good' : 'muted');

// Text sits on the plain background, so it uses the main ink (accent for the current sum).
String labelTone(int s, int t) => s == t ? 'accent' : 'main';

Scene frame(Frame f) {
  final t = 2 + f.step;
  final count = waysFor(t);
  var total = 0;
  for (var k = 2; k <= t; k++) {
    total += waysFor(k);
  }
  final caption = t == 7
      ? 'Sum 7: $count of the 36 pairs add to 7, more than any other sum.'
      : 'Sum $t: $count of the 36 pairs add to $t. Bars count the ways so far.';

  return Scene(
    caption: caption,
    parts: [
      Sketch([
        Label('head', P(36, 9), 'Die 2', tone: 'main'),
        for (var a = 1; a <= 6; a++)
          for (var b = 1; b <= 6; b++)
            ...[
              Rect(
                'r$a$b',
                P(gx + (b - 1) * cell, gy + (a - 1) * cell),
                cell - 1,
                cell - 1,
                tone: cellTone(a + b, t),
                fill: false,
              ),
              Label(
                'l$a$b',
                P(gx + (b - 1) * cell + cell / 2, gy + (a - 1) * cell + cell / 2),
                '${a + b}',
                tone: labelTone(a + b, t),
              ),
            ],
        Seg('base', P(barX0 - 2, baseY), P(150, baseY), tone: 'muted'),
        Label('bh', P(118, 24), 'Ways', tone: 'main'),
        for (var k = 2; k <= t; k++)
          ...[
            Rect(
              'bar$k',
              P(barX0 + (k - 2) * barGap, baseY - waysFor(k) * unit),
              barW,
              waysFor(k) * unit,
              tone: k == t ? 'accent' : 'main',
            ),
            Label(
              'n$k',
              P(barX0 + (k - 2) * barGap + barW / 2,
                  baseY - waysFor(k) * unit - 4),
              '${waysFor(k)}',
              tone: 'main',
            ),
            Label(
              'k$k',
              P(barX0 + (k - 2) * barGap + barW / 2, baseY + 6),
              '$k',
              tone: 'main',
            ),
          ],
      ]),
    ],
    values: [
      Value('Sum', t),
      Value('Ways', count),
      Value('So far', total),
      Value('Chance', '$count/36'),
    ],
  );
}