import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'TCP three way handshake',
  steps: ['Start', 'SYN', 'SYN-ACK', 'ACK', 'Open'],
);

Scene frame(Frame f) {
  final s = f.step;

  final shapes = <Shape>[
    Rect('laptop', P(8, 25), 32, 50, tone: 'main', fill: false),
    Rect('server', P(120, 25), 32, 50, tone: 'main', fill: false),
    Label('laptop-name', P(24, 84), 'Laptop'),
    Label('server-name', P(136, 84), 'Server'),
  ];

  if (s >= 1) {
    shapes.add(Seg('syn', P(42, 40), P(118, 40),
        tone: s == 1 ? 'accent' : 'muted', arrow: true));
    shapes.add(Label('syn-txt', P(80, 34), 'SYN',
        tone: s == 1 ? 'accent' : 'muted'));
  }

  if (s >= 2) {
    shapes.add(Seg('synack', P(118, 52), P(42, 52),
        tone: s == 2 ? 'accent' : 'muted', arrow: true));
    shapes.add(Label('synack-txt', P(80, 58), 'SYN-ACK',
        tone: s == 2 ? 'accent' : 'muted'));
  }

  if (s >= 3) {
    shapes.add(Seg('ack', P(42, 64), P(118, 64),
        tone: s == 3 ? 'accent' : 'muted', arrow: true));
    shapes.add(Label('ack-txt', P(80, 70), 'ACK',
        tone: s == 3 ? 'accent' : 'muted'));
  }

  if (s == 4) {
    shapes.add(Rect('conn', P(42, 88), 76, 4, tone: 'good'));
    shapes.add(Label('conn-txt', P(80, 97), 'Connection open', tone: 'good'));
  }

  final captions = [
    'The laptop and server are idle. The server is listening for requests.',
    'The laptop sends a SYN message to ask to open a connection.',
    'The server replies with a SYN-ACK, acknowledging the SYN and sending its own SYN.',
    'The laptop sends an ACK to confirm. The server moves to ESTABLISHED once it receives this.',
    'Both sides are ESTABLISHED. Data can now flow in both directions.',
  ];

  final clientState = ['CLOSED', 'SYN_SENT', 'SYN_SENT', 'ESTABLISHED', 'ESTABLISHED'][s];
  final serverState = ['LISTEN', 'LISTEN', 'SYN_RECEIVED', 'SYN_RECEIVED', 'ESTABLISHED'][s];

  return Scene(
    caption: captions[s],
    parts: [Sketch(shapes)],
    values: [
      Value('Laptop', clientState),
      Value('Server', serverState),
      Value('Messages sent', s == 0 ? 0 : (s > 3 ? 3 : s)),
    ],
  );
}