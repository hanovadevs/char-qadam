import '../../../core/services/user_error.dart';
import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../../../core/services/notification_service.dart';

import '../../../data/activity/activity_repository.dart';
import '../../../data/activity/health_service.dart';
import '../../../data/activity/local_step_history.dart';
import '../../../data/models/activity_models.dart';
import '../../points/providers/points_provider.dart';
import '../../../core/services/background_sync_service.dart';
import '../../../data/auth/auth_state_provider.dart';

class ActivityState {
  /// Last settled sensor/server snapshot, updated only after a successful read/sync.
  final int? settledSteps;
  final int todaySteps;
  final bool hasStepSnapshot;
  final int serverSteps;
  final int pointsEarnedToday;
  final int userBalance;
  final int dailyCap;
  final int stepsPerPoint;
  final int currentStreakDays;
  final bool isSyncing;
  final bool hasPermission;
  final String? errorMessage;
  final String? lastSyncTime;
  final String selectedRange;
  final ActivityRangeModel? history;

  const ActivityState({
    this.settledSteps,
    this.todaySteps = 0,
    this.hasStepSnapshot = false,
    this.serverSteps = 0,
    this.pointsEarnedToday = 0,
    this.userBalance = 0,
    this.dailyCap = 20000,
    this.stepsPerPoint = 100,
    this.currentStreakDays = 0,
    this.isSyncing = false,
    this.hasPermission = false,
    this.errorMessage,
    this.lastSyncTime,
    this.selectedRange = 'today',
    this.history,
  });

  ActivityState copyWith({
    int? settledSteps,
    int? todaySteps,
    bool? hasStepSnapshot,
    int? serverSteps,
    int? pointsEarnedToday,
    int? userBalance,
    int? dailyCap,
    int? stepsPerPoint,
    int? currentStreakDays,
    bool? isSyncing,
    bool? hasPermission,
    String? errorMessage,
    String? lastSyncTime,
    String? selectedRange,
    ActivityRangeModel? history,
  }) {
    return ActivityState(
      settledSteps: settledSteps ?? this.settledSteps,
      todaySteps: todaySteps ?? this.todaySteps,
      hasStepSnapshot: hasStepSnapshot ?? this.hasStepSnapshot,
      serverSteps: serverSteps ?? this.serverSteps,
      pointsEarnedToday: pointsEarnedToday ?? this.pointsEarnedToday,
      userBalance: userBalance ?? this.userBalance,
      dailyCap: dailyCap ?? this.dailyCap,
      stepsPerPoint: stepsPerPoint ?? this.stepsPerPoint,
      currentStreakDays: currentStreakDays ?? this.currentStreakDays,
      isSyncing: isSyncing ?? this.isSyncing,
      hasPermission: hasPermission ?? this.hasPermission,
      errorMessage: errorMessage,
      lastSyncTime: lastSyncTime ?? this.lastSyncTime,
      selectedRange: selectedRange ?? this.selectedRange,
      history: history ?? this.history,
    );
  }
}

final activityProvider = StateNotifierProvider<ActivityNotifier, ActivityState>(
  (ref) {
    final healthService = ref.watch(healthServiceProvider);
    final activityRepository = ref.watch(activityRepositoryProvider);
    final account = ref.watch(authStateProvider.select((state) => state.user));
    final authenticated = account != null && !account.isMerchant;
    if (authenticated) unawaited(BackgroundSyncService.initialize());
    return ActivityNotifier(
      healthService: healthService,
      activityRepository: activityRepository,
      accountId: authenticated ? account.id : null,
      onPointsChanged: () =>
          unawaited(ref.read(pointsProvider.notifier).refreshAfterMutation()),
      autoStart: authenticated,
    );
  },
);

class ActivityNotifier extends StateNotifier<ActivityState> {
  final HealthService healthService;
  final ActivityRepository activityRepository;
  final String? accountId;
  final DateTime Function() now;
  final void Function()? onPointsChanged;
  final _uuid = const Uuid();
  StreamSubscription<int>? _stepStreamSub;
  Timer? _syncTimer;
  Timer? _dayTimer;
  bool _permissionsRequested = false;
  DateTime? _lastSyncAt;
  late String _day;
  int _historyRequest = 0;
  bool _requestInFlight = false;
  DateTime? _lastHistoryAt;
  Future<void>? _historyInFlight;
  bool _restored = false;
  bool _flushingLocalHistory = false;

  ActivityNotifier({
    required this.healthService,
    required this.activityRepository,
    this.accountId,
    DateTime Function()? clock,
    this.onPointsChanged,
    bool autoStart = true,
  }) : now = clock ?? DateTime.now,
       super(const ActivityState()) {
    _day = _today();
    _stepStreamSub = healthService.stepStream.listen((steps) {
      if (!mounted) return;
      _checkDay();
      if (steps > state.todaySteps) {
        state = state.copyWith(
          todaySteps: steps,
          hasStepSnapshot: true,
          // Once earning is capped, further validated sensor movement still
          // advances the personal goal without another points request.
          settledSteps: state.serverSteps >= state.dailyCap ? steps : null,
        );
        _scheduleSync();
      }
    });
    if (autoStart) {
      _dayTimer = Timer.periodic(const Duration(seconds: 30), (_) {
        if (_checkDay()) initAndSync(force: true);
      });
    }
    if (autoStart) initAndSync();
  }

  bool _checkDay() {
    final day = _today();
    if (day == _day) return false;
    _day = day;
    _lastSyncAt = null;
    _syncTimer?.cancel();
    _syncTimer = null;
    state = ActivityState(
      hasPermission: state.hasPermission,
      userBalance: state.userBalance,
      dailyCap: state.dailyCap,
      stepsPerPoint: state.stepsPerPoint,
      selectedRange: state.selectedRange,
    );
    return true;
  }

  void _scheduleSync({Duration delay = const Duration(seconds: 10)}) {
    if (_syncTimer != null ||
        _requestInFlight ||
        !mounted ||
        min(state.todaySteps, state.dailyCap) <= state.serverSteps) {
      return;
    }
    // A fixed window keeps syncing during continuous walking. A resetting
    // debounce waits forever if the user never stops moving.
    _syncTimer = Timer(delay, () {
      _syncTimer = null;
      _checkDay();
      if (min(state.todaySteps, state.dailyCap) > state.serverSteps) {
        _performSync(steps: state.todaySteps, source: 'health', date: _day);
      }
    });
  }

  Future<void> initAndSync({bool force = false}) async {
    _checkDay();
    if (_requestInFlight) return;
    if (!force &&
        _lastSyncAt != null &&
        now().difference(_lastSyncAt!) < const Duration(seconds: 30)) {
      return;
    }
    _requestInFlight = true;
    state = state.copyWith(isSyncing: true);
    final date = _day;
    try {
      if (!_restored) {
        _restored = true;
        try {
          if (accountId != null) {
            await LocalStepHistory.activate(accountId!, now: now());
          }
          final cached = await activityRepository.getCachedTodaySummary();
          if (!mounted) return;
          if (cached != null && cached.localDate == date && _day == date) {
            state = state.copyWith(
              settledSteps: cached.eligibleSteps,
              serverSteps: cached.eligibleSteps,
              pointsEarnedToday: cached.pointsEarnedToday,
              userBalance: cached.balance,
              dailyCap: cached.dailyStepCap,
              stepsPerPoint: cached.stepsPerPoint,
            );
          }
        } catch (_) {}
      }
      if (accountId != null) {
        final local = await LocalStepHistory.read(accountId!, now: now());
        if (!mounted || _day != date) return;
        final saved = local[date] ?? 0;
        if (saved > state.todaySteps) {
          state = state.copyWith(todaySteps: saved, hasStepSnapshot: true);
        }
      }
      if (!_permissionsRequested || (force && !state.hasPermission)) {
        _permissionsRequested = true;
        final permitted = await healthService.requestPermissions();
        if (!mounted) return;
        state = state.copyWith(hasPermission: permitted);
      }
      final steps = await healthService.fetchTodaySteps();
      if (!mounted) return;
      if (_checkDay() || _day != date) return;
      state = state.copyWith(
        todaySteps: max(state.todaySteps, steps),
        hasStepSnapshot: true,
        settledSteps: state.serverSteps >= state.dailyCap
            ? max(state.serverSteps, max(state.todaySteps, steps))
            : null,
      );
      if (accountId != null) {
        final local = await LocalStepHistory.read(accountId!, now: now());
        if (!mounted || _day != date) return;
        final localToday = local[date] ?? 0;
        if (localToday > state.todaySteps) {
          state = state.copyWith(todaySteps: localToday, hasStepSnapshot: true);
        }
      }
      // Even a zero-step sync restores today's server count and balance after
      // reopening; it does not mint points or invent missing sensor readings.
      await _send(steps: state.todaySteps, source: 'health', date: date);
    } catch (e) {
      if (mounted) {
        state = state.copyWith(errorMessage: userError(e));
      }
    } finally {
      _requestInFlight = false;
      if (mounted) {
        state = state.copyWith(
          isSyncing: false,
          errorMessage: state.errorMessage,
        );
        _scheduleSync(
          delay: state.errorMessage == null
              ? const Duration(seconds: 10)
              : const Duration(seconds: 30),
        );
      }
    }
  }

  Future<bool> _performSync({
    required int steps,
    required String source,
    required String date,
  }) async {
    if (_requestInFlight || !mounted) return false;
    _requestInFlight = true;
    state = state.copyWith(isSyncing: true);
    var success = false;
    try {
      success = await _send(steps: steps, source: source, date: date);
    } finally {
      _requestInFlight = false;
      if (mounted) {
        state = state.copyWith(
          isSyncing: false,
          errorMessage: state.errorMessage,
        );
        _scheduleSync(
          delay: success
              ? const Duration(seconds: 10)
              : const Duration(seconds: 30),
        );
      }
    }
    return success;
  }

  Future<bool> _send({
    required int steps,
    required String source,
    required String date,
  }) async {
    try {
      final response = await _readOrSync(
        steps: steps,
        source: source,
        date: date,
      );
      if (!mounted) return false;
      _checkDay();
      if (_day != date) return true;
      if (response.localDate != date) {
        throw Exception(
          'Phone date and account timezone differ. Check your date and time settings.',
        );
      }
      _lastSyncAt = now();
      final balanceChanged = response.balance != state.userBalance;
      state = state.copyWith(
        settledSteps:
            response.eligibleSteps >= min(steps, response.dailyStepCap)
            ? max(steps, response.eligibleSteps)
            : response.eligibleSteps,
        todaySteps: max(state.todaySteps, response.eligibleSteps),
        serverSteps: response.eligibleSteps,
        pointsEarnedToday:
            response.pointsEarnedToday ??
            max(
              state.pointsEarnedToday,
              response.eligibleSteps ~/ response.stepsPerPoint,
            ),
        stepsPerPoint: response.stepsPerPoint,
        dailyCap: response.dailyStepCap,
        userBalance: response.balance,
        lastSyncTime: DateFormat('hh:mm a').format(now()),
      );
      if (balanceChanged || response.pointsAwarded > 0) onPointsChanged?.call();
      if (response.pointsAwarded > 0) {
        unawaited(
          NotificationService.showPointsEarned(
            pointsAwarded: response.pointsAwarded,
            totalBalance: response.balance,
          ),
        );
      }
      if (accountId != null && date == _today()) {
        unawaited(_flushLocalHistory());
      }
      // History is supplementary: it must not hold the sync lock/spinner or
      // download lifetime history again for every sensor sync.
      if (_lastHistoryAt == null ||
          now().difference(_lastHistoryAt!) >= const Duration(minutes: 1)) {
        _historyInFlight ??= loadHistory(state.selectedRange).whenComplete(() {
          _historyInFlight = null;
        });
      }
      return true;
    } catch (e) {
      if (mounted && date == _day) {
        state = state.copyWith(errorMessage: userError(e));
      }
      return false;
    }
  }

  Future<void> _flushLocalHistory() async {
    if (_flushingLocalHistory || accountId == null || !mounted) return;
    _flushingLocalHistory = true;
    var synced = false;
    try {
      final local = await LocalStepHistory.pending(accountId!, now: now());
      for (final entry
          in local.entries.toList()..sort((a, b) => a.key.compareTo(b.key))) {
        if (!mounted || accountId == null || entry.key == _today()) continue;
        try {
          await activityRepository.syncActivity(
            localDate: entry.key,
            eligibleSteps: entry.value,
            source: 'health',
            syncKey: _uuid.v4(),
          );
          await LocalStepHistory.acknowledge(
            accountId!,
            entry.key,
            entry.value,
          );
          synced = true;
        } catch (_) {
          // A later online foreground/background run retries this saved day.
          break;
        }
      }
    } finally {
      _flushingLocalHistory = false;
      if (synced) onPointsChanged?.call();
    }
  }

  Future<SyncResponse> _readOrSync({
    required int steps,
    required String source,
    required String date,
  }) async {
    if (source == 'health' &&
        date == _today() &&
        min(steps, state.dailyCap) <= state.serverSteps) {
      try {
        return await activityRepository.getTodaySummary();
      } on ActivitySummaryUnavailable {
        // Keep the client usable if the API is rolled back to an older build.
      }
    }
    return activityRepository.syncActivity(
      localDate: date,
      eligibleSteps: steps,
      source: source,
      syncKey: _uuid.v4(),
    );
  }

  Future<bool> syncManualSteps({required int steps}) async {
    if (!kDebugMode) return false;
    _checkDay();
    return _performSync(steps: steps, source: 'manual_debug', date: _day);
  }

  Future<void> loadHistory(String range) async {
    final request = ++_historyRequest;
    state = state.copyWith(
      selectedRange: range,
      errorMessage: state.errorMessage,
    );
    try {
      final (history, streakHistory) = await (
        activityRepository.getActivityHistory(range: range),
        range == 'all'
            ? Future<ActivityRangeModel?>.value(null)
            : activityRepository.getActivityHistory(range: 'all'),
      ).wait;
      // Streaks are independent of the visible filter and missing dates break them.
      if (!mounted || request != _historyRequest) return;
      _lastHistoryAt = now();
      final local = accountId == null
          ? const <String, int>{}
          : await LocalStepHistory.read(accountId!, now: now());
      final merged = _withLocalDays(history, local);
      state = state.copyWith(
        history: merged,
        currentStreakDays: countStreak((streakHistory ?? history).days, now()),
        errorMessage: state.errorMessage,
      );
    } catch (e) {
      if (mounted && request == _historyRequest) {
        final local = accountId == null
            ? const <String, int>{}
            : await LocalStepHistory.read(accountId!, now: now());
        final current =
            state.history ??
            ActivityRangeModel(range: range, totalSteps: 0, days: const []);
        state = state.copyWith(
          history: _withLocalDays(current, local),
          errorMessage: userError(e),
        );
      }
    }
  }

  ActivityRangeModel _withLocalDays(
    ActivityRangeModel remote,
    Map<String, int> local,
  ) {
    if (local.isEmpty) return remote;
    final days = {for (final item in remote.days) item.date: item};
    final span = switch (remote.range) {
      'today' => 0,
      'week' => 6,
      'month' => 29,
      _ => 36500,
    };
    final current = now();
    final cutoff = LocalStepHistory.dateKey(
      DateTime(current.year, current.month, current.day - span),
    );
    for (final entry in local.entries) {
      if (entry.key.compareTo(cutoff) < 0) continue;
      final existing = days[entry.key];
      if (existing == null || entry.value > existing.eligibleSteps) {
        days[entry.key] = ActivityPeriodModel(
          date: entry.key,
          eligibleSteps: entry.value,
          source: existing?.source ?? 'device',
        );
      }
    }
    final sorted = days.values.toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    return ActivityRangeModel(
      range: remote.range,
      totalSteps: sorted.fold(0, (sum, day) => sum + day.eligibleSteps),
      days: sorted,
    );
  }

  static int countStreak(List<ActivityPeriodModel> days, DateTime now) {
    final totals = {for (final day in days) day.date: day.eligibleSteps};
    var day = DateTime(now.year, now.month, now.day);
    final format = DateFormat('yyyy-MM-dd');
    if ((totals[format.format(day)] ?? 0) < 1000) {
      day = day.subtract(const Duration(days: 1));
    }
    var streak = 0;
    while ((totals[format.format(day)] ?? 0) >= 1000) {
      streak++;
      day = day.subtract(const Duration(days: 1));
    }
    return streak;
  }

  String _today() => DateFormat('yyyy-MM-dd').format(now());

  @override
  void dispose() {
    _syncTimer?.cancel();
    _dayTimer?.cancel();
    _stepStreamSub?.cancel();
    super.dispose();
  }
}
