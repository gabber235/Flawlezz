import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Lets Escape go [back], like in a lesson, wherever the focus is. While
/// typing it only puts the text field down, so nothing written is lost.
class EscapeBack extends StatefulWidget {
  const EscapeBack({super.key, required this.back, required this.child});
  final VoidCallback? back;
  final Widget child;

  @override
  State<EscapeBack> createState() => _EscapeBackState();
}

class _EscapeBackState extends State<EscapeBack> {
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
  Widget build(BuildContext context) => widget.child;
}
