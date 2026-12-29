import 'package:material_ui/material_ui.dart';

import 'escape_back.dart';
import 'home_navigation.dart';
import 'home_palette.dart';
import 'study.dart';

/// The same way out from every section. As space tightens, the section
/// heading below the bar takes over from the breadcrumb.
class NotebookBar extends StatelessWidget {
  const NotebookBar({super.key, required this.back, required this.section});
  final VoidCallback? back;
  final String section;

  @override
  Widget build(BuildContext context) {
    final s = Study.of(context);
    final art = switch (section) {
      'History' => NotebookArt.clock,
      'Memory' => NotebookArt.memory,
      _ => NotebookArt.books,
    };
    return EscapeBack(
      back: back,
      child: LayoutBuilder(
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
      ),
    );
  }
}
