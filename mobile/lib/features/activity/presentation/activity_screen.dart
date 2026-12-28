import 'dart:math';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../core/services/haptics_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/stepsy_ui.dart';
import '../../../data/activity/health_service.dart';
import '../../../data/models/activity_models.dart';
import '../providers/activity_provider.dart';
import '../providers/tracking_controller.dart';
import '../../points/providers/points_provider.dart';
import '../../rewards/providers/rewards_provider.dart';
import '../../rewards/reward_goal.dart';
import '../../companion/experience_provider.dart';
import '../../companion/experience_sheet.dart';
import '../../../core/widgets/cozy_scene.dart';
import 'weekly_preview.dart';
import 'daily_share_sheet.dart';
import 'daily_quest_board.dart';
import 'tracking_controls.dart';
import '../../../core/widgets/section_info.dart';
import '../../guided_tour/tour_targets.dart';
import '../../leaderboard/providers/friend_requests_provider.dart';
import '../../../data/auth/auth_state_provider.dart';

class ActivityScreen extends ConsumerStatefulWidget {
  const ActivityScreen({super.key});
  @override
  ConsumerState<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends ConsumerState<ActivityScreen>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(trackingControllerProvider.notifier).refresh();
      _sync();
    }
  }

  Future<void> _sync() async {
    await ref.read(activityProvider.notifier).initAndSync(force: true);
    if (mounted) ref.invalidate(weeklyActivityProvider);
  }

  Future<void> _diagnostics() async {
    final data = await ref.read(healthServiceProvider).diagnostics();
    if (!mounted) return;
    data['Server eligible steps'] = '${ref.read(activityProvider).serverSteps}';
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Tracking diagnostics',
                style: AppTheme.of(context).titleStyle,
              ),
              const SizedBox(height: 16),
              for (final entry in data.entries)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: SelectableText('${entry.key}: ${entry.value}'),
                ),
              const SizedBox(height: 16),
              Text(
                'Compare a manually counted walk with the phone sensor and synced steps.',
                style: AppTheme.of(context).captionStyle,
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(activityProvider);
    // Observe recovery even when the controls are below the lazy list viewport.
    final tracking = ref.watch(trackingControllerProvider);
    final showFriendRequests = ref.watch(
      authStateProvider.select(
        (state) => state.user?.leaderboardVisible != null,
      ),
    );
    final friendRequestCount = showFriendRequests
        ? ref.watch(friendRequestsProvider).valueOrNull?.length ?? 0
        : 0;
    final weekly = ref.watch(weeklyActivityProvider);
    final prefs = ref.watch(experienceProvider);
    final balance = ref.watch(
      pointsProvider.select((state) => state.balanceData?.balance),
    );
    final (offers, loading) = ref.watch(
      rewardsProvider.select((state) => (state.offers, state.isLoading)),
    );
    final eligible = offers.where((o) => eligibleReward(o)).toList();
    final chosen = eligible.where((o) => o.id == prefs.rewardId).firstOrNull;
    final reward = chosen ?? suggestedReward(eligible, balance);
    // Movement is live from the persisted sensor; only points await the API.
    final steps = max(state.todaySteps, state.serverSteps);
    final known =
        state.hasStepSnapshot ||
        state.settledSteps != null ||
        state.lastSyncTime != null;
    final cap = state.dailyCap;
    final pendingSteps = max(0, min(state.todaySteps, cap) - state.serverSteps);
    final number = NumberFormat.decimalPattern();
    return Scaffold(
      appBar: CozyAppBar(
        actions: [
          SectionInfo(
            title: 'About your steps',
            message:
                'Your phone updates steps live. Points are confirmed after eligible activity syncs. '
                'Your personal goal does not change the earning cap. Open Tracking help for permissions, background settings and Stop/Resume.',
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(context);
                  context.push('/tracking-help');
                },
                child: const Text('Open tracking help'),
              ),
              TextButton(
                onPressed: () {
                  Navigator.pop(context);
                  _diagnostics();
                },
                child: const Text('Tracking diagnostics'),
              ),
            ],
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _sync,
        child: ListView(
          key: tourKey(ref, 'page.0'),
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            20,
            8,
            20,
            tourBottomPadding(ref, context),
          ),
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                DateFormat('EEEE, d MMMM').format(DateTime.now()),
                style: AppTheme.of(context).captionStyle,
              ),
            ),
            DailyQuestBoard(
              totalKey: tourKey(ref, 'steps.total'),
              goalKey: tourKey(ref, 'steps.goal'),
              trailKey: tourKey(ref, 'steps.trail'),
              steps: steps,
              goal: prefs.goal,
              streak: state.currentStreakDays,
              pointsToday: state.pointsEarnedToday,
              known: known,
              syncing: state.isSyncing,
              denied: !state.hasPermission,
              day: DateFormat('yyyy-MM-dd').format(DateTime.now()),
              onGoalTap: () => showExperienceSettings(context),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                FilledButton.icon(
                  onPressed: () => context.push('/walks'),
                  icon: const Icon(Icons.directions_walk_rounded),
                  label: const Text('Record a walk'),
                ),
                if (known && steps > 0)
                  OutlinedButton.icon(
                    onPressed: () => showDailyShare(
                      context,
                      steps: steps,
                      goal: prefs.goal,
                      name: ref.read(authStateProvider).user?.displayName,
                    ),
                    icon: const Icon(Icons.ios_share_rounded),
                    label: const Text('Share progress'),
                  ),
                OutlinedButton.icon(
                  key: tourKey(ref, 'steps.friends'),
                  onPressed: () => context.push('/friends'),
                  icon: Badge(
                    isLabelVisible: friendRequestCount > 0,
                    label: Text('$friendRequestCount'),
                    child: const Icon(Icons.people_outline),
                  ),
                  label: const Text('Friends'),
                ),
              ],
            ),
            Row(
              children: [
                Expanded(
                  child: Semantics(
                    key: tourKey(ref, 'steps.sync'),
                    liveRegion: true,
                    child: TextButton(
                      onPressed: state.isSyncing ? null : _sync,
                      style: TextButton.styleFrom(
                        alignment: Alignment.centerLeft,
                        padding: EdgeInsets.zero,
                      ),
                      child: Text(
                        '${known ? '+${number.format(state.pointsEarnedToday)} pts today' : 'Waiting for activity'} · ${state.isSyncing
                            ? 'Syncing…'
                            : state.errorMessage != null
                            ? 'Sync needs attention'
                            : state.lastSyncTime == null
                            ? 'Not synced yet'
                            : 'Synced ${state.lastSyncTime}'}',
                      ),
                    ),
                  ),
                ),
                SectionInfo(
                  title: 'Syncing & earning points',
                  message:
                      '${number.format(state.stepsPerPoint)} eligible steps = 1 point. '
                      'Points can be earned from up to ${number.format(cap)} eligible steps per day. '
                      '${known ? '${number.format(pendingSteps)} device ${pendingSteps == 1 ? 'step is' : 'steps are'} awaiting sync. ' : 'Waiting for a current step total. '}'
                      'Pull down or tap the sync line to retry. Saved steps stay on your phone when offline.',
                ),
              ],
            ),
            if (state.errorMessage != null)
              StatusNotice(state.errorMessage!, onRetry: _sync),
            if (tracking?.paused == true)
              SurfaceCard(
                color: AppTheme.of(context).peachWash,
                child: Row(
                  children: [
                    const Expanded(child: Text('Tracking paused')),
                    TextButton(
                      onPressed: () => context.push('/tracking-help'),
                      child: const Text('Resume tracking'),
                    ),
                  ],
                ),
              ),
            if (!state.hasPermission && !state.isSyncing)
              StatusNotice(
                'Connect activity to count your walks.',
                onRetry: _sync,
              ),
            const SizedBox(height: 8),
            if (reward != null)
              Container(
                key: tourKey(ref, 'steps.reward'),
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(top: 4),
                decoration: BoxDecoration(
                  color: AppTheme.of(context).peachWash.withValues(alpha: .65),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 62,
                          height: 74,
                          clipBehavior: Clip.antiAlias,
                          decoration: BoxDecoration(
                            color: AppTheme.of(context).surface,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: reward.partnerCoverImageUrl == null
                              ? Icon(
                                  CupertinoIcons.gift,
                                  color: AppTheme.of(context).accentSolid,
                                )
                              : Image.network(
                                  reward.partnerCoverImageUrl!,
                                  fit: BoxFit.cover,
                                  cacheWidth: 192,
                                  errorBuilder: (_, _, _) => Icon(
                                    CupertinoIcons.gift,
                                    color: AppTheme.of(context).accentSolid,
                                  ),
                                ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                chosen != null
                                    ? 'Your reward goal'
                                    : 'Suggested reward',
                                style: AppTheme.of(context).captionStyle,
                              ),
                              Text(
                                reward.title,
                                style: AppTheme.of(context).headlineStyle,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                reward.partnerName ?? 'Stepsy partner',
                                style: AppTheme.of(context).captionStyle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                '${number.format(reward.pointsCost)} pts · ${balance == null
                                    ? 'Checking balance'
                                    : balance >= reward.pointsCost
                                    ? 'Within your points'
                                    : '${number.format(reward.pointsCost - balance)} pts to go'}',
                                style: AppTheme.of(context).captionStyle
                                    .copyWith(
                                      color: AppTheme.of(context).accentDeep,
                                    ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (chosen != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: LinearProgressIndicator(
                          value: balance == null
                              ? 0
                              : reward.pointsCost == 0
                              ? 1
                              : (balance / reward.pointsCost).clamp(0.0, 1.0),
                          minHeight: 4,
                        ),
                      ),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size(0, 40),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                      ),
                      onPressed: () => context.go(
                        '/rewards?offer=${reward.id}&view=${DateTime.now().microsecondsSinceEpoch}',
                      ),
                      child: const Text('View reward'),
                    ),
                    if (prefs.rewardId != null && chosen == null)
                      Text(
                        'Your previous goal is unavailable. Choose another reward.',
                        style: AppTheme.of(context).captionStyle,
                      ),
                  ],
                ),
              )
            else if (!loading)
              ListTile(
                key: tourKey(ref, 'steps.reward'),
                contentPadding: EdgeInsets.zero,
                title: const Text('Your next reward'),
                subtitle: const Text(
                  'Explore partner offers when they’re available.',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.go('/rewards'),
              ),
            SectionHeading(
              'Your week',
              key: tourKey(ref, 'steps.week'),
              action: 'View trends',
              onAction: () => context.push('/progress'),
            ),
            WeeklyPreview(
              days: [
                ...weekly.valueOrNull ?? state.history?.days ?? const [],
                if (known)
                  ActivityPeriodModel(
                    date: DateFormat('yyyy-MM-dd').format(DateTime.now()),
                    eligibleSteps: steps,
                  ),
              ],
            ),
            WeeklyWalkingChallenge(
              days: [
                ...weekly.valueOrNull ?? state.history?.days ?? const [],
                if (known)
                  ActivityPeriodModel(
                    date: DateFormat('yyyy-MM-dd').format(DateTime.now()),
                    eligibleSteps: steps,
                  ),
              ],
            ),
            if (weekly.hasError)
              Text(
                'Weekly history is unavailable. Pull down to try again.',
                style: AppTheme.of(context).captionStyle,
              ),
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: SurfaceCard(
                color: AppTheme.of(context).peachWash,
                padding: EdgeInsets.zero,
                child: InkWell(
                  onTap: () => context.push('/leaderboard'),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            color: AppTheme.of(context).surface,
                            borderRadius: BorderRadius.circular(15),
                          ),
                          child: Icon(
                            Icons.groups_rounded,
                            color: AppTheme.of(context).accentDeep,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Community leaderboard',
                                style: AppTheme.of(context).headlineStyle,
                              ),
                              Text(
                                'See how everyone is moving',
                                style: AppTheme.of(context).captionStyle,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Icon(
                          Icons.chevron_right_rounded,
                          color: AppTheme.of(context).inkPrimary,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            TrackingControls(
              key: tourKey(ref, 'steps.tracking'),
              compact: true,
            ),
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: SurfaceCard(
                padding: EdgeInsets.zero,
                child: ExpansionTile(
                  key: const ValueKey('activity-details'),
                  tilePadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 4,
                  ),
                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  leading: Icon(
                    Icons.insights_rounded,
                    color: AppTheme.of(context).accentSolid,
                  ),
                  title: Text(
                    'Activity details',
                    style: AppTheme.of(context).headlineStyle,
                  ),
                  subtitle: Text(
                    'Synced history & estimates',
                    style: AppTheme.of(context).captionStyle,
                  ),
                  children: [
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        _metric(
                          context,
                          'Est. distance',
                          known
                              ? '${(steps * .0007).toStringAsFixed(2)} km'
                              : '—',
                          CupertinoIcons.location,
                        ),
                        _metric(
                          context,
                          'Est. energy',
                          known ? '${(steps * .04).round()} kcal' : '—',
                          CupertinoIcons.flame,
                        ),
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Text(
                        '${number.format(state.stepsPerPoint)} eligible steps = 1 point · Earning cap ${number.format(cap)} steps/day${state.serverSteps >= cap ? ' · Cap reached; movement still counts toward your personal goal.' : ''}',
                        style: AppTheme.of(context).captionStyle,
                      ),
                    ),
                    const SectionHeading('Synced activity'),
                    FilterPills(
                      options: const {
                        'today': 'Today',
                        'week': '7 days',
                        'month': '30 days',
                      },
                      selected: state.selectedRange,
                      onSelected: (value) {
                        HapticsService.selection();
                        ref.read(activityProvider.notifier).loadHistory(value);
                      },
                    ),
                    const SizedBox(height: 12),
                    if (state.history?.days.isNotEmpty == true)
                      SurfaceCard(
                        child: Column(
                          children: [
                            for (final day in state.history!.days)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 10,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        DateFormat(
                                          'EEE, d MMM',
                                        ).format(DateTime.parse(day.date)),
                                        style: AppTheme.of(
                                          context,
                                        ).captionStyle,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Text(
                                      '${number.format(day.eligibleSteps)} steps',
                                      style: AppTheme.of(context).bodyStyle
                                          .copyWith(
                                            fontWeight: FontWeight.w600,
                                            fontFeatures: AppTheme.tabular,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      )
                    else if (state.isSyncing)
                      const Center(
                        child: Padding(
                          padding: EdgeInsets.all(20),
                          child: CircularProgressIndicator(),
                        ),
                      )
                    else
                      const EmptyState(
                        title: 'Your story starts with a step.',
                        message:
                            'Synced activity will appear here after your next walk.',
                        icon: CupertinoIcons.chart_bar,
                      ),
                    const SizedBox(height: 20),
                    Text(
                      state.lastSyncTime == null
                          ? 'Pull down to sync your steps.'
                          : 'Last synced ${state.lastSyncTime}',
                      textAlign: TextAlign.center,
                      style: AppTheme.of(context).captionStyle,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Distance and energy are estimates. Stepsy counts movement without tracking your GPS location.',
                      textAlign: TextAlign.center,
                      style: AppTheme.of(context).captionStyle,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _metric(
    BuildContext context,
    String label,
    String value,
    IconData icon,
  ) => SizedBox(
    width: (MediaQuery.sizeOf(context).width - 84) / 2,
    child: SurfaceCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppTheme.of(context).accentSolid, size: 22),
          const SizedBox(height: 12),
          Text(
            value,
            style: AppTheme.of(
              context,
            ).headlineStyle.copyWith(fontFeatures: AppTheme.tabular),
          ),
          const SizedBox(height: 4),
          Text(label, style: AppTheme.of(context).captionStyle),
        ],
      ),
    ),
  );
}
