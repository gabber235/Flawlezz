// The self check of a visual's data: every mistake a tutor program can make
// in what it returns, said so the tutor can fix it without seeing the stage.
// Pure Dart, like the model.

import 'model.dart';
import '../library/entry.dart';

/// Problems with what [visual] declares. Empty when it is sound.
List<String> checkVisual(Visual visual) {
  final out = <String>[];
  if (visual.title.trim().isEmpty) out.add('The visual needs a title.');
  if (visual.steps.length > 12) {
    out.add(
      'The visual has ${visual.steps.length} steps; keep it to 12 or fewer.',
    );
  }
  for (final (i, s) in visual.steps.indexed) {
    if (s.trim().isEmpty) out.add('Step name ${i + 1} is empty.');
    if (s.length > 40) {
      out.add(
        'Step name "$s" has ${s.length} characters; keep step names to 40.',
      );
    }
  }
  _oneOf(out, 'Visual look', visual.look, looks);
  final seen = <String>{};
  for (final input in visual.inputs) {
    if (!seen.add(input.id)) out.add('Two inputs have the id "${input.id}".');
    if (!(input.min < input.max)) {
      out.add(
        'Input "${input.id}": min ${_n(input.min)} must be below max ${_n(input.max)}.',
      );
    } else if (input.value < input.min || input.value > input.max) {
      out.add(
        'Input "${input.id}": its value ${_n(input.value)} is outside '
        '${_n(input.min)} to ${_n(input.max)}.',
      );
    }
  }
  return out;
}

/// Problems with the scene for [step] (counted from 0). Empty when sound.
List<String> checkScene(
  Visual visual,
  Scene scene,
  int step, {
  Library? library,
}) {
  final lib = library ?? Library.empty;
  final out = <String>[];
  final inputs = {for (final i in visual.inputs) i.id};
  final ids = <String>{};
  void id(String kind, String id) {
    if (id.trim().isEmpty) {
      out.add('A $kind has an empty id.');
    } else if (!ids.add(id)) {
      out.add(
        'Two things have the id "$id"; every id in a scene must be unique.',
      );
    }
  }

  void grab(String what, String? g) {
    if (g != null && !inputs.contains(g)) {
      out.add(
        '$what grabs "$g", which is not an input. '
        'Inputs: ${inputs.isEmpty ? 'none' : inputs.join(', ')}.',
      );
    }
  }

  void text(String what, String t, int max) {
    if (t.length > max) {
      out.add(
        '$what "$t" has ${t.length} characters; keep it to $max or shorten it.',
      );
    }
  }

  if (scene.caption.trim().isEmpty) out.add('The caption is empty.');
  text('The caption', scene.caption, 180);
  if (scene.parts.isEmpty && scene.values.isEmpty) {
    out.add('The scene has nothing to draw: give it at least one part.');
  }
  if (scene.parts.length > 3) {
    out.add(
      'The scene has ${scene.parts.length} parts; at most 3 fit side by side.',
    );
  }
  if (scene.values.length > 4) {
    out.add('The scene has ${scene.values.length} values; show at most 4.');
  }
  for (final v in scene.values) {
    text('Value label', v.label, 20);
    _oneOf(out, 'Value "${v.label}" tone', v.tone, tones);
    final x = v.value;
    if (x is String) {
      text('Value "${v.label}"', x, 24);
    } else if (x is num) {
      if (!x.isFinite) out.add('Value "${v.label}" is $x; it must be finite.');
    } else {
      out.add('Value "${v.label}" must be a number or a short text.');
    }
  }

  for (final part in scene.parts) {
    switch (part) {
      case Diagram d:
        _oneOf(out, 'Diagram layout', d.layout, layouts);
        final placed = d.things.where((t) => t.at != null).length;
        if (placed != 0 && placed != d.things.length) {
          final loose = d.things.where((t) => t.at == null).map((t) => t.id);
          out.add(
            'Some things in a diagram have "at" and some do not '
            '(${loose.take(4).join(', ')} have none). Give every thing an '
            '"at", or leave it out on all and let the layout place them.',
          );
        }
        final things = {for (final t in d.things) t.id: t};
        for (final t in d.things) {
          id('thing', t.id);
          _finite(out, 'Thing "${t.id}"', t.at);
          _oneOf(out, 'Thing "${t.id}" tone', t.tone, {...tones, ''});
          grab('Thing "${t.id}"', t.grab);
          switch (t) {
            case Node n:
              text('Node label', n.label, 24);
              text('Node sub', n.sub, 24);
              _oneOf(out, 'Node "${n.id}" shape', n.shape, nodeShapes);
            case Prop p:
              text('Prop label', p.label, 28);
              _oneOf(out, 'Prop "${p.id}" kind', p.kind, propKinds);
              if (p.size < .5 || p.size > 3) {
                out.add(
                  'Prop "${p.id}" size ${_n(p.size)} is outside 0.5 to 3.',
                );
              }
            case Subject sj:
              text('Subject label', sj.label, 28);
              final size = sj.size;
              if (size != null && (size < .5 || size > 4)) {
                out.add(
                  'Subject "${sj.id}" size ${_n(size)} is outside 0.5 to 4.',
                );
              }
              final art = lib.art(sj.name);
              if (art == null) {
                out.add(
                  'Subject "${sj.id}": the library has no subject "${sj.name}". '
                  'Use a name search_library returned, or draw it with Prop, '
                  'Node and Blob.',
                );
                break;
              }
              for (final sp in sj.spots) {
                text('Spot label', sp.label, 28);
                _oneOf(out, 'Spot "${sp.part}" tone', sp.tone, tones);
                if (!art.parts.containsKey(sp.part)) {
                  out.add(
                    'Subject "${sj.id}" (${sj.name}) has no part "${sp.part}". '
                    'Parts: ${_list(art.parts.keys)}.',
                  );
                }
              }
              for (final pa in sj.params) {
                final def = art.params[pa.name];
                if (def == null) {
                  out.add(
                    'Subject "${sj.id}" (${sj.name}) has no param "${pa.name}". '
                    'Params: ${art.params.isEmpty ? 'none' : _list(art.params.keys)}.',
                  );
                } else if (!pa.value.isFinite) {
                  out.add('Param "${pa.name}" of "${sj.id}" must be finite.');
                }
              }
            case Atom a:
              if (!RegExp(r'^[A-Z][a-z]?$').hasMatch(a.element)) {
                out.add(
                  'Atom "${a.id}" element "${a.element}" must be a symbol like '
                  'H, C, O or Na.',
                );
              }
            case Blob b:
              text('Blob label', b.label, 28);
              if (b.w <= 0 || b.h <= 0) {
                out.add('Blob "${b.id}" needs a positive w and h.');
              }
          }
        }
        final linked = <String>{};
        for (final l in d.links) {
          for (final end in [l.from, l.to]) {
            final dot = end.indexOf('.');
            if (dot > 0) {
              final owner = things[end.substring(0, dot)];
              final name = end.substring(dot + 1);
              final art = owner is Subject ? lib.art(owner.name) : null;
              if (owner == null) {
                out.add(
                  'Link from "${l.from}" to "${l.to}": no thing has id '
                  '"${end.substring(0, dot)}". Things: ${_list(things.keys)}.',
                );
              } else if (owner is! Subject) {
                out.add(
                  'Link end "$end": only a Subject has anchors; '
                  '"${owner.id}" is not one.',
                );
              } else if (art != null && art.point(name) == null) {
                out.add(
                  'Link end "$end": ${owner.name} has no part or anchor '
                  '"$name". It has: ${_list({...art.anchors.keys, ...art.parts.keys})}.',
                );
              }
              continue;
            }
            if (!things.containsKey(end)) {
              out.add(
                'Link from "${l.from}" to "${l.to}": no thing has id "$end". '
                'Things: ${_list(things.keys)}.',
              );
            }
          }
          if (l.from == l.to) out.add('Link from "${l.from}" to itself.');
          text('Link label', l.label, 20);
          _oneOf(
            out,
            'Link "${l.from}" to "${l.to}" style',
            l.style,
            linkStyles,
          );
          _oneOf(out, 'Link "${l.from}" to "${l.to}" tone', l.tone, tones);
          linked
            ..add('${l.from}>${l.to}')
            ..add('${l.to}>${l.from}');
        }
        for (final k in d.tokens) {
          id('token', k.id);
          text('Token label', k.label, 8);
          _oneOf(out, 'Token "${k.id}" tone', k.tone, tones);
          if (!linked.contains('${k.from}>${k.to}')) {
            out.add(
              'Token "${k.id}" travels from "${k.from}" to "${k.to}", but no '
              'link joins them. Add Link(\'${k.from}\', \'${k.to}\').',
            );
          }
          final at = k.at;
          if (at != null && (at < 0 || at > 1 || !at.isFinite)) {
            out.add('Token "${k.id}" at ${_n(at)} must be from 0 to 1.');
          }
        }
        for (final g in d.groups) {
          id('group', g.id);
          text('Group label', g.label, 24);
          _oneOf(out, 'Group "${g.id}" tone', g.tone, tones);
          if (g.around.isEmpty) out.add('Group "${g.id}" is around nothing.');
          for (final a in g.around) {
            if (!things.containsKey(a)) {
              out.add(
                'Group "${g.id}" is around "$a", which is not a thing. '
                'Things: ${_list(things.keys)}.',
              );
            }
          }
        }
      case Chart c:
        for (final (name, a) in [('x', c.x), ('y', c.y)]) {
          text('Axis label', a.label, 24);
          if (!(a.min < a.max)) {
            out.add(
              'The $name axis "${a.label}" needs min below max '
              '(${_n(a.min)}, ${_n(a.max)}).',
            );
          }
        }
        bool inside(P p) =>
            p.x >= c.x.min - (c.x.max - c.x.min) * .02 &&
            p.x <= c.x.max + (c.x.max - c.x.min) * .02 &&
            p.y >= c.y.min - (c.y.max - c.y.min) * .02 &&
            p.y <= c.y.max + (c.y.max - c.y.min) * .02;
        String range() =>
            'x ${_n(c.x.min)} to ${_n(c.x.max)}, y ${_n(c.y.min)} to ${_n(c.y.max)}';
        for (final l in c.lines) {
          id('line', l.id);
          text('Line label', l.label, 20);
          _oneOf(out, 'Line "${l.id}" tone', l.tone, tones);
          if (l.points.length < 2) {
            out.add('Line "${l.id}" needs at least 2 points.');
          }
          for (final p in l.points) {
            if (!p.x.isFinite || !p.y.isFinite) {
              out.add('Line "${l.id}" has a point that is not finite: $p.');
              break;
            }
          }
        }
        for (final d in c.dots) {
          id('dot', d.id);
          text('Dot label', d.label, 20);
          _oneOf(out, 'Dot "${d.id}" tone', d.tone, tones);
          grab('Dot "${d.id}"', d.grab);
          _finite(out, 'Dot "${d.id}"', d.at);
          if (d.at.x.isFinite && d.at.y.isFinite && !inside(d.at)) {
            out.add(
              'Dot "${d.id}" at ${d.at} is outside the chart (${range()}). '
              'Widen the axes or keep the dot inside.',
            );
          }
        }
        for (final a in c.arrows) {
          id('arrow', a.id);
          text('Arrow label', a.label, 20);
          _oneOf(out, 'Arrow "${a.id}" tone', a.tone, tones);
          grab('Arrow "${a.id}"', a.grab);
          for (final p in [a.from, a.to]) {
            _finite(out, 'Arrow "${a.id}"', p);
            if (p.x.isFinite && p.y.isFinite && !inside(p)) {
              out.add(
                'Arrow "${a.id}" point $p is outside the chart (${range()}).',
              );
            }
          }
        }
      case Timeline t:
        if (!(t.from < t.to)) {
          out.add('Timeline needs from below to (${_n(t.from)}, ${_n(t.to)}).');
        }
        if (t.events.length > 10) {
          out.add('Timeline has ${t.events.length} events; show at most 10.');
        }
        for (final e in t.events) {
          id('event', e.id);
          text('Event label', e.label, 24);
          _oneOf(out, 'Event "${e.id}" tone', e.tone, tones);
          if (e.at < t.from || e.at > t.to) {
            out.add(
              'Event "${e.id}" at ${_n(e.at)} is outside the timeline '
              '(${_n(t.from)} to ${_n(t.to)}).',
            );
          }
        }
        for (final s in t.spans) {
          id('span', s.id);
          text('Span label', s.label, 24);
          _oneOf(out, 'Span "${s.id}" tone', s.tone, tones);
          if (!(s.from < s.to) || s.from < t.from || s.to > t.to) {
            out.add(
              'Span "${s.id}" ${_n(s.from)} to ${_n(s.to)} must run forwards '
              'inside the timeline.',
            );
          }
        }
      case Bars b:
        if (b.bars.isEmpty) out.add('Bars has no bars.');
        if (b.bars.length > 16) {
          out.add('Bars has ${b.bars.length} bars; show at most 16.');
        }
        text('Bars title', b.title, 28);
        for (final x in b.bars) {
          id('bar', x.id);
          text('Bar label', x.label, 10);
          _oneOf(out, 'Bar "${x.id}" tone', x.tone, tones);
          if (!x.value.isFinite || x.value < 0) {
            out.add('Bar "${x.id}" value ${_n(x.value)} must be 0 or more.');
          }
          final max = b.max;
          if (max != null && x.value > max * 1.001) {
            out.add(
              'Bar "${x.id}" value ${_n(x.value)} is above the max ${_n(max)}.',
            );
          }
        }
      case Sketch s:
        bool inBox(P p) => p.x >= 0 && p.x <= 160 && p.y >= 0 && p.y <= 100;
        for (final sh in s.shapes) {
          id('shape', sh.id);
          _oneOf(out, 'Shape "${sh.id}" tone', sh.tone, tones);
          grab('Shape "${sh.id}"', sh.grab);
          final pts = switch (sh) {
            Circle c => [c.at],
            Rect r => [r.at, P(r.at.x + r.w, r.at.y + r.h)],
            Seg g => [g.from, g.to],
            Poly p => p.points,
            Label l => [l.at],
          };
          for (final p in pts) {
            if (!p.x.isFinite || !p.y.isFinite || !inBox(p)) {
              out.add(
                'Shape "${sh.id}" point $p is outside the sketch box '
                '(0 to 160 across, 0 to 100 down).',
              );
              break;
            }
          }
          if (sh is Label) text('Label', sh.text, 40);
        }
    }
  }
  return [for (final p in out) 'Step ${step + 1}: $p'];
}

void _oneOf(List<String> out, String what, String v, Set<String> allowed) {
  if (allowed.contains(v)) return;
  final named = allowed.where((a) => a.isNotEmpty).map((a) => "'$a'");
  final near = _nearest(v, allowed);
  out.add(
    '$what is \'$v\'; use one of ${named.join(', ')}'
    '${near == null ? '' : ' (closest: \'$near\')'}.',
  );
}

String? _nearest(String v, Set<String> allowed) {
  String? best;
  var score = 3;
  for (final a in allowed) {
    final d = _distance(v.toLowerCase(), a);
    if (d < score) {
      score = d;
      best = a;
    }
  }
  return best;
}

int _distance(String a, String b) {
  var prev = List<int>.generate(b.length + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    final cur = [i, ...List<int>.filled(b.length, 0)];
    for (var j = 1; j <= b.length; j++) {
      final cost = a[i - 1] == b[j - 1] ? 0 : 1;
      cur[j] = [
        prev[j] + 1,
        cur[j - 1] + 1,
        prev[j - 1] + cost,
      ].reduce((x, y) => x < y ? x : y);
    }
    prev = cur;
  }
  return prev[b.length];
}

void _finite(List<String> out, String what, P? p) {
  if (p != null && (!p.x.isFinite || !p.y.isFinite)) {
    out.add('$what is at $p; positions must be finite numbers.');
  }
}

String _n(double v) =>
    v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(2);

String _list(Iterable<String> ids) {
  final l = ids.toList();
  return l.isEmpty
      ? 'none'
      : l.length <= 12
      ? l.join(', ')
      : '${l.take(12).join(', ')} and ${l.length - 12} more';
}
