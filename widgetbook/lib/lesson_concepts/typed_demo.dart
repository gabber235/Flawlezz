import 'dart:async';

import 'package:flutter/material.dart';

import 'typed_stage.dart';

const _script = [
  'A sender checks in every 15 seconds. The router forgets it after three missed check-ins. If the sender crashes just after checking in, how long will the router remember it?',
  'Mark the missed check-ins at 15, 30 and 45 seconds. Now suppose the sender crashes 10 seconds after checking in. How much time is left on the same clock?',
  'The clock started at the last check-in, so only 35 seconds remain. Why might a router wait for three misses instead of one?',
  'A single lost packet can look like a crash. Waiting for three misses protects a working connection, but keeps a dead one around for longer.',
];

class TypedDemo extends StatefulWidget {
  const TypedDemo({super.key, this.interrupt = false});

  final bool interrupt;

  @override
  State<TypedDemo> createState() => _TypedDemoState();
}

class _TypedDemoState extends State<TypedDemo> {
  final _turns = <LessonExchange>[];
  Timer? _timer;
  late ReplyPhase _phase;

  @override
  void initState() {
    super.initState();
    _reset();
  }

  void _reset() {
    _turns
      ..clear()
      ..add((request: 'Help me understand soft state.', reply: _script.first));
    _phase = ReplyPhase.ready;
    if (widget.interrupt) {
      _turns.add((
        request: '45 seconds?',
        reply: 'Mark the missed check-ins at 15,',
      ));
      _phase = ReplyPhase.interrupted;
    }
  }

  void _stream() {
    final index = _turns.length - 1;
    final text = _script[index];
    setState(() => _phase = ReplyPhase.writing);
    _timer = Timer.periodic(const Duration(milliseconds: 125), (timer) {
      final turn = _turns[index];
      final end = text.indexOf(' ', turn.reply.length + 1);
      setState(() {
        _turns[index] = (
          request: turn.request,
          reply: end < 0 ? text : text.substring(0, end),
        );
        if (end < 0) {
          timer.cancel();
          _phase = index == _script.length - 1
              ? ReplyPhase.finished
              : ReplyPhase.ready;
        }
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    home: TypedStage(
      title: 'Soft state',
      caption: 'Scripted example',
      turns: List.unmodifiable(_turns),
      phase: _phase,
      onAnswer: (answer) {
        if (_phase != ReplyPhase.ready) return;
        _turns.add((request: answer, reply: ''));
        _stream();
      },
      onReconnect: _stream,
      onRestart: () => setState(_reset),
    ),
  );
}
