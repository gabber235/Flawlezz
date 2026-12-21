import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'look.dart';

typedef LessonExchange = ({String request, String reply});

enum ReplyPhase { ready, writing, interrupted, finished }

class TypedStage extends StatefulWidget {
  const TypedStage({
    super.key,
    required this.title,
    required this.caption,
    required this.turns,
    required this.phase,
    required this.onAnswer,
    required this.onReconnect,
    required this.onRestart,
  }) : assert(turns.length > 0);

  final String title, caption;
  final List<LessonExchange> turns;
  final ReplyPhase phase;
  final ValueChanged<String> onAnswer;
  final VoidCallback onReconnect, onRestart;

  @override
  State<TypedStage> createState() => _TypedStageState();
}

class _TypedStageState extends State<TypedStage> {
  final _draft = TextEditingController();
  bool _open = false;
  int? _past;

  @override
  void dispose() {
    _draft.dispose();
    super.dispose();
  }

  void _send() {
    final answer = _draft.text.trim();
    if (answer.isEmpty || widget.phase != ReplyPhase.ready) return;
    _draft.clear();
    FocusScope.of(context).unfocus();
    widget.onAnswer(answer);
  }

  void _select(int index, bool wide) {
    FocusScope.of(context).unfocus();
    setState(() {
      _past = index == widget.turns.length - 1 ? null : index;
      if (!wide) _open = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final current = _past ?? widget.turns.length - 1;
    return Scaffold(
      backgroundColor: look.paper,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) {
            final wide = box.maxWidth >= 900;
            final compact = box.maxHeight < 460;
            final notebook = _Notebook(
              turns: widget.turns,
              current: current,
              select: (index) => _select(index, wide),
            );
            final page = Column(
              children: [
                Expanded(
                  child: _Page(
                    key: ValueKey(current),
                    turn: widget.turns[current],
                    wide: wide,
                    compact: compact,
                  ),
                ),
                if (widget.turns.length == 1)
                  const SizedBox(height: 18)
                else if (box.maxHeight >= 230 && (!compact || !_open))
                  LayoutBuilder(
                    builder: (context, tape) {
                      final count = math.min(
                        widget.turns.length,
                        math.max(1, (tape.maxWidth - 48) ~/ 80),
                      );
                      final first = (current - count ~/ 2).clamp(
                        0,
                        widget.turns.length - count,
                      );
                      return Row(
                        children: [
                          Text('Turn', style: body(15, look.soft)),
                          for (
                            var index = first;
                            index < first + count;
                            index++
                          )
                            Expanded(
                              child: TextButton(
                                style: TextButton.styleFrom(
                                  minimumSize: const Size(48, 48),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                  ),
                                ),
                                onPressed: () => _select(index, wide),
                                child: Semantics(
                                  selected: current == index,
                                  child: Row(
                                    children: [
                                      Text(
                                        '${index + 1}',
                                        style: body(
                                          16,
                                          current == index
                                              ? look.topicInk(0)
                                              : look.soft,
                                          w: 700,
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Container(
                                          height: 5,
                                          decoration: BoxDecoration(
                                            color: index == current
                                                ? look.topic(0)
                                                : look.line,
                                            borderRadius: BorderRadius.circular(
                                              4,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                if (_open && !wide)
                  Expanded(child: notebook)
                else
                  _controls(look),
              ],
            );
            return Padding(
              padding: EdgeInsets.all(
                wide
                    ? 26
                    : compact
                    ? 6
                    : 14,
              ),
              child: Column(
                children: [
                  if (box.maxHeight >= 230)
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.title,
                                style: display(wide ? 28 : 21, look.ink),
                              ),
                              Text(widget.caption, style: body(14, look.soft)),
                            ],
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () {
                            FocusScope.of(context).unfocus();
                            setState(() => _open = !_open);
                          },
                          icon: Icon(
                            _open ? Icons.close : Icons.menu_book_rounded,
                            color: look.ink,
                          ),
                          label: Text(
                            _open ? 'Close' : 'Notebook',
                            style: body(16, look.ink, w: 650),
                          ),
                        ),
                      ],
                    ),
                  SizedBox(height: compact ? 4 : 18),
                  Expanded(
                    child: Row(
                      children: [
                        Expanded(child: page),
                        if (wide && _open) ...[
                          const SizedBox(width: 20),
                          SizedBox(width: 320, child: notebook),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _controls(Look look) {
    if (_past != null) {
      return TextButton.icon(
        onPressed: () => setState(() => _past = null),
        icon: Icon(Icons.last_page, color: look.ink),
        label: Text('Back to latest', style: body(18, look.ink)),
      );
    }
    return switch (widget.phase) {
      ReplyPhase.writing => SizedBox(
        height: 56,
        child: Center(
          child: Text('Tutor is writing…', style: body(16, look.soft)),
        ),
      ),
      ReplyPhase.interrupted => Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text('Reply interrupted.', style: body(16, look.soft)),
          TextButton(
            onPressed: widget.onReconnect,
            child: Text('Reconnect', style: body(17, look.ink, w: 700)),
          ),
        ],
      ),
      ReplyPhase.finished => TextButton(
        onPressed: () {
          setState(() => _open = false);
          widget.onRestart();
        },
        child: Text('Start again', style: body(18, look.ink)),
      ),
      ReplyPhase.ready => Container(
        decoration: chunk(look),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _draft,
                style: hand(
                  18,
                  look.ink,
                ).copyWith(textBaseline: TextBaseline.alphabetic),
                cursorColor: look.ink,
                maxLines: MediaQuery.viewInsetsOf(context).bottom > 0 ? 1 : 3,
                minLines: 1,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _send(),
                decoration: InputDecoration(
                  border: InputBorder.none,
                  hintText: 'Your answer',
                  hintStyle: hand(18, look.faint),
                ),
              ),
            ),
            ValueListenableBuilder(
              valueListenable: _draft,
              builder: (context, value, _) => IconButton.filled(
                tooltip: 'Send answer',
                style: IconButton.styleFrom(
                  backgroundColor: look.ink,
                  foregroundColor: look.panel,
                  disabledBackgroundColor: look.line,
                  disabledForegroundColor: look.faint,
                ),
                onPressed: value.text.trim().isEmpty ? null : _send,
                icon: const Icon(Icons.arrow_upward_rounded),
              ),
            ),
          ],
        ),
      ),
    };
  }
}

class _Page extends StatelessWidget {
  const _Page({
    super.key,
    required this.turn,
    required this.wide,
    required this.compact,
  });
  final LessonExchange turn;
  final bool wide, compact;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return Container(
      decoration: chunk(look, radius: 26),
      child: LayoutBuilder(
        builder: (context, box) => SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: box.maxHeight),
            child: Align(
              alignment: Alignment.topCenter,
              child: Container(
                width: double.infinity,
                constraints: const BoxConstraints(maxWidth: 820),
                margin: EdgeInsets.only(top: compact ? 0 : box.maxHeight * .08),
                padding: EdgeInsets.all(
                  wide
                      ? 46
                      : compact
                      ? 14
                      : 24,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 4, right: 10),
                          child: Icon(
                            Icons.edit_outlined,
                            size: 19,
                            color: look.topicInk(0),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            turn.request,
                            style: hand(wide ? 22 : 17, look.topicInk(0)),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: compact ? 12 : 28),
                    Text(
                      turn.reply.isEmpty ? '…' : turn.reply,
                      style: display(
                        compact
                            ? 21
                            : wide
                            ? 40
                            : 27,
                        look.ink,
                        h: 1.22,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Notebook extends StatelessWidget {
  const _Notebook({
    required this.turns,
    required this.current,
    required this.select,
  });
  final List<LessonExchange> turns;
  final int current;
  final ValueChanged<int> select;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return Container(
      decoration: chunk(look),
      child: ListView.separated(
        padding: const EdgeInsets.all(12),
        itemCount: turns.length,
        separatorBuilder: (_, _) => Divider(color: look.line),
        itemBuilder: (context, index) => TextButton(
          onPressed: () => select(index),
          style: TextButton.styleFrom(alignment: Alignment.centerLeft),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Turn ${index + 1}${index == current ? '   •   On stage' : ''}',
                style: body(14, look.soft, w: 600),
              ),
              Text(
                turns[index].request,
                style: hand(16, look.topicInk(0)),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                turns[index].reply,
                style: body(16, look.ink),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
