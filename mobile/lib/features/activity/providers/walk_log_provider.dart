import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../data/activity/walk_log.dart';
import '../../../data/auth/auth_state_provider.dart';
import 'tracking_controller.dart';

final walkLogProvider =
    StateNotifierProvider.autoDispose<WalkLogController, AsyncValue<WalkLog>>((
      ref,
    ) {
      final userId = ref.watch(
        authStateProvider.select((state) => state.user?.id),
      );
      return WalkLogController(
        userId == null ? null : WalkLogStorage(userId),
        () => ref.read(authStateProvider).user?.id == userId,
      );
    });

class WalkLogController extends StateNotifier<AsyncValue<WalkLog>> {
  WalkLogController(this._storage, this._sameAccount)
    : super(const AsyncLoading()) {
    reload();
  }

  final WalkLogStorage? _storage;
  final bool Function() _sameAccount;
  bool _saving = false;

  Future<void> reload() async {
    state = const AsyncLoading();
    final result = await AsyncValue.guard(
      () async => await _storage?.load() ?? const WalkLog(),
    );
    if (mounted) state = result;
  }

  Future<({int steps, bool tracking})> readSensor() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      throw StateError('Walk recording is available on Android.');
    }
    final raw = await TrackingController.channel.invokeMethod<String>(
      'snapshot',
    );
    if (raw == null) {
      throw StateError('The step sensor is unavailable. Try again.');
    }
    final data = jsonDecode(raw) as Map<String, dynamic>;
    return (
      steps: data['walking_steps'] as int? ?? 0,
      tracking: data['service_running'] == true && data['paused'] != true,
    );
  }

  Future<void> startOrResume() => _update((log) async {
    if (log.active?.recording == true) return log;
    final sample = await readSensor();
    if (!sample.tracking) {
      throw StateError(
        'Enable or resume phone step tracking before recording a walk.',
      );
    }
    final now = DateTime.now().toUtc();
    final walk =
        log.active ??
        Walk(
          id: const Uuid().v4(),
          startedAt: now,
          steps: 0,
          elapsed: Duration.zero,
        );
    return log.withActive(walk.startSegment(now, sample.steps));
  });

  Future<void> pause() => _update((log) async {
    final walk = log.active;
    if (walk == null || !walk.recording) return log;
    final sample = await readSensor();
    return log.withActive(
      walk.stopSegment(DateTime.now().toUtc(), sample.steps),
    );
  });

  Future<void> finish() => _update((log) async {
    final walk = log.active;
    if (walk == null) return log;
    final sample = walk.recording ? await readSensor() : null;
    return log.finish(
      walk.stopSegment(
        DateTime.now().toUtc(),
        sample?.steps ?? 0,
        finish: true,
      ),
    );
  });

  Future<void> discard() => _update((log) async => log.withActive(null));

  Future<void> delete(String id) => _update((log) async => log.delete(id));

  Future<void> joinChallenge() => _update((log) async {
    final today = WalkLog.calendarDay(DateTime.now());
    final end = log.challengeEnd;
    if (end != null && today.isBefore(end)) return log;
    return log.joinChallenge(today);
  });

  Future<void> _update(Future<WalkLog> Function(WalkLog log) change) async {
    final log = state.valueOrNull;
    final storage = _storage;
    if (log == null || storage == null || _saving) return;
    _saving = true;
    try {
      final updated = await change(log);
      if (!mounted || !_sameAccount() || identical(log, updated)) return;
      await storage.save(updated);
      if (mounted) state = AsyncData(updated);
    } finally {
      _saving = false;
    }
  }
}
