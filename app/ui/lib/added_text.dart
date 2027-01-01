import 'package:material_ui/material_ui.dart';

import 'home_palette.dart';
import 'study.dart';

/// A document or Library text that goes along with a message, by its title.
class AddedText extends StatelessWidget {
  const AddedText(
    this.title, {
    super.key,
    this.remove,
    this.waiting = false,
    this.busy = false,
  });
  final String title;

  /// Null while it cannot be taken away.
  final VoidCallback? remove;

  /// It still has to be sent.
  final bool waiting;

  /// It is on its way to the server.
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final study = Study.of(context);
    return Container(
      constraints: const BoxConstraints(maxWidth: 340),
      padding: EdgeInsetsDirectional.only(
        start: 12,
        end: remove == null ? 14 : 0,
      ),
      decoration: BoxDecoration(
        color: study.lavender.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: study.lavender.withValues(alpha: .34)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox.square(
            dimension: 18,
            child: busy
                ? CircularProgressIndicator(
                    strokeWidth: 2,
                    color: study.lavender,
                  )
                : Icon(
                    Icons.description_outlined,
                    size: 18,
                    color: study.lavender,
                  ),
          ),
          const SizedBox(width: 9),
          Flexible(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                title,
                semanticsLabel: waiting
                    ? '$title, attached to your next message.'
                    : null,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: Study.reading,
                  fontSize: 15,
                  height: 1.3,
                  color: study.ink,
                ),
              ),
            ),
          ),
          if (remove != null)
            IconButton(
              tooltip: 'Remove from message',
              onPressed: remove,
              constraints: const BoxConstraints.tightFor(width: 46, height: 46),
              padding: EdgeInsets.zero,
              icon: Icon(Icons.close_rounded, size: 18, color: study.secondary),
            ),
        ],
      ),
    );
  }
}
