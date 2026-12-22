import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'TCP three-way handshake',
  steps: ['Start', 'SYN', 'SYN-ACK', 'ACK', 'Connection open'],
  look: 'city',
);

Scene frame(Frame f) {
  final step = f.step;
  final toServer = step == 1 || step == 3;
  final open = step == 4;
  return Scene(
    caption: [
      'The laptop wants to talk to the server. No connection exists yet.',
      'The laptop sends SYN to ask to open a connection, with its starting sequence number.',
      'The server replies SYN-ACK: it accepts, and sends its own SYN.',
      'The laptop sends ACK to confirm the server\'s sequence number. Both sides are ready.',
      'The connection is open. Data can now flow in both directions.',
    ][step],
    parts: [
      Diagram(
        things: [
          Prop('laptop', 'laptop', label: 'Laptop', at: P(0, 1), size: 1.6,
              tone: step == 1 || step == 3 ? 'accent' : 'main'),
          Prop('server', 'server', label: 'Server', at: P(4, 1), size: 1.6,
              tone: step == 2 ? 'accent' : 'main'),
        ],
        links: [
          Link('laptop', 'server', label: '', style: 'line', tone: open ? 'good' : 'muted'),
        ],
        tokens: [
          if (step >= 1 && step <= 3)
            Token('msg',
                toServer ? 'laptop' : 'server',
                toServer ? 'server' : 'laptop',
                label: ['', 'SYN', 'SYN-ACK', 'ACK'][step],
                tone: 'accent'),
        ],
      ),
    ],
    values: [
      Value('State', ['CLOSED', 'SYN sent', 'SYN-ACK sent', 'ACK sent', 'ESTABLISHED'][step]),
    ],
  );
}