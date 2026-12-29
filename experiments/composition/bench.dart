// Browser adapter for the same Session used in the regression cases.
import 'dart:convert';
import 'dart:js_interop';

import 'probe.dart' hide main;

@JS('dispatchBench')
external set dispatchBench(JSFunction function);
@JS('benchReady')
external void ready();

void main() {
  late Session s;
  late Ticket binding, claim;
  Change? sound;
  String? outcome;
  String dispatch(String action, int ohms) {
    switch (action) {
      case 'reset':
        s = Session({
          'knob': knob(12),
          'meter': board([ref('knob.r')]),
        });
        binding = s.prepare({}, bindings: {'meter'});
        claim = s.prepare({'meter.amps'});
        sound = null;
        outcome = null;
      case 'preview':
        s.dragging = true;
      case 'commit':
        s.dragging = false;
        if (s.frame.read('knob.r') != q(ohms, 'ohm')) {
          s.edit('learner', {'knob': knob(ohms)});
        }
      case 'deliver':
        sound = s.edit('tutor', {
          'tone': tone('meter.amps', 'A'),
        }, ticket: binding);
        try {
          s.edit('tutor', {
            'observation': sentence('At that moment the current was 1 A.'),
          }, ticket: claim);
          outcome = 'valid';
        } on FormatException catch (e) {
          if (e.message != 'stale') rethrow;
          outcome = 'stale';
        }
      case 'remove':
        s.undo(sound!);
        sound = null;
        outcome = 'removed';
    }
    final values = s.dragging
        ? s.preview({'knob': knob(ohms)})
        : s.frame.sample();
    return jsonEncode({
      'amps': amount(values['meter.amps']!, 'A'),
      'hz': sound == null ? null : amount(values['tone.hz']!, 'Hz'),
      'outcome': outcome,
      'dragging': s.dragging,
    });
  }

  dispatchBench = dispatch.toJS;
  ready();
}
