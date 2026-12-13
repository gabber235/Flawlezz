import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'TCP three way handshake',
  steps: ['Start', 'SYN', 'SYN-ACK', 'ACK', 'Open'],
  look: 'city',
);

Scene frame(Frame f) {
  final s = f.step;
  final captions = [
    'The laptop and the server start with no connection between them.',
    'The laptop sends a SYN segment to ask to open a connection, with its starting sequence number.',
    'The server replies with SYN-ACK: it accepts the request and sends its own sequence number.',
    'The laptop sends an ACK to confirm. Both sides now treat the connection as open.',
    'The connection is open. Data can now flow in both directions.',
  ];
  final states = ['Closed', 'SYN sent', 'SYN-ACK sent', 'Confirming', 'Established'];
  final open = s == 4;

  final tokens = <Token>[];
  if (s == 1) {
    tokens.add(Token('msg', 'laptop', 'server', at: 0.5, label: 'SYN', tone: 'accent'));
  } else if (s == 2) {
    tokens.add(Token('msg', 'server', 'laptop', at: 0.5, label: 'SYN-ACK', tone: 'accent'));
  } else if (s == 3) {
    tokens.add(Token('msg', 'laptop', 'server', at: 0.5, label: 'ACK', tone: 'accent'));
  }

  return Scene(
    caption: captions[s],
    parts: [
      Diagram(
        things: [
          Prop('laptop', 'laptop', label: 'Laptop', at: P(0, 1), size: 2, tone: open ? 'good' : 'main'),
          Prop('server', 'server', label: 'Server', at: P(5, 1), size: 2.2, tone: open ? 'good' : 'main'),
        ],
        links: [
          Link('laptop', 'server', label: 'TCP', style: 'line', tone: open ? 'good' : 'muted'),
        ],
        tokens: tokens,
      ),
    ],
    values: [Value('State', states[s])],
  );
}