import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: "Magellan's voyage around the world",
  steps: [
    'Leaving Seville, 1519',
    'Across the Atlantic to Brazil',
    'Through the strait, 1520',
    'Across the Pacific, 1521',
    'Home via the Cape, 1522',
  ],
  look: 'map',
);

Scene frame(Frame f) {
  String tone(int i) => i == f.step ? 'accent' : i < f.step ? 'good' : 'main';
  final ship = <P>[P(0, 1), P(4, 6), P(4, 9.5), P(11, 3), P(0, 1)][f.step];
  return Scene(
    caption: [
      'Five ships leave Seville in August 1519, bound west for the Spice Islands.',
      'The fleet crosses the Atlantic, resupplies at Rio de Janeiro, and sails south along South America.',
      'In late 1520 the fleet finds a passage through the strait at the southern tip of the continent. Ships are lost or desert on the way.',
      'Magellan reaches the Philippines and is killed at Mactan in April 1521. Two ships remain.',
      'Elcano sails the Victoria around the Cape of Good Hope and reaches Spain in September 1522 with 18 men.',
    ][f.step],
    parts: [
      Diagram(
        things: [
          Blob('pac', label: 'Pacific Ocean', at: P(8, 5), w: 6, h: 3, tone: 'muted'),
          Blob('sa', label: 'South America', at: P(2.5, 8), w: 2, h: 5, tone: 'muted'),
          Node('sev', 'Seville', sub: 'Aug 1519', at: P(0, 1), tone: tone(0)),
          Node('rio', 'Rio de Janeiro', sub: 'Dec 1519', at: P(4, 6), tone: tone(1)),
          Node('str', 'Strait', sub: '1520', at: P(4, 9.5), tone: tone(2)),
          Node('phl', 'Philippines', sub: '1521', at: P(11, 3), tone: tone(3)),
          Node('cape', 'Cape of Good Hope', at: P(7, 11), tone: tone(4) == 'good' ? 'good' : 'main'),
          Prop('fleet', 'ship', label: 'Fleet', at: ship, size: 1.2, tone: 'accent'),
        ],
        links: [
          Link('sev', 'rio', tone: 'muted'),
          Link('rio', 'str', tone: 'muted'),
          Link('str', 'phl', label: 'Pacific', bend: 0.25, tone: 'muted'),
          Link('phl', 'cape', label: 'Indian Ocean', bend: 0.2, tone: 'muted'),
          Link('cape', 'sev', label: 'Home', bend: 0.2, tone: 'muted'),
        ],
      ),
    ],
    values: [
      Value('Ships', [5, 5, 3, 2, 1][f.step]),
    ],
  );
}