import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'TCP three-way handshake',
  steps: ['SYN', 'SYN-ACK', 'ACK', 'Connection open'],
  look: 'city',
);

Scene frame(Frame f) {
  String hi(int i) => f.step == i ? 'accent' : 'main';
  final caption = [
    'The laptop sends a SYN to ask the server to open a connection.',
    'The server replies with SYN-ACK: it accepted and sent its own SYN.',
    'The laptop sends an ACK to confirm the server\'s SYN.',
    'Both sides have confirmed, so the connection is open and data can flow.',
  ][f.step];
  return Scene(
    caption: caption,
    parts: [
      Diagram(
        things: [
          Prop('laptop', 'laptop', label: 'Laptop', at: P(0, 1), size: 1.6, tone: f.step == 3 ? 'good' : 'main'),
          Prop('server', 'server', label: 'Server', at: P(4, 1), size: 1.6, tone: f.step == 3 ? 'good' : 'main'),
        ],
        links: [Link('laptop', 'server', style: 'line', tone: hi(3))],
        tokens: [
          if (f.step == 0) Token('syn', 'laptop', 'server', label: 'SYN', tone: 'accent'),
          if (f.step == 1) Token('synack', 'server', 'laptop', label: 'SYN-ACK', tone: 'accent'),
          if (f.step == 2) Token('ack', 'laptop', 'server', label: 'ACK', tone: 'accent'),
        ],
      ),
    ],
    values: [
      Value('Laptop', ['CLOSED', 'SYN-SENT', 'ESTABLISHED', 'ESTABLISHED'][f.step]),
      Value('Server', ['LISTEN', 'SYN-RECEIVED', 'SYN-RECEIVED', 'ESTABLISHED'][f.step]),
    ],
  );
}