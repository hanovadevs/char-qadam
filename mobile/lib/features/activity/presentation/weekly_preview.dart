import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../data/activity/activity_repository.dart';
import '../../../data/auth/auth_state_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/activity_models.dart';
import '../../../data/activity/local_step_history.dart';

final weeklyActivityProvider = FutureProvider<List<ActivityPeriodModel>>((
  ref,
) async {
  final user = ref.watch(authStateProvider.select((s) => s.user?.id));
  if (user == null) return [];
  final remote = await ref
      .watch(activityRepositoryProvider)
      .getActivityHistory(range: 'week')
      .then((history) => history.days)
      .catchError((_) => <ActivityPeriodModel>[]);
  final local = await LocalStepHistory.read(user);
  final merged = {for (final day in remote) day.date: day};
  for (final entry in local.entries) {
    final old = merged[entry.key];
    if (old == null || entry.value > old.eligibleSteps) {
      merged[entry.key] = ActivityPeriodModel(
        date: entry.key,
        eligibleSteps: entry.value,
        source: 'device',
      );
    }
  }
  return merged.values.toList()..sort((a, b) => a.date.compareTo(b.date));
});

class WeeklyPreview extends StatelessWidget {
  final List<ActivityPeriodModel> days;
  const WeeklyPreview({super.key, required this.days});
  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final dates = List.generate(
      7,
      (i) => today.subtract(Duration(days: 6 - i)),
    );
    final byDate = {for (final d in days) d.date: d.eligibleSteps};
    final maximum = math.max(
      1,
      days.fold<int>(0, (a, d) => math.max(a, d.eligibleSteps)),
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: dates.map((date) {
        final value = byDate[DateFormat('yyyy-MM-dd').format(date)];
        return Expanded(
          child: Semantics(
            label:
                '${DateFormat('EEEE d MMMM').format(date)}: ${value == null ? 'no recorded data' : '$value steps'}',
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  value == null
                      ? '—'
                      : value >= 1000
                      ? '${(value / 1000).toStringAsFixed(1)}k'
                      : '$value',
                  style: AppTheme.of(
                    context,
                  ).captionStyle.copyWith(fontSize: 12),
                ),
                const SizedBox(height: 6),
                SizedBox(
                  height: 64,
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: Container(
                      width: 24,
                      height: value == null
                          ? 2
                          : math.max(2, 64 * value / maximum),
                      decoration: BoxDecoration(
                        color: value == null
                            ? AppTheme.of(context).hairline
                            : date == today
                            ? AppTheme.of(context).accentSolid
                            : AppTheme.of(context).accentBright,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(5),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  DateFormat('E').format(date),
                  style: AppTheme.of(
                    context,
                  ).captionStyle.copyWith(fontSize: 12),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }
}

/// A personal, attainable challenge derived from real local/server totals.
class WeeklyWalkingChallenge extends StatelessWidget {
  final List<ActivityPeriodModel> days;
  const WeeklyWalkingChallenge({super.key, required this.days});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final monday = today.subtract(Duration(days: today.weekday - 1));
    final start = DateFormat('yyyy-MM-dd').format(monday);
    final end = DateFormat('yyyy-MM-dd').format(today);
    final totals = <String, int>{};
    for (final day in days) {
      if (day.date.compareTo(start) >= 0 && day.date.compareTo(end) <= 0) {
        totals[day.date] = math.max(totals[day.date] ?? 0, day.eligibleSteps);
      }
    }
    final completed = totals.values.where((steps) => steps >= 1000).length;
    final earned = completed.clamp(0, 3);
    final palette = AppTheme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            earned == 3 ? 'Weekly challenge complete' : 'Your weekly challenge',
            style: palette.headlineStyle,
          ),
          const SizedBox(height: 6),
          Text(
            earned == 3
                ? 'Three walking days. A little win worth keeping.'
                : 'Walk 1,000 steps on 3 days this week.',
            style: palette.captionStyle,
          ),
          const SizedBox(height: 12),
          Semantics(
            label: '$earned of 3 walking days completed this week',
            excludeSemantics: true,
            child: Row(
              children: [
                for (var i = 0; i < 3; i++)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: AnimatedContainer(
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : AppTheme.motion,
                      curve: AppTheme.easeOut,
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: i < earned
                            ? palette.accentSolid
                            : palette.sageWash,
                        border: Border.all(
                          color: i < earned
                              ? palette.accentSolid
                              : palette.hairline,
                        ),
                      ),
                      child: Icon(
                        i < earned
                            ? Icons.check_rounded
                            : Icons.directions_walk_rounded,
                        size: 22,
                        color: i < earned
                            ? palette.onDeep
                            : palette.inkSecondary,
                      ),
                    ),
                  ),
                const SizedBox(width: 4),
                Text('$earned / 3 days', style: palette.headlineStyle),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
