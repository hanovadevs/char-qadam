import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_motion.dart';
import '../../../core/widgets/stepsy_ui.dart';
import 'companion_goal_meter.dart';

/// The day's three useful signals, arranged as one compact walking quest.
class DailyQuestBoard extends StatelessWidget {
  final int steps;
  final int goal;
  final int streak;
  final int pointsToday;
  final bool known;
  final bool syncing;
  final bool denied;
  final String day;
  final VoidCallback onGoalTap;
  final Key? totalKey;
  final Key? goalKey;
  final Key? trailKey;

  const DailyQuestBoard({
    super.key,
    required this.steps,
    required this.goal,
    required this.streak,
    required this.pointsToday,
    required this.known,
    required this.syncing,
    required this.denied,
    required this.day,
    required this.onGoalTap,
    this.totalKey,
    this.goalKey,
    this.trailKey,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppTheme.of(context);
    final progress = goal > 0 ? (steps / goal).clamp(0.0, 1.0) : 0.0;
    final remaining = (goal - steps).clamp(0, goal);
    final format = MaterialLocalizations.of(context);
    return Column(
      children: [
        Container(
          decoration: BoxDecoration(
            color: palette.accentDeep,
            borderRadius: BorderRadius.circular(30),
            boxShadow: [
              BoxShadow(
                color: palette.accentDeep.withValues(alpha: .15),
                blurRadius: 22,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(30),
            child: Stack(
              children: [
                Positioned.fill(
                  child: ExcludeSemantics(
                    child: Image.asset(
                      'assets/illustrations/cozy-walking-track.png',
                      fit: BoxFit.cover,
                      alignment: const Alignment(0, .2),
                      cacheWidth: 900,
                    ),
                  ),
                ),
                Positioned.fill(
                  child: ExcludeSemantics(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                          stops: const [0, .52, 1],
                          colors: [
                            palette.accentDeep.withValues(alpha: .98),
                            palette.accentDeep.withValues(alpha: .79),
                            palette.accentDeep.withValues(alpha: .08),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  right: 4,
                  top: 36,
                  child: CompanionGoalMeter(
                    key: trailKey,
                    steps: steps,
                    goal: goal,
                    day: day,
                    syncing: syncing,
                    denied: denied,
                    known: known,
                    compact: true,
                    compactSize: MediaQuery.sizeOf(context).width < 360
                        ? 132
                        : 150,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.directions_walk_rounded,
                                color: palette.onDeep,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'Today’s walk',
                                style: palette.captionStyle.copyWith(
                                  color: palette.onDeep,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                          Semantics(
                            key: goalKey,
                            button: true,
                            label: known
                                ? '${(progress * 100).round()} percent of goal. Edit daily goal'
                                : 'Set daily goal',
                            child: Material(
                              color: palette.accentDeep.withValues(alpha: .88),
                              borderRadius: BorderRadius.circular(20),
                              child: InkWell(
                                onTap: onGoalTap,
                                borderRadius: BorderRadius.circular(20),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 5,
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        known
                                            ? '${(progress * 100).round()}% goal'
                                            : 'Set goal',
                                        style: palette.captionStyle.copyWith(
                                          color: palette.onDeep,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      Icon(
                                        Icons.edit_rounded,
                                        size: 14,
                                        color: palette.onDeep,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Column(
                              key: totalKey,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: AnimatedTotal(
                                    textKey: const ValueKey(
                                      'settled-step-count',
                                    ),
                                    value: known ? steps : null,
                                    style: palette.heroNumeralStyle.copyWith(
                                      color: palette.onDeep,
                                      fontSize: 55,
                                      height: 1,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  'steps today',
                                  style: palette.bodyStyle.copyWith(
                                    color: palette.onDeep.withValues(
                                      alpha: .86,
                                    ),
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          const SizedBox(width: 100, height: 100),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0, end: known ? progress : 0),
                          duration: motionDuration(context),
                          curve: AppTheme.easeOut,
                          builder: (_, value, _) => LinearProgressIndicator(
                            key: const ValueKey('daily-goal-fill'),
                            value: value,
                            minHeight: 9,
                            backgroundColor: palette.onDeep.withValues(
                              alpha: .2,
                            ),
                            color: palette.peach,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        !known
                            ? 'Waiting for activity'
                            : remaining == 0
                            ? 'You reached your goal. Keep moving at your pace.'
                            : '${format.formatDecimal(remaining)} steps to your goal',
                        style: palette.captionStyle.copyWith(
                          color: palette.onDeep.withValues(alpha: .84),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _QuestStat(
                icon: Icons.local_fire_department_rounded,
                value: '$streak',
                label: 'day streak',
                color: palette.peachWash,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _QuestStat(
                icon: Icons.stars_rounded,
                value: '+$pointsToday',
                label: 'points today',
                color: palette.sageWash,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _QuestStat extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;
  final Color color;
  const _QuestStat({
    required this.icon,
    required this.value,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppTheme.of(context);
    return SurfaceCard(
      color: color,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: palette.surface.withValues(alpha: .8),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: palette.accentDeep, size: 21),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(value, style: palette.headlineStyle),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: palette.captionStyle.copyWith(fontSize: 11),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
