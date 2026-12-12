import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'TCP three-way handshake',
  steps: ['SYN', 'SYN-ACK', 'ACK', 'Open'],
);

Scene frame(Frame f) {
  final step = f.step;
  String tone(int at) => step == at ? 'accent' : 'muted';
  String labelTone(int at) => step == at ? 'accent' : 'main';

  return Scene(
    caption: [
      'The laptop sends a SYN message asking to open a connection.',
      'The server replies with SYN-ACK: it accepts and sends its own SYN.',
      'The laptop sends an ACK to confirm the server\'s reply.',
      'Both sides have sent and received three messages. The connection is open.',
    ][step],
    parts: [
      Sketch([
        Rect('laptop', P(10, 20), 30, 40, tone: 'main', fill: false),
        Rect('server', P(120, 20), 30, 40, tone: 'main', fill: false),
        Label('laptopName', P(25, 68), 'Laptop'),
        Label('serverName', P(135, 68), 'Server'),
        Seg('syn', P(42, 30), P(118, 30), tone: tone(0), arrow: true),
        Label('synLabel', P(80, 24), 'SYN seq=100', tone: labelTone(0)),
        if (step >= 1) ...[
          Seg('synack', P(118, 42), P(42, 42), tone: tone(1), arrow: true),
          Label('synackLabel', P(80, 36), 'SYN-ACK ack=101', tone: labelTone(1)),
        ],
        if (step >= 2) ...[
          Seg('ack', P(42, 54), P(118, 54), tone: tone(2), arrow: true),
          Label('ackLabel', P(80, 48), 'ACK ack=301', tone: labelTone(2)),
        ],
        if (step == 3) ...[
          Seg('open', P(42, 64), P(118, 64), tone: 'good'),
          Label('openLabel', P(80, 80), 'Connection open', tone: 'good'),
        ],
      ]),
    ],
    values: [
      Value('Messages sent', [1, 2, 3, 3][step]),
    ],
  );
}