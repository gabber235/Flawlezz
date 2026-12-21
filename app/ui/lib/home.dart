import 'package:material_ui/material_ui.dart';
import 'package:visual_kit/visual_kit.dart' show StagePalette;

import 'conversation.dart';

class HomeStage extends StatefulWidget {
  const HomeStage({
    super.key,
    required this.payment,
    required this.turns,
    required this.draft,
    required this.proposal,
    required this.send,
    required this.start,
    required this.connections,
    this.history,
    this.notice,
    this.retry,
    this.manual,
    this.retryStart = false,
  });

  final String payment;
  final List<Turn> turns;
  final TextEditingController draft;
  final Proposal? proposal;
  final ValueChanged<String>? send;
  final VoidCallback? start, history, connections, retry, manual;
  final String? notice;
  final bool retryStart;

  @override
  State<HomeStage> createState() => _HomeStageState();
}

class _HomeStageState extends State<HomeStage> {
  final scroll = ScrollController();

  @override
  void didUpdateWidget(HomeStage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ((widget.turns != oldWidget.turns ||
            widget.proposal != oldWidget.proposal ||
            widget.notice != oldWidget.notice) &&
        (!scroll.hasClients || scroll.position.extentAfter < 80)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (scroll.hasClients) scroll.jumpTo(scroll.position.maxScrollExtent);
      });
    }
  }

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  List<Widget> _conversation(StagePalette p, Color paper, TextStyle display) {
    final send = widget.send;
    return [
      for (final (index, turn) in widget.turns.indexed)
        if (turn.speaker == Speaker.learner)
          Align(
            alignment: Alignment.centerRight,
            child: Container(
              margin: const EdgeInsets.only(left: 32, top: 8, bottom: 16),
              decoration: BoxDecoration(
                color: p.lilac.withValues(alpha: .25),
                borderRadius: BorderRadius.circular(18),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Text(
                turn.text,
                style: TextStyle(fontSize: 17, color: p.ink),
              ),
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              turn.text,
              style: index == 0 && turn.text.length < 160
                  ? display
                  : TextStyle(fontSize: 18, height: 1.45, color: p.ink),
            ),
          ),
      if (widget.proposal case final plan?) ...[
        Container(
          margin: const EdgeInsets.symmetric(vertical: 10),
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Color.alphaBlend(p.mint.withValues(alpha: .13), paper),
            borderRadius: BorderRadius.circular(22),
            boxShadow: [
              BoxShadow(
                color: p.mint.withValues(alpha: .35),
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Up next',
                style: TextStyle(color: p.mintInk, fontWeight: FontWeight.w600),
              ),
              Text(plan.pick.title, style: display),
              const SizedBox(height: 8),
              Text(
                plan.pick.why,
                style: TextStyle(color: p.ink, fontSize: 17, height: 1.4),
              ),
              if (plan.scope case final scope?)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(scope, style: TextStyle(color: p.inkSoft)),
                ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 16,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (plan.id != null)
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: p.ink,
                        foregroundColor: paper,
                        minimumSize: const Size(112, 48),
                      ),
                      onPressed: widget.start,
                      child: const Text('Start'),
                    ),
                  if (plan.minutes case final duration?)
                    Text(
                      '${duration.toString().replaceFirst(RegExp(r'\.0$'), '')} min',
                      style: TextStyle(color: p.inkSoft),
                    ),
                ],
              ),
            ],
          ),
        ),
        for (final other in plan.alternatives)
          TextButton(
            style: TextButton.styleFrom(alignment: Alignment.centerLeft),
            onPressed: send == null || widget.draft.text.isNotEmpty
                ? null
                : () => send('Let’s try ${other.title} instead.'),
            child: Text.rich(
              TextSpan(
                text: other.title,
                style: const TextStyle(decoration: TextDecoration.underline),
                children: [
                  TextSpan(
                    text: '\n${other.why}',
                    style: TextStyle(
                      decoration: TextDecoration.none,
                      color: p.inkSoft,
                      fontWeight: FontWeight.normal,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    ];
  }

  @override
  Widget build(BuildContext context) {
    final p = StagePalette.of(context);
    final paper = p.isNight ? p.skyBottom : Colors.white;
    final display = TextStyle(
      fontFamily: 'packages/visual_kit/Fredoka',
      fontWeight: FontWeight.w600,
      fontSize: 26,
      color: p.ink,
      height: 1.15,
    );
    final send = widget.send;
    return Scaffold(
      backgroundColor: p.isNight ? p.skyTop : p.skyBottom,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                children: [
                  SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          widget.payment,
                          style: TextStyle(color: p.inkSoft),
                        ),
                        Wrap(
                          children: [
                            TextButton(
                              onPressed: widget.history,
                              child: const Text('History'),
                            ),
                            TextButton(
                              onPressed: widget.connections,
                              child: const Text('Connections'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      controller: scroll,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          ..._conversation(p, paper, display),
                          if (widget.notice case final notice?)
                            Semantics(
                              liveRegion: true,
                              child: Text(
                                notice,
                                style: TextStyle(color: p.inkSoft),
                              ),
                            ),
                          if (widget.retry != null)
                            FilledButton(
                              onPressed: widget.retry,
                              child: Text(
                                widget.retryStart ? 'Retry Start' : 'Reconnect',
                              ),
                            ),
                          if (widget.manual != null)
                            OutlinedButton(
                              onPressed: widget.manual,
                              child: const Text('Enter a lesson directly'),
                            ),
                        ],
                      ),
                    ),
                  ),
                  if (!widget.retryStart)
                    Container(
                      margin: const EdgeInsets.symmetric(vertical: 10),
                      padding: const EdgeInsets.fromLTRB(14, 4, 6, 4),
                      decoration: BoxDecoration(
                        color: paper,
                        borderRadius: BorderRadius.circular(26),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: widget.draft,
                              minLines: 1,
                              maxLines: 2,
                              onChanged: (_) => setState(() {}),
                              onSubmitted: send,
                              textInputAction: TextInputAction.send,
                              decoration: const InputDecoration.collapsed(
                                hintText: 'Message your tutor…',
                              ),
                            ),
                          ),
                          FilledButton(
                            onPressed: send == null
                                ? null
                                : () => send(widget.draft.text),
                            child: const Text('Send'),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class LessonEntrance extends StatelessWidget {
  const LessonEntrance({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
      builder: (_, value, child) => Opacity(
        opacity: value,
        child: Transform.scale(scale: .94 + .06 * value, child: child),
      ),
      child: child,
    );
  }
}
