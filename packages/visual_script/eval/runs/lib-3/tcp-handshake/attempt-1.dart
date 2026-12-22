import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'TCP three-way handshake',
  steps: ['Send SYN', 'Reply SYN-ACK', 'Send ACK', 'Connection open'],
  look: 'city',
);

Scene frame(Frame f) {
  final s = f.step;
  final captions = [
    'The laptop sends a SYN segment carrying its starting sequence number.',
    'The server replies with SYN-ACK: it acknowledges the SYN and sends its own sequence number.',
    'The laptop sends an ACK acknowledging the server\'s sequence number.',
    'Both sides have acknowledged, so the connection is open and data can flow.',
  ];
  final states = ['Closed', 'Half-open', 'Half-open', 'Established'];

  final tokens = <Token>[];
  if (s == 0) tokens.add(Token('syn', 'laptop', 'server', label: 'SYN', tone: 'accent'));
  if (s == 1) tokens.add(Token('synack', 'server', 'laptop', label: 'SYN-ACK', tone: 'accent'));
  if (s == 2) tokens.add(Token('ack', 'laptop', 'server', label: 'ACK', tone: 'accent'));

  final laptopTone = s == 3 ? 'good' : (s == 0 || s == 2 ? 'accent' : 'main');
  final serverTone = s == 3 ? 'good' : (s == 1 ? 'accent' : 'main');

  return Scene(
    caption: captions[s],
    parts: [
      Diagram(
        things: [
          Prop('laptop', 'laptop', label: 'Laptop', at: P(0, 1.5), size: 2.4, tone: laptopTone),
          Prop('server', 'server', label: 'Server', at: P(4, 1.5), size: 2.4, tone: serverTone),
        ],
        links: [
          Link('laptop', 'server', tone: 'muted', bend: 0.3),
          Link('server', 'laptop', tone: 'muted', bend: 0.3),
        ],
        tokens: tokens,
      ),
    ],
    values: [
      Value('State', states[s]),
      Value('Messages sent', s < 3 ? s + 1 : 3),
    ],
  );
}