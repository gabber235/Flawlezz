import 'package:material_ui/material_ui.dart';

import 'study.dart';

/// The conversation sits directly on the sky, including at the brighter
/// horizon. Keep the opaque part of each surface close to the sky above it.
extension HomePalette on Study {
  Color get lavender => pick(0xff594590, 0xffcdc1f7, 0xff9aeacb);
  Color get panel => pick(0xfffffaf5, 0xff2e284e, 0xff12393f);
  Color get rim => pick(0x405e426a, 0x4dcdc1f7, 0x4d9aeacb);
  Color get action => pick(0xff55407e, 0xffded2ff, 0xff91e4cd);
  Color get onAction => pick(0xffffffff, 0xff2a1e47, 0xff133930);
  Color get secondary => pick(0xff594762, 0xffd0c8e3, 0xffc6dedb);

  /// [base] in the colors of the sky, for the pages that lie on it.
  ThemeData onSky(ThemeData base) => base.copyWith(
    colorScheme: base.colorScheme.copyWith(
      primary: action,
      onPrimary: onAction,
      surface: panel,
      onSurfaceVariant: secondary,
      outlineVariant: rim,
    ),
    snackBarTheme: base.snackBarTheme.copyWith(
      backgroundColor: panel,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: rim),
      ),
    ),
    dialogTheme: base.dialogTheme.copyWith(backgroundColor: panel),
  );
}
