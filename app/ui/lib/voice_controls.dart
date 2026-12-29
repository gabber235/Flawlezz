import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'home_palette.dart';
import 'keys.dart';
import 'study.dart';
import 'voice.dart';

// The screen that owns the controller rebuilds these when it changes.

/// Whether text is so large that keys keep only their icon where they can.
bool _large(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(16) > 23;

/// The keys of an answer line that end it: speaking, handing over and sending.
///
/// An empty answer invites the learner to think aloud. While they do, they can
/// pause or hand over in one press. Words that wait can be sent or continued.
class AnswerKeys extends StatelessWidget {
  const AnswerKeys({
    super.key,
    required this.voice,
    required this.draft,
    required this.invitation,
    required this.accent,
    required this.face,
    required this.mark,
    required this.empty,
    required this.enabled,
    required this.ready,
    required this.focus,
    required this.handOver,
    required this.send,
    this.busy,
    this.status = '',
  });
  final VoiceController voice;
  final TextEditingController draft;

  /// What the main key says while the answer is empty.
  final String invitation;
  final Color accent, face, mark;

  /// Whether there is nothing to send yet.
  final bool empty;

  /// False while the words of [draft] must stay as they are.
  final bool enabled;

  /// Whether the tutor can take an answer now.
  final bool ready;

  /// The answer line, which keeps the keyboard while keys come and go.
  final FocusNode focus;
  final VoidCallback handOver;

  /// The key that sends typed words.
  final Widget send;

  /// What takes the place of the main key while the tutor is at work.
  final Widget? busy;

  /// What the tutor is doing meanwhile, for a learner who already speaks.
  final String status;

  void _dictate() {
    if (hasKeys) focus.requestFocus();
    voice.dictate(draft);
  }

  @override
  Widget build(BuildContext context) {
    if (!voice.available) return busy ?? send;
    final large = _large(context);
    final width = MediaQuery.sizeOf(context).width;
    final talking = voice.dictating;
    final listening = voice.phase == VoicePhase.listening;
    final inviting = busy == null && empty && !talking;
    final resume = voice.phase == VoicePhase.preparing || !enabled
        ? null
        : _dictate;
    final quiet = TextButton.styleFrom(
      foregroundColor: accent,
      minimumSize: const Size(46, 46),
      padding: const EdgeInsets.symmetric(horizontal: 12),
    );
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: math.max(100, width - (talking ? 64 : 130)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (talking && width < 480)
              IconButton(
                onPressed: listening ? voice.stop : null,
                color: accent,
                constraints: const BoxConstraints(minWidth: 46, minHeight: 46),
                icon: const Icon(Icons.pause_rounded, semanticLabel: _pause),
              )
            else if (talking)
              TextButton.icon(
                style: quiet,
                onPressed: listening ? voice.stop : null,
                icon: const Icon(Icons.pause_rounded, size: 21),
                label: const Text('Pause', semanticsLabel: _pause),
              )
            else if (!inviting && voice.spoken && !large && width >= 620)
              TextButton.icon(
                style: quiet,
                onPressed: resume,
                icon: const Icon(Icons.mic_none_rounded, size: 21),
                label: const Text('Keep talking', semanticsLabel: _keepTalking),
              )
            else if (!inviting)
              IconButton(
                onPressed: resume,
                color: accent,
                constraints: const BoxConstraints(minWidth: 46, minHeight: 46),
                icon: Icon(
                  Icons.mic_none_rounded,
                  semanticLabel: voice.spoken
                      ? _keepTalking
                      : 'Think aloud. Turn on the microphone',
                ),
              ),
            if (!inviting) const SizedBox(width: 6),
            if (busy case final busy?) ...[
              if (talking && status.isNotEmpty && !large)
                Flexible(
                  child: ExcludeSemantics(
                    child: Padding(
                      padding: const EdgeInsets.only(right: 10),
                      child: Text(
                        status,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Study.of(context).secondary,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ),
                ),
              busy,
            ] else if (talking)
              Flexible(
                child: _MainKey(
                  label: 'Over to you',
                  spoken:
                      'Over to you. Stop listening and send my words to the tutor',
                  icon: Icons.arrow_upward_rounded,
                  face: face,
                  mark: mark,
                  onPressed: listening && ready
                      ? () => voice.handOver(handOver)
                      : null,
                ),
              )
            else if (inviting)
              Flexible(
                child: _MainKey(
                  // A narrow line has room for one word beside the answer.
                  label: invitation.length > 12 && width < 520
                      ? invitation.split(' ').first
                      : invitation,
                  spoken: '$invitation. Turn on the microphone',
                  icon: Icons.mic_none_rounded,
                  face: face,
                  mark: mark,
                  onPressed: resume,
                ),
              )
            else if (voice.spoken && !large)
              Flexible(
                child: _MainKey(
                  label: 'Over to you',
                  spoken: 'Over to you. Send my words to the tutor',
                  icon: Icons.arrow_upward_rounded,
                  face: face,
                  mark: mark,
                  onPressed: ready ? handOver : null,
                ),
              )
            else
              send,
          ],
        ),
      ),
    );
  }

  static const _pause = 'Pause listening and keep my words';
  static const _keepTalking = 'Keep talking. Turn the microphone back on';

  /// Whether large text and the keys leave too little room for the answer
  /// beside them, so that it needs a line of its own. Spoken words always get
  /// one, also while they wait, so that a pause does not hide any.
  static bool crowd(BuildContext context, VoiceController voice) =>
      roomy(voice) ||
      voice.available &&
          _large(context) &&
          MediaQuery.sizeOf(context).width < 620;

  /// Whether the answer line shows spoken words in full.
  static bool roomy(VoiceController voice) => voice.dictating || voice.spoken;

  /// How many lines of spoken words fit while the page stays in view.
  static int lines(BuildContext context) {
    final room = MediaQuery.sizeOf(context).height * .42 - 120;
    final line = MediaQuery.textScalerOf(context).scale(27);
    return (room / line).floor().clamp(1, 9);
  }

  /// What stands in the answer line until words come.
  static String hint(
    VoiceController voice,
    String otherwise, {
    bool lesson = false,
  }) => voice.dictating
      ? '${lesson ? 'Think aloud as you work. ' : ''}'
            'I’ll wait until you choose “Over to you”.'
      : voice.available
      ? 'Or type here'
      : otherwise;
}

class _MainKey extends StatelessWidget {
  const _MainKey({
    required this.label,
    required this.spoken,
    required this.icon,
    required this.face,
    required this.mark,
    required this.onPressed,
  });
  final String label, spoken;
  final IconData icon;
  final Color face, mark;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final style = FilledButton.styleFrom(
      minimumSize: const Size(46, 46),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      visualDensity: VisualDensity.standard,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      foregroundColor: mark,
      backgroundColor: face,
      disabledForegroundColor: face.withValues(alpha: .7),
      disabledBackgroundColor: face.withValues(alpha: .12),
      textStyle: const TextStyle(
        fontFamily: Study.reading,
        fontSize: 16,
        fontWeight: FontWeight.w600,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    );
    return FilledButton.icon(
      style: style,
      onPressed: onPressed,
      icon: Icon(icon, size: 21),
      label: Text(
        label,
        semanticsLabel: spoken,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}

/// What speech is doing, above the answer line. Empty while there is nothing
/// to say. A text taller than [maxHeight] scrolls; its button stays.
class VoiceStatus extends StatelessWidget {
  const VoiceStatus({
    super.key,
    required this.voice,
    required this.accent,
    this.maxHeight = 108,
  });
  final VoiceController voice;
  final Color accent;
  final double maxHeight;

  /// The least height that shows a status and its button.
  static const minHeight = 48.0;

  @override
  Widget build(BuildContext context) {
    if (!voice.hasStatus) return const SizedBox.shrink();
    final study = Study.of(context);
    final large = _large(context);
    final size = MediaQuery.sizeOf(context);
    final roomy = !large && size.width >= 620;
    final private =
        voice.phase == VoicePhase.listening && !large && size.height >= 560;
    final text = switch (voice.phase) {
      VoicePhase.idle => voice.message!,
      VoicePhase.preparing when voice.downloaded != null =>
        roomy
            ? 'Downloading speech recognition: ${voice.downloaded}%. '
                  'This happens once. Keep typing.'
            : 'Downloading once: ${voice.downloaded}%. Type on.',
      VoicePhase.preparing when voice.warming =>
        roomy
            ? 'Getting ready to listen. You can keep typing.'
            : 'Getting ready to listen…',
      // Usually over in a moment, so both steps read as one.
      VoicePhase.preparing ||
      VoicePhase.starting => 'Turning on the microphone…',
      VoicePhase.listening =>
        large ? 'Listening' : 'Listening. Take your time.',
      VoicePhase.finishing => 'Getting your last words…',
      VoicePhase.reading => 'Reading aloud',
    };
    final (label, icon, action) = switch (voice.phase) {
      VoicePhase.idle => ('Dismiss', Icons.close_rounded, voice.dismiss),
      VoicePhase.preparing => ('Cancel', Icons.close_rounded, voice.discard),
      VoicePhase.reading => ('Stop', Icons.stop_rounded, voice.stopReading),
      _ => ('Discard', Icons.delete_outline_rounded, voice.discard),
    };
    return Padding(
      padding: const EdgeInsets.only(left: 10),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: minHeight,
          maxHeight: math.max(minHeight, maxHeight),
        ),
        child: Row(
          children: [
            if (voice.phase == VoicePhase.idle)
              Icon(Icons.info_outline_rounded, size: 19, color: accent)
            else if (voice.reading)
              Icon(Icons.volume_up_rounded, size: 19, color: accent)
            else if (voice.phase == VoicePhase.preparing)
              _Preparing(color: accent)
            else
              _Breath(
                color: accent,
                moving: voice.phase == VoicePhase.listening,
              ),
            const SizedBox(width: 10),
            Expanded(
              child: SingleChildScrollView(
                child: Semantics(
                  liveRegion: true,
                  child: Text.rich(
                    TextSpan(
                      text: text,
                      children: [
                        if (private)
                          TextSpan(
                            text: '\n${_whereAudioGoes(voice)}',
                            style: TextStyle(
                              color: study.secondary,
                              fontSize: 13,
                            ),
                          ),
                      ],
                    ),
                    style: TextStyle(
                      color: study.ink,
                      fontSize: 15,
                      height: 1.3,
                    ),
                  ),
                ),
              ),
            ),
            if (large || voice.phase == VoicePhase.idle)
              IconButton(
                onPressed: action,
                color: accent,
                iconSize: 22,
                icon: Icon(icon, semanticLabel: label),
              )
            else
              TextButton(
                style: TextButton.styleFrom(foregroundColor: accent),
                onPressed: action,
                child: Text(label),
              ),
          ],
        ),
      ),
    );
  }
}

String _whereAudioGoes(VoiceController voice) =>
    switch ((VoiceDevice.online, voice.answer.hears)) {
      (true, true) =>
        'Audio goes online as you speak and to the tutor when you send.',
      (true, false) =>
        'Audio goes online as you speak. The tutor gets only your words.',
      (false, true) =>
        'Audio stays on your Mac until you send it to the tutor.',
      (false, false) => 'Audio stays on this device and isn’t saved.',
    };

/// Keeps the newest dictated words in view in a field that uses the given
/// controller. Words added in the middle of a draft leave its place alone.
class FollowDictation extends StatefulWidget {
  const FollowDictation({
    super.key,
    required this.voice,
    required this.draft,
    required this.builder,
  });
  final VoiceController voice;
  final TextEditingController draft;
  final Widget Function(ScrollController scroll) builder;

  @override
  State<FollowDictation> createState() => _FollowDictationState();
}

class _FollowDictationState extends State<FollowDictation> {
  final scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    widget.draft.addListener(_follow);
  }

  @override
  void didUpdateWidget(FollowDictation old) {
    super.didUpdateWidget(old);
    if (widget.draft == old.draft) return;
    old.draft.removeListener(_follow);
    widget.draft.addListener(_follow);
  }

  @override
  void dispose() {
    widget.draft.removeListener(_follow);
    scroll.dispose();
    super.dispose();
  }

  void _follow() {
    final value = widget.draft.value;
    if (!widget.voice.dictating ||
        value.selection.extentOffset != value.text.length) {
      return;
    }
    // The new words have a height only after the next layout.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && scroll.hasClients) {
        scroll.jumpTo(scroll.position.maxScrollExtent);
      }
    });
  }

  @override
  Widget build(BuildContext context) => widget.builder(scroll);
}

/// Grows and shrinks smoothly from its lower edge as words and keys come.
class VoiceRoom extends StatelessWidget {
  const VoiceRoom({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => MediaQuery.disableAnimationsOf(context)
      ? child
      : AnimatedSize(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          alignment: Alignment.bottomCenter,
          child: child,
        );
}

/// Keeps the status in place above [child], an answer line that scrolls when
/// it outgrows its room.
class VoicePinned extends StatelessWidget {
  const VoicePinned({
    super.key,
    required this.voice,
    required this.accent,
    required this.child,
    this.padding = EdgeInsets.zero,
    this.maxWidth = double.infinity,
  });
  final VoiceController voice;
  final Color accent;
  final Widget child;
  final EdgeInsets padding;
  final double maxWidth;

  /// What the answer needs below a status: a line, and keys of its own while
  /// the learner thinks aloud.
  static double _least(VoiceController voice) =>
      AnswerKeys.roomy(voice) ? 112 : 60;

  /// Leaves room for a status and the least of the answer below it.
  static double room(VoiceController voice, double height) => voice.hasStatus
      ? math.max(height, VoiceStatus.minHeight + _least(voice))
      : height;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        VoiceRoom(
          child: !voice.hasStatus
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: padding,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: maxWidth),
                    child: VoiceStatus(
                      voice: voice,
                      accent: accent,
                      maxHeight: math.min(108, box.maxHeight - _least(voice)),
                    ),
                  ),
                ),
        ),
        Flexible(child: child),
      ],
    ),
  );
}

/// Work without a known end, before the microphone is on.
class _Preparing extends StatelessWidget {
  const _Preparing({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 19,
    child: MediaQuery.disableAnimationsOf(context)
        ? Icon(Icons.more_horiz_rounded, size: 19, color: color)
        : Padding(
            padding: const EdgeInsets.all(2),
            child: ExcludeSemantics(
              child: CircularProgressIndicator(
                color: color,
                strokeWidth: 2,
                strokeCap: StrokeCap.round,
              ),
            ),
          ),
  );
}

/// Shows that the microphone is on. It does not claim to measure the voice.
class _Breath extends StatefulWidget {
  const _Breath({required this.color, required this.moving});
  final Color color;
  final bool moving;

  @override
  State<_Breath> createState() => _BreathState();
}

class _BreathState extends State<_Breath> with SingleTickerProviderStateMixin {
  late final motion = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1300),
  );

  void _update() {
    if (!widget.moving || MediaQuery.disableAnimationsOf(context)) {
      motion.value = 0;
    } else if (!motion.isAnimating) {
      motion.repeat(reverse: true);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _update();
  }

  @override
  void didUpdateWidget(_Breath old) {
    super.didUpdateWidget(old);
    _update();
  }

  @override
  void dispose() {
    motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 19,
    child: AnimatedBuilder(
      animation: motion,
      builder: (_, _) {
        final t = Curves.easeInOut.transform(motion.value);
        return DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: widget.color.withValues(alpha: .15 + .2 * t),
          ),
          child: Center(
            child: Icon(Icons.circle, size: 9 + 3 * t, color: widget.color),
          ),
        );
      },
    ),
  );
}

/// Reads [text] aloud. While the learner speaks or it already reads, it only
/// keeps its room: [VoiceStatus] is where either of them stops.
class ReadAloudButton extends StatelessWidget {
  const ReadAloudButton({
    super.key,
    required this.voice,
    required this.text,
    required this.accent,
  });
  final VoiceController voice;
  final String text;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    if (!voice.available || text.isEmpty) return const SizedBox.shrink();
    return Visibility(
      visible: !voice.dictating && !voice.reading,
      maintainSize: true,
      maintainAnimation: true,
      maintainState: true,
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: TextButton.icon(
          style: TextButton.styleFrom(
            foregroundColor: accent,
            padding: const EdgeInsetsDirectional.only(start: 1, end: 10),
          ),
          onPressed: () => voice.readAloud(text),
          icon: const Icon(Icons.volume_up_outlined, size: 20),
          label: Text(voice.repliesAloud ? 'Read aloud' : 'Read replies aloud'),
        ),
      ),
    );
  }
}
