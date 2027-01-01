import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';
import 'package:http/http.dart' as http;
import 'package:learner_ui/composition/experiments.dart';
import 'package:learner_ui/connection.dart';
import 'package:learner_ui/covered.dart';
import 'package:learner_ui/home.dart';
import 'package:learner_ui/home_palette.dart';
import 'package:learner_ui/lesson_ink.dart';
import 'package:learner_ui/passage.dart';
import 'package:learner_ui/picture.dart';
import 'package:learner_ui/sample.dart';
import 'package:learner_ui/sign_in.dart';
import 'package:learner_ui/sign_in_reveal.dart';
import 'package:learner_ui/study.dart';
import 'package:learner_ui/update_note.dart';
import 'package:learner_ui/voice.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:visual_kit/visual_kit.dart' show StagePalette, StageTheme;

import 'auth.dart';
import 'connections.dart';
import 'credits.dart';
import 'device_speech.dart';
import 'home_session.dart';
import 'lesson_session.dart';
import 'lessons.dart';
import 'library.dart';
import 'mac_store.dart';
import 'network_lesson.dart';
import 'scene_draft.dart';
import 'text_size.dart';
import 'updates.dart';
import 'visit.dart';

void main() {
  final updates = installedUpdates();
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.macOS) {
    FlutterSecureStoragePlatform.instance = MacStore(
      getApplicationSupportDirectory,
      keychain: FlutterSecureStoragePlatform.instance,
      isSignIn: Auth.isSignIn,
    );
  }
  addCredits();
  final site = Auth.origin(const String.fromEnvironment('CONVEX_SITE_URL'));
  final deployment = Auth.origin(const String.fromEnvironment('CONVEX_URL'));
  final auth = site == null || deployment == null
      ? null
      : Auth(http.Client(), site: site, deployment: deployment);
  final lessons = auth == null ? null : Lessons(auth);
  if (lessons != null) {
    if (deviceSpeech(lessons.writeDown) case final speech?) {
      VoiceDevice.install(speech);
    }
  }
  runApp(Learner(auth: auth, lessons: lessons, updates: updates));
}

class Learner extends StatelessWidget {
  const Learner({
    required this.auth,
    this.lessons,
    this.now = DateTime.now,
    this.pictures,
    this.updates,
    super.key,
  });
  final Auth? auth;
  final Lessons? lessons;
  final DateTime Function() now;

  /// Where a picture can come from, on this device unless a test says so.
  final List<AttachmentSource>? pictures;

  /// Null for an app that does not update itself.
  final Updates? updates;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Flawlezz',
    debugShowCheckedModeBanner: false,
    theme: learnerTheme(StagePalette.day),
    darkTheme: learnerTheme(StagePalette.night),
    builder: (context, child) => StageTheme(
      palette: Theme.of(context).brightness == Brightness.dark
          ? StagePalette.night
          : StagePalette.day,
      child: KeptTextSize(storage: auth?.storage, child: child!),
    ),
    home: auth == null
        ? const _OfflineEntry()
        : _Gate(auth!, lessons ?? Lessons(auth!), now, pictures, updates),
  );
}

class _OfflineEntry extends StatelessWidget {
  const _OfflineEntry();

  @override
  Widget build(BuildContext context) => EntryStage(
    illustrated: true,
    children: [
      Text(
        'Measure a tree with its shadow',
        style: Study.of(context).title(34),
      ),
      const SizedBox(height: 12),
      const Text(
        'This build has no server connection. Try three questions about shadows and ratios. Your answers stay on this device until you leave the lesson.',
      ),
      const SizedBox(height: 20),
      const SampleButton(),
      TextButton.icon(
        icon: const Icon(Icons.hub_outlined),
        label: const Text('Open network desk'),
        onPressed: () => _network(context),
      ),
      TextButton.icon(
        icon: const Icon(Icons.science_outlined),
        label: const Text('Explore experiments'),
        onPressed: () => _chooseExperiment(context),
      ),
    ],
  );
}

Future<void> _network(BuildContext context) => Navigator.push<void>(
  context,
  MaterialPageRoute(
    builder: (context) => NetworkLesson(
      store: NetworkDraft.offline,
      leave: () => Navigator.pop(context),
    ),
  ),
);

Future<void> _chooseExperiment(BuildContext context) async {
  final study = Study.of(context);
  final selection = await showModalBottomSheet<Experiment>(
    context: context,
    backgroundColor: study.sheet,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: const BoxConstraints(maxWidth: 500),
    builder: (context) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.all(20),
        children: [
          Text('Try an experiment', style: study.title(26)),
          const SizedBox(height: 8),
          Text(
            'The network desk saves on this device. Other examples reset when you leave.',
            style: TextStyle(color: study.muted),
          ),
          const SizedBox(height: 16),
          for (final experiment in Experiment.values)
            ListTile(
              leading: Icon(experiment.icon, color: study.accent),
              title: Text(experiment.title, style: study.title(18)),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.pop(context, experiment),
            ),
        ],
      ),
    ),
  );
  if (!context.mounted || selection == null) return;
  if (selection == Experiment.network) return _network(context);
  await Navigator.push<void>(
    context,
    MaterialPageRoute(
      builder: (context) => Scaffold(
        appBar: AppBar(
          title: Text('Offline experiment', style: study.title(18)),
          backgroundColor: study.paper,
          foregroundColor: study.ink,
          toolbarHeight: 48,
        ),
        body: selection.build(),
      ),
    ),
  );
}

class _Gate extends StatefulWidget {
  const _Gate(this.auth, this.lessons, this.now, this.pictures, this.updates);
  final Updates? updates;
  final List<AttachmentSource>? pictures;
  final DateTime Function() now;
  final Lessons lessons;
  final Auth auth;
  @override
  State<_Gate> createState() => _GateState();
}

enum _Step { restoring, email, code, signedIn, leaving, expired }

class _GateState extends State<_Gate> {
  final email = TextEditingController();
  final code = TextEditingController();
  _Step step = _Step.restoring;
  bool busy = false;
  bool resending = false;
  bool verifying = false;
  String? error;
  Account? account;
  String? threadId, title;
  late final models = ModelConnections(widget.auth);
  Connections? connections;
  String? provider;
  Unsent? rejectedDraft;
  HomeVisit? home;

  /// The lesson being left was finished. Kept until leaving has succeeded, so
  /// trying again after a failure does not forget it.
  bool lessonFinished = false;

  /// The last conversation at Home, in memory, so coming back shows it at once.
  ({String visit, HomeChat said})? chat;

  /// What the learner had not sent when they left a lesson, by its thread. In
  /// memory, so coming back to the lesson gives it back.
  final unsent = <String, Unsent>{};
  bool choosing = false;
  bool signingOut = false;
  bool managing = false;
  final settingsKey = GlobalKey();

  /// A session ended while something else was under way. It closes after that.
  bool closeNext = false;

  /// A lesson just closed and Home is not there yet.
  bool returning = false;
  bool tutorFirst = false;

  @override
  void initState() {
    super.initState();
    _run(_restore);
  }

  @override
  void dispose() {
    email.dispose();
    code.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await action();
    } on AuthFailure catch (failure) {
      if (failure == AuthFailure.expired) _reset();
      error = failure.message;
    } on Rejection catch (reason) {
      error = switch (reason) {
        Rejection.invite => 'Check the invite code or ask for a new one.',
        Rejection.trial =>
          'You already have a trial. Refresh your connections.',
        Rejection.key => 'Check your API key and enter it again.',
      };
    } on Exception {
      error = AuthFailure.unavailable.message;
    } finally {
      if (mounted) setState(() => busy = returning = false);
    }
    if (!mounted || !closeNext) return;
    closeNext = false;
    if (step == _Step.expired || step == _Step.leaving) _close();
  }

  void _close() {
    if (busy) {
      setState(() => closeNext = true);
    } else {
      _run(_finishLeave);
    }
  }

  Future<void> _restore() async {
    account = await widget.auth.restore();
    if (account == null) {
      step = _Step.email;
      return;
    }
    final lesson = await widget.auth.activeLesson(account!.id);
    if (!mounted) return;
    tutorFirst = lesson?.tutorFirst ?? false;
    provider = lesson?.provider;
    threadId = lesson?.threadId;
    title = lesson?.title;
    if (lesson == null) {
      final saved = await widget.auth.homeVisit(account!.id);
      if (!mounted) return;
      if (saved?.pending != null) {
        home = saved;
        step = _Step.signedIn;
        return;
      }
      await _load();
      _openTutor(saved);
    }
    step = _Step.signedIn;
  }

  // This is the automatic route only. Explicit settings visits and rejected
  // drafts still need access to the full connection controls.
  void _openTutor(HomeVisit? saved) {
    final available = connections!.providers.toList();
    choosing = false;
    if (saved != null && available.contains(saved.provider)) {
      home = saved.expired(widget.now())
          ? HomeVisit.fresh(saved.provider, widget.now())
          : saved;
    } else if (available.length == 1) {
      home = HomeVisit.fresh(available.single, widget.now());
    } else {
      choosing = available.length > 1;
    }
  }

  Future<void> _selectConnection(String selected) async {
    if (busy) return;
    final current = home;
    if (current != null && selected != current.provider) {
      final name = selected == 'trial'
          ? connections?.trial?.label ?? paymentLabel(selected)
          : paymentLabel(selected);
      final yes = await showDialog<bool>(
        context: context,
        builder: (context) => Theme(
          data: Study.of(context).onSky(Theme.of(context)),
          child: AlertDialog(
            title: Text('Start a new chat with $name?'),
            content: Text(
              'You’ll lose your draft and won’t be able to reopen this chat. New chats and lessons will use $name. Past lessons stay in History and keep their original connection.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Start new chat'),
              ),
            ],
          ),
        ),
      );
      if (!mounted || busy || yes != true || current != home) return;
    }
    _choose(selected);
  }

  void _choose(String selected) {
    if (managing && selected == home?.provider) {
      setState(() => managing = false);
      return;
    }
    _run(() async {
      final previous = await widget.auth.homeVisit(account!.id);
      managing = false;
      if (previous?.pending != null) {
        choosing = false;
        home = previous;
        return;
      }
      final chosen =
          previous != null &&
              previous.provider == selected &&
              !previous.expired(widget.now())
          ? previous
          : HomeVisit.fresh(selected, widget.now());
      if (rejectedDraft != null) {
        await widget.auth.rememberHome(account!.id, chosen);
        provider = selected;
      } else {
        choosing = false;
        home = chosen;
      }
    });
  }

  void _manage() {
    if (busy) return;
    FocusScope.of(context).unfocus();
    managing = true;
    _run(_refresh);
  }

  Future<void> _load() async {
    connections = null;
    connections = await models.load();
  }

  // Nothing was written, so the known list stays on screen and stays valid if
  // the read fails.
  Future<void> _refresh() async => connections = await models.load();

  // After a timeout the write may already have landed. Retry only the read.
  Future<void> _update(Future<void> Function() write) => _run(() async {
    try {
      await write();
    } on Rejection catch (reason) {
      if (reason == Rejection.trial) connections = null;
      rethrow;
    } on Exception {
      connections = null;
      rethrow;
    }
    await _load();
  });

  Future<void> _send() async {
    email.text = email.text.trim();
    if (!SignIn.validEmail(email.text)) {
      throw AuthFailure.invalidEmail;
    }
    resending = step == _Step.code;
    try {
      await widget.auth.sendCode(email.text);
    } finally {
      resending = false;
    }
    if (!mounted) return;
    if (step == _Step.code) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('New code sent.')));
    }
    code.clear();
    step = _Step.code;
  }

  Future<void> _verify() async {
    if (code.text.length != 6) {
      error = 'Enter all six digits.';
      return;
    }
    await widget.auth.verify(email.text, code.text);
    if (!mounted) return;
    // Keep the landscape in view while the new session loads its destination.
    verifying = true;
    step = _Step.restoring;
    try {
      await _restore();
    } finally {
      verifying = false;
      if (mounted) {
        email.clear();
        code.clear();
      }
    }
  }

  // Keep the exit pending if the keychain is locked. Retry must finish
  // clearing the reference before we can offer a new lesson.
  Future<void> _finishLeave() async {
    if (step == _Step.expired) await widget.auth.expire();
    var saved = await widget.auth.homeVisit(account!.id);
    // The conversation that planned a finished lesson is over too.
    if (saved != null && lessonFinished) {
      saved = HomeVisit.fresh(saved.provider, widget.now());
    }
    // Returning to the same conversation should neither reopen the lesson nor
    // charge for another greeting. The next proposal gets its own ID.
    if (saved != null) {
      saved.usedProposal = saved.pending?.proposalId ?? saved.usedProposal;
      saved.pending = null;
      saved.awaySince = widget.now();
      await widget.auth.rememberHome(account!.id, saved);
    }
    await widget.auth.forgetLesson();
    if (!mounted) return;
    try {
      await _refresh();
    } on Exception catch (failure) {
      // Home can wait for the connection by itself, so only stay here when
      // the learner has to choose who pays.
      if (failure == AuthFailure.expired ||
          rejectedDraft != null ||
          saved == null) {
        rethrow;
      }
    }
    if (!mounted) return;
    lessonFinished = false;
    step = _Step.signedIn;
    if (rejectedDraft != null) return;
    if (connections != null) return _openTutor(saved);
    home = saved!.expired(widget.now())
        ? HomeVisit.fresh(saved.provider, widget.now())
        : saved;
  }

  /// Back to Home without sending what the old connection refused.
  Future<void> _dropDraft() async {
    final saved = await widget.auth.homeVisit(account!.id);
    rejectedDraft = null;
    if (connections == null) await _refresh();
    _openTutor(saved);
  }

  Future<void> _signOut() async {
    await widget.auth.signOut();
    final leaving = account;
    if (!mounted) return;
    if (step == _Step.signedIn && !MediaQuery.disableAnimationsOf(context)) {
      // Only start the departure once the session has actually closed.
      setState(() => signingOut = true);
      await Future<void>.delayed(ConnectionScreen.exitTime);
      signingOut = false;
    }
    _reset();
    // The screens that keep unsent words are closed now.
    if (leaving != null) {
      await SceneDrafts(widget.auth, leaving.id).forgetAll();
    }
  }

  void _reset() {
    managing = false;
    connections = null;
    provider = null;
    threadId = title = null;
    rejectedDraft = null;
    home = null;
    chat = null;
    unsent.clear();
    choosing = false;
    account = null;
    step = _Step.email;
  }

  EntryDestination? get _destination {
    if (verifying || step != _Step.signedIn) return null;
    if (provider != null) return EntryDestination.lesson;
    if (home != null || choosing) return EntryDestination.home;
    final saved = connections;
    if (saved != null &&
        (saved.providers.isNotEmpty || saved.trial?.renews == true)) {
      return EntryDestination.connections;
    }
    return EntryDestination.setup;
  }

  @override
  Widget build(BuildContext context) => Passage(
    place: _place,
    child: SignInReveal(destination: _destination, child: _page()),
  );

  Place get _place {
    if (returning && busy) return Place.between;
    if (step == _Step.restoring && !verifying) return Place.launch;
    if (step != _Step.signedIn) return Place.elsewhere;
    if (provider != null) return Place.lesson;
    return home == null ? Place.elsewhere : Place.home;
  }

  Widget _page() {
    if (step == _Step.email || step == _Step.code || verifying) {
      return SignIn(
        email: email,
        code: code,
        sent: step == _Step.code || verifying,
        resending: resending,
        busy: busy,
        error: error,
        submit: () => _run(step == _Step.email ? _send : _verify),
        resend: () => _run(_send),
        changeEmail: () => setState(() {
          code.clear();
          error = null;
          step = _Step.email;
        }),
      );
    }
    if (step == _Step.signedIn) {
      if (provider case final selected?) {
        final session = LessonSession(
          lessons: widget.lessons,
          pictures: widget.pictures,
          provider: selected,
          threadId: threadId,
          library: ({required add, required back, required onExpired}) =>
              LibraryScreen(
                auth: widget.auth,
                provider: selected,
                add: add,
                back: back,
                onExpired: onExpired,
              ),
          title: title,
          opening: rejectedDraft ?? unsent[threadId],
          keep: (id, words) =>
              words == null ? unsent.remove(id) : unsent[id] = words,
          tutorFirst: tutorFirst,
          drafts: SceneDrafts(widget.auth, account!.id, widget.lessons),
          onStarted: (id) => widget.auth.rememberLesson(account!.id, (
            threadId: id,
            tutorFirst: false,
            provider: selected,
            title: null,
          )),
          manage: _manage,
          onLeave: ({required expired, required finished, rejectedDraft}) {
            managing = false;
            step = expired ? _Step.expired : _Step.leaving;
            tutorFirst = false;
            returning = !expired;
            provider = null;
            threadId = title = null;
            this.rejectedDraft = rejectedDraft;
            lessonFinished = finished;
            _close();
          },
        );
        return Covered(under: session, over: managing ? _settings() : null);
      }
      if (home case final visit? when !signingOut) {
        final id = account!.id;
        final session = HomeSession(
          key: ValueKey(visit.key),
          connections: connections,
          switchTo: _selectConnection,
          manage: _manage,
          auth: widget.auth,
          lessons: widget.lessons,
          pictures: widget.pictures,
          updates: widget.updates,
          visit: visit,
          remembered: switch (chat) {
            (:final visit, :final said) when visit == home!.key => said,
            _ => nothingSaid,
          },
          remember: (key, said) => chat = (visit: key, said: said),
          now: widget.now,
          save: (current) => widget.auth.rememberHome(id, current),
          drafts: SceneDrafts(widget.auth, id),
          onStarted: (lesson) => widget.auth.rememberLesson(id, lesson),
          onLesson: (lesson) => setState(() {
            tutorFirst = lesson?.tutorFirst ?? false;
            threadId = lesson?.threadId;
            title = lesson?.title;
            provider = lesson?.provider ?? visit.provider;
            home = null;
          }),
          connectionError: managing ? null : error,
          onExpired: () {
            managing = false;
            home = null;
            step = _Step.expired;
            _close();
          },
        );
        // Keep the stream, draft and expanded explanations mounted underneath
        // advanced connection settings. Closing it must not reopen a visit.
        return Covered(under: session, over: managing ? _settings() : null);
      }
      if (choosing && !managing && connections != null) {
        final data = connections!;
        return TutorChoice(
          options: {
            for (final name in data.providers)
              name: name == 'trial' ? data.trial!.label : paymentLabel(name),
          },
          error: error,
          choose: busy ? null : _choose,
          settings: busy ? null : () => setState(() => managing = true),
        );
      }
      return _settings();
    }
    final restoring = step == _Step.restoring;
    return EntryStage(
      illustrated: true,
      children: [
        if (error case final reason?) ...[
          Text(
            restoring
                // A word joiner keeps the hyphen from ending a line.
                ? 'We couldn’t check your sign-\u2060in.'
                : 'Your lesson couldn’t close.',
            style: Study.of(context).title(32),
          ),
          const SizedBox(height: 12),
          Semantics(liveRegion: true, child: Text(reason)),
        ],
        const SizedBox(height: 16),
        if (busy)
          Row(
            children: [
              const WritingPencil(),
              const SizedBox(width: 12),
              Expanded(
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    restoring
                        ? 'Checking your sign-in…'
                        : 'Closing your lesson…',
                  ),
                ),
              ),
            ],
          )
        else ...[
          FilledButton(
            onPressed: () => _run(restoring ? _restore : _finishLeave),
            child: const Text('Try again'),
          ),
          const SizedBox(height: 12),
          const SampleButton(),
          const SizedBox(height: 12),
          TextButton(
            onPressed: () => _run(_signOut),
            child: const Text('Sign out'),
          ),
        ],
      ],
    );
  }

  ConnectionScreen _settings() {
    return ConnectionScreen(
      key: settingsKey,
      purpose: managing
          ? ConnectionPurpose.manage
          : rejectedDraft != null
          ? ConnectionPurpose.choose
          : ConnectionPurpose.setup,
      current: provider ?? home?.provider,
      // An open chat stays readable even after its connection is removed.
      // Without one, returning needs something left to choose from.
      back: rejectedDraft != null && !managing
          ? (busy ? null : () => _run(_dropDraft))
          : managing &&
                !busy &&
                (home != null ||
                    provider != null ||
                    connections?.providers.isNotEmpty == true)
          ? () => setState(() {
              managing = false;
              error = null;
            })
          : null,
      // A lesson stays with the connection it started on.
      chooseProvider: provider == null ? _selectConnection : null,
      signingOut: signingOut,
      account: account!.email,
      connections: connections,
      error: error,
      busy: busy,
      retry: () => _run(_refresh),
      signOut: () => _run(_signOut),
      remove: (provider) => _update(() => models.remove(provider)),
      save: (provider, key) => _update(() => models.save(provider, key)),
      redeem: (code) => _update(() => models.redeem(code)),
      keep: (on) => _update(() => models.keep(on)),
    );
  }
}
