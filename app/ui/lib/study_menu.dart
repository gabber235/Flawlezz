import 'package:material_ui/material_ui.dart';

import 'home_palette.dart';
import 'study.dart';

/// Something to choose in a [StudyMenu]. Without [go] it cannot be chosen now.
typedef MenuChoice = ({String label, IconData icon, VoidCallback? go});

/// A small menu on the button from [builder].
class StudyMenu extends StatelessWidget {
  const StudyMenu({super.key, required this.choices, required this.builder});
  final List<MenuChoice> choices;
  final Widget Function(BuildContext context, VoidCallback open) builder;

  @override
  Widget build(BuildContext context) {
    final study = Study.of(context);
    return MenuAnchor(
      alignmentOffset: const Offset(0, 8),
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(study.panel),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(vertical: 6),
        ),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: study.rim),
          ),
        ),
      ),
      menuChildren: [
        for (final (:label, :icon, :go) in choices)
          MenuItemButton(
            onPressed: go,
            leadingIcon: Icon(icon, size: 21),
            style: MenuItemButton.styleFrom(
              foregroundColor: study.ink,
              iconColor: study.secondary,
              minimumSize: const Size(196, 48),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              textStyle: const TextStyle(
                fontFamily: Study.reading,
                fontSize: 16,
              ),
            ),
            child: Text(label),
          ),
      ],
      builder: (context, menu, _) =>
          builder(context, () => menu.isOpen ? menu.close() : menu.open()),
    );
  }
}
