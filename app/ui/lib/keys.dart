import 'package:flutter/foundation.dart';

/// Whether a keyboard is always at hand. There the answer line keeps the
/// focus, so typing works at any moment. On a phone, focus opens a keyboard
/// over the reply that just arrived.
bool get hasKeys => switch (defaultTargetPlatform) {
  TargetPlatform.linux ||
  TargetPlatform.macOS ||
  TargetPlatform.windows => true,
  _ => false,
};
