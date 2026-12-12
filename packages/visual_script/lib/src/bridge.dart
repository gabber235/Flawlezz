// Exposes the kit's visual data model (package:visual_kit/board.dart) to
// interpreted tutor code as `package:visual/visual.dart`.
//
// Interpreted code only constructs these objects and reads a Frame and
// points, so no interpreted class ever subclasses ours. That keeps the
// bridge one generic wrapper and one declaration table. The pattern follows
// the dart_eval spike (commit e405ee0, lib/fz/bridge.dart).

import 'package:dart_eval/dart_eval_bridge.dart';
import 'package:dart_eval/stdlib/core.dart';
// ignore: implementation_imports
import 'package:dart_eval/src/eval/runtime/typed/typed_interop.dart';
import 'package:visual_kit/board.dart' as b;

import 'guard.dart';

const visualLibrary = 'package:visual/visual.dart';

BridgeTypeRef _t(String name) =>
    BridgeTypeRef(BridgeTypeSpec(visualLibrary, name));
BridgeTypeAnnotation _a(String name, {bool nullable = false}) =>
    BridgeTypeAnnotation(_t(name), nullable: nullable);
BridgeTypeAnnotation _core(BridgeTypeSpec spec, {bool nullable = false}) =>
    BridgeTypeAnnotation(BridgeTypeRef(spec), nullable: nullable);
BridgeTypeAnnotation _listOf(BridgeTypeAnnotation item) =>
    BridgeTypeAnnotation(BridgeTypeRef(CoreTypes.list, [item]));

final _str = _core(CoreTypes.string);
final _strN = _core(CoreTypes.string, nullable: true);
final _num = _core(CoreTypes.num);
final _numN = _core(CoreTypes.num, nullable: true);
final _int = _core(CoreTypes.int);
final _double = _core(CoreTypes.double);
final _bool = _core(CoreTypes.bool);
final _obj = _core(CoreTypes.object);
final _dyn = _core(CoreTypes.dynamic);
final _pt = _a('P');
final _ptN = _a('P', nullable: true);

/// A parameter: required positional by default; [named] for a named one,
/// [optional] when it may be left out.
class _P {
  const _P(this.name, this.type, {this.named = false, this.optional = false});
  final String name;
  final BridgeTypeAnnotation type;
  final bool named, optional;
}

_P _pos(String n, BridgeTypeAnnotation t) => _P(n, t);
_P _req(String n, BridgeTypeAnnotation t) => _P(n, t, named: true);
_P _opt(String n, BridgeTypeAnnotation t) =>
    _P(n, t, named: true, optional: true);

/// Reads argument [i] of [count] from dart_eval's register calling
/// convention as a plain host value: R and S hold arguments 0 and 1; with
/// exactly three arguments C is the third, with more it lists 2..n-1.
Object? _arg(Runtime rt, Object? r, Object? s, Object? c, int i, int count) {
  final Object? raw;
  if (i == 0) {
    raw = r;
  } else if (i == 1) {
    raw = s;
  } else if (count == 3) {
    raw = c;
  } else {
    final rest = c as List;
    raw = i - 2 < rest.length ? rest[i - 2] : null;
  }
  return TypedInterop.exportExternal(raw, runtime: rt);
}

List<T> _list<T>(Object? v) => v == null ? <T>[] : (v as List).cast<T>();

/// A host object handed to interpreted code.
class VisualValue implements $Instance {
  VisualValue(this.type, this.$value);
  final String type;
  @override
  final Object $value;
  @override
  Object get $reified => $value;
  @override
  int $getRuntimeType(Runtime runtime) =>
      runtime.lookupType(BridgeTypeSpec(visualLibrary, type));

  @override
  $Value? $getProperty(Runtime runtime, String identifier) {
    final v = $value;
    if (v is b.Frame) {
      switch (identifier) {
        case 'step':
          return $int(v.step);
        case 'number':
          return $Function(
            (rt, t, r, s, c) =>
                $double(v.number(_arg(rt, r, s, c, 0, 1) as String)),
          );
        case 'integer':
          return $Function(
            (rt, t, r, s, c) =>
                $int(v.integer(_arg(rt, r, s, c, 0, 1) as String)),
          );
      }
    }
    if (v is b.P) {
      if (identifier == 'x') return $double(v.x);
      if (identifier == 'y') return $double(v.y);
    }
    return $Object(v).$getProperty(runtime, identifier);
  }

  @override
  void $setProperty(Runtime runtime, String identifier, $Value value) =>
      throw UnsupportedError('$type objects cannot be changed');
}

class _Ctor {
  _Ctor(this.params, this.make);
  final List<_P> params;
  final Object Function(Map<String, Object?> a) make;
}

class _Cls {
  _Cls(
    this.name, {
    this.parent,
    this.ctor,
    this.isAbstract = false,
    this.methods = const {},
    this.getters = const {},
  });
  final String name;
  final String? parent;
  final bool isAbstract;
  final _Ctor? ctor;
  final Map<String, BridgeFunctionDef> methods;
  final Map<String, BridgeTypeAnnotation> getters;

  BridgeClassDef get def => BridgeClassDef(
    BridgeClassType(
      _t(name),
      isAbstract: isAbstract,
      $extends: parent == null ? null : _t(parent!),
    ),
    constructors: {
      if (ctor case final c?)
        '': BridgeConstructorDef(
          BridgeFunctionDef(
            returns: _a(name),
            params: [
              for (final p in c.params)
                if (!p.named) BridgeParameter(p.name, p.type, p.optional),
            ],
            namedParams: [
              for (final p in c.params)
                if (p.named) BridgeParameter(p.name, p.type, p.optional),
            ],
          ),
        ),
    },
    methods: {for (final e in methods.entries) e.key: BridgeMethodDef(e.value)},
    getters: {
      for (final e in getters.entries)
        e.key: BridgeMethodDef(BridgeFunctionDef(returns: e.value)),
    },
    wrap: true,
  );
}

_Cls _cls(
  String name,
  List<_P> params,
  Object Function(Map<String, Object?> a) make, {
  String? parent,
}) => _Cls(name, parent: parent, ctor: _Ctor(params, make));

String _s(Map<String, Object?> a, String k, String d) => (a[k] as String?) ?? d;
bool _bo(Map<String, Object?> a, String k, bool d) => (a[k] as bool?) ?? d;

final List<_Cls> _classes = [
  _Cls('Part', isAbstract: true),
  _Cls('Thing', isAbstract: true),
  _Cls('Shape', isAbstract: true),
  _Cls(
    'Frame',
    getters: {'step': _int},
    methods: {
      'number': BridgeFunctionDef(
        returns: _double,
        params: [BridgeParameter('id', _str, false)],
      ),
      'integer': BridgeFunctionDef(
        returns: _int,
        params: [BridgeParameter('id', _str, false)],
      ),
    },
  ),
  _Cls(
    'P',
    getters: {'x': _double, 'y': _double},
    ctor: _Ctor([
      _pos('x', _num),
      _pos('y', _num),
    ], (a) => b.P(a['x'] as num, a['y'] as num)),
  ),
  _cls(
    'Visual',
    [
      _req('title', _str),
      _opt('steps', _listOf(_str)),
      _opt('inputs', _listOf(_a('Input'))),
      _opt('look', _str),
    ],
    (a) => b.Visual(
      title: a['title'] as String,
      steps: _list<String>(a['steps']),
      inputs: _list<b.Input>(a['inputs']),
      look: _s(a, 'look', 'studio'),
    ),
  ),
  _cls(
    'Input',
    [
      _pos('id', _str),
      _pos('label', _str),
      _pos('value', _num),
      _opt('min', _numN),
      _opt('max', _numN),
      _opt('step', _numN),
      _opt('unit', _strN),
    ],
    (a) => b.Input(
      a['id'] as String,
      a['label'] as String,
      a['value'] as num,
      min: (a['min'] as num?) ?? 0,
      max: (a['max'] as num?) ?? 10,
      step: (a['step'] as num?) ?? 0,
      unit: _s(a, 'unit', ''),
    ),
  ),
  _cls(
    'Scene',
    [
      _req('caption', _str),
      _opt('parts', _listOf(_a('Part'))),
      _opt('values', _listOf(_a('Value'))),
    ],
    (a) => b.Scene(
      caption: a['caption'] as String,
      parts: _list<b.Part>(a['parts']),
      values: _list<b.Value>(a['values']),
    ),
  ),
  _cls(
    'Value',
    [
      _pos('label', _str),
      _pos('value', _obj),
      _opt('unit', _strN),
      _opt('tone', _strN),
    ],
    (a) => b.Value(
      a['label'] as String,
      a['value']!,
      unit: _s(a, 'unit', ''),
      tone: _s(a, 'tone', 'main'),
    ),
  ),
  _cls(
    'Diagram',
    parent: 'Part',
    [
      _opt('things', _listOf(_a('Thing'))),
      _opt('links', _listOf(_a('Link'))),
      _opt('tokens', _listOf(_a('Token'))),
      _opt('groups', _listOf(_a('Group'))),
      _opt('layout', _strN),
    ],
    (a) => b.Diagram(
      things: _list<b.Thing>(a['things']),
      links: _list<b.Link>(a['links']),
      tokens: _list<b.Token>(a['tokens']),
      groups: _list<b.Group>(a['groups']),
      layout: _s(a, 'layout', 'right'),
    ),
  ),
  _cls(
    'Node',
    parent: 'Thing',
    [
      _pos('id', _str),
      _pos('label', _str),
      _opt('at', _ptN),
      _opt('sub', _strN),
      _opt('shape', _strN),
      _opt('tone', _strN),
      _opt('grab', _strN),
    ],
    (a) => b.Node(
      a['id'] as String,
      a['label'] as String,
      at: a['at'] as b.P?,
      sub: _s(a, 'sub', ''),
      shape: _s(a, 'shape', 'box'),
      tone: _s(a, 'tone', 'main'),
      grab: a['grab'] as String?,
    ),
  ),
  _cls(
    'Prop',
    parent: 'Thing',
    [
      _pos('id', _str),
      _pos('kind', _str),
      _opt('label', _strN),
      _opt('at', _ptN),
      _opt('size', _numN),
      _opt('tone', _strN),
      _opt('grab', _strN),
    ],
    (a) => b.Prop(
      a['id'] as String,
      a['kind'] as String,
      label: _s(a, 'label', ''),
      at: a['at'] as b.P?,
      size: (a['size'] as num?) ?? 1,
      tone: _s(a, 'tone', 'main'),
      grab: a['grab'] as String?,
    ),
  ),
  _cls(
    'Subject',
    parent: 'Thing',
    [
      _pos('id', _str),
      _pos('name', _str),
      _opt('label', _strN),
      _opt('at', _ptN),
      _opt('size', _numN),
      _opt('tone', _strN),
      _opt('grab', _strN),
      _opt('spots', _listOf(_a('Spot'))),
      _opt('params', _listOf(_a('Param'))),
    ],
    (a) => b.Subject(
      a['id'] as String,
      a['name'] as String,
      label: _s(a, 'label', ''),
      at: a['at'] as b.P?,
      size: (a['size'] as num?) ?? 1,
      tone: _s(a, 'tone', 'main'),
      grab: a['grab'] as String?,
      spots: _list<b.Spot>(a['spots']),
      params: _list<b.Param>(a['params']),
    ),
  ),
  _cls(
    'Spot',
    [_pos('part', _str), _opt('label', _strN), _opt('tone', _strN)],
    (a) => b.Spot(
      a['part'] as String,
      label: _s(a, 'label', ''),
      tone: _s(a, 'tone', 'accent'),
    ),
  ),
  _cls('Param', [
    _pos('name', _str),
    _pos('value', _num),
  ], (a) => b.Param(a['name'] as String, a['value'] as num)),
  _cls(
    'Atom',
    parent: 'Thing',
    [
      _pos('id', _str),
      _pos('element', _str),
      _opt('at', _ptN),
      _opt('tone', _strN),
      _opt('grab', _strN),
    ],
    (a) => b.Atom(
      a['id'] as String,
      a['element'] as String,
      at: a['at'] as b.P?,
      tone: _s(a, 'tone', ''),
      grab: a['grab'] as String?,
    ),
  ),
  _cls(
    'Blob',
    parent: 'Thing',
    [
      _pos('id', _str),
      _opt('label', _strN),
      _opt('at', _ptN),
      _opt('w', _numN),
      _opt('h', _numN),
      _opt('tone', _strN),
      _opt('grab', _strN),
    ],
    (a) => b.Blob(
      a['id'] as String,
      label: _s(a, 'label', ''),
      at: a['at'] as b.P?,
      w: (a['w'] as num?) ?? 2,
      h: (a['h'] as num?) ?? 1.4,
      tone: _s(a, 'tone', 'main'),
      grab: a['grab'] as String?,
    ),
  ),
  _cls(
    'Link',
    [
      _pos('from', _str),
      _pos('to', _str),
      _opt('label', _strN),
      _opt('style', _strN),
      _opt('tone', _strN),
      _opt('bend', _numN),
    ],
    (a) => b.Link(
      a['from'] as String,
      a['to'] as String,
      label: _s(a, 'label', ''),
      style: _s(a, 'style', 'arrow'),
      tone: _s(a, 'tone', 'muted'),
      bend: (a['bend'] as num?) ?? 0,
    ),
  ),
  _cls(
    'Token',
    [
      _pos('id', _str),
      _pos('from', _str),
      _pos('to', _str),
      _opt('at', _numN),
      _opt('label', _strN),
      _opt('tone', _strN),
    ],
    (a) => b.Token(
      a['id'] as String,
      a['from'] as String,
      a['to'] as String,
      at: a['at'] as num?,
      label: _s(a, 'label', ''),
      tone: _s(a, 'tone', 'accent'),
    ),
  ),
  _cls(
    'Group',
    [
      _pos('id', _str),
      _opt('label', _strN),
      _opt('around', _listOf(_str)),
      _opt('tone', _strN),
    ],
    (a) => b.Group(
      a['id'] as String,
      label: _s(a, 'label', ''),
      around: _list<String>(a['around']),
      tone: _s(a, 'tone', 'muted'),
    ),
  ),
  _cls(
    'Chart',
    parent: 'Part',
    [
      _req('x', _a('Axis')),
      _req('y', _a('Axis')),
      _opt('lines', _listOf(_a('Line'))),
      _opt('dots', _listOf(_a('Dot'))),
      _opt('arrows', _listOf(_a('Arrow'))),
      _opt('ground', _core(CoreTypes.bool, nullable: true)),
    ],
    (a) => b.Chart(
      x: a['x'] as b.Axis,
      y: a['y'] as b.Axis,
      lines: _list<b.Line>(a['lines']),
      dots: _list<b.Dot>(a['dots']),
      arrows: _list<b.Arrow>(a['arrows']),
      ground: _bo(a, 'ground', false),
    ),
  ),
  _cls(
    'Axis',
    [
      _pos('label', _str),
      _pos('min', _num),
      _pos('max', _num),
      _opt('unit', _strN),
    ],
    (a) => b.Axis(
      a['label'] as String,
      a['min'] as num,
      a['max'] as num,
      unit: _s(a, 'unit', ''),
    ),
  ),
  _cls(
    'Line',
    [
      _pos('id', _str),
      _pos('points', _listOf(_pt)),
      _opt('label', _strN),
      _opt('tone', _strN),
      _opt('dashed', _core(CoreTypes.bool, nullable: true)),
      _opt('fill', _core(CoreTypes.bool, nullable: true)),
    ],
    (a) => b.Line(
      a['id'] as String,
      _list<b.P>(a['points']),
      label: _s(a, 'label', ''),
      tone: _s(a, 'tone', 'main'),
      dashed: _bo(a, 'dashed', false),
      fill: _bo(a, 'fill', false),
    ),
  ),
  _cls(
    'Dot',
    [
      _pos('id', _str),
      _pos('at', _pt),
      _opt('label', _strN),
      _opt('tone', _strN),
      _opt('grab', _strN),
    ],
    (a) => b.Dot(
      a['id'] as String,
      a['at'] as b.P,
      label: _s(a, 'label', ''),
      tone: _s(a, 'tone', 'accent'),
      grab: a['grab'] as String?,
    ),
  ),
  _cls(
    'Arrow',
    [
      _pos('id', _str),
      _pos('from', _pt),
      _pos('to', _pt),
      _opt('label', _strN),
      _opt('tone', _strN),
      _opt('grab', _strN),
    ],
    (a) => b.Arrow(
      a['id'] as String,
      a['from'] as b.P,
      a['to'] as b.P,
      label: _s(a, 'label', ''),
      tone: _s(a, 'tone', 'accent'),
      grab: a['grab'] as String?,
    ),
  ),
  _cls(
    'Timeline',
    parent: 'Part',
    [
      _req('from', _num),
      _req('to', _num),
      _opt('events', _listOf(_a('Event'))),
      _opt('spans', _listOf(_a('Span'))),
      _opt('now', _numN),
      _opt('unit', _strN),
    ],
    (a) => b.Timeline(
      from: a['from'] as num,
      to: a['to'] as num,
      events: _list<b.Event>(a['events']),
      spans: _list<b.Span>(a['spans']),
      now: a['now'] as num?,
      unit: _s(a, 'unit', ''),
    ),
  ),
  _cls(
    'Event',
    [
      _pos('id', _str),
      _pos('at', _num),
      _pos('label', _str),
      _opt('tone', _strN),
    ],
    (a) => b.Event(
      a['id'] as String,
      a['at'] as num,
      a['label'] as String,
      tone: _s(a, 'tone', 'main'),
    ),
  ),
  _cls(
    'Span',
    [
      _pos('id', _str),
      _pos('from', _num),
      _pos('to', _num),
      _pos('label', _str),
      _opt('tone', _strN),
    ],
    (a) => b.Span(
      a['id'] as String,
      a['from'] as num,
      a['to'] as num,
      a['label'] as String,
      tone: _s(a, 'tone', 'other'),
    ),
  ),
  _cls(
    'Bars',
    parent: 'Part',
    [
      _pos('bars', _listOf(_a('Bar'))),
      _opt('max', _numN),
      _opt('unit', _strN),
      _opt('title', _strN),
    ],
    (a) => b.Bars(
      _list<b.Bar>(a['bars']),
      max: a['max'] as num?,
      unit: _s(a, 'unit', ''),
      title: _s(a, 'title', ''),
    ),
  ),
  _cls(
    'Bar',
    [
      _pos('id', _str),
      _pos('value', _num),
      _opt('label', _strN),
      _opt('tone', _strN),
    ],
    (a) => b.Bar(
      a['id'] as String,
      a['value'] as num,
      label: _s(a, 'label', ''),
      tone: _s(a, 'tone', 'main'),
    ),
  ),
  _cls('Sketch', parent: 'Part', [
    _pos('shapes', _listOf(_a('Shape'))),
  ], (a) => b.Sketch(_list<b.Shape>(a['shapes']))),
  _cls(
    'Circle',
    parent: 'Shape',
    [
      _pos('id', _str),
      _pos('at', _pt),
      _pos('r', _num),
      _opt('tone', _strN),
      _opt('fill', _core(CoreTypes.bool, nullable: true)),
      _opt('grab', _strN),
    ],
    (a) => b.Circle(
      a['id'] as String,
      a['at'] as b.P,
      a['r'] as num,
      tone: _s(a, 'tone', 'main'),
      fill: _bo(a, 'fill', true),
      grab: a['grab'] as String?,
    ),
  ),
  _cls(
    'Rect',
    parent: 'Shape',
    [
      _pos('id', _str),
      _pos('at', _pt),
      _pos('w', _num),
      _pos('h', _num),
      _opt('tone', _strN),
      _opt('fill', _core(CoreTypes.bool, nullable: true)),
      _opt('grab', _strN),
    ],
    (a) => b.Rect(
      a['id'] as String,
      a['at'] as b.P,
      a['w'] as num,
      a['h'] as num,
      tone: _s(a, 'tone', 'main'),
      fill: _bo(a, 'fill', true),
      grab: a['grab'] as String?,
    ),
  ),
  _cls(
    'Seg',
    parent: 'Shape',
    [
      _pos('id', _str),
      _pos('from', _pt),
      _pos('to', _pt),
      _opt('tone', _strN),
      _opt('arrow', _core(CoreTypes.bool, nullable: true)),
      _opt('dashed', _core(CoreTypes.bool, nullable: true)),
      _opt('grab', _strN),
    ],
    (a) => b.Seg(
      a['id'] as String,
      a['from'] as b.P,
      a['to'] as b.P,
      tone: _s(a, 'tone', 'main'),
      arrow: _bo(a, 'arrow', false),
      dashed: _bo(a, 'dashed', false),
      grab: a['grab'] as String?,
    ),
  ),
  _cls(
    'Poly',
    parent: 'Shape',
    [
      _pos('id', _str),
      _pos('points', _listOf(_pt)),
      _opt('tone', _strN),
      _opt('closed', _core(CoreTypes.bool, nullable: true)),
      _opt('fill', _core(CoreTypes.bool, nullable: true)),
    ],
    (a) => b.Poly(
      a['id'] as String,
      _list<b.P>(a['points']),
      tone: _s(a, 'tone', 'main'),
      closed: _bo(a, 'closed', false),
      fill: _bo(a, 'fill', false),
    ),
  ),
  _cls(
    'Label',
    parent: 'Shape',
    [
      _pos('id', _str),
      _pos('at', _pt),
      _pos('text', _str),
      _opt('tone', _strN),
      _opt('big', _core(CoreTypes.bool, nullable: true)),
    ],
    (a) => b.Label(
      a['id'] as String,
      a['at'] as b.P,
      a['text'] as String,
      tone: _s(a, 'tone', 'main'),
      big: _bo(a, 'big', false),
    ),
  ),
];

/// The names tutor code can use, for error messages.
final bridgedNames = {for (final c in _classes) c.name};

class VisualPlugin implements EvalPlugin {
  @override
  String get identifier => 'package:visual';

  @override
  void configureForCompile(BridgeDeclarationRegistry registry) {
    for (final c in _classes) {
      registry.defineBridgeClass(c.def);
    }
    registry.defineBridgeTopLevelFunction(
      BridgeFunctionDeclaration(
        visualLibrary,
        'vzTick',
        BridgeFunctionDef(returns: _bool),
      ),
    );
    registry.defineBridgeTopLevelFunction(
      BridgeFunctionDeclaration(
        visualLibrary,
        'vzPass',
        BridgeFunctionDef(
          returns: _dyn,
          params: [BridgeParameter('x', _dyn, false)],
        ),
      ),
    );
  }

  @override
  void configureForRuntime(Runtime runtime) {
    runtime.registerBridgeFuncRegisters(
      visualLibrary,
      'vzTick',
      (rt, r, s, c) => $bool(Guard.tick()),
    );
    runtime.registerBridgeFuncRegisters(visualLibrary, 'vzPass', (rt, r, s, c) {
      Guard.tick();
      return r as $Value?;
    });
    for (final c in _classes) {
      final ctor = c.ctor;
      if (ctor == null) continue;
      final count = ctor.params.length;
      runtime.registerBridgeFuncRegisters(visualLibrary, '${c.name}.', (
        rt,
        r,
        s,
        cc,
      ) {
        final args = <String, Object?>{
          for (final (i, p) in ctor.params.indexed)
            p.name: _arg(rt, r, s, cc, i, count),
        };
        try {
          return VisualValue(c.name, ctor.make(args));
        } on TypeError catch (err) {
          // dart_eval does not check argument types against bridged
          // signatures when compiling, so say which call got what.
          final got = [
            for (final e in args.entries)
              '${e.key}: ${e.value == null ? 'null' : _typeName(e.value!)}',
          ].join(', ');
          throw ArgumentError('${c.name}($got): $err');
        }
      });
    }
  }
}

String _typeName(Object v) => switch (v) {
  String() => 'String',
  int() => 'int',
  double() => 'double',
  bool() => 'bool',
  List() => 'List',
  _ => v.runtimeType.toString(),
};

/// Wraps a frame for passing into interpreted `frame(Frame f)`.
VisualValue wrapFrame(b.Frame f) => VisualValue('Frame', f);
