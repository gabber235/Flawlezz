import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:learner/auth.dart';

/// Own the entire deployment. Never accept a URL, admin key or existing database.
class LocalConvex {
  final _scratch = Directory.systemTemp.createTempSync('learner-convex-');
  final _env = {'PATH': Platform.environment['PATH']!};
  final _children = <Process>[];
  late final Uri deployment, site;
  late final String _backend = '${_scratch.path}/backend';
  static const _cli = 'node_modules/.bin/convex';
  // Keep optional CLI services and action fetches off the public network too.
  static const _disabled = 'http://127.0.0.1:1';
  static const _email = 'learner@example.test';

  static List<int> _random(int count) {
    final random = Random.secure();
    return List.generate(count, (_) => random.nextInt(256));
  }

  // Neither command output nor arguments are safe to print (admin key, OTP).
  Future<String> _run(String program, List<String> args, {String? cwd}) async {
    final ProcessResult result;
    try {
      result = await Process.run(
        program,
        args,
        workingDirectory: cwd ?? _backend,
        environment: _env,
        includeParentEnvironment: false,
      );
    } on ProcessException {
      throw StateError(
        'Cannot launch $program. Check the local test prerequisites.',
      );
    }
    if (result.exitCode != 0) {
      throw StateError(
        '$program ${args.first} failed (exit ${result.exitCode}).',
      );
    }
    return result.stdout as String;
  }

  Future<Process> _spawn(String program, List<String> args) async {
    try {
      final child = await Process.start(
        program,
        args,
        workingDirectory: _backend,
        environment: _env,
        includeParentEnvironment: false,
      );
      _children.add(child);
      unawaited(child.stderr.drain<void>());
      return child;
    } on ProcessException {
      throw StateError('Cannot launch $program.');
    }
  }

  Future<void> start() async {
    const ref = String.fromEnvironment('BACKEND_REF');
    final binary = File(
      Platform.environment['CONVEX_LOCAL_BACKEND'] ?? '',
    ).absolute;
    if (ref.isEmpty || ref.startsWith('-') || !binary.existsSync()) {
      throw StateError(
        'Set BACKEND_REF and CONVEX_LOCAL_BACKEND as in app/README.md.',
      );
    }
    final root = Directory.current.parent.path;
    _env['HOME'] = _scratch.path;
    final rev = (await _run('git', [
      'rev-parse',
      '--verify',
      '--end-of-options',
      '$ref^{commit}',
    ], cwd: root)).trim();
    final archive = '${_scratch.path}/source.tar';
    await _run('git', [
      'archive',
      '--output=$archive',
      rev,
      'backend/convex',
      'backend/package.json',
      'backend/tsconfig.json',
      'tsconfig.json',
    ], cwd: root);
    await _run('tar', ['-xf', archive], cwd: _scratch.path);
    if (!File('$_backend/convex/home.ts').existsSync()) {
      throw StateError(
        'The selected backend must include home and atomic Start.',
      );
    }
    for (final path in ['node_modules', 'backend/node_modules']) {
      await Link('${_scratch.path}/$path').create('$root/$path');
    }
    if (!File('$_backend/$_cli').existsSync()) {
      throw StateError('Install the locked Bun workspace dependencies first.');
    }

    final loopback = InternetAddress.loopbackIPv4;
    final api = await ServerSocket.bind(loopback, 0);
    final http = await ServerSocket.bind(loopback, 0);
    deployment = Uri.http('127.0.0.1:${api.port}');
    site = Uri.http('127.0.0.1:${http.port}');
    await api.close();
    await http.close();
    final name = 'anonymous-${_random(8).join()}';
    final secret = _random(
      32,
    ).map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    final instance = ['--instance-name', name, '--instance-secret', secret];
    final admin = (await _run(binary.path, [
      'keygen',
      'admin-key',
      ...instance,
    ])).trim();
    // Better Auth fetches its own signing keys over loopback.
    _env.addAll({
      'HTTP_PROXY': _disabled,
      'HTTPS_PROXY': _disabled,
      'NO_PROXY': '127.0.0.1,localhost',
    });
    final server = await _spawn(binary.path, [
      ...instance,
      '--interface',
      '127.0.0.1',
      '--port',
      '${deployment.port}',
      '--site-proxy-port',
      '${site.port}',
      '--disable-beacon',
      '--control-plane-url',
      _disabled,
    ]);
    unawaited(server.stdout.drain<void>());
    await _waitFor(name);
    _env.addAll({
      'CONVEX_AGENT_MODE': 'anonymous',
      'CI': '1',
      'CONVEX_PROVISION_HOST': _disabled,
      'CONVEX_VERSION_API_ORIGIN': _disabled,
      'CONVEX_SELF_HOSTED_URL': deployment.origin,
      'CONVEX_SELF_HOSTED_ADMIN_KEY': admin,
    });
    for (final entry in {
      'TUTOR_SCRIPT': '1',
      'AUTH_LOG_CODES': '1',
      'BETTER_AUTH_SECRET': base64.encode(_random(32)),
      'KEYS_SECRET': base64.encode(_random(32)),
    }.entries) {
      await _run(_cli, ['env', 'set', entry.key, entry.value]);
    }
    await _run(_cli, [
      'dev',
      '--once',
      '--typecheck',
      'disable',
      '--codegen',
      'disable',
    ]);
  }

  Future<void> _waitFor(String name) async {
    final client = HttpClient()..findProxy = (_) => 'DIRECT';
    try {
      for (var i = 0; i < 100; i++) {
        try {
          final request = await client.getUrl(
            deployment.resolve('/instance_name'),
          );
          request.followRedirects = false;
          final response = await request.close();
          if (response.statusCode == 200 &&
              await utf8.decoder.bind(response).join() == name) {
            return;
          }
          throw StateError('Unexpected local instance.');
        } on SocketException {
          await Future<void>.delayed(const Duration(milliseconds: 100));
        }
      }
      throw StateError('Local Convex did not start.');
    } finally {
      client.close(force: true);
    }
  }

  Future<void> signIn(Auth auth) async {
    final logs = await _spawn(_cli, ['logs', '--history', '10']);
    final code = logs.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .map(
          RegExp(
            'sign in code for ${RegExp.escape(_email)}: ([0-9]{6})',
          ).firstMatch,
        )
        .where((m) => m != null)
        .map((m) => m!.group(1)!)
        .first;
    try {
      await auth.sendCode(_email);
      await auth.verify(
        _email,
        await code.timeout(const Duration(seconds: 15)),
      );
    } finally {
      logs.kill();
    }
  }

  Future<List> rows(String table) async =>
      jsonDecode(await _run(_cli, ['data', table, '--format', 'jsonArray']))
          as List;

  Future<void> propose() async {
    final visit = (await rows('homeVisits')).single;
    await _run(_cli, [
      'run',
      'home:propose',
      jsonEncode({
        'threadId': visit['threadId'],
        'proposal': {
          'pick': {
            'title': 'Router entries',
            'why': 'Trace the timeout',
            'minutes': 12,
          },
          'alternatives': [
            {'title': 'Packets', 'why': 'Follow one packet'},
          ],
        },
      }),
    ]);
  }

  Future<void> close() async {
    for (final child in _children.reversed) {
      child.kill();
      await child.exitCode.timeout(
        const Duration(seconds: 5),
        onTimeout: () {
          child.kill(ProcessSignal.sigkill);
          return child.exitCode;
        },
      );
    }
    await _scratch.delete(recursive: true);
  }
}
