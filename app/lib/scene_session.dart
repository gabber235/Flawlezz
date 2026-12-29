import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:learner_ui/composition/audible_workbench.dart';
import 'package:learner_ui/composition/bench/circuit.dart';
import 'package:learner_ui/composition/bench/mat.dart' show ampsText;
import 'package:learner_ui/composition/engine.dart' show Problem, Quantity;
import 'package:learner_ui/lesson_key.dart';
import 'package:learner_ui/study.dart';
import 'package:material_ui/material_ui.dart';

import 'auth.dart';
import 'lessons.dart';
import 'scene_draft.dart';

/// What a lesson offers of its editable scene.
enum SceneMode { off, readOnly, live }

/// Scenes are opt-in: `--dart-define=FLAWLEZZ_SCENES=true`. To roll back while
/// keeping saved work readable, set `FLAWLEZZ_SCENES_READ_ONLY=true`, which
/// wins over the first switch and never writes.
const configuredScenes = bool.fromEnvironment('FLAWLEZZ_SCENES_READ_ONLY')
    ? SceneMode.readOnly
    : bool.fromEnvironment('FLAWLEZZ_SCENES')
    ? SceneMode.live
    : SceneMode.off;

/// Matches `limits.sceneBytes` in backend/convex/scenes.ts, which refuses more.
const maxSceneBytes = 262144;

enum SceneAccess {
  idle,
  loading,
  offline,

  /// Saved by a version this app cannot show whole. Nothing may overwrite it.
  unavailable,
  open,
}

enum SceneSaving {
  saved,
  saving,
  retrying,
  conflict,

  /// Final for this scene. The next edit is tried again.
  tooLarge,
  refused,
}

typedef _Save = ({int expectedRevision, String operationId, String scene});

/// Keeps one lesson's scene on this device in step with its private
/// checkpoints.
///
/// Saves run one at a time. Edits made meanwhile coalesce into the newest one.
/// A save whose answer was lost is repeated unchanged until its fate is known,
/// so it can never land twice. On a conflict nothing is written until the
/// learner chooses, and [scene] stays their local work.
class SceneSync extends ChangeNotifier {
  SceneSync({
    required this.lessons,
    required this.threadId,
    required this.readOnly,
    required this.onRefused,
    this.drafts,
    this.usable = _opens,
  });

  final Lessons lessons;
  final String threadId;
  final bool readOnly;

  /// Where unsaved work survives a restart. Its failures never stop a save.
  final SceneDrafts? drafts;

  /// Whether this version of the app can show all of a saved scene.
  final bool Function(String scene) usable;

  /// The account or the lesson is no longer available. Syncing has stopped.
  final void Function(Exception reason) onRefused;

  static bool _opens(String scene) => restoreBench(scene) != null;

  SceneAccess get access => _access;
  SceneAccess _access = SceneAccess.idle;

  SceneSaving get saving => _saving;
  SceneSaving _saving = SceneSaving.saved;

  /// What the learner sees, or null for a scene nobody has changed yet.
  String? get scene => _scene;
  String? _scene;

  /// Counts the times [scene] was replaced from outside the editor, which
  /// then has to open again.
  int get opening => _opening;
  int _opening = 0;

  /// The newer checkpoint behind a conflict, once it has been fetched.
  SceneCheckpoint? get theirs => _theirs;
  SceneCheckpoint? _theirs;
  bool get theirsUsable => _theirsUsable;
  bool _theirsUsable = false;

  bool get unsaved => _draft != null || _inFlight != null;

  int _revision = 0;

  /// The newest local scene that no save carries yet.
  String? _draft;

  /// Kept until the server has answered, with the same arguments every time.
  _Save? _inFlight;

  Timer? _retry;
  int _failures = 0;
  bool _closed = false;
  bool _pumping = false;

  /// The learner is deciding what to do with unsaved work.
  bool _paused = false;
  Future<void> _pumped = Future.value();
  Future<void> _loaded = Future.value();

  /// What the device should hold, null for nothing.
  SceneDraft? _wanted;
  bool _keeping = false;
  bool _isKept = false;
  Future<void> _kept = Future.value();

  /// The conflict that [_fetched] is about. An answer for another is dropped.
  int _conflict = 0;
  int? _fetching;
  Future<void> _fetched = Future.value();

  /// Fetches the saved scene. Does nothing once it is open.
  Future<void> load() {
    if (_closed ||
        _access == SceneAccess.loading ||
        _access == SceneAccess.open) {
      return _loaded;
    }
    return _loaded = _load();
  }

  Future<void> _load() async {
    _access = SceneAccess.loading;
    notifyListeners();
    try {
      final saved = await lessons.loadScene(threadId);
      if (_closed) return;
      if (saved != null && !usable(saved.scene)) {
        _access = SceneAccess.unavailable;
      } else {
        // The server has just confirmed whose lesson this is.
        final draft = readOnly ? null : await drafts?.read(threadId);
        if (_closed) return;
        _revision = saved?.revision ?? 0;
        _scene = saved?.scene;
        if (draft != null) _recover(draft, saved);
        _opening++;
        _access = SceneAccess.open;
      }
    } on Exception catch (error) {
      if (_closed || _refused(error)) return;
      _access = SceneAccess.offline;
    }
    notifyListeners();
  }

  void _recover(SceneDraft draft, SceneCheckpoint? saved) {
    // Its save had landed after all.
    if (draft.scene == saved?.scene) return _keep();
    if (!usable(draft.scene)) return;
    _scene = _draft = draft.scene;
    if (saved == null || saved.revision == draft.revision) {
      unawaited(_pump());
      return;
    }
    _revision = draft.revision;
    _conflict++;
    _theirs = saved;
    _theirsUsable = true;
    _saving = SceneSaving.conflict;
  }

  /// Makes the device hold exactly the work that is still unsaved.
  void _keep() {
    if (drafts == null || readOnly) return;
    final work = _draft ?? _inFlight?.scene;
    _wanted = work == null ? null : (revision: _revision, scene: work);
    if (_keeping) return;
    _keeping = true;
    _kept = _writeDraft(drafts!);
  }

  Future<void> _writeDraft(SceneDrafts drafts) async {
    SceneDraft? goal;
    do {
      goal = _wanted;
      _isKept = goal == null
          ? await drafts.clear(threadId)
          : await drafts.write(threadId, goal);
    } while (_wanted != goal);
    _keeping = false;
  }

  /// Whether the unsaved work will still be on this device later.
  Future<bool> isKept() async {
    await _kept;
    return _wanted != null && _isKept;
  }

  /// Tries once to save everything. If that fails, nothing more is sent until
  /// [resumeSaving] or [discard]. Returns whether nothing is left unsaved.
  Future<bool> saveOrPause() async {
    await flush();
    if (_closed || !unsaved) return !unsaved;
    _paused = true;
    _retry?.cancel();
    // An edit may have started another save just before the pause.
    if (_pumping) await _pumped;
    if (!unsaved) _paused = false;
    return !unsaved;
  }

  void resumeSaving() {
    if (!_paused) return;
    _paused = false;
    unawaited(flush());
  }

  /// Lets go of unsaved work, on the learner's explicit request, and stops
  /// syncing. The answer to a save still on its way is ignored.
  void discard() {
    _stop();
    _draft = null;
    _inFlight = null;
    _keep();
  }

  /// Takes the newest committed scene from the editor.
  void save(String scene) {
    if (_closed || readOnly || _access != SceneAccess.open) return;
    _scene = scene;
    _draft = scene;
    _keep();
    notifyListeners();
    if (_saving == SceneSaving.conflict) return;
    if (_paused) return;
    // A scheduled retry carries this draft too, right after the older save.
    if (_retry?.isActive ?? false) return;
    unawaited(_pump());
  }

  /// Tries at once, for example when the app returns to the foreground.
  void resume() {
    if (_retry?.isActive ?? false) unawaited(flush());
  }

  /// Tries once to save everything. Returns whether nothing is left unsaved.
  Future<bool> flush() async {
    _retry?.cancel();
    if (!_closed && !_paused && unsaved && _saving != SceneSaving.conflict) {
      await _pump();
    }
    return !unsaved;
  }

  /// Stops syncing and waits for calls that still hold this account's token.
  Future<void> close() async {
    _stop();
    await _loaded;
    await _pumped;
    await _fetched;
    await _kept;
  }

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  void _stop() {
    _closed = true;
    _retry?.cancel();
  }

  Future<void> _pump() {
    if (_pumping) return _pumped;
    _pumping = true;
    return _pumped = _saveAll();
  }

  Future<void> _saveAll() async {
    // Yield first, so a burst of edits in one frame becomes a single save.
    await null;
    try {
      while (!_closed && !_paused && unsaved) {
        if (!await _saveNext()) return;
      }
      if (!_closed && !unsaved) _show(SceneSaving.saved);
    } finally {
      // Not a moment later, or an edit in between would wait for the next one.
      _pumping = false;
    }
  }

  /// Returns whether saving can go on.
  Future<bool> _saveNext() async {
    final _Save save;
    if (_inFlight case final unanswered?) {
      save = unanswered;
    } else {
      final draft = _draft!;
      if (utf8.encode(draft).length > maxSceneBytes) {
        _show(SceneSaving.tooLarge);
        return false;
      }
      save = _inFlight = (
        expectedRevision: _revision,
        operationId: _operationId(),
        scene: draft,
      );
      _draft = null;
    }
    _show(SceneSaving.saving);
    try {
      final result = await lessons.saveScene(
        threadId,
        expectedRevision: save.expectedRevision,
        operationId: save.operationId,
        scene: save.scene,
      );
      if (_inFlight?.operationId != save.operationId) return false;
      _failures = 0;
      _inFlight = null;
      if (result.conflict) {
        // A conflict means this save never landed, so it is a draft again.
        _draft ??= save.scene;
        _keep();
        if (_closed) return false;
        _conflict++;
        _show(SceneSaving.conflict);
        // Not awaited: a choice made meanwhile has to be able to save.
        unawaited(fetchTheirs());
        return false;
      }
      _revision = result.revision;
      _keep();
      return true;
    } on Exception catch (error) {
      if (_closed || _refused(error)) return false;
      if (error == SceneFailure.refused) {
        _failures = 0;
        _inFlight = null;
        // Newer work may well be accepted.
        if (_draft != null) return true;
        _draft = save.scene;
        _show(SceneSaving.refused);
        return false;
      }
      if (!_paused) {
        _retry = Timer(
          Duration(seconds: min(60, 2 << min(_failures++, 5))),
          () => unawaited(_pump()),
        );
      }
      _show(SceneSaving.retrying);
      return false;
    }
  }

  /// Fetches the checkpoint a conflict is about. Safe to repeat.
  Future<void> fetchTheirs() {
    if (_closed || _saving != SceneSaving.conflict) return Future.value();
    if (_fetching == _conflict) return _fetched;
    // An older request may still be running. Closing has to wait for both.
    return _fetched = Future.wait([_fetched, _fetch(_conflict)]);
  }

  Future<void> _fetch(int conflict) async {
    _fetching = conflict;
    bool over() =>
        _closed || _conflict != conflict || _saving != SceneSaving.conflict;
    try {
      final saved = await lessons.loadScene(threadId);
      if (over() || saved == null) return;
      if (saved.scene == _draft) {
        // Both sides hold the same work. There is nothing to choose.
        _draft = null;
        _settle(saved);
        return;
      }
      _theirs = saved;
      _theirsUsable = usable(saved.scene);
      notifyListeners();
    } on Exception catch (error) {
      if (!_closed) _refused(error);
      // Otherwise the learner can check again. Their draft is untouched.
    } finally {
      if (_fetching == conflict) _fetching = null;
    }
  }

  /// Saves this device's work as the newest checkpoint, after [theirs]. Never
  /// covers work this version cannot show.
  void keepMine() {
    final saved = _theirs;
    if (_closed || saved == null || !_theirsUsable) return;
    _settle(saved);
    unawaited(_pump());
  }

  /// Opens the saved work and lets go of this device's unsaved work.
  void useTheirs() {
    final saved = _theirs;
    if (_closed || saved == null || !_theirsUsable) return;
    _draft = null;
    _scene = saved.scene;
    _opening++;
    _settle(saved);
  }

  void _settle(SceneCheckpoint saved) {
    _revision = saved.revision;
    _theirs = null;
    _keep();
    _show(SceneSaving.saved);
  }

  void _show(SceneSaving next) {
    _saving = next;
    notifyListeners();
  }

  bool _refused(Exception error) {
    if (error != AuthFailure.expired && error != LessonFailure.inaccessible) {
      return false;
    }
    _stop();
    onRefused(error);
    return true;
  }

  static final _random = Random.secure();
  static String _operationId() => [
    for (var i = 0; i < 16; i++)
      _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ].join();
}

/// What the meter on [scene] says, in words the learner can send, or null when
/// the model has no reading. A null [scene] is an untouched bench.
///
/// It is computed from the committed scene, never from a drag in progress.
String? benchReading(String? scene) {
  final bench = scene == null ? newBench() : restoreBench(scene);
  if (bench == null) return null;
  return switch (bench.amps) {
    Quantity(:final value, unit: 'A') when value.isFinite =>
      'On my bench the meter reads ${ampsText(value)} A with the dial at '
          '${bench.ohms.toStringAsFixed(1)} Ω.',
    _ => null,
  };
}

/// Why [benchReading] has nothing to say.
String _noReading(String? scene) {
  final amps = (scene == null ? newBench() : restoreBench(scene))?.amps;
  return amps is Problem
      ? 'There’s no reading to add. ${amps.message}'
      : 'There’s no reading to add right now.';
}

/// The lesson's workbench with the state of its saves. Opening it is what
/// first fetches the scene.
class SceneBench extends StatefulWidget {
  const SceneBench({super.key, required this.sync, required this.addToDraft});

  final SceneSync sync;

  /// Puts a line in the unsent answer. Null while the answer cannot change.
  final ValueChanged<String>? addToDraft;

  @override
  State<SceneBench> createState() => _SceneBenchState();
}

class _SceneBenchState extends State<SceneBench> {
  /// About the scene it was asked for, so it goes away with the next edit.
  ({String? scene, String text})? remark;

  /// The saved checkpoint on show, while the learner has yet to choose.
  SceneCheckpoint? inspected;

  SceneSync get sync => widget.sync;

  @override
  void initState() {
    super.initState();
    // Loading notifies at once, which must not happen while building.
    scheduleMicrotask(sync.load);
  }

  void _addReading() {
    final scene = sync.scene;
    final reading = benchReading(scene);
    if (reading != null) widget.addToDraft?.call(reading);
    setState(
      () => remark = (
        scene: scene,
        text: reading == null
            ? _noReading(scene)
            : 'Added to your answer. It isn’t sent yet.',
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: sync,
    builder: (context, _) => switch (sync.access) {
      SceneAccess.idle || SceneAccess.loading => const Center(
        child: CircularProgressIndicator(
          semanticsLabel: 'Opening the circuit demo',
        ),
      ),
      SceneAccess.offline => _message(
        'Couldn’t open your bench. Check your connection and try again.',
        retry: true,
      ),
      SceneAccess.unavailable => _message(
        'This bench was saved with parts this version of Flawlezz doesn’t '
        'have. It’s kept as it is. Update Flawlezz, then check again.',
        retry: true,
      ),
      SceneAccess.open when sync.readOnly && sync.scene == null => _message(
        'This lesson has no saved bench.',
      ),
      SceneAccess.open => _open(),
    },
  );

  Widget _message(String text, {bool retry = false}) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            liveRegion: true,
            child: Text(text, textAlign: TextAlign.center, style: _style()),
          ),
          if (retry) ...[
            const SizedBox(height: 16),
            LessonKey(
              onPressed: sync.load,
              icon: Icons.refresh_rounded,
              label: 'Check again',
            ),
          ],
        ],
      ),
    ),
  );

  TextStyle _style({bool quiet = false}) {
    final study = Study.of(context);
    return TextStyle(
      color: quiet ? study.muted : study.ink,
      fontSize: 16,
      height: 1.35,
    );
  }

  /// A newer checkpoint, or a choice, ends the look at an older one.
  bool get _inspecting => inspected != null && inspected == sync.theirs;

  Widget _layer(Widget child, {required bool shown}) => Offstage(
    offstage: !shown,
    child: TickerMode(
      enabled: shown,
      child: ExcludeFocus(excluding: !shown, child: child),
    ),
  );

  Widget _open() => LayoutBuilder(
    builder: (context, box) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Stays alive, so looking at the other one costs no work.
              _layer(
                AudibleWorkbench(
                  key: ValueKey(sync.opening),
                  initialScene: sync.scene,
                  onSave: sync.save,
                  readOnly: sync.readOnly,
                ),
                shown: !_inspecting,
              ),
              if (_inspecting)
                AudibleWorkbench(
                  key: ValueKey(('saved', inspected!.revision)),
                  initialScene: inspected!.scene,
                  readOnly: true,
                ),
            ],
          ),
        ),
        ConstrainedBox(
          constraints: BoxConstraints(maxHeight: box.maxHeight * .5),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
            child: sync.saving == SceneSaving.conflict
                ? _conflict()
                : _status(),
          ),
        ),
      ],
    ),
  );

  Widget _status() {
    final said = remark?.scene == sync.scene ? remark?.text : null;
    final (text, quiet) = switch (sync.saving) {
      _ when sync.readOnly => ('', true),
      SceneSaving.tooLarge => (
        'This bench has too much history to save. Your latest changes '
            'aren’t in your account.',
        false,
      ),
      SceneSaving.refused => (
        'This bench couldn’t be saved. Your latest changes aren’t in your '
            'account.',
        false,
      ),
      SceneSaving.retrying => ('Not saved yet. Trying again soon.', false),
      SceneSaving.saving => ('Saving…', true),
      _ => (sync.scene == null ? '' : 'Saved', true),
    };
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      runSpacing: 6,
      children: [
        // Two lines, so an answer to a tap never hides unsaved work.
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (line, soft) in [(text, quiet), (said ?? '', true)])
              if (line.isNotEmpty)
                Semantics(
                  liveRegion: true,
                  child: Text(line, style: _style(quiet: soft)),
                ),
          ],
        ),
        LessonKey(
          onPressed: widget.addToDraft == null ? null : _addReading,
          icon: Icons.edit_note_rounded,
          label: 'Add reading to answer',
        ),
      ],
    );
  }

  Widget _conflict() {
    final saved = sync.theirs;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          liveRegion: true,
          child: Text(
            _inspecting
                ? 'You’re looking at the saved bench. Yours is still here.'
                : [
                    'This bench was also changed somewhere else. Nothing has '
                        'been overwritten.',
                    if (saved == null)
                      'Check again to see the saved bench.'
                    else if (!sync.theirsUsable)
                      'The saved bench needs a newer version of Flawlezz. '
                          'Your changes here aren’t in your account.'
                    else
                      'Look at the saved bench before you choose.',
                  ].join(' '),
            style: _style(),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 10,
          runSpacing: 8,
          children: saved != null && sync.theirsUsable
              ? [
                  LessonKey(
                    onPressed: () =>
                        setState(() => inspected = _inspecting ? null : saved),
                    icon: Icons.visibility_outlined,
                    label: _inspecting
                        ? 'Look at mine'
                        : 'Look at the saved bench',
                  ),
                  LessonKey(
                    onPressed: sync.keepMine,
                    label: 'Keep my bench',
                    tone: KeyTone.accent,
                  ),
                  LessonKey(
                    onPressed: sync.useTheirs,
                    label: 'Use the saved bench',
                  ),
                ]
              : [
                  LessonKey(
                    onPressed: sync.fetchTheirs,
                    icon: Icons.refresh_rounded,
                    label: 'Check again',
                  ),
                ],
        ),
      ],
    );
  }
}
