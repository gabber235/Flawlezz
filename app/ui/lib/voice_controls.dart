import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'home_palette.dart';
import 'study.dart';
import 'voice.dart';

// The screen that owns the controller rebuilds these when it changes.

/// The microphone, inside an answer line.
class MicrophoneKey extends StatelessWidget {
  const MicrophoneKey({
    super.key,
    required this.voice,
    required this.draft,
    required this.accent,
    this.enabled = true,
  });

  /// False while the words of [draft] must stay as they are.
  final bool enabled;
  final VoiceController voice;
  final TextEditingController draft;
  final Color accent;

  /// Whether large text and the keys leave too little room for the answer
  /// beside them, so that it needs a line of its own.
  static bool crowd(BuildContext context, VoiceController voice) =>
      voice.available &&
      MediaQuery.textScalerOf(context).scale(16) > 23 &&
      MediaQuery.sizeOf(context).width < 620;

  @override
  Widget build(BuildContext context) {
    if (!voice.available) return const SizedBox.shrink();
    final study = Study.of(context);
    final on = voice.dictating;
    final waiting =
        voice.phase == VoicePhase.preparing ||
        voice.phase == VoicePhase.finishing;
    return IconButton(
      onPressed: waiting
          ? null
          : on
          ? voice.stop
          : enabled
          ? () => voice.dictate(draft)
          : null,
      style: IconButton.styleFrom(
        minimumSize: const Size.square(44),
        foregroundColor: on ? study.panel : accent,
        backgroundColor: on ? accent : null,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      ),
      icon: Icon(
        on ? Icons.stop_rounded : Icons.mic_none_rounded,
        semanticLabel: on ? 'Stop listening' : 'Dictate',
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
    final large = MediaQuery.textScalerOf(context).scale(16) > 23;
    final roomy = !large && MediaQuery.sizeOf(context).width >= 620;
    final text = switch (voice.phase) {
      VoicePhase.idle => voice.message!,
      VoicePhase.preparing when voice.warming =>
        roomy
            ? 'Getting ready to listen. You can keep typing.'
            : 'Getting ready to listen…',
      // Usually over in a moment, so both steps read as one.
      VoicePhase.preparing ||
      VoicePhase.starting => 'Turning on the microphone…',
      VoicePhase.listening =>
        roomy
            ? 'Listening. Audio stays on this device and isn’t saved.'
            : 'Listening',
      VoicePhase.finishing => 'Finishing dictation…',
      VoicePhase.reading => 'Reading aloud',
    };
    final (label, icon, action) = switch (voice.phase) {
      VoicePhase.idle => ('Dismiss', Icons.close_rounded, voice.dismiss),
      VoicePhase.preparing => ('Cancel', Icons.close_rounded, voice.discard),
      VoicePhase.reading => ('Stop', Icons.stop_rounded, voice.silence),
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
                  child: Text(
                    text,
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

  /// Leaves room for a status and one line of the answer below it.
  static double room(VoiceController voice, double height) =>
      voice.hasStatus ? math.max(height, VoiceStatus.minHeight + 60) : height;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (voice.hasStatus)
          Padding(
            padding: padding,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: VoiceStatus(
                voice: voice,
                accent: accent,
                maxHeight: math.min(108, box.maxHeight - 60),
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

/// Reads [text] aloud, or stops reading. [compact] shows only the icon.
class ReadAloudButton extends StatelessWidget {
  const ReadAloudButton({
    super.key,
    required this.voice,
    required this.text,
    required this.accent,
    this.compact = false,
  });
  final VoiceController voice;
  final String text;
  final Color accent;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    if (!voice.available || text.isEmpty) return const SizedBox.shrink();
    final label = voice.reading ? 'Stop reading' : 'Read aloud';
    final icon = Icon(
      voice.reading ? Icons.stop_rounded : Icons.volume_up_outlined,
      size: compact ? 23 : 20,
      semanticLabel: compact ? label : null,
    );
    // Reading into an open microphone would dictate the tutor's own words.
    final action = voice.dictating
        ? null
        : voice.reading
        ? voice.silence
        : () => voice.read(text);
    if (compact) {
      return IconButton(
        onPressed: action,
        color: accent,
        constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
        icon: icon,
      );
    }
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: TextButton.icon(
        style: TextButton.styleFrom(
          foregroundColor: accent,
          padding: const EdgeInsetsDirectional.only(start: 1, end: 10),
        ),
        onPressed: action,
        icon: icon,
        label: Text(label),
      ),
    );
  }
}
