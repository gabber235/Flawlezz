import 'package:learner_ui/connection.dart';

import 'auth.dart';

class ModelConnections {
  ModelConnections(this.auth);
  final Auth auth;

  Future<Convex> _client() async => Convex(auth, await auth.jwt());

  Future<Connections> load() async {
    final client = await _client();
    final responses = await Future.wait([
      client.query('keys:list'),
      client.query('trials:mine'),
      client.query('logs:kept'),
    ]);
    if (responses case [List rows, final trial, bool logging]) {
      final keys = <Provider, String>{};
      for (final row in rows) {
        if (row case {
          'provider': String name,
          'hint': String hint,
        } when hint.length == 4) {
          final provider = Provider.values.asNameMap()[name];
          if (provider == null) throw AuthFailure.unavailable;
          keys[provider] = hint;
        } else {
          throw AuthFailure.unavailable;
        }
      }
      return Connections(keys: keys, logging: logging, trial: _trial(trial));
    }
    throw AuthFailure.unavailable;
  }

  Future<Trial?> balance() async =>
      _trial(await (await _client()).query('trials:mine'));

  Trial? _trial(Object? trial) => switch (trial) {
    null => null,
    {
      'active': bool active,
      'budgetUsd': num budget,
      'spentUsd': num spent,
      'endsAt': num end,
    } =>
      Trial(
        active: active,
        weekly: trial['renewal'] == 'weekly',
        ended: trial['ended'] == true,
        budget: budget,
        spent: spent,
        endsAt: DateTime.fromMillisecondsSinceEpoch(end.toInt()),
      ),
    _ => throw AuthFailure.unavailable,
  };

  Future<void> save(Provider provider, String key) async {
    await (await _client()).action('keys:save', {
      'provider': provider.name,
      'key': key,
    });
  }

  /// Deletes the saved key. Removing one that is already gone succeeds.
  Future<void> remove(Provider provider) async {
    await (await _client()).mutation('keys:remove', {
      'provider': provider.name,
    });
  }

  Future<void> redeem(String code) async {
    await (await _client()).mutation('trials:redeem', {'code': code});
  }

  Future<void> keep(bool on) async {
    await (await _client()).mutation('logs:keep', {'on': on});
  }
}
