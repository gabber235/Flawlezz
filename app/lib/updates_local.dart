import 'dart:async';
import 'dart:developer';
import 'dart:io';
import 'dart:isolate';
import 'dart:ui' show AppExitType;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:learner_ui/update_note.dart';

import 'velopack.dart';

/// Updates from the releases on GitHub, or null for an app that does not update
/// itself: one from a package manager, or one that was built by hand.
///
/// Call this first: a release that was downloaded earlier opens instead, and
/// this process ends.
Updates? installedUpdates() {
  // A Mac app that was never dragged to Applications runs from the disk image,
  // or from a copy macOS hides. Neither can be replaced.
  final program = Platform.resolvedExecutable;
  if (Platform.isMacOS &&
      (program.startsWith('/Volumes/') ||
          program.contains('/AppTranslocation/'))) {
    return null;
  }
  try {
    final installer = Velopack.installer;
    if (installer == null) return null;
    Velopack(installer).start();
    return _Releases(installer)..watch();
  } on FileSystemException catch (error) {
    log('Cannot update', name: 'updates', error: error);
    // A system without what the library needs. The app itself can still open.
    // ignore: avoid_catching_errors
  } on ArgumentError catch (error) {
    log('Cannot update', name: 'updates', error: error);
  }
  return null;
}

class _Releases implements Updates {
  _Releases(this._installer);
  final Installer _installer;

  /// Some people never close the app.
  static const _pace = Duration(hours: 6);

  final _ready = ValueNotifier(false);

  @override
  ValueListenable<bool> get ready => _ready;

  @override
  void putAway() => _ready.value = false;

  /// Until there is one. The next start looks for a newer one than that.
  Future<void> watch() async {
    while (!_ready.value) {
      try {
        final installer = _installer;
        _ready.value = await Isolate.run(() => Velopack(installer).download());
      } on Exception catch (failure) {
        // Usually there is no connection. The next round tries again.
        log('No update', name: 'updates', error: failure);
      }
      if (!_ready.value) await Future<void>.delayed(_pace);
    }
  }

  @override
  Future<void> restart() async {
    try {
      Velopack(_installer).openAfterClosing();
    } on VelopackFailure catch (failure) {
      log('Cannot restart', name: 'updates', error: failure);
      rethrow;
    }
    // Cancelable, which lets the screens keep unsent words first.
    await ServicesBinding.instance.exitApplication(AppExitType.cancelable);
  }
}
