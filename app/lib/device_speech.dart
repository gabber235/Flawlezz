/// Gives this device a microphone and reading voice, where the app has none of
/// its own for it.
library;

export 'device_speech_local.dart'
    if (dart.library.js_interop) 'device_speech_web.dart';
