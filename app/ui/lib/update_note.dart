import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'lingering.dart';
import 'study.dart';

/// Newer versions of an app that updates itself.
abstract interface class Updates {
  /// A newer version is on this device. It opens the next time the app does.
  ValueListenable<bool> get ready;

  /// Opens it now. Throws when that cannot start.
  Future<void> restart();

  /// The learner does not want to hear about it. It still opens next time.
  void putAway();
}

/// Says over [child] that a newer version is ready, while the learner is
/// [free] to restart without losing anything.
class UpdateNote extends StatefulWidget {
  const UpdateNote({
    super.key,
    required this.updates,
    required this.free,
    required this.child,
  });

  /// Null for an app that does not update itself.
  final Updates? updates;
  final bool free;
  final Widget child;

  @override
  State<UpdateNote> createState() => _UpdateNoteState();
}

class _UpdateNoteState extends State<UpdateNote> {
  bool restarting = false, failed = false;

  Future<void> _restart() async {
    setState(() => restarting = true);
    try {
      await widget.updates!.restart();
    } on Exception {
      if (mounted) setState(() => failed = true);
    } finally {
      if (mounted) setState(() => restarting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final updates = widget.updates;
    if (updates == null) return widget.child;
    return ValueListenableBuilder(
      valueListenable: updates.ready,
      child: widget.child,
      builder: (context, ready, child) => Lingering(
        child: ready && widget.free ? _note(context) : null,
        builder: (context, amount, note) => Stack(
          fit: StackFit.expand,
          children: [
            child!,
            if (note != null)
              SafeArea(
                child: Align(
                  alignment: Alignment.topCenter,
                  child: Opacity(
                    opacity: amount,
                    child: FractionalTranslation(
                      translation: Offset(0, .5 * (amount - 1)),
                      child: note,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _note(BuildContext context) {
    final study = Study.of(context);
    final said = failed ? 'Flawlezz couldn’t restart.' : 'An update is ready.';
    // In a narrow window the keys of Home take the whole width above it.
    final narrow = MediaQuery.sizeOf(context).width < 760;
    return Padding(
      padding: EdgeInsets.fromLTRB(12, narrow ? 64 : 12, 12, 12),
      child: Material(
        color: study.sheet,
        elevation: 3,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: study.line),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 4, 4, 4),
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 6,
            children: [
              Semantics(
                liveRegion: true,
                label: failed
                    ? said
                    : '$said You can restart Flawlezz now or wait until the '
                          'next time you open it.',
                excludeSemantics: true,
                child: Text(
                  said,
                  style: TextStyle(
                    color: study.ink,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              TextButton(
                onPressed: restarting ? null : _restart,
                child: const Text('Restart Flawlezz'),
              ),
              IconButton(
                tooltip: 'Close',
                onPressed: widget.updates!.putAway,
                icon: const Icon(Icons.close_rounded, size: 20),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
