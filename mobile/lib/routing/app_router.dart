import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:go_router/go_router.dart';

import '../core/theme/app_theme.dart';
import '../data/auth/auth_state_provider.dart';
import '../features/activity/presentation/activity_screen.dart';
import '../features/activity/presentation/progress_screen.dart';
import '../features/activity/presentation/walk_log_screen.dart';
import '../features/auth/presentation/forgot_password_screen.dart';
import '../features/auth/presentation/login_screen.dart';
import '../features/auth/presentation/welcome_screen.dart';
import '../features/auth/presentation/register_screen.dart';
import '../features/auth/presentation/verify_email_screen.dart';
import '../features/home/presentation/main_scaffold.dart';
import '../features/home/presentation/guest_home_screen.dart';
import '../features/leaderboard/presentation/leaderboard_screen.dart';
import '../features/leaderboard/presentation/friends_screen.dart';
import '../features/merchant/presentation/merchant_pos_screen.dart';
import '../features/merchant/presentation/merchant_ledgers_screen.dart';
import '../features/merchant/presentation/merchant_scanner_screen.dart';
import '../features/onboarding/presentation/onboarding_screen.dart';
import '../features/points/presentation/points_screen.dart';
import '../features/profile/presentation/profile_screen.dart';
import '../features/notifications/notification_settings_screen.dart';
import '../features/notifications/tracking_help_screen.dart';
import '../features/support/presentation/support_screen.dart';
import '../features/profile/presentation/privacy_screen.dart';
import '../features/rewards/presentation/rewards_screen.dart';
import '../features/wallet/presentation/wallet_screen.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>();

/// Tracks whether onboarding has been completed (loaded once on app start).
final onboardingCompleteProvider = FutureProvider<bool>((ref) async {
  const storage = FlutterSecureStorage();
  final value = await storage.read(key: onboardingCompleteKey);
  return value == 'true';
});

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = _RiverpodRefreshListenable(ref);
  ref.onDispose(refresh.dispose);
  var openRewardsAfterSetup = false;
  final router = GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/splash',
    refreshListenable: refresh,
    redirect: (context, state) {
      if (state.matchedLocation == '/privacy') return null;
      final isRewardsLink = state.matchedLocation == '/open/rewards';
      if (isRewardsLink) openRewardsAfterSetup = true;
      final authState = ref.read(authStateProvider);
      final onboardingAsync = ref.read(onboardingCompleteProvider);
      final onboardingComplete = onboardingAsync.valueOrNull ?? false;
      final status = authState.status;
      final isSplash = state.matchedLocation == '/splash';
      final isAuthRoute =
          state.matchedLocation == '/welcome' ||
          state.matchedLocation == '/verify-email' ||
          state.matchedLocation == '/login' ||
          state.matchedLocation == '/register' ||
          state.matchedLocation == '/forgot-password';
      final isOnboarding = state.matchedLocation == '/onboarding';

      if (status == AuthStatus.initial ||
          (status == AuthStatus.authenticated && onboardingAsync.isLoading)) {
        return isSplash ? null : '/splash';
      }

      if (status == AuthStatus.unauthenticated) {
        if (state.matchedLocation == '/explore' ||
            state.matchedLocation == '/tracking-help') {
          return null;
        }
        if (state.matchedLocation == '/verify-email') return '/login';
        return isAuthRoute
            ? null
            : isSplash
            ? '/explore'
            : '/login';
      }

      if (status == AuthStatus.verificationRequired) {
        return state.matchedLocation == '/verify-email'
            ? null
            : '/verify-email';
      }

      if (status == AuthStatus.authenticated) {
        // If the authenticated user is a Merchant, route directly to /merchant-pos!
        if (authState.user?.isMerchant == true) {
          openRewardsAfterSetup = false;
          if (!{
            '/merchant-pos',
            '/merchant-ledgers',
            '/merchant-scan',
            '/support',
            '/privacy',
          }.contains(state.matchedLocation)) {
            return '/merchant-pos';
          }
          return null;
        }

        // Customer users should not view merchant POS screen
        if ({
          '/merchant-pos',
          '/merchant-ledgers',
          '/merchant-scan',
        }.contains(state.matchedLocation)) {
          return '/steps';
        }

        if (isSplash ||
            isAuthRoute ||
            isRewardsLink ||
            state.matchedLocation == '/explore') {
          if (!onboardingComplete) {
            return '/onboarding';
          }
        }
        if (onboardingComplete &&
            (isSplash ||
                isAuthRoute ||
                state.matchedLocation == '/explore' ||
                isRewardsLink ||
                isOnboarding ||
                (openRewardsAfterSetup && state.matchedLocation == '/steps'))) {
          final destination = openRewardsAfterSetup ? '/rewards' : '/steps';
          openRewardsAfterSetup = false;
          return destination;
        }
        return null;
      }

      return null;
    },
    routes: [
      GoRoute(path: '/explore', builder: (_, _) => const GuestHomeScreen()),
      GoRoute(path: '/open/rewards', redirect: (_, _) => '/rewards'),
      GoRoute(
        path: '/support',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const SupportScreen(),
      ),
      GoRoute(
        path: '/privacy',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const PrivacyScreen(),
      ),
      GoRoute(
        path: '/splash',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
      GoRoute(
        path: '/welcome',
        builder: (context, state) => const WelcomeScreen(),
      ),
      GoRoute(
        path: '/verify-email',
        builder: (context, state) => const VerifyEmailScreen(),
      ),
      GoRoute(
        path: '/register',
        builder: (context, state) => const RegisterScreen(),
      ),
      GoRoute(
        path: '/forgot-password',
        builder: (context, state) => const ForgotPasswordScreen(),
      ),
      GoRoute(
        path: '/onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: '/leaderboard',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const LeaderboardScreen(),
      ),
      GoRoute(
        path: '/progress',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const ProgressScreen(),
      ),
      GoRoute(
        path: '/friends',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const FriendsScreen(),
      ),
      GoRoute(
        path: '/walks',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const WalkLogScreen(),
      ),
      GoRoute(
        path: '/notifications',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const NotificationSettingsScreen(),
      ),
      GoRoute(
        path: '/tracking-help',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const TrackingHelpScreen(),
      ),
      GoRoute(
        path: '/merchant-pos',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const MerchantPosScreen(),
      ),
      GoRoute(
        path: '/merchant-ledgers',
        builder: (context, state) => const MerchantLedgersScreen(),
      ),
      GoRoute(
        path: '/merchant-scan',
        builder: (context, state) => const MerchantScannerScreen(),
      ),
      GoRoute(
        path: '/v/:code',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) {
          final code = state.pathParameters['code'] ?? '';
          return VoucherDeepLinkScreen(shortCode: code);
        },
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return MainScaffold(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/steps',
                builder: (context, state) => const ActivityScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/points',
                builder: (context, state) => const PointsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/rewards',
                builder: (context, state) => const RewardsScreen(),
                routes: [
                  GoRoute(
                    path: 'brand/:partnerId',
                    builder: (context, state) => RewardsScreen(
                      partnerId: state.pathParameters['partnerId']!,
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/wallet',
                builder: (context, state) => WalletScreen(
                  highlightId: state.uri.queryParameters['highlight'],
                  offerId: state.uri.queryParameters['offer'],
                  recovered: state.uri.queryParameters['recovered'] == 'true',
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/profile',
                builder: (context, state) => const ProfileScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

/// Dedicated splash screen shown during app startup and auth token resolution (Swiss Light Style).
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.of(context).surfaceMuted,
      body: SafeArea(
        child: Column(
          children: [
            const Spacer(),
            Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(
                color: AppTheme.of(context).surface,
                borderRadius: BorderRadius.circular(AppTheme.radiusLg),
                border: Border.all(color: AppTheme.of(context).hairline),
              ),
              padding: const EdgeInsets.all(12),
              child: Image.asset(
                'assets/icon/Stepsy_Icon_sage.png',
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) => Container(
                  color: AppTheme.of(context).surfaceMuted,
                  child: Icon(
                    Icons.directions_walk,
                    size: 44,
                    color: AppTheme.of(context).accentSolid,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'Stepsy',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.5,
                color: AppTheme.of(context).inkPrimary,
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation<Color>(
                  AppTheme.of(context).accentSolid,
                ),
              ),
            ),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.only(bottom: 20),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Text(
                    'Powered by',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: AppTheme.of(context).inkSecondary,
                      letterSpacing: -0.1,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Image.asset(
                    'assets/icon/Software_Agency_bg.png',
                    height: 28,
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.high,
                    errorBuilder: (context, error, stackTrace) => Text(
                      'Hanova Devs',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.of(context).inkSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Deep link screen for voucher share links (/v/:code)
class VoucherDeepLinkScreen extends StatelessWidget {
  final String shortCode;
  const VoucherDeepLinkScreen({super.key, required this.shortCode});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.of(context).surfaceMuted,
      appBar: AppBar(
        backgroundColor: AppTheme.of(context).surface,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text(
          'Voucher Lookup',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.3,
            color: AppTheme.of(context).inkPrimary,
          ),
        ),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: AppTheme.of(context).surface,
                  borderRadius: BorderRadius.circular(AppTheme.radiusLg),
                  border: Border.all(color: AppTheme.of(context).hairline),
                ),
                child: Column(
                  children: [
                    Container(
                      width: 68,
                      height: 68,
                      decoration: BoxDecoration(
                        color: AppTheme.of(
                          context,
                        ).accentBright.withValues(alpha: 0.15),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.qr_code_2,
                        size: 34,
                        color: AppTheme.of(context).accentSolid,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'Voucher code',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: AppTheme.of(context).inkSecondary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.of(context).surfaceMuted,
                        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                        border: Border.all(
                          color: AppTheme.of(context).hairline,
                        ),
                      ),
                      child: Text(
                        shortCode.toUpperCase(),
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 2.0,
                          color: AppTheme.of(context).inkPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Present this code at a partner store for validation and redemption.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: AppTheme.of(context).inkSecondary,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => context.go('/wallet'),
                  child: const Text('View in wallet'),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () => context.go('/steps'),
                  child: const Text('Go to dashboard'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Listenable bridge connecting Riverpod state changes to GoRouter's refreshListenable.
class _RiverpodRefreshListenable extends ChangeNotifier {
  _RiverpodRefreshListenable(Ref ref) {
    ref.listen(authStateProvider, (previous, next) => notifyListeners());
    ref.listen(
      onboardingCompleteProvider,
      (previous, next) => notifyListeners(),
    );
  }
}
