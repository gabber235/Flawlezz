import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'study.dart';

enum Provider {
  anthropic('Anthropic', 'platform.claude.com/settings/keys'),
  openai('OpenAI', 'platform.openai.com/api-keys'),
  google('Google', 'aistudio.google.com/apikey'),
  openrouter('OpenRouter', 'openrouter.ai/settings/keys');

  const Provider(this.label, this.keyPage);
  final String label;

  /// Where the provider lets a learner create a key, without the scheme.
  final String keyPage;
}

String paymentLabel(String provider) => provider == 'trial'
    ? 'Hosted trial'
    : 'My ${Provider.values.byName(provider).label} key';

typedef Trial = ({bool active, num budget, num spent, DateTime endsAt});

class Connections {
  const Connections({required this.logging, this.keys = const {}, this.trial});
  final bool logging;
  final Map<Provider, String> keys;
  final Trial? trial;

  // Values accepted by lessons:start. Home and lessons share the explicit choice.
  Iterable<String> get providers sync* {
    if (trial?.active == true) yield 'trial';
    for (final provider in keys.keys) {
      yield provider.name;
    }
  }
}

/// First run setup and, once something can pay for a lesson, the account's
/// connection settings.
class ConnectionScreen extends StatefulWidget {
  const ConnectionScreen({
    required this.account,
    required this.connections,
    required this.save,
    required this.redeem,
    required this.keep,
    required this.retry,
    required this.signOut,
    required this.chooseProvider,
    this.remove,
    this.busy = false,
    this.error,
    this.startWithInvite = false,
    super.key,
  });

  final String account;
  final Connections? connections;
  final void Function(Provider, String) save;

  /// Deletes a saved key, after the learner confirmed it here. Without it the
  /// screen offers no removal.
  final ValueChanged<Provider>? remove;
  final ValueChanged<String> redeem;
  final ValueChanged<bool> keep;
  final VoidCallback retry, signOut;
  final ValueChanged<String> chooseProvider;
  final bool busy, startWithInvite;
  final String? error;

  @override
  State<ConnectionScreen> createState() => _ConnectionScreenState();
}

class _ConnectionScreenState extends State<ConnectionScreen> {
  final input = TextEditingController();
  late bool invite = widget.startWithInvite;
  Provider provider = Provider.anthropic;
  bool editing = false;
  bool submitted = false;
  bool revealed = false;
  bool copied = false;
  bool get useInvite => invite && widget.connections?.trial?.active != true;
  String? invalid;

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(ConnectionScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.connections == null ||
        (submitted && widget.connections != oldWidget.connections)) {
      input.clear();
      editing = false;
      invalid = null;
    }
    if (!widget.busy) submitted = false;
  }

  void _change(VoidCallback update) => setState(() {
    input.clear();
    invalid = null;
    revealed = copied = false;
    update();
  });

  void _submit() {
    if (widget.busy) return;
    final value = input.text.trim();
    if (useInvite
        ? value.isEmpty
        : value.length < 8 ||
              value.length > 512 ||
              value.contains(RegExp(r'\s'))) {
      setState(
        () => invalid = useInvite
            ? 'Enter your invite code.'
            : 'Enter a key of 8 to 512 characters without spaces.',
      );
      return;
    }
    input.clear();
    submitted = true;
    setState(() {
      invalid = null;
      revealed = false;
    });
    if (useInvite) {
      widget.redeem(value);
    } else {
      widget.save(provider, value);
    }
  }

  Future<void> _copyKeyPage() async {
    final page = provider.keyPage;
    try {
      await Clipboard.setData(ClipboardData(text: 'https://$page'));
    } on PlatformException {
      return; // The address stays on screen to type over.
    }
    if (mounted && provider.keyPage == page) setState(() => copied = true);
  }

  Future<void> _remove(Provider target) async {
    final study = Study.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: study.sheet,
        surfaceTintColor: Colors.transparent,
        title: Text('Remove your ${target.label} key?', style: study.title(24)),
        content: Text(
          'Lessons that use it stop until you save a ${target.label} key again.',
          style: TextStyle(color: study.ink, fontSize: 16, height: 1.45),
        ),
        actions: [
          TextButton(
            style: TextButton.styleFrom(foregroundColor: study.ink),
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep key'),
          ),
          FilledButton(
            style: _primary(study, height: 44),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove key'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted && !widget.busy) {
      widget.remove?.call(target);
    }
  }

  @override
  Widget build(BuildContext context) {
    final study = Study.of(context);
    final data = widget.connections;
    final connected = data != null && data.providers.isNotEmpty;
    final form = !connected || editing;
    final title = data == null
        ? 'Model connection'
        : form
        ? 'Connect a model'
        : 'Model connected';
    final lead = data == null
        ? null
        : form
        ? useInvite
              ? 'Your invite covers lessons until the trial ends or its budget runs out.'
              : 'Flawlezz encrypts your key on the server. Your provider bills you when you use it.'
        : 'Choose how to pay for your tutor';

    Widget heading(double size) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          liveRegion: true,
          child: Text(title, style: study.title(size)),
        ),
        if (lead != null) ...[
          const SizedBox(height: 10),
          Text(lead, style: TextStyle(color: study.ink)),
        ],
      ],
    );

    List<Widget> content() => [
      if (data == null)
        ..._unavailable(study)
      else ...[
        if (data.trial case final trial? when !trial.active) ...[
          _Notice(
            study,
            trial.spent >= trial.budget
                ? 'Your trial budget is used up.'
                : 'Your trial has ended.',
          ),
          const SizedBox(height: 16),
        ],
        if (form)
          ..._form(study, data, connected: connected)
        else
          ..._connected(study, data),
        const SizedBox(height: 28),
        _logs(study, data),
      ],
      const SizedBox(height: 20),
      _account(study),
    ];

    return Scaffold(
      backgroundColor: study.paper,
      body: DefaultTextStyle.merge(
        style: TextStyle(color: study.ink, fontSize: 16, height: 1.45),
        child: LayoutBuilder(
          builder: (context, bounds) {
            final wide = bounds.maxWidth >= 900;
            final scene = ClipRRect(
              borderRadius: BorderRadius.circular(wide ? 40 : 24),
              child: _Desk(study: study, connected: connected),
            );
            Widget column(List<Widget> children) => Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: children,
                ),
              ),
            );
            if (wide) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    flex: 5,
                    child: SafeArea(
                      right: false,
                      minimum: const EdgeInsets.fromLTRB(24, 24, 0, 24),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          scene,
                          SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(44, 44, 44, 24),
                            child: heading(50),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 6,
                    child: SafeArea(
                      left: false,
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(horizontal: 48),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            minHeight: bounds.maxHeight,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 40),
                            child: column(content()),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            }
            return SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
                child: column([
                  SizedBox(
                    height: (MediaQuery.sizeOf(context).height * .22).clamp(
                      110.0,
                      210.0,
                    ),
                    child: scene,
                  ),
                  const SizedBox(height: 22),
                  heading(36),
                  const SizedBox(height: 18),
                  ...content(),
                ]),
              ),
            );
          },
        ),
      ),
    );
  }

  List<Widget> _unavailable(Study study) => [
    if (widget.error case final message?) ...[
      _Notice(study, message, live: true),
      const SizedBox(height: 16),
    ],
    if (widget.busy)
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Center(
          child: CircularProgressIndicator(
            color: study.accent,
            semanticsLabel: 'Working',
          ),
        ),
      )
    else
      FilledButton(
        style: _primary(study),
        onPressed: widget.retry,
        child: const Text('Try again'),
      ),
  ];

  List<Widget> _form(Study study, Connections data, {required bool connected}) {
    final busy = widget.busy;
    final small = TextStyle(color: study.muted, fontSize: 15);
    final edge = study.muted.withValues(alpha: .5);
    return [
      if (data.trial?.active != true) ...[
        SegmentedButton<bool>(
          showSelectedIcon: false,
          style: SegmentedButton.styleFrom(
            minimumSize: const Size.fromHeight(46),
            foregroundColor: study.ink,
            backgroundColor: Colors.transparent,
            selectedForegroundColor: study.onAccent,
            selectedBackgroundColor: study.accent,
            side: BorderSide(color: study.line, width: 1.5),
            textStyle: const TextStyle(
              fontFamily: Study.reading,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          segments: const [
            ButtonSegment(value: false, label: Text('My key')),
            ButtonSegment(value: true, label: Text('Invite')),
          ],
          selected: {useInvite},
          onSelectionChanged: busy
              ? null
              : (values) => _change(() => invite = values.single),
        ),
        const SizedBox(height: 16),
      ],
      if (!useInvite) ...[
        _ProviderPicker(
          study: study,
          selected: provider,
          saved: data.keys,
          onChanged: busy ? null : (value) => _change(() => provider = value),
        ),
        const SizedBox(height: 16),
      ],
      TextField(
        key: ValueKey((useInvite, provider)),
        controller: input,
        enabled: !busy,
        obscureText: !revealed,
        autocorrect: false,
        enableSuggestions: false,
        enableIMEPersonalizedLearning: false,
        autofillHints: null,
        keyboardType: TextInputType.visiblePassword,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => _submit(),
        style: TextStyle(color: study.ink, fontSize: 17),
        decoration: InputDecoration(
          labelText: useInvite ? 'Invite code' : 'API key',
          labelStyle: TextStyle(color: study.muted),
          floatingLabelStyle: TextStyle(color: study.accent),
          errorText: invalid,
          errorMaxLines: 3,
          filled: true,
          fillColor: study.sheet,
          suffixIcon: IconButton(
            tooltip: revealed
                ? (useInvite ? 'Hide code' : 'Hide key')
                : (useInvite ? 'Show code' : 'Show key'),
            color: study.muted,
            onPressed: busy ? null : () => setState(() => revealed = !revealed),
            icon: Icon(
              revealed
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined,
            ),
          ),
          enabledBorder: _fieldBorder(edge, 1.5),
          disabledBorder: _fieldBorder(edge, 1.5),
          focusedBorder: _fieldBorder(study.accent, 2),
          border: _fieldBorder(edge, 1.5),
        ),
      ),
      if (!useInvite) ...[
        const SizedBox(height: 6),
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          children: [
            Text('Get a key at ${provider.keyPage}', style: small),
            TextButton(
              style: _quiet(study, inset: 0),
              onPressed: _copyKeyPage,
              child: Semantics(
                liveRegion: copied,
                child: Text(copied ? 'Link copied' : 'Copy link'),
              ),
            ),
          ],
        ),
      ],
      if (widget.error case final message?) ...[
        const SizedBox(height: 12),
        _Notice(study, message, live: true),
      ],
      const SizedBox(height: 14),
      FilledButton(
        style: _primary(study),
        onPressed: busy ? null : _submit,
        child: busy
            ? SizedBox.square(
                dimension: 22,
                child: CircularProgressIndicator(
                  color: study.accent,
                  strokeWidth: 2.5,
                  semanticsLabel: 'Working',
                ),
              )
            : Text(
                useInvite
                    ? 'Redeem invite'
                    : data.keys.containsKey(provider)
                    ? 'Replace ${provider.label} key'
                    : 'Save key',
              ),
      ),
      if (connected) ...[
        const SizedBox(height: 4),
        TextButton(
          style: _quiet(study),
          onPressed: busy ? null : () => _change(() => editing = false),
          child: const Text('Cancel'),
        ),
      ],
      const SizedBox(height: 10),
      Text(
        '${useInvite ? 'OpenRouter' : provider.label} receives your messages to generate tutor replies.',
        style: small,
      ),
    ];
  }

  List<Widget> _connected(Study study, Connections data) {
    final busy = widget.busy;
    final small = TextStyle(color: study.muted, fontSize: 15);
    final trial = data.trial;
    return [
      SizedBox(
        height: 12,
        child: busy
            ? Align(
                alignment: Alignment.topCenter,
                child: LinearProgressIndicator(
                  color: study.accent,
                  backgroundColor: study.line,
                  semanticsLabel: 'Working',
                ),
              )
            : null,
      ),
      if (widget.error case final message?) ...[
        _Notice(study, message, live: true),
        const SizedBox(height: 12),
      ],
      if (trial != null && trial.active) ...[
        _Payer(
          study: study,
          title: paymentLabel('trial'),
          onChoose: busy ? null : () => widget.chooseProvider('trial'),
          details: [
            Text(
              '\$${(trial.budget - trial.spent).toStringAsFixed(2)} left of \$${trial.budget.toStringAsFixed(2)}',
              style: small,
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: ExcludeSemantics(
                child: LinearProgressIndicator(
                  value: ((trial.budget - trial.spent) / trial.budget)
                      .clamp(0, 1)
                      .toDouble(),
                  minHeight: 8,
                  borderRadius: BorderRadius.circular(4),
                  color: study.gold,
                  backgroundColor: study.line,
                ),
              ),
            ),
            Text(
              'Hosted trial until ${MaterialLocalizations.of(context).formatMediumDate(trial.endsAt)}',
              style: small,
            ),
          ],
        ),
        const SizedBox(height: 12),
      ],
      for (final MapEntry(key: saved, value: hint) in data.keys.entries) ...[
        _Payer(
          study: study,
          title: paymentLabel(saved.name),
          onChoose: busy ? null : () => widget.chooseProvider(saved.name),
          details: [Text('${saved.label} key saved •••• $hint', style: small)],
          actions: [
            TextButton(
              style: _quiet(study),
              onPressed: busy
                  ? null
                  : () => _change(() {
                      invite = false;
                      provider = saved;
                      editing = true;
                    }),
              child: Text(
                'Replace',
                semanticsLabel: 'Replace ${saved.label} key',
              ),
            ),
            if (widget.remove != null)
              TextButton(
                style: _quiet(study),
                onPressed: busy ? null : () => _remove(saved),
                child: Text(
                  'Remove',
                  semanticsLabel: 'Remove ${saved.label} key',
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
      ],
      Text(
        'Opening a new chat uses this connection for the greeting. We’ll remember your choice for future chats and lessons.',
        style: small,
      ),
      if (data.keys.isNotEmpty) ...[
        const SizedBox(height: 6),
        Text('Your provider checks the key when you use it.', style: small),
      ],
      const SizedBox(height: 14),
      OutlinedButton(
        style: OutlinedButton.styleFrom(
          foregroundColor: study.ink,
          side: BorderSide(color: study.line, width: 1.5),
          minimumSize: const Size.fromHeight(48),
          textStyle: const TextStyle(
            fontFamily: Study.reading,
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
        onPressed: busy
            ? null
            : () => _change(() {
                invite = false;
                editing = true;
              }),
        child: const Text('Change connection'),
      ),
    ];
  }

  Widget _logs(Study study, Connections data) => DecoratedBox(
    decoration: BoxDecoration(
      border: Border(top: BorderSide(color: study.line, width: 1.5)),
    ),
    child: Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            activeThumbColor: study.onAccent,
            activeTrackColor: study.accent,
            title: Text(
              'Keep lesson logs',
              style: TextStyle(
                color: study.ink,
                fontSize: 17,
                fontWeight: FontWeight.w600,
              ),
            ),
            value: data.logging,
            onChanged: widget.busy ? null : widget.keep,
          ),
          Text(
            'To improve the tutor, we keep detailed model requests and replies until you delete your account. Turning this off stops new logs. Audio needs separate permission.',
            style: TextStyle(color: study.muted, fontSize: 15),
          ),
        ],
      ),
    ),
  );

  Widget _account(Study study) => DecoratedBox(
    decoration: BoxDecoration(
      border: Border(top: BorderSide(color: study.line, width: 1.5)),
    ),
    child: Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Signed in as ${widget.account}',
              style: TextStyle(color: study.muted, fontSize: 15),
            ),
          ),
          const SizedBox(width: 12),
          TextButton(
            style: _quiet(study),
            onPressed: widget.busy ? null : widget.signOut,
            child: const Text('Sign out'),
          ),
        ],
      ),
    ),
  );

  ButtonStyle _primary(Study study, {double height = 54}) =>
      FilledButton.styleFrom(
        backgroundColor: study.accent,
        foregroundColor: study.onAccent,
        disabledBackgroundColor: study.line,
        disabledForegroundColor: study.muted,
        minimumSize: Size(64, height),
      );

  ButtonStyle _quiet(Study study, {double inset = 12}) => TextButton.styleFrom(
    foregroundColor: study.accent,
    disabledForegroundColor: study.muted,
    minimumSize: const Size(48, 48),
    padding: EdgeInsets.symmetric(horizontal: inset),
  );

  OutlineInputBorder _fieldBorder(Color color, double width) =>
      OutlineInputBorder(
        borderRadius: const BorderRadius.all(Radius.circular(14)),
        borderSide: BorderSide(color: color, width: width),
      );
}

/// Something that needs the learner's attention. [live] announces it.
class _Notice extends StatelessWidget {
  const _Notice(this.study, this.text, {this.live = false});
  final Study study;
  final String text;
  final bool live;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: live,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: study.blush,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Text(
          text,
          style: TextStyle(color: study.ink, fontWeight: FontWeight.w600),
        ),
      ),
    ),
  );
}

class _ProviderPicker extends StatelessWidget {
  const _ProviderPicker({
    required this.study,
    required this.selected,
    required this.saved,
    required this.onChanged,
  });
  final Study study;
  final Provider selected;
  final Map<Provider, String> saved;
  final ValueChanged<Provider>? onChanged;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: 'Provider',
    explicitChildNodes: true,
    child: LayoutBuilder(
      builder: (context, bounds) {
        const gap = 10.0;
        // Large text needs the full width for the longest name.
        final columns =
            bounds.maxWidth >= MediaQuery.textScalerOf(context).scale(280)
            ? 2
            : 1;
        final width = (bounds.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final option in Provider.values)
              SizedBox(width: width, child: _option(option)),
          ],
        );
      },
    ),
  );

  Widget _option(Provider option) {
    final chosen = option == selected;
    final hint = saved[option];
    return MergeSemantics(
      child: Semantics(
        inMutuallyExclusiveGroup: true,
        checked: chosen,
        enabled: onChanged != null,
        child: Material(
          color: chosen
              ? Color.lerp(study.sheet, study.accent, study.dark ? .16 : .1)
              : study.sheet,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(
              color: chosen ? study.accent : study.line,
              width: chosen ? 2 : 1.5,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onChanged == null ? null : () => onChanged!(option),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 54),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 6,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            option.label,
                            style: TextStyle(
                              color: study.ink,
                              fontSize: 16,
                              height: 1.25,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (hint != null)
                            Text(
                              '•••• $hint',
                              style: TextStyle(
                                color: study.muted,
                                fontSize: 14,
                                height: 1.25,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (chosen)
                      Icon(Icons.check_rounded, color: study.accent, size: 20),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One way to pay. The upper part opens the tutor with it; [actions] manage it.
class _Payer extends StatelessWidget {
  const _Payer({
    required this.study,
    required this.title,
    required this.details,
    required this.onChoose,
    this.actions = const [],
  });
  final Study study;
  final String title;
  final List<Widget> details, actions;
  final VoidCallback? onChoose;

  @override
  Widget build(BuildContext context) => Material(
    color: study.sheet,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: BorderSide(color: study.line, width: 1.5),
    ),
    clipBehavior: Clip.antiAlias,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MergeSemantics(
          child: Semantics(
            button: true,
            enabled: onChoose != null,
            child: InkWell(
              onTap: onChoose,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  18,
                  16,
                  16,
                  actions.isEmpty ? 16 : 8,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: TextStyle(
                              color: study.ink,
                              fontSize: 19,
                              height: 1.3,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          ...details,
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: onChoose == null ? study.line : study.accent,
                        shape: BoxShape.circle,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: Icon(
                          Icons.arrow_forward_rounded,
                          color: onChoose == null
                              ? study.muted
                              : study.onAccent,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (actions.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 0, 6, 4),
            child: Wrap(children: actions),
          ),
      ],
    ),
  );
}

/// The study desk. Its lamp is unplugged until something can pay for a lesson;
/// connecting plugs it in and lights the book.
class _Desk extends StatelessWidget {
  const _Desk({required this.study, required this.connected});
  final Study study;
  final bool connected;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(end: connected ? 1 : 0),
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 1100),
    builder: (context, t, _) =>
        CustomPaint(painter: _DeskPainter(study, t), size: Size.infinite),
  );
}

class _DeskPainter extends CustomPainter {
  _DeskPainter(this.study, this.t)
    : dark = study.dark,
      paper = study.paper,
      accent = study.accent;
  final Study study;
  final double t;
  final bool dark;
  final Color paper, accent;

  static const _deskLine = 190.0;

  Color get _coral => dark ? const Color(0xffe58f7e) : const Color(0xffe2745f);

  Color _mix(Color a, Color b, double amount) => Color.lerp(a, b, amount)!;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas.clipRect(Offset.zero & size);
    // The plug travels first; the light follows once it is in.
    final plug = Curves.easeInOutCubic.transform((t / .7).clamp(0, 1));
    final light = Curves.easeOut.transform(((t - .7) / .3).clamp(0, 1));

    final wall = dark
        ? const Color(0xff372c58)
        : _mix(study.paper, study.gold, .24);
    canvas.drawRect(Offset.zero & size, Paint()..color = wall);

    // Drawn in a 340 by 222 frame that stands on the bottom edge.
    final scale = math.min(size.width / 340, size.height / 222);
    final tall = size.height - 222 * scale;
    canvas.translate((size.width - 340 * scale) / 2, tall * .82);
    canvas.scale(scale);
    final side = size.width / scale;
    final desk = Rect.fromLTRB(
      -side,
      _deskLine,
      side * 2,
      _deskLine + side + tall,
    );
    final wood = dark
        ? const Color(0xff241b3a)
        : _mix(study.paper, study.ink, .82);

    _window(canvas);
    _socket(canvas);
    canvas.drawRect(desk, Paint()..color = wood);
    if (light > 0) _beam(canvas, light);
    _book(canvas, light);
    _cord(canvas, plug);
    _lamp(canvas, light);
  }

  void _window(Canvas canvas) {
    const frame = Rect.fromLTRB(22, 26, 112, 150);
    final arch = RRect.fromRectAndCorners(
      frame,
      topLeft: const Radius.circular(45),
      topRight: const Radius.circular(45),
      bottomLeft: const Radius.circular(4),
      bottomRight: const Radius.circular(4),
    );
    canvas.save();
    canvas.clipRRect(arch);
    final sky = dark
        ? const Color(0xff1f2147)
        : _mix(study.sheet, study.accent, .22);
    canvas.drawRect(frame, Paint()..color = sky);
    if (dark) {
      canvas.drawCircle(const Offset(84, 62), 13, Paint()..color = study.ink);
      canvas.drawCircle(const Offset(78, 58), 12, Paint()..color = sky);
      final star = Paint()..color = study.ink;
      for (final (x, y, r) in const [
        (42.0, 58.0, 1.6),
        (58.0, 78.0, 1.2),
        (38.0, 92.0, 1.2),
        (94.0, 90.0, 1.5),
      ]) {
        canvas.drawCircle(Offset(x, y), r, star);
      }
    } else {
      canvas.drawCircle(const Offset(82, 70), 15, Paint()..color = study.gold);
    }
    final hill = Paint()..color = _mix(sky, study.accent, dark ? .22 : .4);
    canvas.drawOval(const Rect.fromLTRB(-30, 112, 84, 190), hill);
    hill.color = _mix(sky, study.accent, dark ? .4 : .72);
    canvas.drawOval(const Rect.fromLTRB(46, 122, 170, 200), hill);
    canvas.restore();

    final wood = Paint()
      ..color = dark ? _mix(study.sheet, study.ink, .22) : study.sheet
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6;
    canvas.drawRRect(arch, wood);
    wood.strokeWidth = 3.5;
    canvas.drawLine(const Offset(67, 26), const Offset(67, 150), wood);
    canvas.drawLine(const Offset(22, 92), const Offset(112, 92), wood);
    canvas.drawRRect(
      RRect.fromLTRBR(13, 149, 121, 158, const Radius.circular(3)),
      Paint()..color = wood.color,
    );
  }

  void _socket(Canvas canvas) {
    final plate = RRect.fromLTRBR(296, 104, 328, 138, const Radius.circular(8));
    canvas.drawRRect(
      plate,
      Paint()..color = dark ? _mix(study.sheet, study.ink, .22) : study.sheet,
    );
    final hole = Paint()..color = _mix(study.paper, study.ink, dark ? .02 : .8);
    canvas.drawCircle(const Offset(307, 121), 2.4, hole);
    canvas.drawCircle(const Offset(317, 121), 2.4, hole);
  }

  void _beam(Canvas canvas, double light) {
    final beam = Path()
      ..moveTo(172, 88)
      ..lineTo(222, 108)
      ..lineTo(218, _deskLine)
      ..lineTo(94, _deskLine)
      ..close();
    canvas.drawPath(
      beam,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [
            study.gold.withValues(alpha: (dark ? .5 : .75) * light),
            study.gold.withValues(alpha: (dark ? .12 : .3) * light),
          ],
        ).createShader(beam.getBounds()),
    );
    canvas.drawOval(
      const Rect.fromLTRB(90, 183, 222, 199),
      Paint()..color = study.gold.withValues(alpha: (dark ? .4 : .7) * light),
    );
  }

  void _book(Canvas canvas, double light) {
    canvas.save();
    canvas.translate(156, 0);
    final cover = Paint()..color = _coral;
    final page = Paint()
      ..color = _mix(
        dark ? _mix(study.sheet, study.ink, .62) : study.sheet,
        dark ? const Color(0xFFFFF3DC) : study.sheet,
        light,
      );
    final text = Paint()
      ..color = _mix(page.color, dark ? study.paper : study.ink, .45)
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (final flip in const [-1.0, 1.0]) {
      canvas.save();
      canvas.scale(flip, 1);
      canvas.drawPath(
        Path()
          ..moveTo(0, 193)
          ..lineTo(50, 187)
          ..lineTo(47, 145)
          ..lineTo(0, 152)
          ..close(),
        cover,
      );
      canvas.drawPath(
        Path()
          ..moveTo(0, 189)
          ..quadraticBezierTo(20, 178, 45, 183)
          ..lineTo(42, 141)
          ..quadraticBezierTo(18, 137, 0, 148)
          ..close(),
        page,
      );
      for (var line = 0; line < 4; line++) {
        final y = 151.0 + line * 7.5;
        canvas.drawLine(
          Offset(8, y + 2.5),
          Offset(line == 3 ? 24 : 36, y - (line == 3 ? .5 : 1)),
          text,
        );
      }
      canvas.restore();
    }
    canvas.restore();
  }

  void _cord(Canvas canvas, double plug) {
    Offset along(Offset from, Offset to) => Offset.lerp(from, to, plug)!;
    // It lifts off the desk in an arc rather than cutting straight across.
    final at =
        along(const Offset(300, 180), const Offset(312, 121)) -
        Offset(0, math.sin(plug * math.pi) * 6);
    final turn = lerpDouble(-1.25, 0, plug)!;
    final tail = at + Offset(-math.sin(turn), math.cos(turn)) * 11;
    canvas.drawPath(
      Path()
        ..moveTo(252, 186)
        ..cubicTo(
          along(const Offset(262, 208), const Offset(276, 212)).dx,
          along(const Offset(262, 208), const Offset(276, 212)).dy,
          along(const Offset(270, 172), const Offset(312, 206)).dx,
          along(const Offset(270, 172), const Offset(312, 206)).dy,
          tail.dx,
          tail.dy,
        ),
      Paint()
        ..color = _coral
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.4
        ..strokeCap = StrokeCap.round,
    );
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.rotate(turn);
    final out = 9 * (1 - Curves.easeIn.transform(plug));
    if (out > .2) {
      final prong = Paint()
        ..color = dark ? study.ink : _mix(study.paper, study.ink, .45)
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(const Offset(-4, -7), Offset(-4, -7 - out), prong);
      canvas.drawLine(const Offset(4, -7), Offset(4, -7 - out), prong);
    }
    canvas.drawRRect(
      RRect.fromLTRBR(-10, -8, 10, 9, const Radius.circular(6)),
      Paint()..color = _coral,
    );
    canvas.restore();
  }

  void _lamp(Canvas canvas, double light) {
    final body = Paint()..color = study.accent;
    final arm = Paint()
      ..color = study.accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(236, 182), const Offset(258, 116), arm);
    canvas.drawLine(const Offset(258, 116), const Offset(212, 72), arm);
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        const Rect.fromLTRB(208, 180, 264, 191),
        topLeft: const Radius.circular(11),
        topRight: const Radius.circular(11),
      ),
      body,
    );
    canvas.drawCircle(const Offset(258, 116), 6, Paint()..color = study.gold);

    canvas.save();
    canvas.translate(212, 72);
    canvas.rotate(.38);
    canvas.drawCircle(
      const Offset(0, 28),
      10,
      Paint()
        ..color = _mix(_mix(study.sheet, study.ink, .2), study.gold, light),
    );
    canvas.drawPath(
      Path()
        ..moveTo(-9, -14)
        ..quadraticBezierTo(0, -22, 9, -14)
        ..quadraticBezierTo(14, 6, 30, 28)
        ..lineTo(-30, 28)
        ..quadraticBezierTo(-14, 6, -9, -14)
        ..close(),
      body,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_DeskPainter old) =>
      old.t != t ||
      old.dark != dark ||
      old.paper != paper ||
      old.accent != accent;
}
