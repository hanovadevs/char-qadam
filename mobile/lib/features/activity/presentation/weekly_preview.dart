import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../data/activity/activity_repository.dart';
import '../../../data/auth/auth_state_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/stepsy_ui.dart';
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
    final palette = AppTheme.of(context);
    final recorded = dates
        .where(
          (date) => byDate.containsKey(DateFormat('yyyy-MM-dd').format(date)),
        )
        .length;
    final maximum = math.max(
      1000,
      days.fold<int>(0, (a, d) => math.max(a, d.eligibleSteps)),
    );
    return SurfaceCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: palette.sageWash,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  Icons.route_rounded,
                  size: 21,
                  color: palette.accentDeep,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  recorded == 0
                      ? 'Your walking trail starts here'
                      : '$recorded ${recorded == 1 ? 'day' : 'days'} recorded this week',
                  style: palette.captionStyle.copyWith(
                    color: palette.inkPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: dates.map((date) {
              final value = byDate[DateFormat('yyyy-MM-dd').format(date)];
              final isToday = date == today;
              return Expanded(
                child: Semantics(
                  label:
                      '${DateFormat('EEEE d MMMM').format(date)}: ${value == null ? 'no recorded data' : '$value steps'}',
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        height: 18,
                        child: value == null
                            ? null
                            : FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  value >= 1000
                                      ? '${(value / 1000).toStringAsFixed(1)}k'
                                      : '$value',
                                  style: palette.captionStyle.copyWith(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                      ),
                      const SizedBox(height: 5),
                      SizedBox(
                        height: 60,
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: value == null
                              ? Container(
                                  width: 24,
                                  height: 24,
                                  decoration: BoxDecoration(
                                    color: isToday
                                        ? palette.sageWash
                                        : palette.surfaceMuted,
                                    shape: BoxShape.circle,
                                    border: Border.all(color: palette.hairline),
                                  ),
                                  child: Icon(
                                    Icons.directions_walk_rounded,
                                    size: 14,
                                    color: palette.inkTertiary,
                                  ),
                                )
                              : AnimatedContainer(
                                  duration: motionDuration(context),
                                  curve: AppTheme.easeOut,
                                  width: 24,
                                  height: math.max(6, 60 * value / maximum),
                                  decoration: BoxDecoration(
                                    color: isToday
                                        ? palette.accentSolid
                                        : palette.accentBright,
                                    borderRadius: BorderRadius.circular(9),
                                  ),
                                ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          DateFormat('E').format(date),
                          style: palette.captionStyle.copyWith(
                            fontSize: 12,
                            fontWeight: isToday
                                ? FontWeight.w800
                                : FontWeight.w600,
                            color: isToday
                                ? palette.accentDeep
                                : palette.inkSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
          if (recorded == 0) ...[
            const SizedBox(height: 12),
            Text(
              'Your steps will appear here after a walk syncs.',
              style: palette.captionStyle,
            ),
          ],
        ],
      ),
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
      child: SurfaceCard(
        color: palette.sageWash,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              earned == 3
                  ? 'Weekly challenge complete'
                  : 'Your weekly challenge',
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
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                runSpacing: 8,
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
      ),
    );
  }
}
