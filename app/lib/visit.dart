import 'dart:convert';
import 'dart:math';

import 'package:learner_ui/connection.dart' show Provider;

/// Home records the first hidden instant and consumes it on resume or reopen.
/// A missing timestamp means there is no previous visit to restore.
enum Visit { lesson, sameHome, freshHome }

Visit returnVisit({
  required bool activeLesson,
  required DateTime? awaySince,
  required DateTime now,
}) {
  if (activeLesson) return Visit.lesson;
  if (awaySince != null && now.difference(awaySince) < HomeVisit.lasts) {
    return Visit.sameHome;
  }
  return Visit.freshHome;
}

typedef StartRequest = ({String threadId, String proposalId});

class HomeVisit {
  HomeVisit(this.provider, this.key, this.awaySince, this.pending);

  factory HomeVisit.fresh(String provider, DateTime now) {
    final random = Random.secure();
    final key = base64Url.encode(List.generate(18, (_) => random.nextInt(256)));
    return HomeVisit(provider, key, now, null);
  }

  final String provider, key;
  DateTime awaySince;
  StartRequest? pending;
  String? usedProposal;

  /// How long away still counts as the same visit.
  static const lasts = Duration(hours: 1);

  bool expired(DateTime now) =>
      returnVisit(activeLesson: false, awaySince: awaySince, now: now) ==
      Visit.freshHome;

  Map<String, Object> encode() => {
    'provider': provider,
    'visitKey': key,
    'awaySince': awaySince.millisecondsSinceEpoch,
    'usedProposal': ?usedProposal,
    if (pending case final pair?)
      'start': {'threadId': pair.threadId, 'proposalId': pair.proposalId},
  };

  static HomeVisit? decode(Map row) {
    if (row
        case {
          'provider': String provider,
          'visitKey': String key,
          'awaySince': int time,
        }
        when (provider == 'trial' ||
                Provider.values.asNameMap().containsKey(provider)) &&
            RegExp(r'^[A-Za-z0-9_-]{8,64}$').hasMatch(key) &&
            time.abs() <= 8640000000000000) {
      final visit = HomeVisit(
        provider,
        key,
        DateTime.fromMillisecondsSinceEpoch(time),
        null,
      );
      if (row['usedProposal'] case String id) visit.usedProposal = id;
      final start = row['start'];
      if (start == null) return visit;
      if (start case {
        'threadId': String threadId,
        'proposalId': String proposalId,
      } when threadId.isNotEmpty && proposalId.isNotEmpty) {
        visit.pending = (threadId: threadId, proposalId: proposalId);
        return visit;
      }
    }
    return null;
  }
}
