import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/services/haptics_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_motion.dart';
import '../../points/providers/points_provider.dart';
import '../../rewards/providers/rewards_provider.dart';
import '../../wallet/providers/wallet_provider.dart';
import '../../activity/providers/activity_provider.dart';
import '../../../data/auth/auth_state_provider.dart';
import '../../guided_tour/guided_tour.dart';
import '../../guided_tour/tour_targets.dart';
import '../../leaderboard/providers/friend_requests_provider.dart';

class MainScaffold extends ConsumerStatefulWidget {
  final StatefulNavigationShell navigationShell;
  const MainScaffold({super.key, required this.navigationShell});
  @override
  ConsumerState<MainScaffold> createState() => _MainScaffoldState();
}

class _MainScaffoldState extends ConsumerState<MainScaffold>
    with WidgetsBindingObserver {
  Timer? _revalidationTimer;
  Timer? _warmWallet;
  Timer? _friendRequestTimer;
  final _seenFriendRequests = <String>{};
  final _freshAt = <int, DateTime>{};
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // The visible page loads its own data. Warm Wallet after startup's
      // tracking, profile and balance requests have started.
      _freshAt[navigationShell.currentIndex] = DateTime.now();
      _warmWallet = Timer(const Duration(seconds: 2), () {
        if (!mounted ||
            WidgetsBinding.instance.lifecycleState !=
                AppLifecycleState.resumed) {
          return;
        }
        ref.read(walletProvider);
        _freshAt.putIfAbsent(3, DateTime.now);
      });
    });
    _revalidationTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        _refreshBranch();
      }
    });
    _friendRequestTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        _refreshFriendRequests();
      }
    });
  }

  void _refreshFriendRequests() {
    if (mounted &&
        ref.read(authStateProvider).user?.leaderboardVisible != null) {
      ref.invalidate(friendRequestsProvider);
    }
  }

  void _refreshBranch() {
    if (!mounted) return;
    final index = navigationShell.currentIndex;
    final last = _freshAt[index];
    if (last != null &&
        DateTime.now().difference(last) < const Duration(seconds: 30)) {
      return;
    }
    _freshAt[index] = DateTime.now();
    switch (index) {
      case 0:
        unawaited(ref.read(activityProvider.notifier).initAndSync());
      case 1:
        unawaited(ref.read(pointsProvider.notifier).refresh());
      case 2:
        unawaited(ref.read(rewardsProvider.notifier).fetchOffers());
        unawaited(ref.read(pointsProvider.notifier).refresh());
      case 3:
        unawaited(ref.read(walletProvider.notifier).refresh());
      case 4:
        unawaited(ref.read(authStateProvider.notifier).refreshProfile());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshBranch();
      _refreshFriendRequests();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _revalidationTimer?.cancel();
    _warmWallet?.cancel();
    _friendRequestTimer?.cancel();
    super.dispose();
  }

  StatefulNavigationShell get navigationShell => widget.navigationShell;

  @override
  Widget build(BuildContext context) {
    final friendRequestsAvailable = ref.watch(
      authStateProvider.select(
        (state) => state.user?.leaderboardVisible != null,
      ),
    );
    final requestCount = friendRequestsAvailable
        ? ref.watch(friendRequestsProvider).valueOrNull?.length ?? 0
        : 0;
    if (friendRequestsAvailable) {
      ref.listen(friendRequestsProvider, (_, next) {
        final requests = next.asData?.value;
        if (requests == null) return;
        final newRequests = requests
            .where((request) => _seenFriendRequests.add(request.id))
            .length;
        final router = GoRouter.of(context);
        if (newRequests == 0 ||
            router.routeInformationProvider.value.uri.path == '/friends') {
          return;
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              newRequests == 1
                  ? 'New friend request'
                  : '$newRequests new friend requests',
            ),
            action: SnackBarAction(
              label: 'Open',
              onPressed: () {
                if (mounted &&
                    router.routeInformationProvider.value.uri.path !=
                        '/friends') {
                  context.push('/friends');
                }
              },
            ),
          ),
        );
      });
    }
    return GuidedTour(
      currentTab: navigationShell.currentIndex,
      selectTab: (index) => navigationShell.goBranch(index),
      child: Scaffold(
        body: TabMotion(
          index: navigationShell.currentIndex,
          child: navigationShell,
        ),
        bottomNavigationBar: NavigationBarTheme(
          data: NavigationBarThemeData(
            backgroundColor: AppTheme.of(context).surface,
            surfaceTintColor: Colors.transparent,
            indicatorColor: AppTheme.of(context).mintWash,
            elevation: 0,
            height: 76,
            labelTextStyle: WidgetStateProperty.resolveWith(
              (states) => TextStyle(
                fontFamily: AppTheme.bodyFont,
                fontSize: 12,
                fontWeight: states.contains(WidgetState.selected)
                    ? FontWeight.w700
                    : FontWeight.w500,
                color: states.contains(WidgetState.selected)
                    ? AppTheme.of(context).accentDeep
                    : AppTheme.of(context).inkSecondary,
              ),
            ),
            iconTheme: WidgetStateProperty.resolveWith(
              (states) => IconThemeData(
                size: 23,
                color: states.contains(WidgetState.selected)
                    ? AppTheme.of(context).accentDeep
                    : AppTheme.of(context).inkSecondary,
              ),
            ),
          ),
          child: NavigationBar(
            key: tourKey(ref, 'navigation'),
            selectedIndex: navigationShell.currentIndex,
            animationDuration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : AppTheme.motion,
            onDestinationSelected: (index) {
              if (index != navigationShell.currentIndex) {
                HapticsService.selection();
              }
              navigationShell.goBranch(
                index,
                initialLocation: index == navigationShell.currentIndex,
              );
              WidgetsBinding.instance.addPostFrameCallback(
                (_) => _refreshBranch(),
              );
            },
            destinations: [
              const NavigationDestination(
                icon: Icon(Icons.directions_walk_outlined),
                selectedIcon: Icon(Icons.directions_walk_rounded),
                label: 'Steps',
              ),
              const NavigationDestination(
                icon: Icon(CupertinoIcons.circle_grid_hex),
                selectedIcon: Icon(CupertinoIcons.circle_grid_hex_fill),
                label: 'Points',
              ),
              const NavigationDestination(
                icon: Icon(CupertinoIcons.gift),
                selectedIcon: Icon(CupertinoIcons.gift_fill),
                label: 'Rewards',
              ),
              const NavigationDestination(
                icon: Icon(CupertinoIcons.ticket),
                selectedIcon: Icon(CupertinoIcons.ticket_fill),
                label: 'Wallet',
              ),
              NavigationDestination(
                icon: Badge(
                  isLabelVisible: requestCount > 0,
                  label: Text('$requestCount'),
                  child: const Icon(CupertinoIcons.person),
                ),
                selectedIcon: Badge(
                  isLabelVisible: requestCount > 0,
                  label: Text('$requestCount'),
                  child: const Icon(CupertinoIcons.person_fill),
                ),
                label: 'You',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
