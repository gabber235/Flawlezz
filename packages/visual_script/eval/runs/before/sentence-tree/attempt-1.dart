import 'dart:math' as math;

import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Tree for "The cat chased the mouse"',
  steps: ['Words', 'Phrases', 'Sentence'],
  inputs: [],
);

Seg edge(String id, double x1, double y1, double x2, double y2) {
  final dx = x2 - x1;
  final dy = y2 - y1;
  final len = math.sqrt(dx * dx + dy * dy);
  final ux = dx / len;
  final uy = dy / len;
  const gap = 6.0;
  return Seg(
    id,
    P(x1 + ux * gap, y1 + uy * gap),
    P(x2 - ux * gap, y2 - uy * gap),
    tone: 'muted',
  );
}

Scene frame(Frame f) {
  final s = f.step;
  final captions = [
    'Each word is a leaf. Its part of speech is written above it: determiner (Det), noun (N), or verb (V).',
    'Words that belong together form phrases: the noun phrases (NP) and the verb phrase (VP).',
    'The sentence node S branches into the noun phrase and the verb phrase, completing the tree.',
  ];

  return Scene(
    caption: captions[s],
    parts: [
      Sketch([
        // Links from each part of speech down to its word (always shown)
        edge('e_det1', 16, 74, 16, 92),
        edge('e_n1', 44, 74, 44, 92),
        edge('e_v', 82, 74, 82, 92),
        edge('e_det2', 112, 74, 112, 92),
        edge('e_n2', 140, 74, 140, 92),

        // Links for phrases
        if (s >= 1) ...[
          edge('e_np1_det1', 30, 36, 16, 74),
          edge('e_np1_n1', 30, 36, 44, 74),
          edge('e_vp_v', 110, 36, 82, 74),
          edge('e_vp_np2', 110, 36, 126, 56),
          edge('e_np2_det2', 126, 56, 112, 74),
          edge('e_np2_n2', 126, 56, 140, 74),
        ],

        // Links for the sentence node
        if (s >= 2) ...[
          edge('e_s_np1', 80, 10, 30, 36),
          edge('e_s_vp', 80, 10, 110, 36),
        ],

        // Words
        Label('w_the1', P(16, 92), 'the'),
        Label('w_cat', P(44, 92), 'cat'),
        Label('w_chased', P(82, 92), 'chased'),
        Label('w_the2', P(112, 92), 'the'),
        Label('w_mouse', P(140, 92), 'mouse'),

        // Parts of speech
        Label('c_det1', P(16, 74), 'Det'),
        Label('c_n1', P(44, 74), 'N'),
        Label('c_v', P(82, 74), 'V'),
        Label('c_det2', P(112, 74), 'Det'),
        Label('c_n2', P(140, 74), 'N'),

        // Phrases
        if (s >= 1) ...[
          Label('p_np1', P(30, 36), 'NP', tone: 'accent'),
          Label('p_vp', P(110, 36), 'VP', tone: 'accent'),
          Label('p_np2', P(126, 56), 'NP', tone: 'accent'),
        ],

        // Sentence
        if (s >= 2)
          Label('p_s', P(80, 10), 'S', tone: 'accent', big: true),
      ]),
    ],
  );
}