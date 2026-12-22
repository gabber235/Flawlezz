import 'package:material_ui/material_ui.dart';
import 'package:learner_ui/sign_in.dart';
import 'package:visual_kit/visual_kit.dart' show StagePalette;

class SignInFrame extends StatefulWidget {
  const SignInFrame({
    this.sent = false,
    this.busy = false,
    this.error,
    super.key,
  });
  final bool sent, busy;
  final String? error;

  @override
  State<SignInFrame> createState() => _SignInFrameState();
}

class _SignInFrameState extends State<SignInFrame> {
  final email = TextEditingController(text: 'sam@example.test');
  final code = TextEditingController();

  @override
  void dispose() {
    email.dispose();
    code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: learnerTheme(StagePalette.of(context)),
    home: SignIn(
      email: email,
      code: code,
      sent: widget.sent,
      busy: widget.busy,
      error: widget.error,
      submit: () {},
      resend: () {},
      changeEmail: () {},
    ),
  );
}
