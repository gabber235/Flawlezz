import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'home_navigation.dart';
import 'home_palette.dart';
import 'study.dart';

/// The same way out from every section. As space tightens, the section
/// heading below the bar takes over from the breadcrumb.
class NotebookBar extends StatefulWidget {
  const NotebookBar({super.key, required this.back, required this.section});
  final VoidCallback? back;
  final String section;

  @override
  State<NotebookBar> createState() => _NotebookBarState();
}

class _NotebookBarState extends State<NotebookBar> {
  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_escape);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_escape);
    super.dispose();
  }

  /// Escape goes back, like in a lesson. While typing it only puts the text
  /// field down, so nothing written is lost.
  bool _escape(KeyEvent event) {
    if (event is! KeyDownEvent ||
        event.logicalKey != LogicalKeyboardKey.escape ||
        widget.back == null ||
        !TickerMode.valuesOf(context).enabled ||
        ModalRoute.isCurrentOf(context) == false) {
      return false;
    }
    final focus = FocusManager.instance.primaryFocus;
    if (focus?.context?.findAncestorStateOfType<EditableTextState>() != null) {
      focus!.unfocus();
    } else {
      widget.back!();
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final s = Study.of(context);
    final NotebookBar(:back, :section) = widget;
    final art = switch (section) {
      'History' => NotebookArt.clock,
      'Memory' => NotebookArt.memory,
      _ => NotebookArt.books,
    };
    return LayoutBuilder(
      builder: (context, box) {
        final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
        final room = box.maxWidth / scale;
        final showPath = room >= 300;
        final home = TextButton.icon(
          style: TextButton.styleFrom(
            foregroundColor: s.ink,
            overlayColor: s.lavender,
            minimumSize: const Size(44, 48),
            padding: const EdgeInsets.symmetric(horizontal: 10),
          ),
          onPressed: back,
          icon: const Icon(Icons.arrow_back_rounded, size: 20),
          label: const Text('Home'),
        );
        return ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Row(
            children: [
              home,
              if (showPath) ...[
                Container(
                  width: 1,
                  height: 19,
                  color: s.rim,
                  margin: const EdgeInsets.symmetric(horizontal: 12),
                ),
                SizedBox.square(
                  dimension: 32,
                  child: NotebookIcon(art, active: false),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      style: TextStyle(color: s.secondary, fontSize: 15),
                      children: [
                        const TextSpan(text: 'Notebook  /  '),
                        TextSpan(
                          text: section,
                          style: TextStyle(
                            color: s.ink,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
