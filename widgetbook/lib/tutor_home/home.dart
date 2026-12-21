// Keep compatibility with the workspace Flutter SDKs before the Material split.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../lesson_concepts/look.dart';
import 'fixture.dart';
import 'stage.dart';

export 'fixture.dart' show HomeFixture;

class TutorHome extends StatelessWidget {
  const TutorHome(this.fixture, {super.key});
  final HomeFixture fixture;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    // Keep navigation and Material localizations inside the catalogue frame.
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: look.topic(0),
          brightness: look.night ? Brightness.dark : Brightness.light,
        ),
        scaffoldBackgroundColor: look.paper,
        fontFamily: 'AtkinsonHyperlegibleNext',
      ),
      home: _Chat(fixture),
    );
  }
}

class _Chat extends StatefulWidget {
  const _Chat(this.fixture);
  final HomeFixture fixture;

  @override
  State<_Chat> createState() => _ChatState();
}

class _ChatState extends State<_Chat> {
  late final chat = Conversation(widget.fixture);
  final draft = TextEditingController();
  final scroll = ScrollController();
  bool details = false;

  @override
  void dispose() {
    draft.dispose();
    scroll.dispose();
    super.dispose();
  }

  void update(VoidCallback change) {
    setState(change);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!scroll.hasClients) return;
      scroll.jumpTo(scroll.position.maxScrollExtent);
    });
  }

  void send(String value) {
    if (value.trim().isEmpty) return;
    update(() => chat.reply(value.trim()));
    draft.clear();
  }

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Tutor fixture',
                          style: display(18, l.ink, w: 650),
                        ),
                      ),
                      const SizedBox(width: 10),
                      TextButton(
                        onPressed: () => setState(() {
                          details = !details;
                          scroll.jumpTo(0);
                        }),
                        child: Text('History', style: body(14, l.soft)),
                      ),
                    ],
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      controller: scroll,
                      padding: const EdgeInsets.symmetric(vertical: 18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (details) memory(l),
                          Text(
                            chat.returning
                                ? 'Welcome back, Sam.'
                                : 'Hi, I’m Flawlezz.',
                            style: display(34, l.ink, w: 700),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            chat.returning
                                ? 'Three weeks until your statistics exam. You picked the samples last time. Shall we spend 20 minutes plotting their averages?'
                                : 'What are you studying?',
                            style: body(18, l.ink),
                          ),
                          if (!chat.returning && !chat.probing)
                            Align(
                              alignment: Alignment.centerLeft,
                              child: choice(l, 'Statistics'),
                            ),
                          for (final turn in chat.turns) ...[
                            Align(
                              alignment: Alignment.centerRight,
                              child: Container(
                                margin: const EdgeInsets.only(
                                  top: 18,
                                  bottom: 12,
                                  left: 32,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: l.tint(2, .35),
                                  borderRadius: BorderRadius.circular(18),
                                ),
                                child: Text(turn.words, style: hand(17, l.ink)),
                              ),
                            ),
                            Text(turn.answer, style: body(18, l.ink)),
                          ],
                          if (chat.topic case final topic?) ...[
                            const SizedBox(height: 20),
                            proposal(l, topic),
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 8,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text('Or', style: body(15, l.soft)),
                                for (final other in Topic.values)
                                  if (other != topic) choice(l, other.title),
                              ],
                            ),
                          ],
                          if (chat.pending) ...[
                            const SizedBox(height: 16),
                            Text(
                              'Picture before formula?',
                              style: display(21, l.ink),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'In our last two lessons, the plot helped more than the equation. Shall I show it first from now on?',
                              style: body(16, l.soft),
                            ),
                            Row(
                              children: [
                                for (final accept in [true, false])
                                  TextButton(
                                    onPressed: () =>
                                        update(() => chat.decide(accept)),
                                    child: Text(
                                      accept ? 'Accept' : 'Dismiss',
                                      style: body(16, l.topicInk(5), w: 650),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  Container(
                    margin: const EdgeInsets.only(top: 8, bottom: 18),
                    padding: const EdgeInsets.fromLTRB(16, 6, 6, 6),
                    decoration: chunk(l, radius: 26),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: draft,
                            onSubmitted: send,
                            textInputAction: TextInputAction.send,
                            maxLines: 3,
                            minLines: 1,
                            style: hand(
                              16,
                              l.ink,
                            ).copyWith(textBaseline: TextBaseline.alphabetic),
                            decoration: InputDecoration.collapsed(
                              hintText: chat.returning
                                  ? 'Change the plan or my style…'
                                  : 'Message your tutor…',
                              hintStyle: body(15, l.soft),
                            ),
                          ),
                        ),
                        FilledButton(
                          onPressed: () => send(draft.text),
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            backgroundColor: l.ink,
                            foregroundColor: l.paper,
                          ),
                          child: Text('Send', style: body(16, l.paper, w: 600)),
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

  Widget choice(Look l, String label) => TextButton(
    style: TextButton.styleFrom(
      padding: const EdgeInsets.symmetric(horizontal: 4),
    ),
    onPressed: () => send(label),
    child: Text(
      label,
      style: body(
        16,
        l.topicInk(5),
        w: 600,
      ).copyWith(decoration: TextDecoration.underline),
    ),
  );

  Widget memory(Look l) => Padding(
    padding: const EdgeInsets.only(bottom: 20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('History and memory', style: display(22, l.ink)),
        Text(
          chat.returning
              ? 'Last lesson · Choosing samples\nWritten statistics exam · 5 December'
              : 'No previous lessons',
          style: body(16, l.soft),
        ),
        if (chat.picturesFirst == true)
          Text('Pictures before formulas', style: body(16, l.soft)),
        if (chat.preference case final p?) Text(p, style: body(16, l.soft)),
        TextButton(
          onPressed: () => setState(() {
            details = false;
            draft.clear();
            chat.freshChat();
          }),
          child: const Text('Fresh chat'),
        ),
      ],
    ),
  );

  Widget proposal(Look l, Topic topic) => Container(
    padding: const EdgeInsets.all(18),
    decoration: chunk(l, color: l.tint(0, .13), radius: 22),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Up next', style: body(15, l.topicInk(0), w: 650)),
                  Text(topic.title, style: display(26, l.ink, w: 700)),
                ],
              ),
            ),
            SizedBox(width: 108, height: 78, child: SamplePlot(topic)),
          ],
        ),
        const SizedBox(height: 8),
        Text(chat.task, style: body(17, l.ink)),
        if (chat.picturesFirst == true || chat.preference != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              [
                if (chat.picturesFirst == true) 'Pictures first',
                ?chat.preference,
              ].join(' · '),
              style: body(15, l.topicInk(0)),
            ),
          ),
        const SizedBox(height: 14),
        Row(
          children: [
            FilledButton(
              onPressed: () => openStage(context, chat),
              style: FilledButton.styleFrom(
                backgroundColor: l.ink,
                minimumSize: const Size(112, 48),
              ),
              child: Text('Start', style: body(18, l.paper, w: 700)),
            ),
            const SizedBox(width: 16),
            Text('${chat.minutes} min', style: body(16, l.soft)),
          ],
        ),
      ],
    ),
  );
}
