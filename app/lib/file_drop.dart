import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_selector/file_selector.dart' show XFile;
import 'package:learner_ui/covered.dart';
import 'package:learner_ui/drop_veil.dart';
import 'package:learner_ui/study.dart';
import 'package:material_ui/material_ui.dart';

/// Takes files that the learner drags onto a page from another window.
class FileDrop extends StatefulWidget {
  const FileDrop({
    super.key,
    required this.onDrop,
    required this.child,
    this.pictures = true,
    this.study,
  });

  /// Gets at least one file. Null while the page can take none.
  final ValueChanged<List<XFile>>? onDrop;

  /// Whether the page takes a picture as well as a text.
  final bool pictures;

  /// The colors of the page, unless they are those of the theme.
  final Study? study;
  final Widget child;

  @override
  State<FileDrop> createState() => _FileDropState();
}

class _FileDropState extends State<FileDrop> {
  bool over = false;

  /// Every page that is still mounted hears about a drag, so one below another
  /// page or a dialog has to leave it alone.
  bool get _open =>
      widget.onDrop != null &&
      !Covered.hides(context) &&
      (ModalRoute.isCurrentOf(context) ?? true);

  void _hover(bool next) {
    if (over != next) setState(() => over = next);
  }

  @override
  Widget build(BuildContext context) => DropTarget(
    onDragEntered: (_) => _hover(_open),
    onDragUpdated: (_) => _hover(_open),
    onDragExited: (_) => _hover(false),
    onDragDone: (drop) {
      _hover(false);
      if (_open && drop.files.isNotEmpty) widget.onDrop!(drop.files);
    },
    child: DropVeil(
      shown: over,
      pictures: widget.pictures,
      study: widget.study,
      title: widget.pictures ? 'Drop a file here' : 'Drop a document here',
      detail: widget.pictures
          ? 'Pictures attach to your draft. PDF, text and Markdown files open in the Library.'
          : 'Check and save the text from a PDF, .txt or Markdown file.',
      child: widget.child,
    ),
  );
}
