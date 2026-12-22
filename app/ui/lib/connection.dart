import 'package:material_ui/material_ui.dart';
import 'package:visual_kit/visual_kit.dart' show StagePalette;

import 'sign_in.dart';

enum Provider {
  anthropic('Anthropic'),
  openai('OpenAI'),
  google('Google'),
  openrouter('OpenRouter');

  const Provider(this.label);
  final String label;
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
    this.busy = false,
    this.error,
    this.startWithInvite = false,
    super.key,
  });

  final String account;
  final Connections? connections;
  final void Function(Provider, String) save;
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
    setState(() => invalid = null);
    if (useInvite) {
      widget.redeem(value);
    } else {
      widget.save(provider, value);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = StagePalette.of(context);
    final data = widget.connections;
    final trial = data?.trial;
    final busy = widget.busy;
    final connected = data != null && data.providers.isNotEmpty;
    final form = !connected || editing;

    const small = TextStyle(fontSize: 14);
    return EntryStage(
      children: [
        Text(
          data == null
              ? 'Model connection'
              : form
              ? 'Connect a model'
              : 'Model connected',
          style: const TextStyle(
            fontFamily: 'packages/visual_kit/Fredoka',
            fontSize: 36,
            height: 1.1,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Text('Signed in as ${widget.account}', style: small),
        const SizedBox(height: 20),
        if (data != null) ...[
          if (trial != null && !trial.active)
            Text(
              trial.spent >= trial.budget
                  ? 'Your trial budget is used up.'
                  : 'Your trial has ended.',
            ),
          if (form) ...[
            if (trial?.active != true)
              SegmentedButton<bool>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: false, label: Text('My key')),
                  ButtonSegment(value: true, label: Text('Invite')),
                ],
                selected: {useInvite},
                onSelectionChanged: busy
                    ? null
                    : (values) => _change(() => invite = values.single),
              ),
            const SizedBox(height: 12),
            Text(
              useInvite
                  ? 'Your invite covers lessons until the trial ends or its budget runs out.'
                  : 'Flawlezz encrypts your key on the server. Your provider bills you when you use it.',
              style: small,
            ),
            if (!useInvite) ...[
              const SizedBox(height: 16),
              DropdownButtonFormField<Provider>(
                initialValue: provider,
                decoration: const InputDecoration(
                  labelText: 'Provider',
                  border: OutlineInputBorder(),
                ),
                items: [
                  for (final p in Provider.values)
                    DropdownMenuItem(value: p, child: Text(p.label)),
                ],
                onChanged: busy
                    ? null
                    : (value) => _change(() => provider = value!),
              ),
            ],
            const SizedBox(height: 16),
            TextField(
              key: ValueKey((useInvite, provider)),
              controller: input,
              enabled: !busy,
              obscureText: true,
              autocorrect: false,
              enableSuggestions: false,
              enableIMEPersonalizedLearning: false,
              autofillHints: null,
              keyboardType: TextInputType.visiblePassword,
              onSubmitted: (_) => _submit(),
              decoration: InputDecoration(
                labelText: useInvite ? 'Invite code' : 'API key',
                errorText: invalid,
                errorMaxLines: 3,
                filled: true,
                fillColor: palette.isNight ? palette.skyBottom : Colors.white,
                border: const OutlineInputBorder(
                  borderRadius: BorderRadius.all(Radius.circular(14)),
                ),
              ),
            ),
          ] else ...[
            const Text('Choose how to pay for your tutor'),
            const SizedBox(height: 8),
            for (final name in data.providers)
              FilledButton(
                onPressed: busy ? null : () => widget.chooseProvider(name),
                child: Text(paymentLabel(name)),
              ),
            const Text(
              'Opening a new chat uses this connection for the greeting. We’ll remember your choice for future chats and lessons.',
              style: small,
            ),
            const SizedBox(height: 16),
            if (trial != null && trial.active) ...[
              Text(
                'Hosted trial until ${MaterialLocalizations.of(context).formatMediumDate(trial.endsAt)}',
              ),
              Text(
                '\$${(trial.budget - trial.spent).toStringAsFixed(2)} left of \$${trial.budget.toStringAsFixed(2)}',
              ),
            ],
            for (final key in data.keys.entries)
              Text('${key.key.label} key saved •••• ${key.value}'),
            if (data.keys.isNotEmpty)
              const Text(
                'Your provider checks the key when you use it.',
                style: small,
              ),
          ],
          const SizedBox(height: 16),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              'Keep lesson logs',
              style: TextStyle(color: palette.ink),
            ),
            value: data.logging,
            onChanged: busy ? null : widget.keep,
          ),
          const Text(
            'To improve the tutor, we keep detailed model requests and replies until you delete your account. Turning this off stops new logs. Audio needs separate permission.',
            style: small,
          ),
        ],
        if (widget.error != null) ...[
          const SizedBox(height: 12),
          Semantics(liveRegion: true, child: Text(widget.error!)),
        ],
        const SizedBox(height: 16),
        if (busy)
          const Center(
            child: CircularProgressIndicator(semanticsLabel: 'Working'),
          )
        else if (data == null)
          FilledButton(onPressed: widget.retry, child: const Text('Try again'))
        else if (form)
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: palette.gold,
              foregroundColor: palette.onGold,
              minimumSize: const Size.fromHeight(52),
            ),
            onPressed: _submit,
            child: Text(
              useInvite
                  ? 'Redeem invite'
                  : data.keys.containsKey(provider)
                  ? 'Replace ${provider.label} key'
                  : 'Save key',
            ),
          ),
        if (connected)
          OutlinedButton(
            onPressed: busy
                ? null
                : () => _change(() {
                    invite = false;
                    editing = !editing;
                  }),
            child: Text(editing ? 'Cancel' : 'Change connection'),
          ),
        TextButton(
          onPressed: busy ? null : widget.signOut,
          child: const Text('Sign out'),
        ),
      ],
    );
  }
}
