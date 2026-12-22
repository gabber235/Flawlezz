import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'One trip through the heart',
  steps: [
    'Body to right atrium',
    'Right ventricle to lungs',
    'Back from the lungs',
    'Into the left atrium',
    'Left ventricle pumps out',
    'Out to the body',
  ],
  look: 'body',
);

Scene frame(Frame f) {
  final s = f.step;
  final rich = s >= 2;
  final route = <List<String>>[
    ['body', 'h.svcTop'],
    ['h.lungArteryLeft', 'lungs'],
    ['lungs', 'h.lungVeins'],
    ['lungs', 'h.lungVeins'],
    ['h.aortaTop', 'body'],
    ['h.aortaTop', 'body'],
  ][s];
  final spots = <List<Spot>>[
    [Spot('venaCava', label: 'Vena cava'), Spot('rightAtrium', label: 'Right atrium', tone: 'accent')],
    [Spot('rightVentricle', label: 'Right ventricle', tone: 'accent'), Spot('pulmonaryArtery', label: 'Pulmonary artery')],
    [],
    [Spot('leftAtrium', label: 'Left atrium', tone: 'accent'), Spot('valves', label: 'Valves')],
    [Spot('leftVentricle', label: 'Left ventricle', tone: 'accent'), Spot('aorta', label: 'Aorta')],
    [Spot('aorta', label: 'Aorta', tone: 'accent')],
  ][s];
  return Scene(
    caption: [
      'Oxygen-poor blood from the body flows in through the vena cava and fills the right atrium.',
      'The right ventricle squeezes and sends that blood up the pulmonary artery to the lungs.',
      'In the lungs the blood picks up oxygen and returns to the heart through the pulmonary veins.',
      'The blood fills the left atrium, then passes through the mitral valve into the left ventricle.',
      'The thick left ventricle squeezes and drives the blood up the aorta.',
      'Oxygen-rich blood leaves through the aorta and travels to the whole body.',
    ][s],
    parts: [
      Diagram(
        things: [
          Subject('h', 'human-heart', at: P(0, 0.4), size: 3.4, spots: spots, params: [Param('beat', (s == 1 || s >= 4) ? 1.0 : 0.0)]),
          Prop('lungs', 'lungs', label: 'Lungs', at: P(3.6, -1.4), size: 1.3, tone: s == 1 || s == 2 ? 'accent' : 'muted'),
          Prop('body', 'person', label: 'Body', at: P(-3.6, 1.2), size: 1.3, tone: s == 0 || s == 5 ? 'accent' : 'muted'),
        ],
        links: [
          Link('body', 'h.svcTop', tone: 'other', bend: 0.3),
          Link('h.lungArteryLeft', 'lungs', tone: 'other', bend: -0.2),
          Link('lungs', 'h.lungVeins', tone: 'bad', bend: -0.2),
          Link('h.aortaTop', 'body', tone: 'bad', bend: 0.3),
        ],
        tokens: [Token('blood', route[0], route[1], label: rich ? 'O2' : 'CO2', tone: rich ? 'bad' : 'other')],
      ),
    ],
    values: [
      Value('Blood', rich ? 'oxygen-rich' : 'oxygen-poor'),
      Value('Ventricles', (s == 1 || s >= 4) ? 'squeezing' : 'filling'),
    ],
  );
}