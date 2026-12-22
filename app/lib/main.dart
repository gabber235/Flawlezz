import 'package:material_ui/material_ui.dart';
import 'package:learner_ui/sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:visual_kit/visual_kit.dart' show StagePalette, StageTheme;

import 'auth.dart';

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
  const Learner({required this.auth, super.key});
  final Auth? auth;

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
        : _Gate(auth!),
  );
}

class _Gate extends StatefulWidget {
  const _Gate(this.auth);
  final Auth auth;
  @override
  State<_Gate> createState() => _GateState();
}

enum _Step { restoring, email, code, connected }

class _GateState extends State<_Gate> {
  final email = TextEditingController();
  final code = TextEditingController();
  _Step step = _Step.restoring;
  bool busy = false;
  String? error;
  String? account;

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
      error = failure.message;
    } on Exception {
      error = AuthFailure.unavailable.message;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _restore() async {
    account = await widget.auth.restore();
    step = account == null ? _Step.email : _Step.connected;
  }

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

  Future<void> _signOut() async {
    await widget.auth.signOut();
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
    return EntryStage(
      children: [
        if (step == _Step.connected) ...[
          const Text(
            'Connect a model',
            style: TextStyle(fontSize: 30, fontWeight: FontWeight.w600),
          ),
          Text('Signed in as $account'),
          const Text('Model connection isn’t available in this build.'),
        ],
        if (error != null) Semantics(liveRegion: true, child: Text(error!)),
        const SizedBox(height: 16),
        if (busy)
          Center(
            child: CircularProgressIndicator(
              semanticsLabel: step == _Step.restoring
                  ? 'Checking your session'
                  : 'Signing out',
            ),
          )
        else if (step == _Step.restoring)
          FilledButton(
            onPressed: () => _run(_restore),
            child: const Text('Try again'),
          ),
        if (!busy)
          OutlinedButton(
            onPressed: () => _run(_signOut),
            child: const Text('Sign out'),
          ),
      ],
    );
  }
}
