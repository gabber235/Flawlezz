import 'package:material_ui/material_ui.dart';
import 'package:learner_ui/connection.dart';
import 'package:learner_ui/sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:visual_kit/visual_kit.dart' show StagePalette, StageTheme;

import 'auth.dart';
import 'connections.dart';
import 'lesson_session.dart';
import 'lessons.dart';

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
  const Learner({required this.auth, this.lessons, super.key});
  final Auth? auth;
  final Lessons? lessons;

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
        ? const EntryStage(
            children: [
              Text(
                'Flawlezz needs a server. Set CONVEX_URL and CONVEX_SITE_URL to valid server origins and rebuild.',
              ),
            ],
          )
        : _Gate(auth!, lessons ?? Lessons(auth!)),
  );
}

class _Gate extends StatefulWidget {
  const _Gate(this.auth, this.lessons);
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
    provider = lesson?.provider;
    threadId = lesson?.threadId;
    if (lesson == null) {
      setState(() {});
      await _load();
    }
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
    await widget.auth.forgetLesson();
    if (!mounted) return;
    setState(() => step = _Step.signedIn);
    await _load();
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
        return LessonSession(
          lessons: widget.lessons,
          provider: selected,
          threadId: threadId,
          openingTopic: rejectedDraft,
          onStarted: (id) => widget.auth.rememberLesson(account!.id, (
            threadId: id,
            provider: selected,
          )),
          onLeave: ({required expired, rejectedDraft}) {
            step = expired ? _Step.expired : _Step.leaving;
            provider = null;
            threadId = null;
            this.rejectedDraft = rejectedDraft;
            _run(_finishLeave);
          },
        );
      }
      return ConnectionScreen(
        openLesson: (selected) => setState(() => provider = selected),
        account: account!.email,
        connections: connections,
        error: error,
        busy: busy,
        retry: () => _run(_load),
        signOut: () => _run(_signOut),
        save: (provider, key) => _update(() => models.save(provider, key)),
        redeem: (code) => _update(() => models.redeem(code)),
        keep: (on) => _update(() => models.keep(on)),
      );
    }
    return EntryStage(
      children: [
        if (error != null) Semantics(liveRegion: true, child: Text(error!)),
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
          OutlinedButton(
            onPressed: () => _run(_signOut),
            child: const Text('Sign out'),
          ),
        ],
      ],
    );
  }
}
