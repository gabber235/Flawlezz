import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Whether a keyboard is always at hand. There the answer line keeps the
/// focus, so typing works at any moment. On a phone, focus opens a keyboard
/// over the reply that just arrived.
bool get hasKeys => switch (defaultTargetPlatform) {
  TargetPlatform.linux ||
  TargetPlatform.macOS ||
  TargetPlatform.windows => true,
  _ => false,
};

/// Lets Shift and Enter add a line to [draft] where Enter alone sends it.
class ShiftEnter extends StatelessWidget {
  const ShiftEnter({
    super.key,
    required this.draft,
    required this.enabled,
    required this.child,
  });
  final TextEditingController draft;

  /// Off while the draft is on its way and must stay as it was sent.
  final bool enabled;
  final Widget child;

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
    bindings: {
      const SingleActivator(LogicalKeyboardKey.enter, shift: true): () {
        final value = draft.value;
        if (!enabled || !value.selection.isValid) return;
        draft.value = value
            .replaced(value.selection, '\n')
            .copyWith(composing: TextRange.empty);
      },
    },
    child: child,
  );
}
