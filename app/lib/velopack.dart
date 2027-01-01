/// The part of Velopack (MIT) this app calls: finding a newer release,
/// downloading it and putting it in the place of this one.
///
/// Its library is not a dependency of the app. Only tool/installer.sh adds it,
/// to the downloads for people without a package manager. The signatures below
/// are those of Velopack.h in the version that script pins.
library;

import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';

class VelopackFailure implements Exception {
  const VelopackFailure(this.reason);
  final String reason;

  @override
  String toString() => 'VelopackFailure: $reason';
}

typedef _Handle = Pointer<Void>;

/// vpkc_locator_config_t: where an installed app and its downloads are.
final class _Places extends Struct {
  external Pointer<Utf8> app, updater, downloads, manifest, program;
  @Bool()
  external bool portable;
}

/// What tool/installer.sh adds to the app.
typedef Installer = ({String library, String feed});

/// Calls block until they are done, so keep [download] off the main isolate.
class Velopack {
  Velopack(Installer installer)
    : _library = DynamicLibrary.open(installer.library),
      _feed = installer.feed;

  final DynamicLibrary _library;

  /// The repository with the releases, or the address of a folder with them.
  final String _feed;

  static String get _program => File(Platform.resolvedExecutable).parent.path;

  /// Null for an app that came another way.
  static Installer? get installer {
    final (library, feed) = Platform.isMacOS
        ? (
            '$_program/../Frameworks/velopack_libc.dylib',
            '$_program/../Resources/velopack_feed',
          )
        : Platform.isWindows
        ? ('$_program\\velopack_libc.dll', '$_program\\velopack_feed')
        : ('$_program/lib/velopack_libc.so', '$_program/lib/velopack_feed');
    if (!File(library).existsSync()) return null;
    return (library: library, feed: File(feed).readAsStringSync().trim());
  }

  /// Null where Velopack finds them by itself.
  ///
  /// On Linux it would keep downloads in a folder that every user of the
  /// computer shares, and later run what is in there.
  static Pointer<_Places> _places(Arena memory) {
    if (!Platform.isLinux) return nullptr;
    final told = Platform.environment;
    final app = told['APPIMAGE'], home = told['HOME'];
    // Not opened the way it was packed. Velopack then says what is wrong.
    if (app == null || home == null) return nullptr;
    final cache = told['XDG_CACHE_HOME'] ?? '';
    final downloads = Directory(
      '${cache.startsWith('/') ? cache : '$home/.cache'}'
      '/com.flawlezz.learner/updates',
    )..createSync(recursive: true);
    Pointer<Utf8> text(String value) => value.toNativeUtf8(allocator: memory);
    return memory<_Places>()
      ..ref.app = text(app)
      ..ref.updater = text('$_program/UpdateNix')
      ..ref.downloads = text(downloads.path)
      ..ref.manifest = text('$_program/sq.version')
      ..ref.program = text(_program)
      ..ref.portable = true;
  }

  /// Opens the release that was downloaded earlier, if there is one. That ends
  /// this process, so call it before anything else.
  void start() => using((memory) {
    final places = _places(memory);
    if (places != nullptr) {
      _library.lookupFunction<
        Void Function(Pointer<_Places>),
        void Function(Pointer<_Places>)
      >('vpkc_app_set_locator')(places);
    }
    _library.lookupFunction<Void Function(_Handle), void Function(_Handle)>(
      'vpkc_app_run',
    )(nullptr);
  });

  /// Downloads the newest release and checks it. False means this is the
  /// newest.
  bool download() => _managing((manager, memory) {
    final update = memory<_Handle>();
    final found = _library
        .lookupFunction<
          Int8 Function(_Handle, Pointer<_Handle>),
          int Function(_Handle, Pointer<_Handle>)
        >('vpkc_check_for_updates')(manager, update);
    switch (found) {
      case 0:
        break;
      // This is the newest, or nothing was released for this system yet.
      case 1 || 2:
        return false;
      default:
        throw _failure();
    }
    try {
      final downloaded = _library
          .lookupFunction<
            Bool Function(_Handle, _Handle, _Handle, _Handle),
            bool Function(_Handle, _Handle, _Handle, _Handle)
          >('vpkc_download_updates')(manager, update.value, nullptr, nullptr);
      if (!downloaded) throw _failure();
      return true;
    } finally {
      _free('vpkc_free_update_info', update.value);
    }
  });

  /// Waits, outside this process, for the app to close. Then it puts the
  /// downloaded release in its place and opens that.
  void openAfterClosing() => _managing((manager, memory) {
    final release = memory<_Handle>();
    final pending = _library
        .lookupFunction<
          Bool Function(_Handle, Pointer<_Handle>),
          bool Function(_Handle, Pointer<_Handle>)
        >('vpkc_update_pending_restart')(manager, release);
    if (!pending) throw const VelopackFailure('Nothing was downloaded');
    try {
      final waiting =
          _library.lookupFunction<
            Bool Function(_Handle, _Handle, Bool, Bool, _Handle, Size),
            bool Function(_Handle, _Handle, bool, bool, _Handle, int)
          >('vpkc_wait_exit_then_apply_updates')(
            manager,
            release.value,
            true, // Without windows of its own.
            true, // Opens the app again.
            nullptr,
            0,
          );
      if (!waiting) throw _failure();
    } finally {
      _free('vpkc_free_asset', release.value);
    }
  });

  T _managing<T>(T Function(_Handle manager, Arena memory) use) =>
      using((memory) {
        final manager = memory<_Handle>();
        final made =
            _library.lookupFunction<
              Bool Function(
                Pointer<Utf8>,
                _Handle,
                Pointer<_Places>,
                Pointer<_Handle>,
              ),
              bool Function(
                Pointer<Utf8>,
                _Handle,
                Pointer<_Places>,
                Pointer<_Handle>,
              )
            >('vpkc_new_update_manager')(
              _feed.toNativeUtf8(allocator: memory),
              nullptr,
              _places(memory),
              manager,
            );
        if (!made) throw _failure();
        try {
          return use(manager.value, memory);
        } finally {
          _free('vpkc_free_update_manager', manager.value);
        }
      });

  void _free(String by, _Handle what) => _library
      .lookupFunction<Void Function(_Handle), void Function(_Handle)>(by)(what);

  VelopackFailure _failure() => using((memory) {
    const size = 2048;
    final reason = memory<Uint8>(size).cast<Utf8>();
    _library.lookupFunction<
      Size Function(Pointer<Utf8>, Size),
      int Function(Pointer<Utf8>, int)
    >('vpkc_get_last_error')(reason, size);
    return VelopackFailure(reason.toDartString());
  });
}
