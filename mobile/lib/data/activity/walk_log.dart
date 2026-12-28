import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class Walk {
  const Walk({
    required this.id,
    required this.startedAt,
    required this.steps,
    required this.elapsed,
    this.segmentStartedAt,
    this.baseline,
    this.finishedAt,
  });

  final String id;
  final DateTime startedAt;
  final int steps;
  final Duration elapsed;
  final DateTime? segmentStartedAt;
  final int? baseline;
  final DateTime? finishedAt;

  bool get recording => segmentStartedAt != null;
  double get estimateKilometers => steps * 0.00075;

  Walk startSegment(DateTime now, int counter) => Walk(
    id: id,
    startedAt: startedAt,
    steps: steps,
    elapsed: elapsed,
    segmentStartedAt: now,
    baseline: counter,
  );

  int stepsAt(int counter) =>
      steps +
      (baseline == null || counter < baseline! ? 0 : counter - baseline!);

  Duration elapsedAt(DateTime now) {
    final start = segmentStartedAt;
    return start == null || now.isBefore(start)
        ? elapsed
        : elapsed + now.difference(start);
  }

  Walk stopSegment(DateTime now, int counter, {bool finish = false}) => Walk(
    id: id,
    startedAt: startedAt,
    steps: stepsAt(counter),
    elapsed: elapsedAt(now),
    finishedAt: finish ? now : null,
  );

  factory Walk.fromJson(Map<String, dynamic> json) => Walk(
    id: json['id'] as String,
    startedAt: DateTime.parse(json['startedAt'] as String),
    steps: json['steps'] as int,
    elapsed: Duration(milliseconds: json['elapsedMs'] as int),
    segmentStartedAt: DateTime.tryParse(
      json['segmentStartedAt'] as String? ?? '',
    ),
    baseline: json['baseline'] as int?,
    finishedAt: DateTime.tryParse(json['finishedAt'] as String? ?? ''),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'startedAt': startedAt.toIso8601String(),
    'steps': steps,
    'elapsedMs': elapsed.inMilliseconds,
    'segmentStartedAt': segmentStartedAt?.toIso8601String(),
    'baseline': baseline,
    'finishedAt': finishedAt?.toIso8601String(),
  };
}

class WalkLog {
  const WalkLog({this.active, this.completed = const [], this.challengeStart});

  final Walk? active;
  final List<Walk> completed;
  final DateTime? challengeStart;

  WalkLog withActive(Walk? walk) => WalkLog(
    active: walk,
    completed: completed,
    challengeStart: challengeStart,
  );

  WalkLog finish(Walk walk) =>
      WalkLog(completed: [walk, ...completed], challengeStart: challengeStart);

  WalkLog delete(String id) => WalkLog(
    active: active,
    completed: completed.where((walk) => walk.id != id).toList(),
    challengeStart: challengeStart,
  );

  WalkLog joinChallenge(DateTime start) =>
      WalkLog(active: active, completed: completed, challengeStart: start);

  static DateTime calendarDay(DateTime local) =>
      DateTime.utc(local.year, local.month, local.day);

  static const challengeDays = 7;
  static const challengeTarget = 5;
  static const challengeMinimumSteps = 100;

  DateTime? get challengeEnd =>
      challengeStart?.add(const Duration(days: challengeDays));

  Set<DateTime> get challengeWalkDays {
    final start = challengeStart;
    if (start == null) return {};
    final end = challengeEnd!;
    return {
      for (final walk in completed)
        if (walk.steps >= challengeMinimumSteps && walk.finishedAt != null)
          calendarDay(walk.finishedAt!.toLocal()),
    }.where((day) => !day.isBefore(start) && day.isBefore(end)).toSet();
  }

  Walk? get longestWalk {
    Walk? best;
    for (final walk in completed) {
      if (walk.steps > (best?.steps ?? 0)) best = walk;
    }
    return best;
  }
}

/// Phone-only history. Session steps are separate from the rewards ledger.
class WalkLogStorage {
  const WalkLogStorage(this.userId);

  final String userId;
  static final _pending = <String, Future<void>>{};
  String get _key => 'stepsy.walk_log.v1.$userId';

  Future<WalkLog> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) return const WalkLog();
    final data = jsonDecode(raw) as Map<String, dynamic>;
    return WalkLog(
      active: data['active'] == null
          ? null
          : Walk.fromJson(data['active'] as Map<String, dynamic>),
      completed: (data['completed'] as List<dynamic>)
          .map((item) => Walk.fromJson(item as Map<String, dynamic>))
          .toList(),
      challengeStart: DateTime.tryParse(
        data['challengeStart'] as String? ?? '',
      ),
    );
  }

  Future<void> save(WalkLog log) => _enqueue(() => _save(log));

  Future<void> _save(WalkLog log) async {
    final prefs = await SharedPreferences.getInstance();
    final saved = await prefs.setString(
      _key,
      jsonEncode({
        'active': log.active?.toJson(),
        'completed': log.completed.map((walk) => walk.toJson()).toList(),
        'challengeStart': log.challengeStart?.toIso8601String(),
      }),
    );
    if (!saved) throw StateError('Walk history could not be saved. Try again.');
  }

  Future<void> endAccountSession({required bool deleteHistory}) =>
      _enqueue(() async {
        if (deleteHistory) {
          final prefs = await SharedPreferences.getInstance();
          if (!await prefs.remove(_key)) {
            throw StateError('Walk history could not be removed');
          }
          return;
        }
        final log = await load();
        if (log.active != null) await _save(log.withActive(null));
      });

  Future<void> _enqueue(Future<void> Function() operation) {
    final previous = _pending[_key];
    late final Future<void> queued;
    queued =
        (previous == null
                ? Future<void>.sync(operation)
                : previous.catchError((Object _) {}).then((_) => operation()))
            .whenComplete(() {
              if (identical(_pending[_key], queued)) _pending.remove(_key);
            });
    _pending[_key] = queued;
    return queued;
  }
}
