import 'package:material_ui/material_ui.dart';

import 'study.dart';

/// The conversation sits directly on the sky, including at the brighter
/// horizon. Keep the opaque part of each surface close to the sky above it.
extension HomePalette on Study {
  Color get lavender =>
      dark ? const Color(0xffcdc1f7) : const Color(0xff594590);
  Color get panel => dark ? const Color(0xff2e284e) : const Color(0xfffffaf5);
  Color get rim => dark ? const Color(0x4dcdc1f7) : const Color(0x405e426a);
  Color get action => dark ? const Color(0xffded2ff) : const Color(0xff55407e);
  Color get onAction => dark ? const Color(0xff2a1e47) : Colors.white;
  Color get secondary =>
      dark ? const Color(0xffd0c8e3) : const Color(0xff594762);
}
