import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'home_palette.dart';
import 'keys.dart';
import 'study.dart';

/// Offers to copy [text] on a right click on [child], or on a press and hold
/// where there is no mouse.
class Copyable extends StatelessWidget {
  const Copyable({super.key, required this.text, required this.child});

  /// Read when it is copied, so a reply still being written costs nothing.
  /// Without words there is nothing to offer.
  final String Function() text;
  final Widget child;

  Future<void> _offer(BuildContext context, Offset at) async {
    if (text().isEmpty) return;
    final s = Study.of(context);
    final overlay = Overlay.of(context).context.findRenderObject()!;
    final screen = Offset.zero & (overlay as RenderBox).size;
    final focused = FocusManager.instance.primaryFocus;
    final copy = await showMenu<bool>(
      context: context,
      position: RelativeRect.fromRect(at & Size.zero, screen),
      color: s.panel,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: s.rim),
      ),
      items: [
        PopupMenuItem(
          value: true,
          height: 44,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.copy_rounded, size: 18, color: s.secondary),
              const SizedBox(width: 11),
              Text(
                MaterialLocalizations.of(context).copyButtonLabel,
                style: TextStyle(
                  fontFamily: Study.reading,
                  color: s.ink,
                  fontSize: 15.5,
                ),
              ),
            ],
          ),
        ),
      ],
    );
    // Whoever was writing can go on.
    if (hasKeys && focused?.context != null) focused!.requestFocus();
    if (copy ?? false) await Clipboard.setData(ClipboardData(text: text()));
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.translucent,
    onSecondaryTapUp: (tap) => _offer(context, tap.globalPosition),
    onLongPressStart: hasKeys
        ? null
        : (press) {
            if (text().isEmpty) return;
            HapticFeedback.selectionClick();
            _offer(context, press.globalPosition);
          },
    child: child,
  );
}
