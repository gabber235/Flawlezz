import 'package:http/http.dart' as http;
import 'package:learner_ui/connection.dart';
import 'package:learner_ui/home.dart';
import 'package:learner_ui/sample.dart';
import 'package:learner_ui/sign_in.dart';
import 'package:learner_ui/study.dart';
import 'package:material_ui/material_ui.dart';
import 'package:visual_kit/visual_kit.dart' show StagePalette, StageTheme;

import 'auth.dart';
import 'connections.dart';
import 'home_session.dart';
import 'lesson_session.dart';
import 'lessons.dart';
import 'visit.dart';

void main() {
  final site = Auth.origin(const String.fromEnvironment('CONVEX_SITE_URL'));
  final deployment = Auth.origin(const String.fromEnvironment('CONVEX_URL'));
  runApp(
    Learner(
      auth: site == null || deployment == null
          ? null
          : Auth(http.Client(), site: site, deployment: deployment),
    ),
  );
}

class Learner extends StatelessWidget {
  const Learner({
    required this.auth,
    this.lessons,
    this.now = DateTime.now,
    super.key,
  });
  final Auth? auth;
  final Lessons? lessons;
  final DateTime Function() now;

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
      child: child!,
    ),
    home: auth == null
        ? const _OfflineEntry()
        : _Gate(auth!, lessons ?? Lessons(auth!), now),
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
    ],
  );
}

class _Gate extends StatefulWidget {
  const _Gate(this.auth, this.lessons, this.now);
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
  String? error;
  Account? account;
  String? threadId;
  late final models = ModelConnections(widget.auth);
  Connections? connections;
  String? provider;
  String? rejectedDraft;
  HomeVisit? home;
  bool animate = false;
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
      if (mounted) setState(() => busy = false);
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
    step = _Step.signedIn;
    tutorFirst = lesson?.tutorFirst ?? false;
    provider = lesson?.provider;
    threadId = lesson?.threadId;
    if (lesson == null) {
      final saved = await widget.auth.homeVisit(account!.id);
      if (!mounted) return;
      if (saved?.pending != null) {
        home = saved;
        return;
      }
      setState(() {});
      await _load();
      if (saved != null && connections!.providers.contains(saved.provider)) {
        home = saved.expired(widget.now())
            ? HomeVisit.fresh(saved.provider, widget.now())
            : saved;
      }
    }
  }

  void _choose(String selected) {
    _run(() async {
      final previous = await widget.auth.homeVisit(account!.id);
      if (previous?.pending != null) {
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
        home = chosen;
      }
    });
  }

  Future<void> _load() async {
    connections = null;
    connections = await models.load();
  }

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
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email.text)) {
      throw AuthFailure.invalidEmail;
    }
    await widget.auth.sendCode(email.text);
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
    email.clear();
    code.clear();
    setState(() => step = _Step.restoring);
    await _restore();
  }

  // Keep the exit pending if the keychain is locked. Retry must finish
  // clearing the reference before we can offer a new lesson.
  Future<void> _finishLeave() async {
    if (step == _Step.expired) await widget.auth.expire();
    final saved = await widget.auth.homeVisit(account!.id);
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
    setState(() => step = _Step.signedIn);
    await _load();
    if (saved != null &&
        rejectedDraft == null &&
        connections!.providers.contains(saved.provider)) {
      home = saved;
    }
  }

  Future<void> _signOut() async {
    await widget.auth.signOut();
    _reset();
  }

  void _reset() {
    connections = null;
    provider = null;
    threadId = null;
    rejectedDraft = null;
    home = null;
    animate = false;
    account = null;
    step = _Step.email;
  }

  @override
  Widget build(BuildContext context) {
    if (step == _Step.email || step == _Step.code) {
      return SignIn(
        email: email,
        code: code,
        sent: step == _Step.code,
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
          provider: selected,
          threadId: threadId,
          openingTopic: rejectedDraft,
          tutorFirst: tutorFirst,
          onStarted: (id) => widget.auth.rememberLesson(account!.id, (
            threadId: id,
            tutorFirst: false,
            provider: selected,
          )),
          onLeave: ({required expired, rejectedDraft}) {
            step = expired ? _Step.expired : _Step.leaving;
            tutorFirst = animate = false;
            provider = null;
            threadId = null;
            this.rejectedDraft = rejectedDraft;
            _run(_finishLeave);
          },
        );
        return animate ? LessonEntrance(child: session) : session;
      }
      if (home case final visit?) {
        final id = account!.id;
        return HomeSession(
          auth: widget.auth,
          lessons: widget.lessons,
          visit: visit,
          now: widget.now,
          save: (current) => widget.auth.rememberHome(id, current),
          onStarted: (lesson) => widget.auth.rememberLesson(id, lesson),
          onLesson: (lesson) => setState(() {
            tutorFirst = lesson?.tutorFirst ?? false;
            animate = lesson != null;
            threadId = lesson?.threadId;
            provider = lesson?.provider ?? visit.provider;
            home = null;
          }),
          leave: (expired) {
            home = null;
            if (expired) {
              step = _Step.expired;
              _run(_finishLeave);
            } else {
              _run(_load);
            }
          },
        );
      }
      return ConnectionScreen(
        chooseProvider: _choose,
        account: account!.email,
        connections: connections,
        error: error,
        busy: busy,
        retry: () => _run(_load),
        signOut: () => _run(_signOut),
        remove: (provider) => _update(() => models.remove(provider)),
        save: (provider, key) => _update(() => models.save(provider, key)),
        redeem: (code) => _update(() => models.redeem(code)),
        keep: (on) => _update(() => models.keep(on)),
      );
    }
    return EntryStage(
      illustrated: error != null,
      children: [
        if (error != null) ...[
          Text(
            step == _Step.restoring
                ? 'Can’t open your account'
                : 'Can’t close your lesson',
            style: Study.of(context).title(32),
          ),
          const SizedBox(height: 12),
          Semantics(liveRegion: true, child: Text(error!)),
        ],
        const SizedBox(height: 16),
        if (busy)
          const Center(
            child: CircularProgressIndicator(
              semanticsLabel: 'Checking your session',
            ),
          )
        else ...[
          FilledButton(
            onPressed: () =>
                _run(step == _Step.restoring ? _restore : _finishLeave),
            child: const Text('Try again'),
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: () => _run(_signOut),
            child: const Text('Sign out'),
          ),
          const SizedBox(height: 12),
          const SampleButton(),
        ],
      ],
    );
  }
}
