import '../engine.dart';
import 'circuit.dart';
import 'mat.dart' show ampsText;

/// Something the scripted tutor is getting ready. Its words and its edit are
/// delivered together or not at all.
class Proposal {
  Proposal._(this.meanwhile, this.ticket, this.patch);

  /// What the tutor says while the learner keeps working.
  final String meanwhile;
  final Ticket ticket;
  final Map<String, Part?> patch;

  /// Whether it only waits for the learner to let go.
  bool ready = false;
}

const waiting = 'I’ll wait until you let go.';
const stopped = 'Stopped.';
const outdated = 'The setup changed. Try again?';
const refused =
    'I couldn’t open your saved bench. This is a new one to try things on. '
    'Your saved copy stays as it is unless you choose to keep this one.';
const lookOnly = 'Read only';
const refusedLookOnly =
    'I couldn’t open your saved bench, so this is an example. Your saved copy '
    'stays as it is.';

/// Connects to the meter only. Turning the dial meanwhile changes nothing
/// about the proposal, because the sound follows the latest reading.
Proposal offerSound(SceneSession session) =>
    Proposal._('Adding sound…', session.prepare(bindings: {'meter'}), {
      'tone': toneOnMeter(),
      'remark': _remark(
        'Pitch rises from 220 Hz at 0 A to 660 Hz at 4 A, then stays there.',
      ),
    });

/// Speaks about what the meter says now, so any change to that ends it.
Proposal readMeter(SceneSession session) {
  const amps = Ref('meter', 'amps');
  const dial = Ref('dial', 'resistance');
  const sketch = Ref('guess', 'curve');
  const layout = Ref('circuit', 'layout');
  final ticket = session.prepare(claims: {amps, dial, sketch, layout});
  final ohms = (ticket.readings[dial]! as Quantity).value;
  final next = ohms < 5 ? 8 : 2;
  final expected = [
    for (final mark in pointsOf(ticket.readings[sketch]!))
      if (mark[0] == next) mark[1],
  ];
  final text = switch (ticket.readings[amps]!) {
    Problem() => 'Trace the wire from the plus terminal. Where does it lead?',
    Quantity(value: 0) => 'Can you trace a complete loop through the meter?',
    Quantity() => [
      if (expected.isEmpty)
        'What do you expect it to read at $next Ω, and why?'
      else
        'Your sketch puts it at ${ampsText(expected.first)} A once the dial '
            'reaches $next Ω. What makes you expect that?',
    ].join(' '),
    _ => outdated,
  };
  return Proposal._('One moment…', ticket, {
    'remark': _remark(text, about: setupOf(ticket.readings[layout]!, ohms)),
  });
}

Part _remark(String text, {String about = ''}) =>
    Part('remark@1', {'text': text, 'about': about});

String setupOf(Object layout, num ohms) =>
    '$layout at ${ohms.toStringAsFixed(1)}';
