/// Keeps an app that no package manager looks after up to date.
library;

export 'updates_local.dart' if (dart.library.js_interop) 'updates_web.dart';
