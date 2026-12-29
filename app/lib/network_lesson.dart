import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:learner_ui/composition/engine.dart';
import 'package:learner_ui/composition/network/art.dart';
import 'package:learner_ui/composition/network/book.dart';
import 'package:learner_ui/composition/network/desk.dart';
import 'package:learner_ui/composition/network/diagram.dart';
import 'package:learner_ui/composition/network/snapshot.dart';
import 'package:learner_ui/lesson_canvas.dart' show CanvasLeaving;
import 'package:material_ui/material_ui.dart';

import 'drawing_sync.dart';

/// Local to one installation, with [sync] for the others. Queue reads behind writes too, so reopening a
/// lesson during a pending save never reloads the previous drawing.
class NetworkDraft {
  const NetworkDraft(this.storage, this.key, {this.sync});
  static const offline = NetworkDraft(
    FlutterSecureStorage(
      mOptions: MacOsOptions(usesDataProtectionKeychain: false),
    ),
    'flawlezz.network.offline',
  );
  final FlutterSecureStorage storage;
  final String key;
  final DrawingSync Function(Future<void> Function(Agreed) agree)? sync;
  static final _pending = <String, Future<void>>{};
  static const _patience = Duration(seconds: 5);

  Future<T> _queue<T>(Future<T> Function() work) {
    final prior = _pending[key] ?? Future<void>.value();
    // Timing out the UI doesn't cancel an in-flight Keychain write. Keep
    // its place until it actually finishes. Skip requests that expired
    // before they got a turn, so they can't change a drawing after exit.
    var expired = false;
    final task = prior.then((_) {
      if (expired) throw TimeoutException('Drawing store busy');
      return work();
    });
    final done = task.then<void>((_) {}, onError: (Object _) {});
    _pending[key] = done;
    done.whenComplete(() {
      if (_pending[key] == done) _pending.remove(key);
    });
    return task.timeout(
      _patience,
      onTimeout: () {
        expired = true;
        throw TimeoutException('Drawing store busy');
      },
    );
  }

  // Reads have no side effects. Let a retry through if the platform stalls.
  Future<String?> _load() => storage.read(key: key).timeout(_patience);

  Future<NetworkBook> read({bool sketch = false}) => _queue(() async {
    final raw = await _load();
    if (raw == null) return sketch ? NetworkBook.sketch() : NetworkBook();
    try {
      return NetworkBook.restore(raw);
    } on FormatException {
      throw const SceneConflict('Cannot read this drawing.');
    }
  });

  /// Preserve an unreadable value before the learner starts a replacement.
  Future<void> recover(NetworkBook book) => _queue(() async {
    final raw = await _load();
    if (raw != null) {
      await storage.write(
        key: '$key.recovery.${DateTime.now().microsecondsSinceEpoch}',
        value: raw,
      );
    }
    await storage.write(key: key, value: book.save());
  });

  /// Deletes what is kept here, with the copies [recover] made. It waits for a
  /// write under way, which would bring the drawing back.
  Future<void> forget() => _queue(() async {
    final all = await storage.readAll();
    for (final kept in all.keys.toList()) {
      if (kept == key || kept.startsWith('$key.recovery.')) {
        await storage.delete(key: kept);
      }
    }
  });

  Future<void> write(NetworkBook book) =>
      _queue(() => storage.write(key: key, value: book.save()));

  /// Notes that the account has what is kept here. When something else is
  /// kept by now, that needs its own answer from the account.
  Future<void> agree(Agreed agreed) => _queue(() async {
    final raw = await _load();
    if (raw == null) return;
    final book = NetworkBook.restore(raw);
    if (!DrawingSync.same(DrawingSync.marks(book), agreed.marks)) return;
    await storage.write(key: key, value: (book..agreed = agreed).save());
  });
}

class NetworkLesson extends StatefulWidget {
  const NetworkLesson({
    super.key,
    required this.leave,
    this.store,
    this.turn,
    this.diagram,
    this.prompt,
    this.setup = NetworkSetup.explore,
    this.useResult,
    this.onDrawn,
    this.inLesson = false,
  });
  final NetworkDraft? store;
  final int? turn;
  final TutorDiagram? diagram;
  final String? prompt;
  final NetworkSetup setup;

  /// Completes once the lesson has closed, or when the learner stays.
  final FutureOr<void> Function() leave;
  final bool inLesson;
  final ValueChanged<String>? useResult;

  /// The learner changed something on the canvas.
  final VoidCallback? onDrawn;

  @override
  State<NetworkLesson> createState() => NetworkLessonState();
}

class NetworkLessonState extends State<NetworkLesson> {
  NetworkBook? book;
  String? hint;
  bool unreadable = false, failed = false, damaged = false;
  bool tooLarge = false;
  bool dirty = false, leaving = false, confirmLoss = false;
  Future<void>? writing;

  DrawingSync? sync;

  /// Work from another device, waiting for the learner to put down the pen.
  VoidCallback? arrival;
  late final AppLifecycleListener lifecycle;

  @override
  void initState() {
    super.initState();
    lifecycle = AppLifecycleListener(
      onHide: () => unawaited(sync?.flush()),
      onResume: () {
        unawaited(sync?.flush());
        _catchUp();
      },
    );
    _join();
    _open();
  }

  @override
  void dispose() {
    lifecycle.dispose();
    sync?.close().ignore();
    super.dispose();
  }

  void _join() {
    final store = widget.store;
    sync = store?.sync?.call(store.agree)
      ?..onBehind = _catchUp
      ..onTooLarge = () => setState(() {});
  }

  Future<void> _catchUp() async {
    final mine = book;
    if (mine == null || unreadable) return;
    final theirs = await sync?.pull(mine);
    // Another book may have been opened meanwhile.
    if (theirs != null && mounted && book == mine) _receive(theirs);
  }

  void _receive(({int revision, NetworkBook book}) theirs) {
    if (book == null || unreadable) return;
    setState(
      () => arrival = () {
        if (sync!.merge(book!, theirs)) _save();
      },
    );
  }

  @override
  void didUpdateWidget(NetworkLesson oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Direct entry gets a new lesson ID only after the first send.
    if (oldWidget.store == null && widget.store != null) {
      _join();
      if (dirty) _save();
    }
  }

  /// The page that is open as a PNG, or null while it is empty.
  Future<Uint8List?> show() async {
    final page = book?.current;
    return page == null || !hasWork(page) ? null : await snapshot(page);
  }

  bool get blank => book == null || !hasWork(book!.current);

  Future<void> _open() async {
    if (book != null) {
      setState(() {
        book = null;
        unreadable = damaged = false;
        hint = null;
      });
    }
    final sketch =
        widget.inLesson && (widget.turn == null || widget.diagram != null);
    NetworkBook fresh() => sketch ? NetworkBook.sketch() : NetworkBook();
    try {
      book = await widget.store?.read(sketch: sketch) ?? fresh();
    } on Exception catch (error) {
      damaged = error is SceneConflict;
      // Never replace an inaccessible or newer save with a blank drawing.
      unreadable = true;
      book = fresh();
    }
    if (!mounted) return;
    try {
      if (widget.diagram case final drawing?) {
        if (book!.illustrate(widget.turn!, drawing) && !unreadable) _save();
      } else {
        hint = book!.prepare(widget.setup, turn: widget.turn);
        if (widget.turn != null && !unreadable) _save();
      }
    } on Problem catch (e) {
      hint = e.message;
    }
    setState(() {});
    // Also what an earlier visit could not send.
    if (!unreadable && !dirty) sync?.changed(book!);
    // The question is on this page too, so it never waits for a drawing.
    unawaited(_catchUp());
  }

  Future<void> _recover() async {
    if (leaving) return;
    setState(() => leaving = true);
    try {
      await widget.store!.recover(book!);
      if (mounted) {
        setState(
          () => dirty = unreadable = damaged = failed = confirmLoss = false,
        );
        // The account may still have it.
        unawaited(_catchUp());
        sync?.changed(book!);
      }
    } on Exception {
      if (mounted) setState(() => failed = true);
    } finally {
      if (mounted) setState(() => leaving = false);
    }
  }

  // Keep at most one write in flight. A burst of strokes only needs one
  // more snapshot, containing all edits made during the previous write.
  void _save() {
    dirty = true;
    confirmLoss = false;
    if (unreadable || widget.store == null) return;
    writing ??= _flush();
  }

  Future<void> _flush() async {
    try {
      while (dirty) {
        dirty = false;
        await widget.store!.write(book!);
        sync?.changed(book!);
      }
      if (mounted && failed) setState(() => failed = confirmLoss = false);
    } on Exception catch (e) {
      tooLarge = e is SceneConflict && e.reason == ConflictReason.tooLarge;
      dirty = true;
      if (mounted) setState(() => failed = true);
    } finally {
      writing = null;
    }
  }

  Future<void> finish() async {
    if (leaving) return;
    final goodbye = CanvasLeaving()..dispatch(context);
    setState(() => leaving = true);
    await goodbye.ready;
    if (!mounted) return;
    if (await settle()) await widget.leave();
    if (mounted) setState(() => leaving = false);
  }

  /// Waits for the last change to be kept. False when it could not be: the
  /// learner is told, and the next call goes through.
  Future<bool> settle() async {
    await writing;
    if (!mounted) return false;
    if (widget.store == null || !dirty || confirmLoss) return true;
    setState(() => confirmLoss = true);
    return false;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: widget.inLesson ? mat : rim,
    resizeToAvoidBottomInset: false,
    body: book == null
        ? const Center(child: CircularProgressIndicator(color: mint))
        : Column(
            children: [
              if (leaving)
                const SafeArea(
                  bottom: false,
                  child: LinearProgressIndicator(color: mint, minHeight: 2),
                ),
              if (!unreadable && !failed && (sync?.tooLarge ?? false))
                Semantics(
                  liveRegion: true,
                  child: const SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: EdgeInsets.all(10),
                      child: Text(
                        'Saved here, but too large to sync. Erase some work to resume syncing.',
                        style: TextStyle(color: cream),
                      ),
                    ),
                  ),
                ),
              if (unreadable || failed)
                Semantics(
                  liveRegion: true,
                  child: SafeArea(
                    bottom: false,
                    child: Row(
                      children: [
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.all(10),
                            child: Text(
                              confirmLoss
                                  ? 'Changes will be lost. Repeat your action to leave anyway.'
                                  : unreadable && failed
                                  ? 'Couldn’t keep a backup. This drawing is temporary.'
                                  : unreadable
                                  ? 'Couldn’t open saved work. This temporary drawing won’t be saved.'
                                  : tooLarge
                                  ? 'Too large to save. Undo the last addition or erase some work.'
                                  : 'Changes aren’t saved on this device.',
                              style: const TextStyle(color: cream),
                            ),
                          ),
                        ),
                        if (unreadable && damaged)
                          TextButton(
                            onPressed: leaving ? null : _recover,
                            child: const Text(
                              'Back up & replace',
                              style: TextStyle(color: mint),
                            ),
                          )
                        else if (unreadable && !dirty)
                          TextButton(
                            onPressed: _open,
                            child: const Text(
                              'Retry',
                              style: TextStyle(color: mint),
                            ),
                          )
                        else if (failed)
                          TextButton(
                            onPressed: _save,
                            child: const Text(
                              'Retry',
                              style: TextStyle(color: mint),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              Expanded(
                child: AbsorbPointer(
                  absorbing: leaving,
                  child: NetworkDesk(
                    book: book,
                    inLesson: widget.inLesson,
                    request: widget.turn == null
                        ? null
                        : (
                            turn: widget.turn!,
                            setup: widget.setup,
                            diagram: widget.diagram,
                          ),
                    arrival: arrival,
                    prompt: widget.prompt,
                    hint: hint,
                    changed: () {
                      _save();
                      widget.onDrawn?.call();
                    },
                    leave: finish,
                    useResult: widget.useResult,
                  ),
                ),
              ),
            ],
          ),
  );
}
